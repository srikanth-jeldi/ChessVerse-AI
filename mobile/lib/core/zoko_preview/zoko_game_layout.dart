import 'dart:math' as math;

import 'package:flutter/material.dart';

// Recompute from the current visible iframe, never from the previous board.
double zokoPortraitSide(Size frame, double rails, double turn) =>
    math.min(frame.width, math.max(0, frame.height - 58 - 16 - rails - turn));

class ZokoLandscapeGame extends StatelessWidget {
  const ZokoLandscapeGame({
    super.key,
    required this.board,
    required this.header,
    required this.turn,
    required this.players,
    required this.toggle,
    required this.coach,
  });

  final Widget board, header, turn, toggle;
  final Widget? players, coach;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      // Leave the portal's floating menu clear of the first file.
      final gutter = math.min(36.0, box.maxWidth * .06);
      final width = box.maxWidth - gutter - 12;
      final side = math.max(0.0, math.min(
        box.maxHeight - 8,
        width - math.min(292.0, width * .46),
      ));
      return Padding(
        padding: EdgeInsets.fromLTRB(gutter, 4, 4, 4),
        child: Row(
          children: [
            SizedBox.square(dimension: side, child: board),
            const SizedBox(width: 8),
            Expanded(
              child: SingleChildScrollView(
                primary: false,
                child: Column(
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: SizedBox(width: 336, child: header),
                    ),
                    if (players != null) players!,
                    turn,
                    toggle,
                    if (coach != null) SizedBox(height: 400, child: coach),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    },
  );
}
