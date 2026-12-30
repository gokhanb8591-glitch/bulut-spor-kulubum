import 'package:bulut_spor_kulubum/api.dart';
import 'package:bulut_spor_kulubum/fis.dart';
import 'package:bulut_spor_kulubum/liste.dart';
import 'package:bulut_spor_kulubum/metinler.dart';
import 'package:bulut_spor_kulubum/yukle.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _SahteApi extends Api {
  Json? gonderilen;
  @override
  Future<Json> istek(String yol, {String method = 'GET', Json? govde, Map<String, String>? sorgu}) async {
    if (yol == 'athletes/import') {
      gonderilen = govde;
      return {'added': 2, 'without_code': 0, 'errors': []};
    }
    return switch (yol) {
      'groups' => {'rows': [{'id': 7, 'name': 'U-14', 'is_active': 1}]},
      'athletes' => {'rows': [{'full_name': 'Kayıtlı Çocuk', 'birth_date': '2012-01-02'}]},
      _ => {'rows': [], 'missing': 0, 'seats': {'athlete': {'limit': 1, 'used': 0, 'left': 1}, 'parent': {'limit': null, 'used': 0, 'left': null}}},
    };
  }
}

void main() {
  testWidgets('eksik satır varken kaydedilmez, liste doğru gruplarla gönderilir', (t) async {
    t.view.physicalSize = const Size(320, 1600);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final api = _SahteApi();
    await t.pumpWidget(MaterialApp(home: Scaffold(body: SporcuEkleSayfasi(api: api, ilkListe: [
      ListeSatiri(ad: 'Ali Yılmaz', dogum: '2012-05-01', grup: 'u14'),
      ListeSatiri(ad: 'Can Demir', dogum: '2013-05-01', grup: 'Minikler'),
      ListeSatiri(ad: 'Tarihsiz Çocuk', grup: 'U14'),
      ListeSatiri(ad: 'Kayıtlı Çocuk', dogum: '2012-01-02', grup: 'U14'),
    ]))));
    await t.pumpAndSettle();
    FilledButton dugme() => t.widget<FilledButton>(find.byType(FilledButton).last);
    expect(find.text(M.dogumYok), findsOneWidget);
    expect(find.text(M.kayitliAtla), findsOneWidget);
    expect(find.text(M.kodHakkiYetmez(1)), findsOneWidget);
    expect(dugme().onPressed, isNull);
    await t.tap(find.text(M.eksikleriCikar));
    await t.pumpAndSettle();
    await t.tap(find.text(M.ekleN(2)));
    await t.pumpAndSettle();
    final satirlar = jsonSatirlar(api.gonderilen!['rows']);
    expect(satirlar[0]['group_id'], '7');
    expect(satirlar[1]['group_name'], 'Minikler');
    expect(api.gonderilen!['create_groups'], ['Minikler']);
    expect(t.takeException(), isNull);
  });

  testWidgets('150 çocuğun fişi tek PDF olur', (t) async {
    final pdf = await t.runAsync(() => fisPdf(_SahteApi(), [
          for (var i = 0; i < 150; i++)
            {'full_name': 'Çocuk Şığ $i', 'group_name': 'U14', 'codes': [for (final k in ['parent1', 'parent2', 'athlete']) {'kind': k, 'label': k, 'code': 'K7QM-4TXP', 'used': i.isEven && k == 'parent1' ? 1 : 0}]},
        ]));
    expect(String.fromCharCodes(pdf!.take(5)), '%PDF-');
  });
}
