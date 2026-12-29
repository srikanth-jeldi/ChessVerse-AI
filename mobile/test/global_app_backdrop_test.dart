import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:chessverse_ai/core/widgets/chessverse_app_backdrop.dart';

void main() {
  testWidgets('cached artwork is refreshed on a pixel ratio change', (
    tester,
  ) async {
    Widget scene(double ratio) => MediaQuery(
      data: MediaQueryData(devicePixelRatio: ratio),
      child: const CachedStaticLayer(
        child: ColoredBox(color: Colors.blue),
      ),
    );
    await tester.pumpWidget(scene(1));
    final before = tester.element(find.byType(SnapshotWidget));
    await tester.pumpWidget(scene(1.25));
    expect(tester.element(find.byType(SnapshotWidget)), isNot(same(before)));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'cached backdrop resizes without freezing foreground interaction',
    (tester) async {
      addTearDown(tester.view.reset);
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      var taps = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: ChessVerseAppBackdrop(
            cacheBackground: true,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => taps++,
              child: const Center(child: Text('Play')),
            ),
          ),
        ),
      );
      final cached = find.byType(SnapshotWidget);
      expect(tester.getSize(cached), const Size(390, 844));
      expect(
        find.descendant(of: cached, matching: find.text('Play')),
        findsNothing,
      );
      await tester.tap(find.text('Play'));
      tester.view.physicalSize = const Size(1216, 684);
      await tester.pumpAndSettle();
      expect(tester.getSize(cached), const Size(1216, 684));
      expect(tester.widget<SnapshotWidget>(cached).autoresize, isTrue);
      await tester.tap(find.text('Play'));
      expect(taps, 2);
      expect(tester.takeException(), isNull);
    },
  );

  for (final Size viewport in <Size>[
    const Size(360, 640),
    const Size(800, 1280),
    const Size(1440, 900),
  ]) {
    testWidgets('global backdrop fills ${viewport.width}x${viewport.height}', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = viewport;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        const MaterialApp(
          home: ChessVerseAppBackdrop(
            child: Scaffold(
              backgroundColor: Colors.transparent,
              body: Center(child: Text('Content remains visible')),
            ),
          ),
        ),
      );

      expect(find.byKey(ChessVerseAppBackdrop.backdropKey), findsOneWidget);
      expect(find.text('Content remains visible'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
