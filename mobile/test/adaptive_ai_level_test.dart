import 'package:flutter_test/flutter_test.dart';
import 'package:chessverse_ai/core/adaptive_ai_level.dart';
import 'package:chessverse_ai/core/local_game_archive.dart';

void main() {
  test('quick play changes gradually and stays within supported levels', () {
    expect(nextAdaptiveAiLevel(4, []), 4);
    expect(nextAdaptiveAiLevel(4, ['win']), 4);
    expect(nextAdaptiveAiLevel(4, ['win', 'draw', 'win']), 5);
    expect(nextAdaptiveAiLevel(4, ['loss', 'loss']), 3);
    expect(nextAdaptiveAiLevel(10, ['win', 'win']), 10);
    expect(nextAdaptiveAiLevel(1, ['loss', 'loss']), 1);
  });
  test('post-game highlight selects the strongest explained mistake', () {
    SavedMoveReview review(String grade, int loss, String best) => SavedMoveReview(
      ply: loss, fenBefore: '', playedMove: 'd4', bestMove: best,
      classification: grade, centipawnLoss: loss, opponentThreat: '',
      explanation: 'The knight is under attack.', principalVariation: const [],
    );
    final bad = review('Blunder', 250, 'Nf3');
    expect(postGameHighlight([review('Mistake', 100, 'e4'), bad]), same(bad));
    expect(postGameHighlight([review('Best', 0, 'e4'), review('Blunder', 300, '')]), isNull);
  });
}
