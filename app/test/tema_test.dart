import 'package:bulut_spor_kulubum/api.dart';
import 'package:bulut_spor_kulubum/gorunum.dart';
import 'package:bulut_spor_kulubum/tema.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

double karsitlik(Color a, Color b) {
  final x = a.computeLuminance() + 0.05, y = b.computeLuminance() + 0.05;
  return x > y ? x / y : y / x;
}

void main() {
  tearDown(Renk.varsayilan);

  test('her logo renginde yazılar okunur', () {
    for (final (a, v) in const [(0xFFFFD100, 0xFF0B1F6B), (0xFFC8102E, 0xFF111111), (0xFF222222, 0xFFFFFFFF), (0xFF7FD6FF, 0xFFFFFFFF), (0xFFFF8A00, 0xFFFDC409), (0xFF0B1F6B, 0xFFFFD100)]) {
      Renk.kulupRenkleri(Color(a), Color(v));
      expect(karsitlik(Renk.ana, Colors.white), greaterThan(4.4), reason: '$a düğme');
      expect(karsitlik(Renk.ana, Renk.zemin), greaterThan(4), reason: '$a başlık');
      expect(karsitlik(Renk.vurgu, Renk.ana), greaterThanOrEqualTo(3), reason: '$a vurgu');
    }
  });

  testWidgets('görünüm sayfası dar ekrana sığar ve bütün branşlar çizilir', (t) async {
    t.view.physicalSize = const Size(320, 3000);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    for (final b in ['football', 'basketball', 'volleyball', 'handball', 'swimming', 'tennis', 'tabletennis', 'badminton', 'taekwondo', 'boxing', 'wrestling', 'gymnastics', 'athletics', 'archery', 'cycling', 'individual']) {
      final api = Api()
        ..kulup = {'name': 'Örnek Gençlik ve Spor Kulübü Derneği', 'color_primary': '#167BB2', 'color_secondary': '#121F3C', 'logo_colors': ''}
        ..brans = {'key': b, 'label': 'Branş', 'colors': ['#1B7A43', '#D7F26B']};
      await t.pumpWidget(MaterialApp(theme: temaOlustur(Renk.ana), home: GorunumSayfasi(api: api, yenile: () async {})));
      expect(t.takeException(), isNull, reason: b);
      expect(find.text('Orijinal renk'), findsOneWidget);
    }
  });
}
