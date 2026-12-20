import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// A pane of glass: blurs and saturates what is behind it, with a thin
/// specular rim (light hits the top edge) and a soft shadow underneath.
///
/// [tint] carries the app identity; keep it translucent so the content
/// behind still reads through.
class GlassSurface extends StatelessWidget {
  const GlassSurface({
    required this.child,
    this.borderRadius = const BorderRadius.all(Radius.circular(999)),
    this.tint,
    this.blur = 18,
    this.shadow = true,
    super.key,
  });

  final Widget child;
  final BorderRadius borderRadius;

  /// Fill over the blurred backdrop. Defaults to the theme surface at 55%.
  final Color? tint;
  final double blur;
  final bool shadow;

  /// Saturation boost of the backdrop, like the system material.
  static const List<double> _saturate = <double>[
    1.5, -0.4, -0.1, 0, 0, //
    -0.15, 1.35, -0.2, 0, 0, //
    -0.15, -0.4, 1.55, 0, 0, //
    0, 0, 0, 1, 0, //
  ];

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final fill = tint ??
        Theme.of(context).colorScheme.surface.withValues(alpha: dark ? 0.50 : 0.62);
    final rim = Colors.white.withValues(alpha: dark ? 0.22 : 0.70);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: borderRadius,
        boxShadow: shadow
            ? [
                BoxShadow(
                  color: Colors.black.withValues(alpha: dark ? 0.40 : 0.14),
                  blurRadius: 28,
                  offset: const Offset(0, 10),
                ),
              ]
            : null,
      ),
      child: ClipRRect(
        borderRadius: borderRadius,
        child: BackdropFilter(
          filter: ui.ImageFilter.compose(
            outer: const ui.ColorFilter.matrix(_saturate),
            inner: ui.ImageFilter.blur(sigmaX: blur, sigmaY: blur),
          ),
          child: ColoredBox(
            color: fill,
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: borderRadius,
                border: Border.all(color: rim, width: 0.8),
                // Gradient hides the color in a BoxDecoration: fill sits in
                // the ColoredBox above, the sheen goes here.
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.white.withValues(alpha: dark ? 0.10 : 0.28),
                    Colors.white.withValues(alpha: 0),
                  ],
                ),
              ),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}
