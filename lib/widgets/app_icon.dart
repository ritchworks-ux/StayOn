import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

// The canonical icon names mirror the Icon object in design/screens.jsx.
// Add new names here as the icon set grows.
enum AppIconName {
  home,
  calendar,
  bell,
  family,
  plus,
  shield,
  pill,
  cart,
  doc,
  clip,
  camera,
  cloud,
  refresh,
  check,
  chevron,
  hourglass,
  pie,
  wifi,
}

class AppIcon extends StatelessWidget {
  const AppIcon(
    this.name, {
    super.key,
    this.color,
    this.size = 22,
  });

  final AppIconName name;
  final Color? color;
  final double size;

  static String _assetPath(AppIconName name) =>
      'assets/icons/${name.name}.svg';

  @override
  Widget build(BuildContext context) {
    final resolvedColor = color ?? IconTheme.of(context).color;
    return SvgPicture.asset(
      _assetPath(name),
      width: size,
      height: size,
      colorFilter: resolvedColor != null
          ? ColorFilter.mode(resolvedColor, BlendMode.srcIn)
          : null,
    );
  }
}
