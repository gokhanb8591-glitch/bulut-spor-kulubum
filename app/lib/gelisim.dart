import 'dart:async';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:share_plus/share_plus.dart';

import 'api.dart';
import 'form.dart';
import 'gorevler.dart';
import 'grafik.dart';
import 'kadro.dart';
import 'metinler.dart';
import 'tema.dart';

int _n(dynamic v) => int.tryParse('$v') ?? 0;
String _ilkAd(dynamic ad) => '$ad'.trim().split(' ').first;

/// Ekrandaki bir parçayı resim olarak paylaşır.
Future<void> resimPaylas(BuildContext context, GlobalKey anahtar, String dosya) async {
  try {
    final sinir = anahtar.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final resim = await sinir.toImage(pixelRatio: 3);
    final bayt = (await resim.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
    resim.dispose();
    await SharePlus.instance.share(ShareParams(files: [XFile.fromData(bayt, mimeType: 'image/png')], fileNameOverrides: ['$dosya.png']));
  } catch (_) {
    if (context.mounted) bilgiGoster(context, M.paylasilamadi);
  }
}

/// Kartın genel puana göre rengi: bronz, gümüş, altın, elmas.
(String, List<Color>, Color) kartSeviyesi(int puan) => switch (puan) {
      >= 85 => (M.elmas, const [Color(0xFFE8F7FF), Color(0xFF9FD3EE), Color(0xFFD9F1FC)], const Color(0xFF0D3B53)),
      >= 75 => (M.altin, const [Color(0xFFFFF1C2), Color(0xFFE3B341), Color(0xFFF8DE8D)], const Color(0xFF4A3200)),
      >= 60 => (M.gumus, const [Color(0xFFF7F9FB), Color(0xFFB6C0CB), Color(0xFFE2E8EE)], const Color(0xFF27313C)),
      _ => (M.bronz, const [Color(0xFFFBE3CF), Color(0xFFC88A57), Color(0xFFEBC09B)], const Color(0xFF45240B)),
    };

/// Sporcunun oyuncu kartı; 300x440 ölçüsünde çizilir, verilen genişliğe ölçeklenir.
class OyuncuKarti extends StatelessWidget {
  const OyuncuKarti({super.key, required this.api, required this.veri, this.genislik = 300});
  final Api api;
  final Json veri;
  final double genislik;

  @override
  Widget build(BuildContext context) {
    final a = jsonHarita(veri['athlete']);
    final genel = _n(veri['overall']);
    final (ad, renkler, yazi) = kartSeviyesi(genel);
    final satirlar = jsonSatirlar(veri['scores']);
    Widget ozellik(Json s) {
      final fark = s['before'] == null || s['value'] == null ? 0 : _n(s['value']) - _n(s['before']);
      return Row(children: [
        SizedBox(width: 27, height: 24, child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text('${s['value'] ?? '-'}', maxLines: 1, style: TextStyle(color: yazi, fontSize: 19, height: 1.25, fontWeight: FontWeight.w800)))),
        const SizedBox(width: 5),
        Expanded(child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text('${s['name']}', style: TextStyle(color: yazi.withValues(alpha: 0.82), fontSize: 13, fontWeight: FontWeight.w600)))),
        if (fark > 0) Text('+$fark', style: const TextStyle(color: Color(0xFF0B6B38), fontSize: 11.5, fontWeight: FontWeight.w800)),
      ]);
    }

    return MediaQuery.withNoTextScaling(
      child: SizedBox(
        width: genislik,
        child: FittedBox(
          child: SizedBox(
            width: 300,
            height: 440,
            child: DecoratedBox(
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(30), gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: renkler), boxShadow: [BoxShadow(color: renkler[1].withValues(alpha: 0.45), blurRadius: 26, offset: const Offset(0, 12))]),
              child: Padding(
                padding: const EdgeInsets.all(7),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(24),
                  child: Stack(children: [
                    Positioned.fill(child: DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: renkler.reversed.toList())))),
                    Positioned(
                      left: 0,
                      right: 0,
                      top: 0,
                      height: 262,
                      child: ClipPath(
                        clipper: _Egik(),
                        child: DecoratedBox(
                          decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: Renk.gecis)),
                          child: CustomPaint(painter: BransDeseni('${veri['sport'] ?? ''}')),
                        ),
                      ),
                    ),
                    Positioned(
                      right: 12,
                      top: 12,
                      width: 172,
                      height: 224,
                      child: DecoratedBox(
                        decoration: BoxDecoration(borderRadius: BorderRadius.circular(22), border: Border.all(color: Colors.white, width: 3), boxShadow: const [BoxShadow(color: Color(0x40000000), blurRadius: 14, offset: Offset(0, 6))]),
                        child: ClipRRect(borderRadius: BorderRadius.circular(19), child: SporcuGorseli(api: api, sporcu: a)),
                      ),
                    ),
                    Positioned(
                      left: 16,
                      top: 14,
                      width: 84,
                      child: Column(children: [
                        Text(genel == 0 ? '-' : '$genel', style: const TextStyle(color: Colors.white, fontSize: 56, height: 1.02, letterSpacing: -3, fontWeight: FontWeight.w800)),
                        Text(M.genel, style: const TextStyle(color: Renk.panelYazi, fontSize: 12, fontWeight: FontWeight.w600)),
                        if (a['jersey_no'] != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text('#${a['jersey_no']}', style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700))),
                        const SizedBox(height: 12),
                        KulupArmasi(api: api, boyut: 50),
                      ]),
                    ),
                    Positioned(
                      left: 16,
                      right: 16,
                      top: 262,
                      bottom: 12,
                      child: Column(children: [
                        FittedBox(fit: BoxFit.scaleDown, child: Text('${a['full_name']}', maxLines: 1, style: TextStyle(color: yazi, fontSize: 23, height: 1.2, letterSpacing: -0.6, fontWeight: FontWeight.w800))),
                        FittedBox(fit: BoxFit.scaleDown, child: Text(['${veri['group_name']}', if ('${a['position'] ?? ''}'.isNotEmpty) '${a['position']}'].join(' · '), maxLines: 1, style: TextStyle(color: yazi.withValues(alpha: 0.8), fontSize: 12.5, fontWeight: FontWeight.w600))),
                        const SizedBox(height: 7),
                        Container(height: 1.4, color: yazi.withValues(alpha: 0.22)),
                        const SizedBox(height: 5),
                        for (var i = 0; i < satirlar.length; i += 2)
                          Row(children: [Expanded(child: ozellik(satirlar[i])), const SizedBox(width: 18), Expanded(child: i + 1 < satirlar.length ? ozellik(satirlar[i + 1]) : const SizedBox())]),
                        const Spacer(),
                        FittedBox(fit: BoxFit.scaleDown, child: Text('${api.kulup['name'] ?? ''}${genel == 0 ? '' : ' · $ad'}', maxLines: 1, style: TextStyle(color: yazi.withValues(alpha: 0.8), fontSize: 11.5, fontWeight: FontWeight.w700))),
                      ]),
                    ),
                  ]),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Egik extends CustomClipper<Path> {
  @override
  Path getClip(Size s) => Path()
    ..lineTo(s.width, 0)
    ..lineTo(s.width, s.height * 0.82)
    ..lineTo(0, s.height)
    ..close();
  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

IconData rozetSimgesi(String tur) => switch (tur) {
      'training' => Icons.fitness_center_rounded,
      'streak' => Icons.local_fire_department_rounded,
      'match' => Icons.emoji_events_rounded,
      'task' => Icons.home_work_rounded,
      _ => Icons.calendar_month_rounded,
    };

/// Çocuğun gelişimi: oyuncu kartı, lig puanı, rozetler ve buradan açılan sayfalar.
class GelisimSayfasi extends StatefulWidget {
  const GelisimSayfasi({super.key, required this.api, required this.sporcuId});
  final Api api;
  final String sporcuId;
  @override
  State<GelisimSayfasi> createState() => _GelisimSayfasiState();
}

class _GelisimSayfasiState extends State<GelisimSayfasi> with Yukleyici {
  final _kart = GlobalKey();

  @override
  Future<Json> getir() => eskiyeDayan(() => widget.api.istek('card', sorgu: {'athlete_id': widget.sporcuId}));

  Widget _satir(IconData simge, String ad, String alt, Widget Function() sayfa) => InkWell(
        onTap: () => git(sayfa()),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 11, 12, 11),
          child: Row(children: [
            SimgeRozeti(simge, boyut: 42),
            const SizedBox(width: 13),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(ad, style: const TextStyle(color: Renk.yazi, fontSize: 14.5, fontWeight: FontWeight.w600)),
                Text(alt, style: const TextStyle(color: Renk.gri, fontSize: 12.5, height: 1.35)),
              ]),
            ),
            const Icon(Icons.chevron_right_rounded, color: Color(0xFFB4BBC7), size: 22),
          ]),
        ),
      );

  Widget _rozet(Json r) {
    final var_ = jsonEvet(r['won']);
    return SizedBox(
      width: 98,
      child: Column(children: [
        Container(
          width: 58,
          height: 58,
          decoration: BoxDecoration(shape: BoxShape.circle, color: var_ ? null : Renk.griZemin, gradient: var_ ? LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: Renk.gecis) : null),
          child: Icon(rozetSimgesi('${r['key']}'), color: var_ ? Colors.white : const Color(0xFF8A93A1), size: 27),
        ),
        const SizedBox(height: 7),
        Text('${r['name']}', textAlign: TextAlign.center, maxLines: 2, style: TextStyle(color: var_ ? Renk.yazi : Renk.gri, fontSize: 12, height: 1.25, fontWeight: FontWeight.w600)),
        if (!var_) Text('${r['now']}/${r['goal']}', style: const TextStyle(color: Renk.gri, fontSize: 11.5)),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final api = widget.api;
    final a = jsonHarita(veri['athlete']);
    final aile = api.rol == 'parent' || api.rol == 'athlete';
    final rozetler = jsonSatirlar(veri['badges']);
    final gecmis = jsonSatirlar(veri['history']);
    final puanli = veri['overall'] != null;
    final ay = jsonHarita(veri['this_month']);
    return Sayfa(
      api: api,
      baslik: M.gelisim,
      mesgul: mesgul,
      hata: hata,
      yenile: yukle,
      cocuklar: [
        if (veri.isNotEmpty) ...[
          const SizedBox(height: 6),
          Center(child: RepaintBoundary(key: _kart, child: Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 30), child: OyuncuKarti(api: api, veri: veri, genislik: min(292, MediaQuery.sizeOf(context).width - 88))))),
          if (!puanli) Padding(padding: const EdgeInsets.fromLTRB(12, 0, 12, 14), child: Text(aile ? M.kartBekliyor : M.kartPuanYok, textAlign: TextAlign.center, style: const TextStyle(color: Renk.gri, height: 1.45))),
          Row(children: [
            if (!aile) ...[
              Expanded(child: FilledButton.icon(onPressed: () => git(KartVerSayfasi(api: api, kart: veri)), icon: const Icon(Icons.edit_rounded, size: 19), label: FittedBox(child: Text(jsonEvet(ay['done']) ? M.puaniDegistir : M.buAyPuanVer)))),
              const SizedBox(width: 10),
            ],
            if (puanli) Expanded(child: aile ? FilledButton.icon(onPressed: () => resimPaylas(context, _kart, 'oyuncu-karti'), icon: const Icon(Icons.ios_share_rounded, size: 19), label: const Text(M.kartiPaylas)) : OutlinedButton.icon(style: OutlinedButton.styleFrom(minimumSize: const Size(48, 48)), onPressed: () => resimPaylas(context, _kart, 'oyuncu-karti'), icon: const Icon(Icons.ios_share_rounded, size: 19), label: const Text(M.paylas))),
          ]),
          if (puanli && aile) const Padding(padding: EdgeInsets.fromLTRB(8, 9, 8, 0), child: Text(M.paylasimNotu, textAlign: TextAlign.center, style: TextStyle(color: Renk.gri, fontSize: 12.5, height: 1.4))),
          const SizedBox(height: 18),
          ListeKarti(girinti: 69, satirlar: [
            _satir(Icons.leaderboard_rounded, M.kulupLigi, M.sezonPuani(_n(veri['points'])), () => LigSayfasi(api: api, sporcuId: aile ? widget.sporcuId : null)),
            if (aile) _satir(Icons.home_work_outlined, M.evdeGorevler, M.evdeGorevlerAlt, () => GorevlerSayfasi(api: api, sporcuId: widget.sporcuId)),
            _satir(Icons.mail_outline_rounded, M.gelisimMektubu, M.gelisimMektubuAlt, () => MektupSayfasi(api: api, sporcuId: widget.sporcuId)),
            _satir(Icons.movie_filter_outlined, M.sezonFilmi, M.sezonFilmiAlt, () => SezonFilmiSayfasi(api: api, sporcuId: widget.sporcuId)),
          ]),
          const Baslik(M.rozetler),
          Kart(child: Wrap(alignment: WrapAlignment.spaceEvenly, spacing: 4, runSpacing: 16, children: [for (final r in rozetler) _rozet(r)])),
          if (gecmis.length > 1) ...[
            Baslik('${_ilkAd(a['full_name'])}: ${M.genelPuanGidisi}'),
            Kart(child: SutunGrafik(renkler: [Renk.ana], enBuyuk: 100, sutunlar: [for (final g in gecmis.skip(max(0, gecmis.length - 8))) Sutun(M.aylarKisa[_n('${g['period']}'.split('-')[1]) - 1], [_n(g['overall']).toDouble()], '${g['overall']}')])),
          ],
        ],
      ],
    );
  }
}

