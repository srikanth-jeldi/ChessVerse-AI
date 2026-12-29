import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../zoko_preview/zoko_preview.dart';

/// The responsive visual foundation shared by every ChessVerseAI route.
class ChessVerseAppBackdrop extends StatelessWidget {
  const ChessVerseAppBackdrop({
    super.key,
    required this.child,
    this.cacheBackground,
  });

  static const Key backdropKey = ValueKey<String>('global-app-backdrop');

  final Widget child;
  final bool? cacheBackground;

  @override
  Widget build(BuildContext context) {
    const background = Stack(
      fit: StackFit.expand,
      children: <Widget>[
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: <Color>[
                Color(0xFF071827),
                Color(0xFF092236),
                Color(0xFF040B13),
              ],
            ),
          ),
        ),
        Positioned.fill(
          child: IgnorePointer(
            child: CustomPaint(painter: _ChessboardWatermarkPainter()),
          ),
        ),
        Positioned(
          left: -130,
          top: -150,
          child: _BackdropGlow(size: 360, color: Color(0x2963D2B8)),
        ),
        Positioned(
          right: -160,
          bottom: 30,
          child: _BackdropGlow(size: 400, color: Color(0x21EABF61)),
        ),
      ],
    );
    return ColoredBox(
      key: backdropKey,
      color: const Color(0xFF06131F),
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (cacheBackground ?? ZokoPreview.reduceEffects)
            const CachedStaticLayer(child: background)
          else
            background,
          child,
        ],
      ),
    );
  }
}

// A repaint boundary still replays both large blur masks on software
// CanvasKit. Rasterise the static background once per size and pixel ratio.
// The navigator and all interactive layers stay outside the snapshot.
class CachedStaticLayer extends StatefulWidget {
  const CachedStaticLayer({super.key, required this.child});
  final Widget child;

  @override
  State<CachedStaticLayer> createState() => _CachedStaticLayerState();
}

class _CachedStaticLayerState extends State<CachedStaticLayer> {
  final _controller = SnapshotController(allowSnapshotting: true);

  @override
  Widget build(BuildContext context) => SnapshotWidget(
    key: ValueKey(MediaQuery.devicePixelRatioOf(context)),
    controller: _controller,
    autoresize: true,
    child: widget.child,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }
}

class _BackdropGlow extends StatelessWidget {
  const _BackdropGlow({required this.size, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: size,
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          boxShadow: <BoxShadow>[
            BoxShadow(color: color, blurRadius: size * .42, spreadRadius: 12),
          ],
        ),
      ),
    );
  }
}

class _ChessboardWatermarkPainter extends CustomPainter {
  const _ChessboardWatermarkPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final double shortest = math.min(size.width, size.height);
    final double boardSize = math.min(
      math.max(shortest * .82, 360),
      math.min(size.width * .82, 760),
    );
    final double square = boardSize / 8;
    final Offset origin = Offset(
      (size.width - boardSize) / 2,
      (size.height - boardSize) / 2,
    );
    final Paint light = Paint()..color = const Color(0x08FFFFFF);
    final Paint dark = Paint()..color = const Color(0x10000000);
    for (int rank = 0; rank < 8; rank++) {
      for (int file = 0; file < 8; file++) {
        canvas.drawRect(
          Rect.fromLTWH(
            origin.dx + file * square,
            origin.dy + rank * square,
            square,
            square,
          ),
          (rank + file).isEven ? light : dark,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
