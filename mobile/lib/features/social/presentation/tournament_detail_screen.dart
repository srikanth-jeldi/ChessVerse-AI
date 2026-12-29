import '../../../core/widgets/player_avatar.dart';

import 'package:chessverse_ai/core/app_ui_localizations.dart';

import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/ads/banner_ad_slot.dart';
import '../../../core/desktop_navigation_bridge.dart';
import '../../../core/zoko_preview/zoko_preview.dart';
import '../data/community_api.dart';
import '../../shop/presentation/cosmetic_shop_screen.dart';
import '../data/social_api.dart';
import 'tournament_circuit_view.dart';
import '../../../core/local_game_archive.dart';
import '../../../core/notifications/daily_reminder_service.dart';
import '../../online/data/online_match_api.dart';
import '../../online/presentation/match_history_screen.dart';
import '../domain/tournament_readiness.dart';

class TournamentDetailScreen extends StatefulWidget {
  const TournamentDetailScreen({
    required this.id,
    required this.token,
    required this.api,
    this.onlineApi = const OnlineMatchApi(),
    this.onOpenMatch,
    super.key,
  });
  final String id, token;
  final CommunityApi api;
  final OnlineMatchApi onlineApi;
  final Future<void> Function(OnlineMatchDto match)? onOpenMatch;

  @override
  State<TournamentDetailScreen> createState() => _TournamentDetailScreenState();
}

class _TournamentDetailScreenState extends State<TournamentDetailScreen> {
  TournamentDetailDto? detail;
  String? error;
  String? actionError;
  bool busy = false;
  bool _openingMatch = false;
  Timer? _refreshTimer;

  @override
  void initState() {
    super.initState();
    _load();
    _refreshTimer = Timer.periodic(
      const Duration(seconds: 15),
      (_) => _load(silent: true),
    );
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    super.dispose();
  }

  Future<void> _load({bool silent = false}) async {
    try {
      final value = await widget.api.tournamentDetail(widget.token, widget.id);
      if (mounted) {
        setState(() {
          detail = value;
          error = null;
        });
      }
    } catch (exception) {
      if (mounted && !silent) setState(() => error = exception.toString());
    }
  }

  Future<void> _openMatch(String matchId) async {
    if (_openingMatch) return;
    setState(() => _openingMatch = true);
    try {
      final match = await widget.onlineApi.getMatch(widget.token, matchId);
      if (!mounted) return;
      if (match.status == 'FINISHED') {
        await Navigator.of(context).push<void>(
          MaterialPageRoute<void>(
            builder: (_) => OnlineMatchReplayScreen(match: match),
          ),
        );
      } else if (match.isActive && widget.onOpenMatch != null) {
        await widget.onOpenMatch!(match);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: UiText('This match is no longer active.')),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: UiText('Unable to open your board. Please try again.'),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _openingMatch = false);
        unawaited(_load(silent: true));
      }
    }
  }

  Future<void> _toggle() async {
    final value = detail;
    if (value == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: UiText(
          value.joined
              ? 'Withdraw from tournament?'
              : 'Confirm tournament registration',
        ),
        content: Text(
          value.joined
              ? 'Your ${value.entryCoins} reserved play coins will be returned because registration is still open.'
              : '${value.entryCoins} play coins will be reserved. Return when the event becomes LIVE, open your pairing, and play each round to advance.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const UiActionText('CANCEL'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: UiActionText(value.joined ? 'WITHDRAW' : 'REGISTER NOW'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => busy = true);
    try {
      await widget.api.tournament(widget.token, widget.id, !value.joined);
      if (ZokoPreview.enabled && value.entryCoins > 0) {
        DesktopNavigationBridge.walletRevision.value++;
      }
      if (value.joined) {
        await DailyReminderService.instance.cancelTournamentReminders(value.id);
      } else if (value.startsAt != null) {
        await DailyReminderService.instance.scheduleTournamentReminders(
          tournamentId: value.id,
          tournamentName: value.name,
          startsAt: value.startsAt!,
        );
      }
      if (mounted) setState(() => actionError = null);
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: UiText(
              value.joined
                  ? 'Tournament withdrawal complete. Entry coins returned.'
                  : 'Registration confirmed. We will place you in the bracket automatically.',
            ),
          ),
        );
      }
    } on SocialException catch (exception) {
      if (mounted) setState(() => actionError = exception.message);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _earnCoins() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => CosmeticShopScreen(token: widget.token),
      ),
    );
    if (mounted) setState(() => actionError = null);
  }

  @override
  Widget build(BuildContext context) {
    final value = detail;
    return Scaffold(
      backgroundColor: const Color(0xFF030A12),
      // Reserve real layout space: an overlaid FAB obscured the final
      // fair-play card, especially with long translations and large text.
      bottomNavigationBar: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (value?.status == 'OPEN')
              Padding(
                key: const ValueKey<String>('tournament-action-footer'),
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    key: const ValueKey<String>('tournament-sticky-register'),
                    onPressed: busy ? null : _toggle,
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFFE0AD42),
                      foregroundColor: const Color(0xFF07111B),
                      minimumSize: const Size(0, 56),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 14,
                      ),
                    ),
                    icon: busy
                        ? const SizedBox.square(
                            dimension: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Icon(
                            value!.joined
                                ? Icons.verified_rounded
                                : Icons.how_to_reg_rounded,
                          ),
                    label: UiActionText(
                      value!.joined ? 'REGISTRATION CONFIRMED' : 'REGISTER NOW',
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontWeight: FontWeight.w900),
                    ),
                  ),
                ),
              ),
            const BannerAdSlot(),
          ],
        ),
      ),
      appBar: AppBar(
        backgroundColor: const Color(0xFF071421),
        title: Text(value?.name ?? 'World Chess Circuit'),
      ),
      body: error != null
          ? _LoadError(message: error!, onRetry: _load)
          : value == null
          ? const Center(
              child: CircularProgressIndicator(color: Color(0xFFE2B54E)),
            )
          : TournamentDetailContent(
              detail: value,
              busy: busy,
              actionError: actionError,
              onToggle: _toggle,
              onEarnCoins: _earnCoins,
              onRefresh: _load,
              onOpenMatch: _openingMatch ? null : _openMatch,
            ),
    );
  }
}

