import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:protein_calculator/core/theme.dart';

/// Every color of the four themes, read in the theme the screens get: the
/// split of the theme between the design package and the app must give the
/// same values, Christmas included.
void main() {
  const lightBase = {
    'background': 0xFFD9E3FF,
    'surface': 0xFFEEF2FF,
    'surfaceRaised': 0xFFFFFFFF,
    'text': 0xFF0F1A66,
    'textSecondary': 0xFF4A5699,
    'divider': 0xFFC2CFFA,
    'structure': 0xFF2D3FE0,
    'scan': 0xFF17703F,
    'scanSurface': 0xFFCDEFD9,
    'shakerInside': 0xFFEEF2FF,
    'hevy': 0xFF000000,
    'onHevy': 0xFFFFFFFF,
  };
  const darkBase = {
    'background': 0xFF10142E,
    'surface': 0xFF1A1F3D,
    'surfaceRaised': 0xFF272D50,
    'text': 0xFFFFFFFF,
    'textSecondary': 0xFFA6ADDD,
    'divider': 0xFF272D50,
    'structure': 0xFF7C86DE,
    'scan': 0xFF5FD38F,
    'scanSurface': 0xFF1B3B34,
    'shakerInside': 0xFF1C2142,
    'hevy': 0xFFFFFFFF,
    'onHevy': 0xFF000000,
  };
  const orange = {
    'accent': 0xFFFF8A3D,
    'onAccent': 0xFF1B0E05,
    'selection': 0xFFFF9854,
    'onSelection': 0xFF1B0E05,
    'progressHalf': 0xFFFFAC72,
    'slotMorning': 0xFFFFC59E,
    'slotAfternoon': 0xFFFF8A3D,
    'slotEvening': 0xFFD9531A,
    'creatineFill': 0xFF3FA9F5,
  };
  const red = {
    'accent': 0xFFD7263D,
    'onAccent': 0xFFFFFFFF,
    'selection': 0xFFE0485C,
    'onSelection': 0xFF1B0E05,
    'progressHalf': 0xFFEE8592,
    'slotMorning': 0xFFF9C2C7,
    'slotAfternoon': 0xFFEE8592,
    'slotEvening': 0xFFE0485C,
    'creatineFill': 0xFF2E9E5B,
  };
  const blueKnit = {'knitBase': 0xFF2D3FE0, 'knitStitch': 0xFF4657EE};

  final expected = <String, Map<String, int>>{
    'light': {
      ...lightBase,
      ...orange,
      ...blueKnit,
      'accentText': 0xFFB8440F,
      'creatineText': 0xFF1A64A3,
    },
    'dark': {
      ...darkBase,
      ...orange,
      ...blueKnit,
      'accentText': 0xFFFF8A3D,
      'creatineText': 0xFF3FA9F5,
    },
    'christmasLight': {
      ...lightBase,
      ...red,
      ...blueKnit,
      'accentText': 0xFFB0182C,
      'creatineText': 0xFF176C3D,
    },
    'christmasDark': {
      ...darkBase,
      ...red,
      'knitBase': 0xFF262E6B,
      'knitStitch': 0xFF353E80,
      'accentText': 0xFFFF5A6A,
      'creatineText': 0xFF6BD69A,
    },
  };

  /// Action of the snack bars: the accent on the light themes, the accent
  /// text of the light theme on the dark ones, white.
  const snackBarAction = {
    'light': 0xFFFF8A3D,
    'dark': 0xFFB8440F,
    'christmasLight': 0xFFD7263D,
    'christmasDark': 0xFFB0182C,
  };

  final themes = {
    'light': AppTheme.light,
    'dark': AppTheme.dark,
    'christmasLight': AppTheme.christmasLight,
    'christmasDark': AppTheme.christmasDark,
  };

  for (final MapEntry(key: name, value: theme) in themes.entries) {
    group('the $name theme', () {
      final values = expected[name]!;

      test('keeps the colors of its extensions', () {
        final colors = _extensionColors(theme);
        expect(colors.keys.toSet(), values.keys.toSet());
        for (final MapEntry(:key, :value) in values.entries) {
          expect(colors[key]!.toARGB32(), value, reason: key);
        }
      });

      test('keeps its color scheme', () {
        final light = theme.brightness == Brightness.light;
        expect(
          theme.colorScheme,
          ColorScheme(
            brightness: theme.brightness,
            primary: Color(values['accent']!),
            onPrimary: Color(values['onAccent']!),
            secondary: Color(values['structure']!),
            onSecondary: const Color(0xFFFFFFFF),
            error: const Color(0xFFFF5C7A),
            onError: const Color(0xFFFFFFFF),
            surface: Color(values['background']!),
            onSurface: Color(values['text']!),
            onSurfaceVariant: Color(values['textSecondary']!),
            outline: Color(values['divider']!),
          ),
        );
        expect(
          theme.snackBarTheme.backgroundColor!.toARGB32(),
          light ? 0xFF0F1A66 : 0xFFFFFFFF,
        );
        expect(
          theme.snackBarTheme.contentTextStyle!.color!.toARGB32(),
          light ? 0xFFFFFFFF : 0xFF10142E,
        );
        expect(
          theme.snackBarTheme.actionTextColor!.toARGB32(),
          snackBarAction[name],
        );
      });

      test('keeps its fonts', () {
        final text = theme.textTheme;
        final titles = [
          text.displayLarge,
          text.displayMedium,
          text.displaySmall,
          text.headlineSmall,
          text.titleMedium,
          text.titleSmall,
        ];
        final bodies = [
          text.headlineLarge,
          text.headlineMedium,
          text.titleLarge,
          text.bodyLarge,
          text.bodyMedium,
          text.bodySmall,
          text.labelLarge,
          text.labelMedium,
          text.labelSmall,
        ];
        for (final style in titles) {
          expect(style!.fontFamily, _titleFamily);
        }
        for (final style in bodies) {
          expect(style!.fontFamily, _bodyFamily);
        }
      });
    });
  }
}

// The fonts come from the design package.
const _titleFamily = 'packages/design/Saira Semi Condensed';
const _bodyFamily = 'packages/design/Outfit';

Map<String, Color> _extensionColors(ThemeData theme) {
  final c = theme.extension<AppColors>()!;
  final p = theme.extension<ProteinColors>()!;
  return {
    'background': c.background,
    'surface': c.surface,
    'surfaceRaised': c.surfaceRaised,
    'text': c.text,
    'textSecondary': c.textSecondary,
    'divider': c.divider,
    'structure': c.structure,
    'accentText': c.accentText,
    'scan': c.scan,
    'scanSurface': c.scanSurface,
    'accent': c.accent,
    'onAccent': c.onAccent,
    'selection': c.selection,
    'onSelection': c.onSelection,
    'shakerInside': p.shakerInside,
    'creatineText': p.creatineText,
    'hevy': p.hevy,
    'onHevy': p.onHevy,
    'progressHalf': p.progressHalf,
    'slotMorning': p.slotMorning,
    'slotAfternoon': p.slotAfternoon,
    'slotEvening': p.slotEvening,
    'creatineFill': p.creatineFill,
    'knitBase': p.knitBase,
    'knitStitch': p.knitStitch,
  };
}
