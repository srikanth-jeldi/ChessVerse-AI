part of '../main.dart';

// Keep the filtered table texture independent of move and coach repaints.
class _GameBackdrop extends StatelessWidget {
  const _GameBackdrop({required this.decoration, required this.child});

  final BoxDecoration decoration;
  final Widget child;

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.passthrough,
    clipBehavior: Clip.none,
    children: [
      Positioned.fill(
        child: RepaintBoundary(child: DecoratedBox(decoration: decoration)),
      ),
      child,
    ],
  );
}

/// A persistent terminal state, separate from temporary move feedback.
class DrawResultBanner extends StatelessWidget {
  const DrawResultBanner({
    super.key,
    required this.reason,
    required this.onViewResult,
  });

  final String reason;
  final VoidCallback onViewResult;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Material(
      color: const Color(0xFF102B3E),
      shape: RoundedRectangleBorder(
        side: const BorderSide(color: Color(0xFFFFD166)),
        borderRadius: BorderRadius.circular(12),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onViewResult,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: <Widget>[
              const Icon(Icons.handshake_outlined, color: Color(0xFFFFD166)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Wrap(
                      spacing: 12,
                      children: const <Widget>[
                        UiText(
                          'Draw',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          '½ – ½',
                          style: TextStyle(
                            color: Color(0xFFFFD166),
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                    if (reason.isNotEmpty)
                      UiText(
                        reason,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                          height: 1.4,
                        ),
                      ),
                    const UiText(
                      'View result',
                      style: TextStyle(color: Color(0xFFFFD166), fontSize: 14),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: Colors.white),
            ],
          ),
        ),
      ),
    ),
  );
}

class MoveHistorySheet extends StatelessWidget {
  const MoveHistorySheet({required this.moves, super.key});

  final List<String> moves;