class TournamentDetailContent extends StatelessWidget {
  const TournamentDetailContent({
    required this.detail,
    required this.busy,
    required this.onToggle,
    this.actionError,
    this.onEarnCoins,
    required this.onRefresh,
    this.onOpenMatch,
    super.key,
  });
  final TournamentDetailDto detail;
  final bool busy;
  final String? actionError;
  final Future<void> Function() onToggle;
  final Future<void> Function()? onEarnCoins;
  final Future<void> Function() onRefresh;
  final Future<void> Function(String matchId)? onOpenMatch;

  @override
  Widget build(BuildContext context) {
    final theme = CircuitTheme.forName(detail.name);
    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
        children: <Widget>[
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1120),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  if (detail.startsAt != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: UiText(
                        'Starts at {0} (your local time)',
                        values: [
                          '${MaterialLocalizations.of(context).formatMediumDate(detail.startsAt!.toLocal())} '
                              '${MaterialLocalizations.of(context).formatTimeOfDay(TimeOfDay.fromDateTime(detail.startsAt!.toLocal()))} '
                              '${detail.startsAt!.toLocal().timeZoneName}',
                        ],
                      ),
                    ),
                  for (final round in detail.rounds)
                    for (final pairing in round.pairings.where(
                      (p) => p.mine && p.status == 'ACTIVE',
                    ))
                      Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: _PairingCard(
                          roundNumber: round.number,
                          pairing: pairing,
                          onOpenMatch: onOpenMatch,
                        ),
                      ),
                  const UiText(
                    'Join your match within 30 seconds of pairing. You have a 30-second grace period. Clocks start when both players join. During play, you have 2 minutes to reconnect and your clock keeps running.',
                  ),
                  const SizedBox(height: 12),
                  _RegistrationPanel(
                    detail: detail,
                    busy: busy,
                    actionError: actionError,
                    onToggle: onToggle,
                    onEarnCoins: onEarnCoins ?? onToggle,
                  ),
                  const SizedBox(height: 16),
                  _TournamentHero(detail: detail, theme: theme),
                  const SizedBox(height: 16),
                  _TournamentPreparation(
                    readiness: TournamentReadiness.fromGames(
                      LocalGameArchive.games,
                    ),
                  ),
                  const SizedBox(height: 16),
                  _TournamentGuide(detail: detail),
                  const SizedBox(height: 16),
                  _TournamentRewardVault(detail: detail, theme: theme),
                  if (detail.champion != null) ...<Widget>[
                    const SizedBox(height: 16),
                    _ChampionCard(
                      player: detail.champion!,
                      runnerUp: detail.runnerUp,
                      theme: theme,
                    ),
                  ],
                  const SizedBox(height: 26),
                  if (_MyTournamentStatus.forDetail(detail)
                      case final status?) ...<Widget>[
                    status,
                    const SizedBox(height: 16),
                  ],
                  _SectionHeading(
                    icon: Icons.account_tree_rounded,
                    title: uiText(context, 'TOURNAMENT BRACKET'),
                    subtitle: uiText(
                      context,
                      'Rounds advance automatically after verified results',
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (detail.rounds.isEmpty)
                    const _BracketPending()
                  else
                    _BracketGrid(
                      rounds: detail.rounds,
                      currentRound: detail.currentRound,
                      onOpenMatch: onOpenMatch,
                    ),
                  const SizedBox(height: 24),
                  const _FairPlayNotice(),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MyTournamentStatus extends StatelessWidget {
  const _MyTournamentStatus({
    required this.title,
    required this.body,
    required this.icon,
  });
  final String title, body;
  final IconData icon;

  static Widget? forDetail(TournamentDetailDto detail) {
    final mine = detail.rounds
        .expand((round) => round.pairings)
        .where((pairing) => pairing.mine)
        .toList(growable: false);
    if (mine.isEmpty) return null;
    final current = mine.last;
    if (current.status == 'PENDING') {
      return const _MyTournamentStatus(
        icon: Icons.schedule,
        title: 'Registered players · provisional pairings',
        body: 'Your opponent is shown below. Pairings lock when registration closes.',
      );
    }
    if (current.status == 'BYE') {
      return const _MyTournamentStatus(
        icon: Icons.fast_forward_rounded,
        title: 'YOU ADVANCE AUTOMATICALLY',
        body: 'You received a bye this round. The next round appears automatically after the other boards finish.',
      );
    }
    if (current.status == 'ACTIVE' && current.matchId != null) {
      return const _MyTournamentStatus(
        icon: Icons.sports_esports_rounded,
        title: 'YOUR MATCH IS READY',
        body: 'Tap Enter / Resume game on your pairing. Return here between rounds; boards never open automatically.',
      );
    }
    return const _MyTournamentStatus(
      icon: Icons.hourglass_top_rounded,
      title: 'WAITING FOR THE NEXT ROUND',
      body: 'Results are verified automatically. This screen refreshes every 15 seconds when the next pairing is ready.',
    );
  }

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: const Color(0xFF0B2A31),
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: const Color(0xFF59E4C8)),
    ),
    child: Row(
      children: <Widget>[
        Icon(icon, color: const Color(0xFFFFD66F), size: 32),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                uiText(context, title),
                style: const TextStyle(
                  color: Color(0xFFFFD66F),
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                uiText(context, body),
                style: const TextStyle(color: Color(0xFFC7D4DE), height: 1.35),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _TournamentPreparation extends StatelessWidget {
  const _TournamentPreparation({required this.readiness});
  final TournamentReadiness readiness;

  @override
  Widget build(BuildContext context) => Container(
    key: const ValueKey<String>('tournament-ai-preparation'),
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(22),
      gradient: const LinearGradient(
        colors: <Color>[Color(0xFF092B36), Color(0xFF081725)],
      ),
      border: Border.all(color: const Color(0xFF38BFAE)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            const Icon(
              Icons.psychology_alt_rounded,
              color: Color(0xFF63E1CD),
              size: 30,
            ),
            const SizedBox(width: 10),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  UiText(
                    'AI TOURNAMENT PREPARATION',
                    style: TextStyle(
                      color: Color(0xFFFFD66F),
                      fontWeight: FontWeight.w900,
                      letterSpacing: .8,
                    ),
                  ),
                  UiText(
                    'Evidence from your latest tracked games',
                    style: TextStyle(color: Color(0xFF9FB3C2), fontSize: 12),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFF0A2030),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFF4ED7C2)),
              ),
              child: Text(
                readiness.score == null ? '—' : '${readiness.score}%',
                style: const TextStyle(
                  color: Color(0xFF64E4D1),
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          readiness.headline,
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 5),
        UiText(
          '{0} • {1} games',
          values: [readiness.confidence, readiness.gamesAnalysed],
          style: const TextStyle(color: Color(0xFF72B9FF), fontSize: 11),
        ),
        const SizedBox(height: 14),
        _PreparationItem(
          icon: Icons.auto_stories_rounded,
          title: uiText(context, 'OPENING CHECK'),
          body: readiness.openingInsight,
        ),
        _PreparationItem(
          icon: Icons.timer_outlined,
          title: uiText(context, 'CLOCK PLAN'),
          body: readiness.timeAdvice,
        ),
        _PreparationItem(
          icon: Icons.school_rounded,
          title: uiText(context, 'RECOMMENDED LESSON'),
          body: readiness.recommendedLesson,
        ),
        _PreparationItem(
          icon: Icons.speed_rounded,
          title: uiText(context, 'TIME CONTROL'),
          body: readiness.timeControlAdvice,
        ),
      ],
    ),
  );
}

class _PreparationItem extends StatelessWidget {
  const _PreparationItem({
    required this.icon,
    required this.title,
    required this.body,
  });
  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 11),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: const Color(0xFF58D8C3), size: 21),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                title,
                style: const TextStyle(
                  color: Color(0xFFFFD66F),
                  fontSize: 11,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                body,
                style: const TextStyle(
                  color: Color(0xFFC1CDD6),
                  fontSize: 13,
                  height: 1.3,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _TournamentRewardVault extends StatelessWidget {
  const _TournamentRewardVault({required this.detail, required this.theme});
  final TournamentDetailDto detail;
  final CircuitTheme theme;

  String get cadence => switch (detail.cadenceDays) {
    7 => 'WEEKLY',
    14 => 'EVERY 2 WEEKS',
    30 => 'MONTHLY',
    60 => 'EVERY 2 MONTHS',
    90 => 'SEASON FINAL',
    _ => 'SPECIAL EVENT',
  };

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(24),
      gradient: LinearGradient(
        colors: <Color>[
          theme.colors.first.withValues(alpha: .96),
          theme.colors[1].withValues(alpha: .74),
          const Color(0xFF09131E),
        ],
      ),
      border: Border.all(color: theme.colors.last),
      boxShadow: <BoxShadow>[
        BoxShadow(
          color: theme.colors.last.withValues(alpha: .18),
          blurRadius: 24,
          offset: const Offset(0, 10),
        ),
      ],
    ),
    child: LayoutBuilder(
      builder: (context, constraints) {
        final bool compact = constraints.maxWidth < 650;
        final Widget badge = TweenAnimationBuilder<double>(
          tween: Tween<double>(begin: .84, end: 1),
          duration: const Duration(milliseconds: 850),
          curve: Curves.easeOutBack,
          builder: (_, value, child) =>
              Transform.scale(scale: value, child: child),
          child: Container(
            width: 126,
            height: 126,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: <Color>[
                  theme.colors.last.withValues(alpha: .8),
                  theme.colors[1],
                  const Color(0xFF06101B),
                ],
              ),
              border: Border.all(color: const Color(0xFFFFDC7B), width: 2),
              boxShadow: const <BoxShadow>[
                BoxShadow(color: Color(0x66F2B94B), blurRadius: 28),
              ],
            ),
            child: Stack(
              alignment: Alignment.center,
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.all(18),
                  child: Image.asset(
                    theme.trophyArtwork,
                    fit: BoxFit.contain,
                    semanticLabel: '${theme.city} championship trophy',
                  ),
                ),
                const Positioned(
                  right: 16,
                  bottom: 16,
                  child: Icon(
                    Icons.workspace_premium_rounded,
                    color: Color(0xFF5DE1C9),
                    size: 30,
                  ),
                ),
              ],
            ),
          ),
        );
        final Widget rewards = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: UiText(
                    '3D CITY REWARD VAULT • {0}',
                    values: [cadence],
                    style: const TextStyle(
                      color: Color(0xFFFFD66F),
                      fontWeight: FontWeight.w900,
                      letterSpacing: .8,
                    ),
                  ),
                ),
                UiText(
                  '{0}+ PLAYERS',
                  values: [detail.minimumPlayers],
                  style: const TextStyle(
                    color: Color(0xFF63DFC9),
                    fontSize: 11,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 7),
            Text(
              detail.badgeCode.replaceAll('_', ' '),
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 9,
              runSpacing: 9,
              children: <Widget>[
                _RewardChip(
                  icon: Icons.emoji_events_rounded,
                  label: uiText(context, 'CHAMPION'),
                  coins: detail.championBonus,
                  color: const Color(0xFFFFD66F),
                ),
                _RewardChip(
                  icon: Icons.military_tech_rounded,
                  label: uiText(context, 'RUNNER-UP'),
                  coins: detail.runnerUpBonus,
                  color: const Color(0xFFC7D7E7),
                ),
                _RewardChip(
                  icon: Icons.verified_rounded,
                  label: uiText(context, 'PARTICIPATION'),
                  coins: detail.participationBonus,
                  color: const Color(0xFF63DFC9),
                ),
              ],
            ),
            const SizedBox(height: 11),
            UiText(
              'Champion also wins the live {0}-coin entry pool. Every verified entrant receives the city badge.',
              values: [detail.prizePool],
              style: const TextStyle(color: Color(0xFFB9C9D7), height: 1.35),
            ),
          ],
        );
        if (compact) {
          return Column(
            children: <Widget>[badge, const SizedBox(height: 16), rewards],
          );
        }
        return Row(
          children: <Widget>[
            badge,
            const SizedBox(width: 22),
            Expanded(child: rewards),
          ],
        );
      },
    ),
  );
}

