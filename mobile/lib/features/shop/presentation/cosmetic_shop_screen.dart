import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/ads/banner_ad_slot.dart';
import '../../../core/app_preferences.dart';
import '../../../core/app_language.dart';
import '../../../core/app_ui_localizations.dart';
import 'badge_achievement_details.dart';
import '../../../core/shop_localizations.dart';
import '../../../core/ads/rewarded_coin_service.dart';
import '../../../core/zoko_preview/zoko_preview.dart';
import '../../../core/chess_piece_appearance.dart';
import '../../../core/widgets/desktop_app_sidebar.dart';
import '../../../core/widgets/animated_coin_reward_balance.dart';
import '../../../core/widgets/coin_reward_notice.dart';
import '../data/shop_api.dart';
import '../data/equipped_badge.dart';
import '../data/economy_rewards_api.dart';

String _s(String key, [Map<String, Object> values = const {}]) => shopText(
  key,
  AppLanguageController.effectiveLanguageChanges.value ??
      AppLanguageController.resolveCode('system'),
  values,
);

const Duration freeCoinCooldown = Duration(hours: 8);

String formatFreeCoinCountdown(Duration remaining) {
  final Duration visibleRemaining = remaining > freeCoinCooldown
      ? freeCoinCooldown
      : remaining;
  final int hours = visibleRemaining.inHours;
  final int minutes = visibleRemaining.inMinutes.remainder(60);
  final int seconds = visibleRemaining.inSeconds.remainder(60);
  String twoDigits(int value) => value.toString().padLeft(2, '0');
  return '${twoDigits(hours)}:${twoDigits(minutes)}:${twoDigits(seconds)}';
}

bool canRestoreDefaultCosmetic(CosmeticItemDto item) =>
    item.equipped && (item.category == 'BOARD' || item.category == 'PIECES');

ChessPieceAppearance appearanceForEquippedPieceSet(
  ChessPieceAppearance current,
  String finish,
) => current.copyWith(style: ChessPieceVisualStyle.premium3d, finish: finish);

Future<void> resetToDefaultPieceAppearance() async {
  await const AppPreferences().writeString('pieceFinish', 'classic-staunton');
  await const AppPreferences().writeString('pieceStyle', 'Premium 3D');
  ChessPieceAppearanceController.current.value = appearanceForEquippedPieceSet(
    ChessPieceAppearanceController.current.value,
    'classic-staunton',
  );
}

Future<void> applyServerCosmeticLoadout(ShopDto shop) async {
  equippedBadgeShop.value = shop;
  // Always clear a previous account/browser selection first. Premium pieces
  // are restored only from an explicitly equipped server loadout.
  await resetToDefaultPieceAppearance();
  for (final CosmeticItemDto item in shop.items.where((e) => e.equipped)) {
    switch (item.category) {
      case 'BOARD':
        await const AppPreferences().writeString('boardTheme', item.name);
      case 'PIECES':
        await const AppPreferences().writeString('pieceFinish', item.slug);
        await const AppPreferences().writeString('pieceStyle', 'Premium 3D');
        ChessPieceAppearanceController.current.value =
            appearanceForEquippedPieceSet(
              ChessPieceAppearanceController.current.value,
              item.slug,
            );
      case 'FRAME':
        await const AppPreferences().writeString('profileBadge', item.slug);
    }
  }
}

Future<void> syncCosmeticLoadoutForSession(String token) async {
  await resetToDefaultPieceAppearance();
  final ShopDto shop = await const ShopApi().load(token);
  await applyServerCosmeticLoadout(shop);
}

class CosmeticShopScreen extends StatefulWidget {
  const CosmeticShopScreen({
    required this.token,
    this.onDestinationSelected,
    this.onMyGames,
    this.shopApi = const ShopApi(),
    this.rewardsApi = const EconomyRewardsApi(),
    this.rewardedCoins,
    super.key,
  });
  final String token;
  final ShopApi shopApi;
  final EconomyRewardsApi rewardsApi;
  final RewardedCoinService? rewardedCoins;
  final ValueChanged<int>? onDestinationSelected;
  final VoidCallback? onMyGames;
  @override
  State<CosmeticShopScreen> createState() => _CosmeticShopScreenState();
}

