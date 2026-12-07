import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:protein_calculator/core/database/settings_dao.dart';
import 'package:protein_calculator/core/domain/app_day.dart';
import 'package:protein_calculator/core/domain/month_recap.dart';
import 'package:protein_calculator/core/providers.dart';
import 'package:protein_calculator/core/stats/stats_period.dart';
import 'package:protein_calculator/core/theme.dart';
import 'package:protein_calculator/core/widgets/locale_name.dart';
import 'package:protein_calculator/features/share/share_choices.dart';
import 'package:protein_calculator/features/share/share_sheet.dart';
import 'package:protein_calculator/features/stats/stats_providers.dart';
import 'package:protein_calculator/l10n/app_localizations.dart';

/// Banner over the foot of the pages offering, at the start of a month, to
/// share the recap of the month just ended, see [monthRecapToOffer]: its
/// days at the goal, a button opening its share sheet, and a close button;
/// it can also be swiped away. Shared or put away, it is not offered again;
/// nothing when there is no recap to offer, or the month has no entries.
class MonthRecapBanner extends ConsumerStatefulWidget {
  const MonthRecapBanner({super.key});

  @override
  ConsumerState<MonthRecapBanner> createState() => _MonthRecapBannerState();
}

class _MonthRecapBannerState extends ConsumerState<MonthRecapBanner> {
  /// Month put away here, hidden at once: the setting follows a moment
  /// later, and a banner swiped away must leave the tree right away.
  int? _hidden;

  /// Puts away the recap of [monthKey] through [settings], read while
  /// the banner is built: a share may end once it is gone, when the page
  /// turned for instance.
  void _hide(SettingsDao settings, int monthKey) {
    if (mounted) setState(() => _hidden = monthKey);
    unawaited(settings.setMonthRecapDone(monthKey));
  }

  @override
  Widget build(BuildContext context) {
    final todayKey = ref.watch(currentDayKeyProvider).value;
    final first = ref.watch(firstAppDayKeyProvider);
    final done = ref.watch(monthRecapDoneProvider);
    if (todayKey == null || first == null || !done.hasValue) {
      return const SizedBox.shrink();
    }
    final month = monthRecapToOffer(
      todayKey,
      firstAppDayKey: first,
      done: done.value,
    );
    if (month == null || monthKeyOf(month) == _hidden) {
      return const SizedBox.shrink();
    }
    final firstWeekday = MaterialLocalizations.of(context).firstDayOfWeekIndex;
    final period = StatsPeriod.containing(
      StatsSpan.month,
      month,
      firstWeekday: firstWeekday,
    );
    final stats = ref.watch(
      periodStatsProvider((period: period, firstWeekday: firstWeekday)),
    );
    if (stats == null || !stats.hasEntries) return const SizedBox.shrink();

    final l10n = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    final theme = Theme.of(context);
    final textTheme = theme.textTheme;
    final locale = context.localeName;
    final monthKey = monthKeyOf(month);
    final settings = ref.read(databaseProvider).settingsDao;
    // Dark over the pages, as the snack bars.
    final background = theme.snackBarTheme.backgroundColor!;
    final ink = theme.snackBarTheme.contentTextStyle!.color!;

    final banner = Material(
      color: background,
      elevation: 6,
      borderRadius: BorderRadius.circular(20),
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(16, 10, 4, 10),
        child: Row(
          children: [
            Icon(LucideIcons.calendarCheck, size: 22, color: ink),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.monthRecapTitle(DateFormat.MMMM(locale).format(month)),
                    style: textTheme.titleSmall!.copyWith(color: ink),
                  ),
                  Text(
                    l10n.monthRecapGoalDays(
                      stats.protein.goalDays,
                      stats.protein.countedDays,
                    ),
                    style: textTheme.bodySmall!.copyWith(
                      color: ink.withValues(alpha: 0.75),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            FilledButton(
              onPressed: () => showShareSheet(
                context,
                monthRecapShareChoices(
                  ref,
                  context,
                  stats,
                  dateOfDayKey(todayKey),
                ),
                onShared: () => _hide(settings, monthKey),
              ),
              style: FilledButton.styleFrom(
                backgroundColor: colors.accent,
                foregroundColor: colors.onAccent,
                minimumSize: const Size(0, 40),
                padding: const EdgeInsets.symmetric(horizontal: 16),
              ),
              child: Text(l10n.monthRecapShare),
            ),
            IconButton(
              onPressed: () => _hide(settings, monthKey),
              tooltip: l10n.monthRecapDismiss,
              icon: Icon(LucideIcons.x, size: 20, color: ink),
            ),
          ],
        ),
      ),
    );

    // Rises from the foot of the pages when it appears.
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 380),
      curve: Curves.easeOutCubic,
      builder: (context, value, child) => Opacity(
        opacity: value,
        child: FractionalTranslation(
          translation: Offset(0, 1 - value),
          child: child,
        ),
      ),
      child: Dismissible(
        key: ValueKey(monthKey),
        onDismissed: (_) => _hide(settings, monthKey),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: banner,
        ),
      ),
    );
  }
}
