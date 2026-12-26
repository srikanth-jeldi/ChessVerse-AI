import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:http/http.dart' as http;

import '../../features/auth/data/auth_session_store.dart';
import '../config/app_config.dart';

enum CloudNarrationState { stopped, playing, paused }

class CloudNarrationService {
  CloudNarrationService({
    http.Client? client,
    AudioPlayer? player,
    this._sessionStore = const AuthSessionStore(),
    this._tokenProvider,
    bool? preferImmediateLocal,
    this._localSpeaker,
  }) : _client = client ?? http.Client(),
       // Overlapping screens must not share a native player ID.
       _player = player ?? AudioPlayer(),
       _preferImmediateLocal = preferImmediateLocal ?? kIsWeb {
    void handlePlaybackError(Object error, StackTrace stack) {
      // Native media failures can arrive after play() completes. Stop the
      // narration indicator and keep optional audio from reaching the global
      // uncaught-error handler.
      onStateChanged?.call(CloudNarrationState.stopped);
    }

    _stateSubscription = _player.onPlayerStateChanged.listen((
      PlayerState state,
    ) {
      onStateChanged?.call(switch (state) {
        PlayerState.playing => CloudNarrationState.playing,
        PlayerState.paused => CloudNarrationState.paused,
        _ => CloudNarrationState.stopped,
      });
    }, onError: handlePlaybackError);
    _completeSubscription = _player.onPlayerComplete.listen(
      (_) => onStateChanged?.call(CloudNarrationState.stopped),
      onError: handlePlaybackError,
    );
    {
      _localTts.setStartHandler(
        () => onStateChanged?.call(CloudNarrationState.playing),
      );
      _localTts.setCompletionHandler(() {
        _usingLocalTts = false;
        onStateChanged?.call(CloudNarrationState.stopped);
      });
      _localTts.setCancelHandler(() {
        _usingLocalTts = false;
        onStateChanged?.call(CloudNarrationState.stopped);
      });
      _localTts.setErrorHandler((_) {
        _usingLocalTts = false;
        onStateChanged?.call(CloudNarrationState.stopped);
      });
    }
  }

  static const int _maxAudioBytes = 8 * 1024 * 1024;
  static const int _maxCacheEntries = 24;
  static final LinkedHashMap<String, Uint8List> _memoryCache =
      LinkedHashMap<String, Uint8List>();

  final http.Client _client;
  final AudioPlayer _player;
  final AuthSessionStore _sessionStore;
  final Future<String?> Function()? _tokenProvider;
  final bool _preferImmediateLocal;
  final Future<bool> Function(String text, String language)? _localSpeaker;
  final FlutterTts _localTts = FlutterTts();
  final Map<String, Future<Uint8List?>> _pendingAudio =
      <String, Future<Uint8List?>>{};
  bool _usingLocalTts = false;
  bool _disposed = false;
  String _localText = '';
  late final StreamSubscription<PlayerState> _stateSubscription;
  late final StreamSubscription<void> _completeSubscription;

  void Function(CloudNarrationState state)? onStateChanged;

  Future<bool> speak({
    required String text,
    required String language,
    bool allowLocalFallback = true,
    Duration cloudTimeout = const Duration(seconds: 8),
    bool waitForLocalCompletion = true,
    String tone = 'neutral',
    String voiceGender = 'female',
    bool Function()? canSpeak,
  }) async {
    bool current() => !_disposed && (canSpeak?.call() ?? true);
    Future<bool> fallback(String text) async => current() && allowLocalFallback
        ? _speakLocalFallback(
            text,
            language,
            canSpeak: current,
            waitForCompletion: waitForLocalCompletion,
          )
        : false;
    if (!current()) return false;
    final String cleanText = text.trim();
    if (cleanText.isEmpty || cleanText.length > 2400) return false;
    final String cacheKey =
        '$language\u0000$tone\u0000$voiceGender\u0000$cleanText';
    Uint8List? audio = _memoryCache.remove(cacheKey);
    if (audio != null) _memoryCache[cacheKey] = audio;
    // Browser speech must begin directly inside the user's click gesture.
    // Waiting on a slow cloud request first can make Chrome reject playback.
    final String normalizedLanguage = language.toLowerCase();
    final bool english =
        normalizedLanguage == 'en' || normalizedLanguage.startsWith('en-');
    if (audio == null &&
        _preferImmediateLocal &&
        english &&
        allowLocalFallback) {
      return fallback(cleanText);
    }
    try {
      audio ??= await _fetchAudio(
        cleanText,
        language,
        cacheKey,
        tone,
        voiceGender,
      ).timeout(cloudTimeout);
      if (!current()) return false;
      if (audio == null) {
        return await fallback(cleanText);
      }
      await _player.stop();
      if (!current()) return false;
      await _player.play(BytesSource(audio));
      return true;
    } on Object {
      onStateChanged?.call(CloudNarrationState.stopped);
      return fallback(cleanText);
    }
  }

