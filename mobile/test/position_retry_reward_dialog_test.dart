import 'dart:async';

import 'package:chessverse_ai/core/ads/rewarded_coin_service.dart';
import 'package:chessverse_ai/features/analysis/presentation/position_retry_reward_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('only an earned reward unlocks retries', (tester) async {
    final outcomes = [
      RewardedCoinOutcome.dismissed,
      RewardedCoinOutcome.unavailable,
      RewardedCoinOutcome.earned,
    ].iterator;
    bool? unlocked;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                unlocked = await showDialog<bool>(
                  context: context,
                  builder: (_) => PositionRetryRewardDialog(
                    showVideo: (_) async {
                      outcomes.moveNext();
                      return outcomes.current;
                    },
                  ),
                );
              },
              child: const Text('Open reward dialog'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open reward dialog'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Watch video'));
    await tester.pumpAndSettle();
    expect(
      find.text('Complete the video to unlock position retries.'),
      findsOneWidget,
    );
    expect(unlocked, isNull);
    await tester.tap(find.text('Watch video'));
    await tester.pumpAndSettle();
    expect(
      find.text('No video available right now. Try again later.'),
      findsOneWidget,
    );
    expect(unlocked, isNull);
    await tester.tap(find.text('Watch video'));
    await tester.pumpAndSettle();
    expect(unlocked, isTrue);
  });

  testWidgets('cancelling a loading video revokes permission to show it', (
    tester,
  ) async {
    final pending = Completer<RewardedCoinOutcome>();
    late bool Function() canShow;
    bool? unlocked;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                unlocked = await showDialog<bool>(
                  context: context,
                  builder: (_) => PositionRetryRewardDialog(
                    showVideo: (stillOpen) {
                      canShow = stillOpen;
                      return pending.future;
                    },
                  ),
                );
              },
              child: const Text('Open reward dialog'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open reward dialog'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Watch video'));
    await tester.pumpAndSettle();
    expect(canShow(), isTrue);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(canShow(), isFalse);
    pending.complete(RewardedCoinOutcome.earned);
    await tester.pumpAndSettle();
    expect(unlocked, isFalse);
    expect(tester.takeException(), isNull);
  });
}
