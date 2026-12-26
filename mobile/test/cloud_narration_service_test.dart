import 'dart:convert';
import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:chessverse_ai/core/audio/cloud_narration_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class _PlaybackErrorPlayer extends Fake implements AudioPlayer {
  final states = StreamController<PlayerState>.broadcast();
  final completions = StreamController<void>.broadcast();

  @override
  Stream<PlayerState> get onPlayerStateChanged => states.stream;

  @override
  Stream<void> get onPlayerComplete => completions.stream;

  @override
  Future<void> dispose() async {
    await states.close();
    await completions.close();
  }
}

class _ReleasedPlayer extends _PlaybackErrorPlayer {
  _ReleasedPlayer(this.message);
  final String message;
  int disposals = 0;

  @override
  Future<void> stop() async {
    throw PlatformException(
      code: 'Unexpected AndroidAudioError',
      message: message,
    );
  }

  @override
  Future<void> dispose() async {
    disposals++;
    await super.dispose();
    await stop();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const MethodChannel audioEvents = MethodChannel(
    'xyz.luan/audioplayers.global/events',
  );
  const MethodChannel audioGlobal = MethodChannel(
    'xyz.luan/audioplayers.global',
  );
  const MethodChannel audioPlayer = MethodChannel('xyz.luan/audioplayers');

  setUpAll(() {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(audioEvents, (_) async => null);
    messenger.setMockMethodCallHandler(audioGlobal, (_) async => null);
    messenger.setMockMethodCallHandler(audioPlayer, (_) async => null);
  });

  tearDownAll(() {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(audioEvents, null);
    messenger.setMockMethodCallHandler(audioGlobal, null);
    messenger.setMockMethodCallHandler(audioPlayer, null);
  });

  test('closing overlapping coach screens releases distinct players', () async {
    final ids = <String>[];
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(audioPlayer, (call) async {
      if (call.method == 'create') {
        ids.add(call.arguments['playerId'] as String);
      }
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(audioPlayer, (_) async => null),
    );
    final first = CloudNarrationService();
    final second = CloudNarrationService();
    await first.dispose();
    await second.stop();
    await second.dispose();
    expect(ids.toSet(), hasLength(2));
  });

  test('Android player already released during shutdown is safe', () async {
    final player = _ReleasedPlayer(
      'Player has not yet been created or has already been disposed.',
    );
    final service = CloudNarrationService(player: player);
    await service.stop();
    await Future.wait([service.dispose(), service.dispose()]);
    await service.stop();
    expect(player.disposals, 1);
  });

  test('unrelated audio failures remain observable', () async {
    final service = CloudNarrationService(
      player: _ReleasedPlayer('unexpected decoder failure'),
    );
    await expectLater(service.dispose(), throwsA(isA<PlatformException>()));
  });

  test(
    'late Android playback errors stop narration without escaping',
    () async {
      final player = _PlaybackErrorPlayer();
      final service = CloudNarrationService(player: player);
      final states = <CloudNarrationState>[];
      service.onStateChanged = states.add;
      player.completions.addError(
        PlatformException(
          code: 'AndroidAudioError',
          message: 'MEDIA_ERROR_UNKNOWN {what:-38}',
        ),
      );
      await Future<void>.delayed(Duration.zero);
      expect(states, contains(CloudNarrationState.stopped));
      await service.dispose();
    },
  );

  test('male and female coach previews use separate cached audio', () async {
    final genders = <String?>[];
    final service = CloudNarrationService(
      tokenProvider: () async => 'token',
      client: MockClient((request) async {
        genders.add(
          (jsonDecode(request.body) as Map)['voiceGender'] as String?,
        );
        return http.Response.bytes(
          [73, 68, 51, 4],
          200,
          headers: {'content-type': 'audio/mpeg'},
        );
      }),
    );
    await service.prepare(text: 'Coach gender cache test', language: 'te');
    await service.prepare(
      text: 'Coach gender cache test',
      language: 'te',
      voiceGender: 'male',
    );
    await service.prepare(
      text: 'Coach gender cache test',
      language: 'te',
      voiceGender: 'male',
    );
    expect(genders, [null, 'male']);
    await service.dispose();
  });

  test(
    'coaching tone is sent and cached separately from neutral narration',
    () async {
      final tones = <String?>[];
      final service = CloudNarrationService(
        tokenProvider: () async => 'session-token',
        client: MockClient((request) async {
          tones.add((jsonDecode(request.body) as Map)['tone'] as String?);
          return http.Response.bytes(
            [73, 68, 51, 4],
            200,
            headers: {'content-type': 'audio/mpeg'},
          );
        }),
      );
      await service.prepare(
        text: 'Tone cache regression',
        language: 'te',
        tone: 'encouraging',
      );
      await service.prepare(
        text: 'Tone cache regression',
        language: 'te',
        tone: 'caution',
      );
      await service.prepare(
        text: 'Tone cache regression',
        language: 'te',
        tone: 'encouraging',
      );
      await service.prepare(text: 'Tone cache regression', language: 'te');
      expect(tones, ['encouraging', 'caution', null]);
      await service.dispose();
    },
  );

  test('cancelled live cloud fetch never falls back or plays late', () async {
    final response = Completer<http.Response>();
    var current = true;
    var fallbacks = 0;
    final service = CloudNarrationService(
      tokenProvider: () async => 'session-token',
      client: MockClient((_) => response.future),
      localSpeaker: (_, _) async {
        fallbacks++;
        return true;
      },
    );
    final speech = service.speak(
      text: 'Cancelled move commentary',
      language: 'te',
      allowLocalFallback: false,
      canSpeak: () => current,
    );
    current = false;
    response.complete(http.Response('offline', 503));
    expect(await speech, false);
    expect(fallbacks, 0);
    await service.dispose();
  });

  test(
    'live coaching uses device speech when cloud audio is unavailable',
    () async {
      final spoken = <String>[];
      final service = CloudNarrationService(
        preferImmediateLocal: false,
        tokenProvider: () async => 'session-token',
        client: MockClient((_) async => http.Response('unavailable', 503)),
        localSpeaker: (text, language) async {
          spoken.add('$language:$text');
          return true;
        },
      );
      expect(
        await service.speak(text: 'Check your king', language: 'en'),
        isTrue,
      );
      expect(spoken, ['en:Check your king']);
      await service.dispose();
    },
  );

  test('cancelled live coaching does not start device speech', () async {
    final response = Completer<http.Response>();
    var current = true;
    var fallbacks = 0;
    final service = CloudNarrationService(
      preferImmediateLocal: false,
      tokenProvider: () async => 'session-token',
      client: MockClient((_) => response.future),
      localSpeaker: (_, _) async {
        fallbacks++;
        return true;
      },
    );
    final speech = service.speak(
      text: 'Cancelled fallback',
      language: 'en',
      canSpeak: () => current,
    );
    current = false;
    response.complete(http.Response('unavailable', 503));
    expect(await speech, isFalse);
    expect(fallbacks, 0);
    await service.dispose();
  });

  test(
    'speech preparation is authenticated and contains no Azure credential',
    () async {
      late http.Request captured;
      final CloudNarrationService service = CloudNarrationService(
        tokenProvider: () async => 'session-token',
        client: MockClient((http.Request request) async {
          captured = request;
          return http.Response('unavailable', 503);
        }),
      );

      await service.prepare(
        text: 'A safe king wins the story.',
        language: 'te',
      );

      expect(captured.headers['Authorization'], 'Bearer session-token');
      expect(captured.url.path, '/api/v1/speech/synthesize');
      expect(jsonDecode(captured.body), <String, String>{
        'text': 'A safe king wins the story.',
        'language': 'te',
      });
      expect(captured.body, isNot(contains('AZURE_SPEECH_KEY')));
      await service.dispose();
    },
  );

  test(
    'missing session uses immediate local fallback without a request',
    () async {
      int requests = 0;
      final CloudNarrationService service = CloudNarrationService(
        tokenProvider: () async => null,
        client: MockClient((http.Request request) async {
          requests++;
          return http.Response('', 500);
        }),
        localSpeaker: (_, _) async => true,
      );

      expect(
        await service.speak(text: 'Visible caption', language: 'en'),
        isTrue,
      );
      expect(requests, 0);
      await service.dispose();
    },
  );

  test(
    'cloud narration preparation is cached without a second request',
    () async {
      int requests = 0;
      final CloudNarrationService service = CloudNarrationService(
        tokenProvider: () async => 'session-token',
        client: MockClient((http.Request request) async {
          requests++;
          return http.Response.bytes(
            <int>[73, 68, 51, 4, 0, 0, 0, 0],
            200,
            headers: <String, String>{'content-type': 'audio/mpeg'},
          );
        }),
      );

      await service.prepare(text: 'Cached lesson', language: 'te');
      await service.prepare(text: 'Cached lesson', language: 'te');
      expect(requests, 1);
      await service.dispose();
    },
  );

  test('web-style narration does not wait for a slow cloud request', () async {
    int requests = 0;
    final CloudNarrationService service = CloudNarrationService(
      preferImmediateLocal: true,
      tokenProvider: () async => 'session-token',
      client: MockClient((http.Request request) async {
        requests++;
        await Future<void>.delayed(const Duration(seconds: 5));
        return http.Response('', 503);
      }),
      localSpeaker: (text, language) async =>
          text == 'Immediate lesson' && language == 'en',
    );

    final Stopwatch watch = Stopwatch()..start();
    expect(
      await service.speak(text: 'Immediate lesson', language: 'en'),
      isTrue,
    );
    watch.stop();
    expect(watch.elapsed, lessThan(const Duration(seconds: 1)));
    expect(requests, 0);
    await service.dispose();
  });

  test('translated preparation keeps the requested cloud voice', () async {
    int requests = 0;
    late http.Request captured;
    final CloudNarrationService service = CloudNarrationService(
      preferImmediateLocal: true,
      tokenProvider: () async => 'session-token',
      client: MockClient((http.Request request) async {
        requests++;
        captured = request;
        return http.Response.bytes(
          <int>[73, 68, 51, 4, 0, 0, 0, 0],
          200,
          headers: <String, String>{'content-type': 'audio/mpeg'},
        );
      }),
      localSpeaker: (_, _) async => true,
    );

    await service.prepare(text: 'తెలుగు పాఠం', language: 'te');
    expect(requests, 1);
    expect(jsonDecode(captured.body)['language'], 'te');
    await service.dispose();
  });

  test('browser speech can stop and start the next English lesson', () async {
    if (!kIsWeb) return;
    final CloudNarrationService service = CloudNarrationService(
      preferImmediateLocal: true,
      tokenProvider: () async => null,
    );

    expect(
      await service.speak(text: 'First chess lesson.', language: 'en'),
      isTrue,
    );
    await service.stop();
    expect(
      await service.speak(text: 'Next chess lesson.', language: 'en'),
      isTrue,
    );
    await service.dispose();
  });
}