class _RewardChip extends StatelessWidget {
  const _RewardChip({
    required this.icon,
    required this.label,
    required this.coins,
    required this.color,
  });
  final IconData icon;
  final String label;
  final int coins;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    decoration: BoxDecoration(
      color: const Color(0xB2071623),
      borderRadius: BorderRadius.circular(15),
      border: Border.all(color: color.withValues(alpha: .55)),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Icon(icon, color: color, size: 20),
        const SizedBox(width: 7),
        Flexible(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                label,
                style: const TextStyle(
                  color: Color(0xFFAFC0CE),
                  fontSize: 9,
                  fontWeight: FontWeight.w800,
                ),
              ),
              UiText(
                '+{0} COINS',
                values: [coins],
                style: TextStyle(color: color, fontWeight: FontWeight.w900),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _TournamentHero extends StatelessWidget {
  const _TournamentHero({required this.detail, required this.theme});
  final TournamentDetailDto detail;
  final CircuitTheme theme;

  String get _schedule {
    if (detail.status == 'ACTIVE') return 'LIVE NOW';
    if (detail.status == 'FINISHED') return 'TOURNAMENT COMPLETE';
    final starts = detail.startsAt;
    if (starts == null) return 'REGISTRATION OPEN';
    final remaining = starts.difference(DateTime.now());
    if (remaining.isNegative) return 'STARTING SOON';
    if (remaining.inDays > 0) {
      return 'STARTS IN ${remaining.inDays}D ${remaining.inHours % 24}H';
    }
    return 'STARTS IN ${remaining.inHours}H ${remaining.inMinutes % 60}M';
  }

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minHeight: 490),
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(28),
      border: Border.all(color: theme.colors.last),
      boxShadow: <BoxShadow>[
        BoxShadow(
          color: theme.colors[1].withValues(alpha: .35),
          blurRadius: 28,
          offset: const Offset(0, 10),
        ),
      ],
    ),
    child: Stack(
      fit: StackFit.loose,
      children: <Widget>[
        Positioned.fill(child: Image.asset(theme.artwork, fit: BoxFit.cover)),
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: <Color>[
                  theme.colors.first.withValues(alpha: .35),
                  theme.colors[1].withValues(alpha: .72),
                  const Color(0xFF040A12),
                ],
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  _StatusBadge(status: detail.status, label: _schedule),

                  _StatusBadge(
                    status: 'FAIR',
                    label: uiText(context, 'FAIR PLAY'),
                  ),
                ],
              ),
              const SizedBox(height: 48),
              SizedBox(
                width: 54,
                height: 54,
                child: Image.asset(
                  theme.trophyArtwork,
                  fit: BoxFit.contain,
                  semanticLabel: '${theme.city} championship trophy',
                ),
              ),
              const SizedBox(height: 10),
              Text(
                theme.city,
                style: const TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.5,
                ),
              ),
              Text(
                theme.subtitle,
                style: const TextStyle(
                  color: Color(0xFFFFD66F),
                  fontWeight: FontWeight.w900,
                  letterSpacing: 2.3,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                detail.description,
                style: const TextStyle(
                  color: Color(0xFFD3DEE9),
                  fontSize: 15,
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 17),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: <Widget>[
                  _HeroStat(
                    icon: Icons.timer_outlined,
                    value: '${detail.minutes}+0',
                    label: uiText(context, 'TIME'),
                  ),
                  _HeroStat(
                    icon: Icons.groups_rounded,
                    value: '${detail.players}/${detail.capacity}',
                    label: uiText(context, 'PLAYERS'),
                  ),
                  _HeroStat(
                    icon: Icons.account_tree_rounded,
                    value: detail.currentRound > 0
                        ? '${detail.currentRound}'
                        : '—',
                    label: uiText(context, 'ROUND'),
                  ),
                  _HeroStat(
                    icon: Icons.monetization_on_rounded,
                    value: '${detail.entryCoins}',
                    label: uiText(context, 'ENTRY'),
                  ),
                  _HeroStat(
                    icon: Icons.emoji_events_rounded,
                    value: '${detail.prizePool}',
                    label: uiText(context, 'LIVE POOL'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _RegistrationPanel extends StatelessWidget {
  const _RegistrationPanel({
    required this.detail,
    required this.busy,
    required this.actionError,
    required this.onToggle,
    required this.onEarnCoins,
  });
  final TournamentDetailDto detail;
  final bool busy;
  final String? actionError;
  final Future<void> Function() onToggle;
  final Future<void> Function() onEarnCoins;

  @override
  Widget build(BuildContext context) {
    final fraction = detail.capacity == 0
        ? 0.0
        : (detail.players / detail.capacity).clamp(0.0, 1.0);
    final open = detail.status == 'OPEN';
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        color: const Color(0xFF091827),
        border: Border.all(color: const Color(0xFF294963)),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth < 620;
          final information = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Icon(
                    detail.joined
                        ? Icons.verified_rounded
                        : Icons.how_to_reg_rounded,
                    color: detail.joined
                        ? const Color(0xFF5DE1C9)
                        : const Color(0xFFFFCB64),
                  ),
                  const SizedBox(width: 9),
                  Flexible(
                    child: UiText(
                      detail.status == 'FINISHED'
                          ? 'TOURNAMENT FINISHED'
                          : detail.joined
                          ? 'REGISTRATION CONFIRMED'
                          : 'TOURNAMENT REGISTRATION',
                      style: const TextStyle(
                        fontWeight: FontWeight.w900,
                        letterSpacing: .5,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: LinearProgressIndicator(
                  value: fraction,
                  minHeight: 9,
                  backgroundColor: const Color(0xFF172B3B),
                  color: fraction > .85
                      ? const Color(0xFFFFAA45)
                      : const Color(0xFF42D9C2),
                ),
              ),
              const SizedBox(height: 8),
              UiText(
                '{0} places remaining',
                values: [
                  (detail.capacity - detail.players).clamp(0, detail.capacity),
                ],
                style: const TextStyle(color: Color(0xFFAAB9C7)),
              ),
              const SizedBox(height: 6),
              UiText(
                '{0} play coins reserved on join • {1} current prize pool',
                values: [detail.entryCoins, detail.prizePool],
                style: const TextStyle(
                  color: Color(0xFFFFD66F),
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (detail.status == 'FINISHED') ...<Widget>[
                const SizedBox(height: 8),
                const UiText(
                  'Registration is closed because this tournament is complete. Return to the circuit and choose a tournament marked Registration Open.',
                  style: TextStyle(color: Color(0xFFC1CED9), height: 1.35),
                ),
              ],
              if (actionError != null) ...<Widget>[
                const SizedBox(height: 10),
                Text(
                  actionError!,
                  style: const TextStyle(color: Color(0xFFFF7777)),
                ),
                if (actionError!.toLowerCase().contains('insufficient coins'))
                  TextButton.icon(
                    onPressed: onEarnCoins,
                    icon: const Icon(Icons.smart_display_rounded),
                    label: const UiActionText('Earn free coins'),
                  ),
              ],
            ],
          );
          final action = FilledButton.icon(
            onPressed: !open || busy ? null : onToggle,
            style: FilledButton.styleFrom(
              minimumSize: Size(compact ? double.infinity : 210, 50),
              backgroundColor: detail.joined
                  ? const Color(0xFF173747)
                  : const Color(0xFFD9A536),
              foregroundColor: detail.joined
                  ? const Color(0xFF69E3D1)
                  : const Color(0xFF07111B),
            ),
            icon: busy
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Icon(
                    detail.joined
                        ? Icons.logout_rounded
                        : Icons.emoji_events_rounded,
                  ),
            label: Text(
              !open
                  ? detail.status
                  : detail.joined
                  ? 'WITHDRAW'
                  : 'JOIN TOURNAMENT',
              style: const TextStyle(fontWeight: FontWeight.w900),
            ),
          );
          if (compact) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                information,
                const SizedBox(height: 16),
                action,
              ],
            );
          }
          return Row(
            children: <Widget>[
              Expanded(child: information),
              const SizedBox(width: 24),
              action,
            ],
          );
        },
      ),
    );
  }
}

class _TournamentGuide extends StatelessWidget {
  const _TournamentGuide({required this.detail});

  final TournamentDetailDto detail;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      _SectionHeading(
        icon: Icons.menu_book_rounded,
        title: uiText(context, 'HOW TO PLAY'),
        subtitle: uiText(
          context,
          'Join, find your board and advance through the circuit',
        ),
      ),
      const SizedBox(height: 12),
      LayoutBuilder(
        builder: (context, constraints) {
          final columns = constraints.maxWidth >= 900
              ? 4
              : constraints.maxWidth >= 560
              ? 2
              : 1;
          final width = (constraints.maxWidth - (columns - 1) * 12) / columns;
          const steps = <(IconData, String, String)>[
            (
              Icons.how_to_reg_rounded,
              '1. REGISTER',
              'Tap Join Tournament before registration closes.',
            ),
            (
              Icons.notifications_active_rounded,
              '2. RETURN AT START',
              'Open this page when the tournament status becomes LIVE.',
            ),
            (
              Icons.account_tree_rounded,
              '3. OPEN YOUR BOARD',
              'Find your pairing in the active round and tap the match card.',
            ),
            (
              Icons.emoji_events_rounded,
              '4. ADVANCE',
              'Win your game to enter the next round and chase the crown.',
            ),
          ];
          return Wrap(
            spacing: 12,
            runSpacing: 12,
            children: steps
                .map(
                  (step) => SizedBox(
                    width: width,
                    child: _GuideStep(
                      icon: step.$1,
                      title: step.$2,
                      body: step.$3,
                    ),
                  ),
                )
                .toList(),
          );
        },
      ),
      const SizedBox(height: 16),
      _OfficialRules(detail: detail),
    ],
  );
}

