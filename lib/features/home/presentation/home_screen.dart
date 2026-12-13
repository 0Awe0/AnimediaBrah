import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/web_links.dart';
import '../../../core/widgets/app_logo.dart';
import 'home_preview.dart';
import 'widgets/clipboard_link_banner.dart';
import 'widgets/home_header.dart';
import 'widgets/home_hero_card.dart';
import 'widgets/home_media_row.dart';
import 'widgets/link_pill_bar.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen>
    with WidgetsBindingObserver {
  Uri? _clipboardUri;
  String? _clipboardText;
  String? _dismissedClipboardText;
  bool _checkingClipboard = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkClipboard());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _checkClipboard();
    }
  }

  /// Offers the first web link on the clipboard. Fails quietly: clipboard
  /// access is optional and some platforms restrict it in the background.
  Future<void> _checkClipboard() async {
    if (_checkingClipboard) {
      return;
    }
    _checkingClipboard = true;

    try {
      final data = await Clipboard.getData(Clipboard.kTextPlain);
      final text = data?.text?.trim() ?? '';
      final uri = text.isEmpty ? null : webUriFromText(text);
      if (!mounted) {
        return;
      }

      setState(() {
        if (uri == null || text == _dismissedClipboardText) {
          _clipboardUri = null;
          _clipboardText = null;
        } else {
          _clipboardUri = uri;
          _clipboardText = text;
        }
      });
    } catch (_) {
      // Clipboard access is best-effort.
    } finally {
      _checkingClipboard = false;
    }
  }

  void _openClipboardLink() {
    final uri = _clipboardUri;
    if (uri == null) {
      return;
    }

    setState(() {
      _dismissedClipboardText = _clipboardText;
      _clipboardUri = null;
      _clipboardText = null;
    });
    context.push(browseLocationFor(uri, importOnly: true));
  }

  void _dismissClipboardLink() {
    setState(() {
      _dismissedClipboardText = _clipboardText;
      _clipboardUri = null;
      _clipboardText = null;
    });
  }

  void _showMessage(BuildContext context, String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  void _handleLink(BuildContext context, String input) {
    if (input.trim().isEmpty) {
      _showMessage(context, 'Paste a link first');
      return;
    }

    final uri = normalizeWebUri(input);
    if (uri == null) {
      _showMessage(context, "Couldn't open that link. Check it and try again.");
      return;
    }

    context.push(browseLocationFor(uri, importOnly: true));
  }

  void _handleItemTap(BuildContext context, HomeItem item) {
    if (item.chapterId case final chapterId?) {
      context.push('/read/$chapterId');
      return;
    }
    final verb = item.type == HomeContentType.anime ? 'watching' : 'reading';
    _showMessage(context, 'This is a preview. Paste a link to start $verb.');
  }

  @override
  Widget build(BuildContext context) {
    final result = ref.watch(homeFeedProvider);
    final feed = result.asData?.value ?? const HomeFeed();
    final featured = feed.featured;
    final colors = context.colors;
    final clipboardUri = _clipboardUri;

    return Scaffold(
      backgroundColor: colors.background,
      body: SafeArea(
        bottom: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final side = constraints.maxWidth > 1120
                ? (constraints.maxWidth - 1080) / 2
                : AppSpacing.lg;

            return CustomScrollView(
              slivers: [
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(side, AppSpacing.md, side, 0),
                  sliver: SliverToBoxAdapter(
                    child: HomeHeader(
                      onNotifications: () =>
                          _showMessage(context, "You're all caught up"),
                      onSearch: () => context.push('/search'),
                    ),
                  ),
                ),
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(side, AppSpacing.lg, side, 0),
                  sliver: SliverToBoxAdapter(
                    child: LinkPillBar(
                      onSubmit: (input) => _handleLink(context, input),
                    ),
                  ),
                ),
                if (clipboardUri != null)
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(side, AppSpacing.sm, side, 0),
                    sliver: SliverToBoxAdapter(
                      child: ClipboardLinkBanner(
                        uri: clipboardUri,
                        onOpen: _openClipboardLink,
                        onDismiss: _dismissClipboardLink,
                      ),
                    ),
                  ),
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(side, AppSpacing.xl, side, 0),
                  sliver: SliverToBoxAdapter(
                    child: featured == null
                        ? _HomeWelcome(
                            loading: result.isLoading,
                            failed: result.hasError,
                          )
                        : HomeHeroCard(
                            item: featured,
                            onPlay: () {
                              if (featured.chapterId case final chapterId?) {
                                context.push('/read/$chapterId');
                              } else {
                                _showMessage(
                                  context,
                                  'Paste a link to start watching.',
                                );
                              }
                            },
                          ),
                  ),
                ),
                const SliverToBoxAdapter(
                  child: SizedBox(height: AppSpacing.xl),
                ),
                if (feed.continueItems.isNotEmpty)
                  SliverToBoxAdapter(
                    child: HomeMediaRow(
                      title: 'Continue',
                      items: feed.continueItems,
                      sidePadding: side,
                      onItemTap: (item) => _handleItemTap(context, item),
                    ),
                  ),
                const SliverToBoxAdapter(
                  child: SizedBox(height: AppSpacing.xl),
                ),
                if (feed.newChapters.isNotEmpty)
                  SliverToBoxAdapter(
                    child: HomeMediaRow(
                      title: 'New chapters',
                      trailingLabel: '${feed.newChapters.length} new',
                      items: feed.newChapters,
                      sidePadding: side,
                      onItemTap: (item) => _handleItemTap(context, item),
                    ),
                  ),
                const SliverToBoxAdapter(
                  child: SizedBox(height: AppSpacing.xl),
                ),
                if (feed.downloaded.isNotEmpty)
                  SliverToBoxAdapter(
                    child: HomeMediaRow(
                      title: 'Downloaded',
                      trailingLabel: '${feed.downloaded.length} offline',
                      items: feed.downloaded,
                      sidePadding: side,
                      onItemTap: (item) => _handleItemTap(context, item),
                    ),
                  ),
                const SliverToBoxAdapter(
                  child: SizedBox(height: AppSpacing.xxl),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _HomeWelcome extends StatelessWidget {
  const _HomeWelcome({required this.loading, required this.failed});

  final bool loading;
  final bool failed;

  @override
  Widget build(BuildContext context) {
    final pose = failed
        ? MascotPose.sad
        : loading
        ? MascotPose.loading
        : MascotPose.sleepy;
    final message = failed
        ? 'Could not load your activity'
        : loading
        ? 'Loading your stories…'
        : 'Paste a link to start your first story';
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          children: [
            AppLogo(size: 74, pose: pose),
            const SizedBox(height: AppSpacing.sm),
            Text(
              message,
              style: context.textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
            if (!loading)
              TextButton(
                onPressed: () => context.go('/library'),
                child: const Text('Open library'),
              ),
          ],
        ),
      ),
    );
  }
}
