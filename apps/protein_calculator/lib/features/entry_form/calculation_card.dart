import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:protein_calculator/core/domain/grams.dart';
import 'package:protein_calculator/core/domain/portions.dart';
import 'package:protein_calculator/core/domain/protein_calc.dart';
import 'package:protein_calculator/core/domain/quantity_unit.dart';
import 'package:protein_calculator/core/formatting.dart';
import 'package:protein_calculator/core/theme.dart';
import 'package:protein_calculator/core/widgets/grams_input_formatter.dart';
import 'package:protein_calculator/core/widgets/locale_name.dart';
import 'package:protein_calculator/core/widgets/product_description.dart';
import 'package:protein_calculator/core/widgets/recipe_icon.dart';
import 'package:protein_calculator/core/widgets/sliding_selector.dart';
import 'package:protein_calculator/features/entry_form/entry_form_state.dart';
import 'package:protein_calculator/l10n/app_localizations.dart';

class GramsField extends StatelessWidget {
  const GramsField({
    super.key,
    required this.controller,
    required this.onChanged,
    required this.errorText,
    this.decimal = false,
    this.unit = QuantityUnit.grams,
    this.onUnitChanged,
    this.fillColor,
    this.accent = false,
    this.focusNode,
    this.onDone,
  });

  final FocusNode? focusNode;

  /// Called when the keyboard action is used, then "done" rather than
  /// "next": the last field of a form part.
  final VoidCallback? onDone;

  final TextEditingController controller;

  /// Shows the value on the accent, in large dark text: the protein of an
  /// entry typed directly.
  final bool accent;

  /// Allows one decimal: protein amounts take one, quantities of food none.
  final bool decimal;

  /// Unit shown after the value: protein amounts are always in grams.
  final QuantityUnit unit;

  /// Lets the user pick the [unit] in a list, shown in place of its symbol.
  final ValueChanged<QuantityUnit>? onUnitChanged;

  /// Background of the field, the theme's if null.
  final Color? fillColor;
  final ValueChanged<String> onChanged;
  final String? errorText;

  @override
  Widget build(BuildContext context) {
    final onUnitChanged = this.onUnitChanged;
    final textTheme = Theme.of(context).textTheme;
    final colors = AppColors.of(context);
    final ink = colors.onAccent;
    final symbol = quantityUnitSymbol(AppLocalizations.of(context), unit);
    return TextField(
      controller: controller,
      focusNode: focusNode,
      onChanged: onChanged,
      onSubmitted: onDone == null ? null : (_) => onDone!(),
      style: accent ? textTheme.headlineSmall!.copyWith(color: ink) : null,
      cursorColor: accent ? ink : null,
      keyboardType: TextInputType.numberWithOptions(decimal: decimal),
      inputFormatters: [GramsInputFormatter(maxDecimals: decimal ? 1 : 0)],
      textInputAction: onDone == null
          ? TextInputAction.next
          : TextInputAction.done,
      decoration: InputDecoration(
        // Shows that a value is to be typed.
        hintText: '0',
        hintStyle: accent
            ? textTheme.headlineSmall!.copyWith(
                color: ink.withValues(alpha: 0.45),
              )
            : null,
        // An icon rather than a suffix text, which only shows next to a
        // value: the unit stays at the end of the empty field too.
        suffixIcon: onUnitChanged == null
            ? Padding(
                padding: const EdgeInsetsDirectional.only(end: 16),
                child: Align(
                  widthFactor: 1,
                  heightFactor: 1,
                  child: Text(
                    symbol,
                    style: accent
                        ? textTheme.titleMedium!.copyWith(color: ink)
                        : Theme.of(context).inputDecorationTheme.suffixStyle,
                  ),
                ),
              )
            : _UnitList(unit: unit, onChanged: onUnitChanged),
        suffixIconConstraints: onUnitChanged == null
            ? const BoxConstraints(minHeight: 48)
            : null,
        errorText: errorText,
        errorMaxLines: 2,
        fillColor: accent ? colors.accent : fillColor,
        focusedBorder: accent
            ? OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: ink, width: 1.5),
              )
            : null,
      ),
    );
  }
}

/// List of the units of a quantity, at the end of its field.
class _UnitList extends StatelessWidget {
  const _UnitList({required this.unit, required this.onChanged});

