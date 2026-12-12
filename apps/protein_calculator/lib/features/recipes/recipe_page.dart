import 'dart:async';

import 'package:design/widgets/content_width.dart';
import 'package:design/widgets/user_action.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:food_data/grams.dart';
import 'package:food_data/open_food_facts.dart';
import 'package:food_data/product_name.dart';
import 'package:food_data/quantity_unit.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:protein_calculator/core/domain/creatine.dart';
import 'package:protein_calculator/core/domain/entry_mode.dart';
import 'package:protein_calculator/core/domain/portions.dart';
import 'package:protein_calculator/core/domain/protein_amount.dart';
import 'package:protein_calculator/core/domain/recipe_calc.dart';
import 'package:protein_calculator/core/food_facts/product_lookup.dart';
import 'package:protein_calculator/core/foods/common_foods_provider.dart';
import 'package:protein_calculator/core/formatting.dart';
import 'package:protein_calculator/core/providers.dart';
import 'package:protein_calculator/core/router.dart';
import 'package:protein_calculator/core/theme.dart';
import 'package:protein_calculator/core/widgets/creatine_mark.dart';
import 'package:protein_calculator/core/widgets/locale_name.dart';
import 'package:protein_calculator/core/widgets/product_description.dart';
import 'package:protein_calculator/features/entry_form/calculation_card.dart';
import 'package:protein_calculator/features/entry_form/creatine_counter.dart';
import 'package:protein_calculator/features/entry_form/entry_form_state.dart';
import 'package:protein_calculator/features/entry_form/entry_time.dart';
import 'package:protein_calculator/features/entry_form/suggestions.dart';
import 'package:protein_calculator/features/recipes/recipe_form_notifier.dart';
import 'package:protein_calculator/features/recipes/recipe_form_state.dart';
import 'package:protein_calculator/features/scan/scan_button.dart';
import 'package:protein_calculator/l10n/app_localizations.dart';
import 'package:shared_l10n/shared_l10n.dart';

/// How long the page scrolls to an ingredient, or back to the search.
const _revealDuration = Duration(milliseconds: 250);

/// Creates or edits a recipe: its ingredients, each unfolded to set its
/// quantity, its weight once cooked, and the parts it is cut in.
class RecipePage extends ConsumerWidget {
  const RecipePage({super.key, required this.args});

  final RecipeFormArgs args;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final shared = SharedLocalizations.of(context);
    final form = ref.watch(recipeFormProvider(args)).value;
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(LucideIcons.x),
          tooltip: shared.close,
          onPressed: () => context.pop(),
        ),
        title: Text(switch (args) {
          EditRecipeArgs() => l10n.editRecipeTitle,
          EditRecipeEntryArgs() => l10n.editEntryTitle,
          NewRecipeArgs() => l10n.newRecipeTitle,
        }),
      ),
      body: ContentWidth(
        child: form == null
            ? const SizedBox.shrink()
            : _RecipeView(key: ValueKey(form.revision), args: args, form: form),
      ),
    );
  }
}

class _RecipeView extends ConsumerStatefulWidget {
  const _RecipeView({super.key, required this.args, required this.form});

  final RecipeFormArgs args;

  /// Values the text fields start with.
  final RecipeFormState form;

  @override
  ConsumerState<_RecipeView> createState() => _RecipeViewState();
}

class _RecipeViewState extends ConsumerState<_RecipeView> {
  late final _name = TextEditingController(text: widget.form.name);
  late final _cooked = TextEditingController(text: widget.form.cookedGrams);
  late final _eaten = TextEditingController(text: widget.form.eatenGrams);
  final _search = TextEditingController();
  final _searchFocus = FocusNode();
  final _searchKey = GlobalKey();
  bool _saving = false;

  /// Whether the creatine counter shows: while creatine is tracked, or for
  /// a recipe that has some, even once it is no longer tracked.
  bool _creatineShown = false;

  /// Whether the product of a barcode scanned is being looked up.
  bool _lookingUp = false;

  RecipeFormNotifier get _notifier =>
      ref.read(recipeFormProvider(widget.args).notifier);

