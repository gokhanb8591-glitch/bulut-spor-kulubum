import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'tema.dart';

/// Yüzde halkası; ortasında oran yazar.
class Halka extends StatelessWidget {
  const Halka({super.key, required this.oran, this.boyut = 96, this.renk, this.zemin = const Color(0x33FFFFFF), this.yaziRengi = Colors.white, this.yazi});
  final int? oran;

  /// Verilirse ortada yüzde yerine bu yazar.
  final String? yazi;
  final double boyut;
  final Color? renk;
  final Color zemin;
  final Color yaziRengi;
  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: boyut,
      height: boyut,
      child: CustomPaint(
        painter: _HalkaCizimi((oran ?? 0) / 100, renk ?? Renk.vurgu, zemin),
        child: Center(child: Text(yazi ?? (oran == null ? '-' : '%$oran'), style: TextStyle(color: yaziRengi, fontWeight: FontWeight.w700, fontSize: boyut * 0.24))),
      ),
    );
  }
}

class _HalkaCizimi extends CustomPainter {
  const _HalkaCizimi(this.oran, this.renk, this.zemin);
  final double oran;
  final Color renk;
  final Color zemin;
  @override
  void paint(Canvas canvas, Size s) {
    final kalin = s.width * 0.085;
    final alan = Rect.fromLTWH(kalin / 2, kalin / 2, s.width - kalin, s.height - kalin);
    final f = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = kalin
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(alan, 0, math.pi * 2, false, f..color = zemin);
    if (oran > 0) canvas.drawArc(alan, -math.pi / 2, math.pi * 2 * oran.clamp(0, 1), false, f..color = renk);
  }

  @override
  bool shouldRepaint(_HalkaCizimi e) => e.oran != oran || e.renk != renk;
}

class Sutun {
  const Sutun(this.etiket, this.degerler, this.aciklama);
  final String etiket;
  final List<double> degerler;

  /// Sütuna dokununca altta yazan tam değer.
  final String aciklama;
}

/// Sütun grafiği. Bir sütuna dokununca değeri altta yazar; ilk açılışta son sütun seçilidir.
class SutunGrafik extends StatefulWidget {
  const SutunGrafik({super.key, required this.sutunlar, required this.renkler, this.enBuyuk, this.adlar = const []});
  final List<Sutun> sutunlar;
  final List<Color> renkler;
  final double? enBuyuk;

  /// Birden çok seri varsa açıklama adları.
  final List<String> adlar;
  @override
  State<SutunGrafik> createState() => _SutunGrafikState();
}

class _SutunGrafikState extends State<SutunGrafik> {
  int? _secili;
  @override
  Widget build(BuildContext context) {
    final s = widget.sutunlar;
    if (s.isEmpty) return const SizedBox.shrink();
    final secili = (_secili ?? s.length - 1).clamp(0, s.length - 1);
    final tepe = widget.enBuyuk ?? s.expand((x) => x.degerler).fold<double>(0, math.max);
    final adim = (s.length / 6).ceil();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (widget.adlar.length > 1)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Wrap(spacing: 16, children: [
            for (final (i, ad) in widget.adlar.indexed)
              Row(mainAxisSize: MainAxisSize.min, children: [
                Container(width: 10, height: 10, decoration: BoxDecoration(color: widget.renkler[i], borderRadius: BorderRadius.circular(3))),
                const SizedBox(width: 6),
                Text(ad, style: const TextStyle(color: Renk.gri, fontSize: 13)),
              ]),
          ]),
        ),
      SizedBox(
        height: 150,
        child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          for (final (i, x) in s.indexed)
            Expanded(
              child: Semantics(
                label: '${x.etiket}: ${x.aciklama}',
                button: true,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => setState(() => _secili = i),
                  child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                    Expanded(
                      child: Row(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
                        for (final (j, d) in x.degerler.indexed)
                          Flexible(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 1),
                              child: FractionallySizedBox(
                                heightFactor: tepe <= 0 ? 0.01 : math.max(0.01, d / tepe),
                                child: Container(
                                  constraints: const BoxConstraints(maxWidth: 18),
                                  decoration: BoxDecoration(color: widget.renkler[j].withValues(alpha: i == secili ? 1 : 0.45), borderRadius: const BorderRadius.vertical(top: Radius.circular(4))),
                                ),
                              ),
                            ),
                          ),
                      ]),
                    ),
                    Container(height: 1, color: Renk.cizgi),
                    const SizedBox(height: 6),
                    SizedBox(height: 16, child: (s.length - 1 - i) % adim == 0 ? FittedBox(child: Text(x.etiket, style: const TextStyle(color: Renk.gri, fontSize: 11))) : null),
                  ]),
                ),
              ),
            ),
        ]),
      ),
      const SizedBox(height: 8),
      Text('${s[secili].etiket}: ${s[secili].aciklama}', textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w600, color: Renk.yazi)),
    ]);
  }
}

/// Ad, çubuk ve değerden oluşan yatay satır.
class CubukSatiri extends StatelessWidget {
  const CubukSatiri({super.key, required this.ad, required this.oran, required this.deger});
  final String ad;
  final int oran;
  final String deger;
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(ad, style: const TextStyle(color: Renk.yazi, fontWeight: FontWeight.w600))),
          Text(deger, style: const TextStyle(color: Renk.yazi, fontWeight: FontWeight.w600)),
        ]),
        const SizedBox(height: 5),
        ClipRRect(borderRadius: BorderRadius.circular(4), child: LinearProgressIndicator(value: oran / 100, minHeight: 8, color: Renk.ana, backgroundColor: Renk.soluk)),
      ]),
    );
  }
}
