import 'package:design/theme.dart';
import 'package:flutter/material.dart';
import 'package:protein_calculator/core/domain/day_slot.dart';

// The screens read the shared colors and the app's own from here.
export 'package:design/theme.dart';

/// Colors of the app that the shared [AppColors] have no slot for: the
/// shaker, creatine, Hevy, the parts of the day, the Christmas knit. Read
/// them with `ProteinColors.of(context)`.
@immutable
class ProteinColors extends ThemeExtension<ProteinColors> {
  const ProteinColors({
    required this.shakerInside,
    required this.creatineText,
    required this.hevy,
    required this.onHevy,
    this.progressHalf = _brandProgressHalf,
    this.slotMorning = _brandMorning,
    this.slotAfternoon = brandAccent,
    this.slotEvening = _brandEvening,
    this.creatineFill = creatine,
    this.knitBase = const Color(0xFF2D3FE0),
    this.knitStitch = const Color(0xFF4657EE),
  });

  /// Empty part of the shaker and of the stacked bars.
  final Color shakerInside;

  /// Blue of creatine readable as text and icons on the background: the
  /// check of the days it was taken, the marks of the entries holding it.
  final Color creatineText;

  /// Color of the Hevy workouts, such as the dumbbell of the days holding
  /// one: black on the light theme, white on the dark one. [onHevy] is the
  /// one for what sits on it.
  final Color hevy;
  final Color onHevy;

  /// Calendar days at half of their goal or more: a lighter accent, the
  /// full one marking the goal reached. Halfway between, so it stands apart
  /// from the pale days under half.
  final Color progressHalf;

  /// Colors of the entries added in each part of the day, see [slot].
  final Color slotMorning;
  final Color slotAfternoon;
  final Color slotEvening;

  /// Color of creatine on the screens: its button, its dot, its veil in the
  /// shaker and its days in the calendar. Blue, Christmas green in the
  /// Christmas theme; [creatine] stays the blue of what is shared.
  final Color creatineFill;

  /// Wool of the knitted tab bar of the Christmas theme, and of the stitches
  /// drawn on it.
  final Color knitBase;
  final Color knitStitch;

  /// Blue of creatine: its button, its dot and its veil in the shaker.
  static const creatine = Color(0xFF3FA9F5);

  /// Orange of the app, whatever the theme: the notifications keep it, and
  /// the share tiles out of Christmas. Read [AppColors.accent] for the
  /// screens.
  static const brandAccent = Color(0xFFFF8A3D);
  static const _brandProgressHalf = Color(0xFFFFAC72);
  static const _brandMorning = Color(0xFFFFC59E);
  static const _brandEvening = Color(0xFFD9531A);

  static const light = ProteinColors(
    shakerInside: Color(0xFFEEF2FF),
    creatineText: Color(0xFF1A64A3),
    hevy: Color(0xFF000000),
    onHevy: Color(0xFFFFFFFF),
  );

  static const dark = ProteinColors(
    shakerInside: Color(0xFF1C2142),
    creatineText: creatine,
    hevy: Color(0xFFFFFFFF),
    onHevy: Color(0xFF000000),
  );

  /// Christmas reds in place of the oranges, and fir green in place of the
  /// blue of creatine, from December 1 to 25.
  static final christmasLight = light.copyWith(
    progressHalf: _christmasHalf,
    slotMorning: const Color(0xFFF9C2C7),
    slotAfternoon: _christmasHalf,
    slotEvening: AppTheme._christmasSelection,
    creatineFill: _christmasGreen,
    creatineText: const Color(0xFF176C3D),
  );

  static final christmasDark = dark.copyWith(
    progressHalf: _christmasHalf,
    slotMorning: const Color(0xFFF9C2C7),
    slotAfternoon: _christmasHalf,
    slotEvening: AppTheme._christmasSelection,
    creatineFill: _christmasGreen,
    creatineText: const Color(0xFF6BD69A),
    knitBase: const Color(0xFF262E6B),
    knitStitch: const Color(0xFF353E80),
  );

  /// Fir green of creatine, dark ink staying readable on it.
  static const _christmasGreen = Color(0xFF2E9E5B);

  /// Lighter red, dark ink staying readable on it.
  static const _christmasHalf = Color(0xFFEE8592);

  /// Fir green readable as text and icons on the background of the light
  /// theme, or of the dark one: the tree of the Christmas theme switch.
  static Color christmasGreenText(Brightness brightness) =>
      brightness == Brightness.light
      ? christmasLight.creatineText
      : christmasDark.creatineText;

