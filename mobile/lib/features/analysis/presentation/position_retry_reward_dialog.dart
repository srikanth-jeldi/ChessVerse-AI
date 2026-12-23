import 'package:flutter/material.dart';

import '../../../core/ads/rewarded_coin_service.dart';
import '../../../core/app_ui_localizations.dart';

class PositionRetryRewardDialog extends StatefulWidget {
  const PositionRetryRewardDialog({required this.showVideo, super.key});

  final Future<RewardedCoinOutcome> Function(bool Function() canShow) showVideo;

  @override
  State<PositionRetryRewardDialog> createState() =>
      _PositionRetryRewardDialogState();
}

class _PositionRetryRewardDialogState extends State<PositionRetryRewardDialog> {
  bool _loading = false;
  RewardedCoinOutcome? _outcome;

  Future<void> _watchVideo() async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _outcome = null;
    });
    final route = ModalRoute.of(context);
    RewardedCoinOutcome outcome;
    try {
      outcome = await widget
          .showVideo(() => mounted && route?.isCurrent == true)
          .timeout(
            const Duration(minutes: 3),
            onTimeout: () => RewardedCoinOutcome.unavailable,
          );
    } on Object {
      outcome = RewardedCoinOutcome.unavailable;
    }
    if (!mounted || route?.isCurrent != true) return;
    if (outcome == RewardedCoinOutcome.earned) {
      Navigator.of(context).pop(true);
      return;
    }
    setState(() {
      _loading = false;
      _outcome = outcome;
    });
  }

  @override
  Widget build(BuildContext context) {
    final message = switch (_outcome) {
      RewardedCoinOutcome.dismissed =>
        'Complete the video to unlock position retries.',
      RewardedCoinOutcome.unavailable =>
        'No video available right now. Try again later.',
      _ => 'Watch one video to unlock position retries for this game.',
    };
    return AlertDialog(
      scrollable: true,
      title: const UiText('Retry position'),
      content: UiText(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const UiActionText('Cancel'),
        ),
        FilledButton(
          onPressed: _loading ? null : _watchVideo,
          child: UiActionText(_loading ? 'Preparing video…' : 'Watch video'),
        ),
      ],
    );
  }
}
