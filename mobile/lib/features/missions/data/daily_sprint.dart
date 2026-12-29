import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../../../core/config/app_config.dart';

class SprintStatus {
  SprintStatus.fromJson(Map<String, dynamic> json)
    : day = json['day'] as String,
      puzzles = List<String>.from(json['puzzles'] as List),
      progress = json['progress'] as int,
      streak = json['streak'] as int,
      best = json['best'] as int,
      piecesUntil = DateTime.tryParse(json['piecesUntil'] as String? ?? ''),
      awarded = json['awarded'] as int;
  final String day;
  final List<String> puzzles;
  final int progress, streak, best, awarded;
  final DateTime? piecesUntil;
  bool get game => progress & 8 != 0;
  bool get retry => progress & 16 != 0;
  bool get done => progress == 31;
  bool get trial => piecesUntil?.isAfter(DateTime.now().toUtc()) ?? false;
  bool get board => best >= 30;
  DateTime get start => DateTime.parse('${day}T00:00:00Z');
  int get champion => start.millisecondsSinceEpoch ~/ 86400000 % 4;
  List<String> get remaining => [
    for (int i = 0; i < 3; i++)
      if (progress & (1 << i) == 0) puzzles[i],
  ];
}

class DailySprint extends ChangeNotifier {
  @override
  void dispose() {
    bind(null);
    super.dispose();
  }

  SprintStatus? status;
  String? _token;
  VoidCallback? _wallet;
  Timer? _reset;
  int _generation = 0;
  bool offline = false;
  bool unverified = false;
  Future<void> _tail = Future.value();
  final _pending = <String, Map<String, dynamic>>{};
  void bind(String? token, [VoidCallback? wallet]) {
    _reset?.cancel();
    _generation++;
    _token = token;
    _wallet = wallet;
    status = null;
    _pending.clear();
    offline = unverified = false;
    _tail = Future.value();
    if (token != null) unawaited(refresh());
  }

  Future<void> refresh() => _queue(null);
  void puzzle(String id, List<String>? moves) {
    if (moves != null && status?.puzzles.contains(id) == true) {
      _submit(id, {'moves': moves});
    }
  }

  void game(List<String>? moves) {
    if (moves != null && status?.game == false) {
      _submit('game', {'moves': moves});
    }
  }

  void retry(String fen, String played, String better) {
    if (status?.retry == false) {
      _submit('retry', {'fen': fen, 'played': played, 'better': better});
    }
  }

  void _submit(String task, Map<String, dynamic> data) {
    final s = status;
    if (s == null || s.done) return;
    unawaited(_queue({'day': s.day, 'task': task, ...data}));
  }

  Future<void> _queue(Map<String, dynamic>? attempt) {
    final token = _token, generation = _generation;
    if (token == null) return Future.value();
    return _tail = _tail.then((_) async {
      if (generation != _generation) return;
      if (attempt != null) _pending[attempt['task'] as String] = attempt;
      final headers = {
        'Authorization': 'Bearer $token',
        'Content-Type': 'application/json',
      };
      final uri = Uri.parse(
        '${AppConfig.apiBaseUrl}/api/v1/progression/sprint',
      );
      try {
        final requests = <Map<String, dynamic>?>[
          ..._pending.values,
          if (attempt == null) null,
        ];
        for (final body in requests) {
          final response =
              await (body == null
                      ? http.get(uri, headers: headers)
                      : http.post(
                          uri,
                          headers: headers,
                          body: jsonEncode(body),
                        ))
                  .timeout(const Duration(seconds: 10));
          if (generation != _generation) return;
          if (body != null &&
              (response.statusCode == 400 || response.statusCode == 409)) {
            _pending.remove(body['task']);
            if (body['task'] == 'retry') unverified = true;
            if (response.statusCode == 409 && attempt != null) {
              unawaited(refresh());
            }
            continue;
          }
          if (response.statusCode != 200) throw const FormatException();
          final result = SprintStatus.fromJson(
            jsonDecode(response.body) as Map<String, dynamic>,
          );
          if (result.puzzles.length != 4) throw const FormatException();
          if (status?.day != result.day || result.retry) unverified = false;
          status = result;
          if (body != null) {
            _pending.remove(body['task']);
            _wallet?.call();
          }
          _reset?.cancel();
          final remaining = result.start
              .add(const Duration(days: 1, seconds: 2))
              .difference(DateTime.now().toUtc());
          _reset = Timer(
            remaining.isNegative ? const Duration(hours: 1) : remaining,
            refresh,
          );
        }
        offline = false;
      } catch (_) {
        if (generation != _generation) return;
        offline = true;
        _reset?.cancel();
        _reset = Timer(const Duration(minutes: 2), refresh);
      }
      if (generation == _generation) notifyListeners();
    });
  }
}
