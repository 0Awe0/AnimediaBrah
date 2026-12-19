import 'dart:async';
import 'dart:collection';
import 'dart:io';

import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../../../app/providers.dart';
import '../../../core/storage/app_paths.dart';
import '../../../core/theme/app_icons.dart';
import 'player_fullscreen.dart';
import 'video_surface_script.dart';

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

/// Resolve the episode's player, then display its video with media controls.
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

class _EpisodeWebPlayerState extends ConsumerState<EpisodeWebPlayer>
    with PlayerFullscreen<EpisodeWebPlayer> {
  InAppWebViewController? _fullscreenController;

  @override
  void exitFullscreen() {
    _fullscreenController?.evaluateJavascript(
      source: 'if (document.fullscreenElement) document.exitFullscreen();',
    );
    _fullscreenController = null;
    super.exitFullscreen();
  }

  static const _findSurface = r'''
(() => {
  if (document.querySelector('video[data-ab-video]')) return true;
  const players = [...document.querySelectorAll('iframe[data-ab-ready]')].filter(el => {
    const rect = el.getBoundingClientRect();
    if (rect.width < 160 || rect.height < 90 || el.closest('aside,footer')) return false;
    return true;
  });
  const area = el => el.clientWidth * el.clientHeight;
  const frame = players.sort((a,b) => area(b) - area(a))[0];
  if (!frame) return false;
  frame.setAttribute('data-ab-selected', '');
  if (frame.showPopover) {
    frame.popover = 'manual';
    frame.showPopover();
  }
  for (const [key,value] of Object.entries({
    position:'fixed',inset:'0',width:'100vw',height:'100vh','max-width':'none',
    'max-height':'none','z-index':'2147483647',margin:'0',padding:'0',border:'0',
    'border-radius':'0',background:'black',transform:'none'
  })) frame.style.setProperty(key,value,'important');
  document.documentElement.style.overflow = 'hidden';
  return true;
})()
''';

  bool _loading = true;
  bool _failed = false;
  int _attempt = 0;
  int _navigation = 0;
  Timer? _timeout;

  void _restart() {
    _timeout?.cancel();
    _navigation++;
    setState(() {
      _failed = false;
      _loading = true;
      _attempt++;
    });
  }

  @override
  void dispose() {
    _timeout?.cancel();
    super.dispose();
  }

  void _fail() {
    if (!mounted) return;
    exitFullscreen();
    _timeout?.cancel();
    _navigation++;
    setState(() => _failed = true);
  }

  Future<void> _findPlayer(InAppWebViewController controller) async {
    final navigation = ++_navigation;
    while (mounted && !_failed && navigation == _navigation) {
      try {
        final found = await controller.evaluateJavascript(source: _findSurface);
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

    return PopScope(
      canPop: !fullscreen,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) exitFullscreen();
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        appBar: fullscreen
            ? null
            : AppBar(
                title: Text(widget.title ?? 'Episode player'),
                actions: [
                  if (!_loading && !_failed)
                    IconButton(
                      tooltip: 'Fullscreen',
                      onPressed: () => setFullscreen(true),
                      icon: const Icon(AppIcons.arrowsOut),
                    ),
                  if (!_loading && !_failed)
                    IconButton(
                      tooltip: 'Reload video',
                      onPressed: _restart,
                      icon: const Icon(AppIcons.arrowClockwise),
                    ),
                ],
              ),
        body: SafeArea(
          top: false,
          bottom: !fullscreen,
          left: !fullscreen,
          right: !fullscreen,
          child: !EpisodeWebPlayer.isAvailable
              ? const Center(child: Text('In-app web playback is unavailable.'))
              : environment.when(
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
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
      ),
    );
  }

  Widget _buildPlayer(WebViewEnvironment? environment) {
    if (_failed) {
      return Center(
        child: FilledButton(
          onPressed: _restart,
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
          initialUserScripts: UnmodifiableListView([
            UserScript(
              groupName: 'episode-video-surface',
              forMainFrameOnly: false,
              source: videoSurfaceScript,
              injectionTime: UserScriptInjectionTime.AT_DOCUMENT_START,
            ),
          ]),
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
          onConsoleMessage: (controller, message) async {
            // Windows serializes string console arguments as JSON. A page
            // message alone must never be enough to enter fullscreen.
            if (_loading ||
                _failed ||
                (message.message != '"animediabrah:toggle-fullscreen"' &&
                    message.message != 'animediabrah:toggle-fullscreen')) {
              return;
            }
            final navigation = _navigation;
            // Some pages shadow navigator.userActivation on the instance.
            final activated = await controller.evaluateJavascript(
              source: r'''
                document.hasFocus() &&
                (document.activeElement?.matches('[data-ab-selected]') ||
                 !!document.querySelector('video[data-ab-video]')) &&
                Object.getOwnPropertyDescriptor(Navigator.prototype, 'userActivation')
                  ?.get?.call(navigator)?.isActive === true
              ''',
            );
            if (mounted && navigation == _navigation && activated == true) {
              setFullscreen(!fullscreen);
            }
          },
          onEnterFullscreen: (controller) {
            if (!mounted || _loading || _failed) return;
            _fullscreenController = controller;
            setFullscreen(true);
          },
          onExitFullscreen: (_) {
            _fullscreenController = null;
            setFullscreen(false);
          },
          onLoadStart: (_, _) {
            if (!mounted) return;
            exitFullscreen();
            _navigation++;
            _timeout?.cancel();
            // Cold Android WebViews can spend much of the first 30 seconds
            // initializing the page before its video frame even starts.
            _timeout = Timer(
              Duration(seconds: Platform.isAndroid ? 75 : 30),
              _fail,
            );
            setState(() => _loading = true);
          },
          onLoadStop: (controller, _) => _findPlayer(controller),
          onReceivedError: (_, request, _) {
            if (mounted && request.isForMainFrame == true) {
              _fail();
            }
          },
        ),
        if (fullscreen && _fullscreenController == null)
          Positioned(
            top: 0,
            right: 0,
            child: SafeArea(
              child: IconButton(
                tooltip: 'Exit fullscreen',
                color: Colors.white,
                style: IconButton.styleFrom(backgroundColor: Colors.black45),
                onPressed: exitFullscreen,
                icon: const Icon(AppIcons.close),
              ),
            ),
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
