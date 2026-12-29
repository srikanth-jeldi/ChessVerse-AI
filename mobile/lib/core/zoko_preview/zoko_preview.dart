import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import 'zoko_preview_stub.dart'
    if (dart.library.js_interop) 'zoko_preview_web.dart'
    as bridge;

class ZokoPreview {
  static const enabled = kIsWeb && bool.fromEnvironment('ZOKO_PREVIEW');
  static bool get reduceEffects => enabled && bridge.reduceEffects;
  static double? probeStart() => kIsWeb ? bridge.probeStart() : null;
  static Duration probeLatency(String url, double? start, Duration elapsed) {
    if (start == null) return elapsed;
    final ms = bridge.probeDuration(url, start);
    return ms != null && ms.isFinite && ms > 0
        ? Duration(microseconds: (ms * 1000).round())
        : elapsed;
  }
  static ValueListenable<EdgeInsets> get frameInsets => bridge.frameInsets;
  static bool useRoyalPack = true;

  static Future<String> store(String action) async {
    if (!enabled) return '';
    try {
      return await bridge.store(action);
    } catch (_) {
      return 'error';
    }
  }

  static bool _ready = false;
  static ZokoPreview? _activeGame;
  String? _game;

  static void ready() {
    if (!enabled || _ready) return;
    _ready = true;
    bridge.send('loadingStop');
    // Resolve the coach's glyphs together, before the first board and review.
    // Flutter Web invalidates paragraph layout when a fallback family arrives.
    // Use the normal font resolver so this keeps the same fonts and metrics.
    final symbols = TextPainter(
      text: const TextSpan(text: '✦ ▾ → ♟'),
      textDirection: TextDirection.ltr,
    );
    try {
      symbols.layout();
    } finally {
      symbols.dispose();
    }
  }

  void updateGame(String? game) {
    if (!enabled || game == _game) return;
    if (_activeGame == this) {
      bridge.send('gameplayStop');
      _activeGame = null;
    }
    _game = game;
    if (game == null) return;
    if (_activeGame != null) bridge.send('gameplayStop');
    _activeGame = this;
    bridge.send('gameplayStart');
  }
}
