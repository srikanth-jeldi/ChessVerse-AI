// Use a disposable test device. With CHESSVERSE_UI_TEST=true, always pass
// --no-uninstall to flutter test. Cleanup can target the production app ID.
// Check for an existing .uitest signing key mismatch before installing.
import 'package:integration_test/integration_test.dart';

import '../test/android_route_guard_test.dart' as routes;
import '../test/rtl_board_animation_test.dart' as board;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  routes.main();
  board.main(realTime: true);
}
