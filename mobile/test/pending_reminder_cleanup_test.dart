import 'package:chessverse_ai/core/notifications/pending_reminder_cleanup.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'an empty obsolete set does not invoke the native cancellation',
    () async {
      final batches = <Set<int>>[];
      await cancelObsoleteReminders(
        ownedIds: {for (var i = 0; i < 28; i++) 7720 + i},
        retainedIds: {for (var i = 0; i < 28; i++) 7720 + i},
        cancelIds: (ids) async => batches.add(ids),
      );
      expect(batches, isEmpty);
    },
  );

  test('cancels obsolete owned IDs only, preserving replacements', () async {
    final batches = <Set<int>>[];
    await cancelObsoleteReminders(
      ownedIds: {7720, 7721, 7722},
      retainedIds: {7721, 7722},
      cancelIds: (ids) async => batches.add(ids),
    );
    expect(batches, [
      <int>{7720},
    ]);
  });

  test('disable submits all owned IDs in one cancellation batch', () async {
    final batches = <Set<int>>[];
    await cancelObsoleteReminders(
      ownedIds: {7720, 7721, 7722},
      cancelIds: (ids) async => batches.add(ids),
    );
    expect(batches, [
      <int>{7720, 7721, 7722},
    ]);
  });
}
