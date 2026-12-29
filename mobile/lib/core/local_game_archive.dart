import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class SavedMoveReview {
  const SavedMoveReview({
    required this.ply,
    required this.fenBefore,
    required this.playedMove,
    required this.bestMove,
    required this.classification,
    this.coachingTheme = 'calculation',
    this.clockSecondsBefore,
    required this.centipawnLoss,
    this.evaluationBeforeCp,
    this.evaluationAfterCp,
    this.mateBefore,
    this.mateAfter,
    required this.opponentThreat,
    required this.explanation,
    required this.principalVariation,
  });

  final int ply;
  final String fenBefore;
  final String playedMove;
  final String bestMove;
  final String classification;
  final String coachingTheme;

  /// Actual mover clock at the move, null for untimed or missing clock data.
  final int? clockSecondsBefore;
  final int centipawnLoss;
  final int? evaluationBeforeCp;
  final int? evaluationAfterCp;
  final int? mateBefore;
  final int? mateAfter;
  final String opponentThreat;
  final String explanation;
  final List<String> principalVariation;

  static List<SavedMoveReview> retainRecordedClocks(
    List<SavedMoveReview> incoming,
    List<SavedMoveReview> previous,
  ) {
    String key(SavedMoveReview r) => '${r.ply}|${r.fenBefore}|${r.playedMove}';
    final clocks = {for (final r in previous) key(r): r.clockSecondsBefore};
    return incoming.map((r) {
      final clock = r.clockSecondsBefore ?? clocks[key(r)];
      return clock == r.clockSecondsBefore
          ? r
          : SavedMoveReview.fromJson({
              ...r.toJson(),
              'clockSecondsBefore': clock,
            });
    }).toList();
  }

  factory SavedMoveReview.fromJson(Map<String, dynamic> json) {
    return SavedMoveReview(
      ply: (json['ply'] as num?)?.toInt() ?? 0,
      fenBefore: json['fenBefore'] as String? ?? '',
      playedMove: json['playedMove'] as String? ?? '',
      bestMove: json['bestMove'] as String? ?? '',
      classification: json['classification'] as String? ?? 'Unreviewed',
      coachingTheme: json['coachingTheme'] as String? ?? 'calculation',
      clockSecondsBefore: (json['clockSecondsBefore'] as num?)?.toInt(),
      centipawnLoss: (json['centipawnLoss'] as num?)?.toInt() ?? 0,
      evaluationBeforeCp: (json['evaluationBeforeCp'] as num?)?.toInt(),
      evaluationAfterCp: (json['evaluationAfterCp'] as num?)?.toInt(),
      mateBefore: (json['mateBefore'] as num?)?.toInt(),
      mateAfter: (json['mateAfter'] as num?)?.toInt(),
      opponentThreat: json['opponentThreat'] as String? ?? '',
      explanation: json['explanation'] as String? ?? '',
      principalVariation:
          (json['principalVariation'] as List<dynamic>? ?? <dynamic>[])
              .whereType<String>()
              .toList(growable: false),
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'ply': ply,
    'fenBefore': fenBefore,
    'playedMove': playedMove,
    'bestMove': bestMove,
    'classification': classification,
    'coachingTheme': coachingTheme,
    'clockSecondsBefore': clockSecondsBefore,
    'centipawnLoss': centipawnLoss,
    'evaluationBeforeCp': evaluationBeforeCp,
    'evaluationAfterCp': evaluationAfterCp,
    'mateBefore': mateBefore,
    'mateAfter': mateAfter,
    'opponentThreat': opponentThreat,
    'explanation': explanation,
    'principalVariation': principalVariation,
  };
}

class SavedGameRecord {
  const SavedGameRecord({
    required this.mode,
    required this.result,
    required this.detail,
    required this.moves,
    required this.playedAt,
    required this.whitePlayer,
    required this.blackPlayer,
    this.onlineMatchId,
    this.playerOutcome,
    this.playerSide,
    this.reviewScope = 'player',
    this.moveReviews = const <SavedMoveReview>[],
    this.cloudAnalysisJobId,
    this.cloudAnalysisStatus,
    this.openingEco,
    this.openingName,
    this.bookPlies = 0,
    this.firstDeviationPly,
    this.initialFen,
  });

  final String mode;
  final String result;
  final String detail;
  final List<String> moves;
  final DateTime playedAt;
  final String whitePlayer;
  final String blackPlayer;
  final String? onlineMatchId;
  final String? playerOutcome;

  /// The imported account's colour: `white` or `black`.
  final String? playerSide;

  /// Review target: `player`, `opponent`, or `both`.
  final String reviewScope;
  final List<SavedMoveReview> moveReviews;
  final String? cloudAnalysisJobId;
  final String? cloudAnalysisStatus;
  final String? openingEco;
  final String? openingName;
  final int bookPlies;
  final int? firstDeviationPly;
  final String? initialFen;

  factory SavedGameRecord.fromJson(Map<String, dynamic> json) {
    return SavedGameRecord(
      mode: json['mode'] as String? ?? 'Game',
      result: json['result'] as String? ?? 'Game complete',
      detail: json['detail'] as String? ?? 'Game complete',
      moves: (json['moves'] as List<dynamic>? ?? <dynamic>[])
          .whereType<String>()
          .toList(growable: false),
      playedAt:
          DateTime.tryParse(json['playedAt'] as String? ?? '') ??
          DateTime.now(),
      whitePlayer: json['whitePlayer'] as String? ?? 'White',
      blackPlayer: json['blackPlayer'] as String? ?? 'Black',
      onlineMatchId: json['onlineMatchId'] as String?,
      playerOutcome: json['playerOutcome'] as String?,
      playerSide: json['playerSide'] as String?,
      reviewScope: json['reviewScope'] as String? ?? 'player',
      cloudAnalysisJobId: json['cloudAnalysisJobId'] as String?,
      cloudAnalysisStatus: json['cloudAnalysisStatus'] as String?,
      openingEco: json['openingEco'] as String?,
      openingName: json['openingName'] as String?,
      bookPlies: (json['bookPlies'] as num?)?.toInt() ?? 0,
      firstDeviationPly: (json['firstDeviationPly'] as num?)?.toInt(),
      initialFen: json['initialFen'] as String?,
      moveReviews: (json['moveReviews'] as List<dynamic>? ?? <dynamic>[])
          .whereType<Map<String, dynamic>>()
          .map(SavedMoveReview.fromJson)
          .toList(growable: false),
    );
  }

  Map<String, dynamic> toJson({List<SavedMoveReview>? reviews}) =>
      <String, dynamic>{
        'mode': mode,
        'result': result,
        'detail': detail,
        'moves': moves,
        'playedAt': playedAt.toUtc().toIso8601String(),
        'whitePlayer': whitePlayer,
        'blackPlayer': blackPlayer,
        if (onlineMatchId != null) 'onlineMatchId': onlineMatchId,
        'playerOutcome': playerOutcome,
        'playerSide': playerSide,
        'reviewScope': reviewScope,
        'cloudAnalysisJobId': cloudAnalysisJobId,
        'cloudAnalysisStatus': cloudAnalysisStatus,
        'openingEco': openingEco,
        'openingName': openingName,
        'bookPlies': bookPlies,
        'firstDeviationPly': firstDeviationPly,
        'initialFen': initialFen,
        'moveReviews': (reviews ?? moveReviews)
            .map((SavedMoveReview review) => review.toJson())
            .toList(growable: false),
      };

  String get summary => '$whitePlayer vs $blackPlayer';
}

class LocalGameStats {
  const LocalGameStats({
    required this.gamesPlayed,
    required this.wins,
    required this.draws,
    required this.losses,
    required this.dailySolved,
    required this.puzzlesSolved,
    required this.dailyStreak,
  });

  final int gamesPlayed;
  final int wins;
  final int draws;
  final int losses;
  final int dailySolved;
  final int puzzlesSolved;
  final int dailyStreak;

  int get winRate => wins + draws + losses == 0
      ? 0
      : ((wins / (wins + draws + losses)) * 100).round();
}

String playerOutcomeForResult(
  String result, {
  required bool humanPlaysWhite,
  required bool tracksPlayer,
}) {
  if (!tracksPlayer) return 'untracked';
  final String normalized = result.toLowerCase();
  if (normalized.contains('draw') || normalized.contains('stalemate')) {
    return 'draw';
  }
  if (normalized.contains('challenge complete') ||
      normalized.contains('puzzle complete') ||
      normalized.contains('you win') ||
      normalized.contains('victory')) {
    return 'win';
  }
  if (normalized.contains('challenge missed') ||
      normalized.contains('opponent wins') ||
      normalized.contains('defeat')) {
    return 'loss';
  }
  if (normalized.contains('white wins')) {
    return humanPlaysWhite ? 'win' : 'loss';
  }
  if (normalized.contains('black wins')) {
    return humanPlaysWhite ? 'loss' : 'win';
  }
  return 'untracked';
}

int dailyStreakAfterCompletion({
  required int currentStreak,
  required DateTime? previousCompletion,
  required DateTime completion,
}) {
  if (previousCompletion == null) return 1;
  final DateTime previousDay = DateTime.utc(
    previousCompletion.toUtc().year,
    previousCompletion.toUtc().month,
    previousCompletion.toUtc().day,
  );
  final DateTime completionDay = DateTime.utc(
    completion.toUtc().year,
    completion.toUtc().month,
    completion.toUtc().day,
  );
  final int elapsedDays = completionDay.difference(previousDay).inDays;
  if (elapsedDays <= 0) {
    return currentStreak.clamp(1, 1 << 30).toInt();
  }
  if (elapsedDays == 1) return currentStreak + 1;
  return 1;
}

/// Daily puzzle calendar is UTC, matching the server and all signed-in devices.
DateTime dailyPuzzleDay(DateTime time) {
  final utc = time.toUtc();
  return DateTime.utc(utc.year, utc.month, utc.day);
}

Duration dailyPuzzleTimeRemaining(DateTime now) =>
    dailyPuzzleDay(now).add(const Duration(days: 1)).difference(now.toUtc());

int dailyPuzzleRewardCoins(int streak) =>
    streak <= 0 ? 0 : 10 + ((streak - 1) % 7) * 5;

int dailyPuzzleStreakFromIds(Iterable<String> ids, DateTime now) {
  final today = dailyPuzzleDay(now);
  final days = ids
      .map(
        (id) => id.length >= 10 ? DateTime.tryParse(id.substring(0, 10)) : null,
      )
      .whereType<DateTime>()
      .map((d) => DateTime.utc(d.year, d.month, d.day))
      .where((d) => !d.isAfter(today))
      .toSet();
  var day = days.contains(today)
      ? today
      : today.subtract(const Duration(days: 1));
  var streak = 0;
  while (days.contains(day)) {
    streak++;
    day = day.subtract(const Duration(days: 1));
  }
  return streak;
}

/// Longest consecutive daily-challenge run in the account's synced history.
/// The completed challenge IDs are already persisted locally and merged with
/// cloud progress, so this remains consistent across mobile and web devices.
int dailyPuzzleBestStreakFromIds(Iterable<String> ids, DateTime now) {
  final DateTime today = dailyPuzzleDay(now);
  final Set<int> days = ids
      .map(
        (String id) =>
            id.length >= 10 ? DateTime.tryParse(id.substring(0, 10)) : null,
      )
      .whereType<DateTime>()
      .map((DateTime date) => DateTime.utc(date.year, date.month, date.day))
      .where((DateTime date) => !date.isAfter(today))
      .map(
        (DateTime date) =>
            date.millisecondsSinceEpoch ~/ Duration.millisecondsPerDay,
      )
      .toSet();
  if (days.isEmpty) return 0;

  final List<int> sortedDays = days.toList()..sort();
  var best = 1;
  var current = 1;
  for (var index = 1; index < sortedDays.length; index++) {
    if (sortedDays[index] == sortedDays[index - 1] + 1) {
      current++;
      if (current > best) best = current;
    } else {
      current = 1;
    }
  }
  return best;
}

int dailyStreakBonusCoins(int streak) => (streak.clamp(0, 3650) ~/ 7) * 100;

/// Local activity estimate only; the server wallet is authoritative for credit.
int dailyPuzzleActivityCoins(Iterable<String> ids, DateTime now) {
  final dated = <DateTime, bool>{};
  for (final id in ids) {
    if (id.length < 10) continue;
    final date = DateTime.tryParse(id.substring(0, 10));
    if (date == null) continue;
    final day = DateTime.utc(date.year, date.month, date.day);
    if (day.isAfter(dailyPuzzleDay(now))) continue;
    dated[day] = (dated[day] ?? false) || id.contains('-v8-');
  }
  final days = dated.keys.toList()..sort();
  DateTime? previous;
  var streak = 0, total = 0;
  for (final day in days) {
    streak = previous != null && day.difference(previous).inDays == 1
        ? streak + 1
        : 1;
    total += dated[day]! ? dailyPuzzleRewardCoins(streak) : 35;
    previous = day;
  }
  return total;
}

class RewardBadge {
  const RewardBadge({
    required this.code,
    required this.title,
    required this.description,
    required this.icon,
    required this.unlocked,
    required this.progress,
    required this.target,
    required this.rewardCoins,
  });

  final String code;
  final String title;
  final String description;
  final String icon;
  final bool unlocked;
  final int progress;
  final int target;
  final int rewardCoins;

  double get completion => (progress / target).clamp(0, 1).toDouble();
}

class RewardSnapshot {
  const RewardSnapshot({
    required this.xp,
    required this.coins,
    required this.level,
    required this.levelProgress,
    required this.streak,
    required this.badges,
  });

  final int xp;
  final int coins;
  final int level;
  final double levelProgress;
  final int streak;
  final List<RewardBadge> badges;

  int get unlockedBadges =>
      badges.where((RewardBadge badge) => badge.unlocked).length;

  int get nextLevelXp => level * 120;
}

class LocalGameArchive {
  LocalGameArchive._();

  static const Duration dailyChallengeLockDuration = Duration(hours: 24);
  static const FlutterSecureStorage _storage = FlutterSecureStorage();
  static const String _completedDailyKey =
      'chessverse_completed_daily_challenges';
  static const String _lastDailyCompletionKey =
      'chessverse_last_daily_completion_utc';
  static const String _dailyAttemptStartedKey = 'chessverse_daily_attempt_started_utc';
  static const String _dailyProofKey = 'chessverse_daily_proofs_v1';
  static final Map<String, List<String>> _dailyProofs = {};
  static const String _dailyStreakKey = 'chessverse_daily_streak';
  static const String _completedPuzzlesKey =
      'chessverse_completed_independent_puzzles';
  static const String _profileCountryKey = 'chessverse_profile_country';
  static const String _profileLevelKey = 'chessverse_profile_level';
  static const String _profileAvatarKey = 'chessverse_profile_avatar';
  static const String _profileUsernameKey = 'chessverse_profile_username';
  static const String _profileUpdatedAtKey = 'chessverse_profile_updated_at';
  static const String _savedGamesKey = 'chessverse_saved_games_v1';
  static const String _activeIdentityKey =
      'chessverse_active_archive_identity_v2';
  static final List<SavedGameRecord> _games = <SavedGameRecord>[];
  static final Map<String, int> _cloudWeaknessScores = <String, int>{};
  static final Set<String> _completedDailyChallengeIds = <String>{};
  static final Set<String> _completedPuzzleIds = <String>{};
  static final Set<String> _completedAcademyLessonIds = <String>{};
  static DateTime? _lastDailyCompletedAt;
  static DateTime? _dailyAttemptStartedAt;
  static int _dailySolved = 0;
  static int _puzzlesSolved = 0;
  static int _dailyStreak = 0;
  static String _profileCountry = 'India';
  static String? _profileUsername;
  static int _profileLevel = 0;
  static int _profileAvatar = 0;
  static DateTime? _profileUpdatedAt;
  static Future<void> Function()? onCloudRelevantChange;
  static final ValueNotifier<int> activityRevision = ValueNotifier<int>(0);
  static bool _mergingCloud = false;

  static List<SavedGameRecord> get games =>
      List<SavedGameRecord>.unmodifiable(_games);

  static bool isPuzzleSession(SavedGameRecord game) =>
      game.mode.trim().toLowerCase() == 'puzzle academy';

  /// Older daily challenges saved moves without their custom starting board.
  /// Replaying these from the normal army invents a game that never happened.
  static bool excludeFromSavedGames(SavedGameRecord game) {
    if (isPuzzleSession(game)) return true;
    final mode = game.mode.trim().toLowerCase();
    if (mode != 'daily checkmate' && mode != 'daily challenge') return false;
    final placement = game.initialFen?.trim().split(' ').first;
    return placement == null ||
        placement.isEmpty ||
        placement == 'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR';
  }

  static Map<String, int> get cloudWeaknessScores =>
      Map<String, int>.unmodifiable(_cloudWeaknessScores);

  static int get bestDailyStreak =>
      dailyPuzzleBestStreakFromIds(_completedDailyChallengeIds, DateTime.now());

  static Future<void> init() async {
    _resetMemory();
    final generation = _archiveGeneration;
    const keys = [
      _savedGamesKey,
      _completedDailyKey,
      _lastDailyCompletionKey,
      _dailyAttemptStartedKey,
      _dailyStreakKey,
      _dailyProofKey,
      _completedPuzzlesKey,
      _profileCountryKey,
      _profileUsernameKey,
      _profileLevelKey,
      _profileAvatarKey,
      _profileUpdatedAtKey,
    ];
    final values = <String, String?>{};
    // Initialise browser storage once before overlapping independent reads.
    // Keep the native keystore and standalone site on their existing path.
    const portal = kIsWeb && bool.fromEnvironment('ZOKO_PREVIEW');
    for (var i = 0; i < keys.length;) {
      if (!portal || i == 0) {
        final key = keys[i++];
        values[key] = await _storage.read(key: key);
      } else {
        final batch = keys.skip(i).take(4);
        final entries = await Future.wait(batch.map((key) async =>
            MapEntry(key, await _storage.read(key: key))));
        values.addEntries(entries);
        i += entries.length;
      }
      if (generation != _archiveGeneration) return;
    }
    final String? savedGamesRaw = values[_savedGamesKey];
    if (savedGamesRaw != null && savedGamesRaw.trim().isNotEmpty) {
      try {
        final List<SavedGameRecord> decoded = await compute(
          _decodeArchive,
          savedGamesRaw,
        );
        if (generation != _archiveGeneration) return;
        _games
          ..clear()
          ..addAll(decoded)
          // Puzzle attempts are practice activity, not reviewable saved games.
          ..removeWhere(excludeFromSavedGames);
        // Avoid encrypting and rewriting an unchanged archive on every launch.
        if (decoded.any(excludeFromSavedGames)) {
          unawaited(_persistGames());
        }
      } on Object {
        if (generation != _archiveGeneration) return;
        // Ignore a legacy or partially written archive and start clean.
        _games.clear();
        _dailyProofs.clear();
      }
    }
    final String? raw = values[_completedDailyKey];
    if (raw != null && raw.trim().isNotEmpty) {
      _completedDailyChallengeIds.addAll(
        raw
            .split(',')
            .map((String id) => id.trim())
            .where((String id) => id.isNotEmpty),
      );
      _dailySolved = _completedDailyChallengeIds.length;
    }
    final String? completionRaw = values[_lastDailyCompletionKey];
    _dailyAttemptStartedAt =
        DateTime.tryParse(values[_dailyAttemptStartedKey] ?? '')?.toUtc();
    _lastDailyCompletedAt = completionRaw == null
        ? null
        : DateTime.tryParse(completionRaw)?.toUtc();
    final proofRaw = values[_dailyProofKey];
    if (proofRaw != null) {
      try {
        final decoded = jsonDecode(proofRaw) as Map<String, dynamic>;
        decoded.forEach((key, value) {
          if (value is List) {
            _dailyProofs[key] = value.whereType<String>().toList();
          }
        });
      } catch (_) {
        /* A corrupt pending proof must not prevent archive loading. */
      }
    }
    _dailyStreak = int.tryParse(values[_dailyStreakKey] ?? '') ?? 0;
    final String? puzzlesRaw = values[_completedPuzzlesKey];
    if (puzzlesRaw != null && puzzlesRaw.trim().isNotEmpty) {
      _completedPuzzleIds.addAll(
        puzzlesRaw
            .split(',')
            .map((String id) => id.trim())
            .where((String id) => id.isNotEmpty),
      );
      _puzzlesSolved = _completedPuzzleIds.length;
    }
    _profileCountry = values[_profileCountryKey] ?? _profileCountry;
    _profileUsername = values[_profileUsernameKey];
    _profileLevel = int.tryParse(values[_profileLevelKey] ?? '') ?? 0;
    _profileAvatar = int.tryParse(values[_profileAvatarKey] ?? '') ?? 0;
    _profileUpdatedAt = DateTime.tryParse(values[_profileUpdatedAtKey] ?? '')
        ?.toUtc();
  }

  /// Prevents games, rewards and puzzle completion from one account being
  /// shown or uploaded for another account on the same device.
  ///
  /// The cloud remains the durable source for signed-in/guest progress. When
  /// the authenticated identity changes we discard the old device cache
  /// before the new identity is merged from the server.
  static Future<bool> hasActiveIdentity(String identity) async =>
      await _storage.read(key: _activeIdentityKey) ==
      identity.trim().toLowerCase();

  /// Only call after the server confirms that Google upgraded the SAME player.
  /// A login to a different existing account must use activateIdentity instead.
  static Future<void> upgradeGuestIdentity(String previous, String next) async {
    if (!await hasActiveIdentity(previous)) {
      await activateIdentity(next);
      return;
    }
    await _storage.write(
      key: _activeIdentityKey,
      value: next.trim().toLowerCase(),
    );
    activityRevision.value++;
  }

  static Future<void> activateIdentity(String identity) async {
    final String normalized = identity.trim().toLowerCase();
    final String? active = await _storage.read(key: _activeIdentityKey);
    if (active == normalized) return;

    _resetMemory();
    await Future.wait(<Future<void>>[
      for (final String key in <String>[
        _completedDailyKey,
        _lastDailyCompletionKey,
        _dailyAttemptStartedKey,
        _dailyStreakKey,
        _dailyProofKey,
        _completedPuzzlesKey,
        _profileCountryKey,
        _profileLevelKey,
        _profileAvatarKey,
        _profileUsernameKey,
        _profileUpdatedAtKey,
        _savedGamesKey,
      ])
        _storage.delete(key: key),
      _storage.write(key: _activeIdentityKey, value: normalized),
    ]);
    activityRevision.value++;
  }

  static void _resetMemory() {
    _archiveGeneration++;
    _games.clear();
    _dailyProofs.clear();
    _cloudWeaknessScores.clear();
    _completedDailyChallengeIds.clear();
    _completedPuzzleIds.clear();
    _completedAcademyLessonIds.clear();
    _lastDailyCompletedAt = null;
    _dailyAttemptStartedAt = null;
    _dailySolved = 0;
    _puzzlesSolved = 0;
    _dailyStreak = 0;
    _profileCountry = 'India';
    _profileUsername = null;
    _profileLevel = 0;
    _profileAvatar = 0;
    _profileUpdatedAt = null;
  }

  static bool addGame(SavedGameRecord record) {
    if (excludeFromSavedGames(record)) return false;
    if (record.onlineMatchId != null &&
        _games.any((game) => game.onlineMatchId == record.onlineMatchId)) {
      return false;
    }
    _games.insert(0, record);
    unawaited(_persistGames());
    _notifyCloudChange();
    return true;
  }

  static void removeGame(SavedGameRecord record) {
    if (!_games.remove(record)) return;
    unawaited(_persistGames());
    activityRevision.value++;
    _notifyCloudChange();
  }

  static int removeImportedGames() {
    final int before = _games.length;
    _games.removeWhere(
      (SavedGameRecord game) => game.mode.startsWith('Imported '),
    );
    final int removed = before - _games.length;
    if (removed == 0) return 0;
    unawaited(_persistGames());
    activityRevision.value++;
    _notifyCloudChange();
    return removed;
  }

  /// Keeps late Stockfish responses durable when a game ends before the
  /// network analysis request completes.
  static void updateLatestGameReviews(List<SavedMoveReview> reviews) {
    if (_games.isEmpty) return;
    final SavedGameRecord current = _games.first;
    if (current.cloudAnalysisStatus == 'COMPLETED') return;
    _games[0] = SavedGameRecord(
      onlineMatchId: current.onlineMatchId,
      mode: current.mode,
      result: current.result,
      detail: current.detail,
      moves: current.moves,
      playedAt: current.playedAt,
      whitePlayer: current.whitePlayer,
      blackPlayer: current.blackPlayer,
      playerOutcome: current.playerOutcome,
      playerSide: current.playerSide,
      reviewScope: current.reviewScope,
      cloudAnalysisJobId: current.cloudAnalysisJobId,
      cloudAnalysisStatus: current.cloudAnalysisStatus,
      openingEco: current.openingEco,
      openingName: current.openingName,
      bookPlies: current.bookPlies,
      firstDeviationPly: current.firstDeviationPly,
      initialFen: current.initialFen,
      moveReviews: SavedMoveReview.retainRecordedClocks(
        reviews,
        current.moveReviews,
      )..sort((SavedMoveReview a, SavedMoveReview b) => a.ply - b.ply),
    );
    unawaited(_persistGames());
    activityRevision.value++;
  }

  static void updateCloudAnalysisForGame({
    required DateTime playedAt,
    required String jobId,
    required String status,
    List<SavedMoveReview>? reviews,
    String? openingEco,
    String? openingName,
    int? bookPlies,
    int? firstDeviationPly,
  }) {
    final int index = _games.indexWhere(
      (SavedGameRecord game) =>
          game.playedAt.toUtc() == playedAt.toUtc() ||
          game.cloudAnalysisJobId == jobId,
    );
    if (index < 0) return;
    final SavedGameRecord current = _games[index];
    _games[index] = SavedGameRecord(
      onlineMatchId: current.onlineMatchId,
      mode: current.mode,
      result: current.result,
      detail: current.detail,
      moves: current.moves,
      playedAt: current.playedAt,
      whitePlayer: current.whitePlayer,
      blackPlayer: current.blackPlayer,
      playerOutcome: current.playerOutcome,
      playerSide: current.playerSide,
      reviewScope: current.reviewScope,
      cloudAnalysisJobId: jobId,
      cloudAnalysisStatus: status,
      openingEco: openingEco ?? current.openingEco,
      openingName: openingName ?? current.openingName,
      bookPlies: bookPlies ?? current.bookPlies,
      firstDeviationPly: firstDeviationPly ?? current.firstDeviationPly,
      initialFen: current.initialFen,
      moveReviews: reviews == null
          ? current.moveReviews
          : SavedMoveReview.retainRecordedClocks(reviews, current.moveReviews),
    );
    unawaited(_persistGames());
    activityRevision.value++;
  }

  static int _archiveGeneration = 0;
  static int _persistRevision = 0;

  static Future<void> _persistGames() async {
    final generation = _archiveGeneration;
    final revision = ++_persistRevision;
    final snapshot = List<SavedGameRecord>.of(_games, growable: false);
    final encoded = await compute(_encodeArchive, snapshot);
    if (generation != _archiveGeneration || revision != _persistRevision) {
      return;
    }
    await _storage.write(key: _savedGamesKey, value: encoded);
  }

  /// Merge restored positions without duplicating a game or replacing newer
  /// local analysis. The caller verifies the authenticated account first.
  static Future<void> restoreMistakeGames(
    String identity,
    Iterable<SavedGameRecord> restored,
  ) async {
    final generation = _archiveGeneration;
    if (!await hasActiveIdentity(identity) ||
        generation != _archiveGeneration) {
      return;
    }
    var changed = false;
    for (final game in restored) {
      if (excludeFromSavedGames(game)) continue;
      final index = _games.indexWhere(
        (local) =>
            local.playedAt.isAtSameMomentAs(game.playedAt) ||
            (game.onlineMatchId != null &&
                local.onlineMatchId == game.onlineMatchId),
      );
      if (index < 0) {
        _games.add(game);
        changed = true;
      } else {
        final local = _games[index];
        final missing = game.moveReviews
            .where(
              (review) => !local.moveReviews.any(
                (existing) => existing.ply == review.ply,
              ),
            )
            .toList();
        if (missing.isEmpty) continue;
        _games[index] = SavedGameRecord.fromJson({
          ...local.toJson(),
          'moveReviews': [
            ...local.moveReviews,
            ...missing,
          ].map((review) => review.toJson()).toList(),
        });
        changed = true;
      }
    }
    if (!changed) return;
    _games.sort((a, b) => b.playedAt.compareTo(a.playedAt));
    await _persistGames();
    activityRevision.value++;
  }

  static bool isDailyChallengeComplete(String challengeId) {
    return isDailyChallengeLocked ||
        _completedDailyChallengeIds.contains(challengeId);
  }

  static bool get isDailyChallengeLocked {
    return isDailyChallengeLockedAt(DateTime.now());
  }

  static bool isDailyChallengeLockedAt(DateTime now) {
    if (dailyAttemptRemainingAt(now) == null) return false;
    if (_dailyWindowStart != _dailyAttemptStartedAt) return true;
    final String date = dailyPuzzleDateForAttempt(now)
        .toIso8601String()
        .substring(0, 10);
    return _completedDailyChallengeIds.any((id) => id.startsWith('$date-'));
  }

  static DateTime? get _dailyWindowStart {
    final start = _dailyAttemptStartedAt;
    final completed = _lastDailyCompletedAt;
    // Legacy progress and synced completions may only have the solve time.
    // Keep the known opening time whenever it contains the completion.
    if (completed != null &&
        (start == null ||
            !completed.isBefore(start.add(dailyChallengeLockDuration)))) {
      return completed;
    }
    return start;
  }

  static Duration? dailyAttemptRemainingAt(DateTime now) {
    final DateTime? start = _dailyWindowStart;
    if (start == null || start.isAfter(now)) return null;
    final Duration remaining =
        start.add(dailyChallengeLockDuration).difference(now);
    return remaining > Duration.zero ? remaining : null;
  }

  static DateTime dailyPuzzleDateForAttempt(DateTime now) => dailyPuzzleDay(
    dailyAttemptRemainingAt(now) == null ? now : _dailyWindowStart!,
  );

  /// Called only when the playable board opens, including an explicit restart.
  static void beginDailyPuzzleAttempt({DateTime? now}) {
    final DateTime opened = (now ?? DateTime.now()).toUtc();
    if (dailyAttemptRemainingAt(opened) != null ||
        isDailyChallengeLockedAt(opened)) {
      return;
    }
    _dailyAttemptStartedAt = opened;
    unawaited(
      _storage.write(key: _dailyAttemptStartedKey, value: opened.toIso8601String()),
    );
  }

  static int dailyStreakAt(DateTime now) =>
      dailyPuzzleStreakFromIds(_completedDailyChallengeIds, dailyPuzzleDateForAttempt(now));

  /// UTC calendar days with a completed daily challenge in the current week.
  static Set<DateTime> completedDailyChallengeDaysThisWeek(DateTime anchor) {
    final DateTime today = dailyPuzzleDay(anchor);
    final DateTime monday = today.subtract(Duration(days: today.weekday - 1));
    return Set<DateTime>.unmodifiable(
      _completedDailyChallengeIds
          .map(
            (String id) => id.length >= 10
                ? DateTime.tryParse(id.substring(0, 10))
                : null,
          )
          .whereType<DateTime>()
          // The ID contains a UTC calendar date, with no time or offset.
          .map((DateTime date) => DateTime.utc(date.year, date.month, date.day))
          .where(
            (DateTime day) => !day.isBefore(monday) && !day.isAfter(today),
          ),
    );
  }

  static Duration get dailyChallengeRemaining =>
      dailyChallengeRemainingAt(DateTime.now());

  static Duration dailyChallengeRemainingAt(DateTime now) {
    if (!isDailyChallengeLockedAt(now)) return Duration.zero;
    return dailyAttemptRemainingAt(now) ?? Duration.zero;
  }

  static void markDailyChallengeComplete(
    String challengeId, {
    List<String> moves = const [],
  }) {
    if (isDailyChallengeLocked) return;
    if (moves.isNotEmpty) {
      _dailyProofs[challengeId] = moves
          .map((m) => m.replaceAll(' x ', '').trim().toLowerCase())
          .toList();
      final keys = _dailyProofs.keys.toList()..sort();
      for (final key in keys.take((keys.length - 7).clamp(0, 7))) {
        _dailyProofs.remove(key);
      }
      unawaited(
        _storage.write(key: _dailyProofKey, value: jsonEncode(_dailyProofs)),
      );
    }
    if (_completedDailyChallengeIds.add(challengeId)) {
      _dailySolved++;
      final DateTime now = DateTime.now().toUtc();
      _dailyStreak = dailyPuzzleStreakFromIds(_completedDailyChallengeIds, now);
      unawaited(
        _storage.write(
          key: _completedDailyKey,
          value: _completedDailyChallengeIds.join(','),
        ),
      );
      unawaited(_storage.write(key: _dailyStreakKey, value: '$_dailyStreak'));
    }
    _lastDailyCompletedAt = DateTime.now().toUtc();
    unawaited(
      _storage.write(
        key: _lastDailyCompletionKey,
        value: _lastDailyCompletedAt!.toIso8601String(),
      ),
    );
    _notifyCloudChange();
  }

  static Set<String> get completedPuzzleIds =>
      Set<String>.unmodifiable(_completedPuzzleIds);

  static Set<String> get completedAcademyLessonIds =>
      Set<String>.unmodifiable(_completedAcademyLessonIds);

  static void replaceAcademyLessonProgress(
    Iterable<String> lessonIds, {
    bool notify = false,
  }) {
    _completedAcademyLessonIds
      ..clear()
      ..addAll(lessonIds.where((String id) => id.isNotEmpty));
    if (notify) _notifyCloudChange();
  }

  static void markAcademyLessonComplete(String lessonId) {
    if (_completedAcademyLessonIds.add(lessonId)) _notifyCloudChange();
  }

  static void clearAccountScopedCloudState() {
    _resetMemory();
    activityRevision.value++;
  }

  /// Removes all cached player data from this device during logout. The
  /// installation identifier is intentionally owned by AuthSessionStore and
  /// retained so an unsecured guest can resume on the same installation.
  static Future<void> clearDeviceUserData() async {
    _resetMemory();
    await Future.wait(<Future<void>>[
      for (final String key in <String>[
        _completedDailyKey,
        _lastDailyCompletionKey,
        _dailyAttemptStartedKey,
        _dailyStreakKey,
        _dailyProofKey,
        _completedPuzzlesKey,
        _profileCountryKey,
        _profileLevelKey,
        _profileAvatarKey,
        _profileUsernameKey,
        _profileUpdatedAtKey,
        _savedGamesKey,
        _activeIdentityKey,
      ])
        _storage.delete(key: key),
    ]);
    activityRevision.value++;
  }

  static String get profileCountry => _profileCountry;
  static String? get profileUsername => _profileUsername;
  static int get profileLevel => _profileLevel.clamp(0, 4);
  static int get profileAvatar => _profileAvatar.clamp(0, 5);

  static void savePlayerProfile({
    required String username,
    required String country,
    required int level,
    required int avatar,
  }) {
    _profileUsername = username.trim();
    _profileCountry = country;
    _profileLevel = level.clamp(0, 4);
    _profileAvatar = avatar.clamp(0, 5);
    _profileUpdatedAt = DateTime.now().toUtc();
    unawaited(
      Future.wait(<Future<void>>[
        _storage.write(key: _profileUsernameKey, value: _profileUsername),
        _storage.write(key: _profileCountryKey, value: _profileCountry),
        _storage.write(key: _profileLevelKey, value: '$_profileLevel'),
        _storage.write(key: _profileAvatarKey, value: '$_profileAvatar'),
        _storage.write(
          key: _profileUpdatedAtKey,
          value: _profileUpdatedAt!.toIso8601String(),
        ),
      ]),
    );
    _notifyCloudChange();
  }

  static bool isPuzzleComplete(String puzzleId) {
    return _completedPuzzleIds.contains(puzzleId);
  }

  static int puzzleSolvedCount(String difficulty) {
    return _completedPuzzleIds
        .where((String id) => id.startsWith('$difficulty-'))
        .length;
  }

  static void markPuzzleSolved(String puzzleId) {
    if (!_completedPuzzleIds.add(puzzleId)) {
      return;
    }
    _puzzlesSolved = _completedPuzzleIds.length;
    unawaited(
      _storage.write(
        key: _completedPuzzlesKey,
        value: _completedPuzzleIds.join(','),
      ),
    );
    _notifyCloudChange();
  }

  static Map<String, dynamic> cloudSnapshot() {
    final Map<String, int> weaknesses = _localWeaknessScores();
    return <String, dynamic>{
      'profileUsername': _profileUsername,
      'country': _profileCountry,
      'chessLevel': _profileLevel,
      'avatar': _profileAvatar,
      'profileUpdatedAt': _profileUpdatedAt?.toIso8601String(),
      'dailyStreak': _dailyStreak,
      'dailyCompletionMoves': _dailyProofs,
      'openingWeakness': weaknesses['opening'] ?? 0,
      'kingSafetyWeakness': weaknesses['kingSafety'] ?? 0,
      'hangingPiecesWeakness': weaknesses['hangingPieces'] ?? 0,
      'missedCapturesWeakness': weaknesses['missedCaptures'] ?? 0,
      'timeManagementWeakness': weaknesses['timeManagement'] ?? 0,
      'endgameWeakness': weaknesses['endgame'] ?? 0,
      'lastDailyCompletedAt': _lastDailyCompletedAt?.toIso8601String(),
      'completedPuzzleIds': _completedPuzzleIds.toList()..sort(),
      'completedDailyChallengeIds': _completedDailyChallengeIds.toList()
        ..sort(),
      'completedAcademyLessonIds': _completedAcademyLessonIds.toList()..sort(),
    };
  }

  static Map<String, int> _localWeaknessScores() {
    final Map<String, int> scores = <String, int>{
      'opening': 0,
      'kingSafety': 0,
      'hangingPieces': 0,
      'missedCaptures': 0,
      'timeManagement': 0,
      'endgame': 0,
    };
    for (final SavedGameRecord game in _games.take(20)) {
      final bool loss =
          game.result.toLowerCase().contains('wins') &&
          !game.result.toLowerCase().startsWith('you');
      final bool castled = game.moves.any(
        (String move) => move.contains('O-O') || move.contains('0-0'),
      );
      final int captures = game.moves
          .where((String move) => move.contains('x'))
          .length;
      if (loss && game.moves.length < 24) {
        scores['opening'] = scores['opening']! + 3;
      }
      if (!castled && game.moves.length >= 12) {
        scores['kingSafety'] = scores['kingSafety']! + 2;
      }
      if (loss && captures >= 5) {
        scores['hangingPieces'] = scores['hangingPieces']! + 2;
      }
      if (captures < (game.moves.length / 10).floor()) {
        scores['missedCaptures'] = scores['missedCaptures']! + 1;
      }
      if (game.result.toLowerCase().contains('time')) {
        scores['timeManagement'] = scores['timeManagement']! + 4;
      }
      if (loss && game.moves.length >= 36) {
        scores['endgame'] = scores['endgame']! + 3;
      }
    }
    for (final MapEntry<String, int> remote in _cloudWeaknessScores.entries) {
      if ((scores[remote.key] ?? 0) < remote.value) {
        scores[remote.key] = remote.value;
      }
    }
    return scores;
  }

  static Future<void> mergeCloudSnapshot(Map<String, dynamic> cloud) async {
    final previousDailyCount = _completedDailyChallengeIds.length;
    final previousDailyCompletion = _lastDailyCompletedAt;
    _mergingCloud = true;
    try {
      final Iterable<dynamic> puzzles =
          cloud['completedPuzzleIds'] as Iterable<dynamic>? ??
          const <dynamic>[];
      final Iterable<dynamic> daily =
          cloud['completedDailyChallengeIds'] as Iterable<dynamic>? ??
          const <dynamic>[];
      final Iterable<dynamic> academy =
          cloud['completedAcademyLessonIds'] as Iterable<dynamic>? ??
          const <dynamic>[];
      _completedPuzzleIds.addAll(puzzles.whereType<String>());
      _completedDailyChallengeIds.addAll(daily.whereType<String>());
      _completedAcademyLessonIds.addAll(academy.whereType<String>());
      _puzzlesSolved = _completedPuzzleIds.length;
      _dailySolved = _completedDailyChallengeIds.length;
      _dailyStreak = dailyPuzzleStreakFromIds(
        _completedDailyChallengeIds,
        DateTime.now(),
      );
      for (final String key in <String>[
        'opening',
        'kingSafety',
        'hangingPieces',
        'missedCaptures',
        'timeManagement',
        'endgame',
      ]) {
        final String responseKey = '${key}Weakness';
        _cloudWeaknessScores[key] = mathMax(
          _cloudWeaknessScores[key] ?? 0,
          (cloud[responseKey] as num?)?.toInt() ?? 0,
        );
      }
      final DateTime? remoteDaily = DateTime.tryParse(
        cloud['lastDailyCompletedAt'] as String? ?? '',
      )?.toUtc();
      if (remoteDaily != null &&
          (_lastDailyCompletedAt == null ||
              remoteDaily.isAfter(_lastDailyCompletedAt!))) {
        _lastDailyCompletedAt = remoteDaily;
      }
      final DateTime? remoteProfileUpdatedAt = DateTime.tryParse(
        cloud['profileUpdatedAt'] as String? ?? '',
      )?.toUtc();
      if (remoteProfileUpdatedAt != null &&
          (_profileUpdatedAt == null ||
              remoteProfileUpdatedAt.isAfter(_profileUpdatedAt!))) {
        final String? remoteUsername = cloud['profileUsername'] as String?;
        if (remoteUsername != null && remoteUsername.trim().isNotEmpty) {
          _profileUsername = remoteUsername.trim();
        }
        final String? remoteCountry = cloud['country'] as String?;
        if (remoteCountry != null && remoteCountry.trim().isNotEmpty) {
          _profileCountry = remoteCountry.trim();
        }
        _profileLevel =
            ((cloud['chessLevel'] as num?)?.toInt() ?? _profileLevel).clamp(
              0,
              4,
            );
        _profileAvatar = ((cloud['avatar'] as num?)?.toInt() ?? _profileAvatar)
            .clamp(0, 5);
        _profileUpdatedAt = remoteProfileUpdatedAt;
      }
      await Future.wait(<Future<void>>[
        _storage.write(
          key: _completedPuzzlesKey,
          value: _completedPuzzleIds.join(','),
        ),
        _storage.write(
          key: _completedDailyKey,
          value: _completedDailyChallengeIds.join(','),
        ),
        _storage.write(key: _dailyStreakKey, value: '$_dailyStreak'),
        if (_lastDailyCompletedAt != null)
          _storage.write(
            key: _lastDailyCompletionKey,
            value: _lastDailyCompletedAt!.toIso8601String(),
          ),
        if (_profileUsername != null)
          _storage.write(key: _profileUsernameKey, value: _profileUsername),
        _storage.write(key: _profileCountryKey, value: _profileCountry),
        _storage.write(key: _profileLevelKey, value: '$_profileLevel'),
        _storage.write(key: _profileAvatarKey, value: '$_profileAvatar'),
        if (_profileUpdatedAt != null)
          _storage.write(
            key: _profileUpdatedAtKey,
            value: _profileUpdatedAt!.toIso8601String(),
          ),
      ]);
      if (previousDailyCount != _completedDailyChallengeIds.length ||
          previousDailyCompletion != _lastDailyCompletedAt) {
        activityRevision.value++;
      }
    } finally {
      _mergingCloud = false;
    }
  }

  static int mathMax(int left, int right) => left > right ? left : right;

  static void _notifyCloudChange() {
    activityRevision.value++;
    if (_mergingCloud) return;
    final Future<void> Function()? callback = onCloudRelevantChange;
    if (callback != null) unawaited(callback());
  }

  static LocalGameStats stats() {
    int wins = 0;
    int draws = 0;
    int losses = 0;
    for (final SavedGameRecord game in _games) {
      final String outcome =
          game.playerOutcome ??
          playerOutcomeForResult(
            game.result,
            humanPlaysWhite: true,
            tracksPlayer: true,
          );
      if (outcome == 'draw') {
        draws++;
      } else if (outcome == 'win') {
        wins++;
      } else if (outcome == 'loss') {
        losses++;
      }
    }
    return LocalGameStats(
      gamesPlayed: _games.length,
      wins: wins,
      draws: draws,
      losses: losses,
      dailySolved: _dailySolved,
      puzzlesSolved: _puzzlesSolved,
      dailyStreak: dailyStreakAt(DateTime.now()),
    );
  }

  static RewardSnapshot rewards() {
    final LocalGameStats localStats = stats();
    final int xp =
        (localStats.gamesPlayed * 25) +
        (localStats.wins * 45) +
        (localStats.draws * 15) +
        (localStats.dailySolved * 80) +
        (localStats.puzzlesSolved * 35) +
        (localStats.dailyStreak * 20);
    final int level = (xp ~/ 120) + 1;
    final int levelBase = (level - 1) * 120;
    final double progress = ((xp - levelBase) / 120).clamp(0, 1).toDouble();
    final int coins =
        (localStats.gamesPlayed * 8) +
        (localStats.wins * 18) +
        dailyPuzzleActivityCoins(_completedDailyChallengeIds, DateTime.now()) +
        (localStats.puzzlesSolved * 12);
    final int reviewedGames = _games
        .where((SavedGameRecord game) => game.moveReviews.isNotEmpty)
        .length;

    return RewardSnapshot(
      xp: xp,
      coins: coins,
      level: level,
      levelProgress: progress,
      streak: localStats.dailyStreak,
      badges: <RewardBadge>[
        RewardBadge(
          code: 'FIRST_MOVE',
          title: 'First Move',
          description: 'Finish your first ChessVerseAI match.',
          icon: '♟',
          unlocked: localStats.gamesPlayed >= 1,
          progress: localStats.gamesPlayed,
          target: 1,
          rewardCoins: 10,
        ),
        RewardBadge(
          code: 'TACTICAL_SPARK',
          title: 'Tactical Spark',
          description: 'Solve a daily checkmate.',
          icon: '🔥',
          unlocked: localStats.dailySolved >= 1,
          progress: localStats.dailySolved,
          target: 1,
          rewardCoins: 10,
        ),
        RewardBadge(
          code: 'WINNER_MINDSET',
          title: 'Winner Mindset',
          description: 'Win three local/AI games.',
          icon: '🏆',
          unlocked: localStats.wins >= 3,
          progress: localStats.wins,
          target: 3,
          rewardCoins: 25,
        ),
        RewardBadge(
          code: 'STUDY_STREAK',
          title: 'Study Streak',
          description: 'Build a 3-day ChessVerseAI streak.',
          icon: '⚡',
          unlocked: localStats.dailyStreak >= 3,
          progress: localStats.dailyStreak,
          target: 3,
          rewardCoins: 10,
        ),
        RewardBadge(
          code: 'GAME_DETECTIVE',
          title: 'Game Detective',
          description: 'Complete your first engine-reviewed game.',
          icon: '🔎',
          unlocked: reviewedGames >= 1,
          progress: reviewedGames,
          target: 1,
          rewardCoins: 10,
        ),
        RewardBadge(
          code: 'DEEP_ANALYST',
          title: 'Deep Analyst',
          description: 'Review five games with ChessVerseAI.',
          icon: '🧠',
          unlocked: reviewedGames >= 5,
          progress: reviewedGames,
          target: 5,
          rewardCoins: 25,
        ),
        RewardBadge(
          code: 'PUZZLE_HUNTER',
          title: 'Puzzle Hunter',
          description: 'Solve ten academy puzzles.',
          icon: '🧩',
          unlocked: localStats.puzzlesSolved >= 10,
          progress: localStats.puzzlesSolved,
          target: 10,
          rewardCoins: 25,
        ),
        RewardBadge(
          code: 'ARENA_REGULAR',
          title: 'Arena Regular',
          description: 'Finish twenty-five matches.',
          icon: '🎯',
          unlocked: localStats.gamesPlayed >= 25,
          progress: localStats.gamesPlayed,
          target: 25,
          rewardCoins: 50,
        ),
        RewardBadge(
          code: 'WINNING_HABIT',
          title: 'Winning Habit',
          description: 'Win ten tracked matches.',
          icon: '👑',
          unlocked: localStats.wins >= 10,
          progress: localStats.wins,
          target: 10,
          rewardCoins: 50,
        ),
        RewardBadge(
          code: 'CENTURY_CLUB',
          title: 'Century Club',
          description: 'Finish one hundred matches.',
          icon: '💯',
          unlocked: localStats.gamesPlayed >= 100,
          progress: localStats.gamesPlayed,
          target: 100,
          rewardCoins: 50,
        ),
      ],
    );
  }
}

List<SavedGameRecord> _decodeArchive(String raw) {
  final seenOnlineRecords = <String>{};
  return (jsonDecode(raw) as List<dynamic>)
      .whereType<Map<String, dynamic>>()
      .where(
        (row) =>
            row['mode'] != 'Online' || seenOnlineRecords.add(jsonEncode(row)),
      )
      .map(SavedGameRecord.fromJson)
      .toList(growable: false);
}

String _encodeArchive(List<SavedGameRecord> games) =>
    jsonEncode(games.map((game) => game.toJson()).toList(growable: false));
