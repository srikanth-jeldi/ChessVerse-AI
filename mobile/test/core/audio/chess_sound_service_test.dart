import 'package:flutter_test/flutter_test.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';

import 'package:chessverse_ai/core/audio/chess_sound_service.dart';

class _TestAudioCache extends AudioCache {
  @override
  Future<String> loadPath(String fileName) async => '/test/$fileName';
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'board effects reuse native source, coalesce requests and survive disposal',
    () async {
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      const player = MethodChannel('xyz.luan/audioplayers');
      const global = MethodChannel('xyz.luan/audioplayers.global');
      const events = MethodChannel('xyz.luan/audioplayers.global/events');
      const moveEvents = MethodChannel(
        'xyz.luan/audioplayers/events/chessverse-move',
      );
      Map<dynamic, dynamic>? context;
      String? sourceMethod;
      final calls = <String>[];
      bool failSource = false;
      final previousTimeout = AudioPlayer.preparationTimeout;
      final previousCache = AudioCache.instance;
      AudioCache.instance = _TestAudioCache();
      AudioPlayer.preparationTimeout = const Duration(milliseconds: 500);
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      messenger.setMockMethodCallHandler(global, (_) async => null);
      messenger.setMockMethodCallHandler(events, (_) async => null);
      messenger.setMockMethodCallHandler(moveEvents, (_) async => null);
      messenger.setMockMethodCallHandler(player, (call) async {
        calls.add(call.method);
        if (call.method == 'setAudioContext') {
          context = call.arguments as Map;
        }
        if (call.method.startsWith('setSource')) {
          sourceMethod = call.method;
          if (failSource) throw PlatformException(code: 'source-unavailable');
          messenger.handlePlatformMessage(
            moveEvents.name,
            const StandardMethodCodec().encodeSuccessEnvelope({
              'event': 'audio.onPrepared',
              'value': true,
            }),
            (_) {},
          );
        }
        return null;
      });
      try {
        ChessSoundService.instance.enabled = true;
        await ChessSoundService.instance.move();
        expect(context, isNotNull);
        expect(context!['audioFocus'], 0);
        expect(sourceMethod, 'setSourceUrl');
        expect(calls.where((c) => c == 'setPlayerMode'), hasLength(1));
        await ChessSoundService.instance.move();
        expect(calls.where((c) => c == 'setSourceUrl'), hasLength(1));
        expect(calls.where((c) => c == 'setAudioContext'), hasLength(1));
        expect(calls.where((c) => c == 'resume'), hasLength(2));
        await Future.wait(
          List.generate(12, (_) => ChessSoundService.instance.move()),
        );
        expect(calls.where((c) => c == 'resume'), hasLength(3));
        ChessSoundService.instance.enabled = false;
        await ChessSoundService.instance.move();
        expect(calls.where((c) => c == 'resume'), hasLength(3));
        ChessSoundService.instance.enabled = true;
        await ChessSoundService.instance.dispose();
        failSource = true;
        await ChessSoundService.instance.move();
        expect(calls.where((c) => c == 'resume'), hasLength(3));
        failSource = false;
        await ChessSoundService.instance.move();
        expect(calls.where((c) => c == 'resume'), hasLength(4));
        expect(calls.where((c) => c == 'setSourceUrl'), hasLength(3));
      } finally {
        AudioPlayer.preparationTimeout = previousTimeout;
        AudioCache.instance = previousCache;
        debugDefaultTargetPlatformOverride = null;
        await ChessSoundService.instance.dispose();
        messenger.setMockMethodCallHandler(player, null);
        messenger.setMockMethodCallHandler(global, null);
        messenger.setMockMethodCallHandler(events, null);
        messenger.setMockMethodCallHandler(moveEvents, null);
      }
    },
  );

  test('runtime chess sounds remain in the asset bundle', () async {
    final paths = <String>{
      ...ChessSoundService.pieceAssetPaths.values,
      'audio/check-warning.wav',
      'audio/chess_capture.wav',
      'audio/chess_check.wav',
      'audio/chess_checkmate_dark.wav',
      'audio/chess_draw.wav',
      'audio/chess_error.wav',
      'audio/chess_move.wav',
      'audio/chess_tap.wav',
      'audio/chess_victory.wav',
    };
    for (final path in paths) {
      final bytes = await rootBundle.load('assets/$path');
      expect(bytes.lengthInBytes, greaterThan(0), reason: path);
    }
  });

  test('every chess piece has a genuinely distinct sound asset', () {
    final Iterable<String> paths = ChessSoundService.pieceAssetPaths.values;

    expect(
      ChessSoundService.pieceAssetPaths.keys,
      containsAll(<String>['P', 'N', 'B', 'R', 'Q', 'K']),
    );
    expect(paths.toSet(), hasLength(6));
    expect(ChessSoundService.assetForPiece('n'), 'audio/piece_knight.ogg');
    expect(ChessSoundService.assetForPiece('b'), 'audio/piece_bishop.ogg');
    expect(ChessSoundService.assetForPiece('q'), 'audio/piece_queen.wav');
    expect(ChessSoundService.assetForPiece('k'), 'audio/piece_king.wav');
  });

  test('unknown piece code safely falls back to the normal move sound', () {
    expect(ChessSoundService.assetForPiece('?'), 'audio/chess_move.wav');
  });
}
