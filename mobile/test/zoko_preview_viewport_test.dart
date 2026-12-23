import 'package:chessverse_ai/core/zoko_preview/zoko_preview_viewport.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('bottom navigation follows the visible phone frame', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final clip = ValueNotifier<EdgeInsets>(EdgeInsets.zero);
    addTearDown(clip.dispose);
    var tapped = false;
    await tester.pumpWidget(
      MaterialApp(
        builder: (_, child) =>
            ZokoPreviewViewport(frameInsets: clip, child: child!),
        home: Scaffold(
          bottomNavigationBar: TextButton(
            onPressed: () => tapped = true,
            child: const Text('Play'),
          ),
        ),
      ),
    );
    final navigation = find.byType(TextButton);
    expect(tester.getBottomRight(navigation).dy, 844);
    clip.value = const EdgeInsets.only(bottom: 156);
    await tester.pump();
    expect(tester.getBottomRight(navigation).dy, 688);
    await tester.tap(navigation);
    expect(tapped, isTrue);

    clip.value = EdgeInsets.zero;
    await tester.pump();
    expect(tester.getBottomRight(navigation).dy, 844);
  });

  testWidgets('phone inset protects both tabs and pushed routes', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final insets = ValueNotifier<EdgeInsets>(EdgeInsets.zero);
    addTearDown(insets.dispose);

    await tester.pumpWidget(
      MaterialApp(
        builder: (_, child) =>
            ZokoPreviewViewport(frameInsets: insets, child: child!),
        home: Builder(
          builder: (context) {
            return Scaffold(
              appBar: AppBar(title: const Text('Play')),
              body: FilledButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) =>
                        Scaffold(appBar: AppBar(title: const Text('Board'))),
                  ),
                ),
                child: const Text('Open board'),
              ),
            );
          },
        ),
      ),
    );

    expect(tester.getTopLeft(find.byType(AppBar)).dy, 24);
    expect(tester.getBottomRight(find.byType(Scaffold)).dy, 844);
    insets.value = const EdgeInsets.only(top: 104, bottom: 130);
    await tester.pump();
    expect(tester.getTopLeft(find.byType(AppBar)).dy, 104);
    expect(tester.getBottomRight(find.byType(Scaffold)).dy, 714);
    await tester.tap(find.text('Open board'));
    await tester.pumpAndSettle();
    expect(find.text('Board'), findsOneWidget);
    expect(tester.getTopLeft(find.byType(AppBar)).dy, 104);
    expect(tester.getBottomRight(find.byType(Scaffold)).dy, 714);
  });

  testWidgets('wide and landscape game frames use their full height', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    for (final size in [const Size(820, 1180), const Size(844, 390)]) {
      tester.view.physicalSize = size;
      await tester.pumpWidget(
        const MaterialApp(
          home: ZokoPreviewViewport(child: Scaffold(body: SizedBox.expand())),
        ),
      );
      expect(tester.getTopLeft(find.byType(Scaffold)).dy, 0);
      expect(tester.getSize(find.byType(Scaffold)), size);
    }
  });
}
