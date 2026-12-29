import 'dart:js_interop';

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

@JS('chessverseReduceBoardEffects')
external JSBoolean? get _reduceEffects;

final bool reduceEffects = _reduceEffects?.toDart ?? false;

@JS('chessverseProbeStart')
external JSFunction? get _probeStart;
@JS('chessverseProbeDuration')
external JSFunction? get _probeDuration;

double? probeStart() => (_probeStart?.callAsFunction() as JSNumber?)?.toDartDouble;
double? probeDuration(String url, double start) =>
    (_probeDuration?.callAsFunction(null, url.toJS, start.toJS) as JSNumber?)
        ?.toDartDouble;

@JS('chessverseZokoEvent')
external JSFunction? get _event;

void send(String event) => _event?.callAsFunction(null, event.toJS);

@JS('chessverseZokoStore')
external JSFunction? get _store;

Future<String> store(String action) async {
  final request = _store?.callAsFunction(null, action.toJS);
  if (request == null) return '';
  return (await (request as JSPromise<JSString>).toDart).toDart;
}

@JS('chessverseZokoObserveInsets')
external JSFunction? get _observeInsets;

final ValueListenable<EdgeInsets> frameInsets = _watchFrameInsets();

ValueListenable<EdgeInsets> _watchFrameInsets() {
  final insets = ValueNotifier<EdgeInsets>(EdgeInsets.zero);
  _observeInsets?.callAsFunction(
    null,
    ((JSNumber top, JSNumber bottom) {
      insets.value = EdgeInsets.only(
        top: top.toDartDouble,
        bottom: bottom.toDartDouble,
      );
    }).toJS,
  );
  return insets;
}
