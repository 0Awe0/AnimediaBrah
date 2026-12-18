import 'dart:async';
import 'dart:io';

import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../../../app/providers.dart';
import '../../../core/storage/app_paths.dart';

final _episodeWebViewEnvironmentProvider = FutureProvider<WebViewEnvironment>((
  ref,
) async {
  final directory =
      ref.watch(profileDirectoryProvider) ?? await appDataDirectory();
  await directory.create(recursive: true);
  final environment = await WebViewEnvironment.create(
    settings: WebViewEnvironmentSettings(
      userDataFolder: p.join(directory.absolute.path, 'episode-webview'),
    ),
  );
  if (ref.mounted) {
    ref.onDispose(environment.dispose);
  } else {
    await environment.dispose();
  }
  return environment;
});

/// Keep the original player in its document so playback stays in the site's
/// own session, even for cross-origin frames. Never read the stream or cookies.
class EpisodeWebPlayer extends ConsumerStatefulWidget {
  const EpisodeWebPlayer({super.key, required this.url, this.title});

  final Uri url;
  final String? title;

  static bool get isAvailable =>
      (Platform.isAndroid || Platform.isWindows) &&
      InAppWebViewPlatform.instance != null;

  @override
  ConsumerState<EpisodeWebPlayer> createState() => _EpisodeWebPlayerState();
}

class _EpisodeWebPlayerState extends ConsumerState<EpisodeWebPlayer> {
  // Keep the frame mounted: moving it to another parent reloads the video.
  static const _focusPlayer = r'''
(() => {
  const players = [...document.querySelectorAll('iframe, video')].filter(el => {
    const rect = el.getBoundingClientRect();
    if (rect.width < 160 || rect.height < 90 || el.closest('aside,footer')) return false;
    if (el.matches('video')) return true;
    return el.matches('[allowfullscreen], [allow*="fullscreen"], [src*="/embed/"]')
      || !!el.closest('[id*="player" i], [class*="player" i], [class*="video" i]');
  });
  const area = el => el.clientWidth * el.clientHeight;
  const el = players.sort((a,b) => area(b) - area(a))[0];
  if (!el) return false;
  const player = el.matches('video') ? el.closest('.video-js,.plyr,[id*="player" i]') || el : el;
  const css = (node, props) => {
    for (const [name,value] of Object.entries(props)) node.style.setProperty(name,value,'important');
  };
  if (player.showPopover) {
    // The top layer escapes clipping and stacking contexts without moving the frame.
    player.popover = 'manual';
    player.showPopover();
  } else {
    for (let node = player.parentElement; node; node = node.parentElement) {
      css(node, {transform:'none',filter:'none',perspective:'none',contain:'none',
        'will-change':'auto',animation:'none','clip-path':'none',overflow:'visible',
        'border-radius':'0',opacity:'1','content-visibility':'visible'});
    }
  }
  css(document.documentElement,{overflow:'hidden',background:'black'});
  css(document.body,{overflow:'hidden',background:'black',margin:'0'});
  css(player,{position:'fixed',inset:'0',width:'100vw',height:'100vh',
    'max-width':'none','max-height':'none','z-index':'2147483647',margin:'0',
    border:'0',padding:'0',background:'black','border-radius':'0',visibility:'visible',transform:'none'});
  return true;
})()
''';

  bool _loading = true;
  bool _failed = false;
  int _attempt = 0;
  int _navigation = 0;
  Timer? _timeout;

  @override
  void dispose() {
    _timeout?.cancel();
    super.dispose();
  }

  void _fail() {
    if (!mounted) return;
    _timeout?.cancel();
    _navigation++;
    setState(() => _failed = true);
  }

  Future<void> _findPlayer(InAppWebViewController controller) async {
    final navigation = ++_navigation;
    while (mounted && !_failed && navigation == _navigation) {
      try {
        final found = await controller.evaluateJavascript(source: _focusPlayer);
        if (!mounted || navigation != _navigation) return;
        if (found == true) {
          _timeout?.cancel();
          setState(() => _loading = false);
          return;
        }
      } catch (_) {
        // The document may still be initializing or navigating.
      }
      await Future<void>.delayed(const Duration(milliseconds: 350));
    }
  }

