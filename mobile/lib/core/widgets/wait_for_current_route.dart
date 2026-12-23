import 'package:flutter/widgets.dart';

/// Keeps background reward dialogs from covering an active game or lesson.
Future<bool> waitForCurrentRoute(
  BuildContext context, {
  required bool Function() isValid,
}) async {
  while (isValid()) {
    if (!context.mounted) return false;
    if (ModalRoute.of(context)?.isCurrent ?? false) return true;
    await Future<void>.delayed(const Duration(milliseconds: 500));
  }
  return false;
}
