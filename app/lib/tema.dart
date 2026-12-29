import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'api.dart';
import 'metinler.dart';

class Renk {
  /// Kulübün kendi renkleri; giriş sonrası kulüp ayarından gelir.
  static Color ana = mavi;
  static Color ust = lacivert;
  static void kulupRenkleri(Color a, Color u) {
    ana = _koyult(a, 0.24);
    ust = _koyult(u, 0.09);
  }

  /// Üstüne beyaz yazı yazılabilsin diye açık renkleri koyulaştırır.
  static Color _koyult(Color c, double sinir) {
    var r = c;
    for (var i = 0; i < 20 && r.computeLuminance() > sinir; i++) {
      r = Color.lerp(r, Colors.black, 0.12)!;
    }
    return r;
  }

  static List<Color> get gecis => [Color.lerp(ana, Colors.white, 0.12)!, Color.lerp(ana, ust, 0.55)!, ust];
  static const lacivert = Color(0xFF121F3C);
  static const panel = Color(0xFF22335C);
  static void varsayilan() {
    ana = mavi;
    ust = lacivert;
  }

  static const mavi = Color(0xFF167BB2);
  static const turuncu = Color(0xFFF5A623);
  static const zemin = Color(0xFFF3F6FB);
  static const gri = Color(0xFF4A5878);
  static const acikMavi = Color(0xFFB9C7E0);
  static const yesil = Color(0xFF1E8E52);
  static const kirmizi = Color(0xFFC93A3A);
  static const soluk = Color(0xFFEEF2F8);
}

ThemeData temaOlustur(Color ana) {
  return ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(seedColor: ana, primary: ana),
    scaffoldBackgroundColor: Renk.zemin,
    appBarTheme: AppBarTheme(backgroundColor: Renk.ust, foregroundColor: Colors.white, elevation: 0, centerTitle: false),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(backgroundColor: Renk.turuncu, foregroundColor: Renk.lacivert),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Color(0xFFD5DDEA))),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Color(0xFFD5DDEA))),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(minimumSize: const Size(64, 50), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)), textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
    ),
  );
}

/// Beyaz, yuvarlak köşeli kart.
class Kart extends StatelessWidget {
  const Kart({super.key, required this.child, this.onTap, this.padding = const EdgeInsets.all(14), this.renk = Colors.white});
  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsets padding;
  final Color renk;
  @override
  Widget build(BuildContext context) {
    return Material(
      color: renk,
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: InkWell(onTap: onTap, child: Padding(padding: padding, child: child)),
    );
  }
}

/// Lacivert, altı yuvarlak üst bölüm; arkasında branşa özel saha deseni.
class UstBolum extends StatelessWidget {
  const UstBolum({super.key, required this.child, this.brans = ''});
  final Widget child;
  final String brans;
  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(28)),
      child: Container(
        decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Renk.ust, Renk.ust, Color.lerp(Renk.ust, Renk.ana, 0.55)!])),
        child: CustomPaint(
          painter: BransDeseni(brans),
          child: SafeArea(bottom: false, child: Padding(padding: const EdgeInsets.fromLTRB(20, 16, 20, 20), child: child)),
        ),
      ),
    );
  }
}

