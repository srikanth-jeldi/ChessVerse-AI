import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter/services.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

import '../academy_story_localizations.dart';
import '../app_language.dart';
import '../app_preferences.dart';
import '../diagnostics/app_diagnostics.dart';
import '../live_coach_localizations.dart';
import 'tournament_reminder_localizations.dart';
import 'pending_reminder_cleanup.dart';

enum NotificationDestination {
  inbox,
  dailyChallenge,
  dailyStreak,
  play,
  match,
  analysis,
}

@immutable
class NotificationOpenRequest {
  const NotificationOpenRequest({required this.actionType, this.actionId});

  final String actionType;
  final String? actionId;

  factory NotificationOpenRequest.fromData({
    String? actionType,
    String? actionId,
    String? fallbackType,
  }) {
    final String action = actionType?.trim() ?? '';
    final String id = actionId?.trim() ?? '';
    return NotificationOpenRequest(
      actionType: (action.isEmpty ? fallbackType?.trim() ?? '' : action)
          .toUpperCase(),
      actionId: id.isEmpty ? null : id,
    );
  }

  NotificationDestination? get destination => switch (actionType) {
    'NOTIFICATIONS' => NotificationDestination.inbox,
    'DAILY_PUZZLE' => NotificationDestination.dailyChallenge,
    'STREAK_MILESTONE' ||
    'STREAK_REMINDER' => NotificationDestination.dailyStreak,
    String action when action.startsWith('STREAK_REMINDER_DAY_') =>
      NotificationDestination.dailyStreak,
    'DAILY_GAME_REMINDER' => NotificationDestination.play,
    'MATCH' ||
    'TOURNAMENT_MATCH_READY' ||
    'CHALLENGE_ACCEPTED' => NotificationDestination.match,
    'ANALYSIS' || 'REVIEW' => NotificationDestination.analysis,
    _ => null,
  };

  int? get communitySection => switch (actionType) {
    'CLUB' || 'CLUB_INVITE' || 'CLUB_JOINED' => 1,
    'TOURNAMENT' ||
    'TOURNAMENTS' ||
    'TOURNAMENT_REMINDER' ||
    'TOURNAMENT_REGISTERED' ||
    'TOURNAMENT_RESCHEDULED' ||
    'TOURNAMENT_CANCELLED' ||
    'CLUB_TOURNAMENT_CREATED' => 2,
    'CHAT' || 'MESSAGE_RECEIVED' => 3,
    'CHALLENGE' ||
    'CHALLENGE_RECEIVED' ||
    'CHALLENGE_DECLINED' ||
    'COMMUNITY' ||
    'FRIEND' ||
    'FRIEND_REQUEST' ||
    'FRIEND_ONLINE' ||
    'FRIEND_ACCEPTED' ||
    'FRIEND_DECLINED' => 0,
    _ => null,
  };

  String encode() => jsonEncode(<String, String>{
    'actionType': actionType,
    if (actionId != null && actionId!.isNotEmpty) 'actionId': actionId!,
  });

  static NotificationOpenRequest? decode(String? payload) {
    if (payload == null || payload.isEmpty) return null;
    // Reminders already scheduled by older app versions can still be tapped.
    switch (payload) {
      case 'open_play':
        return const NotificationOpenRequest(actionType: 'DAILY_GAME_REMINDER');
      case 'open_tournaments':
        return const NotificationOpenRequest(actionType: 'TOURNAMENTS');
      case 'open_weekly_report':
        return const NotificationOpenRequest(actionType: 'ANALYSIS');
    }
    try {
      final Object? decoded = jsonDecode(payload);
      if (decoded is! Map<String, dynamic>) return null;
      final Object? action = decoded['actionType'];
      final Object? id = decoded['actionId'];
      if (action is! String || action.trim().isEmpty) return null;
      return NotificationOpenRequest.fromData(
        actionType: action,
        actionId: id is String ? id : null,
      );
    } on FormatException {
      return null;
    }
  }
}

class DailyReminderService {
  DailyReminderService._();

