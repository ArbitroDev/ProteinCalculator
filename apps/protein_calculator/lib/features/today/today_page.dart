import 'dart:math';

import 'package:design/widgets/swipe_to_delete.dart';
import 'package:design/widgets/undo_snack_bar.dart';
import 'package:design/widgets/user_action.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:protein_calculator/core/database/app_database.dart';
import 'package:protein_calculator/core/database/protein_amounts.dart';
import 'package:protein_calculator/core/domain/app_day.dart';
import 'package:protein_calculator/core/domain/christmas.dart';
import 'package:protein_calculator/core/domain/day_progress.dart';
import 'package:protein_calculator/core/domain/day_slot.dart';
import 'package:protein_calculator/core/formatting.dart';
import 'package:protein_calculator/core/providers.dart';
import 'package:protein_calculator/core/router.dart';
import 'package:protein_calculator/core/theme.dart';
import 'package:protein_calculator/core/widgets/creatine_mark.dart';
import 'package:protein_calculator/core/widgets/locale_name.dart';
import 'package:protein_calculator/core/widgets/motion_shaker.dart';
import 'package:protein_calculator/core/widgets/shaker.dart';
import 'package:protein_calculator/features/share/share_choices.dart';
import 'package:protein_calculator/features/share/share_sheet.dart';
import 'package:protein_calculator/features/today/quick_add.dart';
import 'package:protein_calculator/l10n/app_localizations.dart';
import 'package:shared_l10n/shared_l10n.dart';

/// Space above the date: the tops of its capitals meet those of the titles
/// of the other tabs, measured on a device, upright and in landscape.
const _topUpright = 12.8;
const _topLandscape = 12.9;

/// Main tab: the summary of the current app day, then the shaker with one
/// label per entry next to it, swiped to the left to delete the entry. In
/// landscape, the shaker stands on the left and the summary tops the labels.
class TodayPage extends ConsumerStatefulWidget {
  const TodayPage({super.key});

  @override
  ConsumerState<TodayPage> createState() => _TodayPageState();
}

class _TodayPageState extends ConsumerState<TodayPage> with UndoableDeletion {
  /// Where the quick added favorite falls.
  final _shakerKey = GlobalKey();

  /// Adds the favorite without the form: a drop flies from where the button
  /// was touched, [from], into the shaker, then the entry lands, with a few
  /// seconds to undo.
  Future<void> _quickAdd(Product product, Offset from) async {
    final l10n = AppLocalizations.of(context);
    final shared = SharedLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final entries = ref.read(databaseProvider).entriesDao;
    if (!MediaQuery.disableAnimationsOf(context)) {
      final color = ProteinColors.of(context)
          .slot(DaySlot.of(ref.read(clockProvider)()));
      await flyToShaker(
        context,
        from: from,
        shaker: _shakerKey,
        builder: (size) => favoriteStar(size, color),
      );
    }
    final id = await runUserAction(
      messenger,
      shared,
      () => entries.addPortion(product, createdAt: ref.read(clockProvider)()),
    );
    if (id == null) return;
    showUndoSnackBar(
      messenger,
      shared: shared,
      label: l10n.quickAdded(product.name),
      onUndo: () =>
          runUserAction(messenger, shared, () => entries.deleteEntry(id)),
    );
  }

  /// Adds one creatine dose without the form: a pinch of powder flies from
  /// where the button was touched, [from], into the shaker, then the veil
  /// rises, with a few seconds to undo.
  Future<void> _addCreatine(Offset from) async {
    final l10n = AppLocalizations.of(context);
    final shared = SharedLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final entries = ref.read(databaseProvider).entriesDao;
    if (!MediaQuery.disableAnimationsOf(context)) {
      await flyToShaker(
        context,
        from: from,
        shaker: _shakerKey,
        builder: (size) =>
            creatinePowder(size, ProteinColors.of(context).creatineFill),
      );
    }
    final id = await runUserAction(
      messenger,
      shared,
      () => entries.addCreatineDose(createdAt: ref.read(clockProvider)()),
    );
    if (id == null) return;
    showUndoSnackBar(
      messenger,
      shared: shared,
      label: l10n.creatineDoseAdded,
      onUndo: () =>
          runUserAction(messenger, shared, () => entries.deleteEntry(id)),
    );
  }

