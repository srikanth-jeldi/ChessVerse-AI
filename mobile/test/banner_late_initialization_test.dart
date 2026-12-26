import 'dart:async';

import 'package:chessverse_ai/core/ads/ad_sdk_initializer.dart';
import 'package:chessverse_ai/core/ads/banner_ad_slot.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:google_mobile_ads/src/ad_instance_manager.dart';

void main() {
  for (final action in ['stay', 'leave', 'hide']) {
    testWidgets(
      'late SDK completion loads only a visible banner: $action',
      (tester) async {
        debugDefaultTargetPlatformOverride = TargetPlatform.android;
        const environment = MethodChannel(
          'com.epitomehub.chessverse/ad_environment',
        );
        final ads = instanceManager.channel;
        final messenger = tester.binding.defaultBinaryMessenger;
        final pending = Completer<InitializationStatus>();
        var bannerLoads = 0;
        AdSdkInitializer.resetForTesting();
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        messenger.setMockMethodCallHandler(environment, (_) async => false);
        messenger.setMockMethodCallHandler(ads, (call) async {
          if (call.method == 'MobileAds#initialize') return pending.future;
          if (call.method == 'loadBannerAd') bannerLoads++;
          return null;
        });
        try {
          Widget screen(bool visible) => MaterialApp(
            home: Scaffold(
              body: TickerMode(enabled: visible, child: const BannerAdSlot()),
            ),
          );
          await tester.pumpWidget(screen(true));
          await tester.pump();
          await tester.pump(const Duration(seconds: 9));
          expect(bannerLoads, 0);
          if (action == 'leave') await tester.pumpWidget(const SizedBox());
          if (action == 'hide') await tester.pumpWidget(screen(false));
          pending.complete(InitializationStatus(<String, AdapterStatus>{}));
          await tester.pump();
          await tester.pump();
          expect(bannerLoads, action == 'stay' ? 1 : 0);
          if (action == 'hide') {
            await tester.pumpWidget(screen(true));
            await tester.pump();
            await tester.pump();
            expect(bannerLoads, 1);
          }
          expect(tester.takeException(), isNull);
        } finally {
          await tester.pumpWidget(const SizedBox());
          AdSdkInitializer.resetForTesting();
          messenger.setMockMethodCallHandler(environment, null);
          messenger.setMockMethodCallHandler(ads, null);
          debugDefaultTargetPlatformOverride = null;
        }
      },
      skip: !const bool.fromEnvironment('ENABLE_ADMOB_TEST_ADS'),
    );
  }
}
