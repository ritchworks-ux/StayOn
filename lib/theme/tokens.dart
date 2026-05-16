import 'package:flutter/material.dart';

abstract final class AppColors {
  // Backgrounds
  static const bg = Color(0xFFFAF6EE);
  static const surface = Color(0xFFFFFFFF);
  static const surfaceAlt = Color(0xFFF1EDE2);

  // Text
  static const text = Color(0xFF162820);
  static const textMuted = Color(0xFF5C6961);

  // Brand greens
  static const primary = Color(0xFF1F6F3E);
  static const primaryDark = Color(0xFF0F3A1F);
  static const primarySoft = Color(0xFFE4F0E0);

  // Accent / urgency coral
  static const accent = Color(0xFFE8754E);
  static const accentSoft = Color(0xFFFBE6DC);
  static const warn = Color(0xFFE8754E);

  // Blue (document / insurance)
  static const blue = Color(0xFF3A6FB6);
  static const blueSoft = Color(0xFFE2EBF6);

  // Amber (grocery / food)
  static const amber = Color(0xFFC68B23);
  static const amberSoft = Color(0xFFFBEFD3);

  // Border — rgba(20,40,30,0.08)
  static const border = Color(0x1414281E);
}

abstract final class AppColorsDark {
  // Backgrounds
  static const bg = Color(0xFF0C1410);
  static const surface = Color(0xFF16201C);
  static const surfaceAlt = Color(0xFF1C2A24);

  // Text
  static const text = Color(0xFFEBF5EC);
  static const textMuted = Color(0xFF7FA899);

  // Brand greens (primary unchanged, primaryDark inverted for dark bg)
  static const primary = Color(0xFF1F6F3E);
  static const primaryDark = Color(0xFF6FD99E);
  static const primarySoft = Color(0xFF1A3522);

  // Accent / urgency coral (unchanged)
  static const accent = Color(0xFFE8754E);
  static const accentSoft = Color(0xFF3D2416);
  static const warn = Color(0xFFE8754E);

  // Blue (unchanged)
  static const blue = Color(0xFF3A6FB6);
  static const blueSoft = Color(0xFF1A2B40);

  // Amber (unchanged)
  static const amber = Color(0xFFC68B23);
  static const amberSoft = Color(0xFF3B2C0E);

  // Border — rgba(235,245,236,0.12)
  static const border = Color(0x1FEBF5EC);
}

abstract final class AppSpacing {
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 22.0;
  static const xxl = 32.0;
  static const screenH = 22.0;
}

abstract final class AppRadius {
  static const sm = Radius.circular(8);
  static const md = Radius.circular(16);
  static const lg = Radius.circular(22);
  static const pill = Radius.circular(999);
  static const iconTile = Radius.circular(12);

  static const smBorder = BorderRadius.all(sm);
  static const mdBorder = BorderRadius.all(md);
  static const lgBorder = BorderRadius.all(lg);
  static const pillBorder = BorderRadius.all(pill);
  static const iconTileBorder = BorderRadius.all(iconTile);
}

abstract final class AppShadow {
  // rgba(20,40,30,0.08) / rgba(20,40,30,0.04)
  static const card = [
    BoxShadow(
      color: Color(0x1414281E),
      blurRadius: 32,
      offset: Offset(0, 8),
    ),
    BoxShadow(
      color: Color(0x0A14281E),
      blurRadius: 2,
      offset: Offset(0, 1),
    ),
  ];

  // rgba(31,111,62,0.33)
  static const fab = [
    BoxShadow(
      color: Color(0x541F6F3E),
      blurRadius: 18,
      offset: Offset(0, 8),
    ),
  ];

  // rgba(20,40,30,0.12)
  static const sticker = [
    BoxShadow(
      color: Color(0x1E14281E),
      blurRadius: 30,
      offset: Offset(0, 12),
    ),
  ];
}

// Status color helpers (mirrors DESIGN_TOKENS.md § Status colors)
abstract final class AppStatusColors {
  static Color iconColor(String status) => switch (status.toLowerCase()) {
        'expired' || 'due-soon' => AppColors.accent,
        'active' => AppColors.primary,
        _ => AppColors.textMuted,
      };

  static Color iconBg(String status) => switch (status.toLowerCase()) {
        'expired' || 'due-soon' => AppColors.accentSoft,
        'active' => AppColors.primarySoft,
        _ => AppColors.surfaceAlt,
      };
}

// Category color helpers (mirrors DESIGN_TOKENS.md § Category color mapping)
abstract final class AppCategoryColors {
  static Color iconColor(String category) {
    final lower = category.toLowerCase();
    if (lower.contains('insurance') || lower.contains('document') ||
        lower.contains('passport') || lower.contains('warranty')) {
      return AppColors.blue;
    }
    if (lower.contains('medicine') || lower.contains('medical') ||
        lower.contains('health')) {
      return AppColors.warn;
    }
    if (lower.contains('grocery') || lower.contains('food')) {
      return AppColors.amber;
    }
    if (lower.contains('subscription') || lower.contains('digital') ||
        lower.contains('bill')) {
      return AppColors.primary;
    }
    return AppColors.textMuted;
  }

  static Color iconBg(String category) {
    final lower = category.toLowerCase();
    if (lower.contains('insurance') || lower.contains('document') ||
        lower.contains('passport') || lower.contains('warranty')) {
      return AppColors.blueSoft;
    }
    if (lower.contains('medicine') || lower.contains('medical') ||
        lower.contains('health')) {
      return AppColors.accentSoft;
    }
    if (lower.contains('grocery') || lower.contains('food')) {
      return AppColors.amberSoft;
    }
    if (lower.contains('subscription') || lower.contains('digital') ||
        lower.contains('bill')) {
      return AppColors.primarySoft;
    }
    return AppColors.surfaceAlt;
  }
}
