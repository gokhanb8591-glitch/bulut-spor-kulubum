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

  /// Renkli kartların geçişi: iki yakın ton, sert geçiş yok.
  static List<Color> get gecis => [_ton(1.06, 0.4), _ton(0.78, 0.33)];
  static Color get zemin => Color.lerp(ana, const Color(0xFFF7F8FA), 0.982)!;
  static Color get bolum => Color.lerp(ana, const Color(0xFFF7F8FA), 0.975)!;
  static Color get cizgi => Color.lerp(ana, const Color(0xFFEBEDF1), 0.95)!;
  static Color get soluk => acik(ana, 0.9);

  /// Rengin çok açık tonu. Lacivert gibi koyu renkler griye dönmesin diye önce canlandırılır.
  static Color acik(Color c, double beyaz) {
    final h = HSLColor.fromColor(c);
    final canli = h.lightness < 0.42 && h.saturation > 0.12 ? h.withLightness(0.5).withSaturation((h.saturation * 1.5).clamp(0, 0.85)).toColor() : c;
    return Color.lerp(canli, Colors.white, beyaz)!;
  }

  /// Görselin üstündeki yazının okunması için alttan gelen koyuluk.
  static Color get perde => Color.lerp(ana, const Color(0xFF05080F), 0.72)!;

  static const mavi = Color(0xFF167BB2);
  static const yazi = Color(0xFF171D29);
  static const gri = Color(0xFF626C7C);
  static const panelYazi = Color(0xE6FFFFFF);
  static const yesil = Color(0xFF1C7C4A);
  static const kirmizi = Color(0xFFC7343A);
  static const turuncu = Color(0xFFD9891E);
  static const koyuTuruncu = Color(0xFFA85500);
  static const yesilZemin = Color(0xFFE9F6EF);
  static const kirmiziZemin = Color(0xFFFCEEEE);
  static const turuncuZemin = Color(0xFFFFF5E6);
  static const griZemin = Color(0xFFF0F2F5);
}

ThemeData temaOlustur(Color ana) {
  final kenar = OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: Renk.cizgi));
  final duz = RoundedRectangleBorder(borderRadius: BorderRadius.circular(14));
  const dugmeYazi = TextStyle(fontFamily: 'Jakarta', fontWeight: FontWeight.w600, fontSize: 14.5);
  return ThemeData(
    useMaterial3: true,
    fontFamily: 'Jakarta',
    colorScheme: ColorScheme.fromSeed(seedColor: ana, primary: ana, surface: Colors.white, error: Renk.kirmizi),
    scaffoldBackgroundColor: Renk.zemin,
    dividerTheme: DividerThemeData(color: Renk.cizgi, thickness: 1, space: 1),
    appBarTheme: AppBarTheme(
      backgroundColor: Renk.zemin,
      foregroundColor: Renk.yazi,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      systemOverlayStyle: SystemUiOverlayStyle.dark,
      iconTheme: const IconThemeData(color: Renk.yazi, size: 22),
      titleTextStyle: const TextStyle(fontFamily: 'Jakarta', color: Renk.yazi, fontSize: 19, fontWeight: FontWeight.w700, letterSpacing: -0.3),
    ),
    bottomSheetTheme: const BottomSheetThemeData(backgroundColor: Colors.white, surfaceTintColor: Colors.transparent, shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26)))),
    dialogTheme: DialogThemeData(backgroundColor: Colors.white, surfaceTintColor: Colors.transparent, titleTextStyle: const TextStyle(fontFamily: 'Jakarta', color: Renk.yazi, fontSize: 18, fontWeight: FontWeight.w700), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24))),
    popupMenuTheme: PopupMenuThemeData(color: Colors.white, surfaceTintColor: Colors.transparent, elevation: 6, shadowColor: const Color(0x33101828), shape: duz),
    listTileTheme: ListTileThemeData(iconColor: ana, titleTextStyle: const TextStyle(fontFamily: 'Jakarta', color: Renk.yazi, fontSize: 14.5, fontWeight: FontWeight.w600), subtitleTextStyle: const TextStyle(fontFamily: 'Jakarta', color: Renk.gri, fontSize: 12.5, height: 1.4)),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      prefixIconColor: Renk.gri,
      hintStyle: const TextStyle(color: Renk.gri, fontSize: 14.5, fontWeight: FontWeight.w400),
      labelStyle: const TextStyle(color: Renk.gri, fontSize: 14.5, fontWeight: FontWeight.w400),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
      border: kenar,
      enabledBorder: kenar,
    ),
    textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(textStyle: dugmeYazi.copyWith(fontSize: 13.5))),
    outlinedButtonTheme: OutlinedButtonThemeData(style: OutlinedButton.styleFrom(textStyle: dugmeYazi, shape: duz, side: BorderSide(color: Renk.cizgi))),
    filledButtonTheme: FilledButtonThemeData(style: FilledButton.styleFrom(minimumSize: const Size(64, 48), iconSize: 20, shape: duz, textStyle: dugmeYazi)),
  );
}

