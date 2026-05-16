import 'package:flutter/material.dart';

import 'tokens.dart';

/// Typed color set for a single brightness (light or dark).
/// Widgets read colors via `context.appColors.*` instead of the static
/// `AppColors.*` constants so that dark mode works without changing widget
/// logic beyond the lookup.
class AppColorSet {
  const AppColorSet({
    required this.bg,
    required this.surface,
    required this.surfaceAlt,
    required this.text,
    required this.textMuted,
    required this.primary,
    required this.primaryDark,
    required this.primarySoft,
    required this.accent,
    required this.accentSoft,
    required this.warn,
    required this.blue,
    required this.blueSoft,
    required this.amber,
    required this.amberSoft,
    required this.border,
  });

  final Color bg;
  final Color surface;
  final Color surfaceAlt;
  final Color text;
  final Color textMuted;
  final Color primary;
  final Color primaryDark;
  final Color primarySoft;
  final Color accent;
  final Color accentSoft;
  final Color warn;
  final Color blue;
  final Color blueSoft;
  final Color amber;
  final Color amberSoft;
  final Color border;

  // ── Category helpers ──────────────────────────────────────────────────────

  Color categoryIconColor(String category) {
    final lower = category.toLowerCase();
    if (lower.contains('insurance') || lower.contains('document') ||
        lower.contains('passport') || lower.contains('warranty')) {
      return blue;
    }
    if (lower.contains('medicine') || lower.contains('medical') ||
        lower.contains('health')) {
      return warn;
    }
    if (lower.contains('grocery') || lower.contains('food')) {
      return amber;
    }
    if (lower.contains('subscription') || lower.contains('digital') ||
        lower.contains('bill')) {
      return primary;
    }
    return textMuted;
  }

  Color categoryIconBg(String category) {
    final lower = category.toLowerCase();
    if (lower.contains('insurance') || lower.contains('document') ||
        lower.contains('passport') || lower.contains('warranty')) {
      return blueSoft;
    }
    if (lower.contains('medicine') || lower.contains('medical') ||
        lower.contains('health')) {
      return accentSoft;
    }
    if (lower.contains('grocery') || lower.contains('food')) {
      return amberSoft;
    }
    if (lower.contains('subscription') || lower.contains('digital') ||
        lower.contains('bill')) {
      return primarySoft;
    }
    return surfaceAlt;
  }

  Color statusIconColor(String status) => switch (status.toLowerCase()) {
        'expired' || 'due-soon' => accent,
        'active' => primary,
        _ => textMuted,
      };

  Color statusIconBg(String status) => switch (status.toLowerCase()) {
        'expired' || 'due-soon' => accentSoft,
        'active' => primarySoft,
        _ => surfaceAlt,
      };
}

// ── Singleton instances ───────────────────────────────────────────────────────

const _lightColors = AppColorSet(
  bg: AppColors.bg,
  surface: AppColors.surface,
  surfaceAlt: AppColors.surfaceAlt,
  text: AppColors.text,
  textMuted: AppColors.textMuted,
  primary: AppColors.primary,
  primaryDark: AppColors.primaryDark,
  primarySoft: AppColors.primarySoft,
  accent: AppColors.accent,
  accentSoft: AppColors.accentSoft,
  warn: AppColors.warn,
  blue: AppColors.blue,
  blueSoft: AppColors.blueSoft,
  amber: AppColors.amber,
  amberSoft: AppColors.amberSoft,
  border: AppColors.border,
);

const _darkColors = AppColorSet(
  bg: AppColorsDark.bg,
  surface: AppColorsDark.surface,
  surfaceAlt: AppColorsDark.surfaceAlt,
  text: AppColorsDark.text,
  textMuted: AppColorsDark.textMuted,
  primary: AppColorsDark.primary,
  primaryDark: AppColorsDark.primaryDark,
  primarySoft: AppColorsDark.primarySoft,
  accent: AppColorsDark.accent,
  accentSoft: AppColorsDark.accentSoft,
  warn: AppColorsDark.warn,
  blue: AppColorsDark.blue,
  blueSoft: AppColorsDark.blueSoft,
  amber: AppColorsDark.amber,
  amberSoft: AppColorsDark.amberSoft,
  border: AppColorsDark.border,
);

// ── BuildContext extension ────────────────────────────────────────────────────

extension AppColorsX on BuildContext {
  bool get isDark => Theme.of(this).brightness == Brightness.dark;
  AppColorSet get appColors => isDark ? _darkColors : _lightColors;
}
