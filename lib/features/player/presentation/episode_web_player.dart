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

/// Lets the website play the saved episode without handing its stream to the
/// native player. Only opened in response to the user's playback choice.
class EpisodeWebPlayer extends ConsumerStatefulWidget {
  const EpisodeWebPlayer({super.key, required this.url});

  final Uri url;

  static bool get isAvailable =>
      (Platform.isAndroid || Platform.isWindows) &&
      InAppWebViewPlatform.instance != null;

  @override
  ConsumerState<EpisodeWebPlayer> createState() => _EpisodeWebPlayerState();
}

class _EpisodeWebPlayerState extends ConsumerState<EpisodeWebPlayer> {
  bool _loading = true;
  bool _failed = false;
  int _attempt = 0;

  @override
  Widget build(BuildContext context) {
    final AsyncValue<WebViewEnvironment?> environment =
        Platform.isWindows && EpisodeWebPlayer.isAvailable
        ? ref.watch(_episodeWebViewEnvironmentProvider)
        : const AsyncData(null);

    return Scaffold(
      appBar: AppBar(title: Text(widget.url.host)),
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
          child: const Text('Reload episode page'),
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
            mediaPlaybackRequiresUserGesture: true,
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
            if (mounted) setState(() => _loading = true);
          },
          onLoadStop: (_, _) {
            if (mounted) setState(() => _loading = false);
          },
          onReceivedError: (_, request, _) {
            if (mounted && request.isForMainFrame == true) {
              setState(() => _failed = true);
            }
          },
        ),
        if (_loading)
          const Align(
            alignment: Alignment.topCenter,
            child: LinearProgressIndicator(),
          ),
      ],
    );
  }
}
