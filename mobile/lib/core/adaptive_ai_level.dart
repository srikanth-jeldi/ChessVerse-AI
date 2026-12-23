import 'app_preferences.dart';
import 'local_game_archive.dart';

/// Adjusts the quick-play opponent gradually using completed, rated-by-outcome
/// computer games. Explicit difficulty selections remain under player control.
int nextAdaptiveAiLevel(int current, List<String> recentOutcomes) {
  final recent = recentOutcomes.take(3);
  final wins = recent.where((outcome) => outcome == 'win').length;
  final losses = recent.where((outcome) => outcome == 'loss').length;
  final delta = wins >= 2 ? 1 : losses >= 2 ? -1 : 0;
  return (current + delta).clamp(1, 10).toInt();
}

class AdaptiveAiLevel {
  static const _prefs = AppPreferences();
  static Future<void> _writes = Future<void>.value();
  static int? _cached;

  static Future<int> suggest() async {
    if (_cached != null) return _cached!;
    try {
      final raw = await _prefs.readString('quickPlay.aiLevel', fallback: '4');
      return _cached = (int.tryParse(raw) ?? 4).clamp(1, 10).toInt();
    } catch (_) {
      return 4;
    }
  }

  static Future<void> record(int playedLevel, String outcome) {
    if (!const {'win', 'loss', 'draw'}.contains(outcome)) {
      return Future<void>.value();
    }
    _writes = _writes.then((_) async {
      try {
        final raw = await _prefs.readString('quickPlay.outcomes', fallback: '');
        final recent = [outcome, ...raw.split(',').where((s) => s.isNotEmpty)].take(3).toList();
        final next = nextAdaptiveAiLevel(playedLevel, recent);
        _cached = next;
        await _prefs.writeString('quickPlay.outcomes', recent.join(','));
        await _prefs.writeString('quickPlay.aiLevel', '$next');
      } catch (_) {
        // Optional adaptation must never delay or interrupt a game.
      }
    });
    return _writes;
  }
}

/// Only surface an actual reviewed mistake, with a concrete alternative.
SavedMoveReview? postGameHighlight(Iterable<SavedMoveReview> reviews) {
  SavedMoveReview? worst;
  for (final review in reviews) {
    if (review.classification != 'Mistake' && review.classification != 'Blunder') continue;
    if (review.bestMove.trim().isEmpty || review.explanation.trim().isEmpty) continue;
    if (worst == null || review.centipawnLoss > worst.centipawnLoss) worst = review;
  }
  return worst;
}
