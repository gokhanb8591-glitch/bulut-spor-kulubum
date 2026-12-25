import 'package:flutter/material.dart';

import 'aidat.dart';
import 'api.dart';
import 'bildirimler.dart';
import 'form.dart';
import 'grafik.dart';
import 'haberler.dart';
import 'istatistik.dart';
import 'kadro.dart';
import 'kasa.dart';
import 'maclar.dart';
import 'metinler.dart';
import 'takvim.dart';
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

  Future<void> _ornekDoldur() async {
    setState(() => _mesgul = true);
    try {
      await widget.api.istek('demo/fill', method: 'POST');
    } catch (e) {
      if (mounted) bilgiGoster(context, e.toString());
    }
    if (mounted) await _yukle();
  }

  /// Kısayol kutuları; alt menüde olmayan sayfalara buradan tek dokunuşla geçilir.
  Widget _kisayollar(List<(IconData, String, Color, Widget)> liste) {
    return SizedBox(
      height: 108,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          for (final (simge, ad, renk, sayfa) in liste)
            Padding(
              padding: const EdgeInsets.only(right: 10),
              child: SizedBox(
                width: 98,
                child: Material(
                  borderRadius: BorderRadius.circular(22),
                  clipBehavior: Clip.antiAlias,
                  child: Ink(
                    decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color.lerp(renk, Colors.white, 0.1)!, Color.lerp(renk, Colors.black, 0.3)!])),
                    child: InkWell(
                      onTap: () => _git(sayfa),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                          Icon(simge, color: Colors.white, size: 32),
                          FittedBox(fit: BoxFit.scaleDown, child: Text(ad, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 14))),
                        ]),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _aidatKarti(Json d) {
    final toplam = (d['total'] as num?) ?? 0;
    final eksik = int.tryParse('${d['missing']}') ?? 0;
    return Material(
      borderRadius: BorderRadius.circular(24),
      clipBehavior: Clip.antiAlias,
      child: Ink(
        decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: Renk.gecis)),
        child: InkWell(
          onTap: () => _git(AidatSayfasi(api: widget.api)),
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Row(children: [
              Halka(oran: toplam <= 0 ? null : (100 * (d['paid'] as num) / toplam).floor(), boyut: 84),
              const SizedBox(width: 16),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text(M.buAyAidat, style: TextStyle(color: Color(0xFFDCE9F7), fontWeight: FontWeight.w600)),
                  FittedBox(fit: BoxFit.scaleDown, child: Text(widget.api.para(d['paid']), style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w900))),
                  Text(eksik > 0 && toplam <= 0 ? '$eksik ${M.sporcuyaYazilacak}' : '${M.kalan}: ${widget.api.para(d['remaining'])} · ${d['paid_count']}/${d['count']} ${M.odeyen}', style: const TextStyle(color: Colors.white, fontSize: 13)),
                ]),
              ),
              const Icon(Icons.chevron_right, color: Colors.white),
            ]),
          ),
        ),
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
          Avatar(api: widget.api, id: s['id'], ad: '${s['full_name']}', surum: s['photo_v'], boyut: 84, sporcu: true, forma: s['jersey_no']),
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
              if (((s['debt'] as num?) ?? 0) > 0) Padding(padding: const EdgeInsets.only(top: 4), child: Text('${M.borc}: ${widget.api.para(s['debt'])}', style: const TextStyle(color: Renk.kirmizi, fontWeight: FontWeight.w800, fontSize: 13))),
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
            KulupArmasi(api: api, boyut: 60),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${M.merhaba}, $ad', style: const TextStyle(color: Color(0xFFDCE9F7), fontSize: 13)),
                Text('${widget.kulup['name']}', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(height: 1.15, color: Colors.white, fontSize: 21, fontWeight: FontWeight.w800)),
              ]),
            ),
            BildirimZili(sayi: int.tryParse('${_veri['unread']}') ?? 0, onPressed: () => _git(BildirimlerSayfasi(api: api, rol: rol))),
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
      SizedBox(height: 3, child: _mesgul ? LinearProgressIndicator(minHeight: 3, color: Renk.ana) : null),
      Expanded(
        child: RefreshIndicator(
          onRefresh: _yukle,
          child: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.fromLTRB(16, 6, 16, 24), children: [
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
            if (yonetici && jsonEvet(_veri['is_demo']))
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Kart(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    const Text(M.ornekAciklama, style: TextStyle(color: Renk.lacivert, height: 1.4)),
                    const SizedBox(height: 10),
                    FilledButton.icon(onPressed: _mesgul ? null : _ornekDoldur, icon: const Icon(Icons.auto_awesome), label: const Text(M.ornekDoldur)),
                  ]),
                ),
              ),
            const Baslik(M.hizliIslem),
            _kisayollar([
              if (yonetici) (Icons.payments, M.aidat, const Color(0xFF167BB2), AidatSayfasi(api: api)),
              if (yonetici) (Icons.account_balance_wallet, M.kasa, const Color(0xFF1E8E52), KasaSayfasi(api: api)),
              if (!veli) (Icons.insights, M.istatistik, const Color(0xFF7A3FA0), IstatistikSayfasi(api: api)),
              if (veli) (Icons.payments, M.aidat, const Color(0xFF167BB2), VeliAidatSayfasi(api: api)),
              (bransSimgesi('${api.brans['key']}'), api.bransMetni('events_label', M.maclar), const Color(0xFFB85F00), MaclarSayfasi(api: api, rol: rol, kulupAdi: kulupAdi)),
              (Icons.newspaper, M.haberler, const Color(0xFFB03060), HaberlerSayfasi(api: api, rol: rol)),
              (Icons.calendar_month, M.takvim, const Color(0xFF1F3A7A), TakvimSayfasi(api: api, rol: rol)),
            ]),
            if (siradaki.isNotEmpty) ...[
              Baslik('${M.siradaki} ${api.bransMetni('event_label', M.mac).toLowerCase()}', tumu: programAc),
              BuyukMacKarti(api: api, mac: siradaki, kulupAdi: kulupAdi, onTap: () => macAc(siradaki)),
            ],
            if (yonetici && ((int.tryParse('${jsonHarita(_veri['dues'])['count']}') ?? 0) > 0 || (int.tryParse('${jsonHarita(_veri['dues'])['missing']}') ?? 0) > 0)) ...[const SizedBox(height: 14), _aidatKarti(jsonHarita(_veri['dues']))],
            if (!veli) ...[
              const Baslik(M.bugunkuIdmanlar),
              if (!_mesgul && bugun.isEmpty) const Kart(child: Text(M.bugunIdmanYok, style: TextStyle(color: Renk.gri))),
              for (final t in bugun) IdmanKarti(idman: t, onTap: () => _git(YoklamaSayfasi(api: api, idmanId: '${t['id']}', yonetici: yonetici))),
            ],
            if (veli) ...[
              const Baslik(M.cocuklarim),
              if (!_mesgul && cocuklar.isEmpty) const Kart(child: Text(M.kayitYok, style: TextStyle(color: Renk.gri))),
              for (final s in cocuklar) _cocuk(s),
              if (jsonSatirlar(_veri['week']).isNotEmpty) ...[
                Baslik(M.haftaninIdmanlari, tumu: () => _git(TakvimSayfasi(api: api, rol: rol))),
                for (final t in jsonSatirlar(_veri['week']).take(4)) IdmanKarti(idman: t, tarihli: true),
              ],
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
