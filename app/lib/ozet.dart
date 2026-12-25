import 'package:flutter/material.dart';

import 'api.dart';
import 'haberler.dart';
import 'kadro.dart';
import 'maclar.dart';
import 'metinler.dart';
import 'tema.dart';
import 'yoklama.dart';

/// Ana sayfa: kulüp özeti, bugünkü idmanlar; veli için çocukları.
class OzetSayfasi extends StatefulWidget {
  const OzetSayfasi({super.key, required this.api, required this.ben, required this.kulup});
  final Api api;
  final Json ben;
  final Json kulup;
  @override
  State<OzetSayfasi> createState() => _OzetSayfasiState();
}

class _OzetSayfasiState extends State<OzetSayfasi> {
  Json _veri = {};
  bool _mesgul = true;
  String? _hata;

  @override
  void initState() {
    super.initState();
    _yukle();
  }

  Future<void> _yukle() async {
    setState(() {
      _mesgul = true;
      _hata = null;
    });
    try {
      final d = await widget.api.istek('home');
      if (mounted) setState(() => _veri = d);
    } catch (e) {
      if (mounted) setState(() => _hata = e.toString());
    } finally {
      if (mounted) setState(() => _mesgul = false);
    }
  }

  Future<void> _git(Widget sayfa) async {
    await Navigator.push(context, MaterialPageRoute<void>(builder: (_) => sayfa));
    if (mounted) await _yukle();
  }

