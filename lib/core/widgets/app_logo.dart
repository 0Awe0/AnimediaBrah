import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

enum MascotPose {
  happy('animediabrah-logo.svg'),
  loading('mascot-loading.svg'),
  sleepy('mascot-sleepy.svg'),
  sad('mascot-sad.svg'),
  celebrating('mascot-celebrating.svg');

  const MascotPose(this.fileName);
  final String fileName;
}

/// The supplied AnimediaBrah mascot logo, with rounded corners baked in.
class AppLogo extends StatelessWidget {
  const AppLogo({
    super.key,
    this.size = 96,
    this.glow = false,
    this.pose = MascotPose.happy,
  });

  final double size;

  /// Adds a soft accent glow behind the logo (splash, about page).
  final bool glow;
  final MascotPose pose;

  static const String assetPath = 'assets/branding/animediabrah-logo.svg';

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(size * 0.219);

    Widget artwork(MascotPose pose) => SvgPicture.asset(
      'assets/branding/${pose.fileName}',
      width: size,
      height: size,
      excludeFromSemantics: pose != MascotPose.happy,
      semanticsLabel:
          'AnimediaBrah mascot: a smiling open book wearing a '
          'play-button hat',
    );
    final logo = ClipRRect(
      borderRadius: radius,
      child: pose == MascotPose.loading && !context.reduceMotion
          ? TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: AppMotion.gentle,
              builder: (context, progress, child) =>
                  progress > .25 && progress < .8
                  ? artwork(MascotPose.loading)
                  : child!,
              child: ExcludeSemantics(child: artwork(MascotPose.happy)),
            )
          : artwork(pose),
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
