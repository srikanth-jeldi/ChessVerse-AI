import 'package:chessverse_ai/main.dart';
import 'package:chessverse_ai/core/zoko_preview/zoko_preview.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main({bool realTime = false}) {
  testWidgets('capture reuses both coin widgets across animation ticks',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Center(
        child: SizedBox.square(
          dimension: 360,
          child: MoveAndCaptureOverlay(
            from: 'd4',
            to: 'e5',
            flipped: false,
            movedPiece: ChessPiece('P', true),
            capturedPiece: ChessPiece('N', false),
          ),
        ),
      ),
    ));
    final coins = find.byType(ChessCoin);
    final initial = tester.widgetList<ChessCoin>(coins).toList();
    expect(initial, hasLength(2));
    await tester.pump(const Duration(milliseconds: 180));
    expect(tester.widgetList<ChessCoin>(coins), orderedEquals(initial));
    await tester.pumpAndSettle();
    expect(tester.widget<ChessCoin>(coins), same(initial.first));
  });

  testWidgets('hint appearing mid-tap keeps the gesture and 62 tiles',
      (tester) async {
    String? tapped;
    final position = {'e2': const ChessPiece('P', true)};
    Widget scene(bool hint) => MaterialApp(
      home: Material(
        child: Center(
          child: ChessBoard(
            pieces: position,
            selectedSquare: null,
            legalTargets: const {},
            lastFromSquare: null,
            lastToSquare: null,
            lastCaptureSquare: null,
            moveSequence: 0,
            checkedKingSquare: null,
            decisiveSquare: null,
            coachArrowFrom: null,
            coachArrowTo: null,
            idleHintFrom: hint ? 'e2' : null,
            idleHintTo: hint ? 'e4' : null,
            flipped: false,
            showCoordinates: true,
            palette: boardPalettes[BoardSkin.royalWalnut]!,
            onSquareTap: (square) => tapped = square,
          ),
        ),
      ),
    );
    await tester.pumpWidget(scene(false));
    await tester.pumpAndSettle();
    final grid = tester.widget<GridView>(find.byType(GridView));
    await tester.pumpWidget(scene(false));
    if (ZokoPreview.enabled) {
      expect(tester.widget<GridView>(find.byType(GridView)), same(grid));
    }
    final before = tester.widgetList<BoardSquare>(find.byType(BoardSquare)).toSet();
    final finger = await tester.startGesture(
      tester.getCenter(find.byKey(const ValueKey('square-e2'))),
    );
    await tester.pumpWidget(scene(true));
    await finger.up();
    await tester.pumpAndSettle();
    expect(tapped, 'e2');
    final after = tester.widgetList<BoardSquare>(find.byType(BoardSquare)).toSet();
    expect(before.intersection(after), hasLength(62));
    position['e4'] = position.remove('e2')!;
    await tester.pumpWidget(scene(true));
    await tester.pumpAndSettle();
    BoardSquare tile(String square) =>
        tester.widget(find.byKey(ValueKey('square-$square')));
    expect(tile('e2').piece, isNull);
    expect(tile('e4').piece, same(position['e4']));
  });

  for (final language in ['en', 'ar', 'he', 'fa', 'ur']) {
    for (final flipped in [false, true]) {
      testWidgets('$language board animation flipped=$flipped', (tester) async {
        String? tapped;
        Widget scene(bool moved) => MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(400, 800),
              padding: EdgeInsets.only(top: 29.5, bottom: 24),
            ),
            child: Directionality(
              textDirection: language == 'en'
                  ? TextDirection.ltr
                  : TextDirection.rtl,
              child: Material(
                child: Center(
                  child: SizedBox(
                    width: 320,
                    height: 320,
                    child: ChessBoard(
                      pieces: {
                        moved ? 'e4' : 'e2': const ChessPiece('P', true),
                      },
                      selectedSquare: null,
                      legalTargets: const {},
                      lastFromSquare: moved ? 'e2' : null,
                      lastToSquare: moved ? 'e4' : null,
                      lastMovedPiece: moved
                          ? const ChessPiece('P', true)
                          : null,
                      lastCaptureSquare: null,
                      moveSequence: moved ? 1 : 0,
                      checkedKingSquare: null,
                      decisiveSquare: null,
                      coachArrowFrom: null,
                      coachArrowTo: null,
                      flipped: flipped,
                      showCoordinates: true,
                      coordinatesOnMobile: true,
                      palette: boardPalettes[BoardSkin.royalWalnut]!,
                      onSquareTap: (square) => tapped = square,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpWidget(scene(false));
        // Physical-device view metrics can arrive after the first frame.
        // Measure the settled board before comparing its animation overlay.
        await tester.pumpAndSettle();
        final from = tester.getTopLeft(find.byKey(const ValueKey('square-e2')));
        final to = tester.getTopLeft(find.byKey(const ValueKey('square-e4')));
        final a = tester.getTopLeft(find.byKey(const ValueKey('square-a1')));
        final h = tester.getTopLeft(find.byKey(const ValueKey('square-h1')));
        expect(a.dx < h.dx, !flipped);
        await tester.tap(find.byKey(const ValueKey('square-e2')));
        expect(tapped, 'e2');
        await tester.pumpWidget(scene(true));
        final moving = find.byKey(const ValueKey('moving-piece-true-P'));
        expect(tester.getTopLeft(moving), from);
        if (realTime) {
          // Device frames advance in wall time, including test-driver overhead.
          // Inspect live samples without requiring an expired overlay to exist.
          for (var frame = 0; frame < 6; frame++) {
            await tester.pump(const Duration(milliseconds: 50));
            if (moving.evaluate().isEmpty) break;
            final point = tester.getTopLeft(moving);
            expect(point.dx, closeTo(from.dx, 0.01));
            expect(
              point.dy,
              inInclusiveRange(
                from.dy < to.dy ? from.dy : to.dy,
                from.dy > to.dy ? from.dy : to.dy,
              ),
            );
          }
          await tester.pumpAndSettle();
          expect(
            tester.getTopLeft(find.byKey(const ValueKey('square-e4'))),
            to,
          );
        } else {
          await tester.pump(const Duration(milliseconds: 180));
          expect(tester.getTopLeft(moving).dx, closeTo(from.dx, 0.01));
          await tester.pump(const Duration(milliseconds: 180));
          expect((tester.getTopLeft(moving) - to).distance, lessThan(0.01));
        }
        await tester.pump(const Duration(seconds: 1));
        expect(moving, findsNothing);
        expect(
          tester
              .widget<BoardSquare>(find.byKey(const ValueKey('square-e4')))
              .piece
              ?.code,
          'P',
        );
        expect(tester.takeException(), isNull);
      });
    }
  }
}
