import 'dart:async';

import 'package:flutter/widgets.dart';

/// Defer optional platform calls across permission dialogs and rapid app switches.
/// This never gates first paint, session restore or notification tap handling.
Future<void> waitForStableForeground() {
  final ready = Completer<void>();
  Timer? delay;
  late final AppLifecycleListener listener;
  void changed(AppLifecycleState state) {
    delay?.cancel();
    if (state != AppLifecycleState.resumed || ready.isCompleted) return;
    delay = Timer(const Duration(milliseconds: 500), () {
      listener.dispose();
      ready.complete();
    });
  }

  listener = AppLifecycleListener(onStateChange: changed);
  changed(WidgetsBinding.instance.lifecycleState ?? AppLifecycleState.detached);
  return ready.future;
}
