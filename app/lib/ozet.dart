import 'package:flutter/material.dart';

import 'aidat.dart';
import 'api.dart';
import 'bildirimler.dart';
import 'brans.dart';
import 'cocuk.dart';
import 'denemeler.dart';
import 'form.dart';
import 'gorevler.dart';
import 'gunluk.dart';
import 'haberler.dart';
import 'istatistik.dart';
import 'kasa.dart';
import 'maclar.dart';
import 'metinler.dart';
import 'takvim.dart';
import 'tema.dart';
import 'vitrin.dart';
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

  /// Velinin kartta baktığı çocuk; seçmediyse idmanı en yakın olan.
  String? _cocuk;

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

  /// Onay bekleyen iş varsa tek satırlık kart.
  Widget _bekleyen(IconData simge, String Function(int) yazi, String alan, Widget sayfa) {
    final n = int.tryParse('${_veri[alan]}') ?? 0;
    if (n == 0) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Kart(
        renk: Renk.turuncuZemin,
        onTap: () => _git(sayfa),
        child: Row(children: [
          Icon(simge, color: Renk.koyuTuruncu),
          const SizedBox(width: 10),
          Expanded(child: Text(yazi(n), style: const TextStyle(fontWeight: FontWeight.w600, color: Renk.yazi))),
          const Icon(Icons.chevron_right_rounded, color: Renk.koyuTuruncu),
        ]),
      ),
    );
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
                            SimgeRozeti(liste[k].$1, boyut: 50, dolu: true),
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

  @override
  Widget build(BuildContext context) {
    final api = widget.api;
    final rol = '${widget.ben['role']}';
    final yonetici = rol == 'admin';
    // Sporcu kendi hesabında veli ekranını aidat bölümleri olmadan görür.
    final veli = rol == 'parent' || rol == 'athlete';
    final ist = jsonHarita(_veri['stats']);
    final bugun = jsonSatirlar(_veri['today']);
    final cocuklar = cocukSirasi(jsonSatirlar(_veri['children']));
    final secili = cocuklar.firstWhere((c) => '${c['id']}' == _cocuk, orElse: () => cocuklar.firstOrNull ?? {});
    final bekleyen = int.tryParse('${ist['pending_corrections']}') ?? 0;
    final kulupAdi = '${widget.kulup['name']}';
    final siradaki = jsonHarita(_veri['next_match']);
    final sonuncu = jsonHarita(_veri['last_match']);
    final denemeler = jsonSatirlar(_veri['trials_today']);
    final haberler = jsonSatirlar(_veri['news']);
    void macAc(Json m) => _git(MacDetaySayfasi(api: api, macId: '${m['id']}', rol: rol, kulupAdi: kulupAdi));
    final ad = '${widget.ben['full_name']}'.split(' ').first;
    // Eski sunucu kulübün maç listesini göndermez; o durumda yalnız sıradaki maç görünür.
    final kulupMaclari = !veli ? const <Json>[] : (_veri['club_matches'] is List ? jsonSatirlar(_veri['club_matches']) : [if (siradaki.isNotEmpty) siradaki]);
    final aidat = jsonHarita(_veri['dues']);
    return Column(children: [
      VitrinUstu(api: api, ad: ad, kulupAdi: kulupAdi, mesgul: _mesgul, zil: BildirimZili(sayi: int.tryParse('${_veri['unread']}') ?? 0, onPressed: () => _git(BildirimlerSayfasi(api: api, rol: rol)))),
      Expanded(
        child: RefreshIndicator(
          onRefresh: _yukle,
          child: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.only(bottom: 32), children: [
            // Velide maçlar çocuğun kartının altında, yana kayan kartlardadır.
            Vitrin(
              api: api,
              mac: veli ? const {} : siradaki,
              kulupAdi: kulupAdi,
              macAc: () => macAc(siradaki),
              bransDegis: widget.bransDegis,
              bindirme: veli
                  ? null
                  : GunOzeti(
                      oran: int.tryParse('${ist['month_rate']}'),
                      idmanlar: bugun,
                      sporcu: '${ist['athletes'] ?? '-'}',
                      katilimAc: () => _git(IstatistikSayfasi(api: api, yonetici: yonetici)),
                      idmanAc: () => _git(TakvimSayfasi(api: api, rol: rol)),
                      kadroAc: () => widget.sekmeAc?.call(api.bransMetni('roster_label', M.kadro)),
                    ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                if (_hata != null) Padding(padding: const EdgeInsets.fromLTRB(8, 14, 8, 0), child: Text(_hata!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
            if (yonetici)
              for (final u in jsonSatirlar(_veri['license_warnings']))
                Padding(
                  padding: const EdgeInsets.only(top: 12),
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
                padding: const EdgeInsets.only(top: 12),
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
                padding: const EdgeInsets.only(top: 12),
                child: Kart(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    const Text(M.ornekAciklama, style: TextStyle(color: Renk.yazi, height: 1.4)),
                    const SizedBox(height: 10),
                    FilledButton.icon(onPressed: _mesgul ? null : _ornekDoldur, icon: const Icon(Icons.auto_awesome_rounded), label: const Text(M.ornekDoldur)),
                  ]),
                ),
              ),
            if (_veri.isNotEmpty) HavaUyarisi(api: api),
            if (!veli) ...[
              _bekleyen(Icons.videocam_outlined, M.videoBekleyen, 'videos_waiting', HocaGorevleriSayfasi(api: api)),
              _bekleyen(Icons.school_outlined, M.sinavBekliyor, 'exams_waiting', SinavOnaySayfasi(api: api)),
            ],
            if (veli) ...[
              const SizedBox(height: 16),
              if (!_mesgul && _hata == null && cocuklar.isEmpty) const Kart(child: Text(M.cocukYok, style: TextStyle(color: Renk.gri))),
              // Hep tek kart görünür; birden çok çocukta üstteki adlardan geçilir.
              if (cocuklar.length > 1) CocukSecici(api: api, cocuklar: cocuklar, secili: '${secili['id']}', sec: (id) => setState(() => _cocuk = id)),
              if (secili.isNotEmpty) CocukKarti(key: ValueKey('cocuk_${secili['id']}'), api: api, cocuk: secili, kardesler: [for (final c in cocuklar) if (c != secili) c], yenile: _yukle),
            ],
            if (!veli) ...[
              const SizedBox(height: 14),
              _kisayollar([
                (Icons.fact_check_outlined, M.yoklamalar, YoklamalarSayfasi(api: api, yonetici: yonetici)),
                (Icons.calendar_month_outlined, M.takvim, TakvimSayfasi(api: api, rol: rol)),
                (Icons.insights_rounded, M.istatistik, IstatistikSayfasi(api: api, yonetici: yonetici)),
                if (yonetici) (Icons.account_balance_wallet_outlined, M.kasa, KasaSayfasi(api: api)) else (Icons.newspaper_rounded, M.haberler, HaberlerSayfasi(api: api, rol: rol)),
              ]),
            ],
            if (yonetici && (int.tryParse('${_veri['trials_new']}') ?? 0) > 0)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Kart(
                  renk: Renk.yesilZemin,
                  onTap: () => _git(DenemelerSayfasi(api: api, yonetici: true)),
                  child: Row(children: [
                    const Icon(Icons.emoji_people_rounded, color: Renk.yesil),
                    const SizedBox(width: 10),
                    Expanded(child: Text(M.yeniBasvuru(int.parse('${_veri['trials_new']}')), style: const TextStyle(fontWeight: FontWeight.w600, color: Renk.yazi))),
                    const Icon(Icons.chevron_right_rounded, color: Renk.gri),
                  ]),
                ),
              ),
            if (!veli && denemeler.isNotEmpty) ...[
              Baslik(M.denemeBugun, tumu: () => _git(DenemelerSayfasi(api: api, yonetici: yonetici))),
              ListeKarti(girinti: 16, satirlar: [
                for (final d in denemeler)
                  InkWell(
                    onTap: () => _git(DenemelerSayfasi(api: api, yonetici: yonetici)),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      child: Row(children: [
                        Text('${d['start_time']}', style: TextStyle(color: Renk.ana, fontWeight: FontWeight.w700)),
                        const SizedBox(width: 14),
                        Expanded(child: Text('${d['child_name']} · ${d['birth_year']}', style: const TextStyle(color: Renk.yazi, fontWeight: FontWeight.w600))),
                        Text('${d['group_name'] ?? ''}', style: const TextStyle(color: Renk.gri, fontSize: 12.5)),
                      ]),
                    ),
                  ),
              ]),
            ],
            if (!veli) ...[
              Baslik(M.bugunkuIdmanlar, tumu: () => _git(TakvimSayfasi(api: api, rol: rol))),
              Kart(
                padding: EdgeInsets.zero,
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Padding(padding: const EdgeInsets.fromLTRB(8, 10, 8, 10), child: HaftaSeridi(idmanlar: jsonSatirlar(_veri['week']), sec: (d) => _git(TakvimSayfasi(api: api, rol: rol, gun: d)))),
                  const Divider(height: 1),
                  if (_mesgul && _veri.isEmpty) const SizedBox(height: 78) else GunCizelgesi(idmanlar: bugun, ac: (t) => _git(YoklamaSayfasi(api: api, idmanId: '${t['id']}', yonetici: yonetici))),
                ]),
              ),
            ],
            if (yonetici && ((int.tryParse('${aidat['count']}') ?? 0) > 0 || (int.tryParse('${aidat['missing']}') ?? 0) > 0)) ...[
              const Baslik(M.aidat),
              AidatOzeti(api: api, dokum: aidat, onTap: () => _git(AidatSayfasi(api: api))),
            ],
            if (!veli && sonuncu.isNotEmpty) ...[
              const Baslik(M.sonSonuc),
              SonucKarti(api: api, mac: sonuncu, kulupAdi: kulupAdi, onTap: () => macAc(sonuncu)),
            ],
            if (kulupMaclari.isNotEmpty) Baslik(kulupMaclari.any((m) => takimMaci(api, m)) ? M.kulubunMaclari : M.kulubunYarislari),
              ]),
            ),
            if (kulupMaclari.isNotEmpty) MacSeridi(api: api, maclar: kulupMaclari, kulupAdi: kulupAdi, ac: macAc),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (haberler.isNotEmpty) Baslik(M.haberler, tumu: () => _git(HaberlerSayfasi(api: api, rol: rol))),
              ]),
            ),
            if (haberler.isNotEmpty) HaberSeridi(api: api, haberler: haberler, ac: (h) => _git(HaberDetaySayfasi(api: api, haber: h, rol: rol))),
            if (yonetici)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  const Baslik(M.digerEkranlar),
                  IntrinsicHeight(
                    child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      GozKarti(simge: Icons.family_restroom_rounded, ad: M.veliEkrani, alt: M.veliEkraniAlt, onTap: () => onizlemeAc(context, api, 'parent')),
                      const SizedBox(width: 12),
                      GozKarti(simge: Icons.sports_rounded, ad: M.hocaEkrani, alt: M.hocaEkraniAlt, onTap: () => onizlemeAc(context, api, 'coach')),
                    ]),
                  ),
                ]),
              ),
          ]),
        ),
      ),
    ]);
  }
}