  final QuantityUnit unit;
  final ValueChanged<QuantityUnit> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    return Semantics(
      label: l10n.formUnit,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Sets the list apart from the value: only the unit opens it.
          Container(
            width: 1,
            height: 24,
            color: colors.textSecondary.withValues(alpha: 0.3),
          ),
          const SizedBox(width: 14),
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 10),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<QuantityUnit>(
                value: unit,
                isDense: true,
                borderRadius: BorderRadius.circular(10),
                dropdownColor: colors.surfaceRaised,
                icon: Padding(
                  padding: const EdgeInsetsDirectional.only(start: 6),
                  child: Icon(
                    LucideIcons.chevronDown,
                    size: 16,
                    color: colors.textSecondary,
                  ),
                ),
                style: Theme.of(context).textTheme.bodyLarge,
                items: [
                  for (final value in QuantityUnit.values)
                    DropdownMenuItem(
                      value: value,
                      child: Text(quantityUnitSymbol(l10n, value)),
                    ),
                ],
                onChanged: (value) {
                  if (value != null) onChanged(value);
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Quantity of an entry counted per quantity, as a calculation read from
/// top to bottom: portions times their grams, the quantity, the protein
/// content, then the protein of the entry on the accent, like the cards of
/// the parts of the day.
class CalculationCard extends StatelessWidget {
  const CalculationCard({
    super.key,
    required this.form,
    required this.locale,
    required this.consumed,
    required this.per,
    required this.reference,
    required this.onPortions,
    required this.onConsumed,
    required this.onUnit,
    required this.onPer,
    required this.onReference,
    required this.error,
    required this.fill,
    this.compact = false,
    this.totalLabel,
    this.showPortion = true,
    this.quantityLabel,
    this.consumedFocus,
    this.onDone,
  });

  /// Focus of the quantity field.
  final FocusNode? consumedFocus;

  /// Called by the keyboard action of the last field: the quantity for a
  /// food [EntryFormState.picked], whose content is set, or else the
  /// reference quantity.
  final VoidCallback? onDone;

  /// Whether the portion counter shows when there is a portion: not in the
  /// form of a product, which defines its portion.
  final bool showPortion;

  /// Label of the quantity; "Quantity" if null.
  final String? quantityLabel;

  final EntryFormState form;

  /// Smaller, for the ingredients of a recipe.
  final bool compact;

  /// Label of the total; "Total protein" if null.
  final String? totalLabel;
  final String locale;
  final TextEditingController consumed;
  final TextEditingController per;
  final TextEditingController reference;
  final ValueChanged<int> onPortions;
  final ValueChanged<String> onConsumed;
  final ValueChanged<QuantityUnit> onUnit;
  final ValueChanged<String> onPer;
  final ValueChanged<String> onReference;

  final String? Function(EntryFormField) error;
  final Color? Function(EntryFormField) fill;

  @override
  Widget build(BuildContext context) {
    final radius = compact ? 16.0 : 20.0;
    final l10n = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final portionGrams = showPortion ? form.portionGrams : null;
    final unitSymbol = quantityUnitSymbol(l10n, form.unit);
    final protein = form.amount?.proteinGrams;
    // The divider color of the theme is the card's own in the dark theme.
    Widget divider() =>
        Divider(height: 1, color: colors.textSecondary.withValues(alpha: 0.25));

    return Container(
      decoration: BoxDecoration(
        color: colors.surfaceRaised,
        borderRadius: BorderRadius.circular(radius),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (portionGrams != null) ...[
                  _CalculationLine(
                    compact: compact,
                    operator: null,
                    child: Row(
                      children: [
                        PortionCounter(
                          count: form.portionCount,
                          locale: locale,
                          max: maxPortionsOf(portionGrams),
                          onChanged: onPortions,
                        ),
                        const SizedBox(width: 8),
                        const _Operator('×'),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                form.portionLabel ??
                                    (form.fromRecipe
                                        ? l10n.recipeOnePart
                                        : l10n.formPortion),
                                style: textTheme.bodyLarge,
                              ),
                              Text(
                                '${formatGrams(portionGrams, locale)} '
                                '$unitSymbol',
                                style: textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  divider(),
                ],
                _CalculationLine(
                  compact: compact,
                  operator: portionGrams == null ? null : '=',
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          quantityLabel ?? l10n.formQuantity,
                          style: textTheme.bodyLarge,
                        ),
                      ),
                      SizedBox(
                        width: 150,
                        child: GramsField(
                          controller: consumed,
                          focusNode: consumedFocus,
                          onDone: form.picked ? onDone : null,
                          unit: form.unit,
                          onUnitChanged: form.picked ? null : onUnit,
                          onChanged: onConsumed,
                          errorText: error(EntryFormField.consumed),
                          fillColor: fill(EntryFormField.consumed),
                        ),
                      ),
                    ],
                  ),
                ),
                divider(),
                _CalculationLine(
                  compact: compact,
                  operator: '×',
                  child: form.picked
                      ? LockedProtein(form: form)
                      : Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: GramsField(
                                controller: per,
                                decimal: true,
                                onChanged: onPer,
                                errorText: error(
                                  EntryFormField.proteinPerReference,
                                ),
                                fillColor: fill(
                                  EntryFormField.proteinPerReference,
                                ),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.fromLTRB(8, 14, 8, 0),
                              child: Text(
                                l10n.formPer,
                                style: textTheme.bodyLarge!.copyWith(
                                  color: colors.textSecondary,
                                ),
                              ),
                            ),
                            Expanded(
                              child: GramsField(
                                controller: reference,
                                onDone: onDone,
                                unit: form.unit,
                                onChanged: onReference,
                                errorText: error(EntryFormField.reference),
                                fillColor: fill(EntryFormField.reference),
                              ),
                            ),
                          ],
                        ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.fromLTRB(14, 12, 16, 14),
            decoration: BoxDecoration(
              color: colors.accent,
              borderRadius: BorderRadius.vertical(top: Radius.circular(radius)),
            ),
            child: Row(
              children: [
                _Operator('=', color: colors.onAccent),
                Expanded(
                  child: Text(
                    totalLabel ?? l10n.formProteinTotal,
                    style: textTheme.bodyLarge!.copyWith(
                      color: colors.onAccent,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Text(
                  protein == null
                      ? '–'
                      : l10n.grams(formatProtein(protein, locale)),
                  style:
                      (compact
                              ? textTheme.headlineSmall
                              : textTheme.displaySmall)!
                          .copyWith(color: colors.onAccent),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// One line of the [CalculationCard], after the column of its operators.
class _CalculationLine extends StatelessWidget {
  const _CalculationLine({
    required this.operator,
    required this.child,
    this.compact = false,
  });

  final bool compact;

  /// × or =, none on the first line.
  final String? operator;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final operator = this.operator;
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: compact ? 48 : 60),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            if (operator != null) _Operator(operator),
            Expanded(child: child),
          ],
        ),
      ),
    );
  }
}

class _Operator extends StatelessWidget {
  const _Operator(this.symbol, {this.color});

  final String symbol;

  /// The secondary text color if null.
  final Color? color;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 20,
    child: ExcludeSemantics(
      child: Text(
        symbol,
        style: Theme.of(context).textTheme.bodyLarge!
            .copyWith(color: color ?? AppColors.of(context).textSecondary),
      ),
    ),
  );
}

/// Protein content of the common food or product picked, which the entry
/// takes as it is: the cross of the name field takes it away to type
/// another.
class LockedProtein extends StatelessWidget {
  const LockedProtein({super.key, required this.form});

  final EntryFormState form;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final locale = context.localeName;
    final per = parseGrams(form.proteinPerReference) ?? 0;
    final reference = parseGrams(form.reference) ?? defaultReferenceGrams;
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l10n.formProteinLine, style: textTheme.bodyLarge),
              // Where the value comes from: the Ciqual table, or a product
              // of the user, marked like the products among the
              // suggestions.
              if (form.fromCiqual)
                Text(l10n.formCiqual, style: textTheme.bodySmall)
              else
                Row(
                  children: [
                    Icon(
                      form.fromRecipe ? recipeIcon : LucideIcons.shoppingBasket,
                      size: 13,
                      color: AppColors.of(context).textSecondary,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      form.fromRecipe
                          ? l10n.formRecipeSource
                          : l10n.formSavedSource,
                      style: textTheme.bodySmall,
                    ),
                  ],
                ),
            ],
          ),
        ),
        Text(
          l10n.formPerReference(
            l10n.grams(formatProtein(per, locale)),
            '${formatGrams(reference, locale)} '
            '${quantityUnitSymbol(l10n, form.unit)}',
          ),
          style: textTheme.bodyLarge!.copyWith(fontWeight: FontWeight.w600),
        ),
      ],
    );
  }
}

