import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Font of the titles and numbers, declared by this package: use it with
/// `package: 'design'`.
const titleFont = 'Saira Semi Condensed';

/// Font of the texts, declared by this package: use it with
/// `package: 'design'`.
const bodyFont = 'Outfit';

/// Colors each app gives its theme, the rest being shared: its accent, the
/// selected options and the accent read as text.
@immutable
class AppBrand {
  const AppBrand({
    required this.accent,
    required this.onAccent,
    required this.selection,
    required this.onSelection,
    required this.accentTextLight,
    required this.accentTextDark,
  });

  /// See [AppColors.accent], [AppColors.onAccent], [AppColors.selection]
  /// and [AppColors.onSelection].
  final Color accent;
  final Color onAccent;
  final Color selection;
  final Color onSelection;

  /// [AppColors.accentText] of the light theme, and of the dark one.
  final Color accentTextLight;
  final Color accentTextDark;
}

/// Colors of the visual identity that Material's color scheme has no slot
/// for. Read them with `AppColors.of(context)`.
@immutable
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.background,
    required this.surface,
    required this.surfaceRaised,
    required this.text,
    required this.textSecondary,
    required this.divider,
    required this.structure,
    required this.accentText,
    required this.scan,
    required this.scanSurface,
    required this.accent,
    required this.onAccent,
    required this.selection,
    required this.onSelection,
  });

  /// The light colors with those of [brand].
  factory AppColors.light(AppBrand brand) =>
      baseLight._withBrand(brand, brand.accentTextLight);

  /// The dark colors with those of [brand].
  factory AppColors.dark(AppBrand brand) =>
      baseDark._withBrand(brand, brand.accentTextDark);

  final Color background;
  final Color surface;
  final Color surfaceRaised;
  final Color text;
  final Color textSecondary;
  final Color divider;

  /// Outlines and graduations drawn in the blue of the app.
  final Color structure;

  /// [accent] readable as text on the background.
  final Color accentText;

  /// Green of the barcode scan, readable as text and icons on [scanSurface],
  /// the background of the scan button and of the values it filled in.
  final Color scan;
  final Color scanSurface;

  /// Color of the app: its buttons, its totals, the selected tab. [onAccent]
  /// is the one for what sits on it.
  final Color accent;
  final Color onAccent;

  /// Selected option of the pill selectors (tabs, sorts, entry modes): a
  /// lighter [accent], so it does not look like an add button.
  final Color selection;

  /// Text and icons on [selection].
  final Color onSelection;

  /// Frame the barcode is placed in, over the camera picture.
  static const scanFrame = Color(0xFF5FD38F);

  /// Dark ink, readable on the accents and on the light fills.
  static const ink = Color(0xFF1B0E05);
  static const danger = Color(0xFFFF5C7A);

  /// Light colors, the brand ones left to the blue of [structure] and to
  /// white: the apps take theirs from [AppColors.light]. The shared parts of
  /// the theme, such as the snack bars, read these.
  static const baseLight = AppColors(
    background: Color(0xFFD9E3FF),
    surface: Color(0xFFEEF2FF),
    surfaceRaised: Color(0xFFFFFFFF),
    text: Color(0xFF0F1A66),
    textSecondary: Color(0xFF4A5699),
    divider: Color(0xFFC2CFFA),
    structure: Color(0xFF2D3FE0),
    accentText: Color(0xFF2D3FE0),
    scan: Color(0xFF17703F),
    scanSurface: Color(0xFFCDEFD9),
    accent: Color(0xFF2D3FE0),
    onAccent: Color(0xFFFFFFFF),
    selection: Color(0xFF2D3FE0),
    onSelection: Color(0xFFFFFFFF),
  );

  /// Dark colors, the brand ones left to the blue of [structure] and to
  /// white, see [baseLight].
  static const baseDark = AppColors(
    background: Color(0xFF10142E),
    surface: Color(0xFF1A1F3D),
    surfaceRaised: Color(0xFF272D50),
    text: Color(0xFFFFFFFF),
    textSecondary: Color(0xFFA6ADDD),
    divider: Color(0xFF272D50),
    structure: Color(0xFF7C86DE),
    accentText: Color(0xFF7C86DE),
    scan: Color(0xFF5FD38F),
    scanSurface: Color(0xFF1B3B34),
    accent: Color(0xFF7C86DE),
    onAccent: Color(0xFFFFFFFF),
    selection: Color(0xFF7C86DE),
    onSelection: Color(0xFFFFFFFF),
  );

  AppColors _withBrand(AppBrand brand, Color accentText) => copyWith(
    accent: brand.accent,
    onAccent: brand.onAccent,
    selection: brand.selection,
    onSelection: brand.onSelection,
    accentText: accentText,
  );

  static AppColors of(BuildContext context) =>
      Theme.of(context).extension<AppColors>()!;

  @override
  AppColors copyWith({
    Color? background,
    Color? surface,
    Color? surfaceRaised,
    Color? text,
    Color? textSecondary,
    Color? divider,
    Color? structure,
    Color? accentText,
    Color? scan,
    Color? scanSurface,
    Color? accent,
    Color? onAccent,
    Color? selection,
    Color? onSelection,
  }) => AppColors(
    background: background ?? this.background,
    surface: surface ?? this.surface,
    surfaceRaised: surfaceRaised ?? this.surfaceRaised,
    text: text ?? this.text,
    textSecondary: textSecondary ?? this.textSecondary,
    divider: divider ?? this.divider,
    structure: structure ?? this.structure,
    accentText: accentText ?? this.accentText,
    scan: scan ?? this.scan,
    scanSurface: scanSurface ?? this.scanSurface,
    accent: accent ?? this.accent,
    onAccent: onAccent ?? this.onAccent,
    selection: selection ?? this.selection,
    onSelection: onSelection ?? this.onSelection,
  );

  @override
  AppColors lerp(AppColors? other, double t) {
    if (other == null) return this;
    Color mix(Color a, Color b) => Color.lerp(a, b, t)!;
    return AppColors(
      background: mix(background, other.background),
      surface: mix(surface, other.surface),
      surfaceRaised: mix(surfaceRaised, other.surfaceRaised),
      text: mix(text, other.text),
      textSecondary: mix(textSecondary, other.textSecondary),
      divider: mix(divider, other.divider),
      structure: mix(structure, other.structure),
      accentText: mix(accentText, other.accentText),
      scan: mix(scan, other.scan),
      scanSurface: mix(scanSurface, other.scanSurface),
      accent: mix(accent, other.accent),
      onAccent: mix(onAccent, other.onAccent),
      selection: mix(selection, other.selection),
      onSelection: mix(onSelection, other.onSelection),
    );
  }
}