/// Üst bölümün arkasına branşın sahasını ince çizgilerle çizer.
class BransDeseni extends CustomPainter {
  BransDeseni(this.brans);
  final String brans;
  @override
  void paint(Canvas canvas, Size s) {
    final cizgi = Paint()
      ..color = const Color(0x1FFFFFFF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    final w = s.width;
    final h = s.height;
    switch (brans) {
      case 'football':
        canvas.drawLine(Offset(w * 0.72, 0), Offset(w * 0.72, h), cizgi);
        canvas.drawCircle(Offset(w * 0.72, h * 0.5), h * 0.32, cizgi);
        canvas.drawRect(Rect.fromLTWH(w - w * 0.12, h * 0.25, w * 0.12, h * 0.5), cizgi);
        break;
      case 'basketball':
        canvas.drawArc(Rect.fromCircle(center: Offset(w, h * 0.5), radius: h * 0.62), math.pi / 2, math.pi, false, cizgi);
        canvas.drawRect(Rect.fromLTWH(w - w * 0.22, h * 0.3, w * 0.22, h * 0.4), cizgi);
        canvas.drawCircle(Offset(w - w * 0.22, h * 0.5), h * 0.2, cizgi);
        break;
      case 'volleyball':
        for (var i = 0; i < 6; i++) {
          canvas.drawLine(Offset(w * 0.6 + i * w * 0.08, h * 0.15), Offset(w * 0.6 + i * w * 0.08, h * 0.75), cizgi);
        }
        for (var j = 0; j < 4; j++) {
          canvas.drawLine(Offset(w * 0.6, h * 0.15 + j * h * 0.2), Offset(w, h * 0.15 + j * h * 0.2), cizgi);
        }
        break;
      case 'swimming':
        for (var j = 0; j < 4; j++) {
          final yol = Path()..moveTo(w * 0.45, h * (0.25 + j * 0.2));
          for (var x = 0.45; x < 1.05; x += 0.1) {
            yol.quadraticBezierTo(w * (x + 0.025), h * (0.25 + j * 0.2) - 8, w * (x + 0.05), h * (0.25 + j * 0.2));
            yol.quadraticBezierTo(w * (x + 0.075), h * (0.25 + j * 0.2) + 8, w * (x + 0.1), h * (0.25 + j * 0.2));
          }
          canvas.drawPath(yol, cizgi);
        }
        break;
      case 'tennis':
        canvas.drawRect(Rect.fromLTWH(w * 0.58, h * 0.18, w * 0.5, h * 0.64), cizgi);
        canvas.drawLine(Offset(w * 0.58, h * 0.5), Offset(w, h * 0.5), cizgi);
        canvas.drawLine(Offset(w * 0.8, h * 0.18), Offset(w * 0.8, h * 0.82), cizgi);
        break;
      default:
        canvas.drawCircle(Offset(w * 0.9, h * 0.2), h * 0.45, cizgi);
        canvas.drawCircle(Offset(w * 0.75, h * 0.95), h * 0.3, cizgi);
    }
  }

  @override
  bool shouldRepaint(BransDeseni eski) => eski.brans != brans;
}

/// Branşın simgesi: kartların köşesinde büyük ve soluk, listelerde küçük kullanılır.
IconData bransSimgesi(String brans) => switch (brans) {
      'football' => Icons.sports_soccer,
      'basketball' => Icons.sports_basketball,
      'volleyball' => Icons.sports_volleyball,
      'swimming' => Icons.pool,
      'tennis' => Icons.sports_tennis,
      _ => Icons.emoji_events,
    };

/// Renk geçişli zemin ve köşesinde büyük branş simgesi.
class BransZemini extends StatelessWidget {
  const BransZemini({super.key, required this.brans, required this.child, this.renkler, this.simgeBoyutu = 190});
  final String brans;
  final Widget child;
  final List<Color>? renkler;
  final double simgeBoyutu;
  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: renkler ?? Renk.gecis)),
      child: Stack(children: [
        Positioned(right: -simgeBoyutu * 0.24, bottom: -simgeBoyutu * 0.28, child: Icon(bransSimgesi(brans), size: simgeBoyutu, color: const Color(0x24FFFFFF))),
        child,
      ]),
    );
  }
}

/// Üst bölümdeki büyük sayfa başlığı; sayfa başka bir sayfanın üstünde açıldıysa geri düğmesi gösterir.
class SayfaBasligi extends StatelessWidget {
  const SayfaBasligi(this.metin, {super.key, this.dugme});
  final String metin;
  final Widget? dugme;
  @override
  Widget build(BuildContext context) {
    return Row(children: [
      if (Navigator.canPop(context)) IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.arrow_back, color: Colors.white), tooltip: M.geri),
      Expanded(child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(metin, maxLines: 1, style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w800)))),
      const SizedBox(width: 8),
      if (dugme != null) dugme!,
    ]);
  }
}

String basHarfler(String ad) {
  final p = ad.trim().split(RegExp(r'\s+')).where((x) => x.isNotEmpty).toList();
  if (p.isEmpty) return '?';
  final ilk = p.first.substring(0, 1);
  final son = p.length > 1 ? p.last.substring(0, 1) : '';
  return (ilk + son).toUpperCase();
}

/// Sporcunun fotoğrafı; yoksa renkli zeminde baş harfleri.
class Avatar extends StatelessWidget {
  const Avatar({super.key, required this.api, required this.id, required this.ad, this.surum, this.boyut = 44, this.forma, this.sporcu = false});
  final Api api;
  final dynamic id;
  final String ad;
  final dynamic surum;
  final double boyut;
  final dynamic forma;

