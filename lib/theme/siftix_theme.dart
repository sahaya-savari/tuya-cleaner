import 'package:material_ui/material_ui.dart';

/// Single constant so the display name can be changed globally in one edit.
const String kAppName = 'Tuya';

class SiftixColors {
  static const Color canvas = Color(0xFFF4F3EF);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surfaceSoft = Color(0xFFF8F7F4);
  static const Color surfaceMuted = Color(0xFFEAE8E3);

  static const Color ink = Color(0xFF1A1A1A);
  static const Color inkSecondary = Color(0xFF4A4945);
  static const Color muted = Color(0xFF5E5D58);
  static const Color mutedLight = Color(0xFF706F6A);

  static const Color border = Color(0xFFE5E3DD);
  static const Color divider = Color(0xFFECEAE5);

  static const Color orange = Color(0xFFC2410C);
  static const Color orangeSoft = Color(0xFFFFF1E6);
  static const Color green = Color(0xFF15803D);
  static const Color greenBright = Color(0xFF22C55E);
  static const Color greenSoft = Color(0xFFE6F9ED);
  static const Color blueSoft = Color(0xFFEBF3FF);
  static const Color blue = Color(0xFF2563EB);
  static const Color danger = Color(0xFFB91C1C);
  static const Color dangerSoft = Color(0xFFFEE2E2);
}

/// Picks readable text for a filled color in either appearance theme.
Color contrastForeground(Color background) =>
    background.computeLuminance() >= 0.179 ? Colors.black : Colors.white;

class SiftixRadii {
  static const double card = 22;
  static const double cardSm = 18;
  static const double pill = 999;
  static const double button = 14;
}

class SiftixSpacing {
  const SiftixSpacing._();

  static const double xxs = 4;
  static const double xs = 8;
  static const double sm = 8;
  static const double md = 16;
  static const double lg = 24;
  static const double xl = 32;
  static const double screen = 24;
  static const double minTouchTarget = 48;
}

@immutable
class SiftixPalette extends ThemeExtension<SiftixPalette> {
  const SiftixPalette({
    required this.canvas,
    required this.surface,
    required this.surfaceSoft,
    required this.surfaceMuted,
    required this.ink,
    required this.inkSecondary,
    required this.muted,
    required this.mutedLight,
    required this.border,
    required this.divider,
    required this.orange,
    required this.orangeSoft,
    required this.green,
    required this.greenBright,
    required this.greenSoft,
    required this.blueSoft,
    required this.blue,
    required this.danger,
    required this.dangerSoft,
  });

  final Color canvas, surface, surfaceSoft, surfaceMuted;
  final Color ink, inkSecondary, muted, mutedLight, border, divider;
  final Color orange, orangeSoft, green, greenBright, greenSoft;
  final Color blueSoft, blue, danger, dangerSoft;

  static SiftixPalette of(BuildContext context) =>
      Theme.of(context).extension<SiftixPalette>() ?? light;

  static const light = SiftixPalette(
    canvas: Color(0xFFF4F3EF),
    surface: Color(0xFFFFFFFF),
    surfaceSoft: Color(0xFFF8F7F4),
    surfaceMuted: Color(0xFFEAE8E3),
    ink: Color(0xFF1A1A1A),
    inkSecondary: Color(0xFF4A4945),
    muted: Color(0xFF5E5D58),
    mutedLight: Color(0xFF706F6A),
    border: Color(0xFFE5E3DD),
    divider: Color(0xFFECEAE5),
    orange: Color(0xFFC2410C),
    orangeSoft: Color(0xFFFFF1E6),
    green: Color(0xFF15803D),
    greenBright: Color(0xFF22C55E),
    greenSoft: Color(0xFFE6F9ED),
    blueSoft: Color(0xFFEBF3FF),
    blue: Color(0xFF2563EB),
    danger: Color(0xFFB91C1C),
    dangerSoft: Color(0xFFFEE2E2),
  );

  static const dark = SiftixPalette(
    canvas: Color(0xFF111210),
    surface: Color(0xFF1B1C19),
    surfaceSoft: Color(0xFF22231F),
    surfaceMuted: Color(0xFF30312C),
    ink: Color(0xFFF4F3EF),
    inkSecondary: Color(0xFFD0CFC8),
    muted: Color(0xFFB4B2AA),
    mutedLight: Color(0xFF99978F),
    border: Color(0xFF373832),
    divider: Color(0xFF2D2E29),
    orange: Color(0xFFFFA46C),
    orangeSoft: Color(0xFF39271D),
    green: Color(0xFF5AD18A),
    greenBright: Color(0xFF71E39E),
    greenSoft: Color(0xFF1C3425),
    blueSoft: Color(0xFF202B3B),
    blue: Color(0xFF86B4FF),
    danger: Color(0xFFFF7777),
    dangerSoft: Color(0xFF3B2222),
  );