  /// Fetches narration while the lesson is opening. On web this means the
  /// later button press can start cached audio inside the browser gesture.
  Future<void> prepare({
    required String text,
    required String language,
    String tone = 'neutral',
    String voiceGender = 'female',
  }) async {
    if (_disposed) return;
    final String cleanText = text.trim();
    if (cleanText.isEmpty || cleanText.length > 2400) return;
    final String cacheKey =
        '$language\u0000$tone\u0000$voiceGender\u0000$cleanText';
    if (_memoryCache.containsKey(cacheKey)) return;
    try {
      await _fetchAudio(cleanText, language, cacheKey, tone, voiceGender);
    } on Object {
      // Local browser/device speech remains the safe fallback on button press.
    }
  }

  Future<Uint8List?> _fetchAudio(
    String text,
    String language,
    String cacheKey,
    String tone,
    String voiceGender,
  ) {
    final Uint8List? cached = _memoryCache[cacheKey];
    if (cached != null) return Future<Uint8List?>.value(cached);
    return _pendingAudio.putIfAbsent(cacheKey, () {
      final Future<Uint8List?> download = _downloadAudio(
        text,
        language,
        cacheKey,
        tone,
        voiceGender,
      );
      // `whenComplete` creates a second Future. If the download fails and that
      // Future is detached, Flutter reports an uncaught fatal error even when
      // the caller correctly handles the original failure and falls back to
      // local narration.
      unawaited(
        download.then<void>(
          (_) => _pendingAudio.remove(cacheKey),
          onError: (Object error, StackTrace stackTrace) {
            _pendingAudio.remove(cacheKey);
          },
        ),
      );
      return download;
    });
  }

  Future<Uint8List?> _downloadAudio(
    String text,
    String language,
    String cacheKey,
    String tone,
    String voiceGender,
  ) async {
    final String? token;
    if (_tokenProvider != null) {
      token = await _tokenProvider();
    } else {
      final StoredAuthSession? session = await _sessionStore.read();
      token = session == null || session.isExpired ? null : session.token;
    }
    if (token == null || token.isEmpty) return null;
    final http.Request request =
        http.Request(
            'POST',
            Uri.parse('${AppConfig.apiBaseUrl}/api/v1/speech/synthesize'),
          )
          ..headers.addAll(<String, String>{
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
            'Accept': 'audio/mpeg',
          })
          ..body = jsonEncode(<String, String>{
            'text': text,
            'language': language,
            if (tone != 'neutral') 'tone': tone,
            if (voiceGender != 'female') 'voiceGender': voiceGender,
          });
    final http.StreamedResponse response = await _client
        .send(request)
        .timeout(const Duration(seconds: 20));
    if (response.statusCode != 200 ||
        !(response.headers['content-type'] ?? '').startsWith('audio/mpeg')) {
      await response.stream.drain<void>();
      return null;
    }
    final BytesBuilder bytes = BytesBuilder(copy: false);
    await for (final List<int> chunk in response.stream) {
      bytes.add(chunk);
      if (bytes.length > _maxAudioBytes) return null;
    }
    final Uint8List audio = bytes.takeBytes();
    if (audio.isEmpty) return null;
    _memoryCache[cacheKey] = audio;
    while (_memoryCache.length > _maxCacheEntries) {
      _memoryCache.remove(_memoryCache.keys.first);
    }
    return audio;
  }

