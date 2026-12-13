import 'dart:convert';
import 'dart:io';

import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_icons.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/web_links.dart';
import '../../../domain/services/browser_page_snapshot.dart';
import '../../../domain/services/link_import_service.dart';
import 'browser_providers.dart';
import 'widgets/import_preview_sheet.dart';

/// A small in-app browser. Navigate to a page, then tap "Add to library" to
/// import its title, cover, and chapter list without leaving the app.
class BrowserScreen extends ConsumerStatefulWidget {
  const BrowserScreen({super.key, this.initialUrl, this.sourceQuery});

  final Uri? initialUrl;
  final String? sourceQuery;

  @override
  ConsumerState<BrowserScreen> createState() => _BrowserScreenState();
}

class _BrowserScreenState extends ConsumerState<BrowserScreen> {
  final TextEditingController _urlController = TextEditingController();
  final FocusNode _urlFocus = FocusNode();

  InAppWebViewController? _controller;
  WebUri? _currentUrl;
  double _progress = 0;
  bool _loading = false;
  bool _canGoBack = false;
  bool _canGoForward = false;
  bool _sheetOpen = false;
  bool _loadFailed = false;
  bool _sourceSearchHandled = false;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialUrl;
    if (initial != null) {
      _currentUrl = WebUri(initial.toString());
      _urlController.text = initial.toString();
      _loading = ref.read(webViewAvailableProvider);
    }
  }

  @override
  void dispose() {
    _urlController.dispose();
    _urlFocus.dispose();
    super.dispose();
  }

  void _showMessage(String message, {SnackBarAction? action}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message), action: action));
  }

  void _close() {
    FocusScope.of(context).unfocus();
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/home');
    }
  }

  void _rememberUrl(WebUri? url) {
    if (url == null) {
      return;
    }
    _currentUrl = url;
    if (!_urlFocus.hasFocus) {
      final text = url.toString();
      if (_urlController.text != text) {
        _urlController.text = text;
      }
    }
  }

  Future<void> _syncNavigation(InAppWebViewController controller) async {
    final back = await controller.canGoBack();
    final forward = await controller.canGoForward();
    if (!mounted) {
      return;
    }
    setState(() {
      _canGoBack = back;
      _canGoForward = forward;
    });
  }

  void _openTypedUrl() {
    final uri = normalizeWebUri(_urlController.text);
    if (uri == null) {
      _showMessage("That doesn't look like a web link. Try an https address.");
      return;
    }

    FocusScope.of(context).unfocus();
    _sourceSearchHandled = true;
    setState(() {
      _currentUrl = WebUri(uri.toString());
      _loading = true;
      _loadFailed = false;
    });

    final controller = _controller;
    if (controller == null) {
      setState(() => _loading = false);
      return;
    }

    controller.loadUrl(urlRequest: URLRequest(url: WebUri(uri.toString())));
  }

  Future<void> _submitSourceQuery(
    InAppWebViewController controller,
    WebUri? url,
  ) async {
    final query = widget.sourceQuery;
    final initial = widget.initialUrl;
    final current = normalizeWebUri(url?.toString() ?? '');
    if (_sourceSearchHandled ||
        query == null ||
        query.isEmpty ||
        initial == null ||
        current == null ||
        _loadFailed) {
      return;
    }
    _sourceSearchHandled = true;
    if (current.origin == initial.origin) {
      try {
        final submitted = await controller.evaluateJavascript(
          source:
              '''
(() => {
  if (location.origin !== ${jsonEncode(initial.origin)}) return false;
  const fields = document.querySelectorAll(
    'form input[type=search][name], form[role=search] input[type=text][name], ' +
    'form[role=search] input:not([type])[name]'
  );
  for (const input of fields) {
    const form = input.form;
    if (!form || input.disabled || input.readOnly ||
        form.method.toLowerCase() !== 'get' ||
        new URL(form.action, document.baseURI).origin !== location.origin ||
        typeof form.requestSubmit !== 'function') continue;
    input.value = ${jsonEncode(query)};
    form.requestSubmit();
    return true;
  }
  return false;
})()
''',
        );
        if (submitted == true) return;
      } on Object {
        // Some browser versions and sites do not expose a compatible form.
      }
    }
    if (mounted) _showMessage('Use the search box on this source page.');
  }

  Future<void> _goBack() async {
    final controller = _controller;
    if (controller == null || !await controller.canGoBack()) {
      return;
    }
    await controller.goBack();
    await _syncNavigation(controller);
  }

  Future<void> _goForward() async {
    final controller = _controller;
    if (controller == null || !await controller.canGoForward()) {
      return;
    }
    await controller.goForward();
    await _syncNavigation(controller);
  }

  Future<void> _reload() async {
    final controller = _controller;
    if (controller == null) {
      return;
    }
    setState(() => _loadFailed = false);
    await controller.reload();
  }

  Future<void> _addToLibrary() async {
    final uri = _currentUrl?.toString() ?? widget.initialUrl?.toString();
    if (uri == null || uri.isEmpty || _sheetOpen) {
      return;
    }

    final webUri = normalizeWebUri(uri);
    if (webUri == null) {
      _showMessage('Open a web page first, then add it to your library.');
      return;
    }

    setState(() => _sheetOpen = true);
    try {
      final snapshot = await _capturePage(webUri);
      if (!mounted) {
        return;
      }
      final result = await showModalBottomSheet<LinkImportResult>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        builder: (context) =>
            ImportPreviewSheet(url: webUri, snapshot: snapshot),
      );
      if (!mounted || result == null) {
        return;
      }

      final chapterId = result.firstChapterId;
      _showMessage(
        result.updated
            ? 'Updated "${result.entry.title}"'
            : 'Added "${result.entry.title}" to your library',
        action: chapterId != null
            ? SnackBarAction(
                label: 'Start reading',
                onPressed: () => context.push('/read/$chapterId'),
              )
            : SnackBarAction(
                label: 'View library',
                onPressed: () => context.go('/library'),
              ),
      );
    } finally {
      if (mounted) {
        setState(() => _sheetOpen = false);
      }
    }
  }

  /// Reads the live page into a compact snapshot, or returns null when the
  /// WebView is unavailable or the page is not ready. The importer then falls
  /// back to a normal HTTP fetch.
  Future<BrowserPageSnapshot?> _capturePage(Uri fallbackUrl) async {
    final controller = _controller;
    if (controller == null || _loadFailed) {
      return null;
    }

    try {
      final capture = await controller
          .evaluateJavascript(source: browserPageSnapshotScript)
          .timeout(const Duration(seconds: 3));
      final snapshot = BrowserPageSnapshot.fromCapture(
        capture,
        fallbackUrl: fallbackUrl,
      );
      if (snapshot.url != fallbackUrl || !snapshot.hasContent) return null;
      return snapshot;
    } on Object {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final supported = ref.watch(webViewAvailableProvider);
    final initialUrl = widget.initialUrl;
    final environment = supported && Platform.isWindows
        ? ref.watch(windowsWebViewEnvironmentProvider)
        : null;

    if (initialUrl == null) {
      return _InvalidLink(onClose: _close);
    }

    return PopScope(
      canPop: !_canGoBack,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) {
          _goBack();
        }
      },
      child: Scaffold(
        backgroundColor: colors.background,
        body: SafeArea(
          bottom: false,
          child: Column(
            children: [
              _buildTopBar(),
              SizedBox(
                height: 2,
                child:
                    (_loading && environment?.hasError != true) || _loadFailed
                    ? LinearProgressIndicator(
                        value: _loadFailed
                            ? 1
                            : (_progress > 0 && _progress < 1
                                  ? _progress
                                  : null),
                        minHeight: 2,
                        backgroundColor: colors.surfaceMuted,
                        color: _loadFailed ? colors.error : colors.primary,
                      )
                    : null,
              ),
              Expanded(
                child: switch (environment) {
                  AsyncValue(isLoading: true) => const Center(
                    child: CircularProgressIndicator(
                      semanticsLabel: 'Opening browser',
                    ),
                  ),
                  AsyncValue(hasError: true) => _UnsupportedWebView(
                    url: _urlController.text,
                    onAdd: _addToLibrary,
                  ),
                  _ when supported => _buildWebView(
                    initialUrl,
                    environment?.asData?.value,
                  ),
                  _ => _UnsupportedWebView(
                    url: _urlController.text,
                    onAdd: _addToLibrary,
                  ),
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTopBar() {
    final colors = context.colors;

    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 620;
        final urlField = TextField(
          controller: _urlController,
          focusNode: _urlFocus,
          keyboardType: TextInputType.url,
          textInputAction: TextInputAction.go,
          autocorrect: false,
          enableSuggestions: false,
          onSubmitted: (_) => _openTypedUrl(),
          style: context.textTheme.bodyMedium,
          decoration: InputDecoration(
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: 12,
            ),
            prefixIcon: Icon(
              AppIcons.linkSimple,
              size: 18,
              color: colors.textSecondary,
            ),
            hintText: 'https://',
          ),
        );

        final addButton = compact
            ? IconButton.filled(
                tooltip: _sheetOpen ? 'Adding…' : 'Add to library',
                onPressed: _sheetOpen ? null : _addToLibrary,
                icon: const Icon(AppIcons.plus),
              )
            : FilledButton.icon(
                onPressed: _sheetOpen ? null : _addToLibrary,
                icon: const Icon(AppIcons.plus, size: 18),
                label: const Text('Add to library'),
              );

        final closeButton = IconButton(
          tooltip: 'Close browser',
          onPressed: _close,
          icon: const Icon(AppIcons.close),
        );

        if (compact) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.xs,
              AppSpacing.xs,
              AppSpacing.sm,
              AppSpacing.xs,
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    closeButton,
                    Expanded(child: urlField),
                    const SizedBox(width: AppSpacing.xs),
                    addButton,
                  ],
                ),
                Row(
                  children: [
                    const SizedBox(width: AppSpacing.xs),
                    IconButton(
                      tooltip: 'Back',
                      onPressed: _canGoBack ? _goBack : null,
                      icon: Icon(
                        AppIcons.caretLeft,
                        color: _canGoBack
                            ? colors.textPrimary
                            : colors.textSecondary.withValues(alpha: 0.4),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Forward',
                      onPressed: _canGoForward ? _goForward : null,
                      icon: Icon(
                        AppIcons.caretRight,
                        color: _canGoForward
                            ? colors.textPrimary
                            : colors.textSecondary.withValues(alpha: 0.4),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Reload',
                      onPressed: _reload,
                      icon: const Icon(AppIcons.arrowClockwise),
                    ),
                  ],
                ),
              ],
            ),
          );
        }

        return Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.sm,
            AppSpacing.sm,
            AppSpacing.lg,
            AppSpacing.sm,
          ),
          child: Row(
            children: [
              closeButton,
              IconButton(
                tooltip: 'Back',
                onPressed: _canGoBack ? _goBack : null,
                icon: const Icon(AppIcons.caretLeft),
              ),
              IconButton(
                tooltip: 'Forward',
                onPressed: _canGoForward ? _goForward : null,
                icon: const Icon(AppIcons.caretRight),
              ),
              IconButton(
                tooltip: 'Reload',
                onPressed: _reload,
                icon: const Icon(AppIcons.arrowClockwise),
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(child: urlField),
              const SizedBox(width: AppSpacing.sm),
              addButton,
            ],
          ),
        );
      },
    );
  }

  Widget _buildWebView(Uri initialUrl, WebViewEnvironment? environment) {
    return Stack(
      children: [
        InAppWebView(
          webViewEnvironment: environment,
          initialUrlRequest: URLRequest(url: WebUri(initialUrl.toString())),
          initialSettings: InAppWebViewSettings(
            javaScriptEnabled: true,
            javaScriptCanOpenWindowsAutomatically: false,
            mediaPlaybackRequiresUserGesture: true,
            supportZoom: true,
            useShouldOverrideUrlLoading: true,
            useOnDownloadStart: true,
            // Android does not send subframe navigations through the Dart
            // navigation callback. Block external schemes in those frames too.
            regexToCancelSubFramesLoading:
                r'(?i)^(?!https?://|about:blank(?:[?#]|$)|blob:https?://).+',
            supportMultipleWindows: true,
            safeBrowsingEnabled: true,
            thirdPartyCookiesEnabled: false,
            allowFileAccess: false,
            allowContentAccess: false,
            allowFileAccessFromFileURLs: false,
            allowUniversalAccessFromFileURLs: false,
            mixedContentMode: MixedContentMode.MIXED_CONTENT_NEVER_ALLOW,
            geolocationEnabled: false,
            isFraudulentWebsiteWarningEnabled: true,
            reputationCheckingRequired: true,
            browserAcceleratorKeysEnabled: false,
            disableContextMenu: true,
            contentBlockers: [
              ContentBlocker(
                trigger: ContentBlockerTrigger(
                  urlFilter: r'^https?://([a-z0-9-]+\.)*(doubleclick\.net|googlesyndication\.com|google-analytics\.com|googleadservices\.com)([:/]|$)',
                ),
                action: ContentBlockerAction(
                  type: ContentBlockerActionType.BLOCK,
                ),
              ),
            ],
          ),
          shouldOverrideUrlLoading: (controller, action) async {
            if (!action.isForMainFrame) return NavigationActionPolicy.ALLOW;
            final url = action.request.url;
            if (url != null &&
                (url.scheme == 'https' || url.scheme == 'http') &&
                url.host.isNotEmpty) {
              return NavigationActionPolicy.ALLOW;
            }
            return NavigationActionPolicy.CANCEL;
          },
          onCreateWindow: (controller, action) async => false,
          onDownloadStarting: (controller, request) async {
            // Windows requires an explicit cancellation. Android only
            // reports the download; the app never starts it.
            if (mounted) {
              _showMessage('File download blocked in the in-app browser.');
            }
            return DownloadStartResponse(
              action: DownloadStartResponseAction.CANCEL,
              handled: true,
            );
          },
          onLaunchingExternalUriScheme: (controller, request) async {
            // WebView2 can ask Windows to open an app without going through
            // the top-level navigation callback.
            if (mounted) {
              _showMessage('This page was blocked from opening another app.');
            }
            return LaunchingExternalUriSchemeResponse(cancel: true);
          },
          onPermissionRequest: (controller, request) async =>
              PermissionResponse(action: PermissionResponseAction.DENY),
          onSafeBrowsingHit: (controller, url, threatType) async =>
              SafeBrowsingResponse(
                action: SafeBrowsingResponseAction.BACK_TO_SAFETY,
              ),
          onWebViewCreated: (controller) {
            _controller = controller;
            _syncNavigation(controller);
          },
          onLoadStart: (controller, url) {
            if (!mounted) {
              return;
            }
            _rememberUrl(url);
            setState(() {
              _loading = true;
              _loadFailed = false;
            });
          },
          onLoadStop: (controller, url) {
            if (!mounted) {
              return;
            }
            _rememberUrl(url);
            setState(() {
              _loading = false;
              _progress = 1;
            });
            _syncNavigation(controller);
            _submitSourceQuery(controller, url);
          },
          onProgressChanged: (controller, progress) {
            if (!mounted) {
              return;
            }
            setState(() => _progress = (progress / 100).clamp(0.0, 1.0));
          },
          onUpdateVisitedHistory: (controller, url, isReload) {
            if (!mounted) {
              return;
            }
            _rememberUrl(url);
            _syncNavigation(controller);
          },
          onReceivedError: (controller, request, error) {
            if (!mounted || request.isForMainFrame == false) {
              return;
            }
            setState(() {
              _loading = false;
              _loadFailed = true;
            });
          },
        ),
        if (_loadFailed)
          Positioned.fill(
            child: ColoredBox(
              color: context.colors.background,
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.xl),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        AppIcons.warningCircle,
                        size: 40,
                        color: context.colors.error,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        "This page didn't load",
                        style: context.textTheme.titleMedium,
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        'Check your connection or try the address again.',
                        style: context.textTheme.bodySmall?.copyWith(
                          color: context.colors.textSecondary,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      FilledButton.icon(
                        onPressed: _reload,
                        icon: const Icon(AppIcons.arrowClockwise, size: 18),
                        label: const Text('Try again'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _UnsupportedWebView extends StatelessWidget {
  const _UnsupportedWebView({required this.url, required this.onAdd});

  final String url;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(AppIcons.wifiHigh, size: 44, color: colors.textSecondary),
              const SizedBox(height: AppSpacing.md),
              Text(
                "This build can't show web pages inline",
                style: context.textTheme.titleMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                url,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: context.textTheme.bodySmall?.copyWith(
                  color: colors.textSecondary,
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              FilledButton.icon(
                onPressed: onAdd,
                icon: const Icon(AppIcons.plus, size: 18),
                label: const Text('Add this link to library'),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'You can still type another address above and add that page.',
                style: context.textTheme.bodySmall?.copyWith(
                  color: colors.textSecondary,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _InvalidLink extends StatelessWidget {
  const _InvalidLink({required this.onClose});

  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return Scaffold(
      backgroundColor: colors.background,
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  AppIcons.linkSimple,
                  size: 44,
                  color: colors.textSecondary,
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  "That link doesn't look right",
                  style: context.textTheme.titleMedium,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Paste an http or https address from the home screen.',
                  style: context.textTheme.bodySmall?.copyWith(
                    color: colors.textSecondary,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.lg),
                FilledButton(onPressed: onClose, child: const Text('Go back')),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
