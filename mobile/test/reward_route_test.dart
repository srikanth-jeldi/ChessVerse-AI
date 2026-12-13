import 'package:chessverse_ai/core/widgets/wait_for_current_route.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final validSession in [true, false]) {
    testWidgets('reward waits for game exit; valid session=$validSession', (tester) async {
      late BuildContext home;
      var valid = true;
      var shown = 0;
      await tester.pumpWidget(MaterialApp(home: Builder(builder: (context) {
        home = context;
        return const Scaffold(body: Text('Home'));
      })));
      Navigator.of(home).push(MaterialPageRoute<void>(
          builder: (_) => const Scaffold(body: Text('Game'))));
      await tester.pumpAndSettle();
      final pending = waitForCurrentRoute(home, isValid: () => valid)
          .then((ready) { if (ready) shown++; });
      await tester.pump(const Duration(seconds: 2));
      expect(shown, 0, reason: 'A game must keep its active route for win audio');
      valid = validSession;
      Navigator.of(home).pop();
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 1));
      await pending;
      expect(shown, validSession ? 1 : 0);
    });
  }
  testWidgets('disposed home cancels pending reward', (tester) async {
    late BuildContext home;
    await tester.pumpWidget(MaterialApp(home: Builder(builder: (context) {
      home = context;
      return const SizedBox();
    })));
    Navigator.of(home).push(MaterialPageRoute<void>(builder: (_) => const SizedBox()));
    await tester.pumpAndSettle();
    final pending = waitForCurrentRoute(home, isValid: () => true);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
    expect(await pending, false);
  });
}
