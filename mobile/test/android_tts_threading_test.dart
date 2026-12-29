import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// These source guards cover the vendored Android implementation even on
// Linux CI without a device. The real engine is exercised by the smoke app.
void main() {
  final plugin = File(
    'third_party/flutter_tts/android/src/main/kotlin/com/'
    'eyedeadevelopment/fluttertts/FlutterTtsPlugin.kt',
  ).readAsStringSync().replaceAll('\r\n', '\n');

  String section(String start, String end) {
    final from = plugin.indexOf(start);
    expect(from, isNonNegative, reason: start);
    final to = plugin.indexOf(end, from + start.length);
    expect(to, greaterThan(from), reason: end);
    return plugin.substring(from, to);
  }

  test('engine attachment cannot eagerly bind speech or query its locale', () {
    final attach = section(
      'private fun initInstance',
      'override fun onDetachedFromEngine',
    );
    expect(attach, isNot(contains('TextToSpeech(')));
    expect(attach, isNot(contains('defaultVoice')));
    final init = section(
      'private val onInitListener',
      'override fun onMethodCall',
    );
    expect(init, contains('worker?.post'));
    expect(init, isNot(contains('defaultVoice')));
    expect(init, isNot(contains('.language =')));
    expect(init, isNot(contains('setLanguage(')));
  });

  test('method dispatch and engine shutdown stay off the main looper', () {
    final calls = section('override fun onMethodCall', 'private fun dispatch');
    expect(calls, contains('HandlerThread("ChessVerse-TTS")'));
    expect(calls, contains('queue.post { dispatch(call, result) }'));
    expect(calls, isNot(contains('TextToSpeech(')));
    expect(calls, isNot(contains('handleReadyCall(')));
    final detach = section(
      'override fun onDetachedFromEngine',
      'private val utteranceProgressListener',
    );
    expect(detach, contains('queue.post {'));
    expect(
      detach.indexOf('tts?.shutdown()'),
      greaterThan(detach.indexOf('queue.post {')),
    );
    expect(detach, isNot(contains('.join(')));
  });
}
