import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_icons.dart';
import '../../../../core/theme/app_theme.dart';
import '../reader_settings.dart';

/// Reader controls that stay out of the way until asked for.
class ReaderSettingsSheet extends ConsumerWidget {
  const ReaderSettingsSheet({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(readerSettingsProvider);
    final controller = ref.read(readerSettingsProvider.notifier);
    final colors = context.colors;

    return SafeArea(
      top: false,
      child: FractionallySizedBox(
        heightFactor: 0.88,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.sm,
            AppSpacing.lg,
            AppSpacing.sm,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 4,
                  decoration: BoxDecoration(
                    color: colors.outline,
                    borderRadius: AppRadii.pillRadius,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Reader settings',
                      style: context.textTheme.headlineSmall,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    onPressed: () => Navigator.of(context).maybePop(),
                    icon: const Icon(AppIcons.close),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.only(bottom: AppSpacing.xl),
                  children: [
                    _Section(
                      title: 'Layout',
                      children: [
                        _ChoiceChips<MangaLayout>(
                          values: MangaLayout.values,
                          selected: settings.mangaLayout,
                          label: (value) => value.label,
                          onSelected: controller.setMangaLayout,
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        _ChoiceChips<ReaderFit>(
                          values: ReaderFit.values,
                          selected: settings.fit,
                          label: (value) => value.label,
                          onSelected: controller.setFit,
                        ),
                      ],
                    ),
                    _Section(
                      title: 'Turning pages',
                      children: [
                        _ChoiceChips<ReadingDirection>(
                          values: ReadingDirection.values,
                          selected: settings.direction,
                          label: (value) => value.label,
                          onSelected: controller.setDirection,
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        _ChoiceChips<TapZoneAction>(
                          values: TapZoneAction.values,
                          selected: settings.tapZoneAction,
                          label: (value) => value.label,
                          onSelected: controller.setTapZoneAction,
                        ),
                      ],
                    ),
                    _Section(
                      title: 'Page light',
                      children: [
                        Row(
                          children: [
                            Icon(
                              AppIcons.sun,
                              size: 18,
                              color: colors.textSecondary,
                            ),
                            Expanded(
                              child: Slider(
                                value: settings.brightness,
                                min: 0.4,
                                max: 1,
                                divisions: 12,
                                label:
                                    '${(settings.brightness * 100).round()}%',
                                onChanged: controller.setBrightness,
                              ),
                            ),
                            Icon(
                              AppIcons.moon,
                              size: 18,
                              color: colors.textSecondary,
                            ),
                          ],
                        ),
                        _SwitchRow(
                          title: 'Night pages',
                          subtitle: 'Invert light pages for late reading.',
                          value: settings.nightPages,
                          onChanged: controller.setNightPages,
                        ),
                      ],
                    ),
                    _Section(
                      title: 'Novel reading',
                      children: [
                        _ChoiceChips<NovelTheme>(
                          values: NovelTheme.values,
                          selected: settings.novelTheme,
                          label: (value) => value.label,
                          onSelected: controller.setNovelTheme,
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        _ChoiceChips<NovelMode>(
                          values: NovelMode.values,
                          selected: settings.novelMode,
                          label: (value) => value.label,
                          onSelected: controller.setNovelMode,
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        _ChoiceChips<String>(
                          values: const ['Nunito', 'Merriweather'],
                          selected: settings.novelFontFamily,
                          label: (value) => value,
                          onSelected: controller.setNovelFontFamily,
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        _SliderRow(
                          label: 'Text size',
                          valueLabel: '${settings.novelFontSize.round()} pt',
                          value: settings.novelFontSize,
                          min: 14,
                          max: 28,
                          divisions: 14,
                          onChanged: controller.setNovelFontSize,
                        ),
                        _SliderRow(
                          label: 'Line spacing',
                          valueLabel: settings.novelLineHeight.toStringAsFixed(
                            1,
                          ),
                          value: settings.novelLineHeight,
                          min: 1.3,
                          max: 2.2,
                          divisions: 9,
                          onChanged: controller.setNovelLineHeight,
                        ),
                        _SliderRow(
                          label: 'Margins',
                          valueLabel: '${settings.novelMargin.round()} px',
                          value: settings.novelMargin,
                          min: 12,
                          max: 48,
                          divisions: 12,
                          onChanged: controller.setNovelMargin,
                        ),
                      ],
                    ),
                    _Section(
                      title: 'Reading',
                      children: [
                        _SwitchRow(
                          title: 'Double-tap zoom',
                          subtitle: 'Tap twice to zoom into a page.',
                          value: settings.doubleTapZoom,
                          onChanged: controller.setDoubleTapZoom,
                        ),
                        _SwitchRow(
                          title: 'Preload pages',
                          subtitle: 'Warm the next pages while you read.',
                          value: settings.preloadPages,
                          onChanged: controller.setPreloadPages,
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Align(
                      alignment: Alignment.center,
                      child: TextButton.icon(
                        onPressed: controller.reset,
                        icon: const Icon(AppIcons.arrowClockwise, size: 18),
                        label: const Text('Reset to defaults'),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: AppRadii.cardRadius,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: context.textTheme.titleSmall?.copyWith(
                color: colors.textPrimary,
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            ...children,
          ],
        ),
      ),
    );
  }
}

class _ChoiceChips<T> extends StatelessWidget {
  const _ChoiceChips({
    required this.values,
    required this.selected,
    required this.label,
    required this.onSelected,
  });

  final List<T> values;
  final T selected;
  final String Function(T value) label;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: AppSpacing.xs,
      runSpacing: AppSpacing.xs,
      children: [
        for (final value in values)
          ChoiceChip(
            label: Text(label(value)),
            selected: value == selected,
            onSelected: (_) => onSelected(value),
          ),
      ],
    );
  }
}

class _SliderRow extends StatelessWidget {
  const _SliderRow({
    required this.label,
    required this.valueLabel,
    required this.value,
    required this.min,
    required this.max,
    required this.divisions,
    required this.onChanged,
  });

  final String label;
  final String valueLabel;
  final double value;
  final double min;
  final double max;
  final int divisions;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: context.textTheme.bodySmall?.copyWith(
                  color: colors.textSecondary,
                ),
              ),
            ),
            Text(
              valueLabel,
              style: context.textTheme.labelSmall?.copyWith(
                color: colors.textPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        Slider(
          value: value.clamp(min, max),
          min: min,
          max: max,
          divisions: divisions,
          label: valueLabel,
          onChanged: onChanged,
        ),
      ],
    );
  }
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.xs),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: context.textTheme.bodyMedium?.copyWith(
                    color: colors.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  subtitle,
                  style: context.textTheme.bodySmall?.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Switch(value: value, onChanged: onChanged),
        ],
      ),
    );
  }
}
