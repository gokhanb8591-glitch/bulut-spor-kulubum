import 'package:bulut_spor_kulubum/aidat.dart';
import 'package:bulut_spor_kulubum/api.dart';
import 'package:bulut_spor_kulubum/form.dart';
import 'package:bulut_spor_kulubum/grafik.dart';
import 'package:bulut_spor_kulubum/kadro.dart';
import 'package:bulut_spor_kulubum/metinler.dart';
import 'package:bulut_spor_kulubum/paylas.dart';
import 'package:bulut_spor_kulubum/takvim.dart';
import 'package:bulut_spor_kulubum/tema.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('para biçimi', () {
    expect(paraYaz(1234567.5), '1.234.567,50');
    expect(paraYaz('1500.00'), '1.500');
    expect(paraYaz(-0.05), '-0,05');
    expect(paraYaz(null), '0');
  });

  test('ay kaydırma yıl sınırını geçer', () {
    expect(ayKaydir('2026-12', 1), '2027-01');
    expect(ayKaydir('2026-01', -1), '2025-12');
    expect(ayAdi('2026-08'), 'Ağustos 2026');
  });

  test('muaf aralığı', () {
    expect(muafAraligi({'from_period': '2026-01', 'to_period': null}), 'Ocak 2026 · ${M.suresiz}');
    expect(muafAraligi({'from_period': '2026-01', 'to_period': '2026-03'}), 'Ocak 2026 - Mart 2026');
  });

  test('aktarılan dosyada formül çalışmaz, ayraç ve tırnak korunur', () {
    final c = csvYap([
      ['=CMD()', 'a;b', 'de"n', 12.5, -3.0, null],
    ]);
    expect(c, '\uFEFF\'=CMD();"a;b";"de""n";12,50;-3,00;\r\n');
  });

  test('telefon numarası ve Türkçe arama', () {
    expect(uluslararasiNo('5550000001'), '905550000001');
    expect(uluslararasiNo('+90 555 000 00 01'), '905550000001');
    expect(kucukHarf('IŞIL İPEK'), 'ışıl ipek');
  });

  test('çok açık kulüp rengi beyaz yazı için koyulaşır', () {
    Renk.kulupRenkleri(const Color(0xFFFFFF00), const Color(0xFFFFFFFF));
    expect(Renk.ana.computeLuminance(), lessThanOrEqualTo(0.24));
    expect(Renk.ust.computeLuminance(), lessThanOrEqualTo(0.09));
    Renk.varsayilan();
    expect(Renk.ana, Renk.mavi);
  });

  testWidgets('kartlar ve grafik dar ekrana sığar', (t) async {
    t.view.physicalSize = const Size(320, 1400);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final api = Api()..brans = {'key': 'football', 'team': true};
    await t.pumpWidget(MaterialApp(
      home: Scaffold(
        body: ListView(children: [
          IdmanKarti(
            idman: const {'group_name': 'U12 Performans Hazırlık Grubu', 'venue_name': 'Çok Uzun Adlı İlçe Spor Tesisi', 'training_date': '2026-01-01', 'start_time': '17:00', 'duration_minutes': 90, 'status': 'scheduled'},
            tarihli: true,
            onTap: () {},
          ),
          SizedBox(
            width: 140,
            height: 226,
            child: SporcuKarti(
              api: api,
              sporcu: const {'id': 1, 'full_name': 'Uydurma Çok Uzun İsimli Sporcu', 'group_name': 'U12', 'position': 'Kaleci', 'jersey_no': 10, 'attendance_rate': 100, 'overdue': 1500, 'is_active': 1},
              onTap: () {},
            ),
          ),
          SutunGrafik(renkler: const [Renk.mavi], enBuyuk: 100, sutunlar: [for (var i = 0; i < 53; i++) Sutun('$i Ara', [i.toDouble()], '%$i')]),
        ]),
      ),
    ));
    expect(find.text(M.yoklamaAl), findsOneWidget);
    expect(find.text(M.borclu), findsOneWidget);
    expect(find.text('52 Ara: %52'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