/// Beyaz, yumuşak gölgeli kart. Çizgi yalnız [kenar] verilirse görünür.
class Kart extends StatelessWidget {
  const Kart({super.key, required this.child, this.onTap, this.padding = const EdgeInsets.all(16), this.renk = Colors.white, this.kenar});
  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsets padding;
  final Color renk;
  final Color? kenar;
  static const golge = [BoxShadow(color: Color(0x0D101828), blurRadius: 20, offset: Offset(0, 6)), BoxShadow(color: Color(0x08101828), blurRadius: 3, offset: Offset(0, 1))];
  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(20), boxShadow: golge),
      child: Material(
        color: renk,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: kenar == null ? BorderSide.none : BorderSide(color: kenar!, width: 1.4)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(onTap: onTap, child: Padding(padding: padding, child: child)),
      ),
    );
  }
}

/// Tek kartta alt alta satırlar; aralarında yalnız ince bir çizgi vardır.
class ListeKarti extends StatelessWidget {
  const ListeKarti({super.key, required this.satirlar, this.girinti = 70});
  final List<Widget> satirlar;

  /// Çizginin soldan başladığı yer; simge ya da fotoğrafın hizasını geçer.
  final double girinti;
  @override
  Widget build(BuildContext context) => Kart(
        padding: EdgeInsets.zero,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final (i, s) in satirlar.indexed) ...[if (i > 0) Divider(height: 1, indent: girinti), s],
        ]),
      );
}

/// Kulüp renginde kart; köşesinde yumuşak bir ışık, arkasında branşın sahası çizilidir. İçindeki yazılar beyazdır.
class RenkliKart extends StatelessWidget {
  const RenkliKart({super.key, required this.brans, required this.child, this.onTap, this.padding = const EdgeInsets.all(20), this.yaricap = 24});
  final String brans;
  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsets padding;
  final double yaricap;
  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(yaricap), boxShadow: [BoxShadow(color: Renk.ana.withValues(alpha: 0.20), blurRadius: 24, offset: const Offset(0, 10))]),
      child: Material(
        borderRadius: BorderRadius.circular(yaricap),
        clipBehavior: Clip.antiAlias,
        child: Ink(
          decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: Renk.gecis)),
          child: Ink(
            decoration: const BoxDecoration(gradient: RadialGradient(center: Alignment(0.9, -1.1), radius: 1.1, colors: [Color(0x2EFFFFFF), Color(0x00FFFFFF)])),
            child: InkWell(
              onTap: onTap,
              child: CustomPaint(painter: BransDeseni(brans), child: SizedBox(width: double.infinity, child: Padding(padding: padding, child: child))),
            ),
          ),
        ),
      ),
    );
  }
}

/// Soluk zeminli küçük simge.
class SimgeRozeti extends StatelessWidget {
  const SimgeRozeti(this.simge, {super.key, this.boyut = 42, this.renk, this.dolu = false});
  final IconData simge;
  final double boyut;
  final Color? renk;

