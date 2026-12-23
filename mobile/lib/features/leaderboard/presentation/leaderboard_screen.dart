import 'package:chessverse_ai/core/app_ui_localizations.dart';
import 'package:flutter/material.dart';

import '../../../core/layout/app_breakpoints.dart';
import '../../../core/local_game_archive.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/desktop_app_sidebar.dart';
import '../../../core/widgets/skeleton_loader.dart';
import '../../auth/data/auth_session_store.dart';
import '../../online/data/online_match_api.dart';
import '../../social/presentation/social_hub_screen.dart';
import '../data/leaderboard_api.dart';
import 'coin_rankings_screen.dart';

class LeaderboardScreen extends StatefulWidget {
  const LeaderboardScreen({
    this.profilePhotoUrl,
    this.onHome,
    this.onPlay,
    this.onMyGames,
    this.onPuzzles,
    this.onLearn,
    this.onProfile,
    this.onCommunity,
    this.onCollection,
    this.onOpenMatch,
    super.key,
  });

  final String? profilePhotoUrl;
  final VoidCallback? onHome;
  final VoidCallback? onPlay;
  final VoidCallback? onMyGames;
  final VoidCallback? onPuzzles;
  final VoidCallback? onLearn;
  final VoidCallback? onProfile;
  final VoidCallback? onCommunity;
  final VoidCallback? onCollection;
  final Future<void> Function(OnlineMatchDto)? onOpenMatch;

  @override
  State<LeaderboardScreen> createState() => _LeaderboardScreenState();
}

typedef _LeaderboardResult = ({LeaderboardDto? board, String? error});

class _LeaderboardScreenState extends State<LeaderboardScreen> {
  static const LeaderboardApi _api = LeaderboardApi();
  String _scope = 'global';
  bool _ratingMode = false;
  late Future<_LeaderboardResult> _leaderboard = _load(_scope);
  bool _naturalUserRowVisible = false;

  Future<_LeaderboardResult> _load(String scope) async {
    try {
      final session = await const AuthSessionStore().read();
      if (session == null) {
        return (board: _previewLeaderboard(scope), error: null);
      }
      final String country = LocalGameArchive.profileCountry;
      if (country.isNotEmpty && country != 'Unknown') {
        await _api.syncCountry(session.token, country);
      }
      final board = await _api.load(
        session.token,
        scope: scope,
        country: scope == 'country' ? country : null,
      );
      return (board: board, error: null);
    } on LeaderboardException catch (error) {
      return (board: null, error: error.message);
    } catch (_) {
      return (
        board: null,
        error: 'Rankings are temporarily unavailable. Pull to retry.',
      );
    }
  }

  LeaderboardDto _previewLeaderboard(String scope) {
    const List<(String, String, int, int, int, int)> sample =
        <(String, String, int, int, int, int)>[
          ('MagnusCarlsen', 'Norway', 2405, 13, 10, 2),
          ('Hikaru', 'USA', 2341, 12, 9, 2),
          ('FabianoCaruana', 'USA', 2267, 11, 8, 2),
          ('hello buddy', 'India', 1197, 13, 8, 5),
          ('Guest 475580', 'India', 1148, 10, 7, 2),
          ('Guest 951958', 'Unknown', 1123, 9, 6, 3),
          ('Guest 974045', 'India', 1098, 8, 5, 2),
          ('Guest 653724', 'India', 1072, 7, 5, 2),
        ];
    final List<LeaderboardEntryDto> entries = <LeaderboardEntryDto>[
      for (int index = 0; index < sample.length; index++)
        LeaderboardEntryDto(
          rank: index + 1,
          playerId: 'preview-${index + 1}',
          displayName: sample[index].$1,
          country: sample[index].$2,
          rating: sample[index].$3,
          gamesPlayed: sample[index].$4,
          wins: sample[index].$5,
          draws: sample[index].$4 - sample[index].$5 - sample[index].$6,
          losses: sample[index].$6,
          careerCoinsWon: sample[index].$5 * 200,
          you: index == 3,
        ),
    ];
    return LeaderboardDto(
      scope: scope,
      country: scope == 'country' ? 'India' : null,
      you: const PlayerRatingDto(
        playerId: 'preview-4',
        displayName: 'hello buddy',
        country: 'India',
        rating: 1197,
        peakRating: 1286,
        gamesPlayed: 13,
        wins: 8,
        draws: 0,
        losses: 5,
        careerCoinsWon: 1600,
        globalRank: 4,
        countryRank: 3,
      ),
      page: 0,
      pageSize: 8,
      totalPlayers: 8,
      hasNext: false,
      entries: entries,
    );
  }

