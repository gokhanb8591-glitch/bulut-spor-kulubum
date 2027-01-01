import 'package:bulut_spor_kulubum/api.dart';
import 'package:bulut_spor_kulubum/deneme.dart';
import 'package:bulut_spor_kulubum/maclar.dart';
import 'package:bulut_spor_kulubum/tema.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Widget tablo(Json m) => MaterialApp(home: Material(child: MacTablosu(api: Api(), mac: {'team': 1, 'opponent': 'Rakip', 'match_date': '2027-01-02', 'start_time': '14:00', 'status': 'scheduled', ...m}, kulupAdi: 'Biz')));

  testWidgets('canlı skor ev sahibi önce yazılır', (t) async {
    await t.pumpWidget(tablo({'is_home': 1, 'live': 1, 'live_our': 2, 'live_their': 1}));
    expect(find.text('2 - 1'), findsOneWidget);
    await t.pumpWidget(tablo({'is_home': 0, 'live': 2, 'live_our': 2, 'live_their': 1}));
    expect(find.text('1 - 2'), findsOneWidget);
  });

  testWidgets('canlı değilken ve eski sunucuda saat görünür', (t) async {
    await t.pumpWidget(tablo({'is_home': 1, 'live': 0, 'live_our': 2, 'live_their': 1}));
    expect(find.text('14:00'), findsOneWidget);
    await t.pumpWidget(tablo({'is_home': 1}));
    expect(find.text('14:00'), findsOneWidget);
  });

  test('sunucudan gelen renk', () {
    expect(renkCoz('#1F2F54'), const Color(0xFF1F2F54));
    expect(renkCoz('kırmızı'), Renk.ana);
  });

  test('deneme bağlantısı sunucu adresinden çıkar', () {
    expect((Api()..sunucu = 'https://ornek.com/bulut/api.php').denemeAdresi('abc'), 'https://ornek.com/bulut/deneme.html?k=abc');
    expect((Api()..sunucu = 'https://ornek.com/x').denemeAdresi('abc'), '');
  });
}