  @override
  Widget build(BuildContext context) {
    final List<String> chronological = moves.reversed.toList(growable: false);
    return DraggableScrollableSheet(
      initialChildSize: 0.78,
      minChildSize: 0.45,
      maxChildSize: 0.94,
      builder: (BuildContext context, ScrollController controller) {
        return DecoratedBox(
          decoration: const BoxDecoration(
            color: Color(0xFF17231F),
            borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: UiText(
                        'Move History',
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
                const Divider(),
                Expanded(
                  child: chronological.isEmpty
                      ? const EmptyMoveState()
                      : ListView.separated(
                          controller: controller,
                          itemCount: chronological.length,
                          separatorBuilder: (_, _) => const Divider(height: 1),
                          itemBuilder: (BuildContext context, int index) {
                            final bool whiteMove = index.isEven;
                            return ListTile(
                              leading: CircleAvatar(
                                backgroundColor: whiteMove
                                    ? const Color(0xFFE9D5B7)
                                    : const Color(0xFF242128),
                                foregroundColor: whiteMove
                                    ? Colors.black
                                    : Colors.white,
                                child: Text('${index + 1}'),
                              ),
                              title: Row(
                                children: <Widget>[
                                  Expanded(child: Text(chronological[index])),
                                  MoveQualityBadge(move: chronological[index]),
                                ],
                              ),
                              subtitle: Text(
                                moveCoachNoteForMove(
                                  chronological[index],
                                  whiteMove,
                                ),
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class MoveQualityBadge extends StatelessWidget {
  const MoveQualityBadge({required this.move, super.key});

  final String move;

  @override
  Widget build(BuildContext context) {
    final String label = moveCoachLabelForMove(move);
    final Color color = moveCoachColorForLabel(label);
    return Container(
      margin: const EdgeInsets.only(left: 8),
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.7)),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

String moveCoachLabelForMove(String move) {
  final String clean = move.replaceAll(' e.p.', '').trim().toLowerCase();
  if (clean.contains('o-o') || clean.contains('+') || clean.contains('check')) {
    return 'Superb';
  }
  if (clean.contains('x')) {
    return 'Good';
  }
  if (clean.length >= 4 &&
      <String>{
        'd4',
        'd5',
        'e4',
        'e5',
      }.contains(clean.substring(clean.length - 2))) {
    return 'Good';
  }
  return 'Average';
}

Color moveCoachColorForLabel(String label) {
  return switch (label) {
    'Superb' => const Color(0xFF63D2B8),
    'Good' => const Color(0xFFD6A84F),
    _ => const Color(0xFFAAA69E),
  };
}

String moveCoachNoteForMove(String move, bool whiteMove) {
  final String side = whiteMove ? 'White' : 'Black';
  final String clean = move.replaceAll(' e.p.', '').trim();
  if (clean.contains('O-O')) {
    return '$side superb step: king safety improved. Best follow-up is central pressure.';
  }
  if (clean.contains('+') || clean.toLowerCase().contains('check')) {
    return '$side superb step: check creates tempo. Calculate every king reply.';
  }
  if (clean.contains('x')) {
    return '$side good step: capture found. Before moving, compare checks and stronger captures.';
  }
  if (clean.length >= 4 &&
      <String>{
        'd4',
        'd5',
        'e4',
        'e5',
      }.contains(clean.substring(clean.length - 2))) {
    return '$side good step: central square controlled. Next develop with tempo.';
  }
  return '$side average step: playable. Best habit: check checks, captures, then threats.';
}

class BoardThemeChoice extends StatelessWidget {
  const BoardThemeChoice({
    required this.palette,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final BoardPalette palette;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: '${palette.label} board',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(7),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          width: 104,
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 8),
          decoration: BoxDecoration(
            color: selected
                ? palette.accent.withValues(alpha: 0.16)
                : const Color(0xFF202329),
            borderRadius: BorderRadius.circular(7),
            border: Border.all(
              color: selected ? palette.accent : const Color(0xFF45474C),
              width: selected ? 2 : 1,
            ),
          ),
          child: Row(
            children: <Widget>[
              ClipRRect(
                borderRadius: BorderRadius.circular(3),
                child: SizedBox(
                  width: 25,
                  height: 25,
                  child: Row(
                    children: <Widget>[
                      Expanded(child: ColoredBox(color: palette.light)),
                      Expanded(child: ColoredBox(color: palette.dark)),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  palette.label,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class EmptyMoveState extends StatelessWidget {
  const EmptyMoveState({super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: const Color(0xFF242128),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: const Color(0xFF3B352D)),
        ),
        child: const Padding(
          padding: EdgeInsets.all(16),
          child: UiText(
            'Select a coin, then choose its target square.',
            textAlign: TextAlign.center,
          ),
        ),
      ),
    );
  }
}

class SessionLoadingOverlay extends StatelessWidget {
  const SessionLoadingOverlay({super.key});

  @override
  Widget build(BuildContext context) {
    return const ColoredBox(
      color: Color(0xFF07120F),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            ChessVerseMark(size: 76),
            SizedBox(height: 20),
            CircularProgressIndicator(color: Color(0xFFD6A84F)),
            SizedBox(height: 14),
            UiText('Restoring your secure session...'),
          ],
        ),
      ),
    );
  }
}

class AuthOverlay extends StatelessWidget {
  const AuthOverlay({
    required this.registerMode,
    required this.awaitingCode,
    required this.message,
    required this.hasError,
    required this.onModeChanged,
    required this.onUsernameChanged,
    required this.onDisplayNameChanged,
    required this.onIdentityChanged,
    required this.onPasswordChanged,
    required this.onCodeChanged,
    required this.onSubmit,
    required this.onContinueDefault,
    required this.onFacebookLogin,
    required this.onForgotPassword,
    required this.onResendCode,
    required this.onBackFromCode,
    required this.loading,
    super.key,
  });

  final bool registerMode;
  final bool awaitingCode;
  final String message;
  final bool hasError;
  final ValueChanged<bool> onModeChanged;
  final ValueChanged<String> onUsernameChanged;
  final ValueChanged<String> onDisplayNameChanged;
  final ValueChanged<String> onIdentityChanged;
  final ValueChanged<String> onPasswordChanged;
  final ValueChanged<String> onCodeChanged;
  final VoidCallback onSubmit;
  final VoidCallback onContinueDefault;
  final VoidCallback? onFacebookLogin;
  final VoidCallback onForgotPassword;
  final VoidCallback onResendCode;
  final VoidCallback onBackFromCode;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xFF07120F).withValues(alpha: 0.97),
      ),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(8, 12, 8, 16),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: const Color(0xFF15161B).withValues(alpha: 0.96),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFD6A84F)),
                  boxShadow: <BoxShadow>[
                    BoxShadow(
                      color: const Color(0xFFD6A84F).withValues(alpha: 0.18),
                      blurRadius: 38,
                      spreadRadius: 4,
                    ),
                  ],
                ),
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          const ChessVerseMark(size: 34),
                          const SizedBox(width: 8),
                          UiText(
                            'CHESSVERSEAI',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      UiText(
                        registerMode
                            ? 'Create ChessVerseAI ID'
                            : 'Welcome back',
                        style: Theme.of(context).textTheme.headlineMedium,
                      ),
                      const SizedBox(height: 8),
                      if (!hasError && message.trim().isNotEmpty)
                        Text(
                          message,
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      const SizedBox(height: 16),
                      if (!awaitingCode)
                        SegmentedButton<bool>(
                          segments: const <ButtonSegment<bool>>[
                            ButtonSegment<bool>(
                              value: true,
                              label: UiText('Register'),
                            ),
                            ButtonSegment<bool>(
                              value: false,
                              label: UiText('Login'),
                            ),
                          ],
                          selected: <bool>{registerMode},
                          onSelectionChanged: (Set<bool> selected) {
                            onModeChanged(selected.first);
                          },
                        ),
                      if (!awaitingCode) const SizedBox(height: 14),
                      if (!awaitingCode) ...<Widget>[
                        if (registerMode) ...<Widget>[
                          TextField(
                            onChanged: onUsernameChanged,
                            textInputAction: TextInputAction.next,
                            decoration: InputDecoration(
                              labelText: uiText(context, 'User ID'),
                              prefixIcon: Icon(Icons.alternate_email_rounded),
                              border: OutlineInputBorder(),
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            onChanged: onDisplayNameChanged,
                            textInputAction: TextInputAction.next,
                            decoration: InputDecoration(
                              labelText: uiText(context, 'Player name'),
                              prefixIcon: Icon(Icons.person_outline_rounded),
                              border: OutlineInputBorder(),
                            ),
                          ),
                          const SizedBox(height: 12),
                        ],
                        TextField(
                          onChanged: onIdentityChanged,
                          textInputAction: TextInputAction.next,
                          keyboardType: registerMode
                              ? TextInputType.emailAddress
                              : TextInputType.text,
                          decoration: InputDecoration(
                            labelText: registerMode
                                ? 'Email'
                                : 'User ID or email',
                            prefixIcon: const Icon(Icons.mail_outline_rounded),
                            border: const OutlineInputBorder(),
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          onChanged: onPasswordChanged,
                          obscureText: true,
                          onSubmitted: (_) => onSubmit(),
                          decoration: InputDecoration(
                            labelText: registerMode
                                ? 'Create password'
                                : 'Password',
                            prefixIcon: const Icon(Icons.lock_outline_rounded),
                            helperText: registerMode
                                ? 'At least 8 characters'
                                : null,
                            border: const OutlineInputBorder(),
                          ),
                        ),
                        if (!registerMode)
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton(
                              onPressed: loading ? null : onForgotPassword,
                              child: const UiActionText('Forgot password?'),
                            ),
                          ),
                      ],
                      if (awaitingCode) ...<Widget>[
                        const SizedBox(height: 18),
                        Center(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: const Color(0xFFD6A84F)
                                  .withValues(alpha: 0.12),
                              shape: BoxShape.circle,
                            ),
                            child: const Padding(
                              padding: EdgeInsets.all(14),
                              child: Icon(
                                Icons.mark_email_read_outlined,
                                color: Color(0xFFD6A84F),
                                size: 34,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        TextField(
                          onChanged: onCodeChanged,
                          keyboardType: TextInputType.number,
                          maxLength: 6,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0,
                          ),
                          onSubmitted: (_) => onSubmit(),
                          decoration: InputDecoration(
                            labelText: uiText(
                              context,
                              'Six-digit verification code',
                            ),
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ],
                      if (hasError) ...<Widget>[
                        const SizedBox(height: 14),
                        DecoratedBox(
                          decoration: BoxDecoration(
                            color: const Color(0xFFEF5350)
                                .withValues(alpha: 0.12),
                            border: Border.all(
                              color: const Color(0xFFEF5350)
                                  .withValues(alpha: 0.65),
                            ),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                const Icon(
                                  Icons.error_outline_rounded,
                                  color: Color(0xFFFF7774),
                                  size: 20,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    message,
                                    style: const TextStyle(
                                      color: Color(0xFFFFB4B2),
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 16),
                      FilledButton.icon(
                        onPressed: loading ? null : onSubmit,
                        icon: loading
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : Icon(
                                awaitingCode
                                    ? Icons.verified_rounded
                                    : Icons.login_rounded,
                              ),
                        label: UiActionText(
                          awaitingCode
                              ? 'Verify and Continue'
                              : registerMode
                              ? 'Send Code'
                              : 'Login',
                        ),
                      ),
                      if (!awaitingCode) ...<Widget>[
                        const SizedBox(height: 10),
                        OutlinedButton.icon(
                          onPressed: loading ? null : onContinueDefault,
                          icon: const Icon(Icons.person_pin_circle_outlined),
                          label: const UiActionText('Continue as Guest Player'),
                        ),
                        if (onFacebookLogin != null) ...<Widget>[
                          const SizedBox(height: 10),
                          OutlinedButton.icon(
                            onPressed: loading ? null : onFacebookLogin,
                            icon: const Icon(Icons.facebook_rounded),
                            label: const UiActionText(
                              'Facebook Login',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ],
                      if (awaitingCode)
                        Wrap(
                          alignment: WrapAlignment.center,
                          spacing: 8,
                          children: <Widget>[
                            TextButton.icon(
                              onPressed: loading ? null : onResendCode,
                              icon: const Icon(Icons.refresh_rounded),
                              label: const UiActionText('Resend code'),
                            ),
                            TextButton.icon(
                              onPressed: loading ? null : onBackFromCode,
                              icon: const Icon(Icons.arrow_back_rounded),
                              label: const UiActionText('Change details'),
                            ),
                          ],
                        ),
                      if (!awaitingCode) ...<Widget>[
                        const SizedBox(height: 14),
                        const UiText(
                          'Use a verified ChessVerseAI account to save games, ratings and coach history. Guest Player is local-only for quick testing.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Color(0xFFAAA69E),
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TurnBanner extends StatelessWidget {
  const _TurnBanner({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Align(
        alignment: const Alignment(0, -0.72),
        child: Semantics(
          liveRegion: true,
          label: label,
          child: TweenAnimationBuilder<double>(
            key: const ValueKey<String>('prominent-turn-banner'),
            tween: Tween<double>(begin: 0, end: 1),
            duration: const Duration(milliseconds: 520),
            curve: Curves.easeOutCubic,
            builder: (BuildContext context, double value, Widget? child) {
              return Opacity(
                opacity: value.clamp(0.0, 1.0),
                child: Transform.translate(
                  offset: Offset(0, 18 * (1 - value)),
                  child: child,
                ),
              );
            },
            child: RepaintBoundary(child: Text(
              label,
              style: TextStyle(
                color: Color(0xFF4DA8FF),
                fontSize: 22,
                fontWeight: FontWeight.w900,
                letterSpacing: 2.2,
                shadows: <Shadow>[
                  Shadow(color: Colors.black, blurRadius: 12),
                  Shadow(color: Color(0xFF0756A6), blurRadius: 24),
                ],
              ),
            )),
          ),
        ),
      ),
    );
  }
}

class OnlineReconnectCountdown extends StatelessWidget {
  const OnlineReconnectCountdown({
    required this.secondsRemaining,
    this.checkInSecondsRemaining,
    super.key,
  });

  final int secondsRemaining;
  final int? checkInSecondsRemaining;

  @override
  Widget build(BuildContext context) {
    final bool finalising = secondsRemaining <= 0;
    final int? checkIn = checkInSecondsRemaining;
    final int displaySeconds =
        (checkIn != null && checkIn > 0 && !finalising
                ? checkIn
                : secondsRemaining)
            .clamp(0, 300);
    final String label = finalising
        ? 'FINALISING RESULT'
        : checkIn == 0
        ? 'GRACE PERIOD'
        : 'WAITING FOR OPPONENT';
    final String countdown =
        '${(displaySeconds ~/ 60).toString().padLeft(2, '0')}:${(displaySeconds % 60).toString().padLeft(2, '0')}';
    return IgnorePointer(
      child: Center(
        child: Semantics(
          liveRegion: true,
          label: '${uiText(context, label)} $countdown',
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: const Color(0xF20A1D2C),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: const Color(0xFFE7B84B), width: 1.4),
              boxShadow: const <BoxShadow>[
                BoxShadow(color: Color(0x77000000), blurRadius: 24),
              ],
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.4,
                      color: Color(0xFF63D2B8),
                    ),
                  ),
                  const SizedBox(width: 11),
                  Flexible(
                    child: UiText(
                      label,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                        letterSpacing: .7,
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Text(
                    countdown,
                    style: const TextStyle(
                      color: Color(0xFFE7B84B),
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                      fontFeatures: <ui.FontFeature>[
                        ui.FontFeature.tabularFigures(),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class OnlineVictoryCelebration extends StatefulWidget {
  const OnlineVictoryCelebration({
    required this.winnerAtTop,
    required this.title,
    this.showTitle = true,
    this.titleAlignment = Alignment.center,
    super.key,
  });

  final bool winnerAtTop;
  final String title;
  final bool showTitle;
  final Alignment titleAlignment;

  @override
  State<OnlineVictoryCelebration> createState() =>
      _OnlineVictoryCelebrationState();
}

class _OnlineVictoryCelebrationState extends State<OnlineVictoryCelebration>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: AnimatedBuilder(
      animation: _controller,
      child: widget.showTitle
          ? TweenAnimationBuilder<double>(
              key: ValueKey<String>('victory-title-${widget.title}'),
              tween: Tween<double>(begin: .35, end: 1),
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 950),
              curve: Curves.elasticOut,
              builder: (BuildContext context, double scale, Widget? child) =>
                  Transform.scale(scale: scale, child: child),
              child: Align(
                alignment: widget.titleAlignment,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: <Color>[Color(0xFFE5A92F), Color(0xFFFFE18A)],
                    ),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: Colors.white, width: 1.5),
                    boxShadow: const <BoxShadow>[
                      BoxShadow(color: Color(0xAAE5A92F), blurRadius: 30),
                    ],
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 28,
                      vertical: 12,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        const Icon(
                          Icons.emoji_events_rounded,
                          color: Color(0xFF07131E),
                        ),
                        const SizedBox(width: 9),
                        Flexible(
                          child: Text(
                            widget.title.toUpperCase(),
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Color(0xFF07131E),
                              fontSize: 20,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 1.1,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            )
          : null,
      builder: (BuildContext context, Widget? child) => Stack(
        children: <Widget>[
          if (!MediaQuery.disableAnimationsOf(context))
            Positioned.fill(
              child: CustomPaint(
                painter: _VictoryFireworksPainter(
                  progress: _controller.value,
                  winnerAtTop: widget.winnerAtTop,
                ),
              ),
            ),
          ?child,
        ],
      ),
    ),
  );
}

class _VictoryFireworksPainter extends CustomPainter {
  const _VictoryFireworksPainter({
    required this.progress,
    required this.winnerAtTop,
  });

  final double progress;
  final bool winnerAtTop;

  static const List<Color> _colors = <Color>[
    Color(0xFFFFC857),
    Color(0xFF63D2B8),
    Color(0xFFFF6B6B),
    Color(0xFF6EA8FF),
    Color(0xFFC77DFF),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final double bandCenter = winnerAtTop
        ? size.height * .24
        : size.height * .76;
    final double scale = math.min(1.35, size.shortestSide / 390);
    final Paint glow = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5);
    final Paint core = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    final Paint spark = Paint()..style = PaintingStyle.fill;
    for (int burst = 0; burst < 5; burst++) {
      final double phase = (progress + burst * .21) % 1;
      final Offset center = Offset(
        size.width * (.12 + burst * .19),
        bandCenter + math.sin(burst * 1.73) * size.height * .095,
      );

      // A short rising fuse makes each burst read like a firework instead of
      // floating confetti. It disappears as soon as the shell explodes.
      if (phase < .18) {
        final double rise = phase / .18;
        final Offset rocket = Offset(
          center.dx,
          center.dy + (68 * (1 - rise) * scale),
        );
        final Color rocketColor = _colors[burst % _colors.length];
        glow
          ..color = rocketColor.withValues(alpha: .42)
          ..strokeWidth = 4 * scale;
        core
          ..color = Colors.white.withValues(alpha: .9)
          ..strokeWidth = 1.4 * scale;
        canvas.drawLine(rocket, rocket + Offset(0, 15 * scale), glow);
        canvas.drawLine(rocket, rocket + Offset(0, 11 * scale), core);
        continue;
      }

      final double explosion = ((phase - .18) / .82).clamp(0.0, 1.0);
      final double opacity = math.pow(1 - explosion, .72).toDouble();
      final double radius = (16 + 96 * explosion) * scale;
      for (int ray = 0; ray < 18; ray++) {
        final double angle =
            (math.pi * 2 * ray / 18) + burst * .31 + math.sin(ray * 2.1) * .04;
        final double rayLength = radius * (.82 + (ray % 4) * .055);
        final double gravity = 22 * explosion * explosion * scale;
        final Offset direction = Offset(math.cos(angle), math.sin(angle));
        final Offset tip = center + direction * rayLength + Offset(0, gravity);
        final Offset tail =
            center +
            direction * math.max(5, rayLength - (16 + 24 * explosion) * scale) +
            Offset(0, gravity * .72);
        final Color color = _colors[(burst * 2 + ray) % _colors.length];
        glow
          ..color = color.withValues(alpha: opacity * .52)
          ..strokeWidth = 4.2 * scale;
        core
          ..color = Color.lerp(
            color,
            Colors.white,
            .42,
          )!.withValues(alpha: opacity)
          ..strokeWidth = (1.15 + opacity) * scale;
        canvas.drawLine(tail, tip, glow);
        canvas.drawLine(tail, tip, core);

        spark.color = Colors.white.withValues(alpha: opacity * .92);
        canvas.drawCircle(tip, (1.1 + opacity) * scale, spark);
        if (ray.isEven) {
          final Offset ember =
              tip - direction * (8 * scale) + Offset(0, 8 * explosion * scale);
          spark.color = color.withValues(alpha: opacity * .75);
          canvas.drawCircle(ember, 1.25 * scale, spark);
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _VictoryFireworksPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.winnerAtTop != winnerAtTop;
}

class GameResultOverlay extends StatelessWidget {
  const GameResultOverlay({
    required this.title,
    required this.detail,
    required this.scoreLabel,
    this.showScore = true,
    this.dailyRewardSummary,
    this.showCelebration = true,
    this.languageCode = 'en',
    required this.accuracy,
    required this.turningPoint,
    this.entryCoins,
    this.rewardPoolCoins,
    this.coinsEarned,
    required this.onNewGame,
    this.newGameLabel,
    this.onRematch,
    required this.onDismiss,
    this.onReview,
    this.onShare,
    this.onExport,
    super.key,
  });

  final Widget? dailyRewardSummary;
  final String title;
  final String detail;
  final String scoreLabel;
  final bool showScore;
  final bool showCelebration;
  final String languageCode;
  final int? accuracy;
  final String? turningPoint;
  final int? entryCoins;
  final int? rewardPoolCoins;
  final int? coinsEarned;
  final VoidCallback onNewGame;
  final String? newGameLabel;
  final VoidCallback? onRematch;
  final VoidCallback onDismiss;
  final VoidCallback? onReview;
  final Future<void> Function()? onShare;
  final Future<({String pgn, String fen})> Function()? onExport;

  @override
  Widget build(BuildContext context) {
    final bool draw = title.toLowerCase().contains('draw');
    final bool missed = title.toLowerCase().contains('challenge missed');
    final bool dailyComplete = title.toLowerCase().contains(
      'challenge complete',
    );
    final bool showCoinOutcome =
        (rewardPoolCoins ?? 0) > 0 && (draw || (coinsEarned ?? 0) > 0);
    final Widget resultCard = ColoredBox(
      color: Colors.black.withValues(alpha: 0.72),
      child: SafeArea(
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints viewport) {
            final bool shortLandscape =
                viewport.maxWidth > viewport.maxHeight &&
                viewport.maxHeight < 500;
            return Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: 420,
                  maxHeight: viewport.maxHeight - 12,
                ),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: const Color(0xFF17181D),
                    border: Border.all(color: const Color(0xFFD6A84F)),
                    borderRadius: BorderRadius.circular(8),
                    boxShadow: <BoxShadow>[
                      BoxShadow(
                        color: const Color(0xFFD6A84F).withValues(alpha: 0.25),
                        blurRadius: 40,
                      ),
                    ],
                  ),
                  child: SingleChildScrollView(
                    padding: EdgeInsets.all(shortLandscape ? 16 : 28),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Align(
                          alignment: AlignmentDirectional.centerEnd,
                          child: IconButton(
                            key: const ValueKey('close-game-result'),
                            tooltip: MaterialLocalizations.of(context)
                                .closeButtonTooltip,
                            onPressed: onDismiss,
                            icon: const Icon(Icons.close_rounded),
                          ),
                        ),
                        Icon(
                          draw
                              ? Icons.handshake_rounded
                              : missed
                              ? Icons.flag_outlined
                              : Icons.emoji_events_rounded,
                          color: draw
                              ? const Color(0xFFAAA69E)
                              : missed
                              ? const Color(0xFF68D2BE)
                              : const Color(0xFFD6A84F),
                          size: shortLandscape ? 38 : 56,
                        ),
                        SizedBox(height: shortLandscape ? 6 : 16),
                        Text(
                          localizeLiveCoach(
                            postGameText(
                              title == 'ChessVerseAI wins'
                                  ? 'Opponent wins'
                                  : title,
                              languageCode,
                            ),
                            languageCode,
                          ),
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.headlineMedium,
                        ),
                        SizedBox(height: shortLandscape ? 3 : 8),
                        if (showScore && !dailyComplete) ...<Widget>[
                          Text(
                            scoreLabel,
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.headlineLarge
                                ?.copyWith(
                                  color: missed
                                      ? const Color(0xFF68D2BE)
                                      : const Color(0xFFD6A84F),
                                  fontWeight: FontWeight.w900,
                                ),
                          ),
                          SizedBox(height: shortLandscape ? 3 : 8),
                        ],
                        Text(
                          localizeLiveCoach(detail, languageCode),
                          textAlign: TextAlign.center,
                        ),
                        if (showCoinOutcome) ...<Widget>[
                          SizedBox(height: shortLandscape ? 7 : 14),
                          TweenAnimationBuilder<double>(
                            tween: Tween<double>(begin: .75, end: 1),
                            duration: const Duration(milliseconds: 850),
                            curve: Curves.elasticOut,
                            builder: (
                              BuildContext context,
                              double value,
                              Widget? child,
                            ) => Transform.scale(scale: value, child: child),
                            child: Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 13,
                              ),
                              decoration: BoxDecoration(
                                color: draw
                                    ? const Color(0xFF13262A)
                                    : (coinsEarned ?? 0) > 0
                                    ? const Color(0xFF2A210D)
                                    : const Color(0xFF25171A),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: draw
                                      ? const Color(0xFF63D2B8)
                                      : (coinsEarned ?? 0) > 0
                                      ? const Color(0xFFD6A84F)
                                      : const Color(0xFFB65B67),
                                ),
                              ),
                              child: Column(
                                children: <Widget>[
                                  Icon(
                                    Icons.monetization_on_rounded,
                                    color: draw
                                        ? const Color(0xFF63D2B8)
                                        : const Color(0xFFD6A84F),
                                    size: 34,
                                  ),
                                  const SizedBox(height: 5),
                                  Text(
                                    draw
                                        ? '${entryCoins ?? 0} COINS REFUNDED'
                                        : '+${coinsEarned ?? 0} COINS WON',
                                    style: const TextStyle(
                                      color: Color(0xFFFFE2A3),
                                      fontSize: 20,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                  Text(
                                    draw
                                        ? 'Draw refund completed'
                                        : '${entryCoins ?? 0} + ${entryCoins ?? 0} = ${rewardPoolCoins ?? 0} coin pool',
                                    style: const TextStyle(
                                      color: Color(0xFFBFC8CF),
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                        ?dailyRewardSummary,
                        if (accuracy != null) ...<Widget>[
                          SizedBox(height: shortLandscape ? 5 : 10),
                          UiText(
                            'AI accuracy: {0}%',
                            values: [accuracy],
                            style: const TextStyle(
                              color: Color(0xFF57E0C3),
                              fontSize: 17,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          if (turningPoint != null)
                            UiText(
                              'Turning point: {0}',
                              values: [turningPoint],
                              textAlign: TextAlign.center,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: Color(0xFFFFC857)),
                            ),
                        ],
                        SizedBox(height: shortLandscape ? 3 : 8),
                        Text(
                          missed
                              ? gameFeedbackText('retry', languageCode)
                              : gameFeedbackText('saved', languageCode),
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Color(0xFFAAA69E)),
                        ),
                        SizedBox(height: shortLandscape ? 10 : 24),
                        Row(
                          children: <Widget>[
                            if (onReview != null) ...<Widget>[
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: onReview,
                                  icon: const Icon(Icons.analytics_outlined),
                                  label: Text(
                                    languageCode == 'en'
                                        ? 'AI Review My Game'
                                        : postGameText(
                                            'AI game review',
                                            languageCode,
                                          ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                            ],
                            Expanded(
                              flex: onReview == null ? 2 : 1,
                              child: (onRematch == null)
                                  ? FilledButton.icon(
                                      onPressed: dailyComplete
                                          ? onDismiss
                                          : onNewGame,
                                      icon: Icon(
                                        dailyComplete
                                            ? Icons.home_rounded
                                            : Icons.refresh_rounded,
                                      ),
                                      label: Text(
                                        dailyComplete
                                            ? UiCopy.text('Done')
                                            : missed
                                            ? 'Try again'
                                            : newGameLabel ??
                                                  postGameText(
                                                    'New game',
                                                    languageCode,
                                                  ),
                                      ),
                                    )
                                  : OutlinedButton.icon(
                                      onPressed: onRematch,
                                      icon: const Icon(Icons.sync_rounded),
                                      label: const UiActionText('Rematch'),
                                    ),
                            ),
                          ],
                        ),
                        if (onRematch != null) ...<Widget>[
                          const SizedBox(height: 10),
                          SizedBox(
                            width: double.infinity,
                            child: FilledButton.icon(
                              onPressed: onNewGame,
                              icon: const Icon(Icons.add_rounded),
                              label: const UiActionText('New opponent'),
                            ),
                          ),
                        ],
                        if (onShare != null) ...<Widget>[
                          const SizedBox(height: 10),
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton.icon(
                              key: const ValueKey<String>('share-game-result'),
                              onPressed: onShare,
                              icon: const Icon(Icons.ios_share_rounded),
                              label: const UiActionText('SHARE RESULT'),
                            ),
                          ),
                        ],
                        if (onExport != null) ...<Widget>[
                          const SizedBox(height: 8),
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton.icon(
                              key: const ValueKey<String>('export-game-data'),
                              onPressed: () => _showGameExport(context),
                              icon: const Icon(Icons.file_upload_outlined),
                              label: const UiActionText('EXPORT PGN / FEN'),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
    // The board celebration starts before this sheet is revealed. Replay only
    // the non-interactive sparks here so a player who is looking at the final
    // result still sees the win celebration. The result card remains readable
    // and all of its actions stay tappable because the effect ignores input.
    if (draw || missed || !showCelebration) return resultCard;
    return Stack(
      key: const ValueKey<String>('victory-result-fireworks'),
      children: <Widget>[
        resultCard,
        const Positioned.fill(
          child: OnlineVictoryCelebration(
            winnerAtTop: true,
            title: '',
            showTitle: false,
          ),
        ),
      ],
    );
  }

  Future<void> _showGameExport(BuildContext context) async {
    final _GameExportFormat? format = await showDialog<_GameExportFormat>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        title: const UiText('Export game file'),
        content: const UiText('Choose the file format you want to share.'),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const UiActionText('Cancel'),
          ),
          OutlinedButton.icon(
            key: const ValueKey<String>('export-fen-file'),
            onPressed: () =>
                Navigator.of(dialogContext).pop(_GameExportFormat.fen),
            icon: const Icon(Icons.grid_on_rounded),
            label: const UiActionText('FEN (.fen)'),
          ),
          FilledButton.icon(
            key: const ValueKey<String>('export-pgn-file'),
            onPressed: () =>
                Navigator.of(dialogContext).pop(_GameExportFormat.pgn),
            icon: const Icon(Icons.description_outlined),
            label: const UiActionText('PGN (.pgn)'),
          ),
        ],
      ),
    );
    if (format == null || !context.mounted) return;

    final ({String pgn, String fen}) data = await onExport!();
    if (!context.mounted) return;
    final String stamp = DateTime.now()
        .toUtc()
        .toIso8601String()
        .replaceAll(RegExp(r'[:.]'), '-')
        .replaceAll('Z', '');
    final bool isPgn = format == _GameExportFormat.pgn;
    final String extension = isPgn ? 'pgn' : 'fen';
    final String fileName = 'chessverseai-$stamp.$extension';
    final String contents = isPgn ? data.pgn : data.fen;
    await SharePlus.instance.share(
      ShareParams(
        subject: isPgn ? 'ChessVerseAI PGN game' : 'ChessVerseAI FEN position',
        files: <XFile>[
          XFile.fromData(
            Uint8List.fromList(utf8.encode('$contents\n')),
            mimeType: isPgn ? 'application/x-chess-pgn' : 'text/plain',
            name: fileName,
          ),
        ],
        // Native share targets often ignore XFile.fromData's name. Supplying
        // the override makes Android create a real .pgn or .fen attachment
        // instead of degrading the export into a plain chat message.
        fileNameOverrides: <String>[fileName],
      ),
    );
  }
}

enum _GameExportFormat { pgn, fen }

class CoachInsight extends StatelessWidget {
  const CoachInsight({required this.note, required this.enabled, super.key});

  final String note;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: enabled ? const Color(0xFF242128) : const Color(0xFF17171B),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: enabled ? const Color(0xFF6C5530) : const Color(0xFF323238),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Icon(
              enabled
                  ? Icons.psychology_alt_rounded
                  : Icons.visibility_off_rounded,
              color: const Color(0xFFD6A84F),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                enabled ? note : 'AI coach is paused.',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class CapturedMaterial extends StatelessWidget {
  const CapturedMaterial({
    required this.capturedWhite,
    required this.capturedBlack,
    super.key,
  });

  final List<ChessPiece> capturedWhite;
  final List<ChessPiece> capturedBlack;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        UiText('Captured', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 6),
        Row(
          children: <Widget>[
            Expanded(
              child: CaptureRow(
                label: uiText(context, 'White'),
                pieces: capturedWhite,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: CaptureRow(
                label: uiText(context, 'Black'),
                pieces: capturedBlack,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class CaptureRow extends StatelessWidget {
  const CaptureRow({required this.label, required this.pieces, super.key});

  final String label;
  final List<ChessPiece> pieces;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xFF202127),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFF3B352D)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(label, style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 8),
            Wrap(
              spacing: 4,
              runSpacing: 4,
              children: pieces.isEmpty
                  ? <Widget>[
                      const Text(
                        '-',
                        style: TextStyle(color: Color(0xFF9B948A)),
                      ),
                    ]
                  : pieces
                        .map(
                          (ChessPiece piece) => MiniCapturedPiece(piece: piece),
                        )
                        .toList(),
            ),
          ],
        ),
      ),
    );
  }
}

class MiniCapturedPiece extends StatelessWidget {
  const MiniCapturedPiece({required this.piece, super.key});

  final ChessPiece piece;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: piece.white
              ? const <Color>[Color(0xFF30343C), Color(0xFF080A0F)]
              : const <Color>[Color(0xFFFFFFFF), Color(0xFFD8DCE3)],
        ),
        borderRadius: BorderRadius.circular(7),
        border: Border.all(
          color: piece.white
              ? const Color(0xFF8A909B)
              : const Color(0xFFFFFFFF),
        ),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: piece.white
                ? Colors.black.withValues(alpha: 0.45)
                : Colors.white.withValues(alpha: 0.22),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: SizedBox(
        width: 34,
        height: 34,
        child: Padding(
          padding: const EdgeInsets.all(2),
          child: ValueListenableBuilder<ChessPieceAppearance>(
            valueListenable: ChessPieceAppearanceController.current,
            builder: (BuildContext context, ChessPieceAppearance appearance, _) {
              if (appearance.style == ChessPieceVisualStyle.classic2d) {
                return Text(
                  pieceGlyph(piece),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'serif',
                    fontSize: 28,
                    height: 1,
                    color: piece.white
                        ? const Color(0xFFFFF4D0)
                        : const Color(0xFF111722),
                    shadows: const <Shadow>[
                      Shadow(color: Colors.black87, blurRadius: 2),
                    ],
                  ),
                );
              }
              Widget image = Image.asset(
                pieceAsset(piece),
                fit: BoxFit.contain,
                filterQuality: FilterQuality.medium,
                semanticLabel:
                    'Captured ${piece.white ? 'white' : 'black'} ${pieceName(piece.code)}',
              );
              if (appearance.style == ChessPieceVisualStyle.highContrast) {
                image = ColorFiltered(
                  colorFilter: ColorFilter.mode(
                    piece.white
                        ? const Color(0xFFFFF0B8)
                        : const Color(0xFF89BFFF),
                    BlendMode.modulate,
                  ),
                  child: image,
                );
              }
              return image;
            },
          ),
        ),
      ),
    );
  }
}

class PlayerAvatar extends StatelessWidget {
  const PlayerAvatar({required this.name, super.key});

  final String name;

  @override
  Widget build(BuildContext context) {
    final String initial = name.trim().isEmpty
        ? 'P'
        : name.trim().substring(0, 1).toUpperCase();
    return Tooltip(
      message: 'Signed in as $name',
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: const Color(0xFF245A4A),
          border: Border.all(color: const Color(0xFF63D2B8), width: 2),
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: const Color(0xFF63D2B8).withValues(alpha: 0.2),
              blurRadius: 10,
            ),
          ],
        ),
        child: SizedBox(
          width: 38,
          height: 38,
          child: Center(
            child: Text(
              initial,
              style: const TextStyle(
                fontWeight: FontWeight.w900,
                color: Colors.white,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class MatchClock extends StatelessWidget {
  const MatchClock({required this.label, required this.value, super.key});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xFF1D1C20),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFF3A3124)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(label, style: Theme.of(context).textTheme.bodySmall),
            Text(value, style: Theme.of(context).textTheme.titleMedium),
          ],
        ),
      ),
    );
  }
}

class StatusPill extends StatelessWidget {
  const StatusPill({required this.icon, required this.label, super.key});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xFF242128),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFF3B352D)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(icon, size: 16, color: const Color(0xFFD6A84F)),
            const SizedBox(width: 6),
            Text(
              label,
              style: const TextStyle(
                color: Color(0xFFF6F1E8),
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