  @override
  Widget build(BuildContext context) {
    final AsyncValue<WebViewEnvironment?> environment =
        Platform.isWindows && EpisodeWebPlayer.isAvailable
        ? ref.watch(_episodeWebViewEnvironmentProvider)
        : const AsyncData(null);

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(title: Text(widget.title ?? 'Episode player')),
      body: SafeArea(
        top: false,
        child: !EpisodeWebPlayer.isAvailable
            ? const Center(child: Text('In-app web playback is unavailable.'))
            : environment.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (_, _) => const Center(
                  child: Padding(
                    padding: EdgeInsets.all(16),
                    child: Text(
                      'Could not start the website player. Check that '
                      'Microsoft Edge WebView2 Runtime is installed.',
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
                data: _buildPlayer,
              ),
      ),
    );
  }

  Widget _buildPlayer(WebViewEnvironment? environment) {
    if (_failed) {
      return Center(
        child: FilledButton(
          onPressed: () => setState(() {
            _failed = false;
            _loading = true;
            _attempt++;
          }),
          child: const Text('Retry video'),
        ),
      );
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        InAppWebView(
          key: ValueKey(_attempt),
          webViewEnvironment: environment,
          initialUrlRequest: URLRequest(url: WebUri(widget.url.toString())),
          initialSettings: InAppWebViewSettings(
            javaScriptEnabled: true,
            javaScriptBridgeEnabled: false,
            javaScriptCanOpenWindowsAutomatically: false,
            mediaPlaybackRequiresUserGesture: false,
            useShouldOverrideUrlLoading: true,
            useOnDownloadStart: true,
            supportMultipleWindows: true,
            regexToCancelSubFramesLoading:
                r'(?i)^(?!https?://|about:blank(?:[?#]|$)|blob:https?://).+',
            safeBrowsingEnabled: true,
            thirdPartyCookiesEnabled: false,
            allowFileAccess: false,
            allowContentAccess: false,
            allowFileAccessFromFileURLs: false,
            allowUniversalAccessFromFileURLs: false,
            mixedContentMode: MixedContentMode.MIXED_CONTENT_NEVER_ALLOW,
            geolocationEnabled: false,
            reputationCheckingRequired: true,
          ),
          shouldOverrideUrlLoading: (_, action) async {
            if (!action.isForMainFrame) return NavigationActionPolicy.ALLOW;
            final url = action.request.url;
            if (url != null &&
                (url.scheme == 'https' || url.scheme == 'http') &&
                url.origin == widget.url.origin &&
                url.userInfo.isEmpty) {
              return NavigationActionPolicy.ALLOW;
            }
            return NavigationActionPolicy.CANCEL;
          },
          onCreateWindow: (_, _) async => false,
          onDownloadStarting: (_, _) async => DownloadStartResponse(
            action: DownloadStartResponseAction.CANCEL,
            handled: true,
          ),
          onLaunchingExternalUriScheme: (_, _) async =>
              LaunchingExternalUriSchemeResponse(cancel: true),
          onPermissionRequest: (_, _) async =>
              PermissionResponse(action: PermissionResponseAction.DENY),
          onSafeBrowsingHit: (_, _, _) async => SafeBrowsingResponse(
            action: SafeBrowsingResponseAction.BACK_TO_SAFETY,
          ),
          onLoadStart: (_, _) {
            if (!mounted) return;
            _navigation++;
            _timeout?.cancel();
            _timeout = Timer(const Duration(seconds: 30), _fail);
            setState(() => _loading = true);
          },
          onLoadStop: (controller, _) => _findPlayer(controller),
          onReceivedError: (_, request, _) {
            if (mounted && request.isForMainFrame == true) {
              _fail();
            }
          },
        ),
        if (_loading)
          const ColoredBox(
            color: Colors.black,
            child: Center(child: CircularProgressIndicator()),
          ),
      ],
    );
  }
}