  Future<void> _delete(Entry entry) {
    final dao = ref.read(databaseProvider).entriesDao;
    return deleteWithUndo(
      id: entry.id,
      delete: () => dao.deleteEntry(entry.id),
      restore: (deleted) => dao.restoreEntry(deleted.$1, deleted.$2),
      label: AppLocalizations.of(context).entryDeleted,
    );
  }

  @override
  Widget build(BuildContext context) {
    final dayKey = ref.watch(currentDayKeyProvider).value;
    final goal = ref.watch(dailyGoalProvider).value;
    if (dayKey == null || goal == null) return const Scaffold();
    final entries = [
      for (final entry
          in ref.watch(dayEntriesProvider(dayKey)).value ?? const <Entry>[])
        if (!isDeleted(entry.id)) entry,
    ];
    final locale = context.localeName;
    final share = ref.watch(dayShareProvider(dayKey));
    final favorite = ref.watch(favoriteProductProvider);
    final creatine =
        ref.watch(creatineSettingsProvider).value?.enabled ?? false;
    final christmas = ref.watch(christmasActiveProvider);

    void onShare() => showShareSheet(
      context,
      dayShareChoices(context, share, timelineFirst: false),
    );

    if (MediaQuery.orientationOf(context) == Orientation.landscape) {
      return _WithShareButton(
        onShare: onShare,
        below: christmas && isChristmasSeason(dayKey)
            ? _ChristmasCountdown(dayKey: dayKey)
            : null,
        child: SafeArea(
          child: Padding(
            // The top of the date at the height of the top of the titles of
            // the other tabs, as upright.
            padding: const EdgeInsets.fromLTRB(8, _topLandscape, 16, 12),
            child: _ShakerWithLabels(
              shakerKey: _shakerKey,
              entries: entries,
              goal: goal,
              locale: locale,
              onDelete: _delete,
              // The add button of the tab bar is close at hand.
              header: _Summary(
                dayKey: dayKey,
                entries: entries,
                goal: goal,
                locale: locale,
                favorite: favorite,
                onQuickAdd: _quickAdd,
                onAddCreatine: creatine ? _addCreatine : null,
                compact: true,
              ),
            ),
          ),
        ),
      );
    }

    return _WithShareButton(
      onShare: onShare,
      // Over the page, under the share button: it moves nothing.
      below: christmas && isChristmasSeason(dayKey)
          ? _ChristmasCountdown(dayKey: dayKey)
          : null,
      child: SafeArea(
        child: Padding(
          // Lined up with the tab bar; the top of the date at the height of
          // the top of the titles of the other tabs, centered in their app
          // bar, though the date is larger.
          padding: const EdgeInsets.fromLTRB(16, _topUpright, 16, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Summary(
                dayKey: dayKey,
                entries: entries,
                goal: goal,
                locale: locale,
                favorite: favorite,
                onQuickAdd: _quickAdd,
                onAddCreatine: creatine ? _addCreatine : null,
              ),
              // Keeps the shaker at its size, the labels at their width: the
              // room the summary gave up stays above the shaker.
              const SizedBox(height: 30),
              Expanded(
                child: _ShakerWithLabels(
                  shakerKey: _shakerKey,
                  entries: entries,
                  goal: goal,
                  locale: locale,
                  onDelete: _delete,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Date, total and goal, what is left, and under them the add button: the
/// quick add of the [favorite] if any, otherwise the form, which landscape
/// leaves to the tab bar; and next to it the button adding one creatine
/// dose, while creatine is tracked.
class _Summary extends StatelessWidget {
  const _Summary({
    required this.dayKey,
    required this.entries,
    required this.goal,
    required this.locale,
    required this.favorite,
    required this.onQuickAdd,
    required this.onAddCreatine,
    this.compact = false,
  });

  final int dayKey;
  final List<Entry> entries;
  final double goal;
  final String locale;
  final Product? favorite;
  final void Function(Product product, Offset from) onQuickAdd;

  /// Null while creatine is not tracked.
  final ValueChanged<Offset>? onAddCreatine;

  /// Smaller, without the add button, for landscape.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final colors = AppColors.of(context);
    String grams(double value) => formatGrams(value, locale);

    final total = entries.proteinGrams;
    final reached = isGoalReached(total, goal);
    final dateStyle = textTheme.headlineSmall!.copyWith(
      fontSize: compact ? 21 : 26,
    );
    final status = textTheme.bodyLarge!.copyWith(
      fontSize: 14,
      color: colors.textSecondary,
    );
    final favorite = this.favorite;
    final add = favorite != null
        ? QuickAddButton(
            product: favorite,
            locale: locale,
            onPressed: (from) => onQuickAdd(favorite, from),
          )
        : compact
        ? null
        : FilledButton.icon(
            onPressed: () => context.push(AppRoutes.newEntry),
            style: FilledButton.styleFrom(
              minimumSize: const Size(0, 52),
              padding: const EdgeInsets.fromLTRB(14, 10, 18, 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              textStyle: textTheme.labelLarge!.copyWith(fontSize: 16),
            ),
            icon: const Icon(LucideIcons.plus, size: 24),
            label: Text(l10n.addEntry),
          );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Text(
                formatLongDate(dateOfDayKey(dayKey), locale),
                style: dateStyle,
              ),
            ),
            // Room for the share button, drawn over the page.
            const SizedBox(width: shareButtonSize),
          ],
        ),
        SizedBox(height: compact ? 4 : 10),
        ExcludeSemantics(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            // The total, orange once the goal is reached, then the
            // goal, smaller and lighter: 120 g / 140 g.
            child: Text.rich(
              TextSpan(
                text: grams(total),
                children: [
                  TextSpan(
                    text: ' ${l10n.gramsUnit}',
                    style: textTheme.displayLarge!.copyWith(
                      fontSize: 26,
                      color: reached ? colors.accentText : null,
                    ),
                  ),
                  TextSpan(
                    text: ' / ${grams(goal)}',
                    style: textTheme.displayLarge!.copyWith(
                      fontSize: compact ? 28 : 34,
                      fontWeight: FontWeight.w600,
                      color: colors.textSecondary,
                    ),
                  ),
                  TextSpan(
                    text: ' ${l10n.gramsUnit}',
                    style: textTheme.displayLarge!.copyWith(
                      fontSize: 26,
                      fontWeight: FontWeight.w600,
                      color: colors.textSecondary,
                    ),
                  ),
                ],
              ),
              style: textTheme.displayLarge!.copyWith(
                fontSize: compact ? 54 : 68,
                color: reached ? colors.accentText : null,
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text.rich(
          TextSpan(
            children: [
              TextSpan(text: l10n.todayEntryCount(entries.length)),
              const TextSpan(text: ' · '),
              if (reached) ...[
                WidgetSpan(
                  alignment: PlaceholderAlignment.middle,
                  child: Icon(
                    LucideIcons.circleCheck,
                    size: 16,
                    color: colors.accentText,
                  ),
                ),
                const TextSpan(text: ' '),
                TextSpan(
                  text: l10n.todayGoalReached,
                  style: status.copyWith(
                    color: colors.accentText,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ] else
                // From the total as shown, rounded, so both agree.
                TextSpan(
                  text: l10n.todayRemaining(
                    grams(gramsLeft(total, goal).toDouble()),
                  ),
                ),
              // The mark of the days creatine was taken, even once it is no
              // longer tracked.
              if (entries.creatineDoses > 0) ...[
                const TextSpan(text: ' · '),
                WidgetSpan(
                  alignment: PlaceholderAlignment.middle,
                  child: const CreatineCheck(size: 16, labelled: true),
                ),
              ],
            ],
          ),
          style: status,
        ),
        // The add button under the summary, as wide as its content, so the
        // total keeps its room: the quick add of the favorite, or else the form,
        // which landscape leaves to the tab bar.
        if (add != null || onAddCreatine != null) ...[
          SizedBox(height: compact ? 8 : 12),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (add != null) Flexible(child: add),
              if (add != null && onAddCreatine != null)
                const SizedBox(width: 8),
              if (onAddCreatine case final onAddCreatine?)
                CreatineButton(onPressed: onAddCreatine),
            ],
          ),
        ],
      ],
    );
  }
}

/// Days left until Christmas, in a small upright badge under the share
/// button: a gift, the number of days and "days", or "Christmas" on the day.
class _ChristmasCountdown extends StatelessWidget {
  const _ChristmasCountdown({required this.dayKey});

  final int dayKey;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final days = daysUntilChristmas(dayKey);
    return Semantics(
      label: days == 0 ? l10n.christmasDay : l10n.christmasCountdown(days),
      excludeSemantics: true,
      child: Container(
        constraints: const BoxConstraints(minWidth: shareButtonSize),
        padding: const EdgeInsets.fromLTRB(5, 6, 5, 5),
        decoration: ShapeDecoration(
          color: colors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(LucideIcons.gift, size: 16, color: colors.accentText),
            const SizedBox(height: 2),
            if (days > 0) ...[
              Text(
                '$days',
                style: textTheme.titleMedium!.copyWith(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  height: 1,
                ),
              ),
              Text(
                l10n.christmasDaysShort(days),
                style: textTheme.labelSmall!.copyWith(
                  fontSize: 11,
                  height: 1.2,
                ),
              ),
            ] else
              Text(
                l10n.christmasDayShort,
                style: textTheme.titleSmall!.copyWith(
                  fontSize: 12,
                  height: 1.1,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// The shaker, as large as the screen allows, with a label per entry on
/// its right: the latest entry on top, like the layers.
class _ShakerWithLabels extends ConsumerStatefulWidget {
  const _ShakerWithLabels({
    required this.shakerKey,
    required this.entries,
    required this.goal,
    required this.locale,
    required this.onDelete,
    this.header,
  });

  final GlobalKey shakerKey;
  final List<Entry> entries;
  final double goal;
  final String locale;
  final void Function(Entry entry) onDelete;

  /// Shown above the labels, next to the shaker.
  final Widget? header;

  @override
  ConsumerState<_ShakerWithLabels> createState() => _ShakerWithLabelsState();
}

class _ShakerWithLabelsState extends ConsumerState<_ShakerWithLabels> {
  final _scroll = ScrollController();

  /// Whether the labels overflow and scroll: only then is room kept on the
  /// right for the scrollbar.
  bool _scrollable = false;

  bool _onMetrics(ScrollMetricsNotification notification) {
    final scrollable = notification.metrics.maxScrollExtent > 0;
    if (scrollable != _scrollable) setState(() => _scrollable = scrollable);
    return false;
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    final entries = widget.entries;
    final goal = widget.goal;
    final locale = widget.locale;
    final total = entries.proteinGrams;

    return LayoutBuilder(
      builder: (context, constraints) {
        final shakerWidth = min(
          constraints.maxHeight * Shaker.aspectRatio,
          constraints.maxWidth * 0.5,
        );
        final bottomInset =
            shakerWidth / Shaker.aspectRatio * Shaker.bottomInset;

        return Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            SizedBox(
              key: widget.shakerKey,
              width: shakerWidth,
              child: MotionShaker(
                layers: [
                  for (final entry in entries)
                    if (entry.proteinGrams > 0)
                      ShakerLayer(grams: entry.proteinGrams, slot: entry.slot),
                ],
                creatineDoses: entries.creatineDoses,
                snowy: ref.watch(christmasActiveProvider),
                goal: goal,
                semanticLabel: l10n.shakerDescription(
                  formatGrams(total, locale),
                  formatGrams(goal, locale),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (widget.header case final header?) ...[
                    header,
                    const SizedBox(height: 12),
                  ],
                  Expanded(
                    // Sits at the bottom, next to the layers, while it fits; then
                    // scrolls with the latest entry kept on top.
                    child: Align(
                      alignment: Alignment.bottomCenter,
                      child: NotificationListener<ScrollMetricsNotification>(
                        onNotification: _onMetrics,
                        child: RawScrollbar(
                          controller: _scroll,
                          thumbVisibility: true,
                          thickness: 4,
                          radius: const Radius.circular(2),
                          thumbColor: colors.structure,
                          child: ListView.separated(
                            controller: _scroll,
                            shrinkWrap: true,
                            padding: EdgeInsets.only(
                              bottom: bottomInset,
                              right: _scrollable ? 10 : 0,
                            ),
                            itemCount: entries.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 6),
                            itemBuilder: (context, index) {
                              final entry = entries[entries.length - 1 - index];
                              return _EntryLabel(
                                entry: entry,
                                locale: locale,
                                onDelete: () => widget.onDelete(entry),
                              );
                            },
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _EntryLabel extends StatelessWidget {
  const _EntryLabel({
    required this.entry,
    required this.locale,
    required this.onDelete,
  });

  final Entry entry;
  final String locale;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    final proteinColors = ProteinColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    // Creatine taken on its own is named so, and shows its own grams.
    final creatineOnly = entry.isCreatineOnly;
    final name = shownEntryName(entry, l10n);

    // Clipped, so the red background of the swipe keeps the rounded corners.
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: SwipeToDelete(
        key: ValueKey(entry.id),
        onDelete: onDelete,
        // Square, like its highlight, which fills the corners when the
        // label slides; the clip above rounds both while it rests.
        child: Material(
          color: colors.surface,
          child: InkWell(
            onTap: () => context.push(AppRoutes.openEntry(entry)),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
              child: Row(
                children: [
                  Container(
                    width: 9,
                    height: 9,
                    decoration: BoxDecoration(
                      color: creatineOnly
                          ? proteinColors.creatineFill
                          : proteinColors.slot(entry.slot),
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name ?? l10n.unnamedEntry,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: name == null
                              ? textTheme.bodyMedium!.copyWith(
                                  color: colors.textSecondary,
                                  fontStyle: FontStyle.italic,
                                )
                              : textTheme.bodyMedium!.copyWith(
                                  fontWeight: FontWeight.w500,
                                ),
                        ),
                        Row(
                          children: [
                            Text(
                              formatTime(entry.createdAt, locale),
                              style: textTheme.bodySmall!.copyWith(
                                fontSize: 11,
                              ),
                            ),
                            if (entry.fromWatch) ...[
                              const SizedBox(width: 4),
                              Icon(
                                LucideIcons.watch,
                                size: 11,
                                color: colors.textSecondary,
                                semanticLabel: l10n.entryFromWatch,
                              ),
                            ],
                            if (entry.creatineDoses > 0 && !creatineOnly) ...[
                              const SizedBox(width: 4),
                              CreatineMark(
                                doses: entry.creatineDoses,
                                size: 11,
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  EntryGrams(entry: entry, style: textTheme.titleMedium),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// [child] under the share button of the day, at the top right where the
/// app bars of the other tabs center theirs. Over the page rather than in
/// the line of the date, lower than it: the whole button takes taps.
class _WithShareButton extends StatelessWidget {
  const _WithShareButton({
    required this.onShare,
    required this.child,
    this.below,
  });

  final VoidCallback onShare;
  final Widget child;

  /// Under the button, centered on it, such as the countdown to Christmas.
  final Widget? below;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Stack(
      children: [
        child,
        SafeArea(
          child: Align(
            alignment: Alignment.topRight,
            child: Padding(
              // The button keeps 4 dp around its circle to be touched, as
              // in the app bars: its circle at the same place as there.
              padding: const EdgeInsets.only(
                top: (kToolbarHeight - shareButtonSize) / 2 - 4,
                right: shareButtonEndGap,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ShareButton(onPressed: onShare),
                  if (below case final below?) ...[
                    const SizedBox(height: 4),
                    below,
                  ],
                ],
              ),
            ),
          ),
        ),
      ],
    ),
  );
}