  /// Sporcunun fotoğrafı yoksa büyük boylarda kulüp renginde formalı figür çizilir.
  final bool sporcu;
  static const _renkler = [Renk.mavi, Color(0xFF1F3A7A), Color(0xFFC77700), Color(0xFF0F5C8A), Color(0xFF7A3FA0), Color(0xFF1E8E52)];
  @override
  Widget build(BuildContext context) {
    final Widget harf = sporcu && boyut >= 60
        ? ClipOval(child: SizedBox(width: boyut, height: boyut, child: CustomPaint(painter: FormaFiguru(forma: forma == null ? '' : '$forma', ana: Renk.ana, ust: Renk.ust))))
        : Container(
      width: boyut,
      height: boyut,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: _renkler[ad.hashCode.abs() % _renkler.length], shape: BoxShape.circle),
      child: Text(basHarfler(ad), style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: boyut * 0.36)),
    );
    if (surum == null || '$surum'.isEmpty) return harf;
    return ClipOval(
      child: Image.network(
        api.fotoAdresi(id, surum),
        headers: api.yetkiBasliklari,
        width: boyut,
        height: boyut,
        fit: BoxFit.cover,
        gaplessPlayback: true,
        errorBuilder: (_, __, ___) => harf,
      ),
    );
  }
}

/// Bölüm başlığı; istenirse sağında "tümünü gör" bağlantısı.
class Baslik extends StatelessWidget {
  const Baslik(this.metin, {super.key, this.tumu});
  final String metin;
  final VoidCallback? tumu;
  @override
  Widget build(BuildContext context) {
    final yazi = Text(metin, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: Renk.lacivert));
    if (tumu == null) return Padding(padding: const EdgeInsets.fromLTRB(4, 14, 4, 8), child: yazi);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 6, 0, 0),
      child: Row(children: [
        Expanded(child: yazi),
        TextButton(onPressed: tumu, child: const Text(M.tumu, style: TextStyle(fontWeight: FontWeight.w700))),
      ]),
    );
  }
}

/// Üst bölümdeki küçük sayı kutusu.
class SayiKutusu extends StatelessWidget {
  const SayiKutusu({super.key, required this.sayi, required this.etiket, this.renk = Colors.white});
  final String sayi;
  final String etiket;
  final Color renk;
  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: const Color(0x24FFFFFF), borderRadius: BorderRadius.circular(16)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(sayi, style: TextStyle(color: renk, fontSize: 24, fontWeight: FontWeight.w800)),
          Text(etiket, style: const TextStyle(color: Renk.acikMavi, fontSize: 12)),
        ]),
      ),
    );
  }
}

/// Fotoğrafı olmayan sporcu için kulüp renginde, forma numaralı figür. Gerçek bir kişiyi göstermez.
class FormaFiguru extends CustomPainter {
  const FormaFiguru({required this.forma, required this.ana, required this.ust});
  final String forma;
  final Color ana;
  final Color ust;
  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width;
    final h = s.height;
    final m = math.min(w, h * 1.05);
    canvas.drawRect(Offset.zero & s, Paint()..shader = LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color.lerp(ana, Colors.white, 0.62)!, Color.lerp(ana, Colors.white, 0.18)!]).createShader(Offset.zero & s));
    canvas.drawCircle(Offset(w * 0.5, h * 0.42), m * 0.46, Paint()..color = const Color(0x22FFFFFF));
    final cx = w / 2;
    final ten = Paint()..color = Color.lerp(ana, Colors.white, 0.86)!;
    canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(cx, h * 0.5), width: m * 0.17, height: m * 0.2), Radius.circular(m * 0.06)), ten);
    canvas.drawCircle(Offset(cx, h * 0.31), m * 0.16, ten);
    final ty = h * 0.53;
    final govde = Path()
      ..moveTo(cx - m * 0.11, ty)
      ..quadraticBezierTo(cx, ty + m * 0.1, cx + m * 0.11, ty)
      ..quadraticBezierTo(cx + m * 0.36, ty + m * 0.04, cx + m * 0.42, h + 2)
      ..lineTo(cx - m * 0.42, h + 2)
      ..quadraticBezierTo(cx - m * 0.36, ty + m * 0.04, cx - m * 0.11, ty)
      ..close();
    canvas.drawPath(govde, Paint()..color = ana);
    canvas.save();
    canvas.clipPath(govde);
    final serit = Paint()..color = const Color(0x33FFFFFF);
    canvas.drawRect(Rect.fromLTWH(cx - m * 0.31, ty, m * 0.05, h), serit);
    canvas.drawRect(Rect.fromLTWH(cx + m * 0.26, ty, m * 0.05, h), serit);
    canvas.restore();
    if (forma.isEmpty) return;
    final yazi = TextPainter(text: TextSpan(text: forma, style: TextStyle(fontFamily: 'Roboto', color: Colors.white, fontWeight: FontWeight.w900, fontSize: m * 0.2)), textDirection: TextDirection.ltr)..layout();
    yazi.paint(canvas, Offset(cx - yazi.width / 2, ty + m * 0.13));
  }

  @override
  bool shouldRepaint(FormaFiguru e) => e.forma != forma || e.ana != ana || e.ust != ust;
}

