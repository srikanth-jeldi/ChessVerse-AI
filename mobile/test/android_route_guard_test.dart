import 'package:chessverse_ai/core/android_route_guard.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Android route pushes preserve the current game and back stack', (
    tester,
  ) async {
    final guard = AndroidRouteGuard();
    tester.binding.addObserver(guard);
    addTearDown(() => tester.binding.removeObserver(guard));
    await tester.pumpWidget(const MaterialApp(home: Text('Home')));
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    navigator.push(MaterialPageRoute<void>(builder: (_) => const Text('Game')));
    await tester.pumpAndSettle();
    final game = tester.element(find.text('Game'));

    for (final location in ['/unknown', 'chessverse://open/game?id=1', '/']) {
      await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
        'flutter/navigation',
        const JSONMethodCodec().encodeMethodCall(
          MethodCall('pushRouteInformation', {'location': location}),
        ),
        null,
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(tester.element(find.text('Game')), same(game));
    }
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Home'), findsOneWidget);
    expect(navigator.canPop(), isFalse);
  });
}