/// Number of portions of the quantity, with buttons to the whole number
/// below or above it; a count typed in grams can fall between two.
class PortionCounter extends StatelessWidget {
  const PortionCounter({
    super.key,
    required this.count,
    required this.locale,
    required this.onChanged,
    this.lessTooltip,
    this.moreTooltip,
    this.max = maxPortions,
  });

  /// Null while the quantity is not valid.
  final double? count;

  /// Most portions the + button reaches.
  final int max;
  final String locale;
  final ValueChanged<int> onChanged;

  /// Screen reader texts of the buttons; those of portions if null.
  final String? lessTooltip;
  final String? moreTooltip;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final count = this.count;
    final whole = count != null && (count - count.round()).abs() < 1e-9;
    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            onPressed: count != null && count > 1 + 1e-9
                ? () => onChanged(stepPortions(count, up: false))
                : null,
            tooltip: lessTooltip ?? l10n.lessPortion,
            visualDensity: VisualDensity.compact,
            icon: const Icon(LucideIcons.minus, size: 20),
          ),
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 32),
            child: Text(
              count == null ? '–' : NumberFormat('#0.#', locale).format(count),
              textAlign: TextAlign.center,
              style: textTheme.titleMedium!.copyWith(
                color: count == null || whole ? null : colors.accentText,
              ),
            ),
          ),
          IconButton(
            onPressed: count == null || count < max - 1e-9
                ? () => onChanged(
                    count == null
                        ? 1
                        : stepPortions(count, up: true).clamp(1, max),
                  )
                : null,
            tooltip: moreTooltip ?? l10n.morePortion,
            visualDensity: VisualDensity.compact,
            icon: const Icon(LucideIcons.plus, size: 20),
          ),
        ],
      ),
    );
  }
}

