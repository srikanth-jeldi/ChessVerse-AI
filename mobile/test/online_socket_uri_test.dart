import 'package:chessverse_ai/features/online/data/online_socket_uri.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('production socket uses 443 and discards API query and fragment', () {
    final uri = onlineMatchSocketUri(
      Uri.parse('https://api.chessverseai.com/path?token=old#fragment'),
      'match-1',
    );
    expect(uri.scheme, 'wss');
    expect(uri.host, 'api.chessverseai.com');
    expect(uri.port, 443);
    expect(uri.path, '/ws/matches/match-1');
    expect(uri.hasQuery, isFalse);
    expect(uri.hasFragment, isFalse);
  });

  test('local and custom ports remain valid', () {
    expect(onlineMatchSocketUri(Uri.parse('http://localhost'), 'm').port, 80);
    expect(
      onlineMatchSocketUri(Uri.parse('http://localhost:8080'), 'm').port,
      8080,
    );
    expect(
      onlineMatchSocketUri(Uri.parse('https://example.com:8443'), 'm').port,
      8443,
    );
  });

  test('rejects invalid origins and escapes match IDs as path segments', () {
    expect(
      () => onlineMatchSocketUri(Uri.parse('ftp://example.com'), 'm'),
      throwsArgumentError,
    );
    expect(
      () => onlineMatchSocketUri(Uri.parse('https://user@example.com'), 'm'),
      throwsArgumentError,
    );
    expect(
      onlineMatchSocketUri(
        Uri.parse('https://example.com'),
        'a/b#c',
      ).pathSegments.last,
      'a/b#c',
    );
  });
}
