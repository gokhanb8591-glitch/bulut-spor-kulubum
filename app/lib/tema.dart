import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'api.dart';
import 'metinler.dart';

class Renk {
  static const lacivert = Color(0xFF121F3C);
  static const panel = Color(0xFF22335C);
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
    appBarTheme: const AppBarTheme(backgroundColor: Renk.lacivert, foregroundColor: Colors.white, elevation: 0, centerTitle: false),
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
        color: Renk.lacivert,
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
  const BransZemini({super.key, required this.brans, required this.child, this.renkler = const [Color(0xFF1C93D2), Color(0xFF14508F), Renk.lacivert], this.simgeBoyutu = 190});
  final String brans;
  final Widget child;
  final List<Color> renkler;
  final double simgeBoyutu;
  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: renkler)),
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
      Expanded(child: Text(metin, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w800))),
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
  const Avatar({super.key, required this.api, required this.id, required this.ad, this.surum, this.boyut = 44});
  final Api api;
  final dynamic id;
  final String ad;
  final dynamic surum;
  final double boyut;
  static const _renkler = [Renk.mavi, Color(0xFF1F3A7A), Color(0xFFC77700), Color(0xFF0F5C8A), Color(0xFF7A3FA0), Color(0xFF1E8E52)];
  @override
  Widget build(BuildContext context) {
    final harf = Container(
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
        decoration: BoxDecoration(color: Renk.panel, borderRadius: BorderRadius.circular(16)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(sayi, style: TextStyle(color: renk, fontSize: 24, fontWeight: FontWeight.w800)),
          Text(etiket, style: const TextStyle(color: Renk.acikMavi, fontSize: 12)),
        ]),
      ),
    );
  }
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

Color katilimRengi(dynamic oran) {
  final o = int.tryParse('$oran');
  if (o == null) return const Color(0xFFB5BFD0);
  if (o >= 80) return Renk.yesil;
  if (o >= 60) return Renk.turuncu;
  return Renk.kirmizi;
}
