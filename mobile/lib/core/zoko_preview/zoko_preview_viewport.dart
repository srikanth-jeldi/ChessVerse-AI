import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'zoko_preview.dart';

/// Keeps the game controls within the visible part of Zoko's phone frame.
class ZokoPreviewViewport extends StatelessWidget {
  const ZokoPreviewViewport({super.key, required this.child, this.frameInsets});

  final Widget child;
  final ValueListenable<EdgeInsets>? frameInsets;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    if (size.width >= 600 || size.height <= size.width) return child;

    const minimumTop = 24.0;
    const minimumContentHeight = 320.0;
    final insetBudget = (size.height - minimumContentHeight).clamp(
      minimumTop,
      double.infinity,
    );
    return ValueListenableBuilder<EdgeInsets>(
      valueListenable: frameInsets ?? ZokoPreview.frameInsets,
      builder: (context, hidden, child) {
        final top = hidden.top.clamp(minimumTop, insetBudget);
        return SafeArea(
          left: false,
          right: false,
          minimum: EdgeInsets.only(
            top: top,
            bottom: hidden.bottom.clamp(0.0, insetBudget - top),
          ),
          child: child!,
        );
      },
      child: child,
    );
  }
}