class _GuideStep extends StatelessWidget {
  const _GuideStep({
    required this.icon,
    required this.title,
    required this.body,
  });

  final IconData icon;
  final String title, body;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minHeight: 142),
    padding: const EdgeInsets.all(15),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(18),
      color: const Color(0xFF091827),
      border: Border.all(color: const Color(0xFF294963)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Icon(icon, color: const Color(0xFF5DE1C9), size: 27),
        const SizedBox(height: 12),
        Text(
          title,
          style: const TextStyle(
            color: Color(0xFFFFD66F),
            fontSize: 12,
            fontWeight: FontWeight.w900,
            letterSpacing: .5,
          ),
        ),
        const SizedBox(height: 7),
        Text(
          body,
          style: const TextStyle(
            color: Color(0xFFB7C6D3),
            fontSize: 13,
            height: 1.35,
          ),
        ),
      ],
    ),
  );
}

class _OfficialRules extends StatelessWidget {
  const _OfficialRules({required this.detail});

  final TournamentDetailDto detail;

  @override
  Widget build(BuildContext context) {
    final rules = <String>[
      'Single-elimination: one verified loss ends your tournament run.',
      'Time control: ${detail.minutes} minutes per player with no increment (${detail.minutes}+0).',
      'The event starts with at least ${detail.minimumPlayers} registered players.',
      'Pairings follow registration order; an odd player count can receive a bye.',
      'A draw creates a fresh replay between the same two players.',
      'Your entry is charged once only. Draw replays never charge again.',
      'Withdraw before registration closes for a full entry refund.',
      'If the event is cancelled, reserved entry coins are returned automatically.',
      'Checkmate, resignation or running out of time decides the winner.',
      'Moves and clocks are server-authoritative; only legal moves are accepted.',
      'No engines, outside assistance, account sharing or intentional connection abuse.',
      'Keep a stable connection and return promptly if your network drops.',
      'Join your match within 30 seconds of pairing. You have a 30-second grace period. Clocks start when both players join. During play, you have 2 minutes to reconnect and your clock keeps running.',
    ];
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: const LinearGradient(
          colors: <Color>[Color(0xFF102338), Color(0xFF091522)],
        ),
        border: Border.all(color: const Color(0xFFB48635)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Row(
            children: <Widget>[
              Icon(Icons.gavel_rounded, color: Color(0xFFFFD66F)),
              SizedBox(width: 10),
              Expanded(
                child: UiText(
                  'OFFICIAL TOURNAMENT RULES',
                  style: TextStyle(
                    fontWeight: FontWeight.w900,
                    letterSpacing: .7,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          for (final rule in rules)
            Padding(
              padding: const EdgeInsets.only(bottom: 9),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  const Padding(
                    padding: EdgeInsets.only(top: 3),
                    child: Icon(
                      Icons.check_circle_rounded,
                      size: 16,
                      color: Color(0xFF5DE1C9),
                    ),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      uiText(context, rule),
                      style: const TextStyle(
                        color: Color(0xFFC5D1DC),
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          const Divider(height: 24, color: Color(0xFF385066)),
          Wrap(
            spacing: 16,
            runSpacing: 8,
            children: <Widget>[
              _PointsRule(label: uiText(context, 'REGISTER'), value: '+100 CP'),
              _PointsRule(label: uiText(context, 'EACH WIN'), value: '+250 CP'),
              _PointsRule(
                label: uiText(context, 'CHAMPION'),
                value: '+1000 CP',
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PointsRule extends StatelessWidget {
  const _PointsRule({required this.label, required this.value});

  final String label, value;

  @override
  Widget build(BuildContext context) => Wrap(
    crossAxisAlignment: WrapCrossAlignment.center,
    children: <Widget>[
      Text(
        label,
        style: const TextStyle(
          color: Color(0xFF8FA4B6),
          fontSize: 10,
          fontWeight: FontWeight.w800,
        ),
      ),
      const SizedBox(width: 6),
      Text(
        value,
        style: const TextStyle(
          color: Color(0xFFFFD66F),
          fontWeight: FontWeight.w900,
        ),
      ),
    ],
  );
}

class _BracketGrid extends StatelessWidget {
  const _BracketGrid({
    required this.rounds,
    required this.currentRound,
    required this.onOpenMatch,
  });
  final List<TournamentRoundDto> rounds;
  final int currentRound;
  final Future<void> Function(String matchId)? onOpenMatch;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final width = constraints.maxWidth >= 900
          ? (constraints.maxWidth - 32) / 3
          : constraints.maxWidth >= 600
          ? (constraints.maxWidth - 16) / 2
          : constraints.maxWidth;
      return Wrap(
        spacing: 16,
        runSpacing: 16,
        children: rounds
            .map(
              (round) => SizedBox(
                width: width,
                child: _RoundColumn(
                  round: round,
                  active: round.number == currentRound,
                  onOpenMatch: onOpenMatch,
                ),
              ),
            )
            .toList(),
      );
    },
  );
}

class _RoundColumn extends StatelessWidget {
  const _RoundColumn({
    required this.round,
    required this.active,
    required this.onOpenMatch,
  });
  final TournamentRoundDto round;
  final bool active;
  final Future<void> Function(String matchId)? onOpenMatch;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: const Color(0xFF081624),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(
        color: active ? const Color(0xFFE2B54E) : const Color(0xFF28465C),
      ),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            CircleAvatar(
              radius: 17,
              backgroundColor: active
                  ? const Color(0xFFE2B54E)
                  : const Color(0xFF18344A),
              foregroundColor: active ? const Color(0xFF07111B) : Colors.white,
              child: Text(
                '${round.number}',
                style: const TextStyle(fontWeight: FontWeight.w900),
              ),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Text(
                uiText(
                  context,
                  round.status == 'PENDING'
                      ? 'Registered players · provisional pairings'
                      : _roundName(round.pairings.length),
                ),
                style: const TextStyle(
                  fontWeight: FontWeight.w900,
                  letterSpacing: .5,
                ),
              ),
            ),
            Text(
              round.status,
              style: TextStyle(
                color: active
                    ? const Color(0xFFFFD66F)
                    : const Color(0xFF7F96A8),
                fontSize: 10,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        for (final pairing in round.pairings) ...<Widget>[
          _PairingCard(
            roundNumber: round.number,
            pairing: pairing,
            onOpenMatch: onOpenMatch,
          ),
          const SizedBox(height: 9),
        ],
      ],
    ),
  );

  String _roundName(int boards) => switch (boards) {
    1 => 'FINAL',
    2 => 'SEMIFINAL',
    3 || 4 => 'QUARTERFINAL',
    _ => 'OPENING ROUND',
  };
}

class _PairingCard extends StatelessWidget {
  const _PairingCard({
    required this.roundNumber,
    required this.pairing,
    required this.onOpenMatch,
  });
  final int roundNumber;
  final TournamentPairingDto pairing;
  final Future<void> Function(String matchId)? onOpenMatch;
  @override
  Widget build(BuildContext context) => InkWell(
    onTap: !pairing.mine || pairing.matchId == null || onOpenMatch == null
        ? null
        : () => onOpenMatch!(pairing.matchId!),
    borderRadius: BorderRadius.circular(14),
    child: Container(
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: pairing.mine ? const Color(0xFF12393D) : const Color(0xFF0D2132),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: pairing.mine
              ? const Color(0xFF59E4C8)
              : const Color(0xFF24455D),
          width: pairing.mine ? 2 : 1,
        ),
      ),
      child: Column(
        children: <Widget>[
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: <Widget>[
              Text(
                '${uiText(context, 'ROUND')} $roundNumber · '
                '${UiCopy.format('BOARD {0}', [pairing.board])}',
                style: const TextStyle(
                  color: Color(0xFF77B9EE),
                  fontSize: 10,
                  fontWeight: FontWeight.w900,
                ),
              ),

              if (pairing.mine)
                const Padding(
                  padding: EdgeInsets.only(right: 8),
                  child: UiText(
                    'YOUR BOARD',
                    style: TextStyle(
                      color: Color(0xFFFFD66F),
                      fontSize: 10,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              if (pairing.matchId != null)
                const Icon(
                  Icons.sports_esports_rounded,
                  color: Color(0xFF5DDFC9),
                  size: 17,
                ),
            ],
          ),
          const SizedBox(height: 8),
          _PlayerRow(
            player: pairing.white,
            winner:
                pairing.winner != null &&
                pairing.winner?.id == pairing.white?.id,
          ),
          const Divider(height: 12, color: Color(0xFF274257)),
          _PlayerRow(
            player: pairing.black,
            winner:
                pairing.winner != null &&
                pairing.winner?.id == pairing.black?.id,
            emptyLabel: pairing.status == 'BYE'
                ? 'BYE · Advances automatically'
                : 'Awaiting opponent',
          ),
          if (pairing.result != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                pairing.result!,
                textAlign: TextAlign.center,
                textDirection: TextDirection.ltr,
              ),
            ),
          if (pairing.mine && pairing.matchId != null) ...[
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: onOpenMatch == null
                    ? null
                    : () => onOpenMatch!(pairing.matchId!),
                icon: const Icon(Icons.play_arrow_rounded),
                label: UiActionText(
                  pairing.status == 'ACTIVE'
                      ? 'Enter / Resume game'
                      : 'View result',
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          ],
        ],
      ),
    ),
  );
}

class _PlayerRow extends StatelessWidget {
  const _PlayerRow({
    required this.player,
    required this.winner,
    this.emptyLabel = 'Awaiting opponent',
  });
  final TournamentPlayerDto? player;
  final bool winner;
  final String emptyLabel;
  @override
  Widget build(BuildContext context) => Row(
    children: <Widget>[
      PlayerAvatar(
        photoUrl: player?.photoUrl,
        name: player?.name ?? '?',
        radius: 14,
        backgroundColor: const Color(0xFF1D3B50),
      ),
      const SizedBox(width: 8),
      Expanded(
        child: Text(
          player?.name ?? emptyLabel,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: winner ? const Color(0xFFFFD66F) : Colors.white,
            fontWeight: winner ? FontWeight.w900 : FontWeight.w600,
          ),
        ),
      ),
      if (winner)
        const Icon(
          Icons.workspace_premium_rounded,
          color: Color(0xFFFFD66F),
          size: 17,
        ),
    ],
  );
}

class _ChampionCard extends StatelessWidget {
  const _ChampionCard({
    required this.player,
    required this.runnerUp,
    required this.theme,
  });
  final TournamentPlayerDto player;
  final TournamentPlayerDto? runnerUp;
  final CircuitTheme theme;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(22),
      gradient: LinearGradient(
        colors: <Color>[
          theme.colors.first,
          theme.colors[1],
          const Color(0xFF3E2A0A),
        ],
      ),
      border: Border.all(color: const Color(0xFFFFD66F)),
    ),
    child: Row(
      children: <Widget>[
        const Icon(
          Icons.emoji_events_rounded,
          size: 52,
          color: Color(0xFFFFD66F),
        ),
        const SizedBox(width: 15),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const UiText(
                'CIRCUIT CHAMPION',
                style: TextStyle(
                  color: Color(0xFFFFD66F),
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                player.name,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                ),
              ),
              if (runnerUp != null) ...<Widget>[
                const SizedBox(height: 5),
                UiText(
                  'Runner-up • {0}',
                  values: [runnerUp!.name],
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Color(0xFFC7D7E7)),
                ),
              ],
            ],
          ),
        ),
      ],
    ),
  );
}

class _BracketPending extends StatelessWidget {
  const _BracketPending();
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(26),
    decoration: BoxDecoration(
      color: const Color(0xFF081624),
      borderRadius: BorderRadius.circular(22),
      border: Border.all(color: const Color(0xFF294963)),
    ),
    child: const Column(
      children: <Widget>[
        Icon(Icons.account_tree_outlined, size: 48, color: Color(0xFFE2B54E)),
        SizedBox(height: 12),
        UiText(
          'Bracket unlocks when the tournament starts',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
        ),
        SizedBox(height: 7),
        UiText(
          'Registered players are seeded automatically and every result is server verified.',
          textAlign: TextAlign.center,
          style: TextStyle(color: Color(0xFFAAB9C7), height: 1.35),
        ),
      ],
    ),
  );
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({
    required this.icon,
    required this.title,
    required this.subtitle,
  });
  final IconData icon;
  final String title, subtitle;
  @override
  Widget build(BuildContext context) => Row(
    children: <Widget>[
      Icon(icon, color: const Color(0xFFE2B54E), size: 28),
      const SizedBox(width: 10),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              title,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
            ),
            Text(
              subtitle,
              style: const TextStyle(color: Color(0xFF91A5B5), fontSize: 12),
            ),
          ],
        ),
      ),
    ],
  );
}