  Widget _idman(Json t, bool yonetici) {
    final durum = '${t['status']}';
    final bekliyor = durum == 'scheduled';
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Kart(
        onTap: () => _git(YoklamaSayfasi(api: widget.api, idmanId: '${t['id']}', yonetici: yonetici)),
        child: Row(children: [
          Container(
            width: 56,
            height: 56,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: const Color(0xFFE8F1FA), borderRadius: BorderRadius.circular(16)),
            child: Text('${t['start_time']}', style: const TextStyle(color: Renk.mavi, fontWeight: FontWeight.w800, fontSize: 15)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${t['group_name']}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16, color: Renk.lacivert)),
              Text('${t['venue_name'] ?? '-'} · ${t['duration_minutes']} dk', style: const TextStyle(color: Renk.gri, fontSize: 13)),
            ]),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(color: bekliyor ? const Color(0xFFFFF1D6) : const Color(0xFFE3F5EA), borderRadius: BorderRadius.circular(999)),
            child: Text(
              bekliyor ? M.yoklamaBekliyor : (M.idmanDurumlari[durum] ?? durum),
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: bekliyor ? const Color(0xFF8A5300) : const Color(0xFF176B3F)),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _cocuk(Json s) {
    final oran = s['attendance_rate'];
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Kart(
        onTap: () => _git(SporcuDetaySayfasi(api: widget.api, sporcu: s, yonetici: false, fotoYukleyebilir: false)),
        child: Row(children: [
          Avatar(api: widget.api, id: s['id'], ad: '${s['full_name']}', surum: s['photo_v'], boyut: 64),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${s['full_name']}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17, color: Renk.lacivert)),
              Text('${s['group_name']}${'${s['position'] ?? ''}'.isEmpty ? '' : ' · ${s['position']}'}', style: const TextStyle(color: Renk.gri, fontSize: 13)),
              const SizedBox(height: 6),
              Row(children: [
                Container(width: 10, height: 10, decoration: BoxDecoration(color: katilimRengi(oran), shape: BoxShape.circle)),
                const SizedBox(width: 6),
                Text(oran == null ? '-' : '%$oran ${M.katilim}', style: const TextStyle(fontWeight: FontWeight.w700, color: Renk.lacivert, fontSize: 13)),
              ]),
            ]),
          ),
          const Icon(Icons.chevron_right, color: Renk.gri),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final api = widget.api;
    final rol = '${widget.ben['role']}';
    final yonetici = rol == 'admin';
    final veli = rol == 'parent';
    final ist = jsonHarita(_veri['stats']);
    final bugun = jsonSatirlar(_veri['today']);
    final cocuklar = jsonSatirlar(_veri['children']);
    final bekleyen = int.tryParse('${ist['pending_corrections']}') ?? 0;
    final kulupAdi = '${widget.kulup['name']}';
    final siradaki = jsonHarita(_veri['next_match']);
    final sonuncu = jsonHarita(_veri['last_match']);
    final haberler = jsonSatirlar(_veri['news']);
    void macAc(Json m) => _git(MacDetaySayfasi(api: api, macId: '${m['id']}', rol: rol, kulupAdi: kulupAdi));
    void programAc() => _git(MaclarSayfasi(api: api, rol: rol, kulupAdi: kulupAdi));
    final ad = '${widget.ben['full_name']}'.split(' ').first;
    return Column(children: [
      UstBolum(
        brans: '${api.brans['key'] ?? ''}',
        child: Column(children: [
          Row(children: [
            Container(
              width: 52,
              height: 52,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
              child: Text(basHarfler('${widget.kulup['name']}'), style: const TextStyle(color: Renk.lacivert, fontWeight: FontWeight.w800, fontSize: 18)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${M.merhaba}, $ad', style: const TextStyle(color: Renk.acikMavi, fontSize: 13)),
                Text('${widget.kulup['name']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800)),
              ]),
            ),
            IconButton(onPressed: _mesgul ? null : _yukle, icon: const Icon(Icons.refresh, color: Colors.white), tooltip: M.yenile),
          ]),
          if (!veli) ...[
            const SizedBox(height: 16),
            Row(children: [
              SayiKutusu(sayi: '${bugun.length}', etiket: M.bugunIdman),
              const SizedBox(width: 10),
              SayiKutusu(sayi: ist['month_rate'] == null ? '-' : '%${ist['month_rate']}', etiket: M.aylikKatilim, renk: Renk.turuncu),
              const SizedBox(width: 10),
              SayiKutusu(sayi: '${ist['athletes'] ?? '-'}', etiket: M.sporcu),
            ]),
          ],
        ]),
      ),
      if (_mesgul) const LinearProgressIndicator(minHeight: 3),
      Expanded(
        child: RefreshIndicator(
          onRefresh: _yukle,
          child: ListView(padding: const EdgeInsets.fromLTRB(16, 6, 16, 24), children: [
            if (_hata != null) Padding(padding: const EdgeInsets.all(8), child: Text(_hata!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
            if (yonetici && bekleyen > 0)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Kart(
                  renk: Renk.turuncu,
                  onTap: () => _git(DuzeltmelerSayfasi(api: api)),
                  child: Row(children: [
                    const Icon(Icons.rule, color: Renk.lacivert),
                    const SizedBox(width: 10),
                    Expanded(child: Text('$bekleyen ${M.bekleyenIstek}', style: const TextStyle(fontWeight: FontWeight.w800, color: Renk.lacivert))),
                    const Icon(Icons.chevron_right, color: Renk.lacivert),
                  ]),
                ),
              ),
            if (siradaki.isNotEmpty) ...[
              Baslik('${M.siradaki} ${api.bransMetni('event_label', M.mac).toLowerCase()}', tumu: programAc),
              BuyukMacKarti(api: api, mac: siradaki, kulupAdi: kulupAdi, onTap: () => macAc(siradaki)),
            ],
            if (!veli) ...[
              const Baslik(M.bugunkuIdmanlar),
              if (!_mesgul && bugun.isEmpty) const Kart(child: Text(M.bugunIdmanYok, style: TextStyle(color: Renk.gri))),
              for (final t in bugun) _idman(t, yonetici),
            ],
            if (veli) ...[
              const Baslik(M.cocuklarim),
              if (!_mesgul && cocuklar.isEmpty) const Kart(child: Text(M.kayitYok, style: TextStyle(color: Renk.gri))),
              for (final s in cocuklar) _cocuk(s),
            ],
            if (sonuncu.isNotEmpty) ...[
              const Baslik(M.sonSonuc),
              MacSatiri(api: api, mac: sonuncu, onTap: () => macAc(sonuncu)),
            ],
            if (haberler.isNotEmpty) ...[
              Baslik(M.haberler, tumu: () => _git(HaberlerSayfasi(api: api, rol: rol))),
              for (final (i, h) in haberler.indexed)
                if (i == 0)
                  BuyukHaberKarti(api: api, haber: h, onTap: () => _git(HaberDetaySayfasi(api: api, haber: h, rol: rol)))
                else
                  HaberSatiri(api: api, haber: h, onTap: () => _git(HaberDetaySayfasi(api: api, haber: h, rol: rol))),
            ],
          ]),
        ),
      ),
    ]);
  }
}
