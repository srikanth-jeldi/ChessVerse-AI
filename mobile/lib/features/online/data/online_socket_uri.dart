/// Builds the match endpoint from the configured HTTP origin.
///
/// Dart's Uri reports port 0 for an implicit ws/wss port. The native
/// WebSocket implementation converts that value to an HTTP URI, which can
/// produce an invalid :0 handshake. Always supply the effective port.
Uri onlineMatchSocketUri(Uri api, String matchId) {
  if ((api.scheme != 'https' && api.scheme != 'http') ||
      api.host.isEmpty ||
      api.userInfo.isNotEmpty ||
      matchId.isEmpty) {
    throw ArgumentError('A valid HTTP origin and match ID are required.');
  }
  final bool secure = api.scheme == 'https';
  return Uri(
    scheme: secure ? 'wss' : 'ws',
    host: api.host,
    port: api.hasPort ? api.port : (secure ? 443 : 80),
    pathSegments: <String>['ws', 'matches', matchId],
  );
}
