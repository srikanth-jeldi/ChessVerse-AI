import 'package:chessverse_ai/main.dart';
import 'package:chessverse_ai/core/chess_piece_appearance.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Android uses original Staunton artwork for both sides', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    final previous = ChessPieceAppearanceController.current.value;
    try {
      const names = {
        'K': 'king',
        'Q': 'queen',
        'R': 'rook',
        'B': 'bishop',
        'N': 'knight',
        'P': 'pawn',
      };
      ChessPieceAppearanceController.current.value =
          const ChessPieceAppearance();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Wrap(
              children: [
                for (final white in [true, false])
                  for (final code in names.keys)
                    SizedBox.square(
                      dimension: 60,
                      child: ChessCoin(
                        piece: ChessPiece(code, white),
                        selected: false,
                        accent: Colors.teal,
                      ),
                    ),
              ],
            ),
          ),
        ),
      );
      expect(
        tester
            .widgetList<Image>(find.byType(Image))
            .map((widget) => (widget.image as AssetImage).assetName),
        unorderedEquals([
          for (final side in ['white', 'black'])
            for (final name in names.values)
              'assets/pieces/staunton_${side}_$name.png',
        ]),
      );
    } finally {
      ChessPieceAppearanceController.current.value = previous;
      debugDefaultTargetPlatformOverride = null;
    }
  });
}