  /// Color of the entries added during [slot].
  Color slot(DaySlot slot) => switch (slot) {
    DaySlot.morning => slotMorning,
    DaySlot.afternoon => slotAfternoon,
    DaySlot.evening => slotEvening,
  };

  static ProteinColors of(BuildContext context) =>
      Theme.of(context).extension<ProteinColors>()!;

  @override
  ProteinColors copyWith({
    Color? shakerInside,
    Color? creatineText,
    Color? hevy,
    Color? onHevy,
    Color? progressHalf,
    Color? slotMorning,
    Color? slotAfternoon,
    Color? slotEvening,
    Color? creatineFill,
    Color? knitBase,
    Color? knitStitch,
  }) => ProteinColors(
    shakerInside: shakerInside ?? this.shakerInside,
    creatineText: creatineText ?? this.creatineText,
    hevy: hevy ?? this.hevy,
    onHevy: onHevy ?? this.onHevy,
    progressHalf: progressHalf ?? this.progressHalf,
    slotMorning: slotMorning ?? this.slotMorning,
    slotAfternoon: slotAfternoon ?? this.slotAfternoon,
    slotEvening: slotEvening ?? this.slotEvening,
    creatineFill: creatineFill ?? this.creatineFill,
    knitBase: knitBase ?? this.knitBase,
    knitStitch: knitStitch ?? this.knitStitch,
  );

  @override
  ProteinColors lerp(ProteinColors? other, double t) {
    if (other == null) return this;
    Color mix(Color a, Color b) => Color.lerp(a, b, t)!;
    return ProteinColors(
      shakerInside: mix(shakerInside, other.shakerInside),
      creatineText: mix(creatineText, other.creatineText),
      hevy: mix(hevy, other.hevy),
      onHevy: mix(onHevy, other.onHevy),
      progressHalf: mix(progressHalf, other.progressHalf),
      slotMorning: mix(slotMorning, other.slotMorning),
      slotAfternoon: mix(slotAfternoon, other.slotAfternoon),
      slotEvening: mix(slotEvening, other.slotEvening),
      creatineFill: mix(creatineFill, other.creatineFill),
      knitBase: mix(knitBase, other.knitBase),
      knitStitch: mix(knitStitch, other.knitStitch),
    );
  }
}

abstract final class AppTheme {
  /// Orange of the app, dark ink on it.
  static const brand = AppBrand(
    accent: ProteinColors.brandAccent,
    onAccent: AppColors.ink,
    selection: Color(0xFFFF9854),
    onSelection: AppColors.ink,
    accentTextLight: Color(0xFFB8440F),
    accentTextDark: ProteinColors.brandAccent,
  );

  /// Christmas red in place of the orange, from December 1 to 25. The
  /// selected options keep dark ink, readable on the light red where the
  /// white of the accent is not.
  static const christmasBrand = AppBrand(
    accent: Color(0xFFD7263D),
    onAccent: Color(0xFFFFFFFF),
    selection: _christmasSelection,
    onSelection: AppColors.ink,
    accentTextLight: Color(0xFFB0182C),
    accentTextDark: Color(0xFFFF5A6A),
  );

  /// Lighter red, dark ink staying readable on it.
  static const _christmasSelection = Color(0xFFE0485C);

  static final lightColors = AppColors.light(brand);
  static final darkColors = AppColors.dark(brand);
  static final christmasLightColors = AppColors.light(christmasBrand);
  static final christmasDarkColors = AppColors.dark(christmasBrand);

  static final ThemeData light = AppThemeBuilder.build(
    lightColors,
    Brightness.light,
    extensions: const [ProteinColors.light],
  );
  static final ThemeData dark = AppThemeBuilder.build(
    darkColors,
    Brightness.dark,
    extensions: const [ProteinColors.dark],
    lightColors: lightColors,
  );

  /// From December 1 to 25, see `christmasActiveProvider`.
  static final ThemeData christmasLight = AppThemeBuilder.build(
    christmasLightColors,
    Brightness.light,
    extensions: [ProteinColors.christmasLight],
  );
  static final ThemeData christmasDark = AppThemeBuilder.build(
    christmasDarkColors,
    Brightness.dark,
    extensions: [ProteinColors.christmasDark],
    lightColors: christmasLightColors,
  );
}