  /// Kulüp renginin geçişiyle dolu, simgesi beyaz.
  final bool dolu;
  @override
  Widget build(BuildContext context) {
    final r = renk ?? Renk.ana;
    return Container(
      width: boyut,
      height: boyut,
      decoration: BoxDecoration(
        color: dolu ? null : Renk.acik(r, 0.9),
        gradient: dolu ? LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: Renk.gecis) : null,
        borderRadius: BorderRadius.circular(boyut * 0.32),
        boxShadow: dolu ? [BoxShadow(color: Renk.ana.withValues(alpha: 0.22), blurRadius: 10, offset: const Offset(0, 4))] : null,
      ),
      child: Icon(simge, color: dolu ? Colors.white : r, size: boyut * 0.5),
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
          painter: BransDeseni(brans, renk: Renk.ana.withValues(alpha: 0.055)),
          child: SafeArea(bottom: false, child: Padding(padding: const EdgeInsets.fromLTRB(20, 14, 16, 10), child: child)),
        ),
      ),
    );
  }
}

/// Branşın sahasını ince çizgilerle çizer.
class BransDeseni extends CustomPainter {
  BransDeseni(this.brans, {this.renk = const Color(0x21FFFFFF)});
  final String brans;
  final Color renk;
  @override
  void paint(Canvas canvas, Size s) {
    final c = Paint()
      ..color = renk
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3;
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
      'football' => Icons.sports_soccer_rounded,
      'basketball' => Icons.sports_basketball_rounded,
      'volleyball' => Icons.sports_volleyball_rounded,
      'handball' => Icons.sports_handball_rounded,
      'swimming' => Icons.pool_rounded,
      'tennis' || 'tabletennis' || 'badminton' => Icons.sports_tennis_rounded,
      'taekwondo' || 'karate' || 'judo' => Icons.sports_martial_arts_rounded,
      'boxing' => Icons.sports_mma_rounded,
      'wrestling' => Icons.sports_kabaddi_rounded,
      'gymnastics' => Icons.sports_gymnastics_rounded,
      'athletics' => Icons.directions_run_rounded,
      'archery' => Icons.gps_fixed_rounded,
      'cycling' => Icons.directions_bike_rounded,
      _ => Icons.emoji_events_rounded,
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
      if (Navigator.canPop(context)) IconButton(onPressed: () => Navigator.pop(context), icon: Icon(Icons.arrow_back_rounded, color: Renk.ana), tooltip: M.geri),
      Expanded(child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(metin, maxLines: 1, style: const TextStyle(color: Renk.yazi, fontSize: 25, letterSpacing: -0.6, fontWeight: FontWeight.w700)))),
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

/// Sporcunun fotoğrafı; yoksa kulüp renginin soluk tonunda baş harfleri.
class Avatar extends StatelessWidget {
  const Avatar({super.key, required this.api, required this.id, required this.ad, this.surum, this.boyut = 44});
  final Api api;
  final dynamic id;
  final String ad;
  final dynamic surum;
  final double boyut;
  @override
  Widget build(BuildContext context) {
    final harf = Container(
      width: boyut,
      height: boyut,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: Renk.acik(Renk.ana, 0.88), shape: BoxShape.circle),
      child: Text(basHarfler(ad), style: TextStyle(color: Renk.ana, fontWeight: FontWeight.w600, fontSize: boyut * 0.34)),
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
    final yazi = Text(metin, style: const TextStyle(fontSize: 17.5, letterSpacing: -0.4, fontWeight: FontWeight.w700, color: Renk.yazi));
    if (tumu == null) return Padding(padding: const EdgeInsets.fromLTRB(4, 24, 4, 12), child: yazi);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 14, 0, 2),
      child: Row(children: [Expanded(child: yazi), TextButton(onPressed: tumu, child: const Text(M.tumu))]),
    );
  }
}