class _CosmeticShopScreenState extends State<CosmeticShopScreen> {
  ShopApi get _api => widget.shopApi;
  EconomyRewardsApi get _rewardsApi => widget.rewardsApi;
  RewardedCoinService get _rewardedCoins =>
      widget.rewardedCoins ?? RewardedCoinService.instance;
  ShopDto? _shop;
  int? _coinBalance;
  bool _busy = true;
  String? _error;
  String _category = 'BOARD';
  EconomyRewardStatus? _rewards;
  Timer? _countdownTimer;
  bool _rewardRefreshPending = false;
  bool _preparingRewardAd = false;
  bool _verifyingReward = false;
  String? _rewardMessage;
  @override
  void initState() {
    super.initState();
    AppLanguageController.effectiveLanguageChanges.addListener(
      _languageChanged,
    );
    _load();
    if (!ZokoPreview.enabled) unawaited(_rewardedCoins.load());
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted &&
          (_rewards?.nextDailyAt != null ||
              _rewards?.nextRewardedAdAt != null)) {
        setState(() {});
      }
    });
  }

  void _languageChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    AppLanguageController.effectiveLanguageChanges.removeListener(
      _languageChanged,
    );
    _countdownTimer?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final value = await _api.load(widget.token);
      await applyServerCosmeticLoadout(value);
      EconomyRewardStatus? rewards;
      try {
        rewards = await _rewardsApi.status(widget.token);
      } catch (_) {
        // Cosmetics remain usable while the optional reward status refreshes.
      }
      if (mounted) {
        setState(() {
          _shop = value;
          _coinBalance = rewards?.coins ?? value.wallet.coins;
          _rewards = rewards;
          _busy = false;
          _error = null;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = _s('unavailable');
        });
      }
    }
  }

  Future<void> _act(CosmeticItemDto item) async {
    setState(() => _busy = true);
    try {
      final bool restoreDefault = _canRestoreDefault(item);
      final bool purchasing = !restoreDefault && !item.owned;
      final ShopDto value = restoreDefault
          ? await _api.useDefault(widget.token, item.category)
          : item.owned
          ? await _api.equip(widget.token, item.category, item.id)
          : await _api.purchase(widget.token, item.id);
      if (restoreDefault) {
        await const AppPreferences().writeString(
          item.category == 'BOARD' ? 'boardTheme' : 'pieceFinish',
          item.category == 'BOARD' ? 'Royal Walnut' : 'classic-staunton',
        );
        if (item.category == 'PIECES') {
          await const AppPreferences().writeString('pieceStyle', 'Premium 3D');
          ChessPieceAppearanceController.current.value =
              appearanceForEquippedPieceSet(
                ChessPieceAppearanceController.current.value,
                'classic-staunton',
              );
        }
      }
      // Persist what the server actually equipped. This keeps web/mobile and
      // the account loadout in sync after both purchases and equip actions.
      await applyServerCosmeticLoadout(value);
      if (mounted) {
        setState(() {
          _shop = value;
          _coinBalance = value.wallet.coins;
          _busy = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              restoreDefault
                  ? _s('saved')
                  : purchasing
                  ? _s('purchased')
                  : _s('saved'),
            ),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(_s('retry')),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  bool _canRestoreDefault(CosmeticItemDto item) =>
      canRestoreDefaultCosmetic(item);

  @override
  Widget build(BuildContext context) {
    final Widget page = Directionality(
      textDirection:
          [
            'ar',
            'ur',
            'fa',
            'he',
          ].contains(AppLanguageController.effectiveLanguageChanges.value)
          ? TextDirection.rtl
          : TextDirection.ltr,
      child: Scaffold(
        backgroundColor: const Color(0xFF061524),
        bottomNavigationBar: const BannerAdSlot(),
        appBar: AppBar(
          backgroundColor: const Color(0xFF031521),
          centerTitle: true,
          foregroundColor: const Color(0xFFFFD978),
          title: Text(
            _s('collection'),
            style: TextStyle(
              color: Color(0xFFFFD978),
              fontFamily: 'Georgia',
              fontSize: 24,
              fontWeight: FontWeight.w600,
              letterSpacing: -0.3,
            ),
          ),
          actions: [
            IconButton(
              onPressed: _load,
              icon: const Icon(Icons.refresh_rounded),
            ),
          ],
        ),
        body: Container(
          decoration: const BoxDecoration(
            gradient: RadialGradient(
              center: Alignment.topCenter,
              radius: 1.2,
              colors: [Color(0xFF123E50), Color(0xFF041C2B), Color(0xFF020D16)],
            ),
          ),
          child: Column(
            children: [
              if (ZokoPreview.enabled) const _ZokoRoyalPack(),
              Expanded(
                child: _busy && _shop == null
              ? const Center(child: CircularProgressIndicator())
              : _error != null
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _error!,
                        style: const TextStyle(color: Colors.white70),
                      ),
                      const SizedBox(height: 12),
                      FilledButton(onPressed: _load, child: Text(_s('retry'))),
                    ],
                  ),
                )
              : _content(),
              ),
            ],
          ),
        ),
      ),
    );
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        if (constraints.maxWidth < 1050 || constraints.maxHeight < 600) {
          return page;
        }
        void select(int index) => widget.onDestinationSelected?.call(index);
        return Scaffold(
          backgroundColor: const Color(0xFF020B13),
          body: Row(
            children: <Widget>[
              DesktopAppSidebar(
                selected: 'Collection',
                onHome: () => select(0),
                onPlay: () => select(1),
                onMyGames: widget.onMyGames,
                onPuzzles: () => select(2),
                onLearn: () => select(3),
                onProfile: () => select(4),
                onFriends: () => select(5),
                onCollection: () {},
              ),
              Expanded(child: page),
            ],
          ),
        );
      },
    );
  }

  Widget _content() {
    final s = _shop!;
    final items = s.items.where((e) => e.category == _category).toList()
      ..sort((CosmeticItemDto a, CosmeticItemDto b) {
        final int price = a.priceAmount.compareTo(b.priceAmount);
        if (price != 0) return price;
        return a.name.compareTo(b.name);
      });
    return LayoutBuilder(
      builder: (context, c) {
        final wide = c.maxWidth >= 850;
        return CustomScrollView(
          slivers: [
            SliverPadding(
              padding: EdgeInsets.fromLTRB(
                wide ? 40 : 16,
                20,
                wide ? 40 : 16,
                12,
              ),
              sliver: SliverToBoxAdapter(child: _hero(s)),
            ),
            SliverToBoxAdapter(child: _tabs()),
            if (_category == 'PIECES')
              SliverPadding(
                padding: EdgeInsets.fromLTRB(
                  wide ? 40 : 16,
                  0,
                  wide ? 40 : 16,
                  4,
                ),
                sliver: SliverToBoxAdapter(child: _PieceCollectionGuide()),
              ),
            if (_category == 'FRAME')
              SliverPadding(
                padding: EdgeInsets.fromLTRB(
                  wide ? 40 : 16,
                  0,
                  wide ? 40 : 16,
                  4,
                ),
                sliver: SliverToBoxAdapter(child: _BadgePurposeCard()),
              ),
            SliverPadding(
              padding: EdgeInsets.fromLTRB(
                wide ? 40 : 16,
                16,
                wide ? 40 : 16,
                24 + MediaQuery.paddingOf(context).bottom,
              ),
              sliver: _category == 'FRAME'
                  ? SliverList(
                      delegate: SliverChildBuilderDelegate(
                        (_, i) => Padding(
                          padding: const EdgeInsets.only(bottom: 16),
                          child: _card(items[i]),
                        ),
                        childCount: items.length,
                      ),
                    )
                  : SliverGrid(
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: c.maxWidth >= 1280
                            ? 4
                            : wide
                            ? 3
                            : (c.maxWidth > 560 ? 2 : 1),
                        mainAxisExtent: _category == 'FRAME'
                            ? 390
                            : _category == 'PIECES'
                            ? 380
                            : 330,
                        crossAxisSpacing: 16,
                        mainAxisSpacing: 16,
                      ),
                      delegate: SliverChildBuilderDelegate(
                        (_, i) => _card(items[i]),
                        childCount: items.length,
                      ),
                    ),
            ),
          ],
        );
      },
    );
  }

  Widget _hero(ShopDto s) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _s('collection'),
                  style: const TextStyle(
                    color: Color(0xFFFFF4D8),
                    fontFamily: 'Georgia',
                    fontSize: 34,
                    fontWeight: FontWeight.w700,
                    shadows: [Shadow(color: Color(0x556ACFE3), blurRadius: 12)],
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '${_s('boards')} · ${_s('pieces')} · ${_s('badges')}',
                  style: const TextStyle(
                    color: Color(0xFFC6DFEA),
                    fontSize: 14,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          ExcludeSemantics(
            child: Image.asset(
              'assets/pieces/premium_individual/inferno-gold/black/king.webp',
              width: 78,
              height: 120,
              cacheWidth: 256,
              fit: BoxFit.contain,
            ),
          ),
        ],
      ),
      const SizedBox(height: 22),
      Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF153C4E), Color(0xFF041B2B), Color(0xFF082734)],
          ),
          borderRadius: BorderRadius.circular(26),
          border: Border.all(color: const Color(0xFFE9BF63), width: 1.5),
          boxShadow: const [
            BoxShadow(
              color: Color(0x30FFCC66),
              blurRadius: 16,
              spreadRadius: 1,
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _s('wallet'),
                        style: TextStyle(
                          color: Color(0xFFA7B4C2),
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      SizedBox(height: 5),
                      Text(
                        _s('coins'),
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                AnimatedCoinRewardBalance(
                  balance: _coinBalance ?? s.wallet.coins,
                ),
              ],
            ),
            const SizedBox(height: 16),
            const Divider(height: 1, color: Color(0xFF2A3947)),
            const SizedBox(height: 14),
            Row(
              children: [
                const Icon(
                  Icons.card_giftcard_rounded,
                  size: 19,
                  color: Color(0xFFD9BB78),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    (_rewards?.dailyAvailable ?? false)
                        ? _s('freeDrop')
                        : '${_s('freeDrop')} · ${_freeDropCountdown()}',
                    style: const TextStyle(
                      color: Color(0xFFB8C4D0),
                      fontSize: 12,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: !_busy && (_rewards?.dailyAvailable ?? false)
                      ? _claimDaily
                      : null,
                  style: TextButton.styleFrom(
                    foregroundColor: const Color(0xFF62E8D5),
                    disabledForegroundColor: const Color(0xFF788796),
                  ),
                  child: Text(
                    '+${_rewards?.dailyCoins ?? 100}',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            if (!ZokoPreview.enabled) const SizedBox(height: 8),
            if (!ZokoPreview.enabled) DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                gradient: const LinearGradient(
                  colors: [
                    Color(0xFFE0A634),
                    Color(0xFFFFE8A0),
                    Color(0xFFF5BE43),
                  ],
                ),
                border: Border.all(color: const Color(0xFFFFE6A2)),
                boxShadow: const [
                  BoxShadow(color: Color(0x40FFC95C), blurRadius: 12),
                ],
              ),
              child: FilledButton.icon(
                onPressed:
                    _busy ||
                        _preparingRewardAd ||
                        _verifyingReward ||
                        _rewardedCooldownRemaining() > Duration.zero ||
                        (_rewards?.rewardedAdsRemaining ?? 0) <= 0
                    ? null
                    : () => _watchAd(s),
                icon: Icon(
                  _preparingRewardAd || _verifyingReward
                      ? Icons.hourglass_top_rounded
                      : Icons.play_circle_outline_rounded,
                  size: 21,
                ),
                label: _rewardVideoLabel(),
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 52),
                  backgroundColor: Colors.transparent,
                  shadowColor: Colors.transparent,
                  foregroundColor: const Color(0xFF15202B),
                  disabledBackgroundColor: const Color(0xFF1D2C3A),
                  disabledForegroundColor: const Color(0xFF9AAABA),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                ),
              ),
            ),
            if (_rewardMessage != null)
              CoinRewardNotice(message: _rewardMessage!),
          ],
        ),
      ),
    ],
  );

  String _freeDropCountdown() {
    final DateTime? next = _rewards?.nextDailyAt;
    if (next == null) return '--:--:--';
    final Duration remaining = next.toUtc().difference(DateTime.now().toUtc());
    if (remaining <= Duration.zero) {
      if (!(_rewards?.dailyAvailable ?? false) && !_rewardRefreshPending) {
        _rewardRefreshPending = true;
        scheduleMicrotask(() async {
          await _load();
          _rewardRefreshPending = false;
        });
      }
      return _s('ready');
    }
    return formatFreeCoinCountdown(remaining);
  }

  Future<void> _claimDaily() async {
    setState(() {
      _busy = true;
      _rewardMessage = null;
    });
    try {
      final credited = await _rewardsApi.claimDaily(widget.token);
      if (!mounted) return;
      setState(() {
        _rewards = credited;
        _coinBalance = credited.coins;
        _rewardMessage = _s('confirmed', {'balance': credited.coins});
      });
    } catch (_) {
      if (mounted) {
        setState(() => _rewardMessage = _s('pending'));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _watchAd(ShopDto shop) async {
    if (!_rewardedCoins.supported) {
      setState(() => _rewardMessage = _s('mobile'));
      return;
    }
    if (_preparingRewardAd || _verifyingReward) return;
    setState(() {
      _preparingRewardAd = true;
      _rewardMessage = null;
    });
    try {
      // Validate the session before asking the player to watch a video. An
      // expired/revoked token must not consume their time and then poll for 60s.
      final before = await _rewardsApi.status(widget.token);
      if (!mounted) return;
      final int rewardAmount = before.coinsPerAd;
      final int adsBefore = before.rewardedAdsRemaining;
      setState(() {
        _rewards = before;
        _coinBalance = before.coins;
      });
      if (adsBefore <= 0 ||
          (before.nextRewardedAdAt?.isAfter(DateTime.now()) ?? false)) {
        setState(() {
          _rewards = before;
          _coinBalance = before.coins;
          _rewardMessage = _s('unavailable');
        });
        return;
      }
      final outcome = await _rewardedCoins.show(
        playerId: shop.playerId,
        token: widget.token,
      );
      if (!mounted) return;
      setState(() => _preparingRewardAd = false);
      if (outcome != RewardedCoinOutcome.earned) {
        setState(
          () => _rewardMessage = outcome == RewardedCoinOutcome.dismissed
              ? _s('closed')
              : _s('noVideo'),
        );
        return;
      }
      setState(() {
        _verifyingReward = true;
        _rewardMessage = _s('verifying', {'amount': rewardAmount});
      });
      final credited = await _waitForRewardCredit(adsBefore);
      if (!mounted) return;
      setState(() {
        if (credited != null) {
          _rewards = credited;
          _coinBalance = credited.coins;
          final gain = credited.coins - before.coins;
          _rewardMessage = gain > 0
              ? _s('added', {'amount': gain, 'balance': credited.coins})
              : _s('confirmed', {'balance': credited.coins});
        } else {
          _rewardMessage = _s('pending');
        }
      });
    } on EconomyRewardsException catch (error) {
      if (mounted) {
        setState(
          () => _rewardMessage = error.statusCode == 401
              ? _s('expired')
              : _s('pending'),
        );
      }
    } catch (_) {
      if (mounted) {
        setState(() => _rewardMessage = _s('pending'));
      }
    } finally {
      if (mounted) {
        setState(() {
          _preparingRewardAd = false;
          _verifyingReward = false;
        });
      }
    }
  }

  Widget _rewardVideoLabel() {
    if (_preparingRewardAd) {
      return Text(_s('preparing'), textAlign: TextAlign.center, softWrap: true);
    }
    if (_verifyingReward) {
      return Text(
        _s('verifying', {'amount': _rewards?.coinsPerAd ?? 30}),
        textAlign: TextAlign.center,
        softWrap: true,
      );
    }
    if (!_rewardedCoins.supported) {
      return Text(_s('mobile'), textAlign: TextAlign.center, softWrap: true);
    }
    final int remaining = _rewards?.rewardedAdsRemaining ?? 0;
    if (remaining <= 0) {
      return Text(
        '${_s('nextVideo')} · ${_rewardedAdCountdown()}',
        textAlign: TextAlign.center,
        softWrap: true,
      );
    }
    if (_rewardedCooldownRemaining() > Duration.zero) {
      return Text(
        '${_s('nextVideo')} · ${formatFreeCoinCountdown(_rewardedCooldownRemaining())}',
        textAlign: TextAlign.center,
        softWrap: true,
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          _s('watch'),
          textAlign: TextAlign.center,
          softWrap: true,
          style: TextStyle(fontWeight: FontWeight.w900),
        ),
        Text(
          '+${_rewards?.coinsPerAd ?? 30} ${_s('coins')} · ${_s('remaining', {'count': remaining})}',
          textAlign: TextAlign.center,
          softWrap: true,
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
        ),
      ],
    );
  }

  String _rewardedAdCountdown() {
    final DateTime? next = _rewards?.nextRewardedAdAt;
    if (next == null) return '--:--:--';
    final Duration remaining = next.toUtc().difference(DateTime.now().toUtc());
    if (remaining <= Duration.zero) {
      if (!_rewardRefreshPending) {
        _rewardRefreshPending = true;
        scheduleMicrotask(() async {
          await _load();
          _rewardRefreshPending = false;
        });
      }
      return _s('ready');
    }
    return formatFreeCoinCountdown(remaining);
  }

  Duration _rewardedCooldownRemaining() {
    final DateTime? next = _rewards?.nextRewardedAdAt;
    if (next == null) return Duration.zero;
    final Duration remaining = next.toUtc().difference(DateTime.now().toUtc());
    return remaining > Duration.zero ? remaining : Duration.zero;
  }

  Future<EconomyRewardStatus?> _waitForRewardCredit(int adsBefore) async {
    final DateTime deadline = DateTime.now().add(const Duration(seconds: 60));
    bool firstCheck = true;
    while (DateTime.now().isBefore(deadline)) {
      // SSV may already have credited the wallet while the video was open.
      // Check immediately; delay only subsequent retries.
      if (!firstCheck) {
        await Future<void>.delayed(const Duration(seconds: 2));
      }
      firstCheck = false;
      if (!mounted) return null;
      final Duration remaining = deadline.difference(DateTime.now());
      if (remaining <= Duration.zero) break;
      try {
        final EconomyRewardStatus status = await _rewardsApi
            .status(widget.token)
            .timeout(
              remaining < const Duration(seconds: 6)
                  ? remaining
                  : const Duration(seconds: 6),
            );
        // A daily/badge reward may independently increase the balance. Only
        // the server's ad counter confirms that a video reward was credited.
        if (status.rewardedAdsRemaining < adsBefore) {
          return status;
        }
      } on EconomyRewardsException catch (error) {
        if (error.statusCode == 401 || error.statusCode == 403) rethrow;
      } catch (_) {
        // SSV is asynchronous. Retry only inside the fixed verification window
        // so a slow or disconnected request can never leave the UI locked.
      }
    }
    return null;
  }

  Widget _tabs() => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
    child: Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        for (final t in ['BOARD', 'PIECES', 'FRAME'])
          ChoiceChip(
            label: Text(switch (t) {
              'BOARD' => _s('boards'),
              'PIECES' => _s('pieces'),
              _ => _s('badges'),
            }),
            selected: _category == t,
            onSelected: (_) => setState(() => _category = t),
            selectedColor: const Color(0xFF105555),
            backgroundColor: const Color(0xFF041622),
            side: BorderSide(
              color: _category == t
                  ? const Color(0xFF64F2DF)
                  : const Color(0xFFCFAB64),
              width: 1.4,
            ),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
            ),
            labelStyle: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w800,
            ),
          ),
      ],
    ),
  );
  Widget _card(CosmeticItemDto item) {
    final a = _color(item.primaryColor, const Color(0xFFE7D6B0)),
        b = _color(item.secondaryColor, const Color(0xFF6E4128));
    final bool canRestoreDefault = _canRestoreDefault(item);
    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF10344A), Color(0xFF031725), Color(0xFF123C43)],
        ),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: item.equipped
              ? const Color(0xFF5DE9D3)
              : const Color(0xFFD1AD62),
          width: item.equipped ? 2 : 1,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x40000000),
            blurRadius: 18,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (item.category == 'FRAME')
            SizedBox(
              height: 164,
              width: double.infinity,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: _badgePreview(item, a),
              ),
            ),
          if (item.category != 'FRAME')
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: item.category == 'FRAME'
                    ? _badgePreview(item, a)
                    : item.category == 'PIECES' &&
                          _pieceSetAsset(item.slug) != null
                    ? _pieceSetPreview(item)
                    : item.category == 'BOARD' && _boardAsset(item.slug) != null
                    ? _boardPreview(item)
                    : _preview(a, b, item),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        item.category == 'FRAME'
                            ? UiCopy.text(item.name)
                            : item.name,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    if (item.equipped)
                      const Icon(
                        Icons.check_circle_rounded,
                        color: Color(0xFF5DE9D3),
                      ),
                  ],
                ),
                if (item.category == 'PIECES') ...<Widget>[
                  const SizedBox(height: 7),
                  Wrap(
                    spacing: 7,
                    runSpacing: 6,
                    children: <Widget>[
                      _pieceTag(
                        item.priceAmount == 0 ? _s('free') : _s('coins'),
                      ),
                      _pieceTag(_s('pieces')),
                      _pieceTag(item.owned ? _s('owned') : _s('collection')),
                    ],
                  ),
                ],
                const SizedBox(height: 4),
                if (item.category == 'FRAME')
                  BadgeAchievementDetails(item: item),
                if (item.category != 'FRAME')
                  Text(
                    _s(
                      item.category == 'PIECES'
                          ? 'piecesInfo'
                          : item.category == 'FRAME'
                          ? 'badgesInfo'
                          : 'boards',
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFF9FB6C8),
                      fontSize: 12,
                    ),
                  ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed:
                        _busy ||
                            (item.equipped && !canRestoreDefault) ||
                            (item.achievement != null && !item.owned)
                        ? null
                        : () => _act(item),
                    icon: Icon(
                      canRestoreDefault
                          ? Icons.restart_alt_rounded
                          : item.owned
                          ? Icons.checkroom_rounded
                          : item.priceCurrency == 'DIAMONDS'
                          ? Icons.diamond_rounded
                          : Icons.paid_rounded,
                    ),
                    label: Text(
                      canRestoreDefault
                          ? _s('default')
                          : item.equipped
                          ? _s('equipped')
                          : item.owned
                          ? _s('equip')
                          : item.achievement != null
                          ? UiCopy.text('Keep practising to unlock')
                          : item.priceCurrency == 'FREE'
                          ? _s('free')
                          : '${item.priceAmount} ${_s(item.priceCurrency == 'DIAMONDS' ? 'diamonds' : 'coins')}',
                    ),
                    style: FilledButton.styleFrom(
                      backgroundColor: item.priceCurrency == 'DIAMONDS'
                          ? const Color(0xFF7355C8)
                          : const Color(0xFFB8862F),
                      foregroundColor: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _pieceTag(String label) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    decoration: BoxDecoration(
      color: const Color(0xFF102B40),
      borderRadius: BorderRadius.circular(999),
      border: Border.all(color: const Color(0x5545DCCB)),
    ),
    child: Text(
      label,
      style: const TextStyle(
        color: Color(0xFFB9D7E8),
        fontSize: 9,
        fontWeight: FontWeight.w800,
        letterSpacing: .35,
      ),
    ),
  );

  Widget _badgePreview(CosmeticItemDto item, Color accent) => Container(
    width: double.infinity,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(18),
      gradient: const RadialGradient(
        colors: [Color(0xFF173A55), Color(0xFF071625)],
      ),
      border: Border.all(color: accent.withValues(alpha: .8), width: 2),
      boxShadow: [
        BoxShadow(color: accent.withValues(alpha: .25), blurRadius: 24),
      ],
    ),
    child: Stack(
      alignment: Alignment.center,
      children: [
        Positioned.fill(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Image.asset(
              _badgeAsset(item.slug),
              fit: BoxFit.contain,
              filterQuality: FilterQuality.high,
              errorBuilder: (_, _, _) =>
                  Icon(_badgeIcon(item.assetKey), color: accent, size: 88),
            ),
          ),
        ),
        Positioned(
          right: 10,
          top: 10,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: const Color(0xD9071625),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: accent.withValues(alpha: .8)),
            ),
            child: Text(
              _s('badges'),
              style: TextStyle(
                color: accent,
                fontSize: 10,
                fontWeight: FontWeight.w900,
                letterSpacing: 1,
              ),
            ),
          ),
        ),
      ],
    ),
  );

  String _badgeAsset(String slug) => switch (slug) {
    'academy-scout' => 'assets/badges/academy-scout-v1.webp',
    'tactical-eye' => 'assets/badges/tactical-eye-v1.webp',
    'streak-flame' => 'assets/badges/streak-flame-v1.webp',
    'royal-master' => 'assets/badges/royal-master-v1.webp',
    'puzzle-hunter' => 'assets/badges/puzzle-hunter-v1.webp',
    'opening-sage' => 'assets/badges/opening-sage-v1.webp',
    'blitz-charger' => 'assets/badges/blitz-charger-v1.webp',
    'checkmate-crown' => 'assets/badges/checkmate-crown-v1.webp',
    _ => 'assets/badges/academy-scout-v1.webp',
  };

  IconData _badgeIcon(String? key) => switch (key) {
    'tactician' => Icons.center_focus_strong_rounded,
    'streak' => Icons.local_fire_department_rounded,
    'master' => Icons.workspace_premium_rounded,
    _ => Icons.shield_rounded,
  };

  Widget _boardPreview(CosmeticItemDto item) => ClipRRect(
    borderRadius: BorderRadius.circular(16),
    child: SizedBox.expand(
      child: Image.asset(
        _boardAsset(item.slug)!,
        fit: BoxFit.cover,
        filterQuality: FilterQuality.high,
      ),
    ),
  );

  Widget _pieceSetPreview(CosmeticItemDto item) => ClipRRect(
    borderRadius: BorderRadius.circular(16),
    child: Stack(
      fit: StackFit.expand,
      children: [
        Image.asset(
          _pieceSetAsset(item.slug)!,
          fit: BoxFit.cover,
          filterQuality: FilterQuality.high,
        ),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Colors.transparent, Color(0xB804101C)],
              stops: [0.58, 1],
            ),
          ),
        ),
        Positioned(
          left: 12,
          bottom: 10,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: const Color(0xC7071625),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: const Color(0x99F4C75B)),
            ),
            child: Text(
              _s('pieces'),
              style: TextStyle(
                color: Color(0xFFFFD77A),
                fontSize: 9,
                fontWeight: FontWeight.w900,
                letterSpacing: 1.2,
              ),
            ),
          ),
        ),
      ],
    ),
  );

  String? _pieceSetAsset(String slug) => switch (slug) {
    'crimson-crown-3d' => 'assets/pieces/collection/crimson-crown-v1.webp',
    'inferno-gold' => 'assets/pieces/collection/inferno-gold-v1.webp',
    'ruby-emperor' => 'assets/pieces/collection/ruby-emperor-v1.webp',
    'obsidian-regal' => 'assets/pieces/collection/obsidian-regal-v1.webp',
    'sapphire-elite' => 'assets/pieces/collection/sapphire-elite-v1.webp',
    'emerald-sovereign' => 'assets/pieces/collection/emerald-sovereign-v1.webp',
    _ => null,
  };

  String? _boardAsset(String slug) => switch (slug) {
    'royal-walnut' => 'assets/boards/collection/royal-walnut-v1.webp',
    'ocean-teal' => 'assets/boards/collection/ocean-teal-v1.webp',
    'midnight-sapphire' => 'assets/boards/collection/midnight-sapphire-v1.webp',
    'emerald-arena' => 'assets/boards/collection/emerald-arena-v1.webp',
    'amethyst-clash' => 'assets/boards/collection/amethyst-clash-v1.webp',
    'desert-gold' => 'assets/boards/collection/desert-gold-v1.webp',
    'frost-marble' => 'assets/boards/collection/frost-marble-v1.webp',
    'jade-dynasty' => 'assets/boards/collection/jade-dynasty-v1.webp',
    'azure-temple' => 'assets/boards/collection/azure-temple-v1.webp',
    'volcanic-obsidian' => 'assets/boards/collection/volcanic-obsidian-v1.webp',
    'rose-quartz' => 'assets/boards/collection/rose-quartz-v1.webp',
    'celestial-silver' => 'assets/boards/collection/celestial-silver-v1.webp',
    _ => null,
  };

  Widget _preview(Color a, Color b, CosmeticItemDto item) => ClipRRect(
    borderRadius: BorderRadius.circular(14),
    child: AspectRatio(
      aspectRatio: 1.7,
      child: GridView.builder(
        physics: const NeverScrollableScrollPhysics(),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 8,
        ),
        itemCount: 64,
        itemBuilder: (_, i) {
          final dark = ((i ~/ 8) + (i % 8)).isOdd;
          final _ShopPreviewPiece? piece = item.category == 'PIECES'
              ? _previewPiece(i)
              : null;
          return Container(
            color: dark ? b : a,
            alignment: Alignment.center,
            child: piece == null
                ? null
                : Padding(
                    padding: const EdgeInsets.all(1.5),
                    child: ColorFiltered(
                      colorFilter: ColorFilter.mode(
                        _piecePreviewColor(item.slug, piece.side == 'white'),
                        BlendMode.modulate,
                      ),
                      child: Image.asset(
                        'assets/pieces/staunton_${piece.side}_${piece.name}.png',
                        cacheWidth: 160,
                        fit: BoxFit.contain,
                        filterQuality: FilterQuality.high,
                      ),
                    ),
                  ),
          );
        },
      ),
    ),
  );

  Color _piecePreviewColor(String slug, bool white) => switch (slug) {
    'crimson-crown-3d' =>
      white ? const Color(0xFFFFD37A) : const Color(0xFFFF304F),
    'inferno-gold' => white ? const Color(0xFFFFE09A) : const Color(0xFFD99016),
    'ruby-emperor' => white ? const Color(0xFFFFC36A) : const Color(0xFFC9153E),
    'obsidian-regal' =>
      white ? const Color(0xFFE9EEF5) : const Color(0xFF48505C),
    'sapphire-elite' =>
      white ? const Color(0xFFBFE7FF) : const Color(0xFF245DFF),
    'emerald-sovereign' =>
      white ? const Color(0xFFFFD77A) : const Color(0xFF10A86B),
    _ => Colors.white,
  };

  _ShopPreviewPiece? _previewPiece(int square) {
    const List<String> backRank = <String>[
      'rook',
      'knight',
      'bishop',
      'queen',
      'king',
      'bishop',
      'knight',
      'rook',
    ];
    if (square < 8) return _ShopPreviewPiece('black', backRank[square]);
    if (square < 16) return const _ShopPreviewPiece('black', 'pawn');
    if (square >= 48 && square < 56) {
      return const _ShopPreviewPiece('white', 'pawn');
    }
    if (square >= 56) {
      return _ShopPreviewPiece('white', backRank[square - 56]);
    }
    return null;
  }

  Color _color(String? hex, Color fallback) {
    if (hex == null) return fallback;
    return Color(
      int.tryParse(hex.replaceFirst('#', '0xFF')) ?? fallback.toARGB32(),
    );
  }
}

