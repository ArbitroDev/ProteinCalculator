import 'package:design/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _brand = AppBrand(
  accent: Color(0xFF00AA00),
  onAccent: Color(0xFF000000),
  selection: Color(0xFF22CC22),
  onSelection: Color(0xFF111111),
  accentTextLight: Color(0xFF006600),
  accentTextDark: Color(0xFF66FF66),
);

class _Own extends ThemeExtension<_Own> {
  const _Own();

  @override
  _Own copyWith() => this;

  @override
  _Own lerp(_Own? other, double t) => this;
}

void main() {
  test('the colors of an app are the base ones with its brand', () {
    final light = AppColors.light(_brand);
    expect(light.accent, _brand.accent);
    expect(light.onAccent, _brand.onAccent);
    expect(light.selection, _brand.selection);
    expect(light.onSelection, _brand.onSelection);
    expect(light.accentText, _brand.accentTextLight);
    expect(light.background, AppColors.baseLight.background);
    expect(light.scan, AppColors.baseLight.scan);

    final dark = AppColors.dark(_brand);
    expect(dark.accentText, _brand.accentTextDark);
    expect(dark.text, AppColors.baseDark.text);
  });

  test('the theme holds the colors, the extensions and the fonts', () {
    final theme = AppThemeBuilder.build(
      AppColors.dark(_brand),
      Brightness.dark,
      extensions: const [_Own()],
      lightColors: AppColors.light(_brand),
    );
    expect(theme.extension<AppColors>()!.accent, _brand.accent);
    expect(theme.extension<_Own>(), isNotNull);
    expect(theme.colorScheme.primary, _brand.accent);
    expect(theme.snackBarTheme.actionTextColor, _brand.accentTextLight);
    expect(
      theme.textTheme.displayLarge!.fontFamily,
      'packages/design/$titleFont',
    );
    expect(theme.textTheme.bodyMedium!.fontFamily, 'packages/design/$bodyFont');
  });
}
