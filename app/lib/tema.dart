import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'api.dart';
import 'metinler.dart';

/// Uygulamanın renkleri. Ana renk ve vurgu kulübün logosundan gelir; diğer tonlar ana renkten türetilir.
class Renk {
  static Color ana = mavi;

  /// Renkli kartların üstündeki sayı ve halkalar; koyu zeminde okunacak kadar açıktır.
  static Color vurgu = Colors.white;

  static void kulupRenkleri(Color a, Color v) {
    ana = _koyult(a, 0.185);
    final isik = ana.computeLuminance() + 0.05;
    vurgu = (v.computeLuminance() + 0.05) / isik >= 3 ? v : Color.lerp(ana, Colors.white, 0.88)!;
  }

  static void varsayilan() => kulupRenkleri(mavi, Colors.white);

  /// Üstüne beyaz yazı yazılabilsin diye açık renkleri koyulaştırır.
  static Color _koyult(Color c, double sinir) {
    var h = HSLColor.fromColor(c);
    for (var i = 0; i < 40 && h.toColor().computeLuminance() > sinir; i++) {
      h = h.withLightness((h.lightness - 0.02).clamp(0, 1));
    }
    return h.toColor();
  }

  static Color _ton(double kat, double enCok) {
    final h = HSLColor.fromColor(ana);
    return h.withLightness((h.lightness * kat).clamp(0.08, enCok)).toColor();
  }

  static Color get ust => _ton(0.68, 0.3);
  static Color get parlak => _ton(1.5, 0.52);

  /// Renkli kartların geçişi: solda koyu, sağ altta parlak.
  static List<Color> get gecis => [ust, _ton(1.1, 0.42), parlak];
  static Color get zemin => Color.lerp(ana, Colors.white, 0.965)!;
  static Color get bolum => Color.lerp(ana, Colors.white, 0.95)!;
  static Color get cizgi => Color.lerp(ana, Colors.white, 0.83)!;
  static Color get soluk => Color.lerp(ana, Colors.white, 0.91)!;

  static const mavi = Color(0xFF167BB2);
  static const yazi = Color(0xFF14303A);
  static const gri = Color(0xFF48606A);
  static const panelYazi = Color(0xE6FFFFFF);
  static const yesil = Color(0xFF23782A);
  static const kirmizi = Color(0xFFC02626);
  static const turuncu = Color(0xFFD9891E);
  static const koyuTuruncu = Color(0xFFA85500);
  static const yesilZemin = Color(0xFFE4F5E6);
  static const kirmiziZemin = Color(0xFFFDE7E7);
  static const turuncuZemin = Color(0xFFFFF0DA);
  static const griZemin = Color(0xFFEDF2F4);
}

ThemeData temaOlustur(Color ana) {
  final kenar = OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: Renk.cizgi, width: 1.2));
  final duz = RoundedRectangleBorder(borderRadius: BorderRadius.circular(16));
  return ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(seedColor: ana, primary: ana, surface: Colors.white),
    scaffoldBackgroundColor: Renk.zemin,
    appBarTheme: AppBarTheme(
      backgroundColor: Renk.zemin,
      foregroundColor: Renk.yazi,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      systemOverlayStyle: SystemUiOverlayStyle.dark,
      iconTheme: IconThemeData(color: ana),
      titleTextStyle: const TextStyle(color: Renk.yazi, fontSize: 22, fontWeight: FontWeight.w900),
    ),
    bottomSheetTheme: const BottomSheetThemeData(backgroundColor: Colors.white, surfaceTintColor: Colors.transparent),
    dialogTheme: DialogThemeData(backgroundColor: Colors.white, surfaceTintColor: Colors.transparent, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24))),
    popupMenuTheme: PopupMenuThemeData(color: Colors.white, surfaceTintColor: Colors.transparent, shape: duz),
    listTileTheme: ListTileThemeData(iconColor: ana),
    inputDecorationTheme: InputDecorationTheme(filled: true, fillColor: Colors.white, prefixIconColor: ana, border: kenar, enabledBorder: kenar),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(minimumSize: const Size(64, 50), shape: duz, textStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
    ),
  );
}

