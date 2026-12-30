import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:pdfrx/pdfrx.dart';
import 'package:xml/xml.dart';

import 'form.dart' show kucukHarf, tarihYaz;

/// Kulübün Excel, CSV ya da PDF listesini telefonda okur ve sporcu satırlarına çevirir. Dosya sunucuya gönderilmez.
class ListeHatasi implements Exception {
  const ListeHatasi(this.mesaj);
  final String mesaj;
  @override
  String toString() => mesaj;
}

/// Listeden okunan bir çocuk. Kaydetmeden önce ekranda düzeltilebilir.
class ListeSatiri {
  String ad;
  String dogum;

  /// Listede yalnız doğum yılı yazıyordu; gün ve ay 1 Ocak sayıldı.
  bool yalnizYil;
  String grup;
  String forma;
  String mevki;
  String veli;
  String telefon;
  ListeSatiri({this.ad = '', this.dogum = '', this.yalnizYil = false, this.grup = '', this.forma = '', this.mevki = '', this.veli = '', this.telefon = ''});
}

/// "U-14", "u 14" ve "U14" aynı gruptur.
String grupAnahtari(String s) => kucukHarf(s).replaceAll(RegExp(r'[\s\-_.]+'), '');

final _yasGrubu = RegExp(r'^u\s*-?\s*\d{1,2}([\s-]?[a-zçğıöşü])?$', caseSensitive: false);

/// 12.05.2012, 12/5/12, 2012-05-12, 12 Mayıs 2012, Excel gün sayısı ya da yalnız yıl. Okunamazsa boş döner.
(String, bool) tarihCoz(String ham) {
  var s = ham.trim().split(RegExp(r'[T ]\d{1,2}:')).first.trim();
  final sayi = double.tryParse(s);
  if (sayi != null) {
    if (sayi == sayi.roundToDouble() && sayi >= 1940 && sayi <= DateTime.now().year) return ('${sayi.toInt()}-01-01', true);
    if (sayi > 14600 && sayi < 60000) return (tarihYaz(DateTime(1899, 12, 30 + sayi.floor())), false);
    return ('', false);
  }
  const aylar = ['oca', 'şub', 'mar', 'nis', 'may', 'haz', 'tem', 'ağu', 'eyl', 'eki', 'kas', 'ara'];
  int? g, a, y;
  final yazili = RegExp(r'^(\d{1,2})[\s.]+([a-zçğıöşü]+)[\s.]+(\d{4})$').firstMatch(kucukHarf(s));
  final ters = RegExp(r'^(\d{4})[-./](\d{1,2})[-./](\d{1,2})$').firstMatch(s);
  final duz = RegExp(r'^(\d{1,2})\s*[-./]\s*(\d{1,2})\s*[-./]\s*(\d{4}|\d{2})$').firstMatch(s);
  if (yazili != null) {
    g = int.parse(yazili[1]!);
    a = aylar.indexWhere((x) => yazili[2]!.startsWith(x)) + 1;
    y = int.parse(yazili[3]!);
  } else if (ters != null) {
    (y, a, g) = (int.parse(ters[1]!), int.parse(ters[2]!), int.parse(ters[3]!));
  } else if (duz != null) {
    (g, a, y) = (int.parse(duz[1]!), int.parse(duz[2]!), int.parse(duz[3]!));
    if (y < 100) y += y <= DateTime.now().year % 100 ? 2000 : 1900;
  }
  if (g == null || a == null || y == null || a < 1 || a > 12) return ('', false);
  final d = DateTime(y, a, g);
  // 31.02 gibi olmayan gün başka aya kaymasın.
  if (d.day != g || d.month != a || y < 1940 || d.isAfter(DateTime.now())) return ('', false);
  return (tarihYaz(d), false);
}

/// Cep telefonu; Excel'in 5.55E+09 diye yazdığını da çözer. Telefon değilse boş döner.
String telefonCoz(String ham) {
  final n = RegExp(r'^\d+(\.\d+)?([eE]\+?\d+)?$').hasMatch(ham.trim()) ? double.tryParse(ham.trim()) : null;
  var s = (n != null ? n.toStringAsFixed(0) : ham).replaceAll(RegExp(r'\D'), '');
  if (s.startsWith('0090')) s = s.substring(4);
  if (s.length == 12 && s.startsWith('90')) s = s.substring(2);
  if (s.length == 11 && s.startsWith('0')) s = s.substring(1);
  return s.length == 10 && !s.startsWith('0') ? s : '';
}

