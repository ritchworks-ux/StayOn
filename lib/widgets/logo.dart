import 'package:flutter/material.dart';

enum LogoVariant { mark, wordmark }

/// Direction A logo using the official PNG assets in assets/logo/.
/// Both PNGs are 1536×1024 canvases with whitespace padding.
/// We render the full canvas at the correct scale and clip to the content region.
class Logo extends StatelessWidget {
  const Logo({
    super.key,
    this.variant = LogoVariant.wordmark,
    this.size = 32,
  });

  final LogoVariant variant;

  // [size] is the rendered height of the logo content in logical pixels.
  final double size;

  // Logo content fills ~40% of the PNG canvas height, centered.
  static const double _fillRatio = 0.40;
  // Canvas is 1536×1024 → aspect 1.5:1
  static const double _canvasAspect = 1536 / 1024;

  @override
  Widget build(BuildContext context) {
    // Scale the canvas so content appears at exactly [size] height.
    final canvasH = size / _fillRatio;
    final canvasW = canvasH * _canvasAspect;

    if (variant == LogoVariant.mark) {
      // Render full canvas, clip a [size × size] window centered on it.
      // The mark is centered in the canvas, so this reveals it at full size.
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

    // Wordmark: clip top/bottom whitespace only — let full canvas width show.
    return SizedBox(
      width: canvasW,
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
