import 'package:flutter/material.dart';

/// Режимы оформления: системная, светлая, тёмная (классическая: чёрный, графит, блеск), тёмно-синяя.
enum AppThemeMode { system, light, dark, darkBlue }

class Accent {
  const Accent(this.id, this.color);
  final String id;
  final Color color;
}

/// Классический цвет — серебро (хром). Остальные меняются в настройках.
const List<Accent> accents = [
  Accent('silver', Color(0xFFD3D8E0)),
  Accent('violet', Color(0xFF8B5CF6)),
  Accent('blue', Color(0xFF3B82F6)),
  Accent('pink', Color(0xFFEC4899)),
  Accent('amber', Color(0xFFF59E0B)),
  Accent('cyan', Color(0xFF06B6D4)),
  Accent('green', Color(0xFF22C55E)),
];

/// Цвет текста/иконок на фоне акцента (на серебре — тёмный, на цветных — белый).
Color onAccentOf(Color a) =>
    ThemeData.estimateBrightnessForColor(a) == Brightness.light
    ? const Color(0xFF111215)
    : Colors.white;

Accent accentById(String id) =>
    accents.firstWhere((a) => a.id == id, orElse: () => accents.first);

/// Набор цветов приложения. Плавно интерполируется при смене темы.
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.bgTop,
    required this.bgBottom,
    required this.card,
    required this.cardBorder,
    required this.text,
    required this.muted,
    required this.navBg,
    required this.good,
    required this.warn,
    required this.bad,
    required this.shine,
  });

  /// shine — цвет блика на стеклянных карточках и кнопках.
  final Color bgTop,
      bgBottom,
      card,
      cardBorder,
      text,
      muted,
      navBg,
      good,
      warn,
      bad,
      shine;

  @override
  AppPalette copyWith({
    Color? bgTop,
    Color? bgBottom,
    Color? card,
    Color? cardBorder,
    Color? text,
    Color? muted,
    Color? navBg,
    Color? good,
    Color? warn,
    Color? bad,
    Color? shine,
  }) => AppPalette(
    bgTop: bgTop ?? this.bgTop,
    bgBottom: bgBottom ?? this.bgBottom,
    card: card ?? this.card,
    cardBorder: cardBorder ?? this.cardBorder,
    text: text ?? this.text,
    muted: muted ?? this.muted,
    navBg: navBg ?? this.navBg,
    good: good ?? this.good,
    warn: warn ?? this.warn,
    bad: bad ?? this.bad,
    shine: shine ?? this.shine,
  );

  @override
  AppPalette lerp(ThemeExtension<AppPalette>? other, double t) {
    if (other is! AppPalette) return this;
    return AppPalette(
      bgTop: Color.lerp(bgTop, other.bgTop, t)!,
      bgBottom: Color.lerp(bgBottom, other.bgBottom, t)!,
      card: Color.lerp(card, other.card, t)!,
      cardBorder: Color.lerp(cardBorder, other.cardBorder, t)!,
      text: Color.lerp(text, other.text, t)!,
      muted: Color.lerp(muted, other.muted, t)!,
      navBg: Color.lerp(navBg, other.navBg, t)!,
      good: Color.lerp(good, other.good, t)!,
      warn: Color.lerp(warn, other.warn, t)!,
      bad: Color.lerp(bad, other.bad, t)!,
      shine: Color.lerp(shine, other.shine, t)!,
    );
  }
}

const _darkBlue = AppPalette(
  bgTop: Color(0xFF1B2A6B),
  bgBottom: Color(0xFF070B26),
  card: Color(0x1FFFFFFF),
  cardBorder: Color(0x18FFFFFF),
  text: Color(0xFFF2F4FF),
  muted: Color(0xFFA7B0DA),
  navBg: Color(0xE60E1538),
  good: Color(0xFF4ADE80),
  warn: Color(0xFFFBBF24),
  bad: Color(0xFFF87171),
  shine: Color(0x38FFFFFF),
);

/// Классическая тема: чёрный, графит и серебристый блеск.
const _dark = AppPalette(
  bgTop: Color(0xFF232427),
  bgBottom: Color(0xFF08090A),
  card: Color(0x12FFFFFF),
  cardBorder: Color(0x18FFFFFF),
  text: Color(0xFFF4F5F7),
  muted: Color(0xFF9CA1AB),
  navBg: Color(0xF0121315),
  good: Color(0xFF4ADE80),
  warn: Color(0xFFFBBF24),
  bad: Color(0xFFF87171),
  shine: Color(0x40FFFFFF),
);

const _light = AppPalette(
  bgTop: Color(0xFFFAFAFA),
  bgBottom: Color(0xFFECEDEF),
  card: Color(0xFFFFFFFF),
  cardBorder: Color(0x1A000000),
  text: Color(0xFF14161B),
  muted: Color(0xFF666C7A),
  navBg: Color(0xF2FFFFFF),
  good: Color(0xFF16A34A),
  warn: Color(0xFFD97706),
  bad: Color(0xFFDC2626),
  shine: Color(0x80FFFFFF),
);

ThemeData buildTheme(AppThemeMode mode, Color accent, {bool flat = false}) {
  final dark = mode != AppThemeMode.light;
  final basePal = switch (mode) {
    AppThemeMode.light => _light,
    AppThemeMode.darkBlue => _darkBlue,
    _ => _dark,
  };
  // «Простая тема»: сплошной фон без градиента.
  final p = flat ? basePal.copyWith(bgTop: basePal.bgBottom) : basePal;
  final base = ThemeData(
    useMaterial3: true,
    brightness: dark ? Brightness.dark : Brightness.light,
    colorScheme: ColorScheme.fromSeed(
      seedColor: accent,
      brightness: dark ? Brightness.dark : Brightness.light,
    ).copyWith(primary: accent, onPrimary: onAccentOf(accent)),
  );
  return base.copyWith(
    scaffoldBackgroundColor: Colors.transparent,
    textTheme: base.textTheme.apply(bodyColor: p.text, displayColor: p.text),
    extensions: [p],
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: accent,
        foregroundColor: onAccentOf(accent),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: accent,
        foregroundColor: onAccentOf(accent),
      ),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        foregroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? onAccentOf(accent)
              : p.text,
        ),
        backgroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected) ? accent : p.card,
        ),
      ),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? onAccentOf(accent) : p.muted,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? accent : p.card,
      ),
    ),
  );
}

extension PaletteX on BuildContext {
  AppPalette get pal => Theme.of(this).extension<AppPalette>()!;
  Color get accent => Theme.of(this).colorScheme.primary;
  Color get onAccent => Theme.of(this).colorScheme.onPrimary;
}