  @override
  void dispose() {
    _name.dispose();
    _cooked.dispose();
    _eaten.dispose();
    _search.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  /// Adds an ingredient, which unfolds and takes the focus when it has a
  /// quantity to type; the search keeps it otherwise, for the next one.
  void _picked(VoidCallback add) {
    add();
    _search.clear();
    setState(() {});
  }

  /// Folds the ingredient just filled in and goes back to the search, for
  /// the next one.
  void _nextIngredient() {
    _notifier.expand(null);
    _searchFocus.requestFocus();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final search = _searchKey.currentContext;
      if (search == null || !search.mounted) return;
      unawaited(
        Scrollable.ensureVisible(
          search,
          alignment: 0.5,
          duration: _revealDuration,
          curve: Curves.easeOutCubic,
        ),
      );
    });
  }

  /// Scans a barcode and adds its product as an ingredient, then tells
  /// what Open Food Facts could not.
  Future<void> _scan() async {
    final messenger = ScaffoldMessenger.of(context);
    final l10n = AppLocalizations.of(context);
    final shared = SharedLocalizations.of(context);
    final language = Localizations.localeOf(context).languageCode;
    FocusScope.of(context).unfocus();
    if (!await readScanNotice(context, ref) || !mounted) return;
    final barcode = await context.push<String>(AppRoutes.scan);
    if (barcode == null || !mounted) return;

    setState(() => _lookingUp = true);
    final result = await runUserAction(
      messenger,
      shared,
      () => _notifier.scanned(barcode, language: language),
    );
    if (!mounted) return;
    setState(() => _lookingUp = false);
    final message = switch (result) {
      null || SavedProductFound() => null,
      ScannedProductFound(:final scan) =>
        scan.proteinPer100 == null ? l10n.scanNoProtein : null,
      ProductNotFound(:final storeCode) =>
        storeCode ? l10n.scanStoreCode : l10n.scanNotFound,
      ProductLookupFailed(:final problem) => switch (problem) {
        FoodFactsProblem.offline => l10n.scanOffline,
        FoodFactsProblem.busy => l10n.scanBusy,
        FoodFactsProblem.timeout ||
        FoodFactsProblem.failed => l10n.scanUnavailable,
      },
    };
    if (message != null) {
      messenger.showSnackBar(SnackBar(content: Text(message)));
    }
  }

  /// Tells the weight eaten rather than the parts, or the other way, the
  /// weight starting as that of the parts.
  void _setEatenByWeight(bool value) {
    _notifier.setEatenByWeight(value);
    final grams = ref.read(recipeFormProvider(widget.args)).value?.eatenGrams;
    if (grams != null && grams != _eaten.text) _eaten.text = grams;
  }

  Future<void> _submit() async {
    final messenger = ScaffoldMessenger.of(context);
    final shared = SharedLocalizations.of(context);
    FocusScope.of(context).unfocus();
    setState(() => _saving = true);
    final saved =
        await runUserAction(messenger, shared, _notifier.submit) ?? false;
    if (!mounted) return;
    if (saved) {
      context.pop();
    } else {
      setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final locale = context.localeName;
    final language = Localizations.localeOf(context).languageCode;
    final form = ref.watch(recipeFormProvider(widget.args)).value!;
    final totals = form.totals;
    final forDay = switch (widget.args) {
      NewRecipeArgs(:final forDay) => forDay,
      EditRecipeArgs() => false,
      EditRecipeEntryArgs() => true,
    };
    final forEntry = widget.args is EditRecipeEntryArgs;
    final unit = form.unit;
    final creatine = ref.watch(creatineSettingsProvider).value;
    _creatineShown =
        _creatineShown ||
        (creatine?.enabled ?? false) ||
        form.creatineDoses > 0;

    final query = _search.text;
    final suggestions = query.trim().isEmpty
        ? const <Suggestion>[]
        : matchSuggestions(
            query: query,
            products: ref.watch(productsProvider).value ?? const [],
            foods: ref.watch(commonFoodsProvider).value ?? const [],
            languageCode: language,
            includeRecipes: false,
          );
    final exactMatch = suggestions.any(
      (s) =>
          productNameKey(switch (s) {
            ProductSuggestion(:final product) => product.name,
            FoodSuggestion(:final food) => food.name(language),
          }) ==
          productNameKey(query),
    );

    String? nameError() {
      if (form.errors.contains(RecipeFormError.nameRequired)) {
        return l10n.errorNameRequired;
      }
      if (form.errors.contains(RecipeFormError.nameTaken)) {
        return l10n.errorNameTaken;
      }
      if (form.errors.contains(RecipeFormError.deleted)) {
        return forEntry ? l10n.recipeEntryDeleted : l10n.recipeDeleted;
      }
      return null;
    }

    return SafeArea(
      top: false,
      child: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(18, 4, 18, 16),
              children: [
                _Label(l10n.formName),
                TextField(
                  controller: _name,
                  textCapitalization: TextCapitalization.sentences,
                  inputFormatters: [
                    LengthLimitingTextInputFormatter(maxNameLength),
                  ],
                  onChanged: _notifier.setName,
                  decoration: InputDecoration(
                    hintText: l10n.recipeNameHint,
                    errorText: nameError(),
                  ),
                ),
                _Label(l10n.recipeIngredients),
                for (final (index, ingredient) in form.ingredients.indexed)
                  _IngredientTile(
                    key: ValueKey(ingredient.id),
                    ingredient: ingredient,
                    expanded: form.expanded == index,
                    invalid:
                        form.expanded == index &&
                        form.errors.contains(RecipeFormError.invalidIngredient),
                    locale: locale,
                    onToggle: () =>
                        _notifier.expand(form.expanded == index ? null : index),
                    onChange: (change) =>
                        _notifier.updateIngredient(index, change),
                    onCount: (count) => _notifier.setCount(index, count),
                    onRemove: () => _notifier.removeIngredient(index),
                    onDone: _nextIngredient,
                  ),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: TextField(
                        key: _searchKey,
                        controller: _search,
                        focusNode: _searchFocus,
                        onChanged: (_) => setState(() {}),
                        textCapitalization: TextCapitalization.sentences,
                        inputFormatters: [
                          LengthLimitingTextInputFormatter(maxNameLength),
                        ],
                        textInputAction: TextInputAction.done,
                        onSubmitted: (value) {
                          if (value.trim().isNotEmpty) {
                            _picked(() => _notifier.addFree(value));
                          }
                        },
                        decoration: InputDecoration(
                          hintText: l10n.recipeAddIngredient,
                          prefixIcon: Icon(
                            LucideIcons.search,
                            size: 20,
                            color: colors.textSecondary,
                          ),
                          errorText:
                              form.errors.contains(RecipeFormError.noIngredient)
                              ? l10n.recipeNoIngredient
                              : null,
                        ),
                      ),
                    ),
                    if (!kIsWeb) ...[
                      const SizedBox(width: 8),
                      ScanButton(
                        onPressed: _lookingUp ? null : _scan,
                        busy: _lookingUp,
                      ),
                    ],
                  ],
                ),
                if (query.trim().isNotEmpty)
                  _IngredientSuggestions(
                    suggestions: suggestions,
                    free: exactMatch ? null : query.trim(),
                    locale: locale,
                    onSelected: (suggestion) => _picked(
                      () => switch (suggestion) {
                        ProductSuggestion(:final product) =>
                          _notifier.addProduct(product),
                        FoodSuggestion(:final food) => _notifier.addFood(
                          food,
                          language,
                        ),
                      },
                    ),
                    onFree: (name) => _picked(() => _notifier.addFree(name)),
                  ),
                _Label(
                  unit == QuantityUnit.milliliters
                      ? l10n.recipeCookedVolume
                      : l10n.recipeCookedWeight,
                ),
                GramsField(
                  controller: _cooked,
                  onChanged: _notifier.setCookedGrams,
                  errorText: null,
                  unit: unit,
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 6, left: 4),
                  child: Text(
                    l10n.recipeIngredientsWeight(
                      formatQuantity(l10n, form.ingredientsWeight, unit),
                    ),
                    style: textTheme.bodySmall,
                  ),
                ),
                _Label(l10n.recipeParts),
                _PartsCard(
                  parts: form.parts,
                  totals: totals,
                  locale: locale,
                  onParts: _notifier.setParts,
                  accent: !forDay,
                ),
                if (_creatineShown) ...[
                  _Label(l10n.recipeCreatinePerPart, icon: creatineIcon),
                  CreatineCounter(
                    doses: form.creatineDoses,
                    doseGrams: creatine?.doseGrams ?? defaultCreatineDoseGrams,
                    locale: locale,
                    onChanged: _notifier.setCreatineDoses,
                  ),
                ],
                if (forDay) ...[
                  _Label(
                    totals != null && form.eatenWeighed(totals)
                        ? l10n.recipeEatenQuantity
                        : l10n.recipeEatenParts,
                  ),
                  _EatenCard(
                    form: form,
                    totals: totals,
                    locale: locale,
                    grams: _eaten,
                    onParts: _notifier.setEatenParts,
                    onGrams: _notifier.setEatenGrams,
                    onByWeight: _setEatenByWeight,
                  ),
                ],
                if (forEntry) ...[
                  _Label(l10n.formWhen),
                  EntryTime(
                    time: form.time,
                    now: ref.watch(clockProvider)(),
                    locale: locale,
                    canReset: false,
                    errorText: form.errors.contains(RecipeFormError.futureTime)
                        ? l10n.errorFutureTime
                        : null,
                    onChanged: (time) {
                      if (time != null) _notifier.setTime(time);
                    },
                  ),
                ],
                if (form.errors.contains(RecipeFormError.invalidProtein))
                  Padding(
                    padding: const EdgeInsets.only(top: 8, left: 4),
                    child: Text(
                      l10n.recipeInvalidProtein,
                      style: textTheme.bodySmall!.copyWith(
                        color: colors.accentText,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (forDay)
                  SaveOption(
                    value: form.keep,
                    label: l10n.recipeKeep,
                    // A recipe saved needs a name of its own.
                    hint: form.nameTaken ? l10n.errorNameTaken : null,
                    onChanged: form.nameTaken ? null : _notifier.setKeep,
                  ),
                FilledButton(
                  onPressed: _saving ? null : _submit,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(52),
                  ),
                  child: Text(
                    forEntry
                        ? l10n.save
                        : forDay
                        ? l10n.addEntry
                        : l10n.recipeSave,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text, {this.icon});

  final String text;

  /// Shown before the text, in the blue of creatine: only creatine has one,
  /// as in the entry form.
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final icon = this.icon;
    final label = Text(
      text,
      style: Theme.of(context).textTheme.bodyMedium!
          .copyWith(color: AppColors.of(context).textSecondary),
    );
    return Padding(
      padding: const EdgeInsets.only(top: 12, bottom: 6),
      child: icon == null
          ? label
          : Row(
              children: [
                Icon(
                  icon,
                  size: 16,
                  color: ProteinColors.of(context).creatineText,
                ),
                const SizedBox(width: 6),
                label,
              ],
            ),
    );
  }
}

/// Icon of an ingredient from a saved product, as among the suggestions of
/// the entry form; the others have none.
IconData? _sourceIcon(IngredientSource source) => switch (source) {
  IngredientSource.product => LucideIcons.shoppingBasket,
  IngredientSource.food || IngredientSource.free => null,
};

/// An ingredient: folded, its name, quantity and protein; unfolded, the
/// calculation of its quantity.
class _IngredientTile extends StatelessWidget {
  const _IngredientTile({
    super.key,
    required this.ingredient,
    required this.expanded,
    required this.invalid,
    required this.locale,
    required this.onToggle,
    required this.onChange,
    required this.onCount,
    required this.onRemove,
    required this.onDone,
  });

  final IngredientDraft ingredient;
  final bool expanded;

  /// Called once its last value is typed, from the keyboard.
  final VoidCallback onDone;

  /// Whether its values keep the recipe from being saved.
  final bool invalid;
  final String locale;
  final VoidCallback onToggle;
  final void Function(EntryFormState Function(EntryFormState)) onChange;
  final ValueChanged<int> onCount;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final form = ingredient.form;
    final values = ingredient.values;
    final quantity = switch (values) {
      IngredientValues(mode: EntryMode.perQuantity, :final consumedGrams?) =>
        formatQuantity(l10n, consumedGrams, values.unit),
      IngredientValues(mode: EntryMode.direct, :final proteinGrams?)
          when ingredient.count != 1 =>
        l10n.recipeDirectCount(
          formatGrams(ingredient.count, locale),
          _proteinText(l10n, proteinGrams, locale),
        ),
      _ => null,
    };

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: colors.surfaceRaised,
        borderRadius: BorderRadius.circular(16),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: onToggle,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  SizedBox(
                    width: 16,
                    child: switch (_sourceIcon(ingredient.source)) {
                      final icon? => Icon(
                        icon,
                        size: 16,
                        color: colors.textSecondary,
                      ),
                      null => null,
                    },
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: form.name.isEmpty
                                ? l10n.recipeIngredientName
                                : form.name,
                          ),
                          if (quantity != null)
                            TextSpan(
                              text: '  $quantity',
                              style: textTheme.bodySmall,
                            ),
                        ],
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodyLarge,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    values == null
                        ? '–'
                        : _proteinText(l10n, values.protein, locale),
                    style: textTheme.bodyLarge!.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Icon(
                    expanded ? LucideIcons.chevronUp : LucideIcons.chevronDown,
                    size: 18,
                    color: colors.textSecondary,
                  ),
                ],
              ),
            ),
          ),
          if (expanded) ...[
            Divider(
              height: 1,
              color: colors.textSecondary.withValues(alpha: 0.25),
            ),
            _IngredientEditor(
              tile: context,
              ingredient: ingredient,
              invalid: invalid,
              locale: locale,
              onChange: onChange,
              onCount: onCount,
              onRemove: onRemove,
              onDone: onDone,
            ),
          ],
        ],
      ),
    );
  }
}