/// Büyük sayı ve altında adı.
class SayiKutusu extends StatelessWidget {
  const SayiKutusu({super.key, required this.sayi, required this.etiket, this.renk, this.onTap});
  final String sayi;
  final String etiket;
  final Color? renk;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 16),
          child: Column(children: [
            FittedBox(fit: BoxFit.scaleDown, child: Text(sayi, style: TextStyle(color: renk ?? Renk.yazi, fontSize: 23, height: 1.15, letterSpacing: -0.6, fontWeight: FontWeight.w700))),
            const SizedBox(height: 3),
            FittedBox(fit: BoxFit.scaleDown, child: Text(etiket, style: const TextStyle(color: Renk.gri, fontSize: 12, fontWeight: FontWeight.w500))),
          ]),
        ),
      ),
    );
  }
}

/// Yan yana sayılar; aralarında ince çizgi vardır.
class SayiSeridi extends StatelessWidget {
  const SayiSeridi(this.kutular, {super.key});
  final List<SayiKutusu> kutular;
  @override
  Widget build(BuildContext context) => Kart(
        padding: EdgeInsets.zero,
        child: Row(children: [
          for (final (i, k) in kutular.indexed) ...[if (i > 0) Container(width: 1, height: 34, color: Renk.cizgi), k],
        ]),
      );
}

/// Fotoğrafı olmayan sporcunun kartı: branşın sahası üstünde forma numarası, numarası yoksa baş harfleri.
class FormaKarti extends StatelessWidget {
  const FormaKarti({super.key, required this.brans, required this.ad, this.forma, this.koyu = false});
  final String brans;
  final String ad;
  final dynamic forma;

  /// Üstüne beyaz yazı gelecek büyük görseller koyu çizilir.
  final bool koyu;
  static const _formali = {'football', 'basketball', 'volleyball', 'handball'};
  @override
  Widget build(BuildContext context) {
    final a = Renk.ana;
    return LayoutBuilder(
      builder: (_, o) => DecoratedBox(
        decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: koyu ? Renk.gecis : [Renk.acik(a, 0.93), Renk.acik(a, 0.78)])),
        child: CustomPaint(
          painter: BransDeseni(brans, renk: koyu ? const Color(0x24FFFFFF) : a.withValues(alpha: 0.13)),
          child: koyu && forma != null && _formali.contains(brans)
              ? Align(alignment: const Alignment(0, -0.62), child: Forma(numara: '$forma', kolsuz: brans == 'basketball', boyut: o.biggest.shortestSide * 0.5))
              : Align(
                  alignment: koyu ? const Alignment(0, -0.5) : Alignment.center,
                  child: Text('${forma ?? basHarfler(ad)}', textScaler: TextScaler.noScaling, style: TextStyle(color: koyu ? const Color(0x4DFFFFFF) : a, fontSize: o.biggest.shortestSide * (koyu ? 0.34 : 0.42), height: 1, letterSpacing: -2, fontWeight: FontWeight.w800)),
          ),
        ),
      ),
    );
  }
}

/// Kulüp renklerinde, sırtında numara yazan forma.
class Forma extends StatelessWidget {
  const Forma({super.key, required this.numara, required this.boyut, this.kolsuz = false});
  final String numara;
  final double boyut;
  final bool kolsuz;
  @override
  Widget build(BuildContext context) => SizedBox(
        width: boyut,
        height: boyut,
        child: CustomPaint(
          painter: _FormaCizimi(Renk.ana, Renk.vurgu, kolsuz),
          child: Align(
            alignment: const Alignment(0, 0.24),
            child: Text(numara, textScaler: TextScaler.noScaling, style: TextStyle(color: Renk.ana, fontSize: boyut * 0.4, height: 1, letterSpacing: -2, fontWeight: FontWeight.w800)),
          ),
        ),
      );
}