/// Beyaz, yuvarlak köşeli kart: ince renkli çizgi ve kulüp renginde hafif gölge.
class Kart extends StatelessWidget {
  const Kart({super.key, required this.child, this.onTap, this.padding = const EdgeInsets.all(14), this.renk = Colors.white, this.kenar});
  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsets padding;
  final Color renk;
  final Color? kenar;
  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(22), boxShadow: [BoxShadow(color: Renk.ana.withValues(alpha: 0.10), blurRadius: 16, offset: const Offset(0, 6))]),
      child: Material(
        color: renk,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22), side: BorderSide(color: kenar ?? Renk.cizgi, width: 1.2)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(onTap: onTap, child: Padding(padding: padding, child: child)),
      ),
    );
  }
}

/// Kulüp renginde geçişli kart; arkasında branşın sahası çizilidir. İçindeki yazılar beyazdır.
class RenkliKart extends StatelessWidget {
  const RenkliKart({super.key, required this.brans, required this.child, this.onTap, this.padding = const EdgeInsets.all(18), this.yaricap = 26});
  final String brans;
  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsets padding;
  final double yaricap;
  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(yaricap), boxShadow: [BoxShadow(color: Renk.ana.withValues(alpha: 0.24), blurRadius: 22, offset: const Offset(0, 10))]),
      child: Material(
        borderRadius: BorderRadius.circular(yaricap),
        clipBehavior: Clip.antiAlias,
        child: Ink(
          decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, stops: const [0, 0.62, 1], colors: Renk.gecis)),
          child: InkWell(
            onTap: onTap,
            child: CustomPaint(painter: BransDeseni(brans), child: SizedBox(width: double.infinity, child: Padding(padding: padding, child: child))),
          ),
        ),
      ),
    );
  }
}

/// Renkli, köşeli simge rozeti.
class SimgeRozeti extends StatelessWidget {
  const SimgeRozeti(this.simge, {super.key, this.boyut = 44, this.renk});
  final IconData simge;
  final double boyut;
  final Color? renk;
  @override
  Widget build(BuildContext context) {
    final r = renk ?? Renk.ana;
    return Container(
      width: boyut,
      height: boyut,
      decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color.lerp(r, Colors.white, 0.22)!, r]), borderRadius: BorderRadius.circular(boyut * 0.3)),
      child: Icon(simge, color: Colors.white, size: boyut * 0.56),
    );
  }
}

/// Sayfanın açık renkli üst bölümü; sağında branşın sahası çok soluk çizilidir.
class UstBolum extends StatelessWidget {
  const UstBolum({super.key, required this.child, this.brans = ''});
  final Widget child;
  final String brans;
  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      color: Renk.zemin,
      child: ClipRect(
        child: CustomPaint(
          painter: BransDeseni(brans, renk: Renk.ana.withValues(alpha: 0.10)),
          child: SafeArea(bottom: false, child: Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 12), child: child)),
        ),
      ),
    );
  }
}

