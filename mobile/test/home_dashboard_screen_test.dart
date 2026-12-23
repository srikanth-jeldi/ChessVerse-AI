import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:chessverse_ai/core/app_ui_localizations.dart';
import 'package:chessverse_ai/core/theme/app_theme.dart';
import 'package:chessverse_ai/core/zoko_preview/zoko_preview.dart';
import 'package:chessverse_ai/core/zoko_preview/zoko_preview_viewport.dart';
import 'package:chessverse_ai/features/home/presentation/home_dashboard_screen.dart';
import 'package:chessverse_ai/features/social/data/community_api.dart';

void main() {
  Widget app({
    required VoidCallback onOnline,
    required VoidCallback onComputer,
    String playerName = 'Test Player',
    int? onlinePlayerCount,
    int? coinBalance,
    TournamentDto? nextTournament,
    List<Map<String,dynamic>> winners = const [],
    VoidCallback? onSavedGames,
    VoidCallback? onImportGame,
    VoidCallback? onLocalGame,
    ValueChanged<String>? onAiPersonaSelected,
  }) {
    return MaterialApp(
      theme: AppTheme.darkTheme,
      builder: (_, child) => ZokoPreview.enabled
          ? ZokoPreviewViewport(child: child!)
          : child!,
      home: HomeDashboardScreen(
        playerName: playerName,
        onlinePlayerCount: onlinePlayerCount,
        coinBalance: coinBalance,
        nextTournament: nextTournament,
        practiceWinners: winners,
        onPlayVsAi: onComputer,
        onAiPersonaSelected: onAiPersonaSelected,
        onDailyChallenge: () {},
        onLocalGame: onLocalGame ?? () {},
        onImportGame: onImportGame ?? () {},
        onOnlineGame: onOnline,
        onAnalysis: () {},
        onPuzzles: () {},
        onSavedGames: onSavedGames ?? () {},
        onLearnChess: () {},
        onProfile: () {},
        onSettings: () {},
        onTournaments: () {},
      ),
    );
  }

  testWidgets('Zoko phone Home scrolls from the pinned player header', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(app(onOnline: () {}, onComputer: () {}));
    final header = find.byKey(const ValueKey('pinned-preview-home-header'));
    final name = find.text('Test Player');
    final rivalHeading = find.text('CHOOSE YOUR AI RIVAL');
    final nameTop = tester.getTopLeft(name).dy;
    final rivalTop = tester.getTopLeft(rivalHeading).dy;
    expect(nameTop, greaterThan(38));

    await tester.dragFrom(tester.getCenter(header), const Offset(0, -110));
    await tester.pumpAndSettle();

    expect(tester.getTopLeft(name).dy, nameTop);
    expect(tester.getTopLeft(rivalHeading).dy, lessThan(rivalTop));
  }, skip: !ZokoPreview.enabled);

  testWidgets('Home flame opens the dedicated Daily Streak rewards page', (tester) async {
    tester.view.physicalSize = const Size(360, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(app(onOnline: () {}, onComputer: () {}));
    final flame = find.byKey(const ValueKey('home-open-daily-streak'));
    await tester.ensureVisible(flame);
    await tester.tap(flame);
    await tester.pumpAndSettle();
    expect(find.text('+10'), findsWidgets);
    expect(find.text('+40'), findsOneWidget);
    final play = find.widgetWithText(FilledButton, 'Play Daily Challenge');
    expect(tester.getBottomLeft(play).dy, lessThanOrEqualTo(720));

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(flame, findsOneWidget);
  });

  testWidgets('Home rotates confirmed human and computer champions', (tester) async {
    final finished = DateTime.now().toUtc().toIso8601String();
    for (final width in [390.0,1000.0]) {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width,900);
      await tester.pumpWidget(app(onComputer:(){},onOnline:(){},winners:[
        {'name':'Alice','bot':false,'finishedAt':finished},
        {'name':'Nova','bot':true,'finishedAt':finished},
      ]));
      await tester.pump();
      expect(find.text('Alice'), findsOneWidget);
      expect(find.textContaining('Just won'), findsOneWidget);
      await tester.pump(const Duration(seconds:5));
      await tester.pump(const Duration(milliseconds:300));
      expect(find.text('Nova'), findsOneWidget);
      expect(find.text('Nova · AI'), findsNothing);
      await tester.pumpWidget(const SizedBox());
    }
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  testWidgets('home exposes import and offline pass and play shortcuts', (
    WidgetTester tester,
  ) async {
    int imports = 0;
    int localGames = 0;
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      app(
        onOnline: () {},
        onComputer: () {},
        onImportGame: () => imports++,
        onLocalGame: () => localGames++,
      ),
    );
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.byKey(const ValueKey('import-game')));
    await tester.tap(find.byKey(const ValueKey('import-game')));
    await tester.ensureVisible(find.byKey(const ValueKey('pass-and-play')));
    await tester.tap(find.byKey(const ValueKey('pass-and-play')));

    expect(imports, 1);
    expect(localGames, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('home waits for a game selection before launching', (
    WidgetTester tester,
  ) async {
    int onlineLaunches = 0;
    int computerLaunches = 0;
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      app(
        onOnline: () => onlineLaunches++,
        onComputer: () => computerLaunches++,
      ),
    );
    await tester.pumpAndSettle();

    expect(onlineLaunches, 0);
    expect(computerLaunches, 0);
    expect(find.text('CHOOSE YOUR NEXT MOVE'), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('play-vs-ai')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey<String>('play-vs-ai')));
    await tester.pump();
    expect(onlineLaunches, 0);
    expect(computerLaunches, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('persona challenge card launches its selected rival', (
    WidgetTester tester,
  ) async {
    String? selectedPersona;
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      app(
        onOnline: () {},
        onComputer: () {},
        onAiPersonaSelected: (String name) => selectedPersona = name,
      ),
    );
    await tester.pumpAndSettle();

    final Finder nova = find.byKey(
      const ValueKey<String>('challenge-Nova the Tactician'),
    );
    await tester.ensureVisible(nova);
    await tester.tap(nova);

    expect(selectedPersona, 'Nova the Tactician');
    expect(tester.takeException(), isNull);
  });

  testWidgets('home renders without overflow at compact phone width', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(app(onOnline: () {}, onComputer: () {}));
    await tester.pumpAndSettle();

    expect(find.text('Play vs AI'), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('ai-persona-grid')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('persona-Nova the Tactician')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('persona-Sage the Strategist')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('persona-Onyx the Guardian')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('persona-Mira the Mentor')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('persona-image-Nova the Tactician')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('persona-image-Sage the Strategist')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('persona-image-Onyx the Guardian')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('persona-image-Mira the Mentor')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey<String>('play-computer')), findsNothing);
    expect(find.byKey(const ValueKey<String>('play-friends')), findsNothing);
    expect(find.text('Learn'), findsNWidgets(2));
    expect(tester.takeException(), isNull);
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Profile'), findsOneWidget);
    expect(find.bySemanticsLabel('ChessVerseAI'), findsOneWidget);
  });

  testWidgets('My Games is a dashboard card instead of an app-bar action', (
    WidgetTester tester,
  ) async {
    var opens = 0;
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      app(onOnline: () {}, onComputer: () {}, onSavedGames: () => opens++),
    );
    await tester.pumpAndSettle();

    expect(find.byType(AppBar), findsNothing);
    final myGames = find.byKey(const ValueKey<String>('my-games')).first;
    await tester.scrollUntilVisible(
      myGames,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(myGames);
    expect(opens, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('home uses the navigation rail on tablet and web widths', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(app(onOnline: () {}, onComputer: () {}));
    await tester.pumpAndSettle();

    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Play'), findsOneWidget);
    expect(find.text('Puzzles'), findsNWidgets(2));
    expect(find.text('Rankings'), findsOneWidget);
    expect(find.text('Play vs AI'), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('play-computer')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('home header always presents the live coin balance', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      app(onOnline: () {}, onComputer: () {}, coinBalance: 1250),
    );
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey<String>('global-coin-balance')),
      findsOneWidget,
    );
    expect(find.text('1,250'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('compact header puts coins below actions for long player names', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      app(
        onOnline: () {},
        onComputer: () {},
        playerName: 'Guest Player With A Very Long Display Name 649037',
        coinBalance: 500,
      ),
    );
    await tester.pumpAndSettle();

    final Finder coins = find.byKey(
      const ValueKey<String>('global-coin-balance'),
    );
    final Finder settings = find.byKey(
      const ValueKey<String>('home-settings-top'),
    );
    expect(coins, findsOneWidget);
    expect(settings, findsOneWidget);
    expect(
      tester.getTopLeft(coins).dy,
      greaterThan(tester.getTopLeft(settings).dy),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('home includes the current player in live presence', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      app(onOnline: () {}, onComputer: () {}, onlinePlayerCount: 1),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey<String>('home-hero-next')));
    await tester.pumpAndSettle();

    expect(find.textContaining('1 player online now (you)'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('tournament follows the four primary carousel actions', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      app(
        onOnline: () {},
        onComputer: () {},
        nextTournament: TournamentDto(
          id: 'hyd-1',
          name: 'Hyderabad Royal Cup',
          description: 'Weekly city cup',
          minutes: 10,
          players: 4,
          capacity: 128,
          status: 'OPEN',
          joined: false,
          entryCoins: 100,
          startsAt: DateTime.now().add(const Duration(days: 2, hours: 3)),
        ),
      ),
    );
    await tester.pump();

    final PageView carousel = tester.widget<PageView>(
      find.byKey(const ValueKey<String>('home-hero-carousel')),
    );
    expect(carousel.childrenDelegate.estimatedChildCount, 9);
    for (var index = 0; index < 4; index++) {
      await tester.tap(find.byKey(const ValueKey<String>('home-hero-next')));
      await tester.pumpAndSettle();
    }

    expect(find.text('World Chess Tournaments'), findsOneWidget);
    expect(
      find.textContaining('Next event: Hyderabad Royal Cup'),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('home-tournament-countdown')),
      findsOneWidget,
    );
  });

  for (final width in [390.0, 1440.0]) {
    testWidgets('home tournament card is in Telugu at ${width}px', (
      tester,
    ) async {
      await tester.runAsync(() => UiCopy.load('te'));
      addTearDown(() => UiCopy.load('en'));
      tester.view.physicalSize = Size(width, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        app(
          onOnline: () {},
          onComputer: () {},
          nextTournament: TournamentDto(
            id: 'tournament-fixture',
            name: 'Hyderabad Royal Cup',
            description: 'Weekly city cup',
            minutes: 10,
            players: 4,
            capacity: 128,
            status: 'OPEN',
            joined: false,
            entryCoins: 100,
            startsAt: DateTime.now().add(const Duration(days: 2, hours: 3)),
          ),
        ),
      );
      final carousel = tester.widget<PageView>(
        find.byKey(const ValueKey('home-hero-carousel')),
      );
      carousel.controller!.jumpToPage(4);
      await tester.pumpAndSettle();

      expect(find.text('ప్రపంచ చెస్ టోర్నమెంట్‌లు'), findsOneWidget);
      expect(
        find.text(
          'తదుపరి టోర్నమెంట్: Hyderabad Royal Cup • ప్రవేశ రుసుము 100 కాయిన్లు',
        ),
        findsOneWidget,
      );
      expect(find.textContaining('రోజులు'), findsOneWidget);
      expect(find.textContaining('లో ప్రారంభం'), findsOneWidget);
      expect(find.textContaining('STARTS IN'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }
}