  @override
  SiftixPalette copyWith({
    Color? canvas,
    Color? surface,
    Color? surfaceSoft,
    Color? surfaceMuted,
    Color? ink,
    Color? inkSecondary,
    Color? muted,
    Color? mutedLight,
    Color? border,
    Color? divider,
    Color? orange,
    Color? orangeSoft,
    Color? green,
    Color? greenBright,
    Color? greenSoft,
    Color? blueSoft,
    Color? blue,
    Color? danger,
    Color? dangerSoft,
  }) => SiftixPalette(
    canvas: canvas ?? this.canvas,
    surface: surface ?? this.surface,
    surfaceSoft: surfaceSoft ?? this.surfaceSoft,
    surfaceMuted: surfaceMuted ?? this.surfaceMuted,
    ink: ink ?? this.ink,
    inkSecondary: inkSecondary ?? this.inkSecondary,
    muted: muted ?? this.muted,
    mutedLight: mutedLight ?? this.mutedLight,
    border: border ?? this.border,
    divider: divider ?? this.divider,
    orange: orange ?? this.orange,
    orangeSoft: orangeSoft ?? this.orangeSoft,
    green: green ?? this.green,
    greenBright: greenBright ?? this.greenBright,
    greenSoft: greenSoft ?? this.greenSoft,
    blueSoft: blueSoft ?? this.blueSoft,
    blue: blue ?? this.blue,
    danger: danger ?? this.danger,
    dangerSoft: dangerSoft ?? this.dangerSoft,
  );

  @override
  SiftixPalette lerp(ThemeExtension<SiftixPalette>? other, double t) {
    if (other is! SiftixPalette) return this;
    Color mix(Color a, Color b) => Color.lerp(a, b, t)!;
    return SiftixPalette(
      canvas: mix(canvas, other.canvas),
      surface: mix(surface, other.surface),
      surfaceSoft: mix(surfaceSoft, other.surfaceSoft),
      surfaceMuted: mix(surfaceMuted, other.surfaceMuted),
      ink: mix(ink, other.ink),
      inkSecondary: mix(inkSecondary, other.inkSecondary),
      muted: mix(muted, other.muted),
      mutedLight: mix(mutedLight, other.mutedLight),
      border: mix(border, other.border),
      divider: mix(divider, other.divider),
      orange: mix(orange, other.orange),
      orangeSoft: mix(orangeSoft, other.orangeSoft),
      green: mix(green, other.green),
      greenBright: mix(greenBright, other.greenBright),
      greenSoft: mix(greenSoft, other.greenSoft),
      blueSoft: mix(blueSoft, other.blueSoft),
      blue: mix(blue, other.blue),
      danger: mix(danger, other.danger),
      dangerSoft: mix(dangerSoft, other.dangerSoft),
    );
  }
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

  static ThemeData light() => _build(Brightness.light, SiftixPalette.light);

  static ThemeData dark() => _build(Brightness.dark, SiftixPalette.dark);

  static ThemeData _build(Brightness brightness, SiftixPalette palette) {
    final baseTextTheme = ThemeData(brightness: brightness).textTheme;

    return ThemeData(
      useMaterial3: true,
      fontFamily: bodyFontFamily,
      scaffoldBackgroundColor: palette.canvas,
      extensions: [palette],
      colorScheme: ColorScheme.fromSeed(
        seedColor: SiftixColors.ink,
        brightness: brightness,
        surface: palette.surface,
        primary: palette.ink,
        onPrimary: contrastForeground(palette.ink),
        secondary: palette.orange,
        onSecondary: contrastForeground(palette.orange),
        error: palette.danger,
        onError: contrastForeground(palette.danger),
      ),
      textTheme: baseTextTheme.copyWith(
        headlineMedium: baseTextTheme.headlineMedium?.copyWith(
          fontFamily: displayFontFamily,
          color: palette.ink,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.6,
          fontSize: 25,
          height: 1.15,
        ),
        titleLarge: baseTextTheme.titleLarge?.copyWith(
          fontFamily: displayFontFamily,
          color: palette.ink,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.35,
          fontSize: 18,
          height: 1.2,
        ),
        titleMedium: baseTextTheme.titleMedium?.copyWith(
          fontFamily: bodyFontFamily,
          color: palette.ink,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.2,
          fontSize: 15,
        ),
        bodyMedium: baseTextTheme.bodyMedium?.copyWith(
          fontFamily: bodyFontFamily,
          color: palette.inkSecondary,
          fontSize: 13.5,
          height: 1.4,
        ),
        bodySmall: baseTextTheme.bodySmall?.copyWith(
          fontFamily: bodyFontFamily,
          color: palette.muted,
          fontSize: 12,
        ),
        labelLarge: baseTextTheme.labelLarge?.copyWith(
          fontFamily: bodyFontFamily,
          color: palette.ink,
          fontWeight: FontWeight.w600,
          fontSize: 13,
        ),
      ),
      splashFactory: InkRipple.splashFactory,
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return contrastForeground(palette.green);
          }
          return palette.muted;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return palette.green;
          return palette.surfaceMuted;
        }),
        trackOutlineColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return Colors.transparent;
          return palette.border;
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