/// Kulübün logosu; yoksa baş harfleri.
class KulupArmasi extends StatelessWidget {
  const KulupArmasi({super.key, required this.api, this.boyut = 52});
  final Api api;
  final double boyut;
  @override
  Widget build(BuildContext context) {
    final harf = Center(child: Text(basHarfler('${api.kulup['name'] ?? ''}'), style: TextStyle(color: Renk.ust, fontWeight: FontWeight.w900, fontSize: boyut * 0.36)));
    return Container(
      width: boyut,
      height: boyut,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(boyut * 0.3)),
      child: api.kulup['logo_v'] == null
          ? harf
          : Image.network(api.logoAdresi(), headers: api.yetkiBasliklari, fit: BoxFit.contain, gaplessPlayback: true, errorBuilder: (_, __, ___) => harf),
    );
  }
}

/// Üst bölüm, yenilenebilir liste ve isteğe bağlı alt düğmeden oluşan sayfa düzeni.
class Sayfa extends StatelessWidget {
  const Sayfa({super.key, required this.api, required this.baslik, required this.cocuklar, this.dugme, this.ustEk, this.alt, this.mesgul = false, this.hata, this.yenile, this.kaydirma});
  final Api api;
  final String baslik;
  final List<Widget> cocuklar;
  final Widget? dugme;
  final Widget? ustEk;
  final Widget? alt;
  final bool mesgul;
  final String? hata;
  final Future<void> Function()? yenile;
  final ScrollController? kaydirma;
  @override
  Widget build(BuildContext context) {
    final liste = ListView(controller: kaydirma, physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.fromLTRB(16, 16, 16, 28), children: [
      if (hata != null) Padding(padding: const EdgeInsets.all(8), child: Text(hata!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
      ...cocuklar,
    ]);
    return Material(
      color: Renk.zemin,
      child: Column(children: [
        UstBolum(
          brans: '${api.brans['key'] ?? ''}',
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [SayfaBasligi(baslik, dugme: dugme), if (ustEk != null) Padding(padding: const EdgeInsets.only(top: 14), child: ustEk)]),
        ),
        SizedBox(height: 3, child: mesgul ? LinearProgressIndicator(minHeight: 3, color: Renk.ana) : null),
        Expanded(child: yenile == null ? liste : RefreshIndicator(onRefresh: yenile!, child: liste)),
        if (alt != null) Container(width: double.infinity, color: Colors.white, child: SafeArea(top: false, child: Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 12), child: alt))),
      ]),
    );
  }
}

/// Sunucudan tek yanıt yükleyen sayfaların ortak durumu. Geç gelen eski yanıtı yok sayar.
mixin Yukleyici<T extends StatefulWidget> on State<T> {
  Json veri = {};
  bool mesgul = true;
  String? hata;
  int _sira = 0;
  Future<Json> getir();

  @override
  void initState() {
    super.initState();
    yukle();
  }

  Future<void> yukle() async {
    final sira = ++_sira;
    setState(() {
      mesgul = true;
      hata = null;
    });
    try {
      final d = await getir();
      if (mounted && sira == _sira) setState(() => veri = d);
    } catch (e) {
      if (mounted && sira == _sira) setState(() => hata = e.toString());
    } finally {
      if (mounted && sira == _sira) setState(() => mesgul = false);
    }
  }

  Future<void> git(Widget sayfa) async {
    await Navigator.push(context, MaterialPageRoute<void>(builder: (_) => sayfa));
    if (mounted) await yukle();
  }
}

/// Üst bölümdeki turuncu ekleme düğmesi.
class EkleDugmesi extends StatelessWidget {
  const EkleDugmesi(this.metin, {super.key, required this.onPressed});
  final String metin;
  final VoidCallback? onPressed;
  @override
  Widget build(BuildContext context) => FilledButton.icon(
        onPressed: onPressed,
        style: FilledButton.styleFrom(backgroundColor: Renk.turuncu, foregroundColor: Renk.lacivert, minimumSize: const Size(48, 46), padding: const EdgeInsets.symmetric(horizontal: 14)),
        icon: const Icon(Icons.add),
        label: Text(metin),
      );
}