/// Branşın sahasını ince çizgilerle çizer.
class BransDeseni extends CustomPainter {
  BransDeseni(this.brans, {this.renk = const Color(0x2EFFFFFF)});
  final String brans;
  final Color renk;
  @override
  void paint(Canvas canvas, Size s) {
    final c = Paint()
      ..color = renk
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    final w = s.width;
    final h = s.height;
    // Çizim yüksek kartlarda büyüyüp dağılmasın diye en çok 190 birimlik bir alana sığar ve sağ üstte durur.
    final k = math.min(h, 190.0);
    canvas
      ..save()
      ..clipRect(Offset.zero & s);
    Rect kutu(double sag, double ust, double en, double boy) => Rect.fromLTWH(w - k * (sag + en), k * ust, k * en, k * boy);
    void daire(double sag, double y, double r) => canvas.drawCircle(Offset(w - k * sag, k * y), k * r, c);
    void cizgi(double s1, double y1, double s2, double y2) => canvas.drawLine(Offset(w - k * s1, k * y1), Offset(w - k * s2, k * y2), c);
    switch (brans) {
      case 'football':
        canvas.drawRect(kutu(-0.05, 0.12, 0.5, 0.76), c);
        canvas.drawRect(kutu(-0.05, 0.32, 0.22, 0.36), c);
        canvas.drawArc(Rect.fromCircle(center: Offset(w - k * 0.33, k * 0.5), radius: k * 0.22), math.pi * 0.68, math.pi * 0.64, false, c);
        daire(1.25, 0.5, 0.3);
        cizgi(1.25, 0, 1.25, 1);
      case 'basketball':
        daire(0, 0.5, 0.86);
        canvas.drawRect(kutu(-0.05, 0.28, 0.55, 0.44), c);
        daire(0.5, 0.5, 0.22);
        daire(0.1, 0.5, 0.07);
      case 'volleyball':
        for (var i = 0; i < 9; i++) {
          cizgi(i * 0.13, 0.2, i * 0.13, 0.72);
        }
        for (var j = 0; j < 5; j++) {
          cizgi(0, 0.2 + j * 0.13, 1.04, 0.2 + j * 0.13);
        }
        cizgi(1.04, 0.08, 1.04, 1);
      case 'handball':
        canvas.drawArc(Rect.fromCircle(center: Offset(w, k * 0.5), radius: k * 0.52), math.pi / 2, math.pi, false, c);
        for (var i = 0; i < 12; i++) {
          canvas.drawArc(Rect.fromCircle(center: Offset(w, k * 0.5), radius: k * 0.8), math.pi / 2 + i * math.pi / 12, math.pi / 22, false, c);
        }
        canvas.drawRect(kutu(-0.05, 0.36, 0.13, 0.28), c);
      case 'swimming':
        for (var j = 0; j < 6; j++) {
          final y = k * (0.12 + j * 0.17);
          final yol = Path()..moveTo(w - k * 1.5, y);
          for (var x = 1.5; x > -0.2; x -= 0.24) {
            yol
              ..quadraticBezierTo(w - k * (x - 0.06), y - 8, w - k * (x - 0.12), y)
              ..quadraticBezierTo(w - k * (x - 0.18), y + 8, w - k * (x - 0.24), y);
          }
          canvas.drawPath(yol, c);
        }
      case 'tennis' || 'badminton':
        final dar = brans == 'badminton' ? 0.07 : 0.12;
        canvas.drawRect(kutu(-0.05, 0.12, 1.2, 0.76), c);
        cizgi(-0.05, 0.12 + dar, 1.15, 0.12 + dar);
        cizgi(-0.05, 0.88 - dar, 1.15, 0.88 - dar);
        cizgi(0.75, 0.12 + dar, 0.75, 0.88 - dar);
        cizgi(-0.05, 0.5, 0.75, 0.5);
        cizgi(0.2, 0.04, 0.2, 0.96);
      case 'tabletennis':
        canvas.drawRect(kutu(0.1, 0.2, 1.05, 0.58), c);
        cizgi(0.1, 0.49, 1.15, 0.49);
        cizgi(0.62, 0.12, 0.62, 0.86);
        daire(1.3, 0.3, 0.06);
      case 'taekwondo' || 'karate' || 'judo':
        for (final r in const [0.9, 0.62, 0.34]) {
          canvas.drawRect(Rect.fromCenter(center: Offset(w - k * 0.45, k * 0.5), width: k * r, height: k * r), c);
        }
        cizgi(0.52, 0.5, 0.38, 0.5);
      case 'boxing':
        canvas.drawRect(kutu(0.02, 0.1, 0.8, 0.8), c);
        for (final r in const [0.07, 0.12]) {
          canvas.drawRect(kutu(0.02 + r, 0.1 + r, 0.8 - r * 2, 0.8 - r * 2), c);
        }
        daire(0.42, 0.5, 0.13);
      case 'wrestling':
        for (final r in const [0.46, 0.36, 0.1]) {
          daire(0.45, 0.5, r);
        }
      case 'gymnastics':
        for (final x in const [0.3, 0.75]) {
          cizgi(x, 0, x, 0.5);
          daire(x, 0.62, 0.12);
        }
      case 'athletics':
        for (var i = 0; i < 6; i++) {
          canvas.drawRRect(RRect.fromRectAndRadius(kutu(-0.5, 0.06 + i * 0.075, 1.75 - i * 0.1, 0.88 - i * 0.15), Radius.circular(k * (0.44 - i * 0.07))), c);
        }
      case 'archery':
        for (var i = 1; i < 6; i++) {
          daire(0.42, 0.5, i * 0.1);
        }
      case 'cycling':
        for (final x in const [0.3, 1.0]) {
          daire(x, 0.6, 0.28);
          for (var a = 0; a < 6; a++) {
            final u = a * math.pi / 6;
            canvas.drawLine(Offset(w - k * x - k * 0.28 * math.cos(u), k * 0.6 - k * 0.28 * math.sin(u)), Offset(w - k * x + k * 0.28 * math.cos(u), k * 0.6 + k * 0.28 * math.sin(u)), c);
          }
        }
      default:
        daire(0.14, 0.5, 0.52);
        daire(0.14, 0.5, 0.9);
        cizgi(0.14, 0, 0.14, 1);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(BransDeseni eski) => eski.brans != brans || eski.renk != renk;
}

/// Branşın simgesi: kartların köşesinde büyük ve soluk, listelerde küçük kullanılır.
IconData bransSimgesi(String brans) => switch (brans) {
      'football' => Icons.sports_soccer,
      'basketball' => Icons.sports_basketball,
      'volleyball' => Icons.sports_volleyball,
      'handball' => Icons.sports_handball,
      'swimming' => Icons.pool,
      'tennis' || 'tabletennis' || 'badminton' => Icons.sports_tennis,
      'taekwondo' || 'karate' || 'judo' => Icons.sports_martial_arts,
      'boxing' => Icons.sports_mma,
      'wrestling' => Icons.sports_kabaddi,
      'gymnastics' => Icons.sports_gymnastics,
      'athletics' => Icons.directions_run,
      'archery' => Icons.gps_fixed,
      'cycling' => Icons.directions_bike,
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
        if (renkler == null) Positioned.fill(child: CustomPaint(painter: BransDeseni(brans))),
        if (renkler != null) Positioned(right: -simgeBoyutu * 0.24, bottom: -simgeBoyutu * 0.28, child: Icon(bransSimgesi(brans), size: simgeBoyutu, color: const Color(0x24FFFFFF))),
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
      if (Navigator.canPop(context)) IconButton(onPressed: () => Navigator.pop(context), icon: Icon(Icons.arrow_back, color: Renk.ana), tooltip: M.geri),
      Expanded(child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(metin, maxLines: 1, style: const TextStyle(color: Renk.yazi, fontSize: 26, fontWeight: FontWeight.w900)))),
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
    final yazi = Row(children: [
      Container(width: 5, height: 21, decoration: BoxDecoration(color: Renk.ana, borderRadius: BorderRadius.circular(3))),
      const SizedBox(width: 9),
      Expanded(child: Text(metin, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: Renk.ana, letterSpacing: 0.2))),
    ]);
    if (tumu == null) return Padding(padding: const EdgeInsets.fromLTRB(2, 18, 2, 10), child: yazi);
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 10, 0, 2),
      child: Row(children: [
        Expanded(child: yazi),
        TextButton(onPressed: tumu, child: const Text(M.tumu, style: TextStyle(fontWeight: FontWeight.w700))),
      ]),
    );
  }
}

