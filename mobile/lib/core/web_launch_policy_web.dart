import 'dart:js_interop';

@JS('history.state')
external JSAny? get _historyState;

@JS('history.replaceState')
external void _replaceState(JSAny? state, JSString title, JSString url);

final bool useClassicWebBoardPieces =
    Uri.base.queryParameters['classicPieces'] == '1';

bool consumeFreshWebLaunch() {
  final uri = Uri.base;
  if (uri.queryParameters['fresh'] != '1') {
    return false;
  }

  final queryParameters = Map<String, String>.from(uri.queryParameters)
    ..remove('fresh');
  final cleanedUri = uri.replace(queryParameters: queryParameters);
  // Flutter stores navigation bookkeeping in history.state. Replacing it with
  // null breaks the framework's route-information synchronization and causes
  // an uncaught startup exception after the `fresh=1` redirect.
  _replaceState(_historyState, ''.toJS, cleanedUri.toString().toJS);
  return true;
}
