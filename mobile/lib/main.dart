import 'package:chessverse_ai/core/app_ui_localizations.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart' show kIsWeb, kDebugMode;
import 'package:flutter/foundation.dart' as foundation
    show defaultTargetPlatform, TargetPlatform, mapEquals, setEquals;
import 'package:flutter/material.dart';

import 'core/android_route_guard.dart';
import 'core/theme/app_colors.dart';
import 'core/theme/app_theme.dart';

import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:flutter_facebook_auth/flutter_facebook_auth.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import 'core/analytics/app_analytics.dart';
import 'core/academy_activity.dart';
import 'core/lazy_destination_stack.dart';
import 'features/analysis/domain/mistake_bank_sync.dart';
import 'features/analysis/data/personal_mistake_backup.dart';
import 'features/auth/data/guest_progress_merge.dart';
import 'features/academy/presentation/my_academy_screen.dart';
import 'core/ai_bot_preset_store.dart';
import 'core/ai_personas.dart';
import 'features/missions/data/daily_sprint.dart';
import 'features/missions/presentation/daily_sprint_card.dart';
import 'core/app_language.dart';
import 'core/cup_turn_voice.dart';
import 'core/coach_localizations.dart';
import 'core/coach_extra_localizations.dart';
import 'core/live_coach_localizations.dart';
import 'core/post_game_localizations.dart';
import 'core/game_feedback_localizations.dart';
import 'core/analysis_dashboard_localizations.dart';
import 'core/computer_game_store.dart';
import 'core/review_narrative_localizations.dart';
import 'core/ads/post_match_ad_service.dart';
import 'core/ads/rewarded_coin_service.dart';
import 'core/audio/chess_sound_service.dart';
import 'core/audio/cloud_narration_service.dart';
import 'core/audio/live_move_voice.dart';
import 'core/coach_persona.dart';
import 'features/coaches/coach_picker_screen.dart';
import 'core/auth/facebook_sdk_ready.dart';
import 'core/app_preferences.dart';
import 'core/adaptive_ai_level.dart';
import 'core/app_update_prompt.dart';
import 'core/web_launch_policy.dart';
import 'core/chess_piece_appearance.dart';
import 'core/config/app_config.dart';
import 'core/diagnostics/app_diagnostics.dart';
import 'core/local_game_archive.dart';
import 'core/notifications/daily_reminder_service.dart';
import 'core/notifications/notification_preview.dart';
import 'core/notifications/firebase_push_service.dart';
import 'core/store_review_service.dart';
import 'core/startup_system_ui.dart';
import 'core/startup_foreground.dart';
import 'core/widgets/chessverse_app_backdrop.dart';
import 'core/widgets/chessverse_glow_frame.dart';
import 'core/widgets/ai_language_picker.dart';
import 'core/widgets/desktop_app_sidebar.dart';
import 'core/widgets/network_status_layer.dart';
import 'core/widgets/live_voice_toggle.dart';
import 'core/widgets/wait_for_current_route.dart';
import 'core/widgets/coin_balance_badge.dart';
import 'core/desktop_navigation_bridge.dart';
import 'core/zoko_preview/zoko_preview.dart';
import 'core/zoko_preview/zoko_artwork.dart';
import 'core/zoko_preview/zoko_preview_viewport.dart';
import 'core/zoko_preview/zoko_game_layout.dart';
import 'features/auth/data/auth_api.dart';
import 'features/auth/data/auth_session_store.dart';
import 'features/auth/presentation/auth_screen.dart';
import 'features/auth/presentation/google_chat_gate.dart';
import 'features/engine/data/engine_api.dart';
import 'features/analysis/domain/ai_review_report.dart';
import 'features/analysis/data/game_analysis_api.dart';
import 'features/analysis/presentation/analysis_screen.dart';
import 'features/analysis/presentation/position_retry_reward_dialog.dart';
import 'features/analysis/presentation/adaptive_ai_review.dart';
import 'features/home/presentation/home_dashboard_screen.dart';
import 'features/daily_challenge/presentation/daily_challenge_screen.dart';
import 'features/daily_challenge/widgets/daily_puzzle_countdown.dart';
import 'features/daily_challenge/widgets/daily_puzzle_streak.dart';
import 'features/library/presentation/reference_screens.dart';
import 'features/onboarding/presentation/onboarding_screen.dart';
import 'features/online/data/online_match_api.dart';
import 'features/online/data/pgn_archive_service.dart';
import 'features/online/presentation/match_history_screen.dart';
import 'features/online/presentation/spectator_screen.dart';
import 'features/notifications/data/notification_api.dart';
import 'features/notifications/presentation/notification_center_screen.dart';
import 'features/leaderboard/presentation/leaderboard_screen.dart';
import 'features/profile/presentation/profile_screen.dart';
import 'features/profile/presentation/linked_accounts_screen.dart';
import 'features/missions/presentation/missions_screen.dart';
import 'features/shop/presentation/cosmetic_shop_screen.dart';
import 'features/shop/data/economy_rewards_api.dart';
import 'features/puzzles/domain/puzzle_catalog.dart';
import 'features/play/presentation/position_creator_screen.dart';
import 'features/analysis/domain/pgn_position_reconstructor.dart'
    show positionWhiteToMove;
import 'features/progress/data/cloud_progress_api.dart';
import 'features/settings/presentation/settings_screen.dart';
import 'features/social/presentation/social_hub_screen.dart';
import 'features/social/data/community_api.dart';
import 'features/social/presentation/tournament_detail_screen.dart';
import 'features/tutorial/presentation/learn_chess_screen.dart';
import 'features/tutorial/data/academy_progress_store.dart';

part 'main_parts/app_loading_and_theme.dart';
part 'main_parts/game_domain.dart';
part 'main_parts/game_screen.dart';
part 'main_parts/game_board_widgets.dart';
part 'main_parts/game_panels.dart';
part 'main_parts/online_matchmaking.dart';
part 'main_parts/game_support_widgets.dart';

List<SavedMoveReview> _savedReviewsFromCloud(CloudAnalysisJob job) => job.plies
    .map(
      (CloudAnalysisPly ply) => SavedMoveReview(
        ply: ply.ply,
        fenBefore: ply.fenBefore,
        playedMove: ply.playedMove,
        bestMove: ply.bestMove,
        classification: ply.classification,
        coachingTheme: ply.coachingTheme,
        centipawnLoss: ply.centipawnLoss,
        evaluationBeforeCp: ply.evaluationBeforeCp,
        evaluationAfterCp: ply.evaluationAfterCp,
        mateBefore: ply.mateBefore,
        mateAfter: ply.mateAfter,
        opponentThreat: ply.principalVariation.length > 1
            ? ply.principalVariation[1]
            : '',
        explanation: ply.classification == 'Best'
            ? 'This matched Stockfish’s strongest continuation.'
            : '${ply.bestMove} was stronger by ${ply.centipawnLoss} centipawns.',
        principalVariation: ply.principalVariation,
      ),
    )
    .toList(growable: false);

final Completer<void> _localArchiveReady = Completer<void>();

bool get _androidStartup => !kIsWeb &&
    foundation.defaultTargetPlatform == foundation.TargetPlatform.android;

Future<void> _configureSystemUiAfterFirstFrame() async {
  await StartupSystemUi.configure();
}

Future<void> _initializeAfterFirstFrame() async {
  // Give Flutter's first frames exclusive access to the UI/platform threads.
  // This is especially important on low-end Android devices where secure
  // storage, timezone setup and SDK platform channels can otherwise compete
  // with surface creation and inflate cold-start time.
  if (_androidStartup) {
    await WidgetsBinding.instance.waitUntilFirstFrameRasterized
        .timeout(const Duration(milliseconds: 650), onTimeout: () {});
  } else if (!ZokoPreview.enabled) {
    await Future<void>.delayed(const Duration(milliseconds: 650));
  }
  startAcademyMistakeSync();
  PersonalMistakeBackup.instance.start();
  final Future<void> archiveTask = () async {
    final watch = Stopwatch()..start();
    AppDiagnostics.log('archive_startup_begin');
    try {
      await LocalGameArchive.init().timeout(const Duration(seconds: 5));
      AppDiagnostics.log('archive_startup_ready', {
        'elapsedMs': watch.elapsedMilliseconds,
      });
    } on Object {
      AppDiagnostics.log('archive_startup_deferred', {
        'elapsedMs': watch.elapsedMilliseconds,
      });
      // A damaged keystore or slow platform channel must not hold the UI.
    } finally {
      if (!_localArchiveReady.isCompleted) _localArchiveReady.complete();
    }
  }();

  // Reduce platform-channel contention with archive loading on low-end phones.
  // This wait is bounded; the Flutter UI keeps rendering while it runs.
  await archiveTask;
  await Future<void>.delayed(const Duration(milliseconds: 250));
  final Iterable<Future<void>> backgroundTasks =
      <Future<void>>[
        archiveTask,
        FirebasePushService.instance.initialize(),
        if (!_androidStartup) AppAnalytics.initialize(),
        AppDiagnostics.initialize(),
        if (!_androidStartup) DailyReminderService.instance.initialize(),
      ].map((Future<void> task) async {
        try {
          await task.timeout(const Duration(seconds: 8));
        } on Object {
          // Every service already degrades gracefully; startup must do the same.
        }
      });
  await Future.wait<void>(backgroundTasks);
  if (_androidStartup) {
    // On Android Go, avoid starting timezone, alarms and analytics together
    // while Android recreates the surface after an app switch.
    for (final initialize in <Future<void> Function()>[
      DailyReminderService.instance.initialize,
      AppAnalytics.initialize,
    ]) {
      await waitForStableForeground();
      try {
        await initialize().timeout(const Duration(seconds: 8));
      } on Object catch (error, stack) {
        await AppDiagnostics.recordError(error, stack, reason: 'Deferred startup service');
      }
    }
    await waitForStableForeground();
  }
  try {
    await _restoreDailyReminder();
  } on Object catch (error, stack) {
    await AppDiagnostics.recordError(error, stack, reason: 'Reminder restore failed');
  }
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (ZokoPreview.enabled) await ZokoArtwork.decodeLogo();
  if (const bool.fromEnvironment('QA_FRAME_TIMINGS')) {
    // Release QA only. One line per engine batch, no player or game data.
    WidgetsBinding.instance.addTimingsCallback((batch) {
      final samples = batch.map((frame) =>
          '${frame.buildDuration.inMicroseconds},${frame.rasterDuration.inMicroseconds}');
      debugPrint('CV_FRAME_US ${samples.join(" ")}');
    });
  }
  if (kIsWeb && !ZokoPreview.enabled) {
    try {
      await ensureFacebookSdkReady().timeout(const Duration(seconds: 8));
      await FacebookAuth.instance.webAndDesktopInitialize(
        appId: AppConfig.facebookAppId,
        cookie: true,
        xfbml: true,
        version: 'v26.0',
      );
    } on Object {
      // Facebook can be unavailable because of tracking protection, an SDK
      // outage, or an inactive Meta app. It must never prevent ChessVerseAI
      // from starting; the login action reports its own recoverable error.
    }
  }
  AppConfig.validate();
  if (_androidStartup) {
    // Register for the application lifetime, before WidgetsApp's observer.
    WidgetsBinding.instance.addObserver(AndroidRouteGuard());
  }
  runApp(const ChessVerseApp());
  WidgetsBinding.instance.addPostFrameCallback((_) {
    unawaited(_configureSystemUiAfterFirstFrame());
    unawaited(_initializeAfterFirstFrame());
  });
}

class ChessVerseApp extends StatelessWidget {
  const ChessVerseApp({super.key});

  @override
  Widget build(BuildContext context) {
    return UiLanguageHost(
      builder: (context, locale) => MaterialApp(
        locale: locale,
        supportedLocales: AppLanguageController.supported
            .where((language) => language.code != 'system')
            .map((language) => Locale(language.code)),
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        title: 'ChessVerseAI',
        debugShowCheckedModeBanner: false,
        theme: ChessVerseTheme.dark(),
        builder: (BuildContext context, Widget? child) {
          final content = child ?? const SizedBox.shrink();
          return NetworkStatusLayer(
            child: ChessVerseAppBackdrop(
              child: ZokoPreview.enabled
                  ? ZokoPreviewViewport(child: content)
                  : content,
            ),
          );
        },
        home: const SplashGate(),
      ),
    );
  }
}