/// Hocanın puan verdiği sayfa.
class KartVerSayfasi extends StatefulWidget {
  const KartVerSayfasi({super.key, required this.api, required this.kart});
  final Api api;
  final Json kart;
  @override
  State<KartVerSayfasi> createState() => _KartVerSayfasiState();
}

class _KartVerSayfasiState extends State<KartVerSayfasi> {
  late final Map<String, int> _puan = {for (final s in jsonSatirlar(widget.kart['scores'])) '${s['name']}': s['value'] == null ? 65 : _n(s['value'])};
  late final _not = TextEditingController(text: '${jsonHarita(widget.kart['this_month'])['note'] ?? ''}');
  bool _mesgul = false;
  String? _hata;

  @override
  void dispose() {
    _not.dispose();
    super.dispose();
  }

  Future<void> _kaydet() async {
    setState(() {
      _mesgul = true;
      _hata = null;
    });
    try {
      await widget.api.istek('card', method: 'POST', govde: {'athlete_id': jsonHarita(widget.kart['athlete'])['id'], 'scores': _puan, 'note': _not.text.trim()});
      if (!mounted) return;
      bilgiGoster(context, M.kaydedildi);
      Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        setState(() {
          _hata = e.toString();
          _mesgul = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final genel = (_puan.values.fold(0, (a, b) => a + b) / max(1, _puan.length)).round();
    final once = {for (final s in jsonSatirlar(widget.kart['scores'])) '${s['name']}': s['value']};
    return Sayfa(
      api: widget.api,
      baslik: '${jsonHarita(widget.kart['athlete'])['full_name']}',
      mesgul: _mesgul,
      hata: _hata,
      alt: FilledButton(onPressed: _mesgul ? null : _kaydet, child: const Text(M.kaydet)),
      ustEk: Row(children: [
        Text('$genel', style: const TextStyle(color: Colors.white, fontSize: 46, height: 1, letterSpacing: -2, fontWeight: FontWeight.w800)),
        const SizedBox(width: 16),
        Expanded(child: Text('${M.genel} · ${kartSeviyesi(genel).$1}\n${ayAdi(_buAy())}', style: const TextStyle(color: Renk.panelYazi, height: 1.5, fontWeight: FontWeight.w600))),
      ]),
      cocuklar: [
        Kart(
          padding: const EdgeInsets.fromLTRB(16, 10, 10, 10),
          child: Column(children: [
            for (final ad in _puan.keys)
              Row(children: [
                SizedBox(width: 92, child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(ad, style: const TextStyle(color: Renk.yazi, fontWeight: FontWeight.w600)))),
                Expanded(child: Slider(value: _puan[ad]!.toDouble(), min: 40, max: 99, divisions: 59, label: '${_puan[ad]}', semanticFormatterCallback: (v) => '$ad ${v.round()}', onChanged: _mesgul ? null : (v) => setState(() => _puan[ad] = v.round()))),
                SizedBox(
                  width: 44,
                  child: Column(children: [
                    Text('${_puan[ad]}', style: TextStyle(color: Renk.ana, fontSize: 18, fontWeight: FontWeight.w800)),
                    if (once[ad] != null && _n(once[ad]) != _puan[ad]) Text(M.onceki(_n(once[ad])), style: const TextStyle(color: Renk.gri, fontSize: 11)),
                  ]),
                ),
              ]),
          ]),
        ),
        const SizedBox(height: 16),
        TextField(controller: _not, maxLength: 500, minLines: 3, maxLines: 7, decoration: const InputDecoration(labelText: M.ayinNotu, alignLabelWithHint: true)),
        const Padding(padding: EdgeInsets.fromLTRB(4, 2, 4, 0), child: Text(M.ayinNotuAlt, style: TextStyle(color: Renk.gri, fontSize: 12.5, height: 1.45))),
      ],
    );
  }
}

String _buAy() => tarihYaz(DateTime.now()).substring(0, 7);

/// Hoca ve yönetici: bu ay kartı verilen ve bekleyen çocuklar.
class KartlarSayfasi extends StatefulWidget {
  const KartlarSayfasi({super.key, required this.api});
  final Api api;
  @override
  State<KartlarSayfasi> createState() => _KartlarSayfasiState();
}

class _KartlarSayfasiState extends State<KartlarSayfasi> with Yukleyici {
  String _grup = '';
  @override
  Future<Json> getir() => eskiyeDayan(() => widget.api.istek('cards'));

  @override
  Widget build(BuildContext context) {
    final hepsi = jsonSatirlar(veri['rows']);
    final gruplar = {for (final r in hepsi) '${r['group_id']}': '${r['group_name']}'};
    final rows = [for (final r in hepsi) if (_grup.isEmpty || '${r['group_id']}' == _grup) r];
    final bekleyen = [for (final r in rows) if (!jsonEvet(r['done'])) r];
    final tamam = [for (final r in rows) if (jsonEvet(r['done'])) r];
    Widget satir(Json r) => InkWell(
          onTap: () => git(GelisimSayfasi(api: widget.api, sporcuId: '${r['id']}')),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
            child: Row(children: [
              Avatar(api: widget.api, id: r['id'], ad: '${r['full_name']}', surum: r['photo_v'], boyut: 44),
              const SizedBox(width: 13),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${r['full_name']}', style: const TextStyle(color: Renk.yazi, fontSize: 14.5, fontWeight: FontWeight.w600)),
                  Text('${r['group_name']}', style: const TextStyle(color: Renk.gri, fontSize: 12.5)),
                ]),
              ),
              if (r['overall'] != null)
                Container(
                  width: 44,
                  height: 36,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(11), gradient: LinearGradient(colors: kartSeviyesi(_n(r['overall'])).$2)),
                  child: Text('${r['overall']}', style: TextStyle(color: kartSeviyesi(_n(r['overall'])).$3, fontSize: 16, fontWeight: FontWeight.w800)),
                ),
            ]),
          ),
        );
    return Sayfa(
      api: widget.api,
      baslik: M.oyuncuKartlari,
      mesgul: mesgul,
      hata: hata,
      yenile: yukle,
      ustEk: veri.isEmpty
          ? null
          : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${ayAdi(_buAy())}: ${tamam.length}/${rows.length}', style: const TextStyle(color: Colors.white, fontSize: 21, letterSpacing: -0.5, fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              const Text(M.kartlarAlt, style: TextStyle(color: Renk.panelYazi, fontSize: 13, height: 1.45)),
              if (gruplar.length > 1) Padding(padding: const EdgeInsets.only(top: 12), child: Secenekler(secenekler: {'': M.tumGruplar, ...gruplar}, secili: _grup, sec: (g) => setState(() => _grup = g))),
            ]),
      cocuklar: [
        if (veri.isNotEmpty && rows.isEmpty) const BosDurum(simge: Icons.style_outlined, metin: M.kayitYok),
        if (bekleyen.isNotEmpty) ...[Baslik(M.puanBekleyen(bekleyen.length)), ListeKarti(satirlar: [for (final r in bekleyen) satir(r)])],
        if (tamam.isNotEmpty) ...[const Baslik(M.puaniVerilen), ListeKarti(satirlar: [for (final r in tamam) satir(r)])],
      ],
    );
  }
}