/// The values of an unfolded ingredient, typed like those of an entry.
class _IngredientEditor extends StatefulWidget {
  const _IngredientEditor({
    required this.tile,
    required this.ingredient,
    required this.invalid,
    required this.locale,
    required this.onChange,
    required this.onCount,
    required this.onRemove,
    required this.onDone,
  });

  /// The ingredient, header included, brought into view when unfolded.
  final BuildContext tile;
  final IngredientDraft ingredient;
  final bool invalid;
  final String locale;
  final void Function(EntryFormState Function(EntryFormState)) onChange;
  final ValueChanged<int> onCount;
  final VoidCallback onRemove;
  final VoidCallback onDone;

  @override
  State<_IngredientEditor> createState() => _IngredientEditorState();
}

class _IngredientEditorState extends State<_IngredientEditor> {
  late final EntryFormState _start = widget.ingredient.form;
  late final _name = TextEditingController(text: _start.name);
  late final _protein = TextEditingController(text: _start.protein);
  late final _consumed = TextEditingController(text: _start.consumed);
  late final _per = TextEditingController(text: _start.proteinPerReference);
  late final _reference = TextEditingController(text: _start.reference);
  final _nameFocus = FocusNode();
  final _proteinFocus = FocusNode();
  final _consumedFocus = FocusNode();