  Future<bool> _speakLocalFallback(
    String text,
    String language, {
    required bool Function() canSpeak,
    required bool waitForCompletion,
  }) async {
    if (!canSpeak()) return false;
    final Future<bool> Function(String, String)? localSpeaker = _localSpeaker;
    if (localSpeaker != null) return localSpeaker(text, language);
    try {
      final String locale = switch (language.toLowerCase()) {
        'te' => 'te-IN',
        'hi' => 'hi-IN',
        'ta' => 'ta-IN',
        'kn' => 'kn-IN',
        'ml' => 'ml-IN',
        'mr' => 'mr-IN',
        'bn' => 'bn-IN',
        'gu' => 'gu-IN',
        'pa' => 'pa-IN',
        'ur' => 'ur-PK',
        'ar' => 'ar-SA',
        'es' => 'es-ES',
        'fr' => 'fr-FR',
        'de' => 'de-DE',
        'it' => 'it-IT',
        'pt' => 'pt-BR',
        'ru' => 'ru-RU',
        'uk' => 'uk-UA',
        'tr' => 'tr-TR',
        'fa' => 'fa-IR',
        'zh' => 'zh-CN',
        'ja' => 'ja-JP',
        'ko' => 'ko-KR',
        'id' => 'id-ID',
        'ms' => 'ms-MY',
        'th' => 'th-TH',
        'vi' => 'vi-VN',
        'pl' => 'pl-PL',
        'nl' => 'nl-NL',
        'sv' => 'sv-SE',
        'el' => 'el-GR',
        'he' => 'he-IL',
        'sw' => 'sw-KE',
        _ => 'en-IN',
      };
      // Cloud-player cleanup must never prevent the independent browser/device
      // speech engine from speaking when connectivity or audio plugins fail.
      try {
        await _player.stop();
      } on Object {
        // Continue with local TTS.
      }
      try {
        await _localTts.stop();
      } on Object {
        // A fresh speak call below can still initialize the speech engine.
      }
      bool languageAvailable = true;
      if (!kIsWeb) {
        try {
          languageAvailable =
              (await _localTts.isLanguageAvailable(locale)) == true;
        } on Object {
          // Let the platform try when it cannot report installed voices.
        }
      }
      // Never silently read translated lesson text with an English voice.
      // Cloud narration remains the cross-language source; the local fallback
      // is useful only when this exact locale exists on the device. Browsers
      // frequently return an empty voice list until the first user gesture,
      // so web must be allowed to attempt the requested locale directly.
      if (!languageAvailable) return false;
      await _localTts.setLanguage(locale);
      // Web Speech uses 1.0 as its natural rate. The previous .45 setting
      // made Telugu narration sound unnaturally slow and exhausted.
      await _localTts.setSpeechRate(kIsWeb ? .90 : .48);
      await _localTts.setPitch(1.0);
      await _localTts.setVolume(1.0);
      if (!kIsWeb) await _localTts.awaitSpeakCompletion(waitForCompletion);
      if (!canSpeak()) return false;
      _localText = text;
      _usingLocalTts = true;
      onStateChanged?.call(CloudNarrationState.playing);
      final dynamic result = await _localTts.speak(text);
      if (result == 0 || result == false) throw StateError('TTS rejected');
      return true;
    } on Object {
      _usingLocalTts = false;
      onStateChanged?.call(CloudNarrationState.stopped);
      return false;
    }
  }

  Future<void> pause() async {
    if (_usingLocalTts) {
      await _localTts.pause();
    } else {
      await _player.pause();
    }
  }

  Future<void> resume() async {
    if (_usingLocalTts) {
      // Web Speech resumes when speak is invoked while paused.
      await _localTts.speak(_localText);
    } else {
      await _player.resume();
    }
  }

  // Each screen owns its own native player. A previous screen can finish
  // disposal after the next screen has already started speaking.
  Future<void> _finishPlayer(Future<void> Function() operation) async {
    try {
      await operation();
    } on PlatformException catch (error) {
      if (!error.code.contains('AndroidAudioError') ||
          !(error.message ?? '').contains('already been disposed')) {
        rethrow;
      }
      // Android has already removed this player during engine teardown.
    }
  }

  Future<void> stop() async {
    if (_disposed) return;
    await _finishPlayer(_player.stop);
    try {
      await _localTts.stop();
    } on MissingPluginException {
      // Unit tests and unsupported desktop shells do not register native TTS.
    }
    _usingLocalTts = false;
  }

  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    onStateChanged = null;
    await _stateSubscription.cancel();
    await _completeSubscription.cancel();
    _client.close();
    try {
      await _localTts.stop();
    } on MissingPluginException {
      // Unit tests and unsupported desktop shells do not register native TTS.
    } finally {
      await _finishPlayer(_player.dispose);
    }
  }
}
