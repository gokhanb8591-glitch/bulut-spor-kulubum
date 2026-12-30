import 'package:bulut_spor_kulubum/api.dart';
import 'package:bulut_spor_kulubum/haberler.dart';
import 'package:bulut_spor_kulubum/maclar.dart';
import 'package:bulut_spor_kulubum/metinler.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final simdi = DateTime(2026, 12, 25, 23, 30);

  test('gün farkı saatten etkilenmez', () {
    expect(gunFarki('2026-12-25', simdi), 0);
    expect(gunFarki('2026-12-26', simdi), 1);
    expect(gunFarki('2026-12-20', simdi), -5);
    expect(gunTarih('2026-12-26'), '26 Aralık Cumartesi');
  });

  test('maç sonucu bizim skora göre bulunur', () {
    Json m(dynamic biz, dynamic onlar, [String durum = 'played']) => {'status': durum, 'our_score': biz, 'their_score': onlar, 'is_home': 0};
    expect(macSonucu(m(3, 1)), MacSonucu.galibiyet);
    expect(macSonucu(m('0', '2')), MacSonucu.maglubiyet);
    expect(macSonucu(m(1, 1)), MacSonucu.beraberlik);
    expect(macSonucu(m(null, null)), null);
    expect(macSonucu(m(3, 1, 'scheduled')), null);
  });

  test('haber zamanı', () {
    expect(neZaman('2026-12-25 23:29:40', simdi), M.azOnce);
    expect(neZaman('2026-12-25 21:20:00', simdi), '2 ${M.saatOnce}');
    expect(neZaman('2026-12-01 10:00:00', simdi), '01.12.2026');
  });

  testWidgets('deplasmanda ev sahibi solda yazılır, uzun adlar dar ekrana sığar', (t) async {
    t.view.physicalSize = const Size(320, 640);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final api = Api()..brans = {'key': 'football', 'team': true};
    final mac = <String, dynamic>{
      'id': 1, 'group_name': 'U12 Performans Grubu', 'title': 'Bölgesel Gelişim Ligi Play-Off', 'opponent': 'Çok Uzun Adlı Rakip Gençlik ve Spor Kulübü Derneği',
      'is_home': 0, 'place': 'İlçe Stadyumu', 'match_date': '2026-01-10', 'start_time': '14:00', 'status': 'played', 'our_score': 4, 'their_score': 2, 'squad_count': 11,
    };
    await t.pumpWidget(MaterialApp(home: Scaffold(body: ListView(children: [
      BuyukMacKarti(api: api, mac: mac, kulupAdi: 'Örnek Gençlik Spor Kulübü Derneği', onTap: () {}),
      MacSatiri(api: api, mac: mac, onTap: () {}),
    ]))));
    expect(find.text('2 - 4'), findsOneWidget);
    expect(find.text('2-4'), findsOneWidget);
    expect(find.text(M.galibiyet), findsNWidgets(2));
    expect(t.takeException(), isNull);
  });
}