  static final DailyReminderService instance = DailyReminderService._();
  static const int _notificationId = 7714;
  static const int _weeklyReportNotificationId = 7715;
  static const int _dailyPuzzleNotificationId = 7716;
  static const int _analysisReadyNotificationId = 7717;
  static const int _playReminderIdBase = 7720;
  static const int _scheduledPlayReminderCount = 28;
  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  static const MethodChannel _notificationChannel = MethodChannel(
    'dexterous.com/flutter/local_notifications',
  );
  bool _initialized = false;
  bool _enabled = false;
  static const AppPreferences _preferences = AppPreferences();
  static const String _activityKey = 'playReminderLastActivity';
  static const String _preferredHourKey = 'playReminderPreferredHour';
  static const String _reminderPlanRefreshDateKey =
      'playReminderPlanRefreshDate';
  final ValueNotifier<int> actionOpenRequests = ValueNotifier<int>(0);
  NotificationOpenRequest? _pendingActionOpen;

  Future<void>? _initializing;

  Future<void> initialize() {
    if (_initialized || kIsWeb) return Future<void>.value();
    return _initializing ??= _initialize().whenComplete(() {
      _initializing = null;
    });
  }

  Future<void> _initialize() async {
    tz.initializeTimeZones();
    try {
      final TimezoneInfo timezone = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(timezone.identifier));
    } on Object {
      // tz.local remains UTC only when a platform cannot report its timezone;
      // Android and iOS normally always provide it.
    }
    await _plugin.initialize(
      const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(),
      ),
      onDidReceiveNotificationResponse: _handleNotificationResponse,
    );
    final NotificationAppLaunchDetails? launchDetails = await _plugin
        .getNotificationAppLaunchDetails();
    final launchResponse = launchDetails?.notificationResponse;
    if (launchDetails?.didNotificationLaunchApp == true &&
        launchResponse != null) {
      _handleNotificationResponse(launchResponse);
    }
    _initialized = true;
    AppLanguageController.effectiveLanguageChanges.addListener(
      _languageChanged,
    );
  }

  void _handleNotificationResponse(NotificationResponse response) {
    final NotificationOpenRequest? request = NotificationOpenRequest.decode(
      response.payload,
    );
    if (request != null) openAction(request);
  }

  void openAction(NotificationOpenRequest request) {
    _pendingActionOpen = request;
    actionOpenRequests.value += 1;
  }

  NotificationOpenRequest? takePendingActionOpen() {
    final NotificationOpenRequest? request = _pendingActionOpen;
    _pendingActionOpen = null;
    return request;
  }

  // FCM and reminder restoration can reach the same Android permission
  // dialog during a cold login. Share only the pending request, never cache
  // the decision across subsequent changes in Android settings.
  Future<bool>? _permission;
  Future<bool> requestAndroidPermission() =>
      _permission ??= _askAndroidPermission().whenComplete(() {
        _permission = null;
      });

  Future<bool> _askAndroidPermission() async {
    await initialize();
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    AppDiagnostics.log('notification_permission_begin');
    try {
      return await android?.requestNotificationsPermission() ?? true;
    } finally {
      AppDiagnostics.log('notification_permission_end');
    }
  }

  Future<bool> enable() async {
    if (kIsWeb) return false;
    await initialize();
    final bool androidAllowed =
        defaultTargetPlatform != TargetPlatform.android ||
        await requestAndroidPermission();
    final IOSFlutterLocalNotificationsPlugin? ios = _plugin
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >();
    final bool iosAllowed =
        await ios?.requestPermissions(alert: true, badge: true, sound: true) ??
        true;
    if (!androidAllowed || !iosAllowed) return false;

    _enabled = true;
    // Remove the legacy fixed 7 PM reminder when upgrading an installation.
    await _cancelNotificationIds(<int>{_notificationId});
    final String saved = await _preferences.readString(
      _activityKey,
      fallback: '',
    );
    final DateTime? previous = DateTime.tryParse(saved);
    final tz.TZDateTime activity = previous == null
        ? tz.TZDateTime.now(tz.local)
        : tz.TZDateTime.from(previous, tz.local);
    if (previous == null) {
      await _preferences.writeString(
        _activityKey,
        activity.toUtc().toIso8601String(),
      );
    }
    await _schedulePlayReminders(activity);
    await _scheduleDailyPuzzle(activity.hour);
    await _preferences.writeString(
      _reminderPlanRefreshDateKey,
      _dateKey(activity),
    );
    final String language = await AppLanguageController.effectiveCode();
    final AcademyStoryLocalizations academy = AcademyStoryLocalizations(
      language,
    );
    final tz.TZDateTime now = tz.TZDateTime.now(tz.local);
    tz.TZDateTime weekly = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      10,
    );
    while (weekly.weekday != DateTime.sunday || !weekly.isAfter(now)) {
      weekly = weekly.add(const Duration(days: 1));
    }
    await _plugin.zonedSchedule(
      _weeklyReportNotificationId,
      academy.text('report.title'),
      academy.text('report.empty'),
      weekly,
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'weekly_ai_report',
          'Weekly AI improvement report',
          channelDescription:
              'One useful weekly summary of your ChessVerseAI progress',
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
        ),
        iOS: DarwinNotificationDetails(),
      ),
      payload: const NotificationOpenRequest(actionType: 'ANALYSIS').encode(),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
    );
    return true;
  }

  Future<void> disable() async {
    if (kIsWeb) return;
    await initialize();
    _enabled = false;
    await _cancelNotificationIds(<int>{
      _notificationId,
      _weeklyReportNotificationId,
      _dailyPuzzleNotificationId,
      ..._playReminderIds,
    });
  }

  /// Resets the inactivity clock whenever the player opens Play or starts a
  /// game. Any unopened follow-up is cancelled immediately.
  Future<void> recordPlayOpened() async {
    try {
      await _recordPlayOpened();
    } on Object catch (error, stack) {
      await AppDiagnostics.recordError(
        error,
        stack,
        reason: 'Play reminder refresh failed',
      );
    }
  }

  Future<void> _recordPlayOpened() async {
    if (kIsWeb || !_enabled) return;
    await initialize();
    final tz.TZDateTime activity = tz.TZDateTime.now(tz.local);
    await _preferences.writeString(
      _activityKey,
      activity.toUtc().toIso8601String(),
    );
    await _preferences.writeString(_preferredHourKey, '${activity.hour}');
    final String refreshedOn = await _preferences.readString(
      _reminderPlanRefreshDateKey,
      fallback: '',
    );
    if (refreshedOn == _dateKey(activity)) return;
    await _schedulePlayReminders(activity);
    await _scheduleDailyPuzzle(activity.hour);
    await _preferences.writeString(
      _reminderPlanRefreshDateKey,
      _dateKey(activity),
    );
  }

  String _dateKey(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  Future<void> cancelNotificationIds(Iterable<int> ids) =>
      _cancelNotificationIds(ids.toSet());

  Future<void> _cancelNotificationIds(Set<int> ids) async {
    if (ids.isEmpty) return;
    if (defaultTargetPlatform == TargetPlatform.android) {
      // The Android plugin's single-ID cancel deserializes and serializes its
      // entire scheduled-notification cache on the UI thread for every ID.
      // Use its batched native operation so many reminders require one cache
      // pass, performed off the UI thread.
      await _notificationChannel.invokeMethod<void>(
        'cancelMultiple',
        <String, Object>{'ids': ids.toList(growable: false)},
      );
      return;
    }
    for (final int id in ids) {
      await _plugin.cancel(id);
    }
  }

  Set<int> get _playReminderIds => <int>{
    for (int index = 0; index < _scheduledPlayReminderCount; index++)
      _playReminderIdBase + index,
  };

  Future<void> _schedulePlayReminders(tz.TZDateTime lastActivity) async {
    final String language = await AppLanguageController.effectiveCode();
    final tz.TZDateTime now = tz.TZDateTime.now(tz.local);
    final int elapsedDays = now.difference(lastActivity).inDays;
    final tz.TZDateTime anchor = elapsedDays > 1
        ? lastActivity.add(Duration(days: elapsedDays - 1))
        : lastActivity;
    final List<tz.TZDateTime> plan = buildPlayReminderPlan(anchor);
    // Future IDs are replaced in place. Only cancel pending IDs no longer in
    // the plan, avoiding the old burst of 28 main-thread PendingIntent calls.
    await cancelObsoleteReminders(
      ownedIds: _playReminderIds,
      cancelIds: _cancelNotificationIds,
      retainedIds: <int>{
        for (int index = 0; index < plan.length; index++)
          if (plan[index].isAfter(now)) _playReminderIdBase + index,
      },
    );
    for (int index = 0; index < plan.length; index++) {
      if (!plan[index].isAfter(now)) continue;
      final bool followUp = index.isOdd;
      await _plugin.zonedSchedule(
        _playReminderIdBase + index,
        followUp
            ? '${localizeLiveCoach('Your turn.', language)} ♟️'
            : '${localizeLiveCoach('ONLINE BATTLE', language)} ♟️',
        followUp
            ? localizeLiveCoach('Waiting for an online opponent.', language)
            : localizeLiveCoach('Play a live opponent', language),
        plan[index],
        const NotificationDetails(
          android: AndroidNotificationDetails(
            'play_inactivity_reminders',
            'Play reminders',
            channelDescription:
                'Helpful reminders after you have been away from ChessVerseAI',
            importance: Importance.defaultImportance,
            priority: Priority.defaultPriority,
          ),
          iOS: DarwinNotificationDetails(),
        ),
        payload: const NotificationOpenRequest(
          actionType: 'DAILY_GAME_REMINDER',
        ).encode(),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    }
  }

  Future<void> _scheduleDailyPuzzle(int preferredHour) async {
    // Scheduling the same ID replaces its previous alarm.
    final String language = await AppLanguageController.effectiveCode();
    final tz.TZDateTime now = tz.TZDateTime.now(tz.local);
    final int safeHour = preferredHour.clamp(8, 21);
    tz.TZDateTime next = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      safeHour,
    );
    if (!next.isAfter(now)) next = next.add(const Duration(days: 1));
    await _plugin.zonedSchedule(
      _dailyPuzzleNotificationId,
      localizeLiveCoach('DAILY CHALLENGE', language),
      localizeLiveCoach('A new Daily Checkmate is ready.', language),
      next,
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'daily_puzzle',
          'Daily puzzle',
          channelDescription: 'One daily puzzle at your preferred play time',
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
        ),
        iOS: DarwinNotificationDetails(),
      ),
      payload: const NotificationOpenRequest(actionType: 'DAILY_PUZZLE')
          .encode(),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.time,
    );
  }

  void _languageChanged() {
    if (!_enabled) return;
    unawaited(_refreshLanguage());
  }

  Future<void> _refreshLanguage() async {
    try {
      final String saved = await _preferences.readString(
        _activityKey,
        fallback: '',
      );
      final DateTime? previous = DateTime.tryParse(saved);
      final tz.TZDateTime activity = previous == null
          ? tz.TZDateTime.now(tz.local)
          : tz.TZDateTime.from(previous, tz.local);
      final int preferredHour =
          int.tryParse(
            await _preferences.readString(
              _preferredHourKey,
              fallback: '${activity.hour}',
            ),
          ) ??
          activity.hour;
      await _schedulePlayReminders(activity);
      await _scheduleDailyPuzzle(preferredHour);
    } on Object catch (error, stack) {
      await AppDiagnostics.recordError(
        error,
        stack,
        reason: 'Reminder language refresh failed',
      );
    }
  }

  Future<void> scheduleTournamentReminders({
    required String tournamentId,
    required String tournamentName,
    required DateTime startsAt,
  }) async {
    if (kIsWeb) return;
    await initialize();
    final int base = _tournamentNotificationBase(tournamentId);
    await cancelTournamentReminders(tournamentId);
    final tz.TZDateTime start = tz.TZDateTime.from(startsAt, tz.local);
    final tz.TZDateTime now = tz.TZDateTime.now(tz.local);
    final String language = await AppLanguageController.effectiveCode();
    const List<Duration> offsets = <Duration>[
      Duration(hours: 24),
      Duration(hours: 1),
      Duration(minutes: 10),
    ];
    for (int index = 0; index < offsets.length; index++) {
      final copy = localizeTournamentReminder(
        languageCode: language,
        tournamentName: tournamentName,
        reminderIndex: index,
      );
      final tz.TZDateTime when = start.subtract(offsets[index]);
      if (!when.isAfter(now)) continue;
      await _plugin.zonedSchedule(
        base + index,
        copy.title,
        copy.body,
        when,
        const NotificationDetails(
          android: AndroidNotificationDetails(
            'tournament_match_reminders',
            'Tournament and match reminders',
            channelDescription: 'Reminders for tournaments you registered for',
            importance: Importance.high,
            priority: Priority.high,
          ),
          iOS: DarwinNotificationDetails(),
        ),
        payload: NotificationOpenRequest(
          actionType: 'TOURNAMENT',
          actionId: tournamentId,
        ).encode(),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    }
  }

  Future<void> cancelTournamentReminders(String tournamentId) async {
    if (kIsWeb) return;
    await initialize();
    final int base = _tournamentNotificationBase(tournamentId);
    await _cancelNotificationIds(<int>{base, base + 1, base + 2});
  }

  int _tournamentNotificationBase(String value) {
    int hash = 17;
    for (final int unit in value.codeUnits) {
      hash = ((hash * 31) + unit) & 0x3fffffff;
    }
    return 100000 + (hash % 800000) * 3;
  }

  Future<void> showRealtime(
    int id,
    String title,
    String body, {
    String? actionType,
    String? actionId,
  }) async {
    if (kIsWeb) return;
    await initialize();
    try {
      await _plugin.show(
        id,
        title,
        body,
        const NotificationDetails(
          android: AndroidNotificationDetails(
            'social_and_match_alerts',
            'Friends, challenges and community',
            channelDescription:
                'Time-sensitive ChessVerseAI social and match alerts',
            importance: Importance.high,
            priority: Priority.high,
          ),
          iOS: DarwinNotificationDetails(),
        ),
        payload: actionType == null || actionType.trim().isEmpty
            ? null
            : NotificationOpenRequest(
                actionType: actionType.trim().toUpperCase(),
                actionId: actionId,
              ).encode(),
      );
    } catch (_) {
      // Some OEMs invalidate a notification wake lock while the app process is
      // being replaced. A realtime alert must never take down the application.
    }
  }

  Future<void> showAnalysisReady({String? gameId}) async {
    if (kIsWeb) return;
    await initialize();
    final String language = await AppLanguageController.effectiveCode();
    final AcademyStoryLocalizations copy = AcademyStoryLocalizations(language);
    try {
      await _plugin.show(
        _analysisReadyNotificationId,
        copy.text('report.title'),
        copy.text('report.empty'),
        const NotificationDetails(
          android: AndroidNotificationDetails(
            'analysis_complete',
            'AI analysis complete',
            channelDescription: 'Completed Stockfish and AI review alerts',
            importance: Importance.high,
            priority: Priority.high,
          ),
          iOS: DarwinNotificationDetails(),
        ),
        payload: NotificationOpenRequest(
          actionType: 'ANALYSIS',
          actionId: gameId,
        ).encode(),
      );
    } catch (_) {
      // Analysis completion remains available in-app if an OEM rejects the
      // transient system notification during a process or user-ID change.
    }
  }
}

/// Builds fourteen days of spam-safe reminders. Each day contains one main
/// reminder and at most one follow-up. Quiet hours are 10 PM–8 AM.
List<tz.TZDateTime> buildPlayReminderPlan(tz.TZDateTime lastActivity) {
  tz.TZDateTime first = _outsideQuietHours(
    lastActivity.add(const Duration(hours: 8)),
  );
  final List<tz.TZDateTime> result = <tz.TZDateTime>[];
  for (int day = 0; day < 14; day++) {
    final tz.TZDateTime reminder = _outsideQuietHours(
      first.add(Duration(days: day)),
    );
    final tz.TZDateTime followUp = _outsideQuietHours(
      reminder.add(const Duration(hours: 2)),
    );
    result
      ..add(reminder)
      ..add(followUp);
  }
  return result;
}

tz.TZDateTime _outsideQuietHours(tz.TZDateTime value) {
  if (value.hour >= 22) {
    return tz.TZDateTime(
      value.location,
      value.year,
      value.month,
      value.day + 1,
      8,
    );
  }
  if (value.hour < 8) {
    return tz.TZDateTime(value.location, value.year, value.month, value.day, 8);
  }
  return value;
}
