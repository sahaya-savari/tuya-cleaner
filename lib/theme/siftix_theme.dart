import 'package:flutter/material.dart';

/// Single constant so the display name can be changed globally in one edit.
const String kAppName = 'Tuya';

class SiftixColors {
  static const Color canvas = Color(0xFFF4F3EF);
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
  static const String displayFontFamily = 'SpaceGrotesk';
  static const String bodyFontFamily = 'PlusJakartaSans';

  static const List<FontFeature> tabularNumbers = [
    FontFeature.tabularFigures(),
  ];

  static ThemeData light() {
    final baseTextTheme = ThemeData.light().textTheme;

    return ThemeData(
      useMaterial3: true,
      fontFamily: bodyFontFamily,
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
          fontFamily: displayFontFamily,
          color: SiftixColors.ink,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.6,
          fontSize: 25,
          height: 1.15,
        ),
        titleLarge: baseTextTheme.titleLarge?.copyWith(
          fontFamily: displayFontFamily,
          color: SiftixColors.ink,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.35,
          fontSize: 18,
          height: 1.2,
        ),
        titleMedium: baseTextTheme.titleMedium?.copyWith(
          fontFamily: bodyFontFamily,
          color: SiftixColors.ink,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.2,
          fontSize: 15,
        ),
        bodyMedium: baseTextTheme.bodyMedium?.copyWith(
          fontFamily: bodyFontFamily,
          color: SiftixColors.inkSecondary,
          fontSize: 13.5,
          height: 1.4,
        ),
        bodySmall: baseTextTheme.bodySmall?.copyWith(
          fontFamily: bodyFontFamily,
          color: SiftixColors.muted,
          fontSize: 12,
        ),
        labelLarge: baseTextTheme.labelLarge?.copyWith(
          fontFamily: bodyFontFamily,
          color: SiftixColors.ink,
          fontWeight: FontWeight.w600,
          fontSize: 13,
        ),
      ),
      splashFactory: InkRipple.splashFactory,
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return Colors.white;
          return SiftixColors.muted;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return SiftixColors.green;
          return SiftixColors.surfaceMuted;
        }),
        trackOutlineColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return Colors.transparent;
          return SiftixColors.border;
        }),
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
        },
      ),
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

/// Converts `/storage/emulated/0/Pictures/Telegram/a.jpg` into `Pictures/Telegram/a.jpg`
/// so folder names remain visible on narrow screens.
String relativeStoragePath(String fullPath, {bool folderOnly = false}) {
  var p = fullPath.replaceAll('\\', '/');
  for (final prefix in const ['/storage/emulated/0/', '/sdcard/']) {
    if (p.startsWith(prefix)) {
      p = p.substring(prefix.length);
      break;
    }
  }
  if (!folderOnly) return p;
  final slash = p.lastIndexOf('/');
  if (slash <= 0) return p;
  return p.substring(0, slash);
}

/// Shortens long filenames in the middle so the file extension stays readable.
String middleEllipsisFilename(String nameOrPath, {int maxChars = 26}) {
  final normalized = nameOrPath.replaceAll('\\', '/');
  final name = normalized.contains('/')
      ? normalized.split('/').last
      : normalized;
  if (name.length <= maxChars || maxChars < 10) return name;
  final dot = name.lastIndexOf('.');
  final hasExt = dot > 0 && dot >= name.length - 8;
  final ext = hasExt ? name.substring(dot) : '';
  final base = hasExt ? name.substring(0, dot) : name;
  final tailLen = (ext.length + 5).clamp(5, maxChars - 5);
  final headLen = (maxChars - tailLen - 1).clamp(4, base.length);
  final tailBaseLen = (tailLen - ext.length).clamp(0, base.length - headLen);
  if (headLen + tailBaseLen >= base.length) return name;
  return '${base.substring(0, headLen)}…${base.substring(base.length - tailBaseLen)}$ext';
}
