import 'dart:async';
import 'dart:io';

import 'package:chessverse_ai/core/notifications/daily_reminder_service.dart';
import 'package:chessverse_ai/features/auth/data/auth_session_store.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'startup ignores uncommitted metadata and preserves installation',
    () async {
      FlutterSecureStorage.setMockInitialValues({
        'device.installationId': 'same',
        'auth.displayName': 'unfinished',
      });
      const store = AuthSessionStore();
      expect(await store.readForStartup(), isNull);
      expect(await store.installationId(), 'same');
      expect(
        await const FlutterSecureStorage().read(key: 'auth.displayName'),
        'unfinished',
      );
    },
  );

  test('startup preserves signed in guest and refresh path', () async {
    for (final days in [-1, 1]) {
      FlutterSecureStorage.setMockInitialValues({
        'auth.token': 'test',
        'auth.displayName': 'Guest',
        'auth.isGuest': 'true',
        'auth.expiresAt': DateTime.now()
            .add(Duration(days: days))
            .toIso8601String(),
        'auth.refreshToken': 'refresh',
        'auth.refreshExpiresAt': DateTime.now()
            .add(const Duration(days: 4))
            .toIso8601String(),
      });
      final session = await const AuthSessionStore().readForStartup();
      expect(session?.isGuest, true);
      expect(session?.refreshToken, 'refresh');
    }
  });

  test(
    'overlapping permission requests join and later requests retry',
    () async {
      AndroidFlutterLocalNotificationsPlugin.registerWith();
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      const channel = MethodChannel(
        'dexterous.com/flutter/local_notifications',
      );
      var starts = 0;
      var prompts = 0;
      final gate = Completer<bool>();
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'initialize') {
          starts++;
          return true;
        }
        if (call.method == 'requestNotificationsPermission') {
          prompts++;
          return prompts == 1 ? await gate.future : true;
        }
        return null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      final service = DailyReminderService.instance;
      final first = service.requestAndroidPermission();
      final second = service.requestAndroidPermission();
      expect(identical(first, second), isTrue);
      gate.complete(false);
      await service.initialize();
      expect(await first, isFalse);
      expect(await service.requestAndroidPermission(), isTrue);
      expect(starts, 1);
      expect(prompts, 2);
    },
  );

  test('alarm Binder calls use the same queue as cancellation', () {
    final source = File(
      'third_party/flutter_local_notifications/android/src/main/java/'
      'com/dexterous/flutterlocalnotifications/FlutterLocalNotificationsPlugin.java',
    ).readAsStringSync();
    for (final name in ['zonedSchedule', 'cancelMultiple']) {
      final start = source.indexOf('private void $name(');
      final body = source.substring(
        start,
        source.indexOf('\n  private void ', start + 1),
      );
      final worker = body.indexOf('alarmExecutor.execute(');
      expect(worker, isNonNegative);
      expect(
        body.indexOf(
          name == 'zonedSchedule'
              ? 'zonedScheduleNotification('
              : 'alarmManager.cancel(',
        ),
        greaterThan(worker),
      );
      expect(body.substring(worker), isNot(contains('applicationContext')));
    }
  });
}
