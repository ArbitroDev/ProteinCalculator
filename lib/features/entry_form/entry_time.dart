import 'dart:math';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:protein_calculator/core/domain/app_day.dart';
import 'package:protein_calculator/core/formatting.dart';
import 'package:protein_calculator/l10n/app_localizations.dart';

/// Moment of an entry: now for a new one, until a day and a time are
/// picked, to add afterwards what was forgotten.
class EntryTime extends StatelessWidget {
  const EntryTime({
    super.key,
    required this.time,
    required this.now,
    required this.locale,
    required this.canReset,
    required this.errorText,
    required this.onChanged,
  });

  final DateTime? time;
  final DateTime now;
  final String locale;

  /// Whether a button sets the moment back to now.
  final bool canReset;
  final String? errorText;
  final ValueChanged<DateTime?> onChanged;

  Future<void> _pick(BuildContext context) async {
    final current = time ?? now;
    final initial = current.isAfter(now) ? now : current;
    final date = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(min(2000, initial.year)),
      lastDate: now,
    );
    if (date == null || !context.mounted) return;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
    );
    if (picked == null) return;
    onChanged(
      DateTime(date.year, date.month, date.day, picked.hour, picked.minute),
    );
  }

  String _label(AppLocalizations l10n) {
    final time = this.time;
    if (time == null) return l10n.formNow;
    // App days, as the entry is counted: at 1 a.m., 11 p.m. the evening
    // before is still today.
    final today = dateOfDayKey(dayKeyOf(now));
    final day = dateOfDayKey(dayKeyOf(time));
    final dayText = day == today
        ? l10n.formToday
        : day == DateTime(today.year, today.month, today.day - 1)
        ? l10n.formYesterday
        : formatShortDate(day, locale);
    return l10n.formDayAt(dayText, formatTime(time, locale));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final error = errorText;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            OutlinedButton.icon(
              onPressed: () => _pick(context),
              icon: const Icon(LucideIcons.clock, size: 18),
              label: Text(_label(l10n)),
            ),
            if (canReset && time != null) ...[
              const SizedBox(width: 8),
              TextButton(
                onPressed: () => onChanged(null),
                child: Text(l10n.formNow),
              ),
            ],
          ],
        ),
        if (error != null)
          Padding(
            padding: const EdgeInsets.only(top: 6, left: 12),
            child: Text(
              error,
              style: Theme.of(context).textTheme.bodySmall!
                  .copyWith(color: Theme.of(context).colorScheme.error),
            ),
          ),
      ],
    );
  }
}
