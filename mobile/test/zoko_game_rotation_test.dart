import 'package:chessverse_ai/core/zoko_preview/zoko_game_layout.dart';
import 'package:chessverse_ai/core/zoko_preview/zoko_preview.dart';
import 'package:chessverse_ai/core/zoko_preview/zoko_preview_viewport.dart';
import 'package:chessverse_ai/features/online/data/online_match_api.dart';
import 'package:chessverse_ai/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

const match = OnlineMatchDto(
  id: '44444444-4444-4444-4444-444444444444', roomCode: 'CVLOCK',
  status: 'ACTIVE', yourColor: 'BLACK', activeColor: 'BLACK',
  whitePlayerName: 'White player', blackPlayerName: 'Black player',
  fen: '', moves: [OnlineMoveDto(ply: 0, uci: 'e2e4')],
);

class _OfflineMatch extends OnlineMatchApi {
  const _OfflineMatch();
  @override
  Future<OnlineMatchDto> getMatch(String token, String matchId) async => match;
  @override
  Future<WebSocketChannel> openMatchChannel(String token, String matchId) async =>
      throw StateError('Offline fixture');
}

void main() {
  test('short portrait reserves both clocks, turn, gaps and header', () {
    for (final height in [430.0, 490.0, 555.0, 619.0, 620.0, 800.0]) {
      final side = zokoPortraitSide(Size(360, height), 136, 31);
      expect(side + 136 + 31 + 58 + 16, lessThanOrEqualTo(height));
      expect(side, lessThanOrEqualTo(360));
    }
  });

  testWidgets('landscape keeps all squares clear of both clocks and controls', (t) async {
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    for (final size in [const Size(788,258),const Size(844,360),const Size(640,320),const Size(788,258)]) {
      t.view.physicalSize = size;
      await t.pumpWidget(const MaterialApp(home: Scaffold(body: ZokoLandscapeGame(
        board: ColoredBox(color: Colors.black), header: Text('Header'),
        turn: Text('Turn'), players: SizedBox(height:104,child:Text('Players')),
        toggle: Text('Coach'), coach: Text('Panel'),
      ))));
      final board = t.getRect(find.byType(ColoredBox).last);
      expect(board.width, size.height-8);
      expect(board.height,board.width);
      for (final name in ['Players','Header','Turn','Coach']) {
        expect(board.overlaps(t.getRect(find.text(name))),isFalse);
      }
      expect(t.takeException(),isNull);
    }
  });

  testWidgets('Zoko match survives repeated rotations with bottom rank visible', (t) async {
    FlutterSecureStorage.setMockInitialValues({'settings.language':'en'});
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(788,258);
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(
      theme: ThemeData(platform: TargetPlatform.android),
      builder: (_,child)=>ZokoPreviewViewport(child:child!),
      home: const GameScreen(initiallySignedIn:true,useRemoteEngine:false,
        initialGameMode:GameMode.online, initialOnlineMatch:match,
        initialAuthToken:'test-token',onlineApi:_OfflineMatch()),
    ));
    final state = t.state(find.byType(GameScreen));
    for (final size in [const Size(788,258),const Size(360,520),const Size(844,360),const Size(360,670),const Size(788,258)]) {
      t.view.physicalSize=size;
      await t.pump();
      await t.pump(const Duration(milliseconds:300));
      expect(t.state(find.byType(GameScreen)),same(state));
      final board=t.getRect(find.byType(ChessBoard));
      expect(board.bottom,lessThanOrEqualTo(size.height));
      expect(board.top,greaterThanOrEqualTo(0));
      if (size.width>size.height) expect(board.width,greaterThan(size.height*.88));
      for (final name in ['White player','Black player']) {
        final rect=t.getRect(find.text(name));
        expect(board.overlaps(rect),isFalse);
        expect(rect.bottom,lessThanOrEqualTo(size.height));
      }
      expect(t.takeException(),isNull);
    }
    await t.pumpWidget(const SizedBox.shrink());
  },skip: !ZokoPreview.enabled);
}