/// Grup sıralaması. Veli ve sporcu diğer çocukların adını görmez.
class LigSayfasi extends StatefulWidget {
  const LigSayfasi({super.key, required this.api, this.sporcuId});
  final Api api;

  /// Veli ve sporcuda kendi çocuğu; hoca ve yönetici grup seçer.
  final String? sporcuId;
  @override
  State<LigSayfasi> createState() => _LigSayfasiState();
}

class _LigSayfasiState extends State<LigSayfasi> with Yukleyici {
  bool _sezon = false;
  String _grup = '';
  Map<String, String> _gruplar = {};

  @override
  Future<Json> getir() => eskiyeDayan(() async {
        if (widget.sporcuId == null && _gruplar.isEmpty) {
          _gruplar = {for (final g in jsonSatirlar((await widget.api.istek('groups'))['rows'])) if (jsonEvet(g['is_active'] ?? 1)) '${g['id']}': '${g['name']}'};
          if (_gruplar.isEmpty) return {'rows': const <Json>[]};
          _grup = _gruplar.keys.first;
        }
        return widget.api.istek('league', sorgu: {if (_sezon) 'season': '1', if (widget.sporcuId != null) 'athlete_id': widget.sporcuId! else 'group_id': _grup});
      });

  @override
  Widget build(BuildContext context) {
    final rows = jsonSatirlar(veri['rows']);
    final kural = jsonHarita(veri['rules']);
    final enCok = rows.isEmpty ? 1 : max(1, _n(rows.first['points']));
    final ben = [for (final r in rows) if (jsonEvet(r['mine'])) r].firstOrNull;
    const madalya = [Color(0xFFE0A81F), Color(0xFF93A0AE), Color(0xFFB9743C)];
    return Sayfa(
      api: widget.api,
      baslik: M.kulupLigi,
      mesgul: mesgul,
      hata: hata,
      yenile: yukle,
      ustEk: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (ben != null) ...[
          Text(M.ligSirasi(_n(ben['rank'])), style: const TextStyle(color: Colors.white, fontSize: 25, letterSpacing: -0.7, fontWeight: FontWeight.w800)),
          Text('${ben['full_name']} · ${ben['points']} ${M.puan}', style: const TextStyle(color: Renk.panelYazi, fontSize: 13.5, height: 1.5)),
          const SizedBox(height: 12),
        ],
        Secenekler(secenekler: const {'': M.buAy, '1': M.buSezon}, secili: _sezon ? '1' : '', sec: (v) {
          _sezon = v == '1';
          yukle();
        }),
        if (_gruplar.length > 1) Padding(padding: const EdgeInsets.only(top: 10), child: Secenekler(secenekler: _gruplar, secili: _grup, sec: (g) {
          _grup = g;
          yukle();
        })),
      ]),
      cocuklar: [
        if (veri.isNotEmpty && rows.isEmpty) const BosDurum(simge: Icons.leaderboard_outlined, metin: M.kayitYok),
        if (rows.isNotEmpty)
          ListeKarti(girinti: 62, satirlar: [
            for (final r in rows)
              Container(
                color: jsonEvet(r['mine']) ? Renk.soluk : null,
                padding: const EdgeInsets.fromLTRB(14, 11, 16, 11),
                child: Row(children: [
                  Container(
                    width: 34,
                    height: 34,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(shape: BoxShape.circle, color: _n(r['rank']) <= 3 && _n(r['points']) > 0 ? madalya[_n(r['rank']) - 1] : Renk.griZemin),
                    child: Text('${r['rank']}', style: TextStyle(color: _n(r['rank']) <= 3 && _n(r['points']) > 0 ? Colors.white : Renk.gri, fontWeight: FontWeight.w800, fontSize: 14)),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(r['full_name'] == null ? M.takimArkadasi : '${r['full_name']}', style: TextStyle(color: r['full_name'] == null ? Renk.gri : Renk.yazi, fontWeight: r['full_name'] == null ? FontWeight.w500 : FontWeight.w700)),
                      const SizedBox(height: 6),
                      ClipRRect(borderRadius: BorderRadius.circular(5), child: LinearProgressIndicator(value: _n(r['points']) / enCok, minHeight: 5, color: jsonEvet(r['mine']) || ben == null ? Renk.ana : const Color(0xFFAEB7C4), backgroundColor: Renk.griZemin)),
                    ]),
                  ),
                  const SizedBox(width: 14),
                  Text('${r['points']}', style: const TextStyle(color: Renk.yazi, fontSize: 16, fontWeight: FontWeight.w800)),
                ]),
              ),
          ]),
        if (kural.isNotEmpty) Padding(padding: const EdgeInsets.fromLTRB(6, 14, 6, 0), child: Text('${M.ligKurali(_n(kural['present']), _n(kural['late']), _n(kural['match']))}${ben == null ? '' : ' ${M.ligGizlilik}'}', style: const TextStyle(color: Renk.gri, fontSize: 12.5, height: 1.5))),
      ],
    );
  }
}

