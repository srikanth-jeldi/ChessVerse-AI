import 'package:chessverse_ai/features/missions/data/daily_sprint.dart';
import 'package:chessverse_ai/features/missions/presentation/daily_sprint_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

SprintStatus sample(int progress, {int best = 0, String day = '2026-12-29'}) =>
    SprintStatus.fromJson({
      'day': day,
      'puzzles': ['easy-001', 'easy-002', 'easy-003', 'easy-004'],
      'progress': progress,
      'streak': 0,
      'best': best,
      'awarded': 0,
    });

void main() {
  test('day rotation, order-independent tasks and permanent board', () {
    expect(sample(5).remaining, ['easy-002']);
    expect(sample(8).game, isTrue);
    expect(sample(16).retry, isTrue);
    expect(sample(30).done, isFalse);
    expect(sample(31).done, isTrue);
    expect(sample(0, best: 30).board, isTrue);
    expect(sample(0, best: 29).board, isFalse);
    expect(sample(0).champion, isNot(sample(0, day: '2026-12-30').champion));
  });
  for (final width in [320.0, 1024.0]) {
    testWidgets('daily tasks launch and fit at $width', (tester) async {
      tester.view.physicalSize = Size(width, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final sprint = DailySprint();
      sprint.status = sample(5);
      addTearDown(() => sprint.bind(null));
      String? puzzle, rival;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: DailySprintCard(
                sprint: sprint,
                puzzle: (id) async {
                  puzzle = id;
                },
                challenge: (persona, trial, board) async {
                  rival = persona.name;
                },
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.textContaining('Solve 3'));
      await tester.pumpAndSettle();
      expect(puzzle, 'easy-002');
      await tester.tap(find.textContaining('Finish an AI'));
      await tester.pumpAndSettle();
      expect(rival, isNotEmpty);
      await tester.tap(find.textContaining('Play bonus'));
      await tester.pumpAndSettle();
      expect(puzzle, 'easy-004');
      await tester.tap(find.text('Streak rewards'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }
}
