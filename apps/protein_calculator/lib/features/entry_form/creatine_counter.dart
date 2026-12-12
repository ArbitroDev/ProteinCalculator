import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:protein_calculator/core/domain/creatine.dart';
import 'package:protein_calculator/core/formatting.dart';
import 'package:protein_calculator/core/theme.dart';
import 'package:protein_calculator/core/widgets/creatine_mark.dart';
import 'package:protein_calculator/l10n/app_localizations.dart';

/// Creatine doses of an entry, of one portion of a product or of one part
/// of a recipe, with buttons to take one off or add one, and the grams they
/// amount to.
class CreatineCounter extends StatelessWidget {
  const CreatineCounter({
    super.key,
    required this.doses,
    required this.doseGrams,
    required this.locale,
    required this.onChanged,
  });

  final int doses;

  /// Grams of one dose.
  final double doseGrams;
  final String locale;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    final proteinColors = ProteinColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    return Container(
      height: 52,
      padding: const EdgeInsets.symmetric(horizontal: 4),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          IconButton(
            onPressed: doses > 0 ? () => onChanged(doses - 1) : null,
            tooltip: l10n.lessCreatine,
            icon: const Icon(LucideIcons.minus, size: 20),
          ),
          SizedBox(
            width: 28,
            child: Text(
              '$doses',
              textAlign: TextAlign.center,
              style: textTheme.titleMedium,
            ),
          ),
          IconButton(
            onPressed: doses < maxCreatineDoses
                ? () => onChanged(doses + 1)
                : null,
            tooltip: l10n.moreCreatine,
            icon: const Icon(LucideIcons.plus, size: 20),
          ),
          const Spacer(),
          if (doses > 0) ...[
            CreatineMark(doses: 1, size: 16),
            const SizedBox(width: 6),
            Text(
              '${l10n.creatineDoses(doses)} · '
              '${l10n.grams(formatProtein(doses * doseGrams, locale))}',
              style: textTheme.bodyMedium!.copyWith(
                color: proteinColors.creatineText,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(width: 10),
          ],
        ],
      ),
    );
  }
}