  @override
  void initState() {
    super.initState();
    // Unfolded, it comes into view with its first value to type selected:
    // its name while it has none, or else its quantity, or its protein
    // typed directly.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final form = widget.ingredient.form;
      final free = widget.ingredient.source == IngredientSource.free;
      final (focus, text) = switch (form.mode) {
        _ when free && form.name.trim().isEmpty => (_nameFocus, _name),
        EntryMode.perQuantity => (_consumedFocus, _consumed),
        EntryMode.direct when free => (_proteinFocus, _protein),
        EntryMode.direct => (null, null),
      };
      if (focus != null && text != null) {
        text.selection = TextSelection(
          baseOffset: 0,
          extentOffset: text.text.length,
        );
        focus.requestFocus();
      }
      _reveal();
      // Again once the keyboard took its room.
      Future.delayed(const Duration(milliseconds: 350), _reveal);
    });
  }

  void _reveal() {
    final tile = widget.tile;
    if (!mounted || !tile.mounted) return;
    unawaited(
      Scrollable.ensureVisible(
        tile,
        alignment: 0.05,
        duration: _revealDuration,
        curve: Curves.easeOutCubic,
      ),
    );
  }

  @override
  void dispose() {
    for (final controller in [_name, _protein, _consumed, _per, _reference]) {
      controller.dispose();
    }
    for (final focus in [_nameFocus, _proteinFocus, _consumedFocus]) {
      focus.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final ingredient = widget.ingredient;
    final form = ingredient.form;
    final free = ingredient.source == IngredientSource.free;

    final Widget values;
    if (form.mode == EntryMode.perQuantity) {
      values = CalculationCard(
        form: form,
        locale: widget.locale,
        consumed: _consumed,
        per: _per,
        reference: _reference,
        compact: true,
        totalLabel: l10n.formProteinLine,
        consumedFocus: _consumedFocus,
        onDone: widget.onDone,
        onPortions: (count) {
          final portion = form.portionGrams;
          if (portion == null) return;
          final text = gramsText(
            count.clamp(1, maxPortionsOf(portion)) * portion,
          );
          _consumed.text = text;
          widget.onChange((f) => f.copyWith(consumed: text));
        },
        onConsumed: (value) => widget.onChange(
          (f) => f.edited(EntryFormField.consumed).copyWith(consumed: value),
        ),
        onUnit: (unit) => widget.onChange((f) => f.copyWith(unit: unit)),
        onPer: (value) => widget.onChange(
          (f) => f
              .edited(EntryFormField.proteinPerReference)
              .copyWith(proteinPerReference: value),
        ),
        onReference: (value) => widget.onChange(
          (f) => f.edited(EntryFormField.reference).copyWith(reference: value),
        ),
        error: (_) => null,
        fill: (_) => null,
      );
    } else if (form.picked) {
      // A product whose protein is typed per portion: so many portions.
      final protein = parseGrams(form.protein) ?? 0;
      values = Row(
        children: [
          PortionCounter(
            count: ingredient.count,
            locale: widget.locale,
            onChanged: widget.onCount,
          ),
          const SizedBox(width: 8),
          Text(
            '×',
            style: textTheme.bodyLarge!.copyWith(color: colors.textSecondary),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              _proteinText(l10n, protein, widget.locale),
              style: textTheme.bodyLarge,
            ),
          ),
        ],
      );
    } else {
      values = GramsField(
        controller: _protein,
        focusNode: _proteinFocus,
        onDone: widget.onDone,
        decimal: true,
        onChanged: (value) => widget.onChange(
          (f) => f.edited(EntryFormField.protein).copyWith(protein: value),
        ),
        errorText: null,
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (free) ...[
            TextField(
              controller: _name,
              focusNode: _nameFocus,
              textInputAction: TextInputAction.next,
              textCapitalization: TextCapitalization.sentences,
              inputFormatters: [
                LengthLimitingTextInputFormatter(maxNameLength),
              ],
              onChanged: (value) =>
                  widget.onChange((f) => f.copyWith(name: value)),
              decoration: InputDecoration(hintText: l10n.recipeIngredientName),
            ),
            const SizedBox(height: 10),
            OptionSelector(
              values: EntryMode.values,
              selected: form.mode,
              label: (value) => switch (value) {
                EntryMode.direct => l10n.modeDirect,
                EntryMode.perQuantity => l10n.modePerQuantity,
              },
              onChanged: (mode) =>
                  widget.onChange((f) => f.copyWith(mode: mode)),
            ),
            const SizedBox(height: 10),
          ],
          values,
          if (widget.invalid)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                l10n.recipeInvalidIngredient,
                style: textTheme.bodySmall!.copyWith(color: colors.accentText),
              ),
            ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: widget.onRemove,
              icon: const Icon(LucideIcons.trash2, size: 18),
              label: Text(l10n.recipeRemoveIngredient),
            ),
          ),
        ],
      ),
    );
  }
}

