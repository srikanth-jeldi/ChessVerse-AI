import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('ad preflight includes asynchronous WebView UI startup', () {
    final activity = File(
      'android/app/src/main/kotlin/com/epitomehub/chessverse/MainActivity.kt',
    ).readAsStringSync();
    expect(activity, contains('.setShouldRunUiThreadStartUpTasks(true)'));
    expect(
      activity,
      contains('WebViewCompat.startUpWebView(applicationContext, config)'),
    );
    expect(activity, contains('if (testLab || emulator)'));
  });

  const base =
      'third_party/audioplayers_android/android/src/main/kotlin/'
      'xyz/luan/audioplayers';
  test('media operations and teardown share one worker looper', () {
    final plugin = File('$base/AudioplayersPlugin.kt').readAsStringSync();
    expect(
      File('pubspec.yaml').readAsStringSync(),
      contains('path: third_party/audioplayers_android'),
    );
    for (final step in [
      'audio = Handler(thread.looper)',
      'dispatch(call, response, ::methodHandler)',
      'dispatch(call, response, ::globalMethodHandler)',
      'audio.post { safeCall(',
      'owner.quitSafely()',
      'main.post { eventSink?.success',
      'main.post { eventSink?.error',
      'main.post { eventChannel.setStreamHandler',
    ]) {
      expect(plugin, contains(step));
    }
    final focus = File('$base/player/FocusManager.kt').readAsStringSync();
    expect(
      focus,
      contains(
        'setOnAudioFocusChangeListener({ handleFocusResult(it) }, owner)',
      ),
    );
  });

  test('launch waits asynchronously after checking native libraries', () {
    final source = File(
      'android/app/src/main/kotlin/com/epitomehub/chessverse/StartupActivity.kt',
    ).readAsStringSync();
    expect(source, contains('SystemClock.uptimeMillis() < drawDeadline'));
    expect(source, contains('loader.ensureInitializationCompleteAsync('));
    expect(source, isNot(contains('loader.ensureInitializationComplete(')));
    expect(source, contains('generation != attempt) return@Runnable'));
    expect(
      source.indexOf('loader.startInitialization('),
      greaterThan(source.indexOf('NativeLibraryInventory.complete(')),
    );
    expect(source, contains('FlutterShellArgs.fromIntent(flags)'));
    expect(source, isNot(contains('FlutterShellArgs.fromIntent(intent)')));
  });
}
