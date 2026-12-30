import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'api.dart';
import 'metinler.dart';

/// Her çocuk için kesilip verilecek kod fişi. Kullanılmış kod basılmaz.
Future<Uint8List> fisPdf(Api api, List<Json> cocuklar) async {
  Future<pw.Font> yazi(String a) async => pw.Font.ttf(await rootBundle.load('assets/fonts/PJS-$a.ttf'));
  final belge = pw.Document(title: M.uyeKodlari, theme: pw.ThemeData.withFont(base: await yazi('400'), bold: await yazi('700')));
  final kulup = '${api.kulup['name'] ?? ''}';
  const gri = PdfColor.fromInt(0xFF626C7C);
  const cizgi = pw.BorderSide(color: PdfColor.fromInt(0xFF9AA3B2), width: 0.7, style: pw.BorderStyle.dashed);

  pw.Widget kutu(String cocuk, Json k) {
    final kod = '${k['code']}';
    final dolu = jsonEvet(k['used']);
    final adres = api.kodAdresi(kod);
    return pw.Expanded(
      child: pw.Container(
        padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 8),
        decoration: pw.BoxDecoration(border: pw.Border(left: '${k['kind']}' == 'parent1' ? pw.BorderSide.none : cizgi)),
        child: pw.Column(children: [
          pw.Text('${k['label']}', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 11)),
          // Parçalar ayrı ayrı kesilince de kodun kime ait olduğu belli olsun.
          pw.Text(cocuk, maxLines: 1, overflow: pw.TextOverflow.clip, style: const pw.TextStyle(color: gri, fontSize: 9)),
          pw.SizedBox(height: 5),
          if (dolu)
            pw.SizedBox(height: 82, child: pw.Center(child: pw.Text(M.kullanildi, style: const pw.TextStyle(color: gri, fontSize: 11))))
          else ...[
            pw.BarcodeWidget(barcode: pw.Barcode.qrCode(), data: adres.isEmpty ? kod : adres, width: 62, height: 62, drawText: false),
            pw.SizedBox(height: 5),
            pw.Text(kod, style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 13, letterSpacing: 1)),
          ],
        ]),
      ),
    );
  }

  belge.addPage(pw.MultiPage(
    pageFormat: PdfPageFormat.a4,
    margin: const pw.EdgeInsets.all(28),
    maxPages: 400,
    header: (_) => pw.Padding(padding: const pw.EdgeInsets.only(bottom: 8), child: pw.Text('$kulup · ${M.fisKes}', style: const pw.TextStyle(color: gri, fontSize: 9))),
    build: (_) => [
      for (final c in cocuklar)
        pw.Inseparable(child: pw.Container(
          margin: const pw.EdgeInsets.only(bottom: 10),
          decoration: const pw.BoxDecoration(border: pw.Border(top: cizgi, bottom: cizgi, left: cizgi, right: cizgi)),
          padding: const pw.EdgeInsets.fromLTRB(8, 8, 8, 6),
          child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [
            pw.Row(children: [
              pw.Expanded(child: pw.Text('${c['full_name']}', maxLines: 1, style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 13))),
              pw.Text('${c['group_name']} · $kulup', style: const pw.TextStyle(color: gri, fontSize: 9)),
            ]),
            pw.SizedBox(height: 4),
            pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [for (final k in jsonSatirlar(c['codes'])) kutu('${c['full_name']}', k)]),
            pw.Text(M.fisAdim, textAlign: pw.TextAlign.center, style: const pw.TextStyle(color: gri, fontSize: 8)),
            pw.Text(M.fisUyari, textAlign: pw.TextAlign.center, style: const pw.TextStyle(color: gri, fontSize: 8)),
          ]),
        )),
    ],
  ));
  return belge.save();
}