/// Aylık gelişim mektubu.
class MektupSayfasi extends StatefulWidget {
  const MektupSayfasi({super.key, required this.api, required this.sporcuId});
  final Api api;
  final String sporcuId;
  @override
  State<MektupSayfasi> createState() => _MektupSayfasiState();
}

class _MektupSayfasiState extends State<MektupSayfasi> with Yukleyici {
  final _mektup = GlobalKey();
  String _ay = ayKaydir(_buAy(), -1);

  @override
  Future<Json> getir() => eskiyeDayan(() => widget.api.istek('letter', sorgu: {'athlete_id': widget.sporcuId, 'period': _ay}));

  @override
  Widget build(BuildContext context) {
    final api = widget.api;
    final a = jsonHarita(veri['athlete']);
    final cumle = veri['sentences'] is List ? [for (final s in veri['sentences'] as List) '$s'] : const <String>[];
    final not = '${veri['note'] ?? ''}';
    final ist = jsonHarita(veri['stats']);
    final hocalar = veri['coaches'] is List ? (veri['coaches'] as List).join(', ') : '';
    Widget kutu(String n, String ad) => Expanded(
          child: Column(children: [
            FittedBox(fit: BoxFit.scaleDown, child: Text(n, style: TextStyle(color: Renk.ana, fontSize: 23, letterSpacing: -0.6, fontWeight: FontWeight.w800))),
            FittedBox(fit: BoxFit.scaleDown, child: Text(ad, style: const TextStyle(color: Renk.gri, fontSize: 12))),
          ]),
        );
    return Sayfa(
      api: api,
      baslik: M.gelisimMektubu,
      mesgul: mesgul,
      hata: hata,
      yenile: yukle,
      ustEk: AySecici(ay: _ay, sec: (x) {
        setState(() => _ay = x);
        yukle();
      }),
      cocuklar: [
        if (veri.isNotEmpty && cumle.isEmpty && not.isEmpty) const BosDurum(simge: Icons.mail_outline_rounded, metin: M.mektupYok),
        if (cumle.isNotEmpty || not.isNotEmpty) ...[
          RepaintBoundary(
            key: _mektup,
            child: Container(
              decoration: BoxDecoration(color: const Color(0xFFFFFDF8), borderRadius: BorderRadius.circular(24), boxShadow: Kart.golge),
              clipBehavior: Clip.antiAlias,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Container(height: 7, decoration: BoxDecoration(gradient: LinearGradient(colors: Renk.gecis))),
                Padding(
                  padding: const EdgeInsets.fromLTRB(22, 20, 22, 24),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      KulupArmasi(api: api, boyut: 44),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('${api.kulup['name'] ?? ''}', maxLines: 2, style: const TextStyle(color: Renk.yazi, height: 1.25, fontWeight: FontWeight.w700)),
                          Text('${veri['title']}', style: const TextStyle(color: Renk.gri, fontSize: 12.5)),
                        ]),
                      ),
                      Avatar(api: api, id: a['id'], ad: '${a['full_name']}', surum: a['photo_v'], boyut: 50),
                    ]),
                    const SizedBox(height: 20),
                    const Text(M.sayinVeli, style: TextStyle(color: Renk.yazi, fontSize: 16, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 8),
                    Text(cumle.join(' '), style: const TextStyle(color: Renk.yazi, fontSize: 15, height: 1.65)),
                    if (not.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.fromLTRB(16, 13, 16, 14),
                        decoration: BoxDecoration(color: Renk.soluk, borderRadius: BorderRadius.circular(16)),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(M.hocasindan, style: TextStyle(color: Renk.ana, fontSize: 12.5, fontWeight: FontWeight.w700)),
                          const SizedBox(height: 4),
                          Text(not, style: const TextStyle(color: Renk.yazi, fontSize: 15, height: 1.55)),
                        ]),
                      ),
                    ],
                    const SizedBox(height: 20),
                    Row(children: [
                      kutu('${ist['came']}/${ist['total']}', M.idmanKucuk),
                      kutu('${ist['matches']}', M.macKucuk),
                      kutu('${ist['tasks']}', M.gorevKucuk),
                      kutu('${ist['points']}', M.puan),
                    ]),
                    if (hocalar.isNotEmpty) ...[
                      const SizedBox(height: 20),
                      Text(hocalar, style: const TextStyle(color: Renk.yazi, fontWeight: FontWeight.w700)),
                      Text('${veri['group_name']}', style: const TextStyle(color: Renk.gri, fontSize: 12.5)),
                    ],
                  ]),
                ),
              ]),
            ),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(onPressed: () => resimPaylas(context, _mektup, 'gelisim-mektubu'), icon: const Icon(Icons.ios_share_rounded, size: 19), label: const Text(M.mektubuPaylas)),
        ],
      ],
    );
  }
}