/// Options of equal width, the selected one on a sliding pill.
class OptionSelector<T> extends StatelessWidget {
  const OptionSelector({
    super.key,
    required this.values,
    required this.selected,
    required this.label,
    required this.onChanged,
    this.disabled = const {},
  });

  final List<T> values;
  final T selected;
  final String Function(T value) label;
  final ValueChanged<T> onChanged;

  /// Options shown as unavailable, which still call [onChanged] when tapped.
  final Set<T> disabled;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final style = Theme.of(context).textTheme.bodyMedium!;

    Widget option(T value) {
      final isSelected = value == selected;
      final isDisabled = disabled.contains(value);
      final color = isSelected
          ? colors.onSelection
          : colors.textSecondary.withValues(alpha: isDisabled ? 0.5 : 1);
      return Semantics(
        button: true,
        selected: isSelected,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(9),
            onTap: () => onChanged(value),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (isDisabled) ...[
                    Icon(LucideIcons.bellOff, size: 14, color: color),
                    const SizedBox(width: 5),
                  ],
                  Flexible(
                    child: Text(
                      label(value),
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: style.copyWith(
                        color: color,
                        fontWeight: isSelected
                            ? FontWeight.w600
                            : FontWeight.w400,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(12),
      ),
      child: SlidingSelector(
        selectedIndex: values.indexOf(selected),
        gap: 6,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
        children: [for (final value in values) option(value)],
      ),
    );
  }
}

/// Box saving what the form adds as well: a product, a recipe.
class SaveOption extends StatelessWidget {
  const SaveOption({
    super.key,
    required this.value,
    required this.label,
    required this.hint,
    required this.onChanged,
  });

  final bool value;
  final String label;

  /// Why the option is not available, under its label.
  final String? hint;

  /// Null while the option is not available.
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final onChanged = this.onChanged;
    final enabled = onChanged != null;
    final labelStyle = textTheme.bodyLarge!.copyWith(
      color: enabled ? null : colors.textSecondary,
    );
    // Height of the line of the label, so the box can be centered on it
    // whatever the text size chosen on the phone.
    final line = TextPainter(
      text: TextSpan(text: label, style: labelStyle),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final lineHeight = line.height;
    line.dispose();

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: enabled ? () => onChanged(!value) : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // The box itself sits on the left edge of the button below:
              // its larger tap area overflows, the whole row being tappable.
              SizedBox(
                width: 18,
                height: lineHeight,
                child: Center(
                  child: SizedBox.square(
                    dimension: 18,
                    child: OverflowBox(
                      maxWidth: 40,
                      maxHeight: 40,
                      child: Checkbox(
                        value: value,
                        onChanged: enabled
                            ? (checked) => onChanged(checked ?? false)
                            : null,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: labelStyle),
                    if (hint case final hint?)
                      Text(
                        hint,
                        style: textTheme.bodySmall!.copyWith(fontSize: 11),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
