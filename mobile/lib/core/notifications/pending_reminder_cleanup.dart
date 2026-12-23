/// Cancels only owned reminder IDs that are no longer in the current plan.
/// Native cancellation runs in one background batch; querying the plugin's
/// pending list first would deserialize its cache on Android's UI thread.
Future<void> cancelObsoleteReminders({
  required Set<int> ownedIds,
  Set<int> retainedIds = const <int>{},
  required Future<void> Function(Set<int> ids) cancelIds,
}) async {
  final obsolete = ownedIds.difference(retainedIds);
  if (obsolete.isNotEmpty) {
    await cancelIds(obsolete);
  }
}