/// Suggestions for the ingredient typed: products, common foods, and the
/// text itself as a food of the recipe only.
class _IngredientSuggestions extends StatelessWidget {
  const _IngredientSuggestions({
    required this.suggestions,
    required this.free,
    required this.locale,
    required this.onSelected,
    required this.onFree,
  });

  final List<Suggestion> suggestions;

  /// Name offered as a food of the recipe only, unless it is a suggestion.
  final String? free;
  final String locale;
  final ValueChanged<Suggestion> onSelected;
  final ValueChanged<String> onFree;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final language = Localizations.localeOf(context).languageCode;

    Widget row({
      IconData? icon,
      required String name,
      String? details,
      required VoidCallback onTap,
    }) => InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          children: [
            SizedBox(
              width: 16,
              child: icon == null
                  ? null
                  : Icon(icon, size: 16, color: colors.textSecondary),
            ),
            const SizedBox(width: 8),
            Expanded(child: Text(name, style: textTheme.bodyLarge)),
            if (details != null) Text(details, style: textTheme.bodySmall),
          ],
        ),
      ),
    );

    final free = this.free;
    return Container(
      margin: const EdgeInsets.only(top: 4),
      decoration: BoxDecoration(
        color: colors.surfaceRaised,
        borderRadius: BorderRadius.circular(10),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (final suggestion in suggestions)
            switch (suggestion) {
              ProductSuggestion(:final product) => row(
                icon: LucideIcons.shoppingBasket,
                name: product.name,
                details: describeProduct(l10n, product),
                onTap: () => onSelected(suggestion),
              ),
              FoodSuggestion(:final food) => row(
                name: food.name(language),
                details: l10n.formPerReference(
                  _proteinText(l10n, food.proteinPer100, locale),
                  formatQuantity(l10n, 100, food.unit),
                ),
                onTap: () => onSelected(suggestion),
              ),
            },
          if (free != null)
            row(
              icon: LucideIcons.pencil,
              name: l10n.recipeAddFree(free),
              onTap: () => onFree(free),
            ),
        ],
      ),
    );
  }
}

