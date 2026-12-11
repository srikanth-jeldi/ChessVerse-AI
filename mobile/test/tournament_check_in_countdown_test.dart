import 'package:chessverse_ai/features/online/data/online_match_api.dart';
import 'package:chessverse_ai/main.dart' show OnlineReconnectCountdown;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Tournament countdown shows check-in, grace, then finalising', (
    tester,
  ) async {
    Future<void> showAt(String serverNow) async {
      final match = OnlineMatchDto.fromJson(<String, dynamic>{
        'status': 'ACTIVE',
        'tournamentName': 'Hyderabad Royal Cup',
        'serverNow': serverNow,
        'tournamentGraceStartsAt': '2026-12-11T12:00:30Z',
        'disconnectDeadline': '2026-12-11T12:01:00Z',
      });
      await tester.pumpWidget(
        MaterialApp(
          home: Center(
            child: SizedBox(
              width: 288,
              child: OnlineReconnectCountdown(
                secondsRemaining: match.disconnectSecondsRemaining,
                checkInSecondsRemaining:
                    match.tournamentCheckInSecondsRemaining,
              ),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
    }

    await showAt('2026-12-11T12:00:00Z');
    expect(find.text('WAITING FOR OPPONENT'), findsOneWidget);
    expect(find.text('00:30'), findsOneWidget);

    await showAt('2026-12-11T12:00:29Z');
    expect(find.text('WAITING FOR OPPONENT'), findsOneWidget);
    expect(find.text('00:01'), findsOneWidget);

    await showAt('2026-12-11T12:00:30Z');
    expect(find.text('GRACE PERIOD'), findsOneWidget);
    expect(find.text('00:30'), findsOneWidget);

    await showAt('2026-12-11T12:01:00Z');
    expect(find.text('FINALISING RESULT'), findsOneWidget);
    expect(find.text('00:00'), findsOneWidget);
  });
}
