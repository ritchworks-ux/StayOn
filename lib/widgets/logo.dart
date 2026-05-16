import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../theme/app_colors_ext.dart';

enum LogoVariant { mark, wordmark }

/// Direction A logo using the official PNG assets in assets/logo/.
/// Both PNGs are 1536×1024 canvases with whitespace padding.
/// We render the full canvas at the correct scale and clip to the content region.
class Logo extends StatelessWidget {
  const Logo({super.key, this.variant = LogoVariant.wordmark, this.size = 32});

  final LogoVariant variant;

  // [size] is the rendered height of the logo content in logical pixels.
  final double size;

  // Logo content fills ~40% of the PNG canvas height, centered.
  static const double _fillRatio = 0.40;
  // Canvas is 1536×1024 → aspect 1.5:1
  static const double _canvasAspect = 1536 / 1024;
  // The full-canvas logo content spans ~75% of canvas width
  static const double _contentWidthFraction = 0.75;

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;

    // Scale the canvas so content appears at exactly [size] height.
    final canvasH = size / _fillRatio;
    final canvasW = canvasH * _canvasAspect;

    if (variant == LogoVariant.mark) {
      // Render full canvas, clip a [size × size] window centered on it.
      return SizedBox(
        width: size,
        height: size,
        child: ClipRect(
          child: OverflowBox(
            alignment: Alignment.center,
            minWidth: 0,
            minHeight: 0,
            maxWidth: canvasW,
            maxHeight: canvasH,
            child: Image.asset(
              'assets/logo/StayOn logo without StayOn.png',
              width: canvasW,
              height: canvasH,
              fit: BoxFit.fill,
              filterQuality: FilterQuality.high,
            ),
          ),
        ),
      );
    }

    // Wordmark — dark mode: mark + "StayOn" text (no dark PNG asset needed)
    if (isDark) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Logo(variant: LogoVariant.mark, size: size),
          SizedBox(width: size * 0.3),
          Text(
            'StayOn',
            style: GoogleFonts.nunito(
              fontSize: size * 0.65,
              fontWeight: FontWeight.w800,
              color: context.appColors.text,
              letterSpacing: -0.02 * size * 0.65,
              height: 1.0,
            ),
          ),
        ],
      );
    }

    // Wordmark light mode: full logo PNG (mascot + StayOn text)
    // Content spans ~75% of canvas width → clip to that width
    final wordmarkW = canvasW * _contentWidthFraction;
    return SizedBox(
      width: wordmarkW,
      height: size,
      child: ClipRect(
        child: OverflowBox(
          alignment: Alignment.center,
          minWidth: 0,
          minHeight: 0,
          maxWidth: canvasW,
          maxHeight: canvasH,
          child: Image.asset(
            'assets/logo/StayOn logo.png',
            width: canvasW,
            height: canvasH,
            fit: BoxFit.fill,
            filterQuality: FilterQuality.high,
          ),
        ),
      ),
    );
  }
}