class _HeroStat extends StatelessWidget {
  const _HeroStat({
    required this.icon,
    required this.value,
    required this.label,
  });
  final IconData icon;
  final String value, label;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
    decoration: BoxDecoration(
      color: const Color(0xCC07121E),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      children: <Widget>[
        Icon(icon, color: const Color(0xFF72BDFC), size: 19),
        const SizedBox(width: 7),
        Text(value, style: const TextStyle(fontWeight: FontWeight.w900)),
        const SizedBox(width: 5),
        Text(
          label,
          style: const TextStyle(color: Color(0xFF8FA4B4), fontSize: 9),
        ),
      ],
    ),
  );
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.status, required this.label});
  final String status, label;
  @override
  Widget build(BuildContext context) {
    final live = status == 'ACTIVE';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: const Color(0xD907121E),
        borderRadius: BorderRadius.circular(99),
        border: Border.all(
          color: live ? const Color(0xFFFF6E6E) : const Color(0xFF547796),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(
            live ? Icons.circle : Icons.shield_rounded,
            color: live ? const Color(0xFFFF6E6E) : const Color(0xFF67DFC9),
            size: 10,
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 9,
                fontWeight: FontWeight.w900,
                letterSpacing: .5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FairPlayNotice extends StatelessWidget {
  const _FairPlayNotice();
  @override
  Widget build(BuildContext context) => Container(
    key: const ValueKey<String>('tournament-fair-play-notice'),
    padding: const EdgeInsets.all(15),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(18),
      color: const Color(0xFF073031),
      border: Border.all(color: const Color(0xFF2F9F91)),
    ),
    child: const Row(
      children: <Widget>[
        Icon(Icons.verified_user_rounded, color: Color(0xFF5DE1C9)),
        SizedBox(width: 11),
        Expanded(
          child: UiText(
            'Server-validated moves · Authoritative clocks · Auditable tournament results',
            style: TextStyle(color: Color(0xFFB8D8D3), height: 1.3),
          ),
        ),
      ],
    ),
  );
}

class _LoadError extends StatelessWidget {
  const _LoadError({required this.message, required this.onRetry});
  final String message;
  final Future<void> Function() onRetry;
  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          const Icon(
            Icons.cloud_off_rounded,
            size: 50,
            color: Color(0xFFFF8A72),
          ),
          const SizedBox(height: 12),
          Text(message, textAlign: TextAlign.center),
          const SizedBox(height: 14),
          OutlinedButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh),
            label: const UiActionText('Retry'),
          ),
        ],
      ),
    ),
  );
}