class _FormaCizimi extends CustomPainter {
  const _FormaCizimi(this.ana, this.vurgu, this.kolsuz);
  final Color ana;
  final Color vurgu;
  final bool kolsuz;
  @override
  void paint(Canvas canvas, Size s) {
    canvas
      ..save()
      ..scale(s.width / 100, s.height / 100);
    final yaka = kolsuz ? 13.0 : 8.0;
    final govde = Path();
    if (kolsuz) {
      govde
        ..moveTo(33, 6)
        ..quadraticBezierTo(50, 6 + yaka * 2, 67, 6)
        ..lineTo(76, 6)
        ..quadraticBezierTo(74, 30, 84, 38)
        ..lineTo(84, 90)
        ..quadraticBezierTo(50, 98, 16, 90)
        ..lineTo(16, 38)
        ..quadraticBezierTo(26, 30, 24, 6)
        ..close();
    } else {
      govde
        ..moveTo(36, 6)
        ..quadraticBezierTo(50, 6 + yaka * 2, 64, 6)
        ..lineTo(78, 12)
        ..lineTo(98, 34)
        ..lineTo(84, 47)
        ..lineTo(78, 41)
        ..lineTo(78, 91)
        ..quadraticBezierTo(50, 98, 22, 91)
        ..lineTo(22, 41)
        ..lineTo(16, 47)
        ..lineTo(2, 34)
        ..lineTo(22, 12)
        ..close();
    }
    final serit = Color.lerp(vurgu, ana, vurgu.computeLuminance() > 0.8 ? 0.35 : 0)!;
    canvas
      ..drawShadow(govde, const Color(0xFF000000), 6, false)
      ..drawPath(govde, Paint()..shader = const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFFFFFFFF), Color(0xFFDDE4EE)]).createShader(const Rect.fromLTWH(0, 0, 100, 100)))
      ..save()
      ..clipPath(govde);
    final c = Paint()
      ..color = serit
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7;
    // Yaka, kol ağızları ve etek ucu kulübün ikinci renginde.
    canvas.drawPath(Path()..moveTo(kolsuz ? 33 : 36, 6)..quadraticBezierTo(50, 6 + yaka * 2, kolsuz ? 67 : 64, 6), c);
    if (kolsuz) {
      canvas
        ..drawPath(Path()..moveTo(24, 6)..quadraticBezierTo(26, 30, 16, 38), c)
        ..drawPath(Path()..moveTo(76, 6)..quadraticBezierTo(74, 30, 84, 38), c);
    } else {
      canvas
        ..drawLine(const Offset(2, 34), const Offset(16, 47), c)
        ..drawLine(const Offset(98, 34), const Offset(84, 47), c);
    }
    canvas
      ..drawPath(Path()..moveTo(10, 89)..quadraticBezierTo(50, 97, 90, 89), c)
      ..restore()
      ..restore();
  }

  @override
  bool shouldRepaint(_FormaCizimi e) => e.ana != ana || e.vurgu != vurgu || e.kolsuz != kolsuz;
}

/// Kulübün logosu; yoksa baş harfleri.
class KulupArmasi extends StatelessWidget {
  const KulupArmasi({super.key, required this.api, this.boyut = 52, this.cerceve = false});
  final Api api;

  /// Renkli zeminde armanın belli olması için ince beyaz çerçeve.
  final bool cerceve;
  final double boyut;
  @override
  Widget build(BuildContext context) {
    final logolu = api.kulup['logo_v'] != null;
    final harf = Center(child: Text(basHarfler('${api.kulup['name'] ?? ''}'), style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: boyut * 0.36)));
    return Container(
      width: boyut,
      height: boyut,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(color: logolu ? Colors.white : null, gradient: logolu ? null : LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: Renk.gecis), borderRadius: BorderRadius.circular(boyut * 0.28), border: cerceve ? Border.all(color: logolu ? Colors.white : const Color(0x66FFFFFF), width: logolu ? 3 : 1.5) : null),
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
        style: FilledButton.styleFrom(minimumSize: const Size(48, 40), padding: const EdgeInsets.fromLTRB(12, 0, 16, 0), textStyle: const TextStyle(fontFamily: 'Jakarta', fontSize: 13.5, fontWeight: FontWeight.w600), shape: const StadiumBorder()),
        icon: const Icon(Icons.add_rounded, size: 19),
        label: Text(metin),
      );
}