class _ZokoRoyalPack extends StatefulWidget {
  const _ZokoRoyalPack();

  @override
  State<_ZokoRoyalPack> createState() => _ZokoRoyalPackState();
}

class _ZokoRoyalPackState extends State<_ZokoRoyalPack> {
  String _status = '';
  bool _busy = false;
  bool _pending = false;

  @override
  void initState() {
    super.initState();
    unawaited(_refresh());
  }

  Future<void> _refresh() async {
    final status = await ZokoPreview.store('status');
    if (!mounted) return;
    setState(() {
      if (status != 'error') _status = status;
      if (status == 'owned') _pending = false;
    });
  }

  Future<void> _buyOrRefresh() async {
    setState(() => _busy = true);
    final result = await ZokoPreview.store(_pending ? 'status' : 'buy');
    if (!mounted) return;
    if (result == 'refresh') await _refresh();
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (result == 'owned') {
        _status = result;
        _pending = false;
      } else if (result == 'pending') {
        _pending = true;
      }
    });
    if (result == 'error') {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not check the purchase. Please try again.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_status.isEmpty) return const SizedBox.shrink();
    final owned = _status == 'owned';
    return Card(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Royal Board + Premium 3D Pieces'),
            const Text('Royal Emerald board and Emerald Sovereign 3D pieces.'),
            if (owned)
              SwitchListTile(
                title: const Text('Owned · Use in gameplay'),
                value: ZokoPreview.useRoyalPack,
                onChanged: (value) => setState(() => ZokoPreview.useRoyalPack = value),
              )
            else
              FilledButton(
                onPressed: _busy ? null : _buyOrRefresh,
                child: Text(_pending ? 'Check purchase status' : 'Buy for $_status'),
              ),
          ],
        ),
      ),
    );
  }
}

class _BadgePurposeCard extends StatelessWidget {
  const _BadgePurposeCard();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: const Color(0xD90A2033),
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: const Color(0x805DE9D3)),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Icon(Icons.workspace_premium_rounded, color: Color(0xFFE7B54D)),
        SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                _s('badges'),
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w900,
                ),
              ),
              SizedBox(height: 4),
              Text(
                _s('badgesInfo'),
                style: TextStyle(color: Color(0xFF9FB6C8), height: 1.35),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _PieceCollectionGuide extends StatelessWidget {
  const _PieceCollectionGuide();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: const Color(0xD90A2033),
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: const Color(0x805DE9D3)),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Icon(Icons.auto_awesome_rounded, color: Color(0xFFF4C75B)),
        SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                _s('pieces'),
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w900,
                ),
              ),
              SizedBox(height: 4),
              Text(
                _s('piecesInfo'),
                style: TextStyle(color: Color(0xFFB7CAD8), height: 1.35),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _ShopPreviewPiece {
  const _ShopPreviewPiece(this.side, this.name);

  final String side;
  final String name;
}
