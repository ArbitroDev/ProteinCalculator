import 'package:design/theme.dart';
import 'package:design/widgets/undo_snack_bar.dart';
import 'package:design/widgets/user_action.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:shared_l10n/shared_l10n.dart';

/// Row of a list deleted by swiping it to the left, or with the "delete"
/// action of screen readers.
class SwipeToDelete extends StatelessWidget {
  const SwipeToDelete({
    required super.key,
    required this.onDelete,
    required this.child,
  });

  final VoidCallback onDelete;
  final Widget child;

  @override
  Widget build(BuildContext context) => Semantics(
    customSemanticsActions: {
      CustomSemanticsAction(label: SharedLocalizations.of(context).delete):
          onDelete,
    },
    child: Dismissible(
      key: key!,
      direction: DismissDirection.endToStart,
      onDismissed: (_) => onDelete(),
      background: Container(
        color: AppColors.danger,
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 22),
        child: const Icon(LucideIcons.trash2, color: Colors.white),
      ),
      child: child,
    ),
  );
}

/// Deletion of the rows of a list, with a few seconds to undo it.
///
/// A deleted row is hidden at once, until the database confirms: if the
/// deletion fails, the row shows again.
mixin UndoableDeletion<W extends StatefulWidget> on State<W> {
  final _hidden = <Object>{};

  /// Whether the row [id] was deleted and must not show.
  bool isDeleted(Object id) => _hidden.contains(id);

  /// Deletes the row [id] with [delete], which returns what [restore] needs
  /// to put it back, or null if it was already gone; then offers to undo it
  /// with a message saying [label].
  Future<void> deleteWithUndo<T extends Object>({
    required Object id,
    required Future<T?> Function() delete,
    required Future<void> Function(T deleted) restore,
    required String label,
  }) async {
    setState(() => _hidden.add(id));
    final shared = SharedLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);

    final deleted = await runUserAction(messenger, shared, delete);
    if (deleted == null) {
      // Failed, or already gone: either way the list shows the truth again,
      // once a frame has removed the swiped row, which cannot come back
      // within the same frame.
      await WidgetsBinding.instance.endOfFrame;
      if (mounted) setState(() => _hidden.remove(id));
      return;
    }
    showUndoSnackBar(
      messenger,
      shared: shared,
      label: label,
      onUndo: () async {
        await runUserAction(messenger, shared, () => restore(deleted));
        if (mounted) setState(() => _hidden.remove(id));
      },
    );
  }
}