  void _switchScope(String scope) {
    if (_scope == scope) return;
    setState(() {
      _scope = scope;
      _leaderboard = _load(scope);
    });
  }

  @override
  Widget build(BuildContext context) {
    final bool wide =
        AppBreakpoints.isTabletOrLarger(context) &&
        MediaQuery.sizeOf(context).width >= 700;
    if (!_ratingMode) {
      return _withSidebar(
        context,
        CoinRankingsScreen(onRating: () => setState(() => _ratingMode = true)),
      );
    }
    final Widget page = Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: const UiText(
          'RANKINGS',
          style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1.2),
        ),
        actions: <Widget>[
          IconButton(
            tooltip: UiCopy.text('Coin rankings'),
            onPressed: () => setState(() => _ratingMode = false),
            icon: const Icon(Icons.monetization_on_outlined),
          ),
          if (MediaQuery.sizeOf(context).width < 500)
            IconButton(
              tooltip: UiCopy.text('Friends'),
              icon: const Icon(Icons.groups_rounded, color: Color(0xFF56DEC8)),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => SocialHubScreen(
                    onOpenMatch: (match) async {
                      await widget.onOpenMatch?.call(match);
                    },
                  ),
                ),
              ),
            )
          else
            TextButton.icon(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => SocialHubScreen(
                    onOpenMatch: (OnlineMatchDto match) async {
                      await widget.onOpenMatch?.call(match);
                    },
                  ),
                ),
              ),
              icon: const Icon(Icons.groups_rounded, color: Color(0xFF56DEC8)),
              label: const UiActionText(
                'Friends',
                style: TextStyle(
                  color: Color(0xFF56DEC8),
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          const SizedBox(width: 8),
        ],
        backgroundColor: const Color(0xE6071827),
      ),
      body: FutureBuilder<_LeaderboardResult>(
        future: _leaderboard,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const SkeletonPage(rows: 6);
          }
          final board = snap.data?.board;
          if (board == null) {
            return _ErrorState(
              message: snap.data?.error ?? 'Unable to load rankings.',
              onRetry: () {
                final next = _load(_scope);
                setState(() {
                  _leaderboard = next;
                });
              },
            );
          }
          final LeaderboardEntryDto currentEntry = LeaderboardEntryDto.current(
            board.you,
            scope: _scope,
          );
          final int currentIndex = board.entries.indexWhere(
            (LeaderboardEntryDto entry) =>
                entry.you || entry.playerId == board.you.playerId,
          );
          final bool pinCurrentUser =
              currentEntry.rank > 10 &&
              currentEntry.rank > 0 &&
              !_naturalUserRowVisible;
          return Stack(
            children: <Widget>[
              NotificationListener<ScrollNotification>(
                onNotification: (ScrollNotification notification) {
                  if (currentIndex < 0 || wide) return false;
                  // Hero/scope/header occupy roughly the first 430 logical px;
                  // each mobile ranking row is 100 px. Hide the pinned duplicate
                  // as soon as the user's natural row enters the viewport.
                  final double rowTop = 430 + currentIndex * 100.0;
                  final double top = notification.metrics.pixels;
                  final double bottom =
                      top + notification.metrics.viewportDimension;
                  final bool visible =
                      rowTop < bottom - 30 && rowTop + 91 > top + 30;
                  if (visible != _naturalUserRowVisible) {
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (mounted) {
                        setState(() => _naturalUserRowVisible = visible);
                      }
                    });
                  }
                  return false;
                },
                child: RefreshIndicator(
                  onRefresh: () async {
                    final next = _load(_scope);
                    setState(() {
                      _leaderboard = next;
                    });
                    await next;
                  },
                  child: ListView(
                    padding: EdgeInsets.fromLTRB(
                      16,
                      16,
                      16,
                      pinCurrentUser ? 132 : 34,
                    ),
                    children: <Widget>[
                      Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 1240),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: <Widget>[
                              _RatingHero(player: board.you),
                              const SizedBox(height: 14),
                              _ScopeSwitch(
                                scope: _scope,
                                country: board.you.country,
                                onChanged: _switchScope,
                              ),
                              const SizedBox(height: 17),
                              Row(
                                children: <Widget>[
                                  const Expanded(
                                    child: UiText(
                                      'TOP PLAYERS',
                                      style: TextStyle(
                                        color: Color(0xFF8396A2),
                                        fontWeight: FontWeight.w900,
                                        letterSpacing: 1.2,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  UiText(
                                    'TOP {0} OF {1}',
                                    values: [
                                      board.entries.length,
                                      board.totalPlayers,
                                    ],
                                    style: const TextStyle(
                                      color: Color(0xFF8396A2),
                                      fontSize: 11,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 9),
                              if (board.entries.isEmpty)
                                const _EmptyBoard()
                              else
                                LayoutBuilder(
                                  builder: (context, size) {
                                    final Size viewport = MediaQuery.sizeOf(
                                      context,
                                    );
                                    final int columns =
                                        size.maxWidth >= 800 &&
                                            viewport.height >= 600
                                        ? 2
                                        : 1;
                                    return GridView.builder(
                                      shrinkWrap: true,
                                      physics:
                                          const NeverScrollableScrollPhysics(),
                                      gridDelegate:
                                          SliverGridDelegateWithFixedCrossAxisCount(
                                            crossAxisCount: columns,
                                            crossAxisSpacing: 10,
                                            mainAxisSpacing: 9,
                                            mainAxisExtent: 91,
                                          ),
                                      itemCount: board.entries.length,
                                      itemBuilder: (_, int index) =>
                                          _LeaderboardTile(
                                            board.entries[index],
                                            profilePhotoUrl:
                                                board.entries[index].you
                                                ? widget.profilePhotoUrl
                                                : null,
                                          ),
                                    );
                                  },
                                ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (pinCurrentUser)
                Positioned(
                  left: 16,
                  right: 16,
                  bottom: 12,
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 620),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(19),
                          boxShadow: <BoxShadow>[
                            BoxShadow(
                              color: Colors.black.withValues(alpha: .55),
                              blurRadius: 24,
                              offset: const Offset(0, 8),
                            ),
                          ],
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            const Padding(
                              padding: EdgeInsets.only(left: 8, bottom: 4),
                              child: UiText(
                                'YOUR CURRENT RANK',
                                style: TextStyle(
                                  color: Color(0xFF65C9F4),
                                  fontSize: 10,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 1.2,
                                ),
                              ),
                            ),
                            SizedBox(
                              height: 91,
                              child: _LeaderboardTile(
                                currentEntry,
                                profilePhotoUrl: widget.profilePhotoUrl,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
    return _withSidebar(context, page);
  }

  Widget _withSidebar(BuildContext context, Widget page) {
    final bool wide =
        AppBreakpoints.isTabletOrLarger(context) &&
        MediaQuery.sizeOf(context).width >= 700;
    if (!wide) return page;
    return Row(
      children: <Widget>[
        DesktopAppSidebar(
          selected: 'Rankings',
          onHome: widget.onHome ?? () => Navigator.maybePop(context),
          onPlay: widget.onPlay,
          onMyGames: widget.onMyGames,
          onPuzzles: widget.onPuzzles,
          onLearn: widget.onLearn,
          onProfile: widget.onProfile,
          onRankings: () {},
          onFriends: widget.onCommunity,
          onCollection: widget.onCollection,
        ),
        Expanded(child: page),
      ],
    );
  }
}

class _RatingHero extends StatelessWidget {
  const _RatingHero({required this.player});
  final PlayerRatingDto player;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minHeight: 300),
    padding: const EdgeInsets.fromLTRB(24, 25, 24, 19),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(28),
      border: Border.all(color: AppColors.accentGold.withValues(alpha: .88)),
      image: const DecorationImage(
        image: AssetImage('assets/backgrounds/home-rankings-hero-v1.webp'),
        fit: BoxFit.cover,
        alignment: Alignment.center,
        opacity: .38,
      ),
      gradient: const LinearGradient(
        colors: <Color>[Color(0xF20A2742), Color(0xEB071625)],
      ),
      boxShadow: <BoxShadow>[
        BoxShadow(
          color: AppColors.accentGold.withValues(alpha: .22),
          blurRadius: 28,
        ),
        BoxShadow(
          color: const Color(0xFF42D5C3).withValues(alpha: .12),
          blurRadius: 32,
          offset: const Offset(12, 8),
        ),
      ],
    ),
    child: Column(
      children: <Widget>[
        const Icon(
          Icons.workspace_premium_rounded,
          size: 66,
          color: Color(0xFFFFD45D),
        ),
        const SizedBox(height: 10),
        const UiText(
          'CHESSVERSEAI ELO',
          style: TextStyle(
            color: AppColors.accentGold,
            letterSpacing: 1.8,
            fontWeight: FontWeight.w900,
          ),
        ),
        Text(
          '${player.rating}',
          style: const TextStyle(
            fontSize: 64,
            height: 1.05,
            fontWeight: FontWeight.w900,
          ),
        ),
        if (player.gamesPlayed == 0) ...<Widget>[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            decoration: BoxDecoration(
              color: const Color(0xD90A1D2B),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFF5FE3C6)),
            ),
            child: const UiText(
              'PROVISIONAL • Play 1 rated online game to earn your rank',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Color(0xFF70E8D4),
                fontSize: 11,
                fontWeight: FontWeight.w900,
                letterSpacing: .35,
              ),
            ),
          ),
        ],
        const SizedBox(height: 14),
        Row(
          children: <Widget>[
            Expanded(
              child: _Metric(
                'GLOBAL',
                player.globalRank == 0 ? 'UNRANKED' : '#${player.globalRank}',
                const Color(0xFF5FE3C6),
              ),
            ),
            const _MetricDivider(),
            Expanded(
              child: _Metric(
                player.country.toUpperCase(),
                player.countryRank == 0 ? 'UNRANKED' : '#${player.countryRank}',
                AppColors.accentGold,
              ),
            ),
            const _MetricDivider(),
            Expanded(
              child: _Metric(
                'PEAK',
                '${player.peakRating}',
                const Color(0xFF9F7AE8),
              ),
            ),
          ],
        ),
        const Divider(height: 30, color: Color(0xFF778896)),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 22,
          runSpacing: 8,
          children: <Widget>[
            _ResultStat(
              Icons.sports_esports_rounded,
              '${player.gamesPlayed}',
              'GAMES',
              const Color(0xFFB7C4CC),
            ),
            _ResultStat(
              Icons.check_circle,
              '${player.wins}',
              'W',
              const Color(0xFF41C6A7),
            ),
            _ResultStat(
              Icons.remove_circle,
              '${player.draws}',
              'D',
              const Color(0xFF8796A2),
            ),
            _ResultStat(
              Icons.cancel,
              '${player.losses}',
              'L',
              const Color(0xFFD75C56),
            ),
          ],
        ),
      ],
    ),
  );
}

class _Metric extends StatelessWidget {
  const _Metric(this.label, this.value, this.color);
  final String label;
  final String value;
  final Color color;
  @override
  Widget build(BuildContext context) => Column(
    children: <Widget>[
      Text(
        value,
        style: TextStyle(
          color: color,
          fontSize: value == 'UNRANKED' ? 13 : 25,
          fontWeight: FontWeight.w900,
        ),
      ),
      Text(
        label,
        style: const TextStyle(
          color: Color(0xFF91A3AE),
          fontSize: 10,
          letterSpacing: 1.1,
        ),
      ),
    ],
  );
}

class _MetricDivider extends StatelessWidget {
  const _MetricDivider();
  @override
  Widget build(BuildContext context) => const SizedBox(
    height: 43,
    child: VerticalDivider(color: Color(0xFF405260)),
  );
}

class _ResultStat extends StatelessWidget {
  const _ResultStat(this.icon, this.value, this.label, this.color);
  final IconData icon;
  final String value;
  final String label;
  final Color color;
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: <Widget>[
      Icon(icon, color: color, size: 18),
      const SizedBox(width: 6),
      Text(value, style: const TextStyle(fontWeight: FontWeight.w900)),
      const SizedBox(width: 5),
      Text(
        label,
        style: const TextStyle(color: Color(0xFF8FA1AC), fontSize: 11),
      ),
    ],
  );
}

class _ScopeSwitch extends StatelessWidget {
  const _ScopeSwitch({
    required this.scope,
    required this.country,
    required this.onChanged,
  });
  final String scope;
  final String country;
  final ValueChanged<String> onChanged;
  @override
  Widget build(BuildContext context) => Container(
    height: 58,
    decoration: BoxDecoration(
      color: const Color(0xC8071725),
      borderRadius: BorderRadius.circular(30),
      border: Border.all(color: const Color(0xFF6E8490)),
    ),
    child: Row(
      children: <Widget>[
        _ScopeOption(
          selected: scope == 'global',
          icon: Icons.public_rounded,
          text: uiText(context, 'Global'),
          onTap: () => onChanged('global'),
        ),
        _ScopeOption(
          selected: scope == 'country',
          icon: Icons.flag_rounded,
          text: country,
          onTap: () => onChanged('country'),
        ),
      ],
    ),
  );
}

class _ScopeOption extends StatelessWidget {
  const _ScopeOption({
    required this.selected,
    required this.icon,
    required this.text,
    required this.onTap,
  });
  final bool selected;
  final IconData icon;
  final String text;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Expanded(
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(28),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        width: double.infinity,
        height: double.infinity,
        margin: const EdgeInsets.all(3),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(28),
          color: selected
              ? const Color(0xFF0A393E).withValues(alpha: 0.82)
              : Colors.transparent,
          border: selected ? Border.all(color: const Color(0xFF5EEAD4)) : null,
          boxShadow: selected
              ? <BoxShadow>[
                  BoxShadow(
                    color: const Color(0xFF5EEAD4).withValues(alpha: 0.2),
                    blurRadius: 14,
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Icon(
              icon,
              color: selected
                  ? const Color(0xFF5EEAD4)
                  : const Color(0xFFC9D2D8),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                text,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: selected ? const Color(0xFF5EEAD4) : Colors.white,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _LeaderboardTile extends StatelessWidget {
  const _LeaderboardTile(this.entry, {this.profilePhotoUrl});
  final LeaderboardEntryDto entry;
  final String? profilePhotoUrl;
  @override
  Widget build(BuildContext context) {
    final Color accent = switch (entry.rank) {
      1 => const Color(0xFFFFD45D),
      2 => const Color(0xFFBECBD5),
      3 => const Color(0xFFC4774F),
      _ when entry.you => const Color(0xFF4ED9BE),
      _ => const Color(0xFF385269),
    };
    final String trimmedName = entry.displayName.trim();
    final String initial = trimmedName.isEmpty
        ? 'C'
        : trimmedName.substring(0, 1).toUpperCase();
    final String? usablePhotoUrl =
        entry.photoUrl != null && entry.photoUrl!.trim().isNotEmpty
        ? entry.photoUrl!.trim()
        : entry.you &&
              profilePhotoUrl != null &&
              profilePhotoUrl!.trim().isNotEmpty
        ? profilePhotoUrl!.trim()
        : null;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: entry.you ? const Color(0xE20B3B43) : const Color(0xEE0B1B2A),
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: accent.withValues(alpha: .75)),
      ),
      child: Row(
        children: <Widget>[
          Container(
            width: 54,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: <Color>[
                  accent.withValues(alpha: .34),
                  accent.withValues(alpha: .05),
                ],
              ),
            ),
            child: Text(
              '${entry.rank}',
              style: TextStyle(
                color: accent,
                fontSize: 20,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          const SizedBox(width: 10),
          if (entry.rank <= 3)
            Padding(
              padding: const EdgeInsets.only(right: 7),
              child: Icon(Icons.emoji_events_rounded, color: accent, size: 21),
            ),
          _RankingAvatar(
            photoUrl: usablePhotoUrl,
            initial: initial,
            accent: accent,
            useSavedAvatar: entry.you,
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        entry.displayName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ],
                ),
                UiText(
                  '{0}  ·  {1} games',
                  values: [entry.country, entry.gamesPlayed],
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFF9BAEB9),
                    fontSize: 11,
                  ),
                ),
                UiText(
                  '{0}W {1}D {2}L  ·  🪙 {3} coins won',
                  values: [
                    entry.wins,
                    entry.draws,
                    entry.losses,
                    entry.careerCoinsWon,
                  ],
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFF7F96A5),
                    fontSize: 10,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '${entry.rating}',
            style: TextStyle(
              color: entry.rank <= 3 || entry.you ? accent : Colors.white,
              fontSize: 21,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(width: 14),
        ],
      ),
    );
  }
}

class _RankingAvatar extends StatelessWidget {
  const _RankingAvatar({
    required this.photoUrl,
    required this.initial,
    required this.accent,
    required this.useSavedAvatar,
  });

  final String? photoUrl;
  final String initial;
  final Color accent;
  final bool useSavedAvatar;

  Widget _fallback() {
    const List<IconData> icons = <IconData>[
      Icons.person_rounded,
      Icons.psychology_rounded,
      Icons.sports_esports_rounded,
      Icons.auto_awesome_rounded,
      Icons.workspace_premium_rounded,
      Icons.emoji_events_rounded,
    ];
    if (useSavedAvatar) {
      final int index = LocalGameArchive.profileAvatar.clamp(
        0,
        icons.length - 1,
      );
      return Icon(icons[index], color: Colors.white, size: 27);
    }
    return Text(
      initial,
      style: TextStyle(color: accent, fontWeight: FontWeight.w900),
    );
  }

  @override
  Widget build(BuildContext context) => CircleAvatar(
    radius: 24,
    backgroundColor: accent.withValues(alpha: .24),
    child: photoUrl == null
        ? _fallback()
        : ClipOval(
            child: Image.network(
              photoUrl!,
              width: 48,
              height: 48,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => SizedBox(
                width: 48,
                height: 48,
                child: Center(child: _fallback()),
              ),
            ),
          ),
  );
}

class _EmptyBoard extends StatelessWidget {
  const _EmptyBoard();
  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.only(top: 70),
    child: Column(
      children: <Widget>[
        Icon(Icons.leaderboard_rounded, size: 52, color: Color(0xFF527081)),
        SizedBox(height: 12),
        UiText('Complete an online match to enter the rankings.'),
      ],
    ),
  );
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          const Icon(Icons.cloud_off_rounded, size: 46),
          const SizedBox(height: 12),
          Text(message, textAlign: TextAlign.center),
          const SizedBox(height: 14),
          FilledButton(
            onPressed: onRetry,
            child: const UiActionText('Try again'),
          ),
        ],
      ),
    ),
  );
}
