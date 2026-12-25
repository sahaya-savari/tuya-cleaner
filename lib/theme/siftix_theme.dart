import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Single constant so the display name can be changed globally in one edit.
const String kAppName = 'Tuya';
const String kAppTagline = 'Clean storage across every device';

class SiftixColors {
  static const Color canvas = Color(0xFFF3F2EE);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surfaceSoft = Color(0xFFF8F7F4);
  static const Color surfaceMuted = Color(0xFFEAE8E3);

  static const Color ink = Color(0xFF1A1A1A);
  static const Color inkSecondary = Color(0xFF5C5B57);
  static const Color muted = Color(0xFF8C8B86);
  static const Color mutedLight = Color(0xFFB5B4AE);

  static const Color border = Color(0xFFE5E3DD);
  static const Color divider = Color(0xFFECEAE5);

  static const Color orange = Color(0xFFF97316);
  static const Color orangeSoft = Color(0xFFFFF1E6);
  static const Color green = Color(0xFF16A34A);
  static const Color greenBright = Color(0xFF22C55E);
  static const Color greenSoft = Color(0xFFE6F9ED);
  static const Color blueSoft = Color(0xFFEBF3FF);
  static const Color blue = Color(0xFF2563EB);
  static const Color danger = Color(0xFFDC2626);
  static const Color dangerSoft = Color(0xFFFEE2E2);
}

class SiftixRadii {
  static const double card = 22;
  static const double cardSm = 18;
  static const double pill = 999;
  static const double button = 14;
}

class SiftixShadows {
  static List<BoxShadow> card = [
    BoxShadow(
      color: const Color(0xFF1A1A1A).withValues(alpha: 0.04),
      blurRadius: 18,
      offset: const Offset(0, 6),
    ),
  ];

  static List<BoxShadow> floatingNav = [
    BoxShadow(
      color: const Color(0xFF1A1A1A).withValues(alpha: 0.09),
      blurRadius: 28,
      offset: const Offset(0, 10),
    ),
  ];
}

class SiftixTheme {
  static ThemeData light() {
    final fontFamily = GoogleFonts.plusJakartaSans().fontFamily;
    final baseTextTheme = ThemeData.light().textTheme;

    return ThemeData(
      useMaterial3: true,
      fontFamily: fontFamily,
      scaffoldBackgroundColor: SiftixColors.canvas,
      colorScheme: ColorScheme.fromSeed(
        seedColor: SiftixColors.ink,
        brightness: Brightness.light,
        surface: SiftixColors.surface,
        primary: SiftixColors.ink,
        secondary: SiftixColors.orange,
      ),
      textTheme: baseTextTheme.copyWith(
        headlineMedium: baseTextTheme.headlineMedium?.copyWith(
          fontFamily: fontFamily,
          color: SiftixColors.ink,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.6,
          fontSize: 24,
        ),
        titleLarge: baseTextTheme.titleLarge?.copyWith(
          fontFamily: fontFamily,
          color: SiftixColors.ink,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.35,
          fontSize: 18,
        ),
        titleMedium: baseTextTheme.titleMedium?.copyWith(
          fontFamily: fontFamily,
          color: SiftixColors.ink,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.2,
          fontSize: 15,
        ),
        bodyMedium: baseTextTheme.bodyMedium?.copyWith(
          fontFamily: fontFamily,
          color: SiftixColors.inkSecondary,
          fontSize: 13.5,
          height: 1.4,
        ),
        bodySmall: baseTextTheme.bodySmall?.copyWith(
          fontFamily: fontFamily,
          color: SiftixColors.muted,
          fontSize: 12,
        ),
        labelLarge: baseTextTheme.labelLarge?.copyWith(
          fontFamily: fontFamily,
          color: SiftixColors.ink,
          fontWeight: FontWeight.w600,
          fontSize: 13,
        ),
      ),
      splashFactory: InkRipple.splashFactory,
    );
  }
}

String formatBytes(int mb) {
  if (mb >= 1024) {
    final gb = mb / 1024;
    return '${gb.toStringAsFixed(gb >= 10 ? 1 : 2)} GB';
  }
  return '$mb MB';
}