/// Sezonun sahne sahne oynayan özeti. Sağa dokununca ilerler, basılı tutunca durur.
class SezonFilmiSayfasi extends StatefulWidget {
  const SezonFilmiSayfasi({super.key, required this.api, required this.sporcuId});
  final Api api;
  final String sporcuId;
  @override
  State<SezonFilmiSayfasi> createState() => _SezonFilmiSayfasiState();
}

class _SezonFilmiSayfasiState extends State<SezonFilmiSayfasi> with Yukleyici, SingleTickerProviderStateMixin {
  final _sahne = GlobalKey();
  late final _sure = AnimationController(vsync: this, duration: const Duration(milliseconds: 4600))
    ..addStatusListener((s) {
      if (s == AnimationStatus.completed) _git(1);
    });
  int _no = 0;
  int _adet = 1;

  @override
  Future<Json> getir() => eskiyeDayan(() async {
        final d = await widget.api.istek('season', sorgu: {'athlete_id': widget.sporcuId});
        if (mounted) _sure.forward(from: 0);
        return d;
      });

  @override
  void dispose() {
    _sure.dispose();
    super.dispose();
  }

  void _git(int yon) {
    final yeni = _no + yon;
    // Son sahnede film durur; paylaş düğmesi orada kalır.
    if (yeni >= _adet) return;
    setState(() => _no = max(0, yeni));
    _sure.forward(from: 0);
  }

