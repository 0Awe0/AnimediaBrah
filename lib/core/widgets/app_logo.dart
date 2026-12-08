import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// The supplied AnimediaBrah mascot logo, with rounded corners baked in.
class AppLogo extends StatelessWidget {
  const AppLogo({super.key, this.size = 96, this.glow = false});

  final double size;

  /// Adds a soft accent glow behind the logo (splash, about page).
  final bool glow;

  static const String assetPath = 'assets/branding/animediabrah-logo.svg';

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(size * 0.219);

    final logo = ClipRRect(
      borderRadius: radius,
      child: SvgPicture.asset(
        assetPath,
        width: size,
        height: size,
        semanticsLabel:
            'AnimediaBrah mascot: a smiling open book wearing a '
            'play-button hat',
      ),
    );

    if (!glow) {
      return logo;
    }

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: [
          BoxShadow(
            color: context.colors.primary.withValues(alpha: 0.28),
            blurRadius: size * 0.42,
            spreadRadius: size * 0.02,
          ),
        ],
      ),
      child: logo,
    );
  }
}
