import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import 'home_preview.dart';
import 'widgets/home_header.dart';
import 'widgets/home_hero_card.dart';
import 'widgets/home_media_row.dart';
import 'widgets/link_pill_bar.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  void _showMessage(BuildContext context, String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  void _handleLink(BuildContext context, String input) {
    final raw = input.trim();
    if (raw.isEmpty) {
      _showMessage(context, 'Paste a link first');
      return;
    }

    var uri = Uri.tryParse(raw);
    if (uri != null && !uri.hasScheme && !raw.contains(' ')) {
      uri = Uri.tryParse('https://$raw');
    }

    final valid =
        uri != null &&
        (uri.scheme == 'http' || uri.scheme == 'https') &&
        uri.host.isNotEmpty;

    if (!valid) {
      _showMessage(context, "Couldn't open that link. Check it and try again.");
      return;
    }

    // Link import is phase 2. The bar and validation are already real.
    _showMessage(
      context,
      "Link import isn't ready yet. It's next on the list.",
    );
  }

  void _handleItemTap(BuildContext context, HomeItem item) {
    final verb = item.type == HomeContentType.anime ? 'watching' : 'reading';
    _showMessage(context, 'This is a preview. Paste a link to start $verb.');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final feed = ref.watch(homeFeedProvider);
    final colors = context.colors;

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
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(side, AppSpacing.xl, side, 0),
                  sliver: SliverToBoxAdapter(
                    child: HomeHeroCard(
                      item: feed.featured,
                      onPlay: () => _showMessage(
                        context,
                        'This is a preview. Paste a link to start watching.',
                      ),
                    ),
                  ),
                ),
                const SliverToBoxAdapter(
                  child: SizedBox(height: AppSpacing.xl),
                ),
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
