import 'package:flutter/material.dart';

import 'api.dart';
import 'cocuk.dart' show SahaSatiri, KartBolumu;
import 'maclar.dart';
import 'metinler.dart';
import 'tema.dart';

/// Velinin çocuklarının, sporcunun kendi takımı: hocalar, haftalık program, sıradaki ve son maçlar.
class TakimlarSayfasi extends StatefulWidget {
  const TakimlarSayfasi({super.key, required this.api, required this.rol});
  final Api api;
  final String rol;
  @override
  State<TakimlarSayfasi> createState() => _TakimlarSayfasiState();
}

class _TakimlarSayfasiState extends State<TakimlarSayfasi> with Yukleyici {
  @override
  Future<Json> getir() async {
    try {
      return await widget.api.istek('teams');
    } on ApiHatasi catch (e) {
      if (e.durum == 404) throw M.sunucuEski;
      rethrow;
    }
  }

  void _mac(Json m) => git(MacDetaySayfasi(api: widget.api, macId: '${m['id']}', rol: widget.rol, kulupAdi: '${widget.api.kulup['name']}'));

  Widget _sayi(dynamic n, String ad, Color renk) => Expanded(
        child: Column(children: [
          Text('$n', style: TextStyle(color: renk, fontSize: 21, letterSpacing: -0.4, fontWeight: FontWeight.w700)),
          Text(ad, style: const TextStyle(color: Renk.gri, fontSize: 12)),
        ]),
      );

  Widget _ustSatir(Json t) {
    final cocuklar = jsonSatirlar(t['children']);
    return BransZemini(
      brans: '${t['sport']}',
      simgeBoyutu: 160,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(bransSimgesi('${t['sport']}'), color: Colors.white, size: 22),
            const SizedBox(width: 8),
            Expanded(child: Text('${t['sport_label']}', style: const TextStyle(color: Renk.panelYazi, fontSize: 13, fontWeight: FontWeight.w600))),
            Text(M.sporcuSayisi(int.tryParse('${t['athlete_count']}') ?? 0), style: const TextStyle(color: Renk.panelYazi, fontSize: 13, fontWeight: FontWeight.w600)),
          ]),
          const SizedBox(height: 10),
          Text('${t['name']}', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 24, height: 1.15, letterSpacing: -0.6, fontWeight: FontWeight.w700)),
          for (final c in cocuklar)
            Padding(
              padding: const EdgeInsets.only(top: 14),
              child: Row(children: [
                Container(padding: const EdgeInsets.all(2), decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle), child: Avatar(api: widget.api, id: c['id'], ad: '${c['full_name']}', surum: c['photo_v'], boyut: 38)),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${c['full_name']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w600)),
                    if ([c['jersey_no'], if ('${c['position']}'.isNotEmpty) c['position']].any((x) => x != null)) Text([if (c['jersey_no'] != null) '#${c['jersey_no']}', if ('${c['position']}'.isNotEmpty) '${c['position']}'].join(' · '), style: const TextStyle(color: Renk.panelYazi, fontSize: 12.5)),
                  ]),
                ),
              ]),
            ),
        ]),
      ),
    );
  }

  Widget _takim(Json t) {
    final hocalar = t['coaches'] is List ? t['coaches'] as List : const [];
    final program = jsonSatirlar(t['schedule']);
    final siradaki = jsonSatirlar(t['next']);
    final son = jsonSatirlar(t['last']);
    final k = jsonHarita(t['record']);
    final oynanan = int.tryParse('${k['played']}') ?? 0;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Container(
        margin: const EdgeInsets.only(bottom: 14),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(24), boxShadow: Kart.golge),
        child: Material(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
          clipBehavior: Clip.antiAlias,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _ustSatir(t),
            KartBolumu(baslik: hocalar.length > 1 ? M.hocalar : M.hoca, children: [
              if (hocalar.isEmpty) const Text(M.takimHocaYok, style: TextStyle(color: Renk.gri)),
              for (final (i, h) in hocalar.indexed)
                Padding(
                  padding: EdgeInsets.only(top: i == 0 ? 0 : 10),
                  child: Row(children: [
                    Avatar(api: widget.api, id: 0, ad: '$h', boyut: 38),
                    const SizedBox(width: 11),
                    Expanded(child: Text('$h', style: const TextStyle(color: Renk.yazi, fontSize: 14.5, fontWeight: FontWeight.w600))),
                  ]),
                ),
            ]),
            KartBolumu(baslik: M.haftalikProgram, children: [
              if (program.isEmpty) const Text(M.programYok, style: TextStyle(color: Renk.gri)),
              for (final (i, p) in program.indexed) ...[
                if (i > 0) const SizedBox(height: 12),
                Row(children: [
                  Container(
                    width: 48,
                    height: 40,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: Renk.soluk, borderRadius: BorderRadius.circular(13)),
                    child: Text(M.kisaGunler[(int.tryParse('${p['weekday']}') ?? 1) - 1], style: TextStyle(color: Renk.ana, fontSize: 13.5, fontWeight: FontWeight.w700)),
                  ),
                  const SizedBox(width: 12),
                  Expanded(child: Text('${p['start_time']} · ${p['duration_minutes']} dk', style: const TextStyle(color: Renk.yazi, fontSize: 14.5, fontWeight: FontWeight.w600))),
                ]),
                SahaSatiri(ad: '${p['venue_name'] ?? ''}', adres: '${p['venue_address'] ?? ''}'),
              ],
            ]),
            if (jsonEvet(t['team']) && oynanan > 0)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 10),
                child: Row(children: [_sayi(oynanan, M.oynanan, Renk.yazi), _sayi(k['won'], M.kazanilan, Renk.yesil), _sayi(k['drawn'], M.berabere, Renk.koyuTuruncu), _sayi(k['lost'], M.kaybedilen, Renk.kirmizi)]),
              ),
          ]),
        ),
      ),
      if (siradaki.isNotEmpty) ...[
        Baslik('${M.siradaki} ${'${t['events_label']}'.toLowerCase()}'),
        for (final m in siradaki) MacSatiri(api: widget.api, mac: m, onTap: () => _mac(m)),
      ],
      if (son.isNotEmpty) ...[
        const Baslik(M.sonSonuclar),
        for (final m in son) MacSatiri(api: widget.api, mac: m, onTap: () => _mac(m)),
      ],
      const SizedBox(height: 18),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final satirlar = jsonSatirlar(veri['rows']);
    return Sayfa(
      api: widget.api,
      baslik: takimBransi(widget.api) ? M.takimlar : M.gruplar,
      mesgul: mesgul,
      hata: hata,
      yenile: yukle,
      cocuklar: [
        if (!mesgul && hata == null && satirlar.isEmpty) const BosDurum(simge: Icons.groups_outlined, metin: M.takimYok),
        for (final t in satirlar) _takim(t),
      ],
    );
  }
}