/// Builds the themes of the apps from their [AppColors].
abstract final class AppThemeBuilder {
  /// The theme of [colors], holding them and the app's own [extensions].
  ///
  /// [lightColors] are those of the light theme going with [colors], which
  /// the snack bars of the dark theme, white, use: a dark theme must pass
  /// them.
  static ThemeData build(
    AppColors colors,
    Brightness brightness, {
    Iterable<ThemeExtension<dynamic>> extensions = const [],
    AppColors? lightColors,
  }) {
    assert(
      brightness == Brightness.light || lightColors != null,
      'A dark theme needs the light colors: its white snack bars take their '
      'action color from them.',
    );
    final light = lightColors ?? colors;
    TextStyle title(double size, FontWeight weight) => TextStyle(
      fontFamily: titleFont,
      package: 'design',
      fontSize: size,
      fontWeight: weight,
      height: 1.1,
      color: colors.text,
    );
    TextStyle body(double size, FontWeight weight, Color color) => TextStyle(
      fontFamily: bodyFont,
      package: 'design',
      fontSize: size,
      fontWeight: weight,
      color: color,
    );

    final textTheme = TextTheme(
      displayLarge: title(60, FontWeight.w800).copyWith(height: 0.9),
      displayMedium: title(46, FontWeight.w800),
      displaySmall: title(40, FontWeight.w800),
      headlineSmall: title(24, FontWeight.w700),
      titleMedium: title(17, FontWeight.w600),
      titleSmall: title(15, FontWeight.w600),
      bodyLarge: body(15, FontWeight.w400, colors.text),
      bodyMedium: body(13, FontWeight.w400, colors.text),
      bodySmall: body(12, FontWeight.w400, colors.textSecondary),
      labelLarge: body(14, FontWeight.w600, colors.onAccent),
      labelSmall: body(11, FontWeight.w500, colors.textSecondary),
    );

    final radius = BorderRadius.circular(10);

    return ThemeData(
      brightness: brightness,
      fontFamily: bodyFont,
      package: 'design',
      colorScheme: ColorScheme(
        brightness: brightness,
        primary: colors.accent,
        onPrimary: colors.onAccent,
        secondary: colors.structure,
        onSecondary: AppColors.baseLight.surfaceRaised,
        error: AppColors.danger,
        onError: AppColors.baseLight.surfaceRaised,
        surface: colors.background,
        onSurface: colors.text,
        onSurfaceVariant: colors.textSecondary,
        outline: colors.divider,
      ),
      scaffoldBackgroundColor: colors.background,
      textTheme: textTheme,
      extensions: [colors, ...extensions],
      // The sheets of the menu, on the page background.
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: colors.background,
        modalBackgroundColor: colors.background,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
        ),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: colors.background,
        foregroundColor: colors.text,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleTextStyle: textTheme.headlineSmall,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: colors.accent,
          foregroundColor: colors.onAccent,
          minimumSize: const Size(0, 48),
          padding: const EdgeInsets.symmetric(horizontal: 18),
          shape: RoundedRectangleBorder(borderRadius: radius),
          textStyle: textTheme.labelLarge,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: colors.accentText,
          textStyle: body(14, FontWeight.w600, colors.accentText),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: colors.surface,
        hintStyle: body(15, FontWeight.w400, colors.textSecondary),
        suffixStyle: body(15, FontWeight.w400, colors.textSecondary),
        errorStyle: body(12, FontWeight.w500, colors.accentText),
        border: OutlineInputBorder(
          borderRadius: radius,
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: radius,
          borderSide: BorderSide(color: colors.accent, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: radius,
          borderSide: BorderSide(color: colors.accentText, width: 1.5),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: radius,
          borderSide: BorderSide(color: colors.accentText, width: 1.5),
        ),
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: colors.accent,
        selectionHandleColor: colors.accent,
      ),
      dividerTheme: DividerThemeData(color: colors.divider, thickness: 1),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith(
          (states) =>
              states.contains(WidgetState.selected) &&
                  !states.contains(WidgetState.disabled)
              ? colors.accent
              : null,
        ),
        checkColor: WidgetStatePropertyAll(colors.onAccent),
        side: BorderSide(color: colors.textSecondary, width: 1.5),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
      ),
      // The arrow of the icon set of the apps, on every page going back.
      actionIconTheme: ActionIconThemeData(
        backButtonIconBuilder: (context) => const Icon(LucideIcons.arrowLeft),
      ),
      // Snack bars use the inverse surface: navy on the light theme, white
      // on the dark one.
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: brightness == Brightness.light
            ? AppColors.baseLight.text
            : AppColors.baseLight.surfaceRaised,
        contentTextStyle: body(
          15,
          FontWeight.w400,
          brightness == Brightness.light
              ? AppColors.baseLight.surfaceRaised
              : AppColors.baseDark.background,
        ),
        actionTextColor: brightness == Brightness.light
            ? colors.accent
            : light.accentText,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }
}
