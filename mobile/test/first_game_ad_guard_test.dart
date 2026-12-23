import 'package:chessverse_ai/core/ads/post_match_ad_service.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  test('first completed game stays protected across callbacks and restarts', () async {
    final service = PostMatchAdService.forTesting();
    expect(await service.mayShowAfterGame('puzzle:one'), false);
    expect(await service.mayShowAfterGame('computer:first'), false);
    expect(await service.mayShowAfterGame('computer:first'), false);
    final restarted = PostMatchAdService.forTesting();
    expect(await restarted.mayShowAfterGame('computer:first'), false);
    expect(await restarted.mayShowAfterGame('computer:second'), true);
    expect(await restarted.mayShowAfterGame('puzzle:two'), true);
  });

  test('concurrent completions protect exactly the first game', () async {
    final service = PostMatchAdService.forTesting();
    expect(await Future.wait([
      service.mayShowAfterGame('computer:first'),
      service.mayShowAfterGame('computer:second'),
    ]), [false, true]);
  });
}