/// Grams of protein, written so they are not taken for grams of food.
String _proteinText(AppLocalizations l10n, double grams, String locale) =>
    '${l10n.grams(formatProtein(grams, locale))} ${l10n.proteinUnit}';

/// Result at the bottom of a card: on the accent when it is what the form
/// adds, otherwise quiet. The grams of protein, large, are followed by their
/// unit.
class _Result extends StatelessWidget {
  const _Result({
    required this.label,
    required this.detail,
    required this.protein,
    required this.locale,
    required this.accent,
  });

  final String label;
  final String? detail;
  final double? protein;
  final String locale;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final ink = accent ? colors.onAccent : colors.text;
    final protein = this.protein;
    final detail = this.detail;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
      decoration: BoxDecoration(
        color: accent ? colors.accent : colors.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: textTheme.bodyLarge!.copyWith(
                    color: ink,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (detail != null)
                  Text(
                    detail,
                    style: textTheme.bodySmall!.copyWith(
                      color: ink.withValues(alpha: 0.75),
                    ),
                  ),
              ],
            ),
          ),
          if (protein == null)
            Text('–', style: textTheme.displaySmall!.copyWith(color: ink))
          else
            Text.rich(
              TextSpan(
                children: [
                  TextSpan(text: l10n.grams(formatProtein(protein, locale))),
                  TextSpan(
                    text: ' ${l10n.proteinUnit}',
                    style: textTheme.bodyLarge!.copyWith(
                      color: ink,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              style: textTheme.displaySmall!.copyWith(color: ink),
            ),
        ],
      ),
    );
  }
}