const List<NavigationDestination> _primaryNavigationDestinations =
    <NavigationDestination>[
      NavigationDestination(icon: Icon(Icons.home_rounded), label: 'Home'),
      NavigationDestination(
        icon: Icon(Icons.sports_esports_rounded),
        label: 'Play',
      ),
      NavigationDestination(
        icon: Icon(Icons.extension_rounded),
        label: 'Puzzles',
      ),
      NavigationDestination(icon: Icon(Icons.school_rounded), label: 'Learn'),
      NavigationDestination(icon: Icon(Icons.person_rounded), label: 'Profile'),
      NavigationDestination(
        icon: Icon(Icons.emoji_events_rounded),
        label: 'Tournaments',
      ),
    ];

class _GlassBottomNavigation extends StatelessWidget {
  const _GlassBottomNavigation({
    required this.selectedIndex,
    required this.onDestinationSelected,
  });

  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      minimum: const EdgeInsets.fromLTRB(18, 0, 18, 8),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: 22, sigmaY: 22),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: const Color(0xC90A2233),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: const Color(0x4262E1D0)),
              boxShadow: const <BoxShadow>[
                BoxShadow(
                  color: Color(0x52000000),
                  blurRadius: 24,
                  offset: Offset(0, 8),
                ),
                BoxShadow(
                  color: Color(0x241E9BFF),
                  blurRadius: 18,
                  spreadRadius: -4,
                ),
              ],
            ),
            child: SizedBox(
              height: 64,
              child: Row(
                children: List<Widget>.generate(
                  _primaryNavigationDestinations.length,
                  (int index) {
                    final NavigationDestination destination =
                        _primaryNavigationDestinations[index];
                    final bool selected = index == selectedIndex;
                    return Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 2,
                          vertical: 5,
                        ),
                        child: Semantics(
                          selected: selected,
                          button: true,
                          label: uiText(context, destination.label),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(18),
                            onTap: () => onDestinationSelected(index),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 240),
                              curve: Curves.easeOutCubic,
                              decoration: BoxDecoration(
                                color: selected
                                    ? const Color(0x522C9DCF)
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(18),
                                boxShadow: selected
                                    ? const <BoxShadow>[
                                        BoxShadow(
                                          color: Color(0x3828A9DF),
                                          blurRadius: 12,
                                          spreadRadius: -3,
                                        ),
                                      ]
                                    : null,
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: <Widget>[
                                  IconTheme(
                                    data: IconThemeData(
                                      color: selected
                                          ? const Color(0xFFF7F1E5)
                                          : const Color(0xFFC3D1DC),
                                      size: selected ? 23 : 22,
                                    ),
                                    child: destination.icon,
                                  ),
                                  const SizedBox(height: 1),
                                  FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: UiText(
                                      destination.label,
                                      maxLines: 1,
                                      style: TextStyle(
                                        color: selected
                                            ? const Color(0xFFF7F1E5)
                                            : const Color(0xFFC3D1DC),
                                        fontSize: 10.5,
                                        fontWeight: selected
                                            ? FontWeight.w800
                                            : FontWeight.w500,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class SplashGate extends StatefulWidget {
  const SplashGate({super.key});

  @override
  State<SplashGate> createState() => _SplashGateState();
}

class _SplashGateState extends State<SplashGate> {
  final AppUpdatePrompt _appUpdatePrompt = AppUpdatePrompt();
  bool _updatePromptScheduled = false;
  Timer? _updatePromptTimer;
  static const AuthApi _authApi = AuthApi();
  static const AuthSessionStore _sessionStore = AuthSessionStore();
  static const CloudProgressApi _cloudProgressApi = CloudProgressApi();
  static const GameAnalysisApi _gameAnalysisApi = GameAnalysisApi();
  Timer? _timer;
  late final bool _forceFreshWebLogin;
  Timer? _presenceTimer;
  Timer? _notificationTimer;
  Object? _activeInboxPoll;
  String? _notificationPollingToken;
  Timer? _sessionValidationTimer;
  bool _sessionValidationInFlight = false;
  final Set<String> _seenNotificationIds = <String>{};
  bool _openingNotificationMatch = false;
  bool _splashArtworkLoadingStarted = false;
  bool _splashArtworkReady = false;
  // The browser owns the first splash while Flutter downloads. Starting the
  // web app on another Flutter splash caused: loader -> splash -> loader.
  // Native platforms do not have that HTML hand-off, so they keep the normal
  // branded splash first.
  _RootStage _stage = kIsWeb ? _RootStage.loading : _RootStage.splash;
  String _playerName = 'Guest Player';
  String? _username;
  String? _email;
  String? _photoUrl;
  bool _isGuest = true;
  bool _cloudSyncInFlight = false;
  bool _cloudSyncQueued = false;
  bool _badgeRewardInFlight = false;
  bool _badgeRewardQueued = false;
  int? _onlinePlayerCount;
  int? _coinBalance;
  TournamentDto? _nextTournament;
  List<Map<String, dynamic>> _practiceWinners = const [];
  int _primaryDestination = 0;
  int _communitySection = 0;
  bool _zokoPiecesQueued = false;
  int _tournamentMenuVisit = 0;

  @override
  void initState() {
    super.initState();
    DesktopNavigationBridge.request.addListener(_handleDesktopNavigation);
    if (ZokoPreview.enabled) {
      DesktopNavigationBridge.walletRevision.addListener(_reloadPortalWallet);
    }
    GoogleChatGate.onAuthenticated = _acceptChatGoogleLogin;
    LocalGameArchive.activityRevision.addListener(_handleBadgeProgress);
    _forceFreshWebLogin = consumeFreshWebLaunch();
    // Email links select the invitation inbox; joining still requires explicit
    // acceptance by the verified owner of the invited address on the server.
    if (kIsWeb && !ZokoPreview.enabled &&
        Uri.base.queryParameters.containsKey('clubInvite')) {
      _primaryDestination = 5;
      _communitySection = 1;
    }
    DailyReminderService.instance.actionOpenRequests.addListener(
      _openNotificationAction,
    );
    if (kIsWeb) {
      unawaited(_restoreSession(forceFreshLogin: _forceFreshWebLogin));
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (ZokoPreview.enabled && !_splashArtworkLoadingStarted) {
      _splashArtworkLoadingStarted = true;
      unawaited(ZokoArtwork.prepareLaunch(context));
    }
    if (kIsWeb) return;
    if (_splashArtworkLoadingStarted) return;
    _splashArtworkLoadingStarted = true;
    if (_androidStartup) {
      // Restore as soon as the archive is ready. The timer only controls
      // the slow-launch indicator and cannot overwrite a completed login.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          unawaited(_restoreSession(forceFreshLogin: _forceFreshWebLogin));
        }
      });
      _timer = Timer(const Duration(milliseconds: 900), () {
        if (mounted && _stage == _RootStage.splash) {
          setState(() => _stage = _RootStage.loading);
        }
      });
      return;
    }
    final Size viewport = MediaQuery.sizeOf(context);
    // Match BrandedSplash exactly: every landscape surface preloads the wide
    // artwork, including phones rotated before or during app startup.
    final bool useWideArtwork =
        viewport.width > viewport.height ||
        (viewport.shortestSide >= 600 && viewport.width >= 720);
    final String artwork = useWideArtwork
        ? 'assets/branding/chessverse_king_dual_splash.jpg'
        : 'assets/branding/splash_screen_mobile_v2.jpg';
    // The splash duration must not depend on image decoding speed. Render the
    // lightweight fallback immediately and upgrade to artwork when ready.
    _timer = Timer(const Duration(milliseconds: 900), () {
      if (mounted) {
        setState(() => _stage = _RootStage.loading);
        unawaited(_restoreSession(forceFreshLogin: _forceFreshWebLogin));
      }
    });
    unawaited(_preloadSplashArtwork(artwork));
  }

  Future<void> _preloadSplashArtwork(String artwork) async {
    try {
      await precacheImage(AssetImage(artwork), context);
    } catch (_) {
      // Continue with the code-rendered branding if an image decoder fails.
    }
    if (!mounted) return;
    setState(() => _splashArtworkReady = true);
  }

  Future<void> _restoreSession({required bool forceFreshLogin}) async {
    try {
      await _restoreSessionInternal(forceFreshLogin: forceFreshLogin);
    } on Object catch (error, stack) {
      // Storage or profile restoration can fail after the initial read too.
      // Never leave the first screen waiting on an uncaught background task.
      unawaited(AppDiagnostics.recordError(
        error, stack, reason: 'Session restoration failed',
      ));
      if (mounted) setState(() => _stage = _RootStage.onboarding);
    }
  }

  Future<void> _restoreSessionInternal({required bool forceFreshLogin}) async {
    final startupWatch = Stopwatch()..start();
    void milestone(String phase) {
      AppDiagnostics.log('session_startup_phase', {
        'phase': phase,
        'elapsedMs': startupWatch.elapsedMilliseconds,
      });
      if (kDebugMode) {
        debugPrint(
          'session_startup_phase $phase ${startupWatch.elapsedMilliseconds}ms',
        );
      }
    }

    // Start independent reads together but never activate an identity or
    // expose login until archive hydration has finished or timed out.
    StoredAuthSession? androidSession;
    Future<void> readAndroidSession() async {
      milestone('session_read');
      androidSession = await _sessionStore.readForStartup()
          .timeout(const Duration(seconds: 6));
      milestone('session_read_done');
    }

    milestone('archive_wait');
    // LocalGameArchive starts after the first frame. Bound the wait so a slow
    // device/keystore can never leave the app permanently on its loader.
    try {
      await Future.wait<void>([
        _localArchiveReady.future.timeout(
          const Duration(seconds: 6),
          onTimeout: () {},
        ),
        if (_androidStartup && !forceFreshLogin) readAndroidSession(),
      ]);
    } on TimeoutException {
      if (mounted) setState(() => _stage = _RootStage.onboarding);
      return;
    }
    if (forceFreshLogin) {
      try {
        await _sessionStore.clear().timeout(const Duration(seconds: 6));
      } on Object {
        // Continue to authentication even if browser storage cannot be cleared.
      }
      if (mounted) {
        setState(() => _stage = _RootStage.onboarding);
      }
      return;
    }

    StoredAuthSession? session;
    try {
      if (_androidStartup) {
        session = androidSession;
      } else {
        milestone('session_read');
        session = await _sessionStore.read(allowRefresh: true)
            .timeout(const Duration(seconds: 6));
      }
    } on TimeoutException {
      // A slow read does not establish that the saved session is invalid.
      if (mounted) setState(() => _stage = _RootStage.onboarding);
      return;
    } on Object {
      // Browser privacy modes and damaged secure-storage state can reject the
      // read. Treat that exactly like a signed-out launch instead of leaving
      // the loading screen visible forever.
      try {
        await _sessionStore.clear().timeout(const Duration(seconds: 6));
      } on Object {
        // A failed cleanup is harmless; AuthScreen can still start.
      }
      if (mounted) setState(() => _stage = _RootStage.onboarding);
      return;
    }
    if (session == null) {
      milestone('onboarding_ready');
      if (mounted) setState(() => _stage = _RootStage.onboarding);
      return;
    }

    StoredAuthSession restoredSession = session;
    if (restoredSession.needsRefreshAt(DateTime.now()) &&
        restoredSession.refreshToken != null &&
        restoredSession.refreshToken!.isNotEmpty) {
      try {
        milestone('token_refresh');
        final Map<String, dynamic> rotated = await _authApi.refresh(
          restoredSession.refreshToken!,
        );
        final DateTime? rotatedExpiry = DateTime.tryParse(
          rotated['expiresAt'] as String? ?? '',
        );
        final String rotatedToken = rotated['token'] as String? ?? '';
        if (rotatedToken.isNotEmpty && rotatedExpiry != null) {
          restoredSession = StoredAuthSession(
            token: rotatedToken,
            expiresAt: rotatedExpiry,
            displayName: restoredSession.displayName,
            username: restoredSession.username,
            email: restoredSession.email,
            photoUrl: restoredSession.photoUrl,
            isGuest: restoredSession.isGuest,
            refreshToken: rotated['refreshToken'] as String?,
            refreshExpiresAt: DateTime.tryParse(
              rotated['refreshExpiresAt'] as String? ?? '',
            ),
            sessionId: rotated['sessionId'] as String?,
          );
          await _sessionStore.write(restoredSession).timeout(const Duration(seconds: 6));
        }
      } on AuthApiException catch (error) {
        if (error.statusCode == 401 || error.statusCode == 403) {
          await _sessionStore.clear().timeout(const Duration(seconds: 6));
          if (mounted) setState(() => _stage = _RootStage.onboarding);
          return;
        }
      }
    }
    String playerName = restoredSession.displayName;
    String? username = restoredSession.username;
    String? email = restoredSession.email;
    String? photoUrl = restoredSession.photoUrl;
    bool isGuest = restoredSession.isGuest;
    try {
      milestone('profile_fetch');
      final Map<String, dynamic> player = await _authApi.currentPlayer(
        restoredSession.token,
      ).timeout(const Duration(milliseconds: 1200));
      playerName =
          _profileValue(player['displayName']) ??
          _profileValue(player['username']) ??
          playerName;
      username = _profileValue(player['username']) ?? username;
      email = _profileValue(player['email']) ?? email;
      photoUrl = _profileValue(player['photoUrl']) ?? photoUrl;
      isGuest = player['guest'] as bool? ?? isGuest;
    } on TimeoutException {
      // Keep a valid local session when the profile service is slow.
    } on AuthApiException catch (error) {
      if (error.statusCode == 401 || error.statusCode == 403) {
        await _sessionStore.clear().timeout(const Duration(seconds: 6));
        if (mounted) setState(() => _stage = _RootStage.onboarding);
        return;
      }
      // A valid unexpired local session keeps the user signed in while the
      // network is temporarily unavailable.
    }
    try {
      milestone('cosmetics_fetch');
      await syncCosmeticLoadoutForSession(restoredSession.token).timeout(const Duration(milliseconds: 1200));
    } on Object {
      // The sync resets pieces to normal before the network request. Never
      // retain another account's premium selection while offline.
    }
    if (!mounted) return;
    milestone('local_progress_restore');
    final restoredIdentity = await _sessionStore
        .progressIdentity(restoredSession)
        .timeout(const Duration(seconds: 6));
    await GuestProgressMerge.restore(restoredIdentity);
    await LocalGameArchive.activateIdentity(restoredIdentity);
    if (!mounted) return;
    _enableCloudSync(restoredSession.token);
    milestone('home_ready');
    setState(() {
      _playerName = playerName;
      _username = username;
      _email = email;
      _photoUrl = photoUrl;
      _isGuest = isGuest;
      _stage = _RootStage.home;
    });
    final bool openedNotification = _openNotificationAction();
    // Do not make active-match recovery wait for profile/progress sync. A
    // killed mobile process has a short server grace window and must reopen
    // its authoritative match as soon as the authenticated home route exists.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!openedNotification) {
        unawaited(_restoreActiveOnlineMatch(restoredSession.token));
      }
      unawaited(_claimUnlockedBadgeRewards());
    });
    unawaited(_syncCloudProgress(restoredSession.token));
    unawaited(_resumeCloudAnalysisJobs(restoredSession.token));
    _startOnlinePresence(restoredSession.token);
    unawaited(_refreshCoinBalance(restoredSession.token));
    _startSessionNotifications(restoredSession.token);
    _startSessionValidation(restoredSession.token);
  }

  Future<void> _resumeCloudAnalysisJobs(String token) async {
    final List<SavedGameRecord> pending = LocalGameArchive.games
        .where(
          (SavedGameRecord game) =>
              game.cloudAnalysisJobId != null &&
              game.cloudAnalysisStatus != 'COMPLETED',
        )
        .toList(growable: false);
    for (final SavedGameRecord game in pending) {
      final String jobId = game.cloudAnalysisJobId!;
      try {
        CloudAnalysisJob job = await _gameAnalysisApi.results(token, jobId);
        for (
          int attempt = 0;
          attempt < 600 &&
              (job.status == 'QUEUED' || job.status == 'ANALYZING');
          attempt++
        ) {
          await Future<void>.delayed(const Duration(seconds: 2));
          job = await _gameAnalysisApi.results(token, jobId);
        }
        LocalGameArchive.updateCloudAnalysisForGame(
          playedAt: game.playedAt,
          jobId: job.id,
          status: job.status,
          openingEco: job.openingEco,
          openingName: job.openingName,
          bookPlies: job.bookPlies,
          firstDeviationPly: job.firstDeviationPly,
          reviews: job.status == 'COMPLETED'
              ? _savedReviewsFromCloud(job)
              : null,
        );
      } on GameAnalysisApiException catch (error, stackTrace) {
        unawaited(
          AppDiagnostics.recordError(
            error,
            stackTrace,
            reason: 'resume cloud game analysis',
          ),
        );
      }
    }
  }

  void _startSessionValidation(String token) {
    _sessionValidationTimer?.cancel();
    _sessionValidationTimer = Timer.periodic(
      const Duration(seconds: 45),
      (_) => unawaited(_validateActiveSession(token)),
    );
  }

  Future<void> _validateActiveSession(String token) async {
    if (_sessionValidationInFlight || _stage != _RootStage.home) return;
    _sessionValidationInFlight = true;
    try {
      final current = await _sessionStore.read();
      if (current == null || current.token != token) return;
      await _authApi.currentPlayer(token);
    } on AuthApiException catch (error) {
      if (error.statusCode != 401 && error.statusCode != 403) return;
      // A login/upgrade can complete while this request is in flight. Never
      // let a rejected old token erase the newly authenticated session.
      StoredAuthSession? current;
      try {
        current = await _sessionStore.read().timeout(const Duration(seconds: 6));
      } on Object {
        // Do not clear a session whose identity could not be checked.
        return;
      }
      if (current == null || current.token != token) return;
      _sessionValidationTimer?.cancel();
      _presenceTimer?.cancel();
      _stopNotificationPolling();
      try {
        await _sessionStore.clearSession().timeout(const Duration(seconds: 6));
      } on Object {
        // The server rejected this token. Leave the signed-in UI even if
        // secure storage is temporarily unavailable.
        AppDiagnostics.log('session_cleanup_deferred');
      }
      if (!mounted) return;
      setState(() => _stage = _RootStage.onboarding);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          const SnackBar(
            content: UiText('Your session has expired. Please sign in again.'),
          ),
        );
      });
    } on Object catch (error, stack) {
      unawaited(AppDiagnostics.recordError(
        error, stack, reason: 'Session validation failed',
      ));
    } finally {
      _sessionValidationInFlight = false;
    }
  }

  void _startOnlinePresence(String token) {
    _presenceTimer?.cancel();
    unawaited(_refreshOnlinePresence(token));
    unawaited(_refreshNextTournament(token));
    unawaited(_refreshPracticeWinners(token));
    _presenceTimer = Timer.periodic(const Duration(seconds: 20), (timer) {
      unawaited(_refreshOnlinePresence(token));
      if (timer.tick % 3 == 0 && _primaryDestination == 0) {
        unawaited(_refreshPracticeWinners(token));
      }
    });
  }

  Future<void> _refreshPracticeWinners(String token) async {
    try {
      final winners = await const CommunityApi().recentPracticeWinners(token);
      if (mounted) setState(() => _practiceWinners = winners);
    } catch (_) {
      // The rest of Home works when the results feed is unavailable.
    }
  }

  Future<void> _refreshNextTournament(String token) async {
    try {
      final CommunityDto community = await const CommunityApi().load(token);
      final List<TournamentDto> current =
          community.tournaments
              .where(
                (event) =>
                    (!ZokoPreview.enabled || event.clubId == null) &&
                    (event.status == 'OPEN' || event.status == 'ACTIVE'),
              )
              .toList()
            ..sort((a, b) {
              if (a.status == 'ACTIVE' && b.status != 'ACTIVE') return -1;
              if (b.status == 'ACTIVE' && a.status != 'ACTIVE') return 1;
              final DateTime aStart = a.startsAt ?? DateTime(2999);
              final DateTime bStart = b.startsAt ?? DateTime(2999);
              return aStart.compareTo(bStart);
            });
      if (mounted) {
        setState(
          () => _nextTournament = current.isEmpty ? null : current.first,
        );
      }
    } on Object {
      // The home remains usable offline; Community refresh retries on entry.
    }
  }

  Future<void> _refreshOnlinePresence(String token) async {
    try {
      final int count = await const OnlineMatchApi().onlinePlayerCount(token);
      if (mounted) setState(() => _onlinePlayerCount = count);
    } on OnlineMatchException {
      if (mounted) setState(() => _onlinePlayerCount = null);
    }
  }

  Future<void> _reloadPortalWallet() async {
    try {
      final session = await _sessionStore.read();
      if (session != null && mounted && _stage == _RootStage.home) {
        await _refreshCoinBalance(session.token);
      }
    } catch (_) {
      // A session read failure must not retry the tournament transaction.
    }
  }

  Future<void> _refreshCoinBalance(String token) async {
    try {
      final EconomyRewardStatus status = await const EconomyRewardsApi().status(
        token,
      );
      if (mounted) setState(() => _coinBalance = status.coins);
    } on Object {
      // Balance stays hidden while offline; the backend remains authoritative.
    }
  }

  void _handleBadgeProgress() {
    if (!mounted || _stage != _RootStage.home) return;
    unawaited(_claimUnlockedBadgeRewards());
  }

  Future<void> _claimUnlockedBadgeRewards() async {
    if (_badgeRewardInFlight) {
      _badgeRewardQueued = true;
      return;
    }
    final StoredAuthSession? session = await _sessionStore.read();
    if (session == null || !mounted) return;
    _badgeRewardInFlight = true;
    try {
      final unlocked = LocalGameArchive.rewards().badges
          .where((badge) => badge.unlocked)
          .toList(growable: false);
      for (final RewardBadge badge in unlocked) {
        final BadgeRewardResult result = await const EconomyRewardsApi()
            .claimBadge(session.token, badge.code);
        if (!mounted) return;
        if (!result.granted) continue;
        setState(() => _coinBalance = result.balance);
        await _showBadgeCelebration(badge, result.coinsGranted);
        if (!mounted) return;
      }
    } on Object {
      // Offline progress remains available. The idempotent server claim is
      // retried after the next activity or cloud-sync event.
    } finally {
      _badgeRewardInFlight = false;
      if (_badgeRewardQueued) {
        _badgeRewardQueued = false;
        unawaited(_claimUnlockedBadgeRewards());
      }
    }
  }

  Future<void> _showBadgeCelebration(RewardBadge badge, int coins) async {
    // Rewards are credited immediately, but their dialog belongs to the home
    // route. Covering a finishing game cancels its route-scoped victory voice.
    // Also avoid interrupting a move, a lesson, or another open screen.
    final ready = await waitForCurrentRoute(context,
        isValid: () => mounted && _stage == _RootStage.home);
    if (!mounted || !ready || _stage != _RootStage.home) return;
    return showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Badge achieved',
      barrierColor: Colors.black87,
      transitionDuration: const Duration(milliseconds: 450),
      transitionBuilder: (context, animation, secondaryAnimation, child) =>
          FadeTransition(
            opacity: animation,
            child: ScaleTransition(
              scale: CurvedAnimation(
                parent: animation,
                curve: Curves.elasticOut,
              ),
              child: child,
            ),
          ),
      pageBuilder: (context, animation, secondaryAnimation) => Center(
        child: Material(
          color: Colors.transparent,
          child: Container(
            key: ValueKey<String>('badge-unlocked-${badge.code}'),
            width: math.min(MediaQuery.sizeOf(context).width - 32, 390),
            padding: const EdgeInsets.fromLTRB(24, 28, 24, 22),
            decoration: BoxDecoration(
              color: const Color(0xFF071827),
              borderRadius: BorderRadius.circular(28),
              border: Border.all(color: const Color(0xFFF2C14E), width: 2),
              boxShadow: const <BoxShadow>[
                BoxShadow(color: Color(0x8062E4D1), blurRadius: 30),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                const Text('✨  🎉  ✨', style: TextStyle(fontSize: 28)),
                const SizedBox(height: 12),
                Text(badge.icon, style: const TextStyle(fontSize: 68)),
                const SizedBox(height: 10),
                const UiText(
                  'BADGE ACHIEVED!',
                  style: TextStyle(
                    color: Color(0xFFF2C14E),
                    fontSize: 14,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1.8,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  badge.title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 27,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  badge.description,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Color(0xFFB8C7D1)),
                ),
                const SizedBox(height: 18),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 11,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0x332FD9C4),
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: UiText(
                    '+{0} COINS ADDED TO YOUR ACCOUNT',
                    values: [coins],
                    style: const TextStyle(
                      color: Color(0xFF62E4D1),
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const UiActionText('AWESOME!'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _openRewardsCenter(BuildContext context) async {
    final StoredAuthSession? session = await const AuthSessionStore().read();
    if (!context.mounted || session == null) return;
    await _push(
      context,
      CosmeticShopScreen(
        token: session.token,
        onDestinationSelected: (int index) =>
            _closeSettingsAndSelect(context, index),
        onMyGames: () {
          Navigator.of(context).pop();
          if (!mounted) return;
          unawaited(
            _push(
              context,
              MatchHistoryScreen(
                onDestinationSelected: (index) =>
                    _closeSettingsAndSelect(context, index),
                onResume: (draft) =>
                    _openGame(context, GameMode.computer, resumeDraft: draft),
                onPlayAgain: () =>
                    _chooseSideAndOpen(context, GameMode.computer),
              ),
            ),
          );
        },
      ),
    );
    await _refreshCoinBalance(session.token);
  }

  void _startSessionNotifications(String token) {
    _stopNotificationPolling();
    _notificationPollingToken = token;
    unawaited(FirebasePushService.instance.configureForSession(token));
    unawaited(_pollNotifications(token, initial: true));
    _notificationTimer = Timer.periodic(
      const Duration(seconds: 4),
      (_) => unawaited(_pollNotifications(token)),
    );
  }

  Future<void> _pollNotifications(String token, {bool initial = false}) async {
    if (!mounted ||
        _stage != _RootStage.home ||
        _activeInboxPoll != null ||
        token != _notificationPollingToken) {
      return;
    }
    final poll = _activeInboxPoll = Object();
    try {
      final NotificationInboxDto inbox = await const NotificationApi().load(
        token,
      );
      if (!mounted || _activeInboxPoll != poll) return;
      final List<PlayerNotificationDto> fresh = inbox.notifications
          .where(
            (value) => !value.read && !_seenNotificationIds.contains(value.id),
          )
          .toList();
      _seenNotificationIds.addAll(inbox.notifications.map((value) => value.id));
      if (initial) return;
      for (final PlayerNotificationDto value in fresh.take(3)) {
        if (!mounted || _activeInboxPoll != poll) return;
        await DailyReminderService.instance.showRealtime(
          value.id.hashCode & 0x7fffffff,
          value.title,
          notificationMessagePreview(value.body),
          actionType: value.actionType,
          actionId: value.actionId,
        );
      }
    } on NotificationException {
      // The persistent inbox will catch up after connectivity is restored.
    } on Object catch (error, stack) {
      await AppDiagnostics.recordError(error, stack, reason: 'Inbox refresh failed');
    } finally {
      if (_activeInboxPoll == poll) _activeInboxPoll = null;
    }
  }

  void _stopNotificationPolling() {
    _notificationTimer?.cancel();
    _notificationTimer = null;
    _notificationPollingToken = null;
    _activeInboxPoll = null;
    NotificationBadgeState.unread.value = 0;
  }

  Future<void> _openAcceptedChallenge(String token, String matchId) async {
    if (_openingNotificationMatch ||
        !mounted ||
        _stage != _RootStage.home) {
      return;
    }
    _openingNotificationMatch = true;
    try {
      final OnlineMatchDto match = await const OnlineMatchApi().getMatch(
        token,
        matchId,
      );
      if (!mounted) return;
      if (!match.isActive) {
        _showNotificationMessage('This match is no longer active.');
        return;
      }
      await _openGame(
        context,
        GameMode.online,
        initialOnlineMatch: match,
        initialAuthToken: token,
      );
    } on OnlineMatchException {
      _showNotificationMessage('Unable to open your board. Please try again.');
    } finally {
      _openingNotificationMatch = false;
    }
  }

  Future<void> _restoreActiveOnlineMatch(String token) async {
    try {
      final OnlineMatchDto match = await const OnlineMatchApi().reconnect(
        token,
      );
      if (!mounted ||
          _stage != _RootStage.home ||
          _openingNotificationMatch ||
          ModalRoute.of(context)?.isCurrent == false ||
          !match.isActive) {
        return;
      }
      await _openGame(
        context,
        GameMode.online,
        initialOnlineMatch: match,
        initialAuthToken: token,
      );
    } on OnlineMatchException {
      // No active match (or temporary connectivity loss) is a normal startup
      // state. The home screen remains usable and manual reconnect still works.
    }
  }

  String? _profileValue(Object? value) {
    if (value is! String || value.trim().isEmpty) return null;
    return value.trim();
  }

  @override
  void dispose() {
    _updatePromptTimer?.cancel();
    DesktopNavigationBridge.request.removeListener(_handleDesktopNavigation);
    if (ZokoPreview.enabled) {
      DesktopNavigationBridge.walletRevision.removeListener(_reloadPortalWallet);
    }
    GoogleChatGate.onAuthenticated = null;
    LocalGameArchive.activityRevision.removeListener(_handleBadgeProgress);
    DailyReminderService.instance.actionOpenRequests.removeListener(
      _openNotificationAction,
    );
    _timer?.cancel();
    _presenceTimer?.cancel();
    _stopNotificationPolling();
    _sessionValidationTimer?.cancel();
    super.dispose();
  }

  void _handleDesktopNavigation() {
    final int? destination = DesktopNavigationBridge.request.value;
    if (destination == null || !mounted || _stage != _RootStage.home) return;
    DesktopNavigationBridge.request.value = null;
    if (destination == 8) {
      _selectPrimaryDestination(5);
      return;
    }
    if (destination >= 0 && destination <= 5) {
      if (destination == 5) {
        setState(() {
          _communitySection = 0;
          _primaryDestination = 5;
          _tournamentMenuVisit++;
        });
        return;
      }
      setState(() => _primaryDestination = destination);
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (destination == 6) {
        unawaited(
          _push(
            context,
            MatchHistoryScreen(
              onDestinationSelected: (index) =>
                  _closeSettingsAndSelect(context, index),
              onResume: (draft) =>
                  _openGame(context, GameMode.computer, resumeDraft: draft),
              onPlayAgain: () => _chooseSideAndOpen(context, GameMode.computer),
            ),
          ),
        );
      } else if (destination == 7) {
        unawaited(_openRewardsCenter(context));
      }
    });
  }

  bool _openNotificationAction() {
    if (!mounted || _stage != _RootStage.home) return false;
    final NotificationOpenRequest? request = DailyReminderService.instance
        .takePendingActionOpen();
    if (request == null) return false;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_routeNotificationAction(request));
    });
    WidgetsBinding.instance.ensureVisualUpdate();
    return true;
  }

  Future<void> _routeNotificationAction(NotificationOpenRequest request) async {
    if (!mounted || _stage != _RootStage.home) return;
    final destination = request.destination;
    if (destination == NotificationDestination.inbox) {
      await _openNotificationCenter(context);
      return;
    }
    if (destination == NotificationDestination.dailyChallenge) {
      _showDailyChallenge(context);
      return;
    }
    if (destination == NotificationDestination.match) {
      final StoredAuthSession? session = await const AuthSessionStore().read();
      if (!mounted) return;
      if (session != null && request.actionId != null) {
        await _openAcceptedChallenge(session.token, request.actionId!);
      } else {
        _showNotificationMessage('Unable to open your board. Please try again.');
      }
      return;
    }
    if (destination == NotificationDestination.analysis) {
      final id = request.actionId;
      final game = id == null
          ? null
          : LocalGameArchive.games.where(
              (game) => game.onlineMatchId == id ||
                  game.playedAt.toUtc().toIso8601String() == id,
            ).firstOrNull;
      if (game != null) {
        await showAdaptiveAiReview(
          context,
          report: AiReviewReport.fromMoves(
            game.moves,
            newestFirst: false,
            result: game.result,
            knownReviews: game.moveReviews,
            knownOpeningName: game.openingName,
            playerSide: game.playerSide,
            reviewScope: game.reviewScope,
            initialFen: game.initialFen,
          ),
          openingEco: game.openingEco,
        );
        return;
      }
      await _push(
        context,
        AnalysisScreen(onSetUpBoard: () => _openPositionCreator(context)),
      );
      return;
    }
    if (destination == NotificationDestination.dailyStreak) {
      _showDailyStreak(context);
      return;
    }
    if (destination == NotificationDestination.play) {
      Navigator.of(context).popUntil((route) => route.isFirst);
      _selectPrimaryDestination(1);
      return;
    }
    final int? section = request.communitySection;
    if (section == null) {
      _showNotificationMessage('This notification has no page to open.');
      return;
    }
    final session = await const AuthSessionStore().read();
    if (!mounted) return;
    if (session == null) {
      _showNotificationMessage('Sign in to view notifications.');
      return;
    }
    final String? targetId = request.actionId;
    if (section == 2 && targetId != null) {
      await _push(
        context,
        TournamentDetailScreen(
          id: targetId,
          token: session.token,
          api: const CommunityApi(),
          onOpenMatch: (match) => _openGame(
            context,
            GameMode.online,
            initialOnlineMatch: match,
            initialAuthToken: session.token,
          ),
        ),
      );
      return;
    }
    await _push(
      context,
      SocialHubScreen(
        initialSection: section,
        initialNotification: request,
        onNotificationAction: _handleNotificationAction,
        onOpenMatch: (match) => _openGame(
          context,
          GameMode.online,
          initialOnlineMatch: match,
          initialAuthToken: session.token,
        ),
      ),
    );
  }

  void _showNotificationMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(content: UiText(message)),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (ZokoPreview.enabled && !_zokoPiecesQueued && _stage == _RootStage.home) {
      _zokoPiecesQueued = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        unawaited(ZokoArtwork.preparePages(context));
        for (final white in [true, false]) {
          for (final code in ['K', 'Q', 'R', 'B', 'N', 'P']) {
            unawaited(precacheImage(
              AssetImage(pieceAsset(ChessPiece(code, white))),
              context,
              onError: (_, _) {},
            ));
          }
        }
      });
    }
    if (ZokoPreview.enabled &&
        (_stage == _RootStage.onboarding ||
            _stage == _RootStage.auth ||
            _stage == _RootStage.home)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) ZokoPreview.ready();
      });
    }
    if (!_updatePromptScheduled &&
        _stage == _RootStage.home &&
        _primaryDestination == 0) {
      _updatePromptScheduled = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _updatePromptTimer = Timer(const Duration(milliseconds: 600), () async {
          if (!mounted) return;
          await _appUpdatePrompt.maybeShow(
            context,
            canShow: () =>
                mounted &&
                _stage == _RootStage.home &&
                ModalRoute.of(context)?.isCurrent != false &&
                _primaryDestination == 0,
          );
        });
      });
    }
    // Avoid cross-fading two full-screen layers while the first home frame
    // is being painted. Later navigation keeps its usual transitions.
    if (_androidStartup && _stage == _RootStage.splash) {
      return const BrandedSplash(key: ValueKey<String>('splash-artwork'));
    }
    if (_androidStartup && _stage == _RootStage.loading) {
      return const ChessVerseLoadingScreen(key: ValueKey<String>('loading'));
    }
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 520),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      child: switch (_stage) {
        _RootStage.splash =>
          _splashArtworkReady
              ? const BrandedSplash(key: ValueKey<String>('splash-artwork'))
              : const _MobilePremiumSplash(
                  key: ValueKey<String>('splash-lightweight'),
                ),
        _RootStage.loading => const ChessVerseLoadingScreen(
          key: ValueKey<String>('loading'),
        ),
        _RootStage.onboarding => OnboardingScreen(
          key: const ValueKey<String>('onboarding'),
          onComplete: () => setState(() => _stage = _RootStage.auth),
        ),
        _RootStage.auth => AuthScreen(
          key: const ValueKey<String>('auth'),
          onAuthenticated: (ChessVerseAuthResult result) async {
            final StoredAuthSession session = result.session;
            if (!mounted) return;
            if (result.token != null) {
              try {
                await syncCosmeticLoadoutForSession(result.token!);
              } on Object {
                // Normal pieces remain active when the catalog is offline.
              }
            } else {
              await resetToDefaultPieceAppearance();
            }
            await LocalGameArchive.activateIdentity(
              await _sessionStore.progressIdentity(session),
            );
            if (!mounted) return;
            setState(() {
              _playerName = result.playerName;
              _username = result.username;
              _email = result.email;
              _photoUrl = result.photoUrl;
              _isGuest = result.isGuest;
              _stage = _RootStage.home;
            });
            _openNotificationAction();
            unawaited(
              AppAnalytics.logAuthentication(
                guest: result.isGuest,
                token: result.token,
              ),
            );
            if (result.token != null) {
              _enableCloudSync(result.token!);
              unawaited(_syncCloudProgress(result.token!));
              _startOnlinePresence(result.token!);
              _startSessionValidation(result.token!);
              unawaited(_refreshCoinBalance(result.token!));
              _startSessionNotifications(result.token!);
            }
          },
        ),
        _RootStage.home => _buildPrimaryShell(context),
      },
    );
  }

  void _showDailyChallenge(BuildContext context, {bool openPuzzle = false}) {
    _push(
      context,
      DailyChallengeScreen(
        onPlay: () => _openGame(context, GameMode.daily),
        onOpenStreak: () {
          Navigator.of(context).pop();
          _showDailyStreak(context);
        },
        onOpenPuzzles: () => _closeSettingsAndSelect(context, 2),
      ),
    );
    if (openPuzzle) unawaited(_openGame(context, GameMode.daily));
  }

  void _showDailyStreak(BuildContext context) {
    _push(
      context,
      DailyStreakScreen(
        onPractice: () {
          Navigator.of(context).pop();
          _showDailyChallenge(context, openPuzzle: true);
        },
        onOpenChallenge: () {
          Navigator.of(context).pop();
          _showDailyChallenge(context);
        },
        onOpenPuzzles: () => _closeSettingsAndSelect(context, 2),
      ),
    );
  }

  Widget _buildPrimaryShell(BuildContext context) {
    final List<Widget> destinations = <Widget>[
      HomeDashboardScreen(
        key: const ValueKey<String>('home'),
        playerName: _playerName,
        profilePhotoUrl: _photoUrl,
        onlinePlayerCount: _onlinePlayerCount,
        coinBalance: _coinBalance,
        nextTournament: _nextTournament,
        practiceWinners: _practiceWinners,
        onPlayVsAi: () => _quickPlay(context),
        onAiPersonaSelected: (String name) => _chooseSideAndOpen(
          context,
          GameMode.computer,
          personasOnly: true,
          personaName: name,
        ),
        onRoutinePuzzle: (id) =>
            _openGame(context, GameMode.puzzle, puzzleId: id),
        onDailyChallenge: () => _showDailyChallenge(context),
        onLocalGame: () => _chooseSideAndOpen(context, GameMode.local),
        onImportGame: () => _push(
          context,
          MatchHistoryScreen(
            openImportOnStart: true,
            onDestinationSelected: (index) =>
                _closeSettingsAndSelect(context, index),
            onResume: (draft) =>
                _openGame(context, GameMode.computer, resumeDraft: draft),
            onPlayAgain: () => _chooseSideAndOpen(context, GameMode.computer),
          ),
        ),
        onOnlineGame: () => _openOnlineGame(context),
        onFriendsGame: () => _openFriendPlayChooser(context),
        onAnalysis: () => _push(
          context,
          AnalysisScreen(onSetUpBoard: () => _openPositionCreator(context)),
        ),
        onPuzzles: () => setState(() => _primaryDestination = 2),
        onSavedGames: () => _push(
          context,
          MatchHistoryScreen(
            onDestinationSelected: (index) =>
                _closeSettingsAndSelect(context, index),
            onResume: (draft) =>
                _openGame(context, GameMode.computer, resumeDraft: draft),
            onPlayAgain: () => _chooseSideAndOpen(context, GameMode.computer),
          ),
        ),
        onRankings: () => _push(
          context,
          LeaderboardScreen(
            profilePhotoUrl: _photoUrl,
            onOpenMatch: (OnlineMatchDto match) async {
              final StoredAuthSession? session = await const AuthSessionStore()
                  .read();
              if (!context.mounted || session == null) return;
              await _openGame(
                context,
                GameMode.online,
                initialOnlineMatch: match,
                initialAuthToken: session.token,
              );
            },
            onHome: () => _closeSettingsAndSelect(context, 0),
            onPlay: () => _closeSettingsAndSelect(context, 1),
            onMyGames: () => _push(
              context,
              MatchHistoryScreen(
                onDestinationSelected: (index) =>
                    _closeSettingsAndSelect(context, index),
                onResume: (draft) =>
                    _openGame(context, GameMode.computer, resumeDraft: draft),
                onPlayAgain: () =>
                    _chooseSideAndOpen(context, GameMode.computer),
              ),
            ),
            onPuzzles: () => _closeSettingsAndSelect(context, 2),
            onLearn: () => _closeSettingsAndSelect(context, 3),
            onProfile: () => _closeSettingsAndSelect(context, 4),
            onCommunity: () => _closeSettingsAndSelect(context, 5),
            onCollection: () async {
              Navigator.of(context).pop();
              if (!mounted) return;
              await _openRewardsCenter(context);
            },
          ),
        ),
        onCommunity: () => setState(() => _primaryDestination = 5),
        onTournaments: () => setState(() {
          _communitySection = 2;
          _primaryDestination = 5;
        }),
        onNotifications: () => _openNotificationCenter(context),
        onCoins: () => _openRewardsCenter(context),
        onLearnChess: () => setState(() => _primaryDestination = 3),
        onProfile: () => setState(() => _primaryDestination = 4),
        onSettings: () => _push(
          context,
          SettingsScreen(
            onLogout: () => _logout(context),
            onDeleteAccount: () => _deleteAccount(context),
            onHome: () => _closeSettingsAndSelect(context, 0),
            onPlay: () => _closeSettingsAndSelect(context, 1),
            onPuzzles: () => _closeSettingsAndSelect(context, 2),
            onLearn: () => _closeSettingsAndSelect(context, 3),
            onProfile: () => _closeSettingsAndSelect(context, 4),
          ),
        ),
        showPrimaryNavigation: false,
      ),
      PlayDestinationScreen(
        onComputer: () => _chooseSideAndOpen(context, GameMode.computer),
        onPositionCreator: () => _openPositionCreator(context),
        onSpectate: () => _openSpectator(context),
        onMyGames: () => _push(
          context,
          MatchHistoryScreen(
            onDestinationSelected: (index) =>
                _closeSettingsAndSelect(context, index),
            onResume: (draft) =>
                _openGame(context, GameMode.computer, resumeDraft: draft),
            onPlayAgain: () => _chooseSideAndOpen(context, GameMode.computer),
          ),
        ),
        onOnline: () => _openOnlineGame(context),
        onLocal: () => _chooseSideAndOpen(context, GameMode.local),
        onTournaments: () => setState(() {
          _communitySection = 2;
          _primaryDestination = 5;
        }),
        onDaily: () => _showDailyChallenge(context),
      ),
      PuzzlesScreen(
        isActive: _primaryDestination == 2,
        showPrimaryNavigation: false,
        walletAction: Center(
          widthFactor: 1,
          child: CoinBalanceBadge(
            balance: _coinBalance,
            compact: true,
            onTap: () => _openRewardsCenter(context),
          ),
        ),
        onDailyChallenge: () => _showDailyChallenge(context),
        onDailyStreak: () => _showDailyStreak(context),
        onStartPuzzle: (String puzzleId) =>
            _openGame(context, GameMode.puzzle, puzzleId: puzzleId),
      ),
      const LearnChessScreen(),
      ProfileScreen(
        playerName: _playerName,
        username: _username,
        email: _email,
        profilePhotoUrl: _photoUrl,
        isGuest: _isGuest,
        onSecureProgress: _isGuest && !ZokoPreview.enabled
            ? () => _secureGuestProgress(context)
            : null,
        onLinkedAccounts: !_isGuest && !ZokoPreview.enabled
            ? () => _openLinkedAccounts(context)
            : null,
        onAcademy: () => _openMyAcademy(context),
        onDisplayNameChanged: _updateDisplayName,
        onProfilePhotoChanged: _updateProfilePhoto,
        onLanguage: () => _openLanguageCentre(context),
        onMissions: () async {
          final StoredAuthSession? session = await _sessionStore.read();
          if (!context.mounted || session == null) return;
          final sprint = DailySprint();
          void refreshWallet() => unawaited(_refreshCoinBalance(session.token));
          sprint.bind(session.token, refreshWallet);
          try {
            await _push(
              context,
              MissionsScreen(
                token: session.token,
                onRewardClaimed: refreshWallet,
                sprint: DailySprintCard(
                  sprint: sprint,
                  puzzle: (id) => _openGame(context, GameMode.puzzle,
                      puzzleId: id, sprint: sprint),
                  challenge: (rival, trial, aurora) async {
                    final level = await AdaptiveAiLevel.suggest().timeout(
                      const Duration(milliseconds: 400), onTimeout: () => 4,
                    );
                    if (!context.mounted) return;
                    await _openGame(context, GameMode.computer,
                        aiLevel: level.toDouble(), aiStyle: rival.style,
                        aiOpponentName: rival.name, sprint: sprint,
                        sprintTrial: trial, sprintBoard: aurora);
                  },
                ),
              ),
            );
          } finally {
            sprint.dispose();
          }
          await _refreshCoinBalance(session.token);
        },
        onShop: () async {
          await _openRewardsCenter(context);
        },
      ),
      SocialHubScreen(
        key: ValueKey(_tournamentMenuVisit),
        initialSection: _communitySection,
        onNotificationAction: _handleNotificationAction,
        onOpenMatch: (OnlineMatchDto match) async {
          final StoredAuthSession? session = await const AuthSessionStore()
              .read();
          if (!context.mounted || session == null) return;
          await _openGame(
            context,
            GameMode.online,
            initialOnlineMatch: match,
            initialAuthToken: session.token,
          );
        },
      ),
    ];
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints size) {
        if (DesktopNavigationBridge.coinBalance.value != _coinBalance) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (DesktopNavigationBridge.coinBalance.value != _coinBalance) {
              DesktopNavigationBridge.coinBalance.value = _coinBalance;
            }
          });
        }
        // Desktop navigation is a width concern. Keeping a height requirement
        // here made the permanent sidebar disappear in short browser windows
        // (for example when DevTools was docked or the window was resized).
        final bool genuineWideLayout = size.maxWidth >= 700;
        final bool useDesktopSidebar = genuineWideLayout;
        final Widget destinationStack = (_androidStartup || ZokoPreview.enabled)
            ? LazyDestinationStack(index: _primaryDestination, children: destinations)
            : IndexedStack(index: _primaryDestination, children: destinations);
        final double coinTop = switch (_primaryDestination) {
          1 => useDesktopSidebar ? 25 : 8,
          3 => useDesktopSidebar ? 18 : 10,
          4 || 5 => useDesktopSidebar ? 9 : 8,
          _ => 10,
        };
        final double coinRight = switch (_primaryDestination) {
          // The Learn app bar owns a language picker on the trailing edge.
          // Reserve its maximum width so the floating wallet never covers it.
          3 => 128,
          4 => useDesktopSidebar ? 92 : 66,
          5 => useDesktopSidebar ? 112 : 102,
          _ => useDesktopSidebar ? 22 : 12,
        };
        final Widget content = Stack(
          children: <Widget>[
            Positioned.fill(child: destinationStack),
            // Learning is intentionally distraction-free; the wallet remains
            // available from the play, profile and rewards surfaces.
            if (_primaryDestination != 0 &&
                _primaryDestination != 2 &&
                _primaryDestination != 3)
              Positioned(
                top: coinTop,
                right: coinRight,
                child: SafeArea(
                  bottom: false,
                  child: CoinBalanceBadge(
                    balance: _coinBalance,
                    expandedLabel: useDesktopSidebar,
                    compact: !useDesktopSidebar,
                    onTap: () => _openRewardsCenter(context),
                  ),
                ),
              ),
          ],
        );
        if (useDesktopSidebar) {
          const List<String> desktopSections = <String>[
            'Home',
            'Play',
            'Puzzles',
            'Learn',
            'Profile',
            'Community',
          ];
          void selectDestination(int value) {
            _selectPrimaryDestination(value);
          }

          return Scaffold(
            backgroundColor: Colors.transparent,
            body: Row(
              children: <Widget>[
                DesktopAppSidebar(
                  selected: _primaryDestination == 5 && _communitySection == 2
                      ? uiText(context, 'Tournaments')
                      : desktopSections[_primaryDestination],
                  onHome: () => selectDestination(0),
                  onPlay: () => selectDestination(1),
                  onMyGames: () => _push(
                    context,
                    MatchHistoryScreen(
                      onDestinationSelected: (index) =>
                          _closeSettingsAndSelect(context, index),
                      onResume: (draft) => _openGame(
                        context,
                        GameMode.computer,
                        resumeDraft: draft,
                      ),
                      onPlayAgain: () =>
                          _chooseSideAndOpen(context, GameMode.computer),
                    ),
                  ),
                  onPuzzles: () => selectDestination(2),
                  onLearn: () => selectDestination(3),
                  onProfile: () => selectDestination(4),
                  onFriends: () => setState(() {
                    _communitySection = 0;
                    _primaryDestination = 5;
                    _tournamentMenuVisit++;
                  }),
                  onCollection: () => _openRewardsCenter(context),
                ),
                Expanded(child: content),
              ],
            ),
          );
        }
        return Scaffold(
          // Keep the primary destination viewport above the glass navigation.
          // When this was true, every tab could scroll its final card behind
          // the navigation bar, making the page look as if scrolling had
          // stopped before the end.
          extendBody: false,
          backgroundColor: Colors.transparent,
          body: content,
          bottomNavigationBar: _GlassBottomNavigation(
            selectedIndex: _primaryDestination,
            onDestinationSelected: _selectPrimaryDestination,
          ),
        );
      },
    );
  }

  Future<void> _openMyAcademy(BuildContext context) async {
    if (_isGuest) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: UiText(
            'Sign in with your verified student account to join an academy.',
          ),
        ),
      );
      return;
    }
    final session = await const AuthSessionStore().read();
    final token = _notificationPollingToken ?? session?.token;
    if (!context.mounted) return;
    if (token == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: UiText('Please sign in again to open your academy.'),
        ),
      );
      return;
    }
    await _push(
      context,
      MyAcademyScreen(
        token: token,
        onPuzzle: (id) => _openGame(context, GameMode.puzzle, puzzleId: id),
        onPosition: (fen, bestMove, instructions) async {
          final pieces = <String, ChessPiece>{};
          final ranks = fen.split(' ').first.split('/');
          for (var row = 0; row < 8; row++) {
            var file = 0;
            for (final rune in ranks[row].runes) {
              final symbol = String.fromCharCode(rune);
              final empty = int.tryParse(symbol);
              if (empty != null) {
                file += empty;
              } else {
                pieces['${'abcdefgh'[file]}${8 - row}'] = ChessPiece(
                  symbol.toUpperCase(),
                  symbol == symbol.toUpperCase(),
                );
                file++;
              }
            }
          }
          await showDialog<void>(
            context: context,
            barrierDismissible: false,
            builder: (_) => ReviewedPositionRetryDialog(
              fen: fen,
              initialPieces: pieces,
              whiteToMove: fen.split(' ')[1] == 'w',
              bestMove: bestMove,
              explanation: instructions,
              progressLabel: 'ACADEMY POSITION',
              nextLabel: 'Back to assignment',
            ),
          );
        },
      ),
    );
  }

  void _selectPrimaryDestination(int destination) {
    const features = [
      'home',
      'play',
      'puzzles',
      'learn',
      'profile',
      'community',
    ];
    if (destination >= 0 && destination < features.length) {
      unawaited(
        AppAnalytics.logFeature(
          FeatureEvent.feature_opened,
          mode: features[destination],
        ),
      );
    }
    if (destination == 1) {
      unawaited(DailyReminderService.instance.recordPlayOpened());
    }
    setState(() {
      if (destination == 5) {
        _communitySection = 2;
        _tournamentMenuVisit++;
      }
      _primaryDestination = destination;
    });
  }

  void _closeSettingsAndSelect(BuildContext context, int destination) {
    Navigator.of(context).pop();
    if (!mounted) return;
    _selectPrimaryDestination(destination);
  }

  Future<void> _openLanguageCentre(BuildContext context) => _push(
    context,
    SettingsScreen(
      openLanguagePickerOnStart: true,
      onLogout: () => _logout(context),
      onDeleteAccount: () => _deleteAccount(context),
      onHome: () => _closeSettingsAndSelect(context, 0),
      onPlay: () => _closeSettingsAndSelect(context, 1),
      onPuzzles: () => _closeSettingsAndSelect(context, 2),
      onLearn: () => _closeSettingsAndSelect(context, 3),
      onProfile: () => _closeSettingsAndSelect(context, 4),
    ),
  );

  Future<void> _openNotificationCenter(BuildContext context) async {
    await _push(
      context,
      NotificationCenterScreen(onAction: _handleNotificationAction),
    );
  }

  Future<void> _handleNotificationAction(PlayerNotificationDto item) =>
      _routeNotificationAction(
        NotificationOpenRequest.fromData(
          actionType: item.actionType,
          actionId: item.actionId,
          fallbackType: item.type,
        ),
      );

  Future<void> _openFriendPlayChooser(BuildContext context) async {
    final _FriendPlayChoice?
    choice = await showModalBottomSheet<_FriendPlayChoice>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext sheetContext) => SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Container(
              margin: const EdgeInsets.all(14),
              padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
              decoration: BoxDecoration(
                color: const Color(0xFA071827),
                borderRadius: BorderRadius.circular(28),
                border: Border.all(color: const Color(0xFF29475C)),
                boxShadow: const <BoxShadow>[
                  BoxShadow(color: Colors.black54, blurRadius: 32),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            UiText(
                              'Choose How to Play',
                              style: TextStyle(
                                color: Color(0xFFFFF8ED),
                                fontSize: 27,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            SizedBox(height: 4),
                            UiText(
                              'Play online with a friend or share this device.',
                              style: TextStyle(color: Color(0xFFAFBCCB)),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: uiText(context, 'Close'),
                        onPressed: () => Navigator.of(sheetContext).pop(),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  _FriendPlayChoiceCard(
                    icon: Icons.language_rounded,
                    title: uiText(context, 'Online with Friend'),
                    subtitle: uiText(
                      context,
                      'Create a private room or join with a room code.',
                    ),
                    accent: const Color(0xFF4FD9C5),
                    onTap: () =>
                        Navigator.of(sheetContext)
                            .pop(_FriendPlayChoice.online),
                  ),
                  const SizedBox(height: 12),
                  _FriendPlayChoiceCard(
                    icon: Icons.people_alt_rounded,
                    title: uiText(context, 'Two Players — Same Device'),
                    subtitle: uiText(
                      context,
                      'Player 1 • White   /   Player 2 • Black. Board stays fixed.',
                    ),
                    accent: const Color(0xFFE2AE49),
                    onTap: () =>
                        Navigator.of(sheetContext).pop(_FriendPlayChoice.local),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    if (!mounted || !context.mounted || choice == null) return;
    if (choice == _FriendPlayChoice.online) {
      await _openOnlineGame(context, lobbyMode: OnlineLobbyMode.friends);
    } else {
      await _chooseSideAndOpen(context, GameMode.local);
    }
  }

  Future<void> _quickPlay(BuildContext context) async {
    final level = await AdaptiveAiLevel.suggest().timeout(
      const Duration(milliseconds: 400), onTimeout: () => 4,
    );
    if (!context.mounted) return;
    await _openGame(context, GameMode.computer, aiLevel: level.toDouble());
  }

  Future<void> _chooseSideAndOpen(
    BuildContext context,
    GameMode mode, {
    bool personasOnly = false,
    String? personaName,
  }) async {
    bool replacePausedComputerGame = false;
    if (mode == GameMode.computer) {
      try {
        final String owner = await ComputerGameStore.activeOwner();
        final List<ComputerGameDraft> saved = await ComputerGameStore.load(
          owner,
        );
        if (!context.mounted) return;
        if (saved.isNotEmpty && saved.first.shouldOfferResume) {
          final bool? startNew = await _askHowToOpenComputerGame(context);
          if (!context.mounted || startNew == null) return;
          if (!startNew) {
            await _openGame(context, mode, resumeDraft: saved.first);
            return;
          }
          replacePausedComputerGame = true;
        }
      } catch (_) {
        // Cloud resume is optional. Never cover navigation or block an offline
        // computer game because the account-save service is unavailable.
      }
    }
    List<AiBotPreset> botPresets = <AiBotPreset>[];
    if (mode == GameMode.computer) {
      try {
        botPresets = await AiBotPresetStore().list();
      } on Object {
        // Playing remains available while optional preset sync is offline.
      }
      if (!context.mounted) return;
    }
    final _GameLaunchChoice?
    choice = await showModalBottomSheet<_GameLaunchChoice>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: false,
      backgroundColor: Colors.transparent,
      builder: (BuildContext context) {
        PlayerSideChoice selected = PlayerSideChoice.white;
        final AiPersona initialPersona = aiPersonas.firstWhere(
          (AiPersona persona) => persona.name == personaName,
          orElse: () => aiPersonas.first,
        );
        double selectedRating = personasOnly
            ? initialPersona.rating.toDouble()
            : 1400;
        AiBotStyle selectedStyle = personasOnly
            ? initialPersona.style
            : AiBotStyle.balanced;
        String? selectedPersona = personasOnly ? initialPersona.name : null;
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setSheetState) => SafeArea(
            child: LayoutBuilder(
              builder: (BuildContext context, BoxConstraints constraints) {
                final bool shortLandscape =
                    constraints.maxWidth > constraints.maxHeight &&
                    constraints.maxHeight < 500;
                final bool wide =
                    constraints.maxWidth >= 700 &&
                    MediaQuery.sizeOf(context).shortestSide >= 600;
                final Widget options = SingleChildScrollView(
                      padding: EdgeInsets.fromLTRB(
                        wide ? 48 : 18,
                        shortLandscape ? 14 : 28,
                        wide ? 48 : 18,
                        shortLandscape ? 16 : 30,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: <Widget>[
                          const Icon(
                            Icons.workspace_premium_rounded,
                            color: Color(0xFFE2AE49),
                            size: 52,
                          ),
                          UiText(
                            personasOnly
                                ? 'Choose Your AI Rival'
                                : 'Choose Your Side',
                            style: TextStyle(
                              color: Color(0xFFFFF8ED),
                              fontSize: wide ? 42 : 30,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          SizedBox(height: shortLandscape ? 4 : 8),
                          UiText(
                            mode == GameMode.local
                                ? 'Player 1 side for this match.'
                                : 'ChessVerseAI will take the opposite side.',
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                          SizedBox(height: shortLandscape ? 10 : 24),
                          Row(
                            children: PlayerSideChoice.values.map((
                              PlayerSideChoice side,
                            ) {
                              final bool active = side == selected;
                              return Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 5,
                                  ),
                                  child: InkWell(
                                    onTap: () =>
                                        setSheetState(() => selected = side),
                                    borderRadius: BorderRadius.circular(20),
                                    child: AnimatedContainer(
                                      duration: const Duration(
                                        milliseconds: 180,
                                      ),
                                      padding: EdgeInsets.symmetric(
                                        vertical: shortLandscape
                                            ? 12
                                            : wide
                                            ? 30
                                            : 24,
                                        horizontal: 8,
                                      ),
                                      decoration: BoxDecoration(
                                        color: active
                                            ? const Color(0xFF123B3C)
                                            : const Color(0xFF0A1927),
                                        borderRadius: BorderRadius.circular(20),
                                        border: Border.all(
                                          color: active
                                              ? const Color(0xFF57DDC3)
                                              : const Color(0xFF39434A),
                                          width: active ? 2 : 1,
                                        ),
                                      ),
                                      child: Column(
                                        children: <Widget>[
                                          _SideChoiceArtwork(
                                            side: side,
                                            size: shortLandscape
                                                ? 54
                                                : wide
                                                ? 150
                                                : 92,
                                            active: active,
                                          ),
                                          const SizedBox(height: 10),
                                          Text(
                                            side.label,
                                            style: TextStyle(
                                              fontSize: wide ? 24 : 16,
                                              fontWeight: FontWeight.w900,
                                            ),
                                          ),
                                          if (wide) ...<Widget>[
                                            const SizedBox(height: 6),
                                            Text(
                                              side == PlayerSideChoice.random
                                                  ? 'Let us choose for you'
                                                  : 'You play as ${side.label}',
                                              style: TextStyle(
                                                color: active
                                                    ? const Color(0xFF63D2B8)
                                                    : const Color(0xFFAEC0D1),
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                          if (mode == GameMode.computer &&
                              personasOnly) ...<Widget>[
                            const Align(
                              alignment: Alignment.centerLeft,
                              child: UiText(
                                'AI PERSONAS',
                                style: TextStyle(
                                  color: Color(0xFFE2AE49),
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 1.1,
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),
                            ...aiPersonas.map((persona) {
                              final bool active =
                                  selectedPersona == persona.name;
                              return Card(
                                color: active
                                    ? persona.accent.withValues(alpha: .13)
                                    : const Color(0xFF0A1927),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16),
                                  side: BorderSide(
                                    color: active
                                        ? persona.accent
                                        : const Color(0xFF39434A),
                                  ),
                                ),
                                child: ListTile(
                                  leading: Icon(
                                    persona.icon,
                                    color: persona.accent,
                                  ),
                                  title: UiText(persona.name),
                                  subtitle: UiText(persona.tagline),
                                  trailing: active
                                      ? Icon(
                                          Icons.check_circle_rounded,
                                          color: persona.accent,
                                        )
                                      : null,
                                  onTap: () => setSheetState(() {
                                    selectedPersona = persona.name;
                                    selectedRating = persona.rating.toDouble();
                                    selectedStyle = persona.style;
                                  }),
                                ),
                              );
                            }),
                            const SizedBox(height: 8),
                            const Text(
                              'ఇవి కృత్రిమ మేధ ప్రత్యర్థులు; నిజమైన బిరుదు పొందిన ఆటగాళ్లు కాదు.',
                              style: TextStyle(
                                color: Color(0xFFAEC0D1),
                                fontSize: 12,
                              ),
                            ),
                          ],
                          if (mode == GameMode.computer &&
                              !personasOnly) ...<Widget>[
                            SizedBox(height: shortLandscape ? 8 : 18),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: UiText(
                                'CUSTOM AI  •  {0} ELO',
                                values: [selectedRating.round()],
                                style: const TextStyle(
                                  color: Color(0xFFE2AE49),
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                            Slider(
                              key: const ValueKey<String>('computer-ai-level'),
                              value: selectedRating,
                              min: 400,
                              max: 3000,
                              divisions: 26,
                              label: '${selectedRating.round()} Elo',
                              onChanged: (double value) => setSheetState(() {
                                selectedRating = value;
                                selectedPersona = null;
                              }),
                            ),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: const <Widget>[
                                Text('400', style: TextStyle(fontSize: 12)),
                                Text('3000', style: TextStyle(fontSize: 12)),
                              ],
                            ),
                            const SizedBox(height: 12),
                            SegmentedButton<AiBotStyle>(
                              segments: AiBotStyle.values
                                  .map(
                                    (AiBotStyle style) =>
                                        ButtonSegment<AiBotStyle>(
                                          value: style,
                                          label: FittedBox(
                                            fit: BoxFit.scaleDown,
                                            child: Text(
                                              style.label,
                                              maxLines: 1,
                                              softWrap: false,
                                            ),
                                          ),
                                        ),
                                  )
                                  .toList(),
                              selected: <AiBotStyle>{selectedStyle},
                              showSelectedIcon: false,
                              onSelectionChanged: (Set<AiBotStyle> value) =>
                                  setSheetState(() {
                                    selectedStyle = value.first;
                                    selectedPersona = null;
                                  }),
                            ),
                            if (botPresets.isNotEmpty) ...<Widget>[
                              const SizedBox(height: 12),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: botPresets
                                    .map(
                                      (AiBotPreset preset) => InputChip(
                                        label: Text(
                                          '${preset.name} · ${preset.rating}',
                                        ),
                                        onPressed: () => setSheetState(() {
                                          selectedRating = preset.rating
                                              .toDouble();
                                          selectedStyle = preset.style;
                                          selectedPersona = null;
                                        }),
                                        onDeleted: () async {
                                          try {
                                            await AiBotPresetStore().delete(
                                              preset.id,
                                            );
                                            setSheetState(
                                              () => botPresets = botPresets
                                                  .where(
                                                    (AiBotPreset item) =>
                                                        item.id != preset.id,
                                                  )
                                                  .toList(),
                                            );
                                          } on Object {
                                            if (context.mounted) {
                                              ScaffoldMessenger.of(context)
                                                  .showSnackBar(
                                                    const SnackBar(
                                                      content: UiText(
                                                        'Could not delete preset. Check your connection.',
                                                      ),
                                                    ),
                                                  );
                                            }
                                          }
                                        },
                                      ),
                                    )
                                    .toList(),
                              ),
                            ],
                            const SizedBox(height: 10),
                            OutlinedButton.icon(
                              key: const ValueKey<String>('save-ai-preset'),
                              onPressed: () async {
                                final TextEditingController nameController =
                                    TextEditingController();
                                final String? name = await showDialog<String>(
                                  context: context,
                                  builder: (BuildContext dialogContext) =>
                                      AlertDialog(
                                        title: const UiText('Save AI preset'),
                                        content: TextField(
                                          controller: nameController,
                                          autofocus: true,
                                          maxLength: 30,
                                          decoration: InputDecoration(
                                            hintText: uiText(
                                              context,
                                              'Example: Tactical Tiger',
                                            ),
                                          ),
                                        ),
                                        actions: <Widget>[
                                          TextButton(
                                            onPressed: () =>
                                                Navigator.pop(dialogContext),
                                            child: const UiActionText('Cancel'),
                                          ),
                                          FilledButton(
                                            onPressed: () => Navigator.pop(
                                              dialogContext,
                                              nameController.text.trim(),
                                            ),
                                            child: const UiActionText('Save'),
                                          ),
                                        ],
                                      ),
                                );
                                nameController.dispose();
                                if (name == null || name.isEmpty) return;
                                try {
                                  final AiBotPreset saved =
                                      await AiBotPresetStore().save(
                                        name: name,
                                        rating: selectedRating.round(),
                                        style: selectedStyle,
                                      );
                                  setSheetState(
                                    () => botPresets = <AiBotPreset>[
                                      saved,
                                      ...botPresets,
                                    ],
                                  );
                                } on Object {
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: UiText(
                                          'Could not save preset. Sign in, check connection, or remove an old preset.',
                                        ),
                                      ),
                                    );
                                  }
                                }
                              },
                              icon: const Icon(Icons.bookmark_add_rounded),
                              label: const UiActionText('SAVE ACCOUNT PRESET'),
                            ),
                          ],
                          SizedBox(height: shortLandscape ? 10 : 22),
                          if (!shortLandscape)
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(14),
                              margin: const EdgeInsets.only(bottom: 18),
                              decoration: BoxDecoration(
                                color: const Color(0x99101F2B),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: const Color(0xFF5A4B2A),
                                ),
                              ),
                              child: const UiText(
                                'Balanced match  •  Fair play  •  AI Opponent',
                                textAlign: TextAlign.center,
                                style: TextStyle(color: Color(0xFFC7D2DE)),
                              ),
                            ),
                        ],
                      ),
                );
                return ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: constraints.maxHeight * 0.94,
                  ),
                  child: Container(
                    constraints: BoxConstraints(maxWidth: wide ? 1180 : 720),
                    margin: EdgeInsets.all(wide ? 28 : 10),
                    decoration: BoxDecoration(
                      color: const Color(0xF5071626),
                      borderRadius: BorderRadius.circular(30),
                      border: Border.all(color: const Color(0xFF334352)),
                      boxShadow: const <BoxShadow>[
                        BoxShadow(color: Colors.black54, blurRadius: 36),
                      ],
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Flexible(child: options),
                        Padding(
                          padding: EdgeInsets.fromLTRB(
                            wide ? 48 : 18,
                            8,
                            wide ? 48 : 18,
                            shortLandscape ? 12 : 18,
                          ),
                          child: Row(
                            children: [
                              if (ZokoPreview.enabled) ...[
                                OutlinedButton(
                                  onPressed: () => Navigator.of(context).pop(),
                                  child: const UiActionText('Back'),
                                ),
                                const SizedBox(width: 8),
                              ],
                              Expanded(
                                child: FilledButton.icon(
                                  onPressed: () => Navigator.of(context).pop(
                                    _GameLaunchChoice(
                                      selected,
                                      ratingToEngineLevel(selectedRating.round())
                                          .toDouble(),
                                      selectedStyle,
                                      opponentName: selectedPersona,
                                    ),
                                  ),
                                  icon: const Icon(Icons.play_arrow_rounded),
                                  label: UiActionText(
                                    'START AS {0}',
                                    values: [selected.label.toUpperCase()],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        );
      },
    );
    if (choice != null && context.mounted) {
      _openGame(
        context,
        mode,
        sideChoice: choice.side,
        aiLevel: choice.aiLevel,
        aiStyle: choice.aiStyle,
        aiOpponentName: choice.opponentName,
        replacePausedComputerGame: replacePausedComputerGame,
      );
    }
  }

  Future<void> _openPositionCreator(BuildContext context) async {
    final PositionSetup? setup = await Navigator.of(context)
        .push<PositionSetup>(
          MaterialPageRoute<PositionSetup>(
            builder: (_) => const PositionCreatorScreen(),
          ),
        );
    if (!context.mounted || setup == null) return;
    final String player = _playerName.trim().isNotEmpty
        ? _playerName.trim()
        : 'Player';
    final ComputerGameDraft draft = ComputerGameDraft(
      id: 'custom-${DateTime.now().microsecondsSinceEpoch}',
      updatedAt: DateTime.now(),
      state: <String, dynamic>{
        'version': 1,
        'initialFen': setup.initialFen,
        'pieces': setup.pieces,
        'moves': <String>[],
        'capturedWhite': <String>[],
        'capturedBlack': <String>[],
        'coachNote': setup.whiteToMove ? 'White to move' : 'Black to move',
        'lastFrom': null,
        'lastTo': null,
        'lastCapture': null,
        'whiteSeconds': 600,
        'blackSeconds': 600,
        'humanWhite': setup.humanWhite,
        'level': 4.0,
        'aiStyle': AiBotStyle.balanced.name,
        'whiteName': setup.humanWhite ? player : 'ChessVerseAI',
        'blackName': setup.humanWhite ? 'ChessVerseAI' : player,
        'history': <Object>[],
        'reviews': <Object>[],
        'scores': <int>[],
        'mistakes': <String>[],
      },
    );
    await _openGame(
      context,
      GameMode.computer,
      resumeDraft: draft,
      replacePausedComputerGame: true,
      customPosition: true,
    );
  }

  Future<void> _openSpectator(BuildContext context) async {
    final StoredAuthSession? session = await const AuthSessionStore().read();
    if (!context.mounted || session == null) return;
    final OnlineMatchDto? match = await Navigator.of(context)
        .push<OnlineMatchDto>(
          MaterialPageRoute<OnlineMatchDto>(
            builder: (_) => SpectatorScreen(token: session.token),
          ),
        );
    if (!context.mounted || match == null) return;
    await _push(
      context,
      GameScreen(
        initiallySignedIn: true,
        initialGameMode: GameMode.online,
        initialOnlineMatch: match,
        initialAuthToken: session.token,
        initialPlayerName: _playerName,
        initialUsername: _username,
        initialEmail: _email,
        initialProfilePhotoUrl: _photoUrl,
        initiallyGuest: _isGuest,
        spectatorMode: true,
      ),
    );
  }

  Future<bool?> _askHowToOpenComputerGame(BuildContext context) {
    return showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const UiText('Continue your computer game?'),
        content: const UiText(
          'Continue your paused game now, or create a new one. Starting a new game removes the paused game from this account; completed games stay in My Games.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const UiActionText('Continue'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const UiActionText('New Game'),
          ),
        ],
      ),
    );
  }

  Future<void> _openGame(
    BuildContext context,
    GameMode mode, {
    PlayerSideChoice sideChoice = PlayerSideChoice.white,
    double aiLevel = 4,
    AiBotStyle aiStyle = AiBotStyle.balanced,
    DailyChallengeDifficulty? dailyDifficulty,
    String? puzzleId,
    OnlineMatchDto? initialOnlineMatch,
    String? initialAuthToken,
    String? aiOpponentName,
    ComputerGameDraft? resumeDraft,
    bool replacePausedComputerGame = false,
    bool customPosition = false,
    DailySprint? sprint,
    bool sprintTrial = false,
    bool sprintBoard = false,
  }) async {
    if (mode == GameMode.computer) {
      try {
        final owner = await ComputerGameStore.activeOwner().timeout(const Duration(milliseconds: 400));
        final saved = await ComputerGameStore.load(owner).timeout(const Duration(milliseconds: 800));
        if (!context.mounted) return;
        if (resumeDraft == null &&
            saved.isNotEmpty &&
            saved.first.shouldOfferResume &&
            !replacePausedComputerGame) {
          final bool? replace = await _askHowToOpenComputerGame(context);
          if (replace == null) return;
          if (!replace) resumeDraft = saved.first;
        }
        await ComputerGameStore.prepare(
          owner,
          customPosition ? null : resumeDraft,
          replacing: saved.isEmpty ? null : saved.first,
        ).timeout(const Duration(milliseconds: 900));
        if (!context.mounted) return;
      } catch (_) {
        // The board is local-first; cloud draft sync must not block launch.
      }
    }
    unawaited(DailyReminderService.instance.recordPlayOpened());
    unawaited(
      AppAnalytics.logGameStarted(
        mode: mode.name,
        guest: _isGuest,
        token: initialAuthToken,
      ),
    );
    await _push(
      context,
      GameScreen(
        initiallySignedIn: true,
        // Computer games use the production Stockfish service. The game
        // already falls back to its offline move generator if the API is
        // unavailable, so genuine AI strength never sacrifices playability.
        useRemoteEngine: mode == GameMode.computer || mode == GameMode.online,
        initialGameMode: mode,
        initialPlayerName: _playerName,
        initialUsername: _username,
        initialEmail: _email,
        initialProfilePhotoUrl: _photoUrl,
        initiallyGuest: _isGuest,
        initialSideChoice: sideChoice,
        initialAiLevel: aiLevel,
        initialAiStyle: aiStyle,
        initialDailyDifficulty: dailyDifficulty,
        initialPuzzleId: puzzleId,
        initialOnlineMatch: initialOnlineMatch,
        initialAuthToken: initialAuthToken,
        aiOpponentName: aiOpponentName,
        sprint: sprint,
        sprintTrial: sprintTrial && resumeDraft == null,
        sprintBoard: sprintBoard && resumeDraft == null,
        resumeDraft: resumeDraft,
        onLogout: () => _logout(context),
        onDisplayNameChanged: _updateDisplayName,
      ),
    );
    if (mounted && mode == GameMode.daily) {
      setState(() => _primaryDestination = 0);
    }
  }

  Future<void> _openOnlineGame(
    BuildContext context, {
    OnlineLobbyMode lobbyMode = OnlineLobbyMode.random,
  }) async {
    unawaited(DailyReminderService.instance.recordPlayOpened());
    final StoredAuthSession? session = await const AuthSessionStore().read();
    if (!context.mounted) return;
    if (session == null || session.token.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: UiText('Sign in to play online.')),
      );
      return;
    }
    final OnlineMatchDto? match = await Navigator.of(context)
        .push<OnlineMatchDto>(
          MaterialPageRoute<OnlineMatchDto>(
            fullscreenDialog: true,
            builder: (_) => Scaffold(
              backgroundColor: const Color(0xFF06131F),
              body: DecoratedBox(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: <Color>[Color(0xFF0A2231), Color(0xFF040B13)],
                  ),
                ),
                child: OnlineMatchmakingSheet(
                  api: const OnlineMatchApi(),
                  token: session.token,
                  initialMode: lobbyMode,
                  onMyGames: () {
                    Navigator.of(context).pop();
                    if (!mounted) return;
                    unawaited(
                      _push(
                        context,
                        MatchHistoryScreen(
                          onDestinationSelected: (index) =>
                              _closeSettingsAndSelect(context, index),
                          onResume: (draft) => _openGame(
                            context,
                            GameMode.computer,
                            resumeDraft: draft,
                          ),
                          onPlayAgain: () =>
                              _chooseSideAndOpen(context, GameMode.computer),
                        ),
                      ),
                    );
                  },
                  onCollection: () {
                    Navigator.of(context).pop();
                    if (mounted) unawaited(_openRewardsCenter(context));
                  },
                  onProfile: () {
                    Navigator.of(context).pop();
                    if (mounted) setState(() => _primaryDestination = 4);
                  },
                  onAiFallback: (String rivalName) async {
                    if (!context.mounted) return;
                    await _openGame(
                      context,
                      GameMode.computer,
                      aiLevel: 5,
                      aiOpponentName: rivalName,
                    );
                  },
                ),
              ),
            ),
          ),
        );
    if (match != null && context.mounted) {
      await _openGame(
        context,
        GameMode.online,
        initialOnlineMatch: match,
        initialAuthToken: session.token,
      );
    }
    await _refreshCoinBalance(session.token);
  }

  Future<void> _logout(BuildContext currentRouteContext) async {
    _sessionValidationTimer?.cancel();
    _sessionValidationTimer = null;
    _presenceTimer?.cancel();
    _presenceTimer = null;
    _stopNotificationPolling();
    const AuthSessionStore sessionStore = AuthSessionStore();
    const AuthApi authApi = AuthApi();
    final StoredAuthSession? session = await sessionStore.read();
    if (session != null) {
      await FirebasePushService.instance.unregister(session.token);
      try {
        await authApi.logout(session.token);
      } on AuthApiException {
        // A local logout must still succeed if the remote session expired.
      }
    }
    await const AcademyProgressStore().clearCurrentIdentity();
    await LocalGameArchive.clearDeviceUserData();
    await sessionStore.clear();
    await const AppPreferences().writeString('pieceFinish', 'classic-staunton');
    await const AppPreferences().writeString('pieceStyle', 'Premium 3D');
    ChessPieceAppearanceController.current.value = const ChessPieceAppearance();
    LocalGameArchive.onCloudRelevantChange = null;
    if (!mounted) return;

    if (currentRouteContext.mounted &&
        Navigator.of(currentRouteContext).canPop()) {
      Navigator.of(currentRouteContext).pop();
    }
    setState(() {
      _playerName = 'ChessVerseAI Player';
      _username = null;
      _email = null;
      _photoUrl = null;
      _isGuest = true;
      _onlinePlayerCount = null;
      _coinBalance = null;
      _stage = _RootStage.onboarding;
    });
  }

  Future<void> _deleteAccount(BuildContext currentRouteContext) async {
    _sessionValidationTimer?.cancel();
    _sessionValidationTimer = null;
    _presenceTimer?.cancel();
    _presenceTimer = null;
    _stopNotificationPolling();
    final StoredAuthSession? session = await _sessionStore.read();
    if (session == null) {
      throw const AuthApiException('No signed-in account was found.');
    }
    await _authApi.deleteAccount(session.token);
    await FirebasePushService.instance.unregister(session.token);
    await const AcademyProgressStore().clearCurrentIdentity();
    await LocalGameArchive.clearDeviceUserData();
    await _sessionStore.clear();
    LocalGameArchive.onCloudRelevantChange = null;
    if (!mounted) return;
    if (currentRouteContext.mounted) {
      Navigator.of(currentRouteContext)
          .popUntil((Route<dynamic> route) => route.isFirst);
    }
    setState(() {
      _playerName = 'ChessVerseAI Player';
      _username = null;
      _email = null;
      _photoUrl = null;
      _isGuest = true;
      _onlinePlayerCount = null;
      _coinBalance = null;
      _primaryDestination = 0;
      _stage = _RootStage.onboarding;
    });
  }

  Future<void> _updateDisplayName(String displayName) async {
    final StoredAuthSession? session = await _sessionStore.read();
    if (session == null) {
      throw const AuthApiException('Sign in to update your display name.');
    }
    final Map<String, dynamic> player = await _authApi.updateProfile(
      session.token,
      displayName,
    );
    final String savedName =
        _profileValue(player['displayName']) ?? displayName;
    await _sessionStore.write(
      StoredAuthSession(
        token: session.token,
        expiresAt: session.expiresAt,
        displayName: savedName,
        username: session.username,
        email: session.email,
        photoUrl: session.photoUrl,
        isGuest: session.isGuest,
      ),
    );
    if (!mounted) return;
    setState(() => _playerName = savedName);
  }

  Future<String?> _updateProfilePhoto(Uint8List bytes, String filename) async {
    final StoredAuthSession? session = await _sessionStore.read();
    if (session == null) {
      throw const AuthApiException('Sign in to update your profile photo.');
    }
    final player = await _authApi.uploadProfilePhoto(
      session.token,
      bytes,
      filename,
    );
    final photoUrl = _profileValue(player['photoUrl']);
    await _sessionStore.write(
      StoredAuthSession(
        token: session.token,
        expiresAt: session.expiresAt,
        displayName: session.displayName,
        username: session.username,
        email: session.email,
        photoUrl: photoUrl,
        isGuest: session.isGuest,
        refreshToken: session.refreshToken,
        refreshExpiresAt: session.refreshExpiresAt,
        sessionId: session.sessionId,
      ),
    );
    if (mounted) setState(() => _photoUrl = photoUrl);
    return photoUrl;
  }

  Future<void> _acceptChatGoogleLogin(
    ChessVerseAuthResult result,
    StoredAuthSession? upgradedGuest,
  ) async {
    final nextIdentity = await _sessionStore.progressIdentity(result.session);
    if (upgradedGuest != null) {
      final previousIdentity = await _sessionStore.progressIdentity(
        upgradedGuest,
      );
      const academy = AcademyProgressStore();
      final reviews = await academy.readMistakeReviewsFor(previousIdentity);
      await LocalGameArchive.upgradeGuestIdentity(
        previousIdentity,
        nextIdentity,
      );
      await academy.mergeMistakeReviewsFor(nextIdentity, reviews);
    } else {
      await LocalGameArchive.activateIdentity(nextIdentity);
    }
    if (!mounted) return;
    setState(() {
      _playerName = result.playerName;
      _username = result.username;
      _email = result.email;
      _photoUrl = result.photoUrl;
      _isGuest = result.isGuest;
    });
    final String token = result.session.token;
    _enableCloudSync(token);
    _startOnlinePresence(token);
    _startSessionValidation(token);
    _startSessionNotifications(token);
    unawaited(_syncCloudProgress(token));
    unawaited(_refreshCoinBalance(token));
    try {
      await syncCosmeticLoadoutForSession(token);
    } on Object {
      // Login remains valid while cosmetic services are unavailable.
    }
  }

  Future<void> _secureGuestProgress(BuildContext currentRouteContext) async {
    if (ZokoPreview.enabled) return;
    final StoredAuthSession? session = await _sessionStore.read();
    if (session == null || !session.isGuest || !currentRouteContext.mounted) {
      return;
    }
    await Navigator.of(currentRouteContext).push(
      MaterialPageRoute<void>(
        builder: (BuildContext upgradeContext) => AuthScreen(
          guestUpgradeToken: session.token,
          onAuthenticated: (ChessVerseAuthResult result) async {
            await _acceptChatGoogleLogin(result, null);
            if (!mounted ||
                !upgradeContext.mounted ||
                !currentRouteContext.mounted) {
              return;
            }
            Navigator.of(upgradeContext).pop();
            ScaffoldMessenger.of(currentRouteContext).showSnackBar(
              const SnackBar(content: UiText('Progress secured successfully.')),
            );
          },
        ),
      ),
    );
  }

  Future<void> _openLinkedAccounts(BuildContext context) async {
    if (ZokoPreview.enabled) return;
    final StoredAuthSession? session = await _sessionStore.read();
    if (session == null || !context.mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => LinkedAccountsScreen(token: session.token),
      ),
    );
  }

  Future<void> _push(BuildContext context, Widget screen) {
    return Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => screen));
  }

  void _enableCloudSync(String token) {
    LocalGameArchive.onCloudRelevantChange = () => _syncCloudProgress(token);
  }

  Future<void> _syncCloudProgress(String token) async {
    if (_cloudSyncInFlight) {
      _cloudSyncQueued = true;
      return;
    }
    _cloudSyncInFlight = true;
    unawaited(PersonalMistakeBackup.instance.sync());
    try {
      final session = await _sessionStore.read();
      if (session?.token != token) return;
      final identity = await _sessionStore.progressIdentity(session!);
      if (!await LocalGameArchive.hasActiveIdentity(identity)) return;
      const AcademyProgressStore academyStore = AcademyProgressStore();
      final Set<String> localAcademy = await academyStore.readCompleted();
      if ((await _sessionStore.read())?.token != token ||
          !await LocalGameArchive.hasActiveIdentity(identity)) {
        return;
      }
      LocalGameArchive.replaceAcademyLessonProgress(localAcademy);
      final Map<String, dynamic> merged = await _cloudProgressApi.merge(
        token,
        LocalGameArchive.cloudSnapshot(),
      );
      if ((await _sessionStore.read())?.token != token ||
          !await LocalGameArchive.hasActiveIdentity(identity)) {
        return;
      }
      await LocalGameArchive.mergeCloudSnapshot(merged);
      await academyStore.writeCompleted(
        LocalGameArchive.completedAcademyLessonIds,
      );
      await _refreshCoinBalance(token);
      await _claimUnlockedBadgeRewards();
    } on CloudProgressException {
      // Local progress stays authoritative until the next successful sync.
    } finally {
      _cloudSyncInFlight = false;
      if (_cloudSyncQueued) {
        _cloudSyncQueued = false;
        final current = await _sessionStore.read();
        if (current != null) unawaited(_syncCloudProgress(current.token));
      }
    }
  }
}