/// Büyük sayı ve altında adı olan küçük kart.
class SayiKutusu extends StatelessWidget {
  const SayiKutusu({super.key, required this.sayi, required this.etiket, required this.simge, this.renk, this.onTap});
  final String sayi;
  final String etiket;
  final IconData simge;
  final Color? renk;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Kart(
        onTap: onTap,
        padding: const EdgeInsets.fromLTRB(12, 11, 8, 11),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(simge, size: 20, color: renk ?? Renk.ana),
          const SizedBox(height: 4),
          FittedBox(fit: BoxFit.scaleDown, child: Text(sayi, style: TextStyle(color: renk ?? Renk.yazi, fontSize: 26, height: 1.1, fontWeight: FontWeight.w900))),
          FittedBox(fit: BoxFit.scaleDown, child: Text(etiket, style: const TextStyle(color: Renk.gri, fontSize: 12, fontWeight: FontWeight.w700))),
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
    final logolu = api.kulup['logo_v'] != null;
    final harf = Center(child: Text(basHarfler('${api.kulup['name'] ?? ''}'), style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: boyut * 0.36)));
    return Container(
      width: boyut,
      height: boyut,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(color: logolu ? Colors.white : null, gradient: logolu ? null : LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Renk.parlak, Renk.ana, Renk.ust]), borderRadius: BorderRadius.circular(boyut * 0.28)),
      child: !logolu
          ? harf
          : Image.network(api.logoAdresi(), headers: api.yetkiBasliklari, fit: BoxFit.contain, gaplessPlayback: true, errorBuilder: (_, __, ___) => harf),
    );
  }
}

/// Üst bölüm, yenilenebilir liste ve isteğe bağlı alt düğmeden oluşan sayfa düzeni.
class Sayfa extends StatelessWidget {
  const Sayfa({super.key, required this.api, required this.baslik, required this.cocuklar, this.dugme, this.ustEk, this.ustDuz = false, this.alt, this.mesgul = false, this.hata, this.yenile, this.kaydirma});
  final Api api;
  final String baslik;
  final List<Widget> cocuklar;
  final Widget? dugme;
  final Widget? ustEk;