/// Parts of the recipe, and the protein of one part: on the accent, unless
/// the recipe is added to the day, whose parts eaten are what it adds.
class _PartsCard extends StatelessWidget {
  const _PartsCard({
    required this.parts,
    required this.totals,
    required this.locale,
    required this.onParts,
    required this.accent,
  });

  final int parts;
  final RecipeTotals? totals;
  final String locale;
  final ValueChanged<int> onParts;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final totals = this.totals;
    return Container(
      decoration: BoxDecoration(
        color: colors.surfaceRaised,
        borderRadius: BorderRadius.circular(20),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
            child: Row(
              children: [
                PortionCounter(
                  count: parts.toDouble(),
                  locale: locale,
                  onChanged: onParts,
                  lessTooltip: l10n.lessPart,
                  moreTooltip: l10n.morePart,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    // The parts share the weight of the dish; without one,
                    // the count alone.
                    totals == null || totals.weight <= 0
                        ? l10n.recipePartCount(parts)
                        : l10n.recipeTotalWeight(
                            formatQuantity(l10n, totals.weight, totals.unit),
                          ),
                    style: textTheme.bodyMedium!.copyWith(
                      color: colors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          _Result(
            label: l10n.recipeProteinPerPart,
            detail: totals != null && totals.partGrams > 0
                ? l10n.recipePartWeight(
                    formatQuantity(l10n, totals.partGrams, totals.unit),
                  )
                : null,
            protein: totals?.partProtein,
            locale: locale,
            accent: accent,
          ),
        ],
      ),
    );
  }
}

/// What was eaten of a recipe added to the day, or of an entry made from
/// one: parts, or a weight when the recipe has one, and their protein on the
/// accent: what the form adds.
class _EatenCard extends StatelessWidget {
  const _EatenCard({
    required this.form,
    required this.totals,
    required this.locale,
    required this.grams,
    required this.onParts,
    required this.onGrams,
    required this.onByWeight,
  });

  final RecipeFormState form;
  final RecipeTotals? totals;
  final String locale;
  final TextEditingController grams;
  final ValueChanged<int> onParts;
  final ValueChanged<String> onGrams;
  final ValueChanged<bool> onByWeight;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final totals = this.totals;
    final parts = form.eatenParts;
    final weighable = totals != null && RecipeFormState.weighable(totals);
    final weighed = totals != null && form.eatenWeighed(totals);
    final amount = totals == null ? null : form.eatenAmount(totals);
    final doses = totals == null ? 0 : form.eatenCreatineDoses(totals);
    final drink = totals?.unit == QuantityUnit.milliliters;
    final detail = [
      if (amount case PerQuantityAmount(:final consumedGrams, :final unit))
        formatQuantity(l10n, consumedGrams, unit),
      if (doses > 0) l10n.creatineDoses(doses),
    ].join(' · ');
    return Container(
      decoration: BoxDecoration(
        color: colors.surfaceRaised,
        borderRadius: BorderRadius.circular(20),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (weighed)
                  GramsField(
                    controller: grams,
                    onChanged: onGrams,
                    unit: totals.unit,
                    errorText:
                        !form.errors.contains(RecipeFormError.invalidEatenGrams)
                        ? null
                        : drink
                        ? l10n.recipeInvalidEatenMilliliters
                        : l10n.recipeInvalidEatenGrams,
                  )
                else
                  Row(
                    children: [
                      PortionCounter(
                        count: parts.toDouble(),
                        locale: locale,
                        onChanged: onParts,
                        lessTooltip: l10n.lessPart,
                        moreTooltip: l10n.morePart,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          l10n.recipePartCount(parts),
                          style: textTheme.bodyMedium!.copyWith(
                            color: colors.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                if (weighable)
                  TextButton.icon(
                    onPressed: () => onByWeight(!weighed),
                    icon: Icon(
                      weighed ? LucideIcons.hash : LucideIcons.scale,
                      size: 18,
                    ),
                    label: Text(
                      weighed
                          ? l10n.recipeEatenByParts
                          : drink
                          ? l10n.recipeEatenByVolume
                          : l10n.recipeEatenByWeight,
                    ),
                  ),
              ],
            ),
          ),
          _Result(
            label: l10n.recipeEatenProtein,
            detail: detail.isEmpty ? null : detail,
            protein: amount?.proteinGrams,
            locale: locale,
            accent: true,
          ),
        ],
      ),
    );
  }
}
