import 'package:chessverse_ai/features/auth/data/auth_session_store.dart';
import 'package:chessverse_ai/features/settings/presentation/device_sessions_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  setUp(() {
    FlutterSecureStorage.setMockInitialValues({
      'auth.token': 'test-token',
      'auth.expiresAt': '2099-01-01T00:00:00Z',
      'auth.displayName': 'Test player',
    });
  });

  testWidgets('a rejected sign-out request displays the expired session', (
    tester,
  ) async {
    await http.runWithClient(
      () async {
        await tester.pumpWidget(
          const MaterialApp(home: DeviceSessionsScreen()),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Sign out on all devices'));
        await tester.pumpAndSettle();
        expect(
          find.text('Your session has expired. Please sign in again.'),
          findsOneWidget,
        );
        expect(await const AuthSessionStore().read(), isNotNull);
        expect(tester.takeException(), isNull);
      },
      () => MockClient((request) async {
        if (request.url.path.endsWith('/logout-all')) {
          return http.Response('{"message":"Your session is invalid."}', 401);
        }
        return http.Response('[]', 200);
      }),
    );
  });

  testWidgets('successful sign-out clears the matching session and returns', (
    tester,
  ) async {
    bool? didSignOut;
    await http.runWithClient(
      () async {
        await tester.pumpWidget(
          MaterialApp(
            home: Builder(
              builder: (context) => TextButton(
                onPressed: () async {
                  didSignOut = await Navigator.of(context).push<bool>(
                    MaterialPageRoute(
                      builder: (_) => const DeviceSessionsScreen(),
                    ),
                  );
                },
                child: const Text('Open devices'),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Open devices'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Sign out on all devices'));
        await tester.pumpAndSettle();
        expect(didSignOut, isTrue);
        expect(await const AuthSessionStore().read(), isNull);
      },
      () => MockClient(
        (request) async => request.method == 'POST'
            ? http.Response('', 204)
            : http.Response('[]', 200),
      ),
    );
  });
}