  /// Üst içerik renkli kart yerine beyaz kartta gösterilir.
  final bool ustDuz;
  final Widget? alt;
  final bool mesgul;
  final String? hata;
  final Future<void> Function()? yenile;
  final ScrollController? kaydirma;
  @override
  Widget build(BuildContext context) {
    final liste = ListView(controller: kaydirma, physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.fromLTRB(16, 6, 16, 28), children: [
      if (ustEk != null) Padding(padding: const EdgeInsets.only(bottom: 18), child: ustDuz ? Kart(child: ustEk!) : RenkliKart(brans: '${api.brans['key'] ?? ''}', child: ustEk!)),
      if (hata != null) Padding(padding: const EdgeInsets.all(8), child: Text(hata!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
      ...cocuklar,
    ]);
    return Material(
      color: Renk.zemin,
      child: Column(children: [
        UstBolum(
          brans: '${api.brans['key'] ?? ''}',
          child: SayfaBasligi(baslik, dugme: dugme),
        ),
        SizedBox(height: 3, child: mesgul ? LinearProgressIndicator(minHeight: 3, color: Renk.ana) : null),
        Expanded(child: yenile == null ? liste : RefreshIndicator(onRefresh: yenile!, child: liste)),
        if (alt != null) Container(width: double.infinity, decoration: BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: Renk.cizgi))), child: SafeArea(top: false, child: Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 12), child: alt))),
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

/// Üst bölümdeki ekleme düğmesi.
class EkleDugmesi extends StatelessWidget {
  const EkleDugmesi(this.metin, {super.key, required this.onPressed});
  final String metin;
  final VoidCallback? onPressed;
  @override
  Widget build(BuildContext context) => FilledButton.icon(
        onPressed: onPressed,
        style: FilledButton.styleFrom(minimumSize: const Size(48, 46), padding: const EdgeInsets.symmetric(horizontal: 14)),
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
              shape: StadiumBorder(side: koyuZemin ? BorderSide.none : BorderSide(color: e.key == secili ? Renk.ana : Renk.cizgi, width: 1.2)),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => sec(e.key),
                child: Container(
                  constraints: const BoxConstraints(minHeight: 44, minWidth: 60),
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Text(e.value, style: TextStyle(fontWeight: FontWeight.w700, color: e.key == secili ? (koyuZemin ? Renk.ust : Colors.white) : (koyuZemin ? Colors.white : Renk.gri))),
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
        Icon(simge, size: 88, color: Color.lerp(Renk.ana, Colors.white, 0.6)),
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
    'excused': (Icons.event_note, Color(0xFF3E7FB0)),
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

/// Simge ve yanında bilgi: saat, saha, hoca gibi.
class BilgiSatiri extends StatelessWidget {
  const BilgiSatiri(this.simge, this.metin, {super.key, this.renk});
  final IconData simge;
  final String metin;
  final Color? renk;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(children: [
          Icon(simge, size: 18, color: renk ?? Renk.ana),
          const SizedBox(width: 7),
          Expanded(child: Text(metin, style: TextStyle(color: renk ?? Renk.gri, fontWeight: FontWeight.w600, height: 1.25))),
        ]),
      );
}

/// Takvim yaprağı: üstte ay, altta gün.
class TakvimYapragi extends StatelessWidget {
  const TakvimYapragi({super.key, required this.tarih, this.renk});
  final String tarih;
  final Color? renk;
  @override
  Widget build(BuildContext context) {
    final d = DateTime.tryParse(tarih);
    if (d == null) return const SizedBox.shrink();
    return ExcludeSemantics(
      child: MediaQuery.withNoTextScaling(
        child: Container(
          width: 56,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: Color.lerp(renk ?? Renk.ana, Colors.white, 0.7)!, width: 1.3)),
          child: Column(children: [
            Container(width: double.infinity, color: renk ?? Renk.ana, padding: const EdgeInsets.symmetric(vertical: 3), child: Text(M.aylarKisa[d.month - 1], textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w800))),
            Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: Text('${d.day}', style: const TextStyle(color: Renk.yazi, fontSize: 24, height: 1.1, fontWeight: FontWeight.w900))),
          ]),
        ),
      ),
    );
  }
}
