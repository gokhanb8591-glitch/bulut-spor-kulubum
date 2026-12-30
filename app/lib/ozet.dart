import 'package:flutter/material.dart';

import 'aidat.dart';
import 'api.dart';
import 'bildirimler.dart';
import 'cocuk.dart';
import 'form.dart';
import 'grafik.dart';
import 'haberler.dart';
import 'istatistik.dart';
import 'kasa.dart';
import 'maclar.dart';
import 'metinler.dart';
import 'takvim.dart';
import 'tema.dart';
import 'yoklama.dart';
import 'yoklamalar.dart';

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

  Future<void> _ornekDoldur() async {
    setState(() => _mesgul = true);
    try {
      await widget.api.istek('demo/fill', method: 'POST');
    } catch (e) {
      if (mounted) bilgiGoster(context, e.toString());
    }
    if (mounted) await _yukle();
  }

  /// Kısayol kartları, ikişerli; alt menüde olmayan sayfalara buradan tek dokunuşla geçilir.
  Widget _kisayollar(List<(IconData, String, Widget)> liste) {
    return Column(children: [
      for (var i = 0; i < liste.length; i += 2)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(children: [
            for (var k = i; k < i + 2; k++) ...[
              if (k > i) const SizedBox(width: 10),
              Expanded(
                child: k >= liste.length
                    ? const SizedBox.shrink()
                    : Kart(
                        padding: const EdgeInsets.all(11),
                        onTap: () => _git(liste[k].$3),
                        child: Row(children: [
                          SimgeRozeti(liste[k].$1, boyut: 40),
                          const SizedBox(width: 10),
                          Expanded(child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(liste[k].$2, style: const TextStyle(color: Renk.yazi, fontWeight: FontWeight.w800, fontSize: 15)))),
                        ]),
                      ),
              ),
            ],
          ]),
        ),
    ]);
  }

  Widget _aidatKarti(Json d) {
    final toplam = (d['total'] as num?) ?? 0;
    final eksik = int.tryParse('${d['missing']}') ?? 0;
    return RenkliKart(
      brans: '${widget.api.brans['key'] ?? ''}',
      onTap: () => _git(AidatSayfasi(api: widget.api)),
      child: Row(children: [
        Halka(oran: toplam <= 0 ? null : (100 * (d['paid'] as num) / toplam).floor(), boyut: 84),
        const SizedBox(width: 16),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text(M.buAyAidat, style: TextStyle(color: Renk.panelYazi, fontWeight: FontWeight.w700)),
            FittedBox(fit: BoxFit.scaleDown, child: Text(widget.api.para(d['paid']), style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w900))),
            Text(eksik > 0 && toplam <= 0 ? '$eksik ${M.sporcuyaYazilacak}' : '${M.kalan}: ${widget.api.para(d['remaining'])} · ${d['paid_count']}/${d['count']} ${M.odeyen}', style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600)),
          ]),
        ),
        const Icon(Icons.chevron_right, color: Colors.white),
      ]),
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
        child: Row(children: [
          KulupArmasi(api: api, boyut: 66),
          const SizedBox(width: 13),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${widget.kulup['name']}', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(height: 1.12, color: Renk.yazi, fontSize: 21, fontWeight: FontWeight.w900)),
              const SizedBox(height: 4),
              Text('${M.merhaba}, $ad', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Renk.gri, fontSize: 13.5, fontWeight: FontWeight.w600)),
              Text('${gunTarih(tarihYaz(DateTime.now()))} · ${api.bransMetni('label', '')}', maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: Renk.ana, fontSize: 13, fontWeight: FontWeight.w800)),
            ]),
          ),
          BildirimZili(sayi: int.tryParse('${_veri['unread']}') ?? 0, onPressed: () => _git(BildirimlerSayfasi(api: api, rol: rol))),
        ]),
      ),
      SizedBox(height: 3, child: _mesgul ? LinearProgressIndicator(minHeight: 3, color: Renk.ana) : null),
      Expanded(
        child: RefreshIndicator(
          onRefresh: _yukle,
          child: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.fromLTRB(16, 6, 16, 24), children: [
            if (_hata != null) Padding(padding: const EdgeInsets.all(8), child: Text(_hata!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
            if (!veli)
              Padding(
                padding: const EdgeInsets.only(top: 8, bottom: 4),
                child: Row(children: [
                  SayiKutusu(sayi: '${bugun.length}', etiket: M.bugunIdman, simge: Icons.event_available, onTap: () => _git(TakvimSayfasi(api: api, rol: rol))),
                  const SizedBox(width: 10),
                  SayiKutusu(sayi: ist['month_rate'] == null ? '-' : '%${ist['month_rate']}', etiket: M.aylikKatilim, simge: Icons.insights, onTap: () => _git(IstatistikSayfasi(api: api, yonetici: yonetici))),
                  const SizedBox(width: 10),
                  SayiKutusu(sayi: '${ist['athletes'] ?? '-'}', etiket: M.sporcu, simge: Icons.groups),
                ]),
              ),
            if (yonetici && bekleyen > 0)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Kart(
                  renk: Renk.turuncuZemin,
                  kenar: const Color(0xFFF3D3A0),
                  onTap: () => _git(DuzeltmelerSayfasi(api: api)),
                  child: Row(children: [
                    const Icon(Icons.rule, color: Renk.koyuTuruncu),
                    const SizedBox(width: 10),
                    Expanded(child: Text('$bekleyen ${M.bekleyenIstek}', style: const TextStyle(fontWeight: FontWeight.w800, color: Renk.yazi))),
                    const Icon(Icons.chevron_right, color: Renk.koyuTuruncu),
                  ]),
                ),
              ),
            if (yonetici && jsonEvet(_veri['is_demo']))
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Kart(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    const Text(M.ornekAciklama, style: TextStyle(color: Renk.yazi, height: 1.4)),
                    const SizedBox(height: 10),
                    FilledButton.icon(onPressed: _mesgul ? null : _ornekDoldur, icon: const Icon(Icons.auto_awesome), label: const Text(M.ornekDoldur)),
                  ]),
                ),
              ),
            if (veli) ...[
              const SizedBox(height: 10),
              if (!_mesgul && _hata == null && cocuklar.isEmpty) const Kart(child: Text(M.kayitYok, style: TextStyle(color: Renk.gri))),
              for (final c in cocuklar) CocukKarti(key: ValueKey('cocuk_${c['id']}'), api: api, cocuk: c, yenile: _yukle),
            ],
            const Baslik(M.hizliIslem),
            _kisayollar([
              if (!veli) (Icons.fact_check, M.yoklamalar, YoklamalarSayfasi(api: api, yonetici: yonetici)),
              (Icons.calendar_month, M.takvim, TakvimSayfasi(api: api, rol: rol)),
              if (!veli) (Icons.insights, M.istatistik, IstatistikSayfasi(api: api, yonetici: yonetici)),
              if (yonetici) (Icons.payments, M.aidat, AidatSayfasi(api: api)),
              if (yonetici) (Icons.account_balance_wallet, M.kasa, KasaSayfasi(api: api)),
              (Icons.newspaper, M.haberler, HaberlerSayfasi(api: api, rol: rol)),
            ]),
            // Velide sıradaki maç çocuğun kartında yazar.
            if (siradaki.isNotEmpty && !cocuklar.any((c) => c['next_match'] != null)) ...[
              Baslik('${M.siradaki} ${api.bransMetni('event_label', M.mac).toLowerCase()}', tumu: programAc),
              BuyukMacKarti(api: api, mac: siradaki, kulupAdi: kulupAdi, onTap: () => macAc(siradaki)),
            ],
            if (yonetici && ((int.tryParse('${jsonHarita(_veri['dues'])['count']}') ?? 0) > 0 || (int.tryParse('${jsonHarita(_veri['dues'])['missing']}') ?? 0) > 0)) ...[const SizedBox(height: 14), _aidatKarti(jsonHarita(_veri['dues']))],
            if (!veli) ...[
              const Baslik(M.bugunkuIdmanlar),
              if (!_mesgul && bugun.isEmpty) const Kart(child: Text(M.bugunIdmanYok, style: TextStyle(color: Renk.gri))),
              for (final t in bugun) IdmanKarti(idman: t, onTap: () => _git(YoklamaSayfasi(api: api, idmanId: '${t['id']}', yonetici: yonetici))),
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