  Widget _buyuk(int sayi, String ust, String alt, {IconData? simge}) => Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        if (simge != null) Icon(simge, color: Colors.white, size: 54),
        const SizedBox(height: 18),
        Text(ust, textAlign: TextAlign.center, style: const TextStyle(color: Renk.panelYazi, fontSize: 19, height: 1.35, fontWeight: FontWeight.w600)),
        TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: sayi.toDouble()),
          duration: const Duration(milliseconds: 1300),
          curve: Curves.easeOutCubic,
          builder: (_, v, __) => FittedBox(child: Text('${v.round()}', style: const TextStyle(color: Colors.white, fontSize: 128, height: 1.12, letterSpacing: -6, fontWeight: FontWeight.w800))),
        ),
        Text(alt, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 21, height: 1.35, fontWeight: FontWeight.w700)),
      ]);

  List<Widget> _sahneler() {
    final a = jsonHarita(veri['athlete']);
    final ad = _ilkAd(a['full_name']);
    final gol = _n(veri['goals']);
    final ilk = _n(veri['overall_first']);
    final son = _n(veri['overall']);
    final rozetler = jsonSatirlar(veri['badges']);
    final eniyi = jsonHarita(veri['best']);
    Widget ozet(int n, String t) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(children: [
            SizedBox(width: 74, child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerRight, child: Text('$n', style: const TextStyle(color: Colors.white, fontSize: 30, height: 1.1, letterSpacing: -1, fontWeight: FontWeight.w800)))),
            const SizedBox(width: 14),
            Expanded(child: Text(t, style: const TextStyle(color: Renk.panelYazi, fontSize: 16, fontWeight: FontWeight.w600))),
          ]),
        );
    return [
      Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Container(
          width: 190,
          height: 236,
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(34), border: Border.all(color: Colors.white, width: 4), boxShadow: const [BoxShadow(color: Color(0x40000000), blurRadius: 24, offset: Offset(0, 12))]),
          child: ClipRRect(borderRadius: BorderRadius.circular(30), child: SporcuGorseli(api: widget.api, sporcu: a)),
        ),
        const SizedBox(height: 26),
        Text('${a['full_name']}', textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 32, height: 1.15, letterSpacing: -1, fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        Text(M.sezonu('${veri['season']}'), style: const TextStyle(color: Renk.panelYazi, fontSize: 18, fontWeight: FontWeight.w600)),
      ]),
      if (_n(veri['came']) > 0) _buyuk(_n(veri['came']), M.sahayaCikti(ad), M.idmanda, simge: Icons.fitness_center_rounded),
      if (_n(veri['hours']) > 0) _buyuk(_n(veri['hours']), M.terDoktu, M.saatCalisti, simge: Icons.timer_outlined),
      if (_n(veri['streak']) > 2) _buyuk(_n(veri['streak']), M.hicKacirmadan, M.ustUsteIdman, simge: Icons.local_fire_department_rounded),
      if (_n(eniyi['came']) > 1) _buyuk(_n(eniyi['came']), M.enCokGeldigiAy, '${eniyi['title']}', simge: Icons.calendar_month_rounded),
      if (_n(veri['matches']) > 0) _buyuk(_n(veri['matches']), M.formayiGiydi, '${veri['event_label']}', simge: Icons.emoji_events_rounded),
      if (gol > 0 && jsonEvet(veri['team'])) _buyuk(gol, M.takiminaKatti, '${veri['goal_label']}', simge: Icons.sports_score_rounded),
      if (_n(veri['tasks']) > 0) _buyuk(_n(veri['tasks']), M.evdeBileDurmadi, M.gorevTamamladi, simge: Icons.home_work_rounded),
      if (son > ilk && ilk > 0) _buyuk(son, M.kartiYukseldi(ilk), M.genelPuanaUlasti, simge: Icons.trending_up_rounded),
      if (rozetler.isNotEmpty)
        Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Text(M.rozetKazandi(rozetler.length), textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 28, height: 1.2, letterSpacing: -0.8, fontWeight: FontWeight.w800)),
          const SizedBox(height: 26),
          Wrap(alignment: WrapAlignment.center, spacing: 14, runSpacing: 18, children: [
            for (final r in rozetler.take(9))
              SizedBox(
                width: 88,
                child: Column(children: [
                  Container(width: 62, height: 62, decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.white), child: Icon(rozetSimgesi('${r['key']}'), color: Renk.ana, size: 30)),
                  const SizedBox(height: 7),
                  Text('${r['name']}', textAlign: TextAlign.center, maxLines: 2, style: const TextStyle(color: Colors.white, fontSize: 12, height: 1.25, fontWeight: FontWeight.w600)),
                ]),
              ),
          ]),
        ]),
      Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(width: 76, height: 76, decoration: BoxDecoration(borderRadius: BorderRadius.circular(22), border: Border.all(color: Colors.white, width: 3)), child: ClipRRect(borderRadius: BorderRadius.circular(19), child: SporcuGorseli(api: widget.api, sporcu: a))),
          const SizedBox(width: 15),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${a['full_name']}', maxLines: 2, style: const TextStyle(color: Colors.white, fontSize: 23, height: 1.15, letterSpacing: -0.6, fontWeight: FontWeight.w800)),
              const SizedBox(height: 3),
              Text('${veri['group_name']} · ${veri['season']}', style: const TextStyle(color: Renk.panelYazi, fontSize: 13.5, fontWeight: FontWeight.w600)),
            ]),
          ),
        ]),
        const SizedBox(height: 22),
        ozet(_n(veri['came']), M.idmanKucuk),
        ozet(_n(veri['hours']), M.saatKucuk),
        if (_n(veri['matches']) > 0) ozet(_n(veri['matches']), '${veri['event_label']}'),
        if (gol > 0 && jsonEvet(veri['team'])) ozet(gol, '${veri['goal_label']}'),
        ozet(_n(veri['points']), M.ligPuani),
        if (son > 0) ozet(son, M.genelPuan),
        const SizedBox(height: 20),
        Row(children: [KulupArmasi(api: widget.api, boyut: 38), const SizedBox(width: 12), Expanded(child: Text('${widget.api.kulup['name'] ?? ''}', maxLines: 2, style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w700)))]),
      ]),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final bos = veri.isNotEmpty && _n(veri['came']) == 0 && _n(veri['matches']) == 0;
    if (veri.isEmpty || bos) {
      return Sayfa(api: widget.api, baslik: M.sezonFilmi, mesgul: mesgul, hata: hata, yenile: yukle, cocuklar: [if (bos) const BosDurum(simge: Icons.movie_filter_outlined, metin: M.filmYok)]);
    }
    final sahneler = _sahneler();
    _adet = sahneler.length;
    final no = min(_no, _adet - 1);
    return Scaffold(
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapUp: (d) => _git(d.localPosition.dx < MediaQuery.sizeOf(context).width * 0.3 ? -1 : 1),
        onLongPressStart: (_) => _sure.stop(),
        onLongPressEnd: (_) => _sure.forward(),
        child: Stack(fit: StackFit.expand, children: [
          RepaintBoundary(
            key: _sahne,
            child: DecoratedBox(
              decoration: BoxDecoration(gradient: LinearGradient(begin: no.isEven ? Alignment.topLeft : Alignment.topRight, end: no.isEven ? Alignment.bottomRight : Alignment.bottomLeft, colors: Renk.gecis)),
              child: CustomPaint(
                painter: BransDeseni('${veri['sport'] ?? ''}'),
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(28, 78, 28, 96),
                    child: MediaQuery.withNoTextScaling(
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 420),
                        transitionBuilder: (c, an) => FadeTransition(opacity: an, child: SlideTransition(position: Tween(begin: const Offset(0, 0.05), end: Offset.zero).animate(an), child: c)),
                        child: FittedBox(key: ValueKey(no), fit: BoxFit.scaleDown, child: SizedBox(width: min(420, MediaQuery.sizeOf(context).width - 56), child: sahneler[no])),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 8, 14),
              child: Column(children: [
                AnimatedBuilder(
                  animation: _sure,
                  builder: (_, __) => Row(children: [
                    for (var i = 0; i < _adet; i++)
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 2),
                          child: ClipRRect(borderRadius: BorderRadius.circular(3), child: LinearProgressIndicator(value: i < no ? 1 : (i == no ? _sure.value : 0), minHeight: 3.5, color: Colors.white, backgroundColor: const Color(0x4DFFFFFF))),
                        ),
                      ),
                  ]),
                ),
                Align(alignment: Alignment.centerRight, child: IconButton(tooltip: M.kapat, onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close_rounded, color: Colors.white, size: 27))),
                const Spacer(),
                Row(children: [
                  if (no == _adet - 1) ...[
                    OutlinedButton(style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: Color(0x80FFFFFF)), minimumSize: const Size(48, 50)), onPressed: () => _git(-no), child: const Text(M.bastanIzle)),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: Renk.ana),
                      onPressed: () async {
                        _sure.stop();
                        await resimPaylas(context, _sahne, 'sezon-filmi');
                        if (mounted) unawaited(_sure.forward());
                      },
                      icon: const Icon(Icons.ios_share_rounded, size: 19),
                      label: const FittedBox(child: Text(M.sahneyiPaylas)),
                    ),
                  ),
                  const SizedBox(width: 6),
                ]),
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}
