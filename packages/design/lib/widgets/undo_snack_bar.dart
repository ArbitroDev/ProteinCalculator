import 'package:design/theme.dart';
import 'package:flutter/material.dart';
import 'package:shared_l10n/shared_l10n.dart';

/// How long a deleted item can be restored.
const undoDuration = Duration(seconds: 3);

/// Shows "[label] — Undo" for a few seconds, with a ring emptying while the
/// deletion can still be undone.
void showUndoSnackBar(
  ScaffoldMessengerState messenger, {
  required SharedLocalizations shared,
  required String label,
  required VoidCallback onUndo,
}) {
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        duration: undoDuration,
        persist: false,
        content: _UndoCountdown(label: label),
        action: SnackBarAction(label: shared.undo, onPressed: onUndo),
      ),
    );
}

class _UndoCountdown extends StatelessWidget {
  const _UndoCountdown({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final track = DefaultTextStyle.of(context).style.color
        ?.withValues(alpha: 0.2);
    return Row(
      children: [
        SizedBox.square(
          dimension: 20,
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 1, end: 0),
            duration: undoDuration,
            builder: (context, value, _) => CircularProgressIndicator(
              value: value,
              strokeWidth: 3,
              color: AppColors.of(context).accent,
              backgroundColor: track,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(child: Text(label)),
      ],
    );
  }
}
