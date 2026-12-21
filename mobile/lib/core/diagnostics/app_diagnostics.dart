import 'dart:async';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:package_info_plus/package_info_plus.dart';

import 'firebase_bootstrap.dart';
import 'android_runtime_diagnostics.dart';

/// Privacy-safe diagnostics shared by Crashlytics and Help & Support.
abstract final class AppDiagnostics {
  static const int _maximumEntries = 80;
  static final List<String> _entries = <String>[];
  static bool _crashlyticsReady = false;
  static _RuntimeLifecycleObserver? _lifecycleObserver;

  static Future<void> initialize() async {
    if (_lifecycleObserver == null) {
      _lifecycleObserver = _RuntimeLifecycleObserver();
      WidgetsBinding.instance.addObserver(_lifecycleObserver!);
    }
    if (!kIsWeb) {
      try {
        await FirebaseBootstrap.ensureReady();
        await FirebaseCrashlytics.instance.setCrashlyticsCollectionEnabled(
          !kDebugMode,
        );
        _crashlyticsReady = true;
        unawaited(_recordAndroidRuntime());
        // Preserve startup milestones recorded before Firebase was ready.
        for (final entry in List<String>.of(_entries)) {
          unawaited(_writeLog(entry));
        }
      } on Object {
        _crashlyticsReady = false;
      }
    }

    final FlutterExceptionHandler? previousFlutterHandler =
        FlutterError.onError;
    FlutterError.onError = (FlutterErrorDetails details) {
      previousFlutterHandler?.call(details);
      unawaited(
        recordError(
          details.exception,
          details.stack,
          reason: 'Flutter framework error',
          fatal: !isExpectedTransient(details.exception),
        ),
      );
    };
    PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
      unawaited(
        recordError(
          error,
          stack,
          reason: 'Uncaught platform error',
          fatal: !isExpectedTransient(error),
        ),
      );
      return true;
    };
    log('diagnostics_initialized');
    _lifecycleObserver?.didChangeAppLifecycleState(
      WidgetsBinding.instance.lifecycleState ?? AppLifecycleState.resumed,
    );
  }

  static Future<void> _recordLifecycle(AppLifecycleState state) async {
    log('app_lifecycle', {'state': state.name});
    if (!_crashlyticsReady) return;
    try {
      await FirebaseCrashlytics.instance.setCustomKey(
        'app_lifecycle',
        state.name,
      );
    } on Object {
      // Optional diagnostics must not interrupt lifecycle transitions.
    }
  }

  static void log(String event, [Map<String, Object?> data = const {}]) {
    final String fields = data.entries
        .map((entry) => '${entry.key}=${redact('${entry.value}')}')
        .join(' ');
    final String line =
        '${DateTime.now().toUtc().toIso8601String()} '
        '${redact(event)}${fields.isEmpty ? '' : ' $fields'}';
    _entries.add(line);
    if (_entries.length > _maximumEntries) {
      _entries.removeRange(0, _entries.length - _maximumEntries);
    }
    if (_crashlyticsReady) {
      unawaited(_writeLog(line));
    }
  }

  static Future<void> recordError(
    Object error,
    StackTrace? stack, {
    required String reason,
    bool fatal = false,
  }) async {
    final String safeError = redact(error.toString());
    log('error', <String, Object?>{'reason': reason, 'message': safeError});
    if (!_crashlyticsReady) return;
    try {
      await FirebaseCrashlytics.instance.recordError(
        safeError,
        stack,
        reason: redact(reason),
        fatal: fatal,
      );
    } on Object {
      // A reporting failure must not recursively reach the global error handler.
    }
  }

  static Future<void> _writeLog(String line) async {
    try {
      await FirebaseCrashlytics.instance.log(line);
    } on Object {
      // Keep the local diagnostic buffer when the native reporter is unavailable.
    }
  }

  static Future<void> _recordAndroidRuntime() async {
    final values = await AndroidRuntimeDiagnostics.read();
    if (values.isEmpty) return;
    log('android_runtime', values);
    for (final entry in values.entries) {
      try {
        await FirebaseCrashlytics.instance
            .setCustomKey(entry.key, entry.value)
            .timeout(const Duration(seconds: 2));
      } on Object {
        // Keep diagnostics optional if native reporting is unavailable.
        return;
      }
    }
  }

  static String redact(String value) {
    String safe = value;
    safe = safe.replaceAll(
      RegExp(
        r'(authorization\s*[:=]\s*bearer\s+)[^\s,;]+',
        caseSensitive: false,
      ),
      r'$1[REDACTED]',
    );
    safe = safe.replaceAll(
      RegExp(
        r'''(password|passcode|secret|access[_-]?token|id[_-]?token|refresh[_-]?token|client[_-]?token|api[_-]?key)\s*[:=]\s*["']?[^\s,"'}&]+''',
        caseSensitive: false,
      ),
      r'$1=[REDACTED]',
    );
    safe = safe.replaceAll(
      RegExp(r'\beyJ[a-zA-Z0-9_-]+\.[a-zA-Z0-9_-]+\.[a-zA-Z0-9_-]+\b'),
      '[REDACTED_TOKEN]',
    );
    safe = safe.replaceAllMapped(
      RegExp(
        r'\b([A-Z0-9._%+-]{1,64})@([A-Z0-9.-]+\.[A-Z]{2,})\b',
        caseSensitive: false,
      ),
      (Match match) {
        final String local = match.group(1)!;
        return '${local.substring(0, 1)}***@${match.group(2)}';
      },
    );
    return safe;
  }

  /// Connectivity loss, a closed media player, and an expired live socket are
  /// recoverable runtime conditions. Keep their diagnostics, but do not count
  /// them as app crashes in Crashlytics.
  static bool isExpectedTransient(Object error) {
    final String message = error.toString().toLowerCase();
    // Android MediaPlayer can report a failed or interrupted optional sound
    // asynchronously, even after the play call has returned. Keep unrelated
    // platform errors fatal so genuine defects remain visible.
    if ((error is PlatformException && error.code == 'AndroidAudioError') ||
        (message.contains('androidaudioerror') &&
            message.contains('media_error_unknown'))) {
      return true;
    }
    return <String>[
      'socketexception',
      'websocketchannelexception',
      'failed host lookup',
      'connection closed while receiving data',
      'future not completed',
      'timeoutexception',
      'onlinematchexception',
      'player has not yet been created',
      'player has already been disposed',
    ].any(message.contains);
  }

  static Future<String> buildReport() async {
    final PackageInfo package = await PackageInfo.fromPlatform();
    final BaseDeviceInfo info = await DeviceInfoPlugin().deviceInfo;
    final Map<String, dynamic> device = info.data;
    final String platform = kIsWeb ? 'web' : defaultTargetPlatform.name;
    final String model = _firstNonEmpty(<Object?>[
      device['model'],
      device['product'],
      device['computerName'],
      device['browserName'],
    ]);
    final String os = _firstNonEmpty(<Object?>[
      device['version'] is Map ? (device['version'] as Map)['release'] : null,
      device['systemVersion'],
      device['osRelease'],
      device['platform'],
    ]);
    return <String>[
      'ChessVerseAI diagnostic report',
      'Generated: ${DateTime.now().toUtc().toIso8601String()}',
      'App: ${package.version} (${package.buildNumber})',
      'Platform: $platform',
      if (model.isNotEmpty) 'Device model: ${redact(model)}',
      if (os.isNotEmpty) 'OS: ${redact(os)}',
      'Crash reporting: ${_crashlyticsReady ? 'enabled' : 'unavailable'}',
      '',
      'Recent safe events:',
      if (_entries.isEmpty) 'No diagnostic events recorded.' else ..._entries,
    ].join('\n');
  }

  static String _firstNonEmpty(List<Object?> values) {
    for (final Object? value in values) {
      final String candidate = value?.toString().trim() ?? '';
      if (candidate.isNotEmpty && candidate != 'null') return candidate;
    }
    return '';
  }
}

class _RuntimeLifecycleObserver extends WidgetsBindingObserver {
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    unawaited(AppDiagnostics._recordLifecycle(state));
  }

  @override
  void didHaveMemoryPressure() {
    AppDiagnostics.log('system_memory_pressure');
  }
}
