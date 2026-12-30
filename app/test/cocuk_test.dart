import 'package:bulut_spor_kulubum/api.dart';
import 'package:bulut_spor_kulubum/cocuk.dart';
import 'package:bulut_spor_kulubum/istatistik.dart';
import 'package:bulut_spor_kulubum/metinler.dart';
import 'package:bulut_spor_kulubum/paylas.dart';
import 'package:bulut_spor_kulubum/yoklamalar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('yol tarifi: konum, adres ve harita bağlantısı', () {
    expect(yolTarifiAdresi('Merkez Salon', '39.9334, 32.8597').queryParameters['destination'], '39.9334,32.8597');
    expect(yolTarifiAdresi('Merkez Salon', 'Uydurma Sokak 1').queryParameters['destination'], 'Merkez Salon, Uydurma Sokak 1');
    expect(yolTarifiAdresi('Merkez Salon', '').queryParameters['destination'], 'Merkez Salon');
    expect(yolTarifiAdresi('x', 'https://maps.app.goo.gl/abc').toString(), 'https://maps.app.goo.gl/abc');
  });

  test('IBAN dörder dörder yazılır', () => expect(ibanGoster('TR330006100519786457841326'), 'TR33 0006 1005 1978 6457 8413 26'));

  test('yoklama durumu', () {
    final simdi = DateTime(2026, 1, 10, 18);
    Json t(String saat, String durum, [int n = 0]) => {'training_date': '2026-01-10', 'start_time': saat, 'duration_minutes': 60, 'status': durum, 'marked_count': n};
    expect(yoklamaDurumu(t('16:00', 'scheduled'), simdi), 'missing');
    expect(yoklamaDurumu(t('16:00', 'scheduled', 3), simdi), 'started');
    expect(yoklamaDurumu(t('17:30', 'scheduled'), simdi), 'planned');
    expect(yoklamaDurumu(t('16:00', 'approved', 3), simdi), 'done');
  });

  Future<void> kur(WidgetTester t, Widget w) async {
    t.view.physicalSize = const Size(320, 1700);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(home: Scaffold(body: ListView(children: [w]))));
    await t.pump();
  }

  Json cocuk() => {
        'id': 1, 'full_name': 'Uydurma Çok Uzun İsimli Sporcu', 'group_name': 'U12 Performans Hazırlık', 'position': 'Oyun Kurucu', 'is_active': 1, 'coaches': ['Uydurma Hoca', 'İkinci Hoca'],
        'next_training': {'id': 5, 'training_date': '2030-01-02', 'start_time': '17:00', 'duration_minutes': 90, 'status': 'scheduled', 'venue_name': 'Çok Uzun Adlı İlçe Spor Tesisi', 'venue_address': 'Uydurma Mahallesi, Uzun Sokak 12', 'reply': 'no', 'reason': 'Hasta', 'can_reply': 1},
        'month': {'total': 11, 'came': 10}, 'recent': ['present', 'late', 'absent', 'excused', 'present'], 'debt': 123456.5, 'overdue': 123456.5,
      };

  testWidgets('çocuk kartı dar ekrana sığar, bilgiler görünür, kapanır', (t) async {
    final api = Api()
      ..brans = {'key': 'basketball'}
      ..kulup = {'currency': 'TRY', 'iban': 'TR330006100519786457841326'};
    await kur(t, CocukKarti(api: api, cocuk: cocuk(), yenile: () async {}));
    expect(find.text(M.buAyKatildi(11, 10)), findsOneWidget);
    expect(find.text('${M.yanitiniz}: ${M.katilamayacak} (Hasta)'), findsOneWidget);
    expect(find.text(M.ode), findsOneWidget);
    expect(find.text(M.yolTarifi), findsOneWidget);
    expect(t.takeException(), isNull);
    await t.tap(find.text('Uydurma Çok Uzun İsimli Sporcu'));
    await t.pumpAndSettle();
    expect(find.text(M.ode), findsNothing);
  });

  testWidgets('eski sunucuda ve pasif sporcuda yanlış bilgi yazmaz', (t) async {
    final eski = cocuk()..removeWhere((k, _) => !const ['id', 'full_name', 'group_name', 'is_active', 'debt'].contains(k));
    await kur(t, CocukKarti(api: Api(), cocuk: {...eski, 'debt': 0}, yenile: () async {}));
    expect(find.text(M.idmanPlanlanmadi), findsNothing);
    expect(find.text(M.aidatBorcuYok), findsOneWidget);
    await kur(t, CocukKarti(key: UniqueKey(), api: Api(), cocuk: {...eski, 'is_active': 0, 'next_training': null}, yenile: () async {}));
    expect(find.text(M.pasifNot), findsOneWidget);
    expect(find.text(M.digerIdmanlar), findsNothing);
  });

  testWidgets('çizelge dar ekrana sığar', (t) async {
    String? acilan;
    await kur(
      t,
      YoklamaCizelgesi(ac: (id) => acilan = id, veri: {
        'sessions': [for (var i = 1; i < 25; i++) {'id': i, 'date': '2026-01-${'$i'.padLeft(2, '0')}'}],
        'rows': [{'full_name': 'Uydurma Uzun İsimli Sporcu', 'cells': [for (var i = 1; i < 25; i++) i.isEven ? 'present' : null]}],
      }),
    );
    expect(t.takeException(), isNull);
    await t.tap(find.text('24'));
    expect(acilan, '24');
  });

  test('tek kartta idmanı en yakın çocuk, kalan idmanlar tarih sırasıyla diğerlerinde', () {
    Json idman(int id, String gun) => {'id': id, 'training_date': gun, 'start_time': '17:00'};
    final a = <String, dynamic>{'id': 1, 'is_active': 1, 'next_training': idman(10, '2027-01-05'), 'upcoming': [idman(11, '2027-01-07')]};
    final b = <String, dynamic>{'id': 2, 'is_active': 1, 'next_training': idman(20, '2027-01-02'), 'upcoming': [idman(21, '2027-01-06')]};
    final p = <String, dynamic>{'id': 3, 'is_active': 0, 'next_training': null, 'upcoming': []};
    final sira = cocukSirasi([p, a, b]);
    expect([for (final c in sira) c['id']], [2, 1, 3]);
    expect([for (final (_, t) in digerIdmanlar(sira.first, sira.sublist(1))) t['id']], [10, 21]);
    expect(digerIdmanlar(a, const []).length, 1);
  });
}
