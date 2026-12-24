import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// ChessVerseAI uses imperative navigation. Firebase and local notification
/// handlers route their own payloads independently of Flutter's named routes.
class AndroidRouteGuard with WidgetsBindingObserver {
  @override
  Future<bool> didPushRouteInformation(RouteInformation routeInformation) {
    // Consume unsolicited Android route pushes before WidgetsApp tries
    // pushNamed. Keep the current game, navigation stack and overlays intact.
    return SynchronousFuture<bool>(true);
  }
}
