import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:bulut_spor_kulubum/liste.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:pdfrx/pdfrx.dart' show Pdfrx;

/// Excel'in yazdığı düzende en küçük dosya: metinler ortak listede, tarih ve telefon sayı.
Uint8List excel(List<List<Object?>> satirlar) {
  final ortak = <String>[];
  final rows = StringBuffer();
  for (final (i, r) in satirlar.indexed) {
    rows.write('<row r="${i + 1}">');
    for (final (j, v) in r.indexed) {
      if (v == null) continue;
      final yer = '${String.fromCharCode(65 + j)}${i + 1}';
      if (v is num) {
        rows.write('<c r="$yer"><v>$v</v></c>');
      } else {
        ortak.add('$v');
        rows.write('<c r="$yer" t="s"><v>${ortak.length - 1}</v></c>');
      }
    }
    rows.write('</row>');
  }
  const ns = 'xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main"';
  final a = Archive()
    ..addFile(ArchiveFile.string('xl/worksheets/sheet1.xml', '<worksheet $ns><sheetData>$rows</sheetData></worksheet>'))
    ..addFile(ArchiveFile.string('xl/sharedStrings.xml', '<sst $ns>${ortak.map((s) => '<si><t>$s</t></si>').join()}</sst>'));
  return Uint8List.fromList(ZipEncoder().encode(a));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  Pdfrx.cacheDirectoryPath = Directory.systemTemp.path;

  test('tarih biçimleri', () {
    for (final s in ['12.05.2012', '12/5/2012', '12-05-12', '2012-05-12', '12 Mayıs 2012', '41041', '12.05.2012 00:00:00']) {
      expect(tarihCoz(s), ('2012-05-12', false), reason: s);
    }
    expect(tarihCoz('2012'), ('2012-01-01', true));
    for (final s in ['31.02.2012', '12.13.2012', 'x', '', '5551234567', '01.01.2099']) {
      expect(tarihCoz(s).$1, '', reason: s);
    }
  });

  test('telefon ve ad', () {
    for (final s in ['0555 123 45 67', '+90 (555) 123-45-67', '5551234567', '5551234567.0', '5.551234567E9', '905551234567']) {
      expect(telefonCoz(s), '5551234567', reason: s);
    }
    expect(telefonCoz('12'), '');
    expect(adDuzelt('İLKAY  IŞIK'), 'İlkay Işık');
    expect(adDuzelt('Ali McCoy'), 'Ali McCoy');
  });

  test('Excel: başlık alt satırda, ad ve soyad ayrı, tarih ve telefon sayı', () async {
    final l = await listeOku('liste.xlsx', excel([
      ['2026 KADRO LİSTESİ'],
      ['Sıra No', 'TC Kimlik No', 'Adı', 'Soyadı', 'Doğum Tarihi', 'Kategori', 'Forma No', 'Baba Adı', 'Cep Telefonu'],
      [1, 11111111111, 'ALİ', 'YILDIZ', 41041, 'U14', 10, 'Can Yıldız', 5551234567],
      [2, null, 'Efe', 'Işık', '03.02.2010', 'U-16', null, null, null],
      [null, null, 'Toplam', null, null, null, null, null, null],
    ]));
    expect(l.length, 2);
    expect((l[0].ad, l[0].dogum, l[0].grup, l[0].forma, l[0].veli, l[0].telefon), ('Ali Yıldız', '2012-05-12', 'U14', '10', 'Can Yıldız', '5551234567'));
    expect((l[1].ad, l[1].dogum, l[1].grup), ('Efe Işık', '2010-02-03', 'U-16'));
  });

  test('bölüm başlıklı ve başlıksız liste', () {
    final l = satirlariCoz([
      ['U14'],
      ['Ali Yıldız', '2012'],
      ['U16'],
      ['Efe', 'Işık', '03.02.2010', '05551234567', 'Can Işık'],
      ['Not: liste günceldir'],
    ]);
    expect([for (final s in l) (s.ad, s.grup, s.yalnizYil)], [('Ali Yıldız', 'U14', true), ('Efe Işık', 'U16', false)]);
    expect(l[1].veli, 'Can Işık');
  });

  test('CSV: noktalı virgül ve eski Türkçe kodlama', () {
    final b = <int>[...'Ad Soyad;Do'.codeUnits, 0xF0, ...'um Tarihi;Grup\r\nI'.codeUnits, 0xFE, ...'l Demir;12.05.2012;U14\r\n'.codeUnits];
    final l = satirlariCoz(csvOku(Uint8List.fromList(b)));
    expect((l.single.ad, l.single.dogum, l.single.grup), ('Işl Demir', '2012-05-12', 'U14'));
    expect(satirlariCoz(csvOku(utf8.encode('\uFEFFAd Soyad,Doğum Tarihi\n"Demir, Ali",2012-05-12\n'))).single.dogum, '2012-05-12');
  });

  test('hazır şablon doldurulunca okunur, boşken uyarır', () async {
    final sablon = File('assets/sporcu-listesi-sablonu.xlsx').readAsBytesSync();
    expect(xlsxOku(sablon).first.take(7), ['Ad Soyad', 'Doğum Tarihi', 'Grup', 'Forma No', 'Mevki', 'Veli Adı', 'Veli Telefonu']);
    await expectLater(listeOku('s.xlsx', sablon), throwsA(isA<ListeHatasi>()));
    final l = satirlariCoz([xlsxOku(sablon).first, ['Ali Yıldız', '41041', 'U14', '10', 'Forvet', 'Can Yıldız', '0555 123 45 67']]);
    expect((l.single.mevki, l.single.telefon), ('Forvet', '5551234567'));
  });

  test('PDF tablosu: boş hücre sütunu kaydırmaz, ikinci sayfa da okunur', () async {
    final yazi = pw.Font.ttf(ByteData.sublistView(File('assets/fonts/PJS-400.ttf').readAsBytesSync()));
    final d = pw.Document();
    final satirlar = [
      for (var i = 0; i < 60; i++) ['${i + 1}', 'Çağrı Işık Öğüt', '0${i % 9 + 1}.05.2012', i.isEven ? 'U14' : 'U16', i % 3 == 0 ? '' : 'Gül Şahin', '0555 123 45 ${10 + i % 80}'],
    ];
    d.addPage(pw.MultiPage(build: (_) => [
          pw.Text('Kadro', style: pw.TextStyle(font: yazi)),
          pw.TableHelper.fromTextArray(headers: ['No', 'Ad Soyad', 'Doğum Tarihi', 'Grup', 'Veli Adı', 'Telefon'], data: satirlar, cellStyle: pw.TextStyle(font: yazi, fontSize: 9), headerStyle: pw.TextStyle(font: yazi, fontSize: 9), border: pw.TableBorder.all(color: PdfColors.grey)),
        ]));
    final l = await listeOku('x', await d.save());
    expect(l.length, 60);
    expect((l[0].ad, l[0].dogum, l[0].grup, l[0].veli, l[0].telefon), ('Çağrı Işık Öğüt', '2012-05-01', 'U14', '', '5551234510'));
    expect((l[59].ad, l[59].grup, l[59].veli), ('Çağrı Işık Öğüt', 'U16', 'Gül Şahin'));
  });

  test('okunamayan dosyalar açık mesaj verir', () async {
    for (final b in [
      <int>[0xD0, 0xCF, 0x11, 0xE0, 0, 0],
      <int>[1, 0, 2, 0, 3],
      <int>[0x50, 0x4B, 3, 4, 0, 0],
      utf8.encode('%PDF-1.4 bozuk'),
    ]) {
      await expectLater(listeOku('x', Uint8List.fromList(b)), throwsA(isA<ListeHatasi>()));
    }
  });
}
