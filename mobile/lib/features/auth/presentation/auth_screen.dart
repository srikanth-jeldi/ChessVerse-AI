import 'package:chessverse_ai/core/app_ui_localizations.dart';

import 'dart:async';

import '../../../core/widgets/login_bonus_message.dart';

import 'package:flutter/foundation.dart';
import 'package:flutter_facebook_auth/flutter_facebook_auth.dart';
import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../../core/auth/facebook_sdk_ready.dart';
import '../../../core/config/app_config.dart';
import '../../../core/diagnostics/app_diagnostics.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/zoko_preview/zoko_preview.dart';
import '../data/auth_api.dart';
import '../data/auth_session_store.dart';
import '../data/guest_progress_merge.dart';
import 'web_google_button.dart';
import 'chat_access_copy.dart';

class ChessVerseAuthResult {
  const ChessVerseAuthResult({
    required this.playerName,
    required this.isGuest,
    required this.session,
    this.token,
    this.username,
    this.email,
    this.photoUrl,
    this.playerId,
  });

  final String playerName;
  final bool isGuest;
  final StoredAuthSession session;
  final String? token;
  final String? username;
  final String? email;
  final String? photoUrl;
  final String? playerId;
}

class AuthScreen extends StatefulWidget {
  const AuthScreen({
    required this.onAuthenticated,
    this.guestUpgradeToken,
    this.googleChatOnly = false,
    this.chatLanguage = 'en',
    this.googleAccessMessage,
    super.key,
  });

  final FutureOr<void> Function(ChessVerseAuthResult) onAuthenticated;
  final String? guestUpgradeToken;
  final bool googleChatOnly;
  final String chatLanguage;
  final String? googleAccessMessage;

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  static const AuthApi _authApi = AuthApi();
  static const AuthSessionStore _sessionStore = AuthSessionStore();

  bool _loginMode = true;
  StoredAuthSession? _upgradingGuest;
  String? _upgradingPlayerId;
  bool _verificationMode = false;
  bool _loading = false;
  bool _facebookSigningIn = false;
  bool _googleSigningIn = false;
  bool _rememberMe = true;
  bool _googleInitialized = false;
  bool _showAccountForm = false;
  String? _message;
  String? _error;
  DateTime? _verificationExpiresAt;
  DateTime? _resendAvailableAt;
  Timer? _verificationTimer;

  final TextEditingController _userIdController = TextEditingController();
  final TextEditingController _displayNameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _verificationCodeController =
      TextEditingController();
  StreamSubscription<GoogleSignInAuthenticationEvent>?
  _googleAuthenticationSubscription;

  @override
  void initState() {
    super.initState();
    unawaited(_restoreRememberMePreference());
    if (kIsWeb && !ZokoPreview.enabled) {
      unawaited(_initializeGoogleForWeb());
    }
  }

  Future<void> _restoreRememberMePreference() async {
    if (widget.googleChatOnly) return;
    final bool rememberMe = await _sessionStore.rememberMeEnabled();
    if (mounted) setState(() => _rememberMe = rememberMe);
  }

  Future<void> _setRememberMe(bool value) async {
    setState(() => _rememberMe = value);
    await _sessionStore.setRememberMe(value);
    if (!value) await _sessionStore.clearSession();
  }

