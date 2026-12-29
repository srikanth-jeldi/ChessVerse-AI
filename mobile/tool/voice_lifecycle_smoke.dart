// Debug-only side-by-side device test. No account, ad or network calls.
import 'dart:async';

import 'package:chessverse_ai/core/audio/cloud_narration_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (!const bool.fromEnvironment('dart.vm.product')) {
    runApp(
      const MaterialApp(
        home: Scaffold(body: Center(child: CircularProgressIndicator())),
      ),
    );
    await WidgetsBinding.instance.waitUntilFirstFrameRasterized;
    try {
      await check().timeout(const Duration(seconds: 40));
      debugPrint('VOICE371 PASS');
    } catch (error, stack) {
      debugPrint('VOICE371 FAIL $error $stack');
    }
  }
}

Future<void> check() async {
  final data = await rootBundle.load('assets/audio/chess_move.wav');
  CloudNarrationService create() => CloudNarrationService(
    tokenProvider: () async => 'local-test',
    client: MockClient(
      (_) async => http.Response.bytes(
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
        200,
        headers: {'content-type': 'audio/mpeg'},
      ),
    ),
  );
  for (var round = 0; round < 5; round++) {
    final old = create();
    final next = create();
    final closing = old.dispose();
    final playing = await next.speak(
      text: 'move',
      language: 'en',
      allowLocalFallback: false,
    );
    await closing;
    if (!playing) throw StateError('overlap failed');
    await next.stop();
    await next.dispose();
  }
  debugPrint('VOICE371 overlapping players passed');
  final service = CloudNarrationService(tokenProvider: () async => null);
  try {
    final ok = await service.speak(text: 'Voice coach ready.', language: 'en');
    if (!ok) throw StateError('device speech failed');
    debugPrint('VOICE371 local speech completed');
  } finally {
    await service.dispose();
  }
}
