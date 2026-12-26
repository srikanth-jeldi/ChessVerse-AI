import 'package:chessverse_ai/core/startup_foreground.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('rapid focus changes restart the foreground quiet period', (
    tester,
  ) async {
    final binding = tester.binding;
    binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    var runs = 0;
    waitForStableForeground().then((_) => runs++);
    await tester.pump(const Duration(milliseconds: 450));
    binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pump(const Duration(seconds: 2));
    expect(runs, 0);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump(const Duration(milliseconds: 499));
    expect(runs, 0);
    await tester.pump(const Duration(milliseconds: 1));
    expect(runs, 1);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump(const Duration(seconds: 1));
    expect(runs, 1);
  });

  testWidgets('inactive startup waits until the first stable resume', (
    tester,
  ) async {
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    var done = false;
    waitForStableForeground().then((_) => done = true);
    await tester.pump(const Duration(seconds: 10));
    expect(done, isFalse);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump(const Duration(milliseconds: 500));
    expect(done, isTrue);
  });
}
