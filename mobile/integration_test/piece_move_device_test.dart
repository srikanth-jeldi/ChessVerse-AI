import 'package:integration_test/integration_test.dart';

import '../test/rtl_board_animation_test.dart' as board_moves;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  board_moves.main(realTime: true);
}