/// Üst bölümde ya da sayfada tek seçimli yuvarlak düğmeler.
class Secenekler extends StatelessWidget {
  const Secenekler({super.key, required this.secenekler, required this.secili, required this.sec, this.koyuZemin = true});
  final Map<String, String> secenekler;
  final String secili;
  final void Function(String) sec;
  final bool koyuZemin;
  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(children: [
        for (final e in secenekler.entries)
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Material(
              color: e.key == secili ? (koyuZemin ? Colors.white : Renk.ana) : (koyuZemin ? const Color(0x24FFFFFF) : Colors.white),
              borderRadius: BorderRadius.circular(999),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => sec(e.key),
                child: Container(
                  constraints: const BoxConstraints(minHeight: 44, minWidth: 60),
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Text(e.value, style: TextStyle(fontWeight: FontWeight.w700, color: e.key == secili ? (koyuZemin ? Renk.lacivert : Colors.white) : (koyuZemin ? Colors.white : Renk.gri))),
                ),
              ),
            ),
          ),
      ]),
    );
  }
}

/// Ay seçici: önceki ve sonraki ay düğmeleri. [ay] "2026-12" biçimindedir.
class AySecici extends StatelessWidget {
  const AySecici({super.key, required this.ay, required this.sec, this.ileri = 0});
  final String ay;
  final void Function(String) sec;

  /// İçinde bulunulan aydan kaç ay ilerisi seçilebilir.
  final int ileri;
  @override
  Widget build(BuildContext context) {
    final b = DateTime.now();
    final son = ayKaydir('${b.year}-${b.month.toString().padLeft(2, '0')}', ileri);
    return Container(
      decoration: BoxDecoration(color: const Color(0x24FFFFFF), borderRadius: BorderRadius.circular(999)),
      child: Row(children: [
        IconButton(onPressed: () => sec(ayKaydir(ay, -1)), icon: const Icon(Icons.chevron_left, color: Colors.white), tooltip: M.oncekiAy),
        Expanded(child: Text(ayAdi(ay), textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 17))),
        IconButton(onPressed: ay.compareTo(son) >= 0 ? null : () => sec(ayKaydir(ay, 1)), icon: const Icon(Icons.chevron_right), color: Colors.white, disabledColor: const Color(0x55FFFFFF), tooltip: M.sonrakiAy),
      ]),
    );
  }
}

String ayKaydir(String ay, int n) {
  final p = ay.split('-');
  final d = DateTime(int.parse(p[0]), int.parse(p[1]) + n);
  return '${d.year}-${d.month.toString().padLeft(2, '0')}';
}

String ayAdi(String ay) {
  final p = ay.split('-');
  return p.length < 2 ? ay : '${M.aylar[int.parse(p[1]) - 1]} ${p[0]}';
}

/// Liste boşken gösterilen büyük simge ve açıklama.
class BosDurum extends StatelessWidget {
  const BosDurum({super.key, required this.simge, required this.metin});
  final IconData simge;
  final String metin;
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 56, horizontal: 24),
      child: Column(children: [
        Icon(simge, size: 88, color: const Color(0xFFB9CDE3)),
        const SizedBox(height: 14),
        Text(metin, textAlign: TextAlign.center, style: const TextStyle(color: Renk.gri, fontSize: 16, fontWeight: FontWeight.w600)),
      ]),
    );
  }
}

/// Yoklama durumunun renkli, simgeli küçük rozeti.
class DurumRozeti extends StatelessWidget {
  const DurumRozeti({super.key, required this.durum, this.boyut = 26});
  final String durum;
  final double boyut;
  static const gorunum = {
    'present': (Icons.check, Renk.yesil),
    'late': (Icons.schedule, Color(0xFFB87100)),
    'excused': (Icons.event_note, Renk.mavi),
    'absent': (Icons.close, Renk.kirmizi),
  };
  @override
  Widget build(BuildContext context) {
    final (simge, renk) = gorunum[durum] ?? (Icons.remove, Renk.gri);
    return Semantics(
      label: M.yoklamaDurumlari[durum] ?? durum,
      child: Container(width: boyut, height: boyut, decoration: BoxDecoration(color: renk, borderRadius: BorderRadius.circular(boyut * 0.32)), child: Icon(simge, size: boyut * 0.66, color: Colors.white)),
    );
  }
}

Color katilimRengi(dynamic oran) {
  final o = int.tryParse('$oran');
  if (o == null) return const Color(0xFFB5BFD0);
  if (o >= 80) return Renk.yesil;
  if (o >= 60) return Renk.turuncu;
  return Renk.kirmizi;
}
