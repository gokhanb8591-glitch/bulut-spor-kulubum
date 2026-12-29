import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import 'form.dart';
import 'metinler.dart';

/// Excel'in Türkçe ayarla doğrudan açtığı CSV: noktalı virgül ayraçlı, UTF-8 işaretli.
String csvYap(List<List<dynamic>> satirlar) {
  String hucre(dynamic v) {
    var s = v == null ? '' : (v is double ? v.toStringAsFixed(2).replaceAll('.', ',') : '$v');
    // Ad alanına yazılmış bir formül Excel'de çalışmasın.
    if (v is String && s.isNotEmpty && '=+-@\t\r'.contains(s[0])) s = "'$s";
    return RegExp('[;"\n\r]').hasMatch(s) ? '"${s.replaceAll('"', '""')}"' : s;
  }

  return '\uFEFF${satirlar.map((r) => r.map(hucre).join(';')).join('\r\n')}\r\n';
}

Future<void> csvPaylas(BuildContext context, String dosyaAdi, List<List<dynamic>> satirlar) async {
  try {
    final veri = Uint8List.fromList(utf8.encode(csvYap(satirlar)));
    await SharePlus.instance.share(ShareParams(files: [XFile.fromData(veri, mimeType: 'text/csv')], fileNameOverrides: ['$dosyaAdi.csv']));
  } catch (_) {
    if (context.mounted) bilgiGoster(context, M.acilamadi);
  }
}

/// Sunucuda başında 0 ya da 90 olmadan duran numarayı uluslararası biçime çevirir.
String uluslararasiNo(String tel) {
  final n = tel.replaceAll(RegExp(r'\D'), '');
  return n.length == 10 ? '90$n' : n;
}

Future<void> _ac(BuildContext context, Uri adres) async {
  var oldu = false;
  try {
    oldu = await launchUrl(adres, mode: LaunchMode.externalApplication);
  } catch (_) {}
  if (!oldu && context.mounted) bilgiGoster(context, M.acilamadi);
}

Future<void> telefonAc(BuildContext context, String tel) => _ac(context, Uri(scheme: 'tel', path: '+${uluslararasiNo(tel)}'));
Future<void> whatsappAc(BuildContext context, String tel, {String? metin}) => _ac(context, Uri.https('wa.me', '/${uluslararasiNo(tel)}', metin == null ? null : {'text': metin}));

/// Yol tarifi adresi. Başlangıç verilmez; harita telefonun bulunduğu yerden başlatır.
/// [adres] haritadan kopyalanan bağlantıysa doğrudan o, "enlem,boylam" ise yalnız o, yazılı adresse saha adıyla birlikte aranır.
Uri yolTarifiAdresi(String ad, String adres) {
  final a = adres.trim();
  if (a.startsWith('https://')) {
    final u = Uri.tryParse(a);
    if (u != null && u.host.isNotEmpty) return u;
  }
  final konum = RegExp(r'^-?\d{1,2}(\.\d+)?\s*,\s*-?\d{1,3}(\.\d+)?$').hasMatch(a);
  final hedef = konum ? a.replaceAll(' ', '') : [ad.trim(), a].where((x) => x.isNotEmpty).join(', ');
  return Uri.https('www.google.com', '/maps/dir/', {'api': '1', 'destination': hedef, 'travelmode': 'driving'});
}

Future<void> yolTarifiAc(BuildContext context, String ad, String adres) => _ac(context, yolTarifiAdresi(ad, adres));
