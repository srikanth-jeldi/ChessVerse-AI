import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/ai_personas.dart';
import '../../../core/local_game_archive.dart';
import '../../analysis/domain/mistake_bank.dart';
import '../../analysis/presentation/mistake_bank_screen.dart';
import '../data/daily_sprint.dart';

class DailySprintCard extends StatefulWidget {
  const DailySprintCard({
    super.key,
    required this.sprint,
    required this.puzzle,
    required this.challenge,
  });
  final DailySprint sprint;
  final Future<void> Function(String) puzzle;
  final Future<void> Function(AiPersona, bool, bool) challenge;

  @override
  State<DailySprintCard> createState() => _DailySprintCardState();
}

class _DailySprintCardState extends State<DailySprintCard>
    with WidgetsBindingObserver {
  DailySprint get sprint => widget.sprint;
  bool busy = false, useTrial = false, useBoard = false;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        ModalRoute.of(context)?.isCurrent == true) {
      unawaited(sprint.refresh());
    }
  }

  Future<void> run(Future<void> Function() action) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await action();
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget task(
    String label,
    int reward,
    bool done,
    Future<void> Function() tap,
  ) => ListTile(
    dense: true,
    contentPadding: EdgeInsets.zero,
    leading: Icon(
      done ? Icons.check_circle : Icons.play_circle_outline,
      color: const Color(0xff59ded0),
    ),
    title: Text(
      label,
      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
    ),
    trailing: Text(
      done ? 'Done' : '+$reward',
      style: const TextStyle(color: Color(0xffffd166)),
    ),
    onTap: done || busy ? null : () => run(tap),
  );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: sprint,
    builder: (context, _) {
      final s = sprint.status;
      if (s == null) return const SizedBox.shrink();
      final rival = aiPersonas[s.champion];
      final left = s.remaining;
      final done =
          (left.isEmpty ? 1 : 0) + (s.game ? 1 : 0) + (s.retry ? 1 : 0);
      final nextDay = s.streak + (s.done ? 0 : 1);
      final bonus =
          25 +
          switch (nextDay % 7) {
            1 => 10,
            3 => 30,
            _ => 0,
          };
      Future<void> play() =>
          widget.challenge(rival, s.trial && useTrial, s.board && useBoard);
      return Card(
        margin: const EdgeInsets.only(bottom: 14),
        color: const Color(0xff0e2336),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.local_fire_department,
                    color: Color(0xffffd166),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      s.done ? 'Sprint complete!' : 'Daily sprint  •  $done/3',
                      style: const TextStyle(
                        fontSize: 18,
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Refresh progress',
                    onPressed: busy ? null : () => run(sprint.refresh),
                    icon: const Icon(Icons.refresh, color: Colors.white70),
                  ),
                ],
              ),
              Text(
                '${s.streak} day streak  •  Best ${s.best} days',
                style: const TextStyle(color: Color(0xff59ded0)),
              ),
              const SizedBox(height: 8),
              LinearProgressIndicator(
                value: done / 3,
                color: const Color(0xff59ded0),
                backgroundColor: Colors.white12,
              ),
              if (!s.done) ...[
                task(
                  'Solve 3 puzzles  •  ${3 - left.length}/3',
                  10,
                  left.isEmpty,
                  () => widget.puzzle(left.first),
                ),
                task(
                  'Finish an AI game by mate or draw · ${rival.name}',
                  20,
                  s.game,
                  play,
                ),
                task(
                  'Retry a mistake or solve a bonus puzzle',
                  10,
                  s.retry,
                  () async {
                    final item = MistakeBank.all(LocalGameArchive.games)
                        .where((i) => i.isPlayable)
                        .firstOrNull;
                    if (item == null || sprint.unverified) {
                      await widget.puzzle(s.puzzles.last);
                      return;
                    }
                    await Navigator.of(context).push<void>(
                      MaterialPageRoute(
                        builder: (_) => MistakeBankScreen(
                          sprint: sprint,
                          initialItemIds: [item.id],
                        ),
                      ),
                    );
                  },
                ),
                if (!s.retry)
                  TextButton(
                    onPressed: busy
                        ? null
                        : () => run(() => widget.puzzle(s.puzzles.last)),
                    child: Text(
                      sprint.unverified
                          ? 'Review not verified · Play bonus puzzle'
                          : 'Play bonus puzzle instead',
                    ),
                  ),
              ],
              Text(
                s.done
                    ? 'All rewards credited. New tasks at 00:00 UTC.'
                    : 'Finish all three for $bonus extra coins.',
                style: const TextStyle(color: Color(0xffffd166)),
              ),
              if (sprint.offline)
                const Text(
                  'Sync paused. Tap refresh to retry.',
                  style: TextStyle(color: Colors.white70),
                ),
              if (s.best >= 5)
                const Chip(
                  avatar: Icon(Icons.workspace_premium),
                  label: Text('Five-day finisher'),
                ),
              if (s.trial)
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Crimson 3D trial · Daily rival'),
                  value: useTrial,
                  onChanged: (v) => setState(() => useTrial = v),
                ),
              if (s.board)
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Aurora board · Daily rival'),
                  value: useBoard,
                  onChanged: (v) => setState(() => useBoard = v),
                ),
              if (s.game && (s.trial || s.board))
                TextButton(
                  onPressed: busy ? null : () => run(play),
                  child: Text('Play ${rival.name} again'),
                ),
              const ExpansionTile(
                tilePadding: EdgeInsets.zero,
                title: Text(
                  'Streak rewards',
                  style: TextStyle(color: Colors.white),
                ),
                children: [
                  Text(
                    'Each week: Day 1 +10 coins, Day 3 +30 coins, Day 7 Crimson 3D pieces for 24 hours. Earn a badge at 5 days and a permanent Aurora board at 30 days. Cosmetics are optional for daily rival games.',
                    style: TextStyle(color: Colors.white70),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    },
  );
}
