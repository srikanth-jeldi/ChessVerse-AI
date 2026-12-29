import 'dart:convert';
import 'dart:io';

import 'package:chessverse_ai/core/zoko_preview/zoko_artwork.dart';
import 'package:chessverse_ai/core/zoko_preview/zoko_logo.g.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('first logo frame needs no asset or network fetch', (
    tester,
  ) async {
    expect(base64Decode(zokoLogoPng), File(ZokoArtwork.logo).readAsBytesSync());
    await tester.runAsync(ZokoArtwork.decodeLogo);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: ZokoArtwork.loadingLogo(),
      ),
    );
    expect(find.byType(Image), findsNothing);
    final image = tester.widget<RawImage>(find.byType(RawImage)).image;
    expect(image?.width, 512);
    expect(image?.height, 512);
    expect(tester.takeException(), isNull);
  });

  test('portal preloads the same artwork used by Flutter', () {
    final script = File('../tools/build-zoko-preview.ps1').readAsStringSync();
    for (final key in [
      ZokoArtwork.logo,
      ZokoArtwork.hero,
      'assets/branding/loading-cinematic-v1.webp',
    ]) {
      expect(script, contains('href="assets/$key"'));
    }
    for (final key in ZokoArtwork.pages) {
      expect(File(key).existsSync(), isTrue, reason: key);
    }
    expect(ZokoArtwork.pages.toSet(), hasLength(ZokoArtwork.pages.length));
  });

  testWidgets('navigation warmup can stop when the app is disposed', (
    tester,
  ) async {
    await tester.pumpWidget(const SizedBox());
    final done = ZokoArtwork.preparePages(
      tester.element(find.byType(SizedBox)),
    );
    await tester.pumpWidget(const Placeholder());
    await tester.pump(const Duration(milliseconds: 120));
    await done;
    expect(tester.takeException(), isNull);
  });
}
