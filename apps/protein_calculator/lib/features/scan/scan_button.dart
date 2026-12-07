import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:protein_calculator/core/providers.dart';
import 'package:protein_calculator/core/theme.dart';
import 'package:protein_calculator/l10n/app_localizations.dart';
import 'package:shared_l10n/shared_l10n.dart';

/// Opens the camera to scan the barcode of a product. Its green tells the
/// values it fills in.
class ScanButton extends StatelessWidget {
  const ScanButton({super.key, required this.onPressed, required this.busy});

  /// Null while [busy].
  final VoidCallback? onPressed;

  /// Whether the product of the barcode scanned is being looked up.
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return IconButton(
      onPressed: onPressed,
      tooltip: AppLocalizations.of(context).scanBarcode,
      style: IconButton.styleFrom(
        backgroundColor: colors.scanSurface,
        foregroundColor: colors.scan,
        disabledBackgroundColor: colors.scanSurface,
        // As tall as the text field beside it.
        fixedSize: const Size.square(54),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
      icon: busy
          ? SizedBox.square(
              dimension: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2.5,
                color: colors.scan,
              ),
            )
          : const Icon(LucideIcons.scanBarcode),
    );
  }
}

/// Before the first scan, tells what is sent to Open Food Facts. Returns
/// whether the user goes on, which is not asked again.
Future<bool> readScanNotice(BuildContext context, WidgetRef ref) async {
  final settings = ref.read(databaseProvider).settingsDao;
  if (await settings.getScanNoticeSeen()) return true;
  if (!context.mounted) return false;
  final l10n = AppLocalizations.of(context);
  final shared = SharedLocalizations.of(context);
  final accepted = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(l10n.scanBarcode),
      content: Text(l10n.scanNotice),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(shared.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(l10n.scanNoticeAccept),
        ),
      ],
    ),
  );
  if (accepted != true) return false;
  await settings.setScanNoticeSeen();
  return true;
}
