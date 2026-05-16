import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'tokens.dart';

class StayOnTheme {
  // Compat aliases — keep old names so existing call-sites compile unchanged.
  static const Color primaryGreen = AppColors.primary;
  static const Color secondaryBlue = AppColors.blue;
  static const Color accentYellow = AppColors.accent;
  static const Color errorRed = Color(0xFFFF8A7A);
  static const Color backgroundLight = AppColors.bg;
  static const Color textMain = AppColors.text;

  static TextTheme _nunitoTextTheme() {
    return GoogleFonts.nunitoTextTheme(
      const TextTheme(
        // Display — screen titles (28pt / 800 / -0.02em)
        displayLarge: TextStyle(
          fontSize: 28,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.56, // -0.02em × 28
          color: AppColors.text,
          height: 1.1,
        ),
        // H1 — greeting name (26pt / 800 / -0.01em)
        displayMedium: TextStyle(
          fontSize: 26,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.26,
          color: AppColors.text,
          height: 1.1,
        ),
        // H2 — stat value (22pt / 800)
        displaySmall: TextStyle(
          fontSize: 22,
          fontWeight: FontWeight.w800,
          color: AppColors.text,
          height: 1.0,
        ),
        // H3 — card title / section head (17pt / 700 / -0.01em)
        headlineMedium: TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.17,
          color: AppColors.text,
        ),
        headlineSmall: TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w700,
          color: AppColors.text,
        ),
        // Body (14pt / 600)
        bodyLarge: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: AppColors.text,
        ),
        // Body secondary (14pt / 500)
        bodyMedium: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w500,
          color: AppColors.text,
        ),
        // Meta (12pt / 500)
        bodySmall: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w500,
          color: AppColors.textMuted,
        ),
        // Eyebrow label (11pt / 500 / 0.04em / uppercase)
        labelLarge: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w500,
          letterSpacing: 0.44, // 0.04em × 11
          color: AppColors.textMuted,
        ),
        // Status / tab label (10.5pt / 600)
        labelMedium: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w600,
          color: AppColors.textMuted,
        ),
        labelSmall: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w600,
          color: AppColors.textMuted,
        ),
      ),
    );
  }

  static ThemeData get lightTheme {
    final textTheme = _nunitoTextTheme();

    final colorScheme = ColorScheme(
      brightness: Brightness.light,
      primary: AppColors.primary,
      onPrimary: Colors.white,
      primaryContainer: AppColors.primarySoft,
      onPrimaryContainer: AppColors.primaryDark,
      secondary: AppColors.accent,
      onSecondary: Colors.white,
      secondaryContainer: AppColors.accentSoft,
      onSecondaryContainer: AppColors.text,
      error: errorRed,
      onError: Colors.white,
      surface: AppColors.surface,
      onSurface: AppColors.text,
      surfaceContainerHighest: AppColors.surfaceAlt,
      outline: AppColors.border,
      outlineVariant: AppColors.border,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: AppColors.bg,
      textTheme: textTheme,

      appBarTheme: AppBarTheme(
        backgroundColor: AppColors.bg,
        foregroundColor: AppColors.text,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: GoogleFonts.nunito(
          fontSize: 17,
          fontWeight: FontWeight.w700,
          color: AppColors.text,
          letterSpacing: -0.17,
        ),
      ),

      cardTheme: CardThemeData(
        color: AppColors.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: const RoundedRectangleBorder(
          borderRadius: AppRadius.mdBorder,
          side: BorderSide(color: AppColors.border),
        ),
        shadowColor: Colors.transparent,
      ),

      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.surface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.lg,
        ),
        labelStyle: GoogleFonts.nunito(
          fontSize: 11,
          fontWeight: FontWeight.w500,
          letterSpacing: 0.44,
          color: AppColors.textMuted,
        ),
        hintStyle: GoogleFonts.nunito(
          color: AppColors.textMuted,
          fontWeight: FontWeight.w500,
        ),
        border: OutlineInputBorder(
          borderRadius: AppRadius.mdBorder,
          borderSide: const BorderSide(color: AppColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: AppRadius.mdBorder,
          borderSide: const BorderSide(color: AppColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: AppRadius.mdBorder,
          borderSide: const BorderSide(color: AppColors.primary, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: AppRadius.mdBorder,
          borderSide: const BorderSide(color: errorRed),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: AppRadius.mdBorder,
          borderSide: const BorderSide(color: errorRed, width: 2),
        ),
      ),

      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          elevation: 0,
          minimumSize: const Size.fromHeight(56),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.xxl,
            vertical: AppSpacing.lg + 2,
          ),
          shape: const RoundedRectangleBorder(
            borderRadius: AppRadius.pillBorder,
          ),
          textStyle: GoogleFonts.nunito(
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),

      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.primary,
          textStyle: GoogleFonts.nunito(
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),

      chipTheme: ChipThemeData(
        backgroundColor: AppColors.surfaceAlt,
        labelStyle: GoogleFonts.nunito(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: AppColors.textMuted,
        ),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.xs,
        ),
        shape: const StadiumBorder(),
        side: BorderSide.none,
      ),

      dividerTheme: const DividerThemeData(
        color: AppColors.border,
        thickness: 1,
        space: 0,
      ),

      datePickerTheme: DatePickerThemeData(
        backgroundColor: AppColors.surface,
        headerBackgroundColor: AppColors.primary,
        headerForegroundColor: Colors.white,
        todayForegroundColor: WidgetStateProperty.all(AppColors.primary),
        todayBorder: const BorderSide(color: AppColors.primary),
        dayForegroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return Colors.white;
          return AppColors.text;
        }),
        dayBackgroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return AppColors.primary;
          return null;
        }),
        shape: const RoundedRectangleBorder(
          borderRadius: AppRadius.lgBorder,
        ),
      ),

      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: AppColors.surface,
        selectedItemColor: AppColors.primary,
        unselectedItemColor: AppColors.textMuted,
        selectedLabelStyle: GoogleFonts.nunito(
          fontSize: 10.5,
          fontWeight: FontWeight.w600,
        ),
        unselectedLabelStyle: GoogleFonts.nunito(
          fontSize: 10.5,
          fontWeight: FontWeight.w600,
        ),
        elevation: 0,
        showSelectedLabels: true,
        showUnselectedLabels: true,
        type: BottomNavigationBarType.fixed,
      ),
    );
  }

  static ThemeData get light => lightTheme;

  static ThemeData get darkTheme {
    final textTheme = GoogleFonts.nunitoTextTheme(
      const TextTheme(
        displayLarge: TextStyle(fontSize: 28, fontWeight: FontWeight.w800, letterSpacing: -0.56, color: AppColorsDark.text, height: 1.1),
        displayMedium: TextStyle(fontSize: 26, fontWeight: FontWeight.w800, letterSpacing: -0.26, color: AppColorsDark.text, height: 1.1),
        displaySmall: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: AppColorsDark.text, height: 1.0),
        headlineMedium: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, letterSpacing: -0.17, color: AppColorsDark.text),
        headlineSmall: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColorsDark.text),
        bodyLarge: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppColorsDark.text),
        bodyMedium: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: AppColorsDark.text),
        bodySmall: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: AppColorsDark.textMuted),
        labelLarge: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, letterSpacing: 0.44, color: AppColorsDark.textMuted),
        labelMedium: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: AppColorsDark.textMuted),
        labelSmall: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: AppColorsDark.textMuted),
      ),
    );

    const colorScheme = ColorScheme(
      brightness: Brightness.dark,
      primary: AppColorsDark.primary,
      onPrimary: Colors.white,
      primaryContainer: AppColorsDark.primarySoft,
      onPrimaryContainer: AppColorsDark.primaryDark,
      secondary: AppColorsDark.accent,
      onSecondary: Colors.white,
      secondaryContainer: AppColorsDark.accentSoft,
      onSecondaryContainer: AppColorsDark.text,
      error: errorRed,
      onError: Colors.white,
      surface: AppColorsDark.surface,
      onSurface: AppColorsDark.text,
      surfaceContainerHighest: AppColorsDark.surfaceAlt,
      outline: AppColorsDark.border,
      outlineVariant: AppColorsDark.border,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: AppColorsDark.bg,
      textTheme: textTheme,

      appBarTheme: AppBarTheme(
        backgroundColor: AppColorsDark.bg,
        foregroundColor: AppColorsDark.text,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: GoogleFonts.nunito(
          fontSize: 17,
          fontWeight: FontWeight.w700,
          color: AppColorsDark.text,
          letterSpacing: -0.17,
        ),
      ),

      cardTheme: CardThemeData(
        color: AppColorsDark.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: const RoundedRectangleBorder(
          borderRadius: AppRadius.mdBorder,
          side: BorderSide(color: AppColorsDark.border),
        ),
        shadowColor: Colors.transparent,
      ),

      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColorsDark.surface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.lg,
        ),
        labelStyle: GoogleFonts.nunito(
          fontSize: 11,
          fontWeight: FontWeight.w500,
          letterSpacing: 0.44,
          color: AppColorsDark.textMuted,
        ),
        hintStyle: GoogleFonts.nunito(
          color: AppColorsDark.textMuted,
          fontWeight: FontWeight.w500,
        ),
        border: OutlineInputBorder(
          borderRadius: AppRadius.mdBorder,
          borderSide: const BorderSide(color: AppColorsDark.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: AppRadius.mdBorder,
          borderSide: const BorderSide(color: AppColorsDark.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: AppRadius.mdBorder,
          borderSide: const BorderSide(color: AppColorsDark.primary, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: AppRadius.mdBorder,
          borderSide: const BorderSide(color: errorRed),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: AppRadius.mdBorder,
          borderSide: const BorderSide(color: errorRed, width: 2),
        ),
      ),

      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColorsDark.primary,
          foregroundColor: Colors.white,
          elevation: 0,
          minimumSize: const Size.fromHeight(56),
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xxl, vertical: AppSpacing.lg + 2),
          shape: const RoundedRectangleBorder(borderRadius: AppRadius.pillBorder),
          textStyle: GoogleFonts.nunito(fontSize: 15, fontWeight: FontWeight.w700),
        ),
      ),

      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColorsDark.primary,
          textStyle: GoogleFonts.nunito(fontSize: 13, fontWeight: FontWeight.w600),
        ),
      ),

      chipTheme: ChipThemeData(
        backgroundColor: AppColorsDark.surfaceAlt,
        labelStyle: GoogleFonts.nunito(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: AppColorsDark.textMuted,
        ),
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.xs),
        shape: const StadiumBorder(),
        side: BorderSide.none,
      ),

      dividerTheme: const DividerThemeData(
        color: AppColorsDark.border,
        thickness: 1,
        space: 0,
      ),

      datePickerTheme: DatePickerThemeData(
        backgroundColor: AppColorsDark.surface,
        headerBackgroundColor: AppColorsDark.primary,
        headerForegroundColor: Colors.white,
        todayForegroundColor: WidgetStateProperty.all(AppColorsDark.primary),
        todayBorder: const BorderSide(color: AppColorsDark.primary),
        dayForegroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return Colors.white;
          return AppColorsDark.text;
        }),
        dayBackgroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return AppColorsDark.primary;
          return null;
        }),
        shape: const RoundedRectangleBorder(borderRadius: AppRadius.lgBorder),
      ),

      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: AppColorsDark.surface,
        selectedItemColor: AppColorsDark.primary,
        unselectedItemColor: AppColorsDark.textMuted,
        selectedLabelStyle: GoogleFonts.nunito(fontSize: 10.5, fontWeight: FontWeight.w600),
        unselectedLabelStyle: GoogleFonts.nunito(fontSize: 10.5, fontWeight: FontWeight.w600),
        elevation: 0,
        showSelectedLabels: true,
        showUnselectedLabels: true,
        type: BottomNavigationBarType.fixed,
      ),
    );
  }
}
