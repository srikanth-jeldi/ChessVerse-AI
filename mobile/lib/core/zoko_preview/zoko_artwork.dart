import 'dart:async';
import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import 'zoko_logo.g.dart';

/// Use the same AssetImage keys as the loading screen and navigation cards.
abstract final class ZokoArtwork {
  static const logo = 'assets/branding/app_icon.png';
  static const hero = 'assets/backgrounds/home-computer-hero-v1.webp';
  static const pages = [
    'assets/backgrounds/home-online-hero-v1.webp',
    'assets/backgrounds/play-computer-card-v2.webp',
    'assets/backgrounds/home-puzzles-hero-v1.webp',
    'assets/backgrounds/puzzle-academy-hero-v2.webp',
    'assets/backgrounds/learn-academy-hero-v1.webp',
    'assets/backgrounds/tournament-hyderabad-royal-cup-v1.webp',
    'assets/backgrounds/home-friends-hero-v1.webp',
    'assets/backgrounds/home-analysis-hero-v1.webp',
    'assets/backgrounds/position-creator-card-v1.webp',
    'assets/backgrounds/home-learn-hero-v1.webp',
    'assets/backgrounds/home-rankings-hero-v1.webp',
    'assets/backgrounds/home-settings-hero-v1.webp',
  ];

  static Future<void> _warm(BuildContext context, String path) =>
      precacheImage(AssetImage(path), context, onError: (_, _) {});

  // Keep one decoded image for repeat visits to the loading screen.
  static ui.Image? _king;
  static Future<void> decodeLogo() async {
    if (_king != null) return;
    try {
      final codec = await ui.instantiateImageCodec(base64Decode(zokoLogoPng));
      try {
        _king = (await codec.getNextFrame()).image;
      } finally {
        codec.dispose();
      }
    } catch (error) {
      debugPrint('Zoko logo decode failed: $error');
    }
  }

  static Widget loadingLogo() => Semantics(
    label: 'ChessVerse AI',
    image: true,
    child: _king == null
        ? Image.asset(logo, fit: BoxFit.cover, excludeFromSemantics: true)
        : RawImage(image: _king, fit: BoxFit.cover),
  );

  static Future<void> prepareLaunch(BuildContext context) async {
    unawaited(_warm(context, logo));
    await _warm(context, hero);
  }

  static Future<void> preparePages(BuildContext context) async {
    // Let visible artwork and the pieces start first. Avoid a burst of
    // parallel decodes and stop speculative work once the user starts a game.
    for (final path in pages) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
      if (!context.mounted || ModalRoute.isCurrentOf(context) == false) return;
      await _warm(context, path);
    }
  }
}
