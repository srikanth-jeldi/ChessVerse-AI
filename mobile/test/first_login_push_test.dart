import 'dart:async';
import 'dart:io';

import 'package:chessverse_ai/core/diagnostics/firebase_bootstrap.dart';
import 'package:chessverse_ai/core/notifications/firebase_push_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  tearDown(FirebaseBootstrap.resetForTesting);

  test(
    'first login waits for deferred Firebase and tolerates startup failure',
    () async {
      final ready = Completer<void>();
      var attempts = 0;
      FirebaseBootstrap.initializer = () {
        attempts++;
        return ready.future;
      };
      final registration = FirebasePushService.instance.configureForSession(
        'guest-session',
      );
      expect(attempts, 1);
      ready.completeError(StateError('Firebase offline'));
      await expectLater(registration, completes);
    },
  );

  test('first login, restored sessions and upgrades start push with inbox', () {
    final source = File('lib/main.dart').readAsStringSync();
    for (final token in ['result.token!', 'restoredSession.token', 'token']) {
      expect(source, contains('_startSessionNotifications($token);'));
    }
    final start = source.indexOf('void _startSessionNotifications(');
    final method = source.substring(
      start,
      source.indexOf('Future<void> _pollNotifications', start),
    );
    expect(
      method,
      contains('FirebasePushService.instance.configureForSession(token)'),
    );
    expect(method, contains('_pollNotifications(token, initial: true)'));
  });
}