/// Baştan sona büyük harfle yazılmış adı düzeltir: "ALİ YILDIZ" yerine "Ali Yıldız".
String adDuzelt(String ham) {
  final s = ham.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (s != s.replaceAll('i', 'İ').replaceAll('ı', 'I').toUpperCase()) return s;
  return s.split(' ').map((k) => k.isEmpty ? k : k.substring(0, 1) + kucukHarf(k.substring(1))).join(' ');
}

String _tamSayi(String s) => double.tryParse(s) == null ? s.replaceAll(RegExp(r'\D'), '') : double.parse(s).toStringAsFixed(0);

/// Başlık hücresinin hangi bilgi olduğunu söyler; tanımadığını atlar.
String? _sutun(String ham) {
  final s = kucukHarf(ham).replaceAll(RegExp(r'[^a-zçğıöşü ]'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
  if (s.isEmpty || s.length > 40) return null;
  bool v(String k) => s.contains(k);
  final kelimeler = s.split(' ').toSet();
  if (v('tc') && !v('takım') || v('kimlik')) return null;
  if (v('tel') || v('gsm') || kelimeler.contains('cep')) return v('sporcu') || v('öğrenci') || v('oyuncu') ? null : 'telefon';
  if (v('veli') || v('anne') || v('baba') || v('ebeveyn')) return 'veli';
  if (v('doğum') && !v('yer') || v('d tarih') || s == 'dt' || s == 'd t' || s == 'yaş yılı') return 'dogum';
  if (v('grup') || v('grub') || v('kategori') || v('takım') || v('yaş gr')) return 'grup';
  if (v('forma') || v('sırt')) return 'forma';
  if (v('mevki') || v('pozisyon')) return 'mevki';
  if (v('soyad') || v('soyisim')) return kelimeler.any((k) => k == 'ad' || k == 'adı' || k == 'isim' || k == 'adi') || s.startsWith('adsoyad') || s.startsWith('adısoyadı') ? 'ad' : 'soyad';
  if (kelimeler.any((k) => const {'ad', 'adı', 'adi', 'isim', 'ismi'}.contains(k)) || const {'sporcu', 'sporcular', 'öğrenci', 'oyuncu', 'oyuncular', 'futbolcu'}.contains(s)) return 'ad';
  return null;
}

final _harfliAd = RegExp(r"^[A-Za-zÇĞİIÖŞÜçğıöşüâîû.' ]{3,}$");

/// Tablo satırlarını sporculara çevirir. Başlık varsa sütun adlarına, yoksa hücrelerin içeriğine bakar.
/// [gruplar] kulüpte açık grupların adıdır; başlıksız listede grubu tanımaya yarar.
List<ListeSatiri> satirlariCoz(List<List<String>> tablo, {List<String> gruplar = const []}) {
  final bilinen = {for (final g in gruplar) grupAnahtari(g)};
  bool grupMu(String s) => _yasGrubu.hasMatch(s.trim()) || bilinen.contains(grupAnahtari(s));
  Map<int, String>? sutunlar;
  var baslik = -1;
  for (var i = 0; i < tablo.length && i < 20 && sutunlar == null; i++) {
    final m = <int, String>{};
    for (final (j, h) in tablo[i].indexed) {
      final s = _sutun(h);
      if (s != null && !m.containsValue(s)) m[j] = s;
    }
    final yazi = tablo[i].where((h) => h.trim().isNotEmpty).length;
    if (m.containsValue('ad') && (m.length > 1 || yazi == 1)) (sutunlar, baslik) = (m, i);
  }
  final sonuc = <ListeSatiri>[];
  var bolum = '';
  // Başlığın üstünde tek başına yazan "U14" bütün listenin grubudur.
  for (final r in tablo.take(baslik < 0 ? 0 : baslik)) {
    final dolu = r.where((h) => h.trim().isNotEmpty).toList();
    if (dolu.length == 1 && grupMu(dolu.first)) bolum = dolu.first.trim();
  }
  for (final (i, ham) in tablo.indexed) {
    if (i <= baslik) continue;
    final r = [for (final h in ham) h.replaceAll(RegExp(r'\s+'), ' ').trim()];
    final dolu = r.where((h) => h.isNotEmpty).toList();
    if (dolu.isEmpty) continue;
    if (dolu.length == 1 && grupMu(dolu.first)) {
      bolum = dolu.first;
      continue;
    }
    final s = ListeSatiri();
    final basliklar = sutunlar;
    if (basliklar != null) {
      // Sayfa başında yinelenen başlık satırı.
      if (basliklar.entries.where((e) => e.key < r.length && _sutun(r[e.key]) == e.value).length > 1) continue;
      String al(String ad) => [for (final e in basliklar.entries) if (e.value == ad && e.key < r.length) r[e.key]].join(' ').trim();
      s.ad = [al('ad'), al('soyad')].where((x) => x.isNotEmpty).join(' ');
      final (gun, yil) = tarihCoz(al('dogum'));
      s
        ..dogum = gun
        ..yalnizYil = yil;
      s.grup = al('grup');
      s.forma = _tamSayi(al('forma'));
      s.mevki = al('mevki');
      s.veli = al('veli');
      s.telefon = telefonCoz(al('telefon'));
      if (s.ad.isEmpty || !RegExp('[A-Za-zÇĞİIÖŞÜçğıöşü]').hasMatch(s.ad)) continue;
      // Tablonun altındaki "Toplam: 24" gibi satırlar.
      if (s.dogum.isEmpty && RegExp(r'^toplam\b').hasMatch(kucukHarf(s.ad))) continue;
    } else {
      for (final h in dolu) {
        final (t, yil) = tarihCoz(h);
        if (s.dogum.isEmpty && t.isNotEmpty) {
          s
            ..dogum = t
            ..yalnizYil = yil;
        } else if (s.telefon.isEmpty && telefonCoz(h).isNotEmpty) {
          s.telefon = telefonCoz(h);
        } else if (s.grup.isEmpty && grupMu(h)) {
          s.grup = h;
        } else if (_harfliAd.hasMatch(h)) {
          if (s.ad.isEmpty) {
            s.ad = h;
          } else if (!s.ad.contains(' ') && !h.contains(' ')) {
            s.ad = '${s.ad} $h';
          } else if (s.veli.isEmpty) {
            s.veli = h;
          }
        }
      }
      // Başlıksız listede tarihi ya da telefonu olmayan satır sporcu sayılmaz; başlık ve not satırları karışmasın.
      if (s.ad.isEmpty || (s.dogum.isEmpty && s.telefon.isEmpty)) continue;
    }
    s.ad = adDuzelt(s.ad);
    s.veli = adDuzelt(s.veli);
    if (s.grup.isEmpty) s.grup = bolum;
    sonuc.add(s);
  }
  return sonuc;
}

/// Excel dosyasının sporcu bulunan ilk sayfası.
List<List<String>> xlsxOku(Uint8List bayt, {bool Function(List<List<String>>)? uygun}) {
  final Archive zip;
  try {
    zip = ZipDecoder().decodeBytes(bayt);
  } catch (_) {
    throw const ListeHatasi('Bu dosya Excel dosyası gibi açılamadı. Excel\'de "Farklı kaydet" ile .xlsx olarak kaydedip yeniden deneyin.');
  }
  XmlDocument? oku(String ad) {
    final f = zip.findFile(ad);
    if (f == null) return null;
    if (f.size > 40 * 1024 * 1024) throw const ListeHatasi('Dosya çok büyük.');
    return XmlDocument.parse(utf8.decode(f.readBytes() ?? const [], allowMalformed: true));
  }

  String metin(XmlElement e) => e.descendantElements.where((x) => x.localName == 't' && (x.parent is! XmlElement || (x.parent! as XmlElement).localName != 'rPh')).map((x) => x.innerText).join();
  final ortak = [for (final si in oku('xl/sharedStrings.xml')?.rootElement.childElements ?? const <XmlElement>[]) metin(si)];
  final sayfalar = [for (final f in zip.files) if (RegExp(r'^xl/worksheets/sheet\d+\.xml$').hasMatch(f.name)) f.name]..sort((a, b) => int.parse(RegExp(r'(\d+)\.xml').firstMatch(a)![1]!).compareTo(int.parse(RegExp(r'(\d+)\.xml').firstMatch(b)![1]!)));
  if (sayfalar.isEmpty) throw const ListeHatasi('Bu dosyada Excel sayfası bulunamadı. Listeyi .xlsx olarak kaydedip yeniden deneyin.');
  List<List<String>> ilk = [];
  for (final ad in sayfalar) {
    final tablo = <List<String>>[];
    for (final row in oku(ad)!.rootElement.descendantElements.where((e) => e.localName == 'row')) {
      final satir = <String>[];
      for (final c in row.childElements.where((e) => e.localName == 'c')) {
        var sutun = 0;
        for (final k in RegExp('[A-Z]+').stringMatch(c.getAttribute('r') ?? '')?.codeUnits ?? const <int>[]) {
          sutun = sutun * 26 + k - 64;
        }
        if (sutun > 200) break;
        while (sutun > 0 && satir.length < sutun - 1) {
          satir.add('');
        }
        final v = c.childElements.where((e) => e.localName == 'v').firstOrNull?.innerText ?? '';
        satir.add(switch (c.getAttribute('t')) {
          's' => int.tryParse(v) != null && int.parse(v) < ortak.length ? ortak[int.parse(v)] : '',
          'inlineStr' => metin(c),
          'e' => '',
          _ => v,
        });
      }
      tablo.add(satir);
      if (tablo.length > 5000) break;
    }
    if (uygun == null ? tablo.isNotEmpty : uygun(tablo)) return tablo;
    if (ilk.isEmpty) ilk = tablo;
  }
  return ilk;
}

List<List<String>> csvOku(Uint8List bayt) {
  String s;
  try {
    s = utf8.decode(bayt);
  } catch (_) {
    // Türkçe Excel'in eski CSV'si Windows-1254 yazar.
    const tr = {0xD0: 'Ğ', 0xDD: 'İ', 0xDE: 'Ş', 0xF0: 'ğ', 0xFD: 'ı', 0xFE: 'ş'};
    s = bayt.map((b) => tr[b] ?? String.fromCharCode(b)).join();
  }
  s = s.replaceFirst('\uFEFF', '');
  final ilk = s.split('\n').take(5).join();
  final ayrac = [';', '\t', ','].reduce((a, b) => a.allMatches(ilk).length >= b.allMatches(ilk).length ? a : b);
  final tablo = <List<String>>[[]];
  final h = StringBuffer();
  var tirnak = false;
  for (var i = 0; i < s.length; i++) {
    final c = s[i];
    if (tirnak) {
      if (c == '"' && i + 1 < s.length && s[i + 1] == '"') {
        h.write('"');
        i++;
      } else if (c == '"') {
        tirnak = false;
      } else {
        h.write(c);
      }
    } else if (c == '"' && h.isEmpty) {
      tirnak = true;
    } else if (c == ayrac || c == '\n') {
      tablo.last.add(h.toString());
      h.clear();
      if (c == '\n') tablo.add([]);
    } else if (c != '\r') {
      h.write(c);
    }
  }
  tablo.last.add(h.toString());
  return tablo;
}

/// PDF'teki bir kelime: yeri ve yüksekliği. Yukarı yön büyüyen y'dir.
class Kelime {
  const Kelime(this.yazi, this.sol, this.sag, this.alt, this.ust);
  final String yazi;
  final double sol, sag, alt, ust;
}

class _Hucre {
  _Hucre(this.yazi, this.sol, this.sag);
  String yazi;
  double sol, sag;
}

/// Sayfadaki kelimeleri satırlara ve hücrelere böler, hücreleri başlığın sütunlarına dizer.
List<List<String>> kelimelerdenTablo(List<List<Kelime>> sayfalar) {
  final satirlar = <List<_Hucre>>[];
  for (final sayfa in sayfalar) {
    final kelimeler = [...sayfa]..sort((a, b) => ((b.ust + b.alt) - (a.ust + a.alt)).sign.toInt());
    final gruplar = <List<Kelime>>[];
    for (final h in kelimeler) {
      final orta = (h.ust + h.alt) / 2;
      final son = gruplar.isEmpty ? null : gruplar.last;
      if (son != null) {
        final (a, u) = (son.map((x) => x.alt).reduce((p, q) => p < q ? p : q), son.map((x) => x.ust).reduce((p, q) => p > q ? p : q));
        if (orta > a && orta < u) {
          son.add(h);
          continue;
        }
      }
      gruplar.add([h]);
    }
    for (final g in gruplar) {
      g.sort((a, b) => a.sol.compareTo(b.sol));
      final boy = g.map((h) => h.ust - h.alt).reduce((a, b) => a > b ? a : b);
      final hucreler = <_Hucre>[];
      for (final h in g) {
        final ara = hucreler.isEmpty ? double.infinity : h.sol - hucreler.last.sag;
        if (ara > boy * 0.7) {
          hucreler.add(_Hucre(h.yazi, h.sol, h.sag));
        } else {
          hucreler.last
            ..yazi += ' ${h.yazi}'
            ..sag = h.sag;
        }
      }
      satirlar.add(hucreler);
    }
  }
  final baslik = satirlar.take(20).where((s) => s.map((h) => _sutun(h.yazi)).toSet().containsAll(['ad']) && s.where((h) => _sutun(h.yazi) != null).length > 1).firstOrNull;
  if (baslik == null) return [for (final s in satirlar) [for (final h in s) h.yazi]];
  // Boş hücre sonraki bilgiyi kaydırmasın: her hücre en yakın başlığın sütununa yazılır.
  double uzaklik(_Hucre h, _Hucre b) => h.sag < b.sol ? b.sol - h.sag : (h.sol > b.sag ? h.sol - b.sag : 0);
  return [
    for (final s in satirlar)
      if (s.length == 1)
        [for (var i = 0; i < baslik.length; i++) i == [for (final (j, b) in baslik.indexed) (uzaklik(s.first, b), j)].reduce((a, b) => a.$1 <= b.$1 ? a : b).$2 ? s.first.yazi : '']
      else
        () {
          final r = List.filled(baslik.length, '');
          for (final h in s) {
            var en = 0;
            for (var j = 1; j < baslik.length; j++) {
              final (yeni, eski) = (uzaklik(h, baslik[j]), uzaklik(h, baslik[en]));
              if (yeni < eski || (yeni == eski && (h.sol - baslik[j].sol).abs() < (h.sol - baslik[en].sol).abs())) en = j;
            }
            r[en] = '${r[en]} ${h.yazi}'.trim();
          }
          return r;
        }()
  ];
}

Future<List<List<String>>> pdfOku(Uint8List bayt) async {
  final PdfDocument belge;
  try {
    await pdfrxFlutterInitialize();
    belge = await PdfDocument.openData(bayt);
  } catch (_) {
    throw const ListeHatasi('PDF açılamadı. Dosya şifreliyse şifresiz halini seçin ya da Excel ile yükleyin.');
  }
  try {
    final sayfalar = <List<Kelime>>[];
    for (final p in belge.pages.take(40)) {
      final t = await (await p.ensureLoaded()).loadText();
      if (t == null) continue;
      sayfalar.add([
        // Aralıklar harfler arasına PDF okuyucusunun koyduğu boşluklardır; harfin kendi genişliği yanıltır.
        for (final m in RegExp(r'\S+').allMatches(t.fullText))
          if (t.charRects.skip(m.start).take(m.end - m.start).where((r) => r.right > r.left).toList() case final k when k.isNotEmpty)
            Kelime(m[0]!, k.map((r) => r.left).reduce(min), k.map((r) => r.right).reduce(max), k.map((r) => r.bottom).reduce(min), k.map((r) => r.top).reduce(max)),
      ]);
    }
    if (sayfalar.every((s) => s.length < 2)) throw const ListeHatasi('Bu PDF fotoğraf olarak taranmış, içindeki yazı okunamıyor. Listenin Excel halini yükleyin ya da sporcuları elle ekleyin.');
    return kelimelerdenTablo(sayfalar);
  } finally {
    await belge.dispose();
  }
}

Future<List<ListeSatiri>> listeOku(String dosyaAdi, Uint8List bayt, {List<String> gruplar = const []}) async {
  final ad = dosyaAdi.toLowerCase();
  // Bazı telefonlar dosya adını vermez; türü içindeki ilk işaretten anlaşılır.
  bool basi(List<int> b) => bayt.length > b.length && [for (var i = 0; i < b.length; i++) bayt[i] == b[i]].every((x) => x);
  final List<List<String>> tablo;
  if (basi(const [0x25, 0x50, 0x44, 0x46])) {
    tablo = await pdfOku(bayt);
  } else if (basi(const [0x50, 0x4B])) {
    tablo = xlsxOku(bayt, uygun: (t) => satirlariCoz(t, gruplar: gruplar).isNotEmpty);
  } else if (basi(const [0xD0, 0xCF, 0x11, 0xE0])) {
    throw const ListeHatasi('Bu dosya eski Excel biçiminde (.xls). Excel\'de "Farklı kaydet" ile .xlsx olarak kaydedip yeniden deneyin.');
  } else if (ad.endsWith('.csv') || ad.endsWith('.txt') || !bayt.take(400).contains(0)) {
    tablo = csvOku(bayt);
  } else {
    throw const ListeHatasi('Bu dosya türü okunamıyor. Excel (.xlsx) ya da PDF seçin.');
  }
  final satirlar = satirlariCoz(tablo, gruplar: gruplar);
  if (satirlar.isEmpty) throw const ListeHatasi('Listede sporcu bulunamadı. İlk satırda "Ad Soyad", "Doğum Tarihi" ve "Grup" başlıkları olsun ya da hazır şablonu kullanın.');
  return satirlar;
}