  @override
  void dispose() {
    _verificationTimer?.cancel();
    unawaited(_googleAuthenticationSubscription?.cancel());
    _userIdController.dispose();
    _displayNameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _verificationCodeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (ZokoPreview.enabled && widget.googleChatOnly) {
      return const Scaffold(body: SizedBox.shrink());
    }
    if (widget.googleChatOnly) {
      return Scaffold(
        appBar: AppBar(title: const Text('Google')),
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.lock_outline, size: 48),
                  const SizedBox(height: 20),
                  if (widget.googleAccessMessage != null)
                    UiText(
                      widget.googleAccessMessage!,
                      textAlign: TextAlign.center,
                    )
                  else
                    Text(
                      googleChatMessage(widget.chatLanguage),
                      textAlign: TextAlign.center,
                    ),
                  const SizedBox(height: 24),
                  if (_loading)
                    const CircularProgressIndicator()
                  else if (kIsWeb)
                    buildWebGoogleSignInButton()
                  else
                    FilledButton.icon(
                      onPressed: _signInWithGoogle,
                      icon: const Icon(Icons.login),
                      label: const Text('Google'),
                    ),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 16),
                      child: Semantics(liveRegion: true, child: Text(_error!)),
                    ),
                ],
              ),
            ),
          ),
        ),
      );
    }
    final Size viewport = MediaQuery.sizeOf(context);
    final bool compactLandscape =
        viewport.width > viewport.height && viewport.shortestSide < 600;
    return Scaffold(
      backgroundColor: const Color(0xFF020914),
      body: _facebookSigningIn || _googleSigningIn
          ? _SocialSignInOverlay(
              provider: _googleSigningIn
                  ? _SocialSignInProvider.google
                  : _SocialSignInProvider.facebook,
            )
          : DecoratedBox(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: <Color>[Color(0xFF06172A), Color(0xFF020914)],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
              ),
              child: SafeArea(
                child: !_showAccountForm && widget.guestUpgradeToken == null
                    ? _firstOpenWelcome(context)
                    : compactLandscape
                    ? _premiumCompactLandscapeBody(context)
                    : LayoutBuilder(
                        builder:
                            (BuildContext context, BoxConstraints constraints) {
                              return SingleChildScrollView(
                                keyboardDismissBehavior:
                                    ScrollViewKeyboardDismissBehavior.onDrag,
                                padding: const EdgeInsets.all(12),
                                child: ConstrainedBox(
                                  constraints: BoxConstraints(
                                    minHeight: (constraints.maxHeight - 24)
                                        .clamp(0.0, double.infinity),
                                  ),
                                  child: Align(
                                    alignment: Alignment.center,
                                    child: _premiumResponsiveBody(context),
                                  ),
                                ),
                              );
                            },
                      ),
              ),
            ),
    );
  }

  Widget _firstOpenWelcome(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final bool wide = constraints.maxWidth >= 820;
        final bool compact = constraints.maxHeight < 690;
        final double radius = wide ? 38 : 30;
        final double panelHeight = (constraints.maxHeight - (compact ? 16 : 56))
            .clamp(compact && wide ? 340.0 : 560.0, 820.0);
        return Center(
          child: SingleChildScrollView(
            padding: EdgeInsets.all(wide ? (compact ? 8 : 28) : 14),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: 1240,
                minHeight: wide ? panelHeight : 0,
                maxHeight: wide ? panelHeight : double.infinity,
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(radius),
                child: Container(
                  decoration: BoxDecoration(
                    color: const Color(0xFF061528),
                    borderRadius: BorderRadius.circular(radius),
                    border: Border.all(color: const Color(0xFF31516C)),
                    boxShadow: const <BoxShadow>[
                      BoxShadow(
                        color: Color(0x70000000),
                        blurRadius: 60,
                        offset: Offset(0, 24),
                      ),
                      BoxShadow(color: Color(0x44238BFF), blurRadius: 44),
                    ],
                  ),
                  child: Flex(
                    direction: wide ? Axis.horizontal : Axis.vertical,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      if (wide)
                        Expanded(
                          flex: 6,
                          child: _welcomeArtwork(compact: compact),
                        )
                      else
                        ConstrainedBox(
                          constraints: BoxConstraints(
                            minHeight: compact ? 260 : 340,
                          ),
                          child: _welcomeArtwork(compact: true),
                        ),
                      if (wide)
                        Expanded(
                          flex: 4,
                          child: _welcomeActions(wide: wide, compact: compact),
                        )
                      else
                        _welcomeActions(wide: wide, compact: true),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _welcomeArtwork({required bool compact}) => Stack(
    fit: StackFit.loose,
    children: <Widget>[
      Positioned.fill(
        child: Image.asset(
          'assets/backgrounds/onboarding-worldwide-v1.webp',
          fit: BoxFit.cover,
          alignment: const Alignment(.42, .5),
        ),
      ),
      const Positioned.fill(
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: <Color>[
                Color(0x12020B17),
                Color(0x48020B17),
                Color(0xF5051425),
              ],
            ),
          ),
        ),
      ),
      Padding(
        padding: EdgeInsets.all(compact ? 26 : 40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.end,
          children: <Widget>[
            const UiText(
              'YOUR NEXT GREAT MOVE STARTS HERE',
              style: TextStyle(
                color: Color(0xFF58E3D0),
                fontSize: 11,
                letterSpacing: 1.7,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 12),
            Text.rich(
              TextSpan(
                children: <InlineSpan>[
                  TextSpan(text: uiText(context, 'Welcome to\nChessVerse')),
                  TextSpan(
                    text: uiText(context, 'AI'),
                    style: TextStyle(color: AppColors.accentGold),
                  ),
                ],
              ),
              style: TextStyle(
                color: AppColors.textPrimary,
                fontSize: compact ? 34 : 48,
                height: .98,
                letterSpacing: -1.1,
                fontWeight: FontWeight.w900,
                shadows: const <Shadow>[
                  Shadow(color: Color(0xCC000000), blurRadius: 18),
                ],
              ),
            ),
            const SizedBox(height: 14),
            const UiText(
              'Play smarter. Learn faster. Challenge the world.',
              style: TextStyle(
                color: Color(0xFFD6E0EA),
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    ],
  );

  Widget _welcomeActions({required bool wide, required bool compact}) {
    final bool compactLandscape = wide && compact;
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: wide ? (compact ? 34 : 52) : 24,
        vertical: compactLandscape
            ? 12
            : compact
            ? 28
            : 42,
      ),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[Color(0xFF0B2237), Color(0xFF061426)],
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              ClipRRect(
                borderRadius: BorderRadius.circular(compactLandscape ? 9 : 14),
                child: Image.asset(
                  'assets/branding/app_icon.png',
                  width: compactLandscape ? 32 : 54,
                  height: compactLandscape ? 32 : 54,
                ),
              ),
              SizedBox(width: compactLandscape ? 8 : 14),
              Expanded(
                child: Text(
                  'ChessVerseAI',
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: compactLandscape ? 18 : 22,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(
            height: compactLandscape
                ? 8
                : compact
                ? 24
                : 38,
          ),
          const UiText(
            'Ready when you are.',
            style: TextStyle(
              color: AppColors.textPrimary,
              fontSize: 28,
              height: 1.05,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 10),
          if (!compactLandscape && !ZokoPreview.enabled) const LoginBonusMessage(),
          UiText(
            ZokoPreview.enabled
                ? 'Start instantly as a guest.'
                : 'Start instantly as a guest, or sign in to keep your rating, games and learning progress on every device.',
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 15,
              height: 1.5,
            ),
          ),
          SizedBox(
            height: compactLandscape
                ? 12
                : compact
                ? 24
                : 34,
          ),
          SizedBox(
            height: 56,
            child: FilledButton.icon(
              key: const ValueKey<String>('play-as-guest-primary'),
              onPressed: _loading ? null : _continueAsGuest,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.accentGold,
                foregroundColor: const Color(0xFF071421),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              icon: const Icon(Icons.bolt_rounded),
              label: const UiActionText(
                'Play as Guest',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
              ),
            ),
          ),
          if (!ZokoPreview.enabled) const SizedBox(height: 12),
          if (!ZokoPreview.enabled) OutlinedButton.icon(
            key: const ValueKey<String>('open-account-access'),
            onPressed: () => setState(() => _showAccountForm = true),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(54),
              foregroundColor: AppColors.textPrimary,
              side: const BorderSide(color: Color(0xFF55DECC)),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            icon: const Icon(Icons.person_outline_rounded, size: 20),
            label: const UiActionText(
              'Sign In or Create Account',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
          if (!compactLandscape) SizedBox(height: compact ? 20 : 30),
          if (!compactLandscape)
            const Wrap(
              alignment: WrapAlignment.center,
              spacing: 16,
              runSpacing: 8,
              children: <Widget>[
                _WelcomeTrustItem(Icons.bolt_rounded, 'Instant play'),
                _WelcomeTrustItem(Icons.sync_rounded, 'Cloud progress'),
                _WelcomeTrustItem(Icons.shield_outlined, 'Fair play'),
              ],
            ),
        ],
      ),
    );
  }

  Widget _premiumCompactLandscapeBody(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        return KeyedSubtree(
          key: const ValueKey<String>('auth-landscape-split'),
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Container(
                  width: 900,
                  height: 600,
                  decoration: BoxDecoration(
                    color: const Color(0xF2061426),
                    borderRadius: BorderRadius.circular(28),
                    border: Border.all(color: const Color(0xFF2B405B)),
                  ),
                  child: Row(
                    children: <Widget>[
                      SizedBox(
                        width: 330,
                        child: Stack(
                          fit: StackFit.expand,
                          children: <Widget>[
                            Image.asset(
                              'assets/backgrounds/home-online-hero-v1.webp',
                              fit: BoxFit.cover,
                            ),
                            const DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: <Color>[
                                    Color(0x99061426),
                                    Color(0xF2061426),
                                  ],
                                ),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.all(34),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: <Widget>[
                                  _premiumBrandHeader(context, dense: false),
                                  const SizedBox(height: 26),
                                  Image.asset(
                                    'assets/pieces/staunton_black_king.png',
                                    height: 220,
                                    fit: BoxFit.contain,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(42, 22, 42, 22),
                          child: SingleChildScrollView(
                            child: _premiumFormContent(
                              context,
                              showBrand: false,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _premiumResponsiveBody(BuildContext context) {
    final Size viewport = MediaQuery.sizeOf(context);
    final bool wide = viewport.shortestSide >= 600 && viewport.width >= 900;
    final bool compact = viewport.width < 430;
    final Widget card = SizedBox(
      width: viewport.width < 546 ? viewport.width - 32 : 490,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(30),
        child: Stack(
          children: <Widget>[
            Positioned.fill(child: _premiumPanelBackground()),
            Padding(
              padding: EdgeInsets.fromLTRB(
                compact ? 28 : 42,
                compact ? 24 : 34,
                compact ? 28 : 42,
                compact ? 26 : 36,
              ),
              child: _premiumFormContent(context),
            ),
          ],
        ),
      ),
    );
    if (!wide) return card;
    return SizedBox(
      width: (viewport.width - 36).clamp(510.0, 1600.0).toDouble(),
      height: (viewport.height - 40).clamp(620.0, 900.0).toDouble(),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(30),
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            Image.asset(
              'assets/backgrounds/home-online-hero-v1.webp',
              fit: BoxFit.cover,
              alignment: Alignment.centerRight,
            ),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: <Color>[
                    Color(0xFF041225),
                    Color(0xF2051428),
                    Color(0x40020A16),
                    Colors.transparent,
                  ],
                  stops: <double>[0, .42, .62, 1],
                ),
              ),
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: Container(
                width: 720,
                margin: const EdgeInsets.all(18),
                padding: const EdgeInsets.fromLTRB(64, 34, 64, 36),
                decoration: BoxDecoration(
                  color: const Color(0xE8061426),
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(color: const Color(0xFF263B55)),
                ),
                child: SingleChildScrollView(
                  child: _premiumFormContent(context),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _premiumFormContent(BuildContext context, {bool showBrand = true}) {
    // Typical phones are ~720-850 logical px tall. Treating every one of
    // them as dense made the complete form look cramped in the middle of the
    // screen. Only genuinely short windows use the compressed rhythm.
    final bool dense = MediaQuery.sizeOf(context).height < 900;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (showBrand) _premiumBrandHeader(context, dense: dense),
        if (showBrand) SizedBox(height: dense ? 10 : 24),
        UiText(
          widget.guestUpgradeToken != null
              ? 'Secure your progress'
              : _verificationMode
              ? 'Verify your email'
              : _loginMode
              ? 'Welcome'
              : 'Create your account',
          style: Theme.of(context).textTheme.headlineMedium?.copyWith(
            color: AppColors.textPrimary,
            fontSize: dense ? 26 : 31,
            fontWeight: FontWeight.w900,
            height: 1.05,
          ),
        ),
        SizedBox(height: dense ? 6 : 10),
        UiText(
          widget.guestUpgradeToken != null
              ? 'Choose Email, Google or Facebook. Your guest progress stays safe.'
              : _loginMode
              ? 'Login to continue your games,\nratings and progress'
              : 'Create your ChessVerseAI identity\nand keep your progress secure',
          style: TextStyle(
            color: Color(0xFF9EACC2),
            fontSize: dense ? 13 : 16,
            height: dense ? 1.3 : 1.5,
          ),
        ),
        SizedBox(height: dense ? 12 : 22),
        if (!_verificationMode && widget.guestUpgradeToken == null)
          _premiumModeSelectorWithKing(),
        SizedBox(height: dense ? 10 : 16),
        ..._premiumFormFields(context),
        if (_message != null) ...<Widget>[
          SizedBox(height: dense ? 8 : 14),
          _Notice(message: _message!, isError: false),
        ],
        if (_error != null) ...<Widget>[
          SizedBox(height: dense ? 8 : 14),
          _Notice(message: _error!, isError: true),
        ],
        SizedBox(height: dense ? 10 : 18),
        if (widget.guestUpgradeToken == null) _premiumPrimaryButton(),
        if (widget.guestUpgradeToken == null) ...<Widget>[
          SizedBox(height: dense ? 9 : 17),
          const _DividerLabel('or'),
          SizedBox(height: dense ? 9 : 16),
          _premiumGuestButton(),
          if (!ZokoPreview.enabled) ...<Widget>[
            SizedBox(height: dense ? 9 : 17),
            const _DividerLabel('or continue with'),
            SizedBox(height: dense ? 8 : 14),
          ],
        ],
        if (!ZokoPreview.enabled) _premiumSocialButtons(),
        if (widget.guestUpgradeToken != null) ...<Widget>[
          SizedBox(height: dense ? 10 : 14),
          OutlinedButton.icon(
            onPressed: _loading ? null : _loginGuestWithEmail,
            icon: const Icon(Icons.mail_outline_rounded),
            label: const UiActionText('LOGIN WITH EMAIL'),
          ),
        ],
        if (widget.guestUpgradeToken == null) ...<Widget>[
          SizedBox(height: dense ? 8 : 18),
          if (!dense) const _SecurityNote(),
        ],
      ],
    );
  }

  Widget _premiumPanelBackground() {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xFF061426),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: const Color(0xFF263B55), width: 1.5),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.55),
            blurRadius: 34,
            offset: const Offset(0, 18),
          ),
        ],
      ),
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          Positioned.fill(
            child: Opacity(
              opacity: 0.32,
              child: Image.asset(
                'assets/backgrounds/home-online-hero-v1.webp',
                fit: BoxFit.cover,
                alignment: const Alignment(.72, .18),
              ),
            ),
          ),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: <Color>[
                  Color(0xFF061426),
                  Color(0xF0061426),
                  Color(0x8A061426),
                ],
                stops: <double>[0, 0.58, 1],
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: 125,
            child: CustomPaint(painter: _CheckerPainter()),
          ),
        ],
      ),
    );
  }

  Widget _premiumBrandHeader(BuildContext context, {required bool dense}) {
    return Column(
      children: <Widget>[
        ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: Image.asset(
            'assets/branding/app_icon.png',
            width: dense ? 58 : 82,
            height: dense ? 58 : 82,
            fit: BoxFit.cover,
          ),
        ),
        SizedBox(height: dense ? 6 : 12),
        Text.rich(
          TextSpan(
            children: <InlineSpan>[
              TextSpan(text: uiText(context, 'ChessVerse')),
              TextSpan(
                text: uiText(context, 'AI'),
                style: TextStyle(color: AppColors.accentGold),
              ),
            ],
          ),
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
            color: AppColors.textPrimary,
            fontSize: dense ? 21 : 26,
            fontWeight: FontWeight.w900,
          ),
        ),
        SizedBox(height: dense ? 7 : 14),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Container(width: 54, height: 1, color: const Color(0xFF29405B)),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 12),
              child: Icon(
                Icons.diamond_rounded,
                size: 11,
                color: AppColors.accentGold,
              ),
            ),
            Container(width: 54, height: 1, color: const Color(0xFF29405B)),
          ],
        ),
      ],
    );
  }

  Widget _premiumModeSelector() {
    return Container(
      key: const ValueKey<String>('auth-mode-selector'),
      height: 46,
      decoration: BoxDecoration(
        color: const Color(0xAA071528),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: const Color(0xFF344B65)),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: _ModeButton(
              selected: _loginMode,
              icon: Icons.login_rounded,
              label: uiText(context, 'Login'),
              onTap: _loading ? null : () => _setPremiumLoginMode(true),
            ),
          ),
          Expanded(
            child: _ModeButton(
              selected: !_loginMode,
              icon: Icons.person_add_alt_rounded,
              label: uiText(context, 'Register'),
              onTap: _loading ? null : () => _setPremiumLoginMode(false),
            ),
          ),
        ],
      ),
    );
  }

  Widget _premiumModeSelectorWithKing() {
    return Stack(
      clipBehavior: Clip.none,
      children: <Widget>[
        _premiumModeSelector(),
        Positioned(
          key: const ValueKey<String>('auth-king-anchor'),
          right: -58,
          bottom: 46,
          width: 160,
          height: 255,
          child: IgnorePointer(
            child: Opacity(
              opacity: 0.58,
              child: Image.asset(
                'assets/pieces/staunton_black_king.png',
                fit: BoxFit.contain,
                alignment: Alignment.bottomCenter,
              ),
            ),
          ),
        ),
      ],
    );
  }

  void _setPremiumLoginMode(bool value) {
    setState(() {
      _loginMode = value;
      _error = null;
      _message = null;
    });
  }

  List<Widget> _premiumFormFields(BuildContext context) {
    if (widget.guestUpgradeToken != null) {
      return const <Widget>[
        LoginBonusMessage(),
        UiText(
          'Link Google or Facebook to keep this guest profile, rating and match history across devices. Your existing progress will not be deleted.',
          style: TextStyle(color: AppColors.textSecondary, height: 1.45),
        ),
      ];
    }
    if (_verificationMode) {
      return <Widget>[
        UiText(
          'Enter the 6-digit code sent to {0}.',
          values: [_emailController.text.trim()],
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const SizedBox(height: 12),
        _AuthField(
          controller: _verificationCodeController,
          label: uiText(context, 'Verification code'),
          icon: Icons.verified_outlined,
          keyboardType: TextInputType.number,
          maxLength: 6,
          onSubmitted: (_) => _submit(),
        ),
        Row(
          children: <Widget>[
            Expanded(child: Text(_verificationStatusText)),
            TextButton(
              onPressed: _loading || !_canResendVerification
                  ? null
                  : _resendVerificationCode,
              child: const UiActionText('Resend code'),
            ),
          ],
        ),
      ];
    }
    return <Widget>[
      if (!_loginMode) ...<Widget>[
        _AuthField(
          controller: _userIdController,
          label: uiText(context, 'User ID'),
          icon: Icons.alternate_email_rounded,
        ),
        const SizedBox(height: 12),
        _AuthField(
          controller: _displayNameController,
          label: uiText(context, 'Player name'),
          icon: Icons.person_outline_rounded,
        ),
        const SizedBox(height: 12),
      ],
      _AuthField(
        controller: _emailController,
        label: _loginMode ? 'Email or Username' : 'Email',
        icon: Icons.mail_outline_rounded,
        keyboardType: TextInputType.emailAddress,
      ),
      const SizedBox(height: 8),
      _AuthField(
        controller: _passwordController,
        label: _loginMode ? 'Password' : 'Create password',
        icon: Icons.lock_outline_rounded,
        obscureText: true,
        onSubmitted: (_) => _submit(),
      ),
      if (_loginMode) ...<Widget>[
        const SizedBox(height: 5),
        Row(
          children: <Widget>[
            Checkbox(
              value: _rememberMe,
              activeColor: AppColors.accentGold,
              checkColor: const Color(0xFF08111D),
              visualDensity: VisualDensity.compact,
              onChanged: _loading
                  ? null
                  : (bool? value) => unawaited(_setRememberMe(value ?? true)),
            ),
            const Expanded(
              child: UiText(
                'Remember me',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 13),
              ),
            ),
            Flexible(
              child: TextButton(
                style: TextButton.styleFrom(
                  minimumSize: Size.zero,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 8,
                  ),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  visualDensity: VisualDensity.compact,
                ),
                onPressed: _loading ? null : _forgotPassword,
                child: const UiActionText(
                  'Forgot password?',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.accentGold, fontSize: 13),
                ),
              ),
            ),
          ],
        ),
      ],
    ];
  }

  Widget _premiumPrimaryButton() {
    return Container(
      height: 46,
      decoration: BoxDecoration(
        gradient: AppColors.goldGradient,
        borderRadius: BorderRadius.circular(13),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: AppColors.accentGold.withValues(alpha: 0.35),
            blurRadius: 18,
          ),
        ],
      ),
      child: FilledButton.icon(
        style: FilledButton.styleFrom(
          backgroundColor: Colors.transparent,
          foregroundColor: const Color(0xFF101010),
          shadowColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(13),
          ),
        ),
        onPressed: _loading ? null : _submit,
        icon: _loading
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(Icons.login_rounded),
        label: UiActionText(
          _verificationMode
              ? 'Verify & Continue'
              : _loginMode
              ? 'Login'
              : 'Send Code',
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
        ),
      ),
    );
  }

  Widget _premiumGuestButton() {
    return OutlinedButton(
      style: OutlinedButton.styleFrom(
        foregroundColor: const Color(0xFF5EEAD4),
        side: const BorderSide(color: Color(0xFF5EEAD4)),
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      onPressed: _loading ? null : _continueAsGuest,
      child: const Column(
        children: <Widget>[
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Icon(Icons.person_outline_rounded, size: 20),
                SizedBox(width: 8),
                UiText(
                  'Continue as Guest',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
              ],
            ),
          ),
          SizedBox(height: 3),
          UiText(
            'Start playing instantly. Upgrade anytime.',
            style: TextStyle(color: Color(0xFF9EACC2), fontSize: 11),
          ),
        ],
      ),
    );
  }

  Widget _premiumSocialButtons() {
    final bool filePreview =
        kIsWeb &&
        (Uri.base.scheme == 'file' ||
            Uri.base.host == '127.0.0.1' ||
            Uri.base.host == 'localhost');
    final bool compactWeb = kIsWeb && MediaQuery.sizeOf(context).width < 600;
    if (compactWeb && !filePreview && widget.guestUpgradeToken == null) {
      return Column(
        children: <Widget>[
          SizedBox(
            height: 42,
            child: Center(child: buildWebGoogleSignInButton()),
          ),
          const SizedBox(height: 10),
          _SocialButton(
            label: 'Facebook',
            onPressed: _loading ? null : _signInWithFacebook,
            child: const Icon(Icons.facebook_rounded, color: Color(0xFF4285F4)),
          ),
        ],
      );
    }
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        // Guest accounts can be secured with either provider. Hiding Facebook
        // here left upgrade users with only Google in both orientations.
        final double buttonWidth = ((constraints.maxWidth - 10) / 2)
            .floorToDouble();
        return Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            SizedBox(
              width: buttonWidth,
              height: 50,
              child: kIsWeb && !filePreview
                  ? Center(child: buildWebGoogleSignInButton())
                  : _SocialButton(
                      label: 'Google',
                      onPressed: _loading ? null : _signInWithGoogle,
                      child: Transform.translate(
                        offset: const Offset(0, -1.5),
                        child: const Text(
                          'G',
                          style: TextStyle(
                            color: Color(0xFF4285F4),
                            fontSize: 22,
                            fontWeight: FontWeight.w900,
                            height: 1,
                          ),
                        ),
                      ),
                    ),
            ),
            const SizedBox(width: 10),
            SizedBox(
              width: buttonWidth,
              height: 50,
              child: _SocialButton(
                label: 'Facebook',
                onPressed: _loading ? null : _signInWithFacebook,
                child: const Icon(
                  Icons.facebook_rounded,
                  color: Color(0xFF4285F4),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  // ignore: unused_element
  Widget _buildLegacy(BuildContext context) {
    return Scaffold(
      body: DecoratedBox(
        decoration: const BoxDecoration(gradient: AppColors.backgroundGradient),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: AppColors.surface.withValues(alpha: 0.94),
                    borderRadius: BorderRadius.circular(26),
                    border: Border.all(color: AppColors.border),
                    boxShadow: <BoxShadow>[
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.36),
                        blurRadius: 38,
                        offset: const Offset(0, 20),
                      ),
                    ],
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(22),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            ClipRRect(
                              borderRadius: BorderRadius.circular(14),
                              child: Image.asset(
                                'assets/branding/app_icon.png',
                                width: 54,
                                height: 54,
                                fit: BoxFit.cover,
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: UiText(
                                'CHESSVERSEAI',
                                style: Theme.of(context).textTheme.titleLarge
                                    ?.copyWith(
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: 0.4,
                                    ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 28),
                        UiText(
                          widget.guestUpgradeToken != null
                              ? 'Secure your progress'
                              : _verificationMode
                              ? 'Verify your email'
                              : _loginMode
                              ? 'Welcome'
                              : 'Create ChessVerseAI ID',
                          style: Theme.of(context).textTheme.headlineMedium
                              ?.copyWith(
                                fontSize: 34,
                                fontWeight: FontWeight.w900,
                              ),
                        ),
                        const SizedBox(height: 18),
                        if (!_verificationMode &&
                            widget.guestUpgradeToken == null)
                          SegmentedButton<bool>(
                            segments: const <ButtonSegment<bool>>[
                              ButtonSegment<bool>(
                                value: false,
                                label: UiText('Register'),
                                icon: Icon(Icons.person_add_alt_rounded),
                              ),
                              ButtonSegment<bool>(
                                value: true,
                                label: UiText('Login'),
                                icon: Icon(Icons.check_rounded),
                              ),
                            ],
                            selected: <bool>{_loginMode},
                            onSelectionChanged: _loading
                                ? null
                                : (Set<bool> value) {
                                    setState(() {
                                      _loginMode = value.first;
                                      _error = null;
                                      _message = null;
                                    });
                                  },
                          ),
                        const SizedBox(height: 18),
                        if (widget.guestUpgradeToken != null) ...<Widget>[
                          const UiText(
                            'Use Email, Google or Facebook to secure this guest profile, rating and match history across devices. Your existing progress will not be deleted.',
                            style: TextStyle(
                              color: AppColors.textSecondary,
                              height: 1.45,
                            ),
                          ),
                        ] else if (_verificationMode) ...<Widget>[
                          UiText(
                            'Enter the 6-digit code sent to {0}.',
                            values: [_emailController.text.trim()],
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                          const SizedBox(height: 12),
                          _AuthField(
                            controller: _verificationCodeController,
                            label: uiText(context, 'Verification code'),
                            icon: Icons.verified_outlined,
                            keyboardType: TextInputType.number,
                            maxLength: 6,
                            onSubmitted: (_) => _submit(),
                          ),
                          const SizedBox(height: 4),
                          Row(
                            children: <Widget>[
                              Expanded(
                                child: Text(
                                  _verificationStatusText,
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ),
                              TextButton(
                                onPressed: _loading || !_canResendVerification
                                    ? null
                                    : _resendVerificationCode,
                                child: const UiActionText('Resend code'),
                              ),
                            ],
                          ),
                        ] else if (!_loginMode) ...<Widget>[
                          _AuthField(
                            controller: _userIdController,
                            label: uiText(context, 'User ID'),
                            icon: Icons.alternate_email_rounded,
                          ),
                          const SizedBox(height: 12),
                          _AuthField(
                            controller: _displayNameController,
                            label: uiText(context, 'Player name'),
                            icon: Icons.person_outline_rounded,
                          ),
                          const SizedBox(height: 12),
                        ],
                        if (!_verificationMode &&
                            widget.guestUpgradeToken == null) ...<Widget>[
                          _AuthField(
                            controller: _emailController,
                            label: _loginMode ? 'User ID or email' : 'Email',
                            icon: Icons.mail_outline_rounded,
                            keyboardType: TextInputType.emailAddress,
                          ),
                          const SizedBox(height: 12),
                          _AuthField(
                            controller: _passwordController,
                            label: _loginMode ? 'Password' : 'Create password',
                            icon: Icons.lock_outline_rounded,
                            obscureText: true,
                            onSubmitted: (_) => _submit(),
                          ),
                        ],
                        if (_loginMode &&
                            !_verificationMode &&
                            widget.guestUpgradeToken == null)
                          Row(
                            children: <Widget>[
                              Checkbox(
                                value: _rememberMe,
                                onChanged: _loading
                                    ? null
                                    : (bool? value) => unawaited(
                                        _setRememberMe(value ?? true),
                                      ),
                              ),
                              const Expanded(child: UiText('Remember me')),
                              TextButton(
                                onPressed: _loading ? null : _forgotPassword,
                                child: const UiActionText('Forgot password?'),
                              ),
                            ],
                          ),
                        if (_message != null) ...<Widget>[
                          const SizedBox(height: 12),
                          _Notice(message: _message!, isError: false),
                        ],
                        if (_error != null) ...<Widget>[
                          const SizedBox(height: 12),
                          _Notice(message: _error!, isError: true),
                        ],
                        const SizedBox(height: 18),
                        if (widget.guestUpgradeToken == null)
                          FilledButton.icon(
                            onPressed: _loading ? null : _submit,
                            icon: _loading
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.login_rounded),
                            label: UiActionText(
                              _verificationMode
                                  ? 'Verify & Continue'
                                  : _loginMode
                                  ? 'Login'
                                  : 'Send Code',
                            ),
                          ),
                        if (widget.guestUpgradeToken == null)
                          const SizedBox(height: 10),
                        if (widget.guestUpgradeToken == null)
                          OutlinedButton.icon(
                            onPressed: _loading ? null : _continueAsGuest,
                            icon: const Icon(Icons.person_pin_circle_outlined),
                            label: const UiActionText(
                              'Continue as Guest Player',
                            ),
                          ),
                        const SizedBox(height: 10),
                        if (!ZokoPreview.enabled) Row(
                          children: <Widget>[
                            Expanded(
                              child: kIsWeb
                                  ? Center(child: buildWebGoogleSignInButton())
                                  : OutlinedButton.icon(
                                      onPressed: _loading
                                          ? null
                                          : _signInWithGoogle,
                                      icon: const Icon(
                                        Icons.g_mobiledata_rounded,
                                      ),
                                      label: UiActionText(
                                        widget.guestUpgradeToken == null
                                            ? 'Google'
                                            : 'SECURE WITH GOOGLE',
                                      ),
                                    ),
                            ),
                          ],
                        ),
                        if (!ZokoPreview.enabled && widget.guestUpgradeToken == null)
                          const SizedBox(height: 10),
                        if (!ZokoPreview.enabled && widget.guestUpgradeToken == null)
                          OutlinedButton.icon(
                            onPressed: _loading ? null : _signInWithFacebook,
                            icon: const Icon(Icons.facebook_rounded),
                            label: const UiActionText('Facebook Login'),
                          ),
                        const SizedBox(height: 16),
                        UiText(
                          'Guest players receive a secure numbered identity for online games, ratings and history. Add Google or email later for account recovery.',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: AppColors.textSecondary),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _signInWithFacebook() async {
    setState(() {
      _loading = true;
      _facebookSigningIn = true;
      _error = null;
      _message = null;
    });
    try {
      if (kIsWeb) await ensureFacebookSdkReady();
      final LoginResult result = await FacebookAuth.instance.login(
        permissions: const <String>['email', 'public_profile'],
        // Some Facebook app variants expose ProxyAuth in package metadata but
        // cannot launch it, which crashes the native SDK before it can fall
        // back. Browser OAuth is consistent across Android devices.
        loginBehavior: LoginBehavior.webOnly,
      );
      if (result.status == LoginStatus.cancelled) {
        AppDiagnostics.log('facebook_sign_in_failed', {'code': 'cancelled'});
        if (mounted) {
          setState(
            () => _error = UiCopy.text(
              'Sign-in was not completed. Please try again.',
            ),
          );
        }
        return;
      }
      if (result.status != LoginStatus.success || result.accessToken == null) {
        throw AuthApiException(
          result.message ?? 'Facebook sign-in failed. Please try again.',
        );
      }
      final String accessToken = result.accessToken!.tokenString;
      final String? upgradeToken = widget.guestUpgradeToken;
      final Map<String, dynamic> data = upgradeToken == null
          ? await _authApi.post('facebook', <String, String>{
              'accessToken': accessToken,
            })
          : await _authApi.upgradeGuestWithFacebook(upgradeToken, accessToken);
      await _completeAuthentication(data);
    } on AuthApiException catch (error) {
      AppDiagnostics.log('facebook_sign_in_failed', <String, Object?>{
        'type': 'api',
        'status': error.statusCode,
      });
      if (mounted) setState(() => _error = error.message);
    } on Object catch (error, stack) {
      unawaited(
        AppDiagnostics.recordError(
          error,
          stack,
          reason: 'Facebook sign-in failed',
        ),
      );
      if (mounted) {
        setState(() => _error = 'Facebook sign-in failed. Please try again.');
      }
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
          _facebookSigningIn = false;
        });
      }
    }
  }

  Future<void> _initializeGoogleForWeb() async {
    try {
      final GoogleSignIn googleSignIn = GoogleSignIn.instance;
      await googleSignIn.initialize(clientId: AppConfig.googleWebClientId);
      _googleInitialized = true;
      _googleAuthenticationSubscription = googleSignIn.authenticationEvents
          .listen(
            (GoogleSignInAuthenticationEvent event) {
              if (event is GoogleSignInAuthenticationEventSignIn) {
                unawaited(_authenticateGoogleAccount(event.user));
              }
            },
            onError: (Object _) {
              if (mounted) {
                setState(() {
                  _loading = false;
                  // Google initializes in the background on web. A blocked popup,
                  // privacy extension or signed-out One Tap session must not show
                  // an error before the user asks to sign in with Google.
                  _googleInitialized = false;
                });
              }
            },
          );
    } catch (_) {
      if (mounted) {
        setState(() {
          // Keep Facebook/email login clean and usable. The explicit Google
          // button retries initialization and reports an actionable error.
          _googleInitialized = false;
        });
      }
    }
  }

  Future<void> _signInWithGoogle() async {
    setState(() {
      _loading = true;
      _googleSigningIn = true;
      _error = null;
      _message = null;
    });
    try {
      final GoogleSignIn googleSignIn = GoogleSignIn.instance;
      if (!_googleInitialized) {
        await googleSignIn.initialize(
          clientId: defaultTargetPlatform == TargetPlatform.iOS
              ? AppConfig.googleIosClientId
              : null,
          serverClientId: AppConfig.googleWebClientId,
        );
        _googleInitialized = true;
      }
      final GoogleSignInAccount account = await googleSignIn.authenticate();
      await _authenticateGoogleAccount(account, manageLoading: false);
    } on GoogleSignInException catch (error) {
      AppDiagnostics.log('google_sign_in_failed', <String, Object?>{
        'code': error.code.name,
      });
      if (mounted) {
        // Android CredentialManager also reports some OAuth configuration
        // failures as canceled. Never silently send the player back to login.
        setState(
          () => _error = error.code == GoogleSignInExceptionCode.canceled
              ? UiCopy.text('Sign-in was not completed. Please try again.')
              : 'Google sign-in failed. Please try again.',
        );
      }
    } on AuthApiException catch (error) {
      AppDiagnostics.log('google_sign_in_failed', <String, Object?>{
        'type': 'api',
        'status': error.statusCode,
      });
      if (mounted) setState(() => _error = error.message);
    } on Object catch (error, stack) {
      unawaited(
        AppDiagnostics.recordError(
          error,
          stack,
          reason: 'Google sign-in failed',
        ),
      );
      if (mounted) {
        setState(() => _error = 'Google sign-in failed. Please try again.');
      }
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
          _googleSigningIn = false;
        });
      }
    }
  }

  Future<void> _authenticateGoogleAccount(
    GoogleSignInAccount account, {
    bool manageLoading = true,
  }) async {
    if (manageLoading && mounted) {
      setState(() {
        _loading = true;
        _googleSigningIn = true;
        _error = null;
        _message = null;
      });
    }
    try {
      final String? idToken = account.authentication.idToken;
      if (idToken == null || idToken.isEmpty) {
        throw const AuthApiException(
          'Google did not return a secure ID token. Please try again.',
        );
      }
      final String? upgradeToken = widget.guestUpgradeToken;
      final Map<String, dynamic> data = upgradeToken == null
          ? await _authApi.post('google', <String, String>{'idToken': idToken})
          : await _upgradeGoogle(upgradeToken, idToken);
      await _completeAuthentication(data, photoUrl: account.photoUrl);
    } on AuthApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Google sign-in failed. Please try again.');
      }
    } finally {
      if (manageLoading && mounted) {
        setState(() {
          _loading = false;
          _googleSigningIn = false;
        });
      }
    }
  }

  Future<Map<String, dynamic>> _upgradeGoogle(
    String token,
    String idToken,
  ) async {
    _upgradingGuest = await _sessionStore.read();
    final previous = await _authApi.currentPlayer(token);
    _upgradingPlayerId = previous['id']?.toString();
    return _authApi.upgradeGuestWithGoogle(token, idToken);
  }

  Future<void> _completeAuthentication(
    Map<String, dynamic> data, {
    String? photoUrl,
    bool? guestOverride,
  }) async {
    final String token = data['token'] as String? ?? '';
    final DateTime? expiresAt = DateTime.tryParse(
      data['expiresAt'] as String? ?? '',
    );
    if (token.isEmpty || expiresAt == null) {
      throw const AuthApiException('The server returned an invalid session.');
    }

    Map<String, dynamic> player = _stringKeyedMap(data['player']);
    try {
      // Treat /me as the source of truth. Native Google Sign-In responses can
      // arrive before all player fields have been materialised in the client.
      final Map<String, dynamic> currentPlayer = await _authApi.currentPlayer(
        token,
      );
      if (currentPlayer.isNotEmpty) {
        player = currentPlayer;
      }
    } on AuthApiException {
      // The authentication response is still a valid fallback when /me is
      // temporarily unavailable.
    }

    final String? username = _nonBlankString(player['username']);
    final String? email = _nonBlankString(player['email']);
    final String? resolvedPhotoUrl =
        _nonBlankString(player['photoUrl']) ?? _nonBlankString(photoUrl);
    final bool isGuest = guestOverride ?? player['guest'] == true;
    final String name =
        _nonBlankString(player['displayName']) ??
        username ??
        email?.split('@').first ??
        'ChessVerseAI Player';
    final StoredAuthSession session = StoredAuthSession(
      token: token,
      expiresAt: expiresAt,
      displayName: name,
      username: username,
      email: email,
      photoUrl: resolvedPhotoUrl,
      isGuest: isGuest,
      refreshToken: _nonBlankString(data['refreshToken']),
      refreshExpiresAt: DateTime.tryParse(
        data['refreshExpiresAt'] as String? ?? '',
      ),
      sessionId: _nonBlankString(data['sessionId']),
    );
    final previousGuest = _upgradingGuest;
    final nextIdentity = await _sessionStore.progressIdentity(session);
    if (previousGuest?.isGuest == true && !isGuest) {
      // Persist recovery data before switching the stored session/active archive.
      await GuestProgressMerge.save(
        previous: await _sessionStore.progressIdentity(previousGuest!),
        target: nextIdentity,
        samePlayer: _upgradingPlayerId == player['id']?.toString(),
      );
    }
    try {
      if (_rememberMe || isGuest) {
        await _sessionStore.write(session);
      } else {
        await _sessionStore.setRememberMe(false);
        await _sessionStore.clearSession();
      }
    } catch (error, stack) {
      // A browser privacy setting or unavailable secure-storage backend must
      // not discard an otherwise valid server-authenticated session.
      unawaited(
        AppDiagnostics.recordError(
          error,
          stack,
          reason: 'Authenticated session could not be persisted',
        ),
      );
      // Keep the target-bound recovery snapshot and source archive intact.
      // Never switch the archive while the stored session still owns the guest.
      if (previousGuest?.isGuest == true && !isGuest) rethrow;
    }
    if (!isGuest) {
      await GuestProgressMerge.restore(nextIdentity);
    }
    if (!mounted) return;
    await widget.onAuthenticated(
      ChessVerseAuthResult(
        playerId: _nonBlankString(player['id']),
        playerName: name,
        isGuest: isGuest,
        session: session,
        token: token,
        username: username,
        email: email,
        photoUrl: resolvedPhotoUrl,
      ),
    );
  }

  Future<void> _continueAsGuest() async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final String installationId = await _sessionStore.installationId();
      final Map<String, dynamic> data = await _authApi.post(
        'guest',
        <String, String>{'installationId': installationId},
      );
      await _completeAuthentication(data);
    } on AuthApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'Guest identity could not be created. Try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Map<String, dynamic> _stringKeyedMap(Object? value) {
    if (value is! Map) return <String, dynamic>{};
    return value.map(
      (Object? key, Object? entry) =>
          MapEntry<String, dynamic>(key.toString(), entry),
    );
  }

  String? _nonBlankString(Object? value) {
    if (value is! String) return null;
    final String trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  Future<void> _submit() async {
    if (!_validateCurrentForm()) return;
    setState(() {
      _loading = true;
      _error = null;
      _message = null;
    });
    try {
      if (_verificationMode) {
        final Map<String, dynamic> data = await _authApi.post(
          'verify-email',
          <String, String>{
            'email': _emailController.text.trim(),
            'code': _verificationCodeController.text.trim(),
          },
        );
        await _completeAuthentication(data);
      } else if (_loginMode) {
        final Map<String, dynamic> data = await _authApi.post(
          'login',
          <String, String>{
            'identity': _emailController.text.trim(),
            'password': _passwordController.text,
          },
        );
        await _completeAuthentication(data);
      } else {
        final Map<String, dynamic> data = await _authApi.post(
          'register',
          <String, String>{
            'username': _userIdController.text.trim(),
            'displayName': _displayNameController.text.trim(),
            'email': _emailController.text.trim(),
            'password': _passwordController.text,
          },
        );
        setState(() {
          _message =
              data['message'] as String? ??
              'Verification code sent. Check your email.';
          _verificationMode = true;
          _applyVerificationTiming(data);
        });
      }
    } on AuthApiException catch (error) {
      setState(() => _error = error.message);
    } catch (_) {
      setState(() => _error = 'Something went wrong. Please try again.');
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  bool _validateCurrentForm() {
    if (_verificationMode) {
      if (!RegExp(r'^\d{6}$')
          .hasMatch(_verificationCodeController.text.trim())) {
        setState(() => _error = 'Enter the complete 6-digit code.');
        return false;
      }
      return true;
    }
    if (_loginMode) {
      if (_emailController.text.trim().isEmpty ||
          _passwordController.text.isEmpty) {
        setState(() => _error = 'Enter your user ID/email and password.');
        return false;
      }
      return true;
    }

    final String username = _userIdController.text.trim();
    final String displayName = _displayNameController.text.trim();
    final String email = _emailController.text.trim();
    final String password = _passwordController.text;
    if (!RegExp(r'^[A-Za-z0-9_.-]{3,40}$').hasMatch(username)) {
      setState(
        () => _error = 'User ID must be 3–40 characters using letters, numbers, dot, dash or underscore.',
      );
      return false;
    }
    if (displayName.length < 2) {
      setState(
        () => _error = 'Player name must contain at least 2 characters.',
      );
      return false;
    }
    if (!email.contains('@') || !email.contains('.')) {
      setState(() => _error = 'Enter a valid email address.');
      return false;
    }
    if (password.length < 8 || password.length > 72) {
      setState(() => _error = 'Password must contain 8–72 characters.');
      return false;
    }
    return true;
  }

  void _applyVerificationTiming(Map<String, dynamic> data) {
    _verificationExpiresAt = DateTime.tryParse(
      data['expiresAt'] as String? ?? '',
    )?.toLocal();
    _resendAvailableAt = DateTime.now().add(const Duration(seconds: 60));
    _verificationTimer?.cancel();
    _verificationTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  bool get _canResendVerification {
    final DateTime? availableAt = _resendAvailableAt;
    return availableAt == null || !DateTime.now().isBefore(availableAt);
  }

  String get _verificationStatusText {
    final DateTime now = DateTime.now();
    final DateTime? resendAt = _resendAvailableAt;
    if (resendAt != null && now.isBefore(resendAt)) {
      return 'Resend available in ${resendAt.difference(now).inSeconds + 1}s';
    }
    final DateTime? expiresAt = _verificationExpiresAt;
    if (expiresAt == null) return 'Code expires in 10 minutes.';
    final Duration remaining = expiresAt.difference(now);
    if (remaining.isNegative) return 'Code expired. Request a new code.';
    final int minutes = remaining.inMinutes;
    final int seconds = remaining.inSeconds.remainder(60);
    return 'Code expires in $minutes:${seconds.toString().padLeft(2, '0')}';
  }

  Future<void> _resendVerificationCode() async {
    setState(() {
      _loading = true;
      _error = null;
      _message = null;
    });
    try {
      final Map<String, dynamic> data = await _authApi.post(
        'resend-verification',
        <String, String>{'email': _emailController.text.trim()},
      );
      if (!mounted) return;
      setState(() {
        _verificationCodeController.clear();
        _message = data['message'] as String? ?? 'A new code was sent.';
        _applyVerificationTiming(data);
      });
    } on AuthApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _forgotPassword() async {
    final String email = _emailController.text.trim();
    if (email.isEmpty || !email.contains('@')) {
      setState(
        () => _error =
            'Enter your registered email first, then tap Forgot password.',
      );
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
      _message = null;
    });
    try {
      await _authApi.post('password/forgot', <String, String>{'email': email});
      if (!mounted) return;
      setState(
        () => _message = 'If that account exists, a reset code has been sent.',
      );
      await _showPasswordResetDialog(email);
    } on AuthApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _loginGuestWithEmail() async {
    final TextEditingController identityController = TextEditingController();
    final TextEditingController passwordController = TextEditingController();
    String? dialogError;
    bool submitting = false;
    final Map<String, dynamic>? data = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (BuildContext dialogContext) => StatefulBuilder(
        builder: (BuildContext context, StateSetter setDialogState) =>
            AlertDialog(
              scrollable: true,
              title: const UiText('Login with email'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  const UiText(
                    'Sign in to your existing ChessVerseAI account. Your guest profile remains safe on this device.',
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: identityController,
                    keyboardType: TextInputType.emailAddress,
                    decoration: InputDecoration(
                      labelText: uiText(context, 'User ID or email'),
                      prefixIcon: Icon(Icons.mail_outline_rounded),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: passwordController,
                    obscureText: true,
                    decoration: InputDecoration(
                      labelText: uiText(context, 'Password'),
                      prefixIcon: Icon(Icons.lock_outline_rounded),
                    ),
                  ),
                  if (dialogError != null) ...<Widget>[
                    const SizedBox(height: 12),
                    Text(
                      dialogError!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ],
              ),
              actions: <Widget>[
                TextButton(
                  onPressed: submitting
                      ? null
                      : () => Navigator.of(dialogContext).pop(),
                  child: const UiActionText('Cancel'),
                ),
                FilledButton(
                  onPressed: submitting
                      ? null
                      : () async {
                          final String identity = identityController.text
                              .trim();
                          if (identity.isEmpty ||
                              passwordController.text.isEmpty) {
                            setDialogState(() {
                              dialogError =
                                  'Enter your user ID/email and password.';
                            });
                            return;
                          }
                          setDialogState(() {
                            submitting = true;
                            dialogError = null;
                          });
                          try {
                            final Map<String, dynamic> response = await _authApi
                                .post('login', <String, String>{
                                  'identity': identity,
                                  'password': passwordController.text,
                                });
                            if (dialogContext.mounted) {
                              Navigator.of(dialogContext).pop(response);
                            }
                          } on AuthApiException catch (error) {
                            if (dialogContext.mounted) {
                              setDialogState(() {
                                submitting = false;
                                dialogError = error.message;
                              });
                            }
                          }
                        },
                  child: submitting
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const UiText('Login'),
                ),
              ],
            ),
      ),
    );
    identityController.dispose();
    passwordController.dispose();
    if (data != null && mounted) await _completeAuthentication(data);
  }

  Future<void> _showPasswordResetDialog(String email) async {
    final TextEditingController codeController = TextEditingController();
    final TextEditingController newPasswordController = TextEditingController();
    String? dialogError;
    bool submitting = false;

    final bool? passwordUpdated = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext dialogContext) => StatefulBuilder(
        builder: (BuildContext context, StateSetter setDialogState) =>
            AlertDialog(
              scrollable: true,
              insetPadding: const EdgeInsets.symmetric(
                horizontal: 20,
                vertical: 24,
              ),
              actionsPadding: const EdgeInsets.fromLTRB(20, 8, 20, 18),
              title: const UiText('Reset password'),
              content: SizedBox(
                width: 420,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    UiText(
                      'Enter the 6-digit reset code sent to {0}.',
                      values: [email],
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: codeController,
                      keyboardType: TextInputType.number,
                      maxLength: 6,
                      decoration: InputDecoration(
                        labelText: uiText(context, 'Reset code'),
                        prefixIcon: Icon(Icons.pin_outlined),
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: newPasswordController,
                      obscureText: true,
                      decoration: InputDecoration(
                        labelText: uiText(context, 'New password'),
                        helperText: uiText(
                          context,
                          'Use at least 8 characters.',
                        ),
                        prefixIcon: Icon(Icons.lock_reset_rounded),
                      ),
                    ),
                    if (dialogError != null) ...<Widget>[
                      const SizedBox(height: 12),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.errorContainer
                              .withValues(alpha: .5),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                        child: Text(
                          dialogError!,
                          softWrap: true,
                          style: TextStyle(
                            color: Theme.of(context)
                                .colorScheme
                                .onErrorContainer,
                            fontWeight: FontWeight.w700,
                            height: 1.3,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              actions: <Widget>[
                TextButton(
                  onPressed: submitting
                      ? null
                      : () => Navigator.of(dialogContext).pop(false),
                  child: const UiActionText('Cancel'),
                ),
                FilledButton(
                  onPressed: submitting
                      ? null
                      : () async {
                          FocusManager.instance.primaryFocus?.unfocus();
                          final String code = codeController.text.trim();
                          final String newPassword = newPasswordController.text;
                          if (!RegExp(r'^\d{6}$').hasMatch(code)) {
                            setDialogState(
                              () => dialogError =
                                  'Enter the complete 6-digit code.',
                            );
                            return;
                          }
                          if (newPassword.length < 8) {
                            setDialogState(
                              () => dialogError = 'New password must contain at least 8 characters.',
                            );
                            return;
                          }
                          setDialogState(() {
                            submitting = true;
                            dialogError = null;
                          });
                          try {
                            await _authApi.post(
                              'password/reset',
                              <String, String>{
                                'email': email,
                                'code': code,
                                'newPassword': newPassword,
                              },
                            );
                            if (dialogContext.mounted) {
                              Navigator.of(dialogContext).pop(true);
                            }
                          } on AuthApiException catch (error) {
                            if (dialogContext.mounted) {
                              setDialogState(() {
                                submitting = false;
                                dialogError = error.message;
                              });
                            }
                          }
                        },
                  child: submitting
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const UiText('Update password'),
                ),
              ],
            ),
      ),
    );

    codeController.dispose();
    newPasswordController.dispose();
    if (passwordUpdated == true && mounted) {
      _passwordController.clear();
      setState(() {
        _message = 'Password updated. Sign in with your new password.';
        _error = null;
      });
    }
  }
}

class _ModeButton extends StatelessWidget {
  const _ModeButton({
    required this.selected,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final bool selected;
  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(26),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        width: double.infinity,
        height: double.infinity,
        margin: const EdgeInsets.all(3),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected
              ? const Color(0xFF0A393E).withValues(alpha: 0.82)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(26),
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
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Icon(
              icon,
              color: selected ? const Color(0xFF5EEAD4) : Colors.white,
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.fade,
                softWrap: false,
                style: TextStyle(
                  color: selected ? const Color(0xFF5EEAD4) : Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DividerLabel extends StatelessWidget {
  const _DividerLabel(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        const Expanded(child: Divider(color: Color(0xFF34445C))),
        Flexible(
          flex: 4,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Color(0xFF9EACC2)),
            ),
          ),
        ),
        const Expanded(child: Divider(color: Color(0xFF34445C))),
      ],
    );
  }
}

class _SocialButton extends StatelessWidget {
  const _SocialButton({
    required this.label,
    required this.child,
    required this.onPressed,
  });

  final String label;
  final Widget child;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final bool compact = MediaQuery.sizeOf(context).width < 430;
    return OutlinedButton(
      style: OutlinedButton.styleFrom(
        foregroundColor: Colors.white,
        side: const BorderSide(color: Color(0xFF34445C)),
        padding: EdgeInsets.symmetric(
          vertical: 11,
          horizontal: compact ? 4 : 8,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      onPressed: onPressed,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          child,
          SizedBox(width: compact ? 4 : 8),
          Flexible(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: compact ? 11.5 : 14,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SecurityNote extends StatelessWidget {
  const _SecurityNote();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xA80A1A30),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: const Color(0xFF132A44)),
      ),
      child: const Row(
        children: <Widget>[
          Icon(Icons.shield_outlined, color: Color(0xFF5EEAD4), size: 34),
          SizedBox(width: 14),
          Expanded(
            child: UiText(
              'Guest players receive a secure temporary identity.\nLink Google or email later for account recovery.',
              style: TextStyle(color: Color(0xFFB1BED1), height: 1.45),
            ),
          ),
        ],
      ),
    );
  }
}

class _CheckerPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    const int columns = 8;
    const int rows = 2;
    final double cellWidth = size.width / columns;
    final double cellHeight = size.height / rows;
    for (int row = 0; row < rows; row++) {
      for (int column = 0; column < columns; column++) {
        final bool dark = (row + column).isEven;
        canvas.drawRect(
          Rect.fromLTWH(
            column * cellWidth,
            row * cellHeight,
            cellWidth,
            cellHeight,
          ),
          Paint()
            ..color = dark ? const Color(0x19182D45) : const Color(0x10091728),
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _WelcomeTrustItem extends StatelessWidget {
  const _WelcomeTrustItem(this.icon, this.label);

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: <Widget>[
      Icon(icon, size: 16, color: const Color(0xFF58E3D0)),
      const SizedBox(width: 6),
      Text(
        label,
        style: const TextStyle(
          color: Color(0xFFAAB9C8),
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    ],
  );
}

class _AuthField extends StatefulWidget {
  const _AuthField({
    required this.controller,
    required this.label,
    required this.icon,
    this.keyboardType,
    this.obscureText = false,
    this.onSubmitted,
    this.maxLength,
  });

  final TextEditingController controller;
  final String label;
  final IconData icon;
  final TextInputType? keyboardType;
  final bool obscureText;
  final ValueChanged<String>? onSubmitted;
  final int? maxLength;

  @override
  State<_AuthField> createState() => _AuthFieldState();
}

class _AuthFieldState extends State<_AuthField> {
  late bool _obscured = widget.obscureText;

  @override
  void didUpdateWidget(covariant _AuthField oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Login and register render different fields in the same list positions.
    // Do not let a reused password-field State keep a normal text field masked.
    if (oldWidget.obscureText != widget.obscureText) {
      _obscured = widget.obscureText;
    }
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: widget.controller,
      keyboardType: widget.keyboardType,
      obscureText: _obscured,
      onSubmitted: widget.onSubmitted,
      maxLength: widget.maxLength,
      style: const TextStyle(color: AppColors.textPrimary),
      decoration: InputDecoration(
        hintText: widget.label,
        hintStyle: const TextStyle(color: Color(0xFF8493AA)),
        prefixIcon: Icon(widget.icon, color: const Color(0xFFB7C3D4)),
        suffixIcon: widget.obscureText
            ? IconButton(
                onPressed: () => setState(() => _obscured = !_obscured),
                icon: Icon(
                  _obscured
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                  color: const Color(0xFFB7C3D4),
                ),
              )
            : null,
        filled: true,
        fillColor: const Color(0xA8071528),
        contentPadding: const EdgeInsets.symmetric(
          vertical: 14,
          horizontal: 16,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(13),
          borderSide: const BorderSide(color: Color(0xFF34445C)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(13),
          borderSide: const BorderSide(color: Color(0xFF5EEAD4)),
        ),
      ),
    );
  }
}

enum _SocialSignInProvider { facebook, google }

class _SocialSignInOverlay extends StatelessWidget {
  const _SocialSignInOverlay({required this.provider});

  final _SocialSignInProvider provider;

  @override
  Widget build(BuildContext context) {
    final bool isGoogle = provider == _SocialSignInProvider.google;
    final String providerName = isGoogle ? 'Google' : 'Facebook';
    return ColoredBox(
      color: const Color(0xFF020914),
      child: SafeArea(
        child: Center(
          child: Semantics(
            liveRegion: true,
            label: 'Signing in with $providerName',
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    color: isGoogle ? Colors.white : const Color(0xFF1877F2),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    isGoogle
                        ? Icons.g_mobiledata_rounded
                        : Icons.facebook_rounded,
                    size: 50,
                    color: isGoogle ? const Color(0xFF4285F4) : Colors.white,
                  ),
                ),
                const SizedBox(height: 28),
                const SizedBox(
                  width: 34,
                  height: 34,
                  child: CircularProgressIndicator(
                    strokeWidth: 3,
                    color: Color(0xFF5EEAD4),
                  ),
                ),
                const SizedBox(height: 20),
                UiText(
                  'Signing you in…',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 32),
                  child: UiText(
                    'Securely verifying your {0} account.',
                    values: [providerName],
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: AppColors.textSecondary),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({required this.message, required this.isError});

  final String message;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final Color color = isError ? AppColors.danger : AppColors.success;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        border: Border.all(color: color.withValues(alpha: 0.65)),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Icon(
              isError
                  ? Icons.error_outline_rounded
                  : Icons.check_circle_outline_rounded,
              color: color,
            ),
            const SizedBox(width: 10),
            Expanded(child: Text(message)),
          ],
        ),
      ),
    );
  }
}