/// Yan yana sekmeler: gri olukta beyaz seçili düğme.
class Sekmeler extends StatelessWidget {
  const Sekmeler({super.key, required this.adlar, required this.secili, required this.sec});
  final List<String> adlar;
  final int secili;
  final void Function(int) sec;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(color: Color.lerp(Renk.ana, const Color(0xFFE9ECF0), 0.94), borderRadius: BorderRadius.circular(16)),
        child: Row(children: [
          for (final (i, ad) in adlar.indexed)
            Expanded(
              child: Semantics(
                selected: i == secili,
                button: true,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => sec(i),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    height: 42,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: i == secili ? Colors.white : Colors.transparent, borderRadius: BorderRadius.circular(12), boxShadow: i == secili ? Kart.golge : null),
                    child: Text(ad, style: TextStyle(fontSize: 14, fontWeight: i == secili ? FontWeight.w600 : FontWeight.w500, color: i == secili ? Renk.ana : Renk.gri)),
                  ),
                ),
              ),
            ),
        ]),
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
              shape: StadiumBorder(side: koyuZemin || e.key == secili ? BorderSide.none : BorderSide(color: Renk.cizgi)),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => sec(e.key),
                child: Container(
                  constraints: const BoxConstraints(minHeight: 40, minWidth: 56),
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Text(e.value, style: TextStyle(fontSize: 13.5, fontWeight: e.key == secili ? FontWeight.w600 : FontWeight.w500, color: e.key == secili ? (koyuZemin ? Renk.ust : Colors.white) : (koyuZemin ? Colors.white : Renk.gri))),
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
        IconButton(onPressed: () => sec(ayKaydir(ay, -1)), icon: const Icon(Icons.chevron_left_rounded, color: Colors.white), tooltip: M.oncekiAy),
        Expanded(child: Text(ayAdi(ay), textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 17))),
        IconButton(onPressed: ay.compareTo(son) >= 0 ? null : () => sec(ayKaydir(ay, 1)), icon: const Icon(Icons.chevron_right_rounded), color: Colors.white, disabledColor: const Color(0x55FFFFFF), tooltip: M.sonrakiAy),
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
    'present': (Icons.check_rounded, Renk.yesil),
    'late': (Icons.schedule_rounded, Color(0xFFB87100)),
    'excused': (Icons.event_note_rounded, Color(0xFF3E7FB0)),
    'absent': (Icons.close_rounded, Renk.kirmizi),
  };
  @override
  Widget build(BuildContext context) {
    final (simge, renk) = gorunum[durum] ?? (Icons.remove_rounded, Renk.gri);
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
          Icon(simge, size: 16, color: renk ?? Renk.gri),
          const SizedBox(width: 7),
          Expanded(child: Text(metin, style: TextStyle(color: renk ?? Renk.gri, fontSize: 13, fontWeight: FontWeight.w500, height: 1.3))),
        ]),
      );
}

/// Takvim yaprağı: soluk zeminde gün, altında ay.
class TakvimYapragi extends StatelessWidget {
  const TakvimYapragi({super.key, required this.tarih, this.renk});
  final String tarih;
  final Color? renk;
  @override
  Widget build(BuildContext context) {
    final d = DateTime.tryParse(tarih);
    if (d == null) return const SizedBox.shrink();
    final r = renk ?? Renk.ana;
    return ExcludeSemantics(
      child: MediaQuery.withNoTextScaling(
        child: Container(
          width: 50,
          height: 54,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: Renk.acik(r, 0.91), borderRadius: BorderRadius.circular(15)),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('${d.day}', style: TextStyle(color: r, fontSize: 20, height: 1.1, letterSpacing: -0.4, fontWeight: FontWeight.w700)),
            Text(M.aylarKisa[d.month - 1], style: TextStyle(color: r, fontSize: 11, height: 1.3, fontWeight: FontWeight.w500)),
          ]),
        ),
      ),
    );
  }
}
