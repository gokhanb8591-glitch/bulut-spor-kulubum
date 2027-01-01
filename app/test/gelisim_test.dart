import 'package:bulut_spor_kulubum/api.dart';
import 'package:bulut_spor_kulubum/gelisim.dart';
import 'package:bulut_spor_kulubum/gunluk.dart';
import 'package:bulut_spor_kulubum/metinler.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('kart rengi genel puana göre değişir', () {
    expect([59, 60, 75, 85].map((n) => kartSeviyesi(n).$1), [M.bronz, M.gumus, M.altin, M.elmas]);
  });

  testWidgets('oyuncu kartı puanları ve artışı gösterir, puansızken de çizilir', (t) async {
    Widget kart(Json v) => MaterialApp(home: Scaffold(body: Center(child: OyuncuKarti(api: Api(), veri: v))));
    await t.pumpWidget(kart({
      'athlete': {'id': 1, 'full_name': 'Deneme Çocuk', 'jersey_no': 7},
      'group_name': 'U10',
      'overall': 78,
      'scores': [for (final ad in const ['Hız', 'Teknik', 'Pas', 'Şut', 'Savunma', 'Disiplin']) {'name': ad, 'value': 78, 'before': ad == 'Hız' ? 70 : 78}],
    }));
    expect(find.text('+8'), findsOneWidget);
    expect(find.text('Disiplin'), findsOneWidget);
    await t.pumpWidget(kart({'athlete': {'id': 1, 'full_name': 'Deneme Çocuk'}, 'group_name': 'U10', 'overall': null, 'scores': const <Json>[]}));
    expect(t.takeException(), isNull);
  });

  testWidgets('veli kartında geliş, teslimden sonra teslim saati yazar', (t) async {
    await t.pumpWidget(const MaterialApp(home: Scaffold(body: GelisDurumu(ad: 'Deneme Çocuk', durum: {'arrived': '18:05', 'left': null}))));
    expect(find.text(M.idmanaUlasti('Deneme')), findsOneWidget);
    await t.pumpWidget(const MaterialApp(home: Scaffold(body: GelisDurumu(ad: 'Deneme Çocuk', durum: {'arrived': '18:05', 'left': '19:30', 'with': 'Annesi'}))));
    expect(find.text(M.teslimEdildi('19:30')), findsOneWidget);
    expect(find.text(M.teslimAlan('Annesi')), findsOneWidget);
  });
}
