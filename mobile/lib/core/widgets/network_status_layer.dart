import 'package:chessverse_ai/core/app_ui_localizations.dart';
import 'package:flutter/material.dart';

import '../network/network_health_controller.dart';
import '../zoko_preview/zoko_preview.dart';

class NetworkStatusLayer extends StatefulWidget {
  const NetworkStatusLayer({required this.child, this.controller, super.key});

  final Widget child;
  final NetworkHealthController? controller;

  @override
  State<NetworkStatusLayer> createState() => _NetworkStatusLayerState();
}

class _NetworkStatusLayerState extends State<NetworkStatusLayer> {
  late final NetworkHealthController _controller =
      widget.controller ?? NetworkHealthController.instance;
  bool _bannerDismissed = false;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_refresh);
    _controller.initialize();
  }

  @override
  void dispose() {
    _controller.removeListener(_refresh);
    super.dispose();
  }

  void _refresh() {
    if (mounted) {
      setState(() {
        if (_controller.health == NetworkHealth.online) {
          _bannerDismissed = false;
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final NetworkHealth health = _controller.health;
    return Stack(
      children: <Widget>[
        widget.child,
        // Passive browser probe timing includes time spent on the UI thread.
        // Keep that diagnostic without covering the Zoko game board.
        if (!_bannerDismissed &&
            (health == NetworkHealth.offline ||
                (health == NetworkHealth.slow && !ZokoPreview.enabled)))
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              bottom: false,
              child: _NetworkBanner(
                icon: health == NetworkHealth.offline
                    ? Icons.wifi_off_rounded
                    : Icons.network_check_rounded,
                message: health == NetworkHealth.offline
                    ? 'Offline · Local play is available'
                    : ZokoPreview.enabled
                    ? 'ChessVerseAI server is responding slowly.'
                    : 'Connection is slow. Some actions may take longer.',
                color: health == NetworkHealth.offline
                    ? const Color(0xFFD94B5B)
                    : const Color(0xFFD99A2B),
                onRetry: _controller.checkNow,
                onDismiss: () => setState(() => _bannerDismissed = true),
              ),
            ),
          ),
        if (_controller.showApiUnavailableScreen)
          Positioned.fill(
            child: Material(
              color: const Color(0xF2071524),
              child: SafeArea(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 430),
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(28),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          const Icon(
                            Icons.cloud_off_rounded,
                            size: 68,
                            color: Color(0xFFFFC857),
                          ),
                          const SizedBox(height: 20),
                          UiText(
                            'ChessVerseAI server is unavailable',
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.headlineSmall
                                ?.copyWith(fontWeight: FontWeight.w900),
                          ),
                          const SizedBox(height: 10),
                          const UiText(
                            'Your local games and learning progress remain safe. Retry now or continue with offline features.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Color(0xFFB8C7D6)),
                          ),
                          const SizedBox(height: 24),
                          FilledButton.icon(
                            onPressed: _controller.checkNow,
                            icon: const Icon(Icons.refresh_rounded),
                            label: const UiActionText('Retry connection'),
                          ),
                          TextButton(
                            onPressed: _controller.continueOffline,
                            child: const UiActionText('Continue offline'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _NetworkBanner extends StatelessWidget {
  const _NetworkBanner({
    required this.icon,
    required this.message,
    required this.color,
    required this.onRetry,
    required this.onDismiss,
  });

  final IconData icon;
  final String message;
  final Color color;
  final VoidCallback onRetry;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) => Material(
    color: color,
    elevation: 12,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
      child: Row(
        children: <Widget>[
          Icon(icon, color: Colors.white),
          const SizedBox(width: 10),
          Expanded(
            child: UiText(
              message,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Semantics(
            label: uiText(context, 'Retry'),
            button: true,
            child: IconButton(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded, color: Colors.white),
            ),
          ),
          // This layer sits above Navigator in MaterialApp.builder, so
          // tooltips cannot rely on Navigator's descendant Overlay.
          Semantics(
            label: uiText(context, 'Dismiss connection notice'),
            button: true,
            child: IconButton(
              onPressed: onDismiss,
              icon: const Icon(Icons.close_rounded, color: Colors.white),
            ),
          ),
        ],
      ),
    ),
  );
}
