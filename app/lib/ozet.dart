import 'package:flutter/material.dart';

import 'aidat.dart';
import 'api.dart';
import 'bildirimler.dart';
import 'brans.dart';
import 'cocuk.dart';
import 'form.dart';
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
  const OzetSayfasi({super.key, required this.api, required this.ben, required this.kulup, this.sekmeAc, this.bransDegis});
  final Api api;
  final Json ben;
  final Json kulup;

  /// Alt menüdeki sekmeyi adıyla açar.
  final void Function(String ad)? sekmeAc;

  /// Birden çok branşı olan yönetici ve hocada branş seçimini açar.
  final VoidCallback? bransDegis;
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

  /// Kısayollar, bir sırada dört tane; alt menüde olmayan sayfalara buradan tek dokunuşla geçilir.
  Widget _kisayollar(List<(IconData, String, Widget)> liste) {
    return Kart(
      padding: const EdgeInsets.fromLTRB(6, 14, 6, 10),
      child: Column(children: [
        for (var i = 0; i < liste.length; i += 4)
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (var k = i; k < i + 4; k++)
              Expanded(
                child: k >= liste.length
                    ? const SizedBox.shrink()
                    : InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: () => _git(liste[k].$3),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
                          child: Column(children: [
                            SimgeRozeti(liste[k].$1, boyut: 48),
                            const SizedBox(height: 8),
                            FittedBox(fit: BoxFit.scaleDown, child: Text(liste[k].$2, style: const TextStyle(color: Renk.yazi, fontWeight: FontWeight.w500, fontSize: 12))),
                          ]),
                        ),
                      ),
              ),
          ]),
      ]),
    );
  }

  Widget _aidatKarti(Json d) {
    final toplam = (d['total'] as num?) ?? 0;
    final odenen = (d['paid'] as num?) ?? 0;
    final eksik = int.tryParse('${d['missing']}') ?? 0;
    final oran = toplam <= 0 ? 0.0 : (odenen / toplam).clamp(0, 1).toDouble();
    return Kart(
      padding: const EdgeInsets.all(18),
      onTap: () => _git(AidatSayfasi(api: widget.api)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text(M.buAyAidat, style: TextStyle(color: Renk.gri, fontSize: 13, fontWeight: FontWeight.w500)),
              const SizedBox(height: 3),
              FittedBox(fit: BoxFit.scaleDown, child: Text(widget.api.para(odenen), style: const TextStyle(color: Renk.yazi, fontSize: 25, height: 1.2, letterSpacing: -0.8, fontWeight: FontWeight.w700))),
            ]),
          ),
          Text('%${(oran * 100).floor()}', style: TextStyle(color: Renk.ana, fontSize: 17, letterSpacing: -0.3, fontWeight: FontWeight.w600)),
        ]),
        const SizedBox(height: 12),
        ClipRRect(borderRadius: BorderRadius.circular(4), child: LinearProgressIndicator(value: oran, minHeight: 6, color: Renk.ana, backgroundColor: Renk.soluk)),
        const SizedBox(height: 11),
        if (eksik > 0 && toplam <= 0)
          Text('$eksik ${M.sporcuyaYazilacak}', style: const TextStyle(color: Renk.gri, fontSize: 13))
        else
          Row(children: [
            Expanded(child: Text('${d['paid_count']}/${d['count']} ${M.odeyen}', style: const TextStyle(color: Renk.gri, fontSize: 13))),
            Text('${M.kalan} ${widget.api.para(d['remaining'])}', style: const TextStyle(color: Renk.yazi, fontSize: 13, fontWeight: FontWeight.w600)),
          ]),
      ]),
    );
  }

  Widget _ekranKarti(IconData simge, String ad, String rol) => Expanded(
        child: Kart(
          padding: const EdgeInsets.fromLTRB(14, 14, 10, 14),
          onTap: () => onizlemeAc(context, widget.api, rol),
          child: Row(children: [
            SimgeRozeti(simge, boyut: 38),
            const SizedBox(width: 10),
            Expanded(child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(ad, style: const TextStyle(color: Renk.yazi, fontSize: 13.5, fontWeight: FontWeight.w600)))),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final api = widget.api;
    final rol = '${widget.ben['role']}';
    final yonetici = rol == 'admin';
    // Sporcu kendi hesabında veli ekranını aidat bölümleri olmadan görür.
    final veli = rol == 'parent' || rol == 'athlete';
    final ist = jsonHarita(_veri['stats']);
    final bugun = jsonSatirlar(_veri['today']);
    final cocuklar = jsonSatirlar(_veri['children']);
    final bekleyen = int.tryParse('${ist['pending_corrections']}') ?? 0;
    final kulupAdi = '${widget.kulup['name']}';
    final siradaki = jsonHarita(_veri['next_match']);
    final sonuncu = jsonHarita(_veri['last_match']);
    final haberler = jsonSatirlar(_veri['news']);
    void macAc(Json m) => _git(MacDetaySayfasi(api: api, macId: '${m['id']}', rol: rol, kulupAdi: kulupAdi));
    final ad = '${widget.ben['full_name']}'.split(' ').first;
    return Column(children: [
      UstBolum(
        brans: '${api.brans['key'] ?? ''}',
        child: Row(children: [
          KulupArmasi(api: api, boyut: 48),
          const SizedBox(width: 13),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${M.merhaba} $ad', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Renk.gri, fontSize: 13, fontWeight: FontWeight.w500)),
              const SizedBox(height: 1),
              Text('${widget.kulup['name']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(height: 1.25, color: Renk.yazi, fontSize: 17.5, letterSpacing: -0.4, fontWeight: FontWeight.w700)),
            ]),
          ),
          const SizedBox(width: 8),
          BildirimZili(sayi: int.tryParse('${_veri['unread']}') ?? 0, onPressed: () => _git(BildirimlerSayfasi(api: api, rol: rol))),
        ]),
      ),
      SizedBox(height: 3, child: _mesgul ? LinearProgressIndicator(minHeight: 3, color: Renk.ana) : null),
      Expanded(
        child: RefreshIndicator(
          onRefresh: _yukle,
          child: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.fromLTRB(16, 6, 16, 32), children: [
            if (_hata != null) Padding(padding: const EdgeInsets.all(8), child: Text(_hata!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 2, 4, 14),
              child: Row(children: [
                if (widget.bransDegis == null) ...[
                  Icon(bransSimgesi('${api.brans['key']}'), size: 16, color: Renk.ana),
                  const SizedBox(width: 6),
                  Text(api.bransMetni('label', ''), style: TextStyle(color: Renk.ana, fontSize: 13, fontWeight: FontWeight.w600)),
                ] else
                  Semantics(
                    button: true,
                    label: M.bransGec,
                    child: Material(
                      color: Renk.soluk,
                      borderRadius: BorderRadius.circular(20),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(20),
                        onTap: widget.bransDegis,
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(12, 9, 8, 9),
                          child: Row(mainAxisSize: MainAxisSize.min, children: [
                            Icon(bransSimgesi('${api.brans['key']}'), size: 18, color: Renk.ana),
                            const SizedBox(width: 7),
                            Text(api.bransMetni('label', ''), style: TextStyle(color: Renk.ana, fontSize: 13.5, fontWeight: FontWeight.w600)),
                            const SizedBox(width: 2),
                            Icon(Icons.expand_more_rounded, size: 20, color: Renk.ana),
                          ]),
                        ),
                      ),
                    ),
                  ),
                const Spacer(),
                Text(gunTarih(tarihYaz(DateTime.now())), style: const TextStyle(color: Renk.gri, fontSize: 13, fontWeight: FontWeight.w500)),
              ]),
            ),
            // Velide sıradaki maç çocuğun kartında yazar.
            if (siradaki.isNotEmpty && !cocuklar.any((c) => c['next_match'] != null)) ...[
              BuyukMacKarti(api: api, mac: siradaki, kulupAdi: kulupAdi, onTap: () => macAc(siradaki)),
              const SizedBox(height: 14),
            ],
            if (!veli)
              SayiSeridi([
                SayiKutusu(sayi: '${bugun.length}', etiket: M.bugunIdman, onTap: () => _git(TakvimSayfasi(api: api, rol: rol))),
                SayiKutusu(sayi: ist['month_rate'] == null ? '-' : '%${ist['month_rate']}', etiket: M.aylikKatilim, onTap: () => _git(IstatistikSayfasi(api: api, yonetici: yonetici))),
                SayiKutusu(sayi: '${ist['athletes'] ?? '-'}', etiket: M.sporcu, onTap: () => widget.sekmeAc?.call(api.bransMetni('roster_label', M.kadro))),
              ]),
            if (yonetici)
              for (final u in jsonSatirlar(_veri['license_warnings']))
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Kart(
                    renk: Renk.turuncuZemin,
                    child: Row(children: [
                      Icon(jsonEvet(u['full']) ? Icons.error_outline_rounded : Icons.info_outline_rounded, color: Renk.koyuTuruncu),
                      const SizedBox(width: 10),
                      Expanded(child: Text('${u['text']}', style: const TextStyle(fontWeight: FontWeight.w600, color: Renk.yazi, height: 1.35))),
                    ]),
                  ),
                ),
            if (yonetici && bekleyen > 0)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Kart(
                  renk: Renk.turuncuZemin,
                  onTap: () => _git(DuzeltmelerSayfasi(api: api)),
                  child: Row(children: [
                    const Icon(Icons.rule_rounded, color: Renk.koyuTuruncu),
                    const SizedBox(width: 10),
                    Expanded(child: Text('$bekleyen ${M.bekleyenIstek}', style: const TextStyle(fontWeight: FontWeight.w600, color: Renk.yazi))),
                    const Icon(Icons.chevron_right_rounded, color: Renk.koyuTuruncu),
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
                    FilledButton.icon(onPressed: _mesgul ? null : _ornekDoldur, icon: const Icon(Icons.auto_awesome_rounded), label: const Text(M.ornekDoldur)),
                  ]),
                ),
              ),
            if (veli) ...[
              const SizedBox(height: 10),
              if (!_mesgul && _hata == null && cocuklar.isEmpty) const Kart(child: Text(M.kayitYok, style: TextStyle(color: Renk.gri))),
              for (final c in cocuklar) CocukKarti(key: ValueKey('cocuk_${c['id']}'), api: api, cocuk: c, yenile: _yukle),
            ],
            const SizedBox(height: 14),
            _kisayollar([
              if (!veli) (Icons.fact_check_outlined, M.yoklamalar, YoklamalarSayfasi(api: api, yonetici: yonetici)),
              (Icons.calendar_month_outlined, M.takvim, TakvimSayfasi(api: api, rol: rol)),
              if (!veli) (Icons.insights_rounded, M.istatistik, IstatistikSayfasi(api: api, yonetici: yonetici)),
              if (yonetici) (Icons.account_balance_wallet_outlined, M.kasa, KasaSayfasi(api: api)),
              if (!yonetici) (Icons.newspaper_rounded, M.haberler, HaberlerSayfasi(api: api, rol: rol)),
              if (rol == 'parent') (Icons.payments_outlined, M.aidat, VeliAidatSayfasi(api: api)),
              if (veli) (bransSimgesi('${api.brans['key']}'), api.bransMetni('events_label', M.maclar), MaclarSayfasi(api: api, rol: rol, kulupAdi: kulupAdi)),
            ]),
            if (yonetici) ...[
              const Baslik(M.digerEkranlar),
              Row(children: [_ekranKarti(Icons.family_restroom_rounded, M.veliEkrani, 'parent'), const SizedBox(width: 12), _ekranKarti(Icons.sports_rounded, M.hocaEkrani, 'coach')]),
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
