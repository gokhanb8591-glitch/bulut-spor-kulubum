import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'aidat.dart';
import 'api.dart';
import 'form.dart';
import 'kadro.dart';
import 'maclar.dart';
import 'metinler.dart';
import 'paylas.dart';
import 'sporcu_yoklama.dart';
import 'tema.dart';

/// Velinin ana sayfasındaki çocuk kartı: sıradaki idman ve yanıtı, sıradaki maç, bu ayın devamı ve aidat tek yerde.
/// Başlığa dokununca kapanıp açılır.
class CocukKarti extends StatefulWidget {
  const CocukKarti({super.key, required this.api, required this.cocuk, required this.yenile, this.acik = true});
  final Api api;
  final Json cocuk;
  final Future<void> Function() yenile;
  final bool acik;
  @override
  State<CocukKarti> createState() => _CocukKartiState();
}

class _CocukKartiState extends State<CocukKarti> {
  late bool _acik = widget.acik;

  Future<void> _git(Widget sayfa) async {
    await Navigator.push(context, MaterialPageRoute<void>(builder: (_) => sayfa));
    if (mounted) await widget.yenile();
  }

  Widget _baslik(Json c) {
    final foto = '${c['photo_v'] ?? ''}'.isNotEmpty;
    return Semantics(
      button: true,
      expanded: _acik,
      child: InkWell(
        onTap: () => setState(() => _acik = !_acik),
        child: BransZemini(
          brans: '${widget.api.brans['key'] ?? ''}',
          simgeBoyutu: 150,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 8, 14),
            child: Row(children: [
              Container(
                width: 78,
                height: 78,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22), border: Border.all(color: Colors.white, width: 3), boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 10, offset: Offset(0, 4))]),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(19),
                  child: foto ? SporcuGorseli(api: widget.api, sporcu: c) : CustomPaint(painter: FormaFiguru(forma: '${c['jersey_no'] ?? ''}', ana: Renk.ana, ust: Renk.ust)),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${c['full_name']}', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 22, height: 1.12, fontWeight: FontWeight.w900)),
                  const SizedBox(height: 7),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 4),
                    decoration: BoxDecoration(color: const Color(0x33FFFFFF), borderRadius: BorderRadius.circular(20), border: Border.all(color: const Color(0x55FFFFFF))),
                    child: Text(['${c['group_name']}', if ('${c['position'] ?? ''}'.isNotEmpty) '${c['position']}'].join(' · '), style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w700)),
                  ),
                ]),
              ),
              AnimatedRotation(turns: _acik ? 0.5 : 0, duration: const Duration(milliseconds: 200), child: const Icon(Icons.expand_more, color: Colors.white, size: 32)),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _idman(Json c, Json t) {
    final hocalar = c['coaches'] is List ? (c['coaches'] as List).join(', ') : '';
    return KartBolumu(
      baslik: M.siradakiIdman,
      simge: Icons.event_available,
      children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          TakvimYapragi(tarih: '${t['training_date']}'),
          const SizedBox(width: 13),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${gunTarih(t['training_date'])} · ${t['start_time']}', style: const TextStyle(fontSize: 17, height: 1.2, fontWeight: FontWeight.w900, color: Renk.lacivert)),
              if (hocalar.isNotEmpty) BilgiSatiri(Icons.sports, '${M.hoca}: $hocalar'),
              if (t['duration_minutes'] != null) BilgiSatiri(Icons.schedule, '${t['duration_minutes']} dk'),
            ]),
          ),
        ]),
        SahaSatiri(ad: '${t['venue_name'] ?? ''}', adres: '${t['venue_address'] ?? ''}'),
        YanitDugmeleri(key: ValueKey('yanit_${c['id']}_${t['id']}'), api: widget.api, sporcuId: '${c['id']}', idman: t),
      ],
    );
  }

  Widget _mac(Json m) {
    final rakip = '${m['opponent'] ?? ''}';
    final kadroda = m['my_children'] is List && (m['my_children'] as List).contains(widget.cocuk['full_name']);
    return KartBolumu(
      baslik: '${M.siradaki} ${widget.api.bransMetni('event_label', M.mac).toLowerCase()}',
      simge: bransSimgesi('${widget.api.brans['key']}'),
      onTap: () => _git(MacDetaySayfasi(api: widget.api, macId: '${m['id']}', rol: 'parent', kulupAdi: '${widget.api.kulup['name']}')),
      children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          TakvimYapragi(tarih: '${m['match_date']}', renk: const Color(0xFFB85F00)),
          const SizedBox(width: 13),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(rakip.isEmpty ? '${m['title']}' : rakip, style: const TextStyle(fontSize: 17, height: 1.2, fontWeight: FontWeight.w900, color: Renk.lacivert)),
              BilgiSatiri(Icons.schedule, '${gunTarih(m['match_date'])} · ${m['start_time']}'),
              if (kadroda) const BilgiSatiri(Icons.check_circle, M.kadrodaKisa, renk: Renk.yesil),
            ]),
          ),
          const Icon(Icons.chevron_right, color: Renk.gri),
        ]),
        if ('${m['place'] ?? ''}'.isNotEmpty) SahaSatiri(ad: '${m['place']}', adres: ''),
      ],
    );
  }

  Widget _devam(Json c) {
    final ay = jsonHarita(c['month']);
    final toplam = int.tryParse('${ay['total']}') ?? 0;
    final gelen = int.tryParse('${ay['came']}') ?? 0;
    final son = c['recent'] is List ? c['recent'] as List : const [];
    return KartBolumu(
      onTap: () => _git(SporcuGecmisSayfasi(api: widget.api, sporcu: c)),
      children: [
        Row(children: [
          Icon(Icons.fact_check, size: 20, color: Renk.ana),
          const SizedBox(width: 8),
          Expanded(child: Text(toplam == 0 ? M.buAyYoklamaYok : M.buAyKatildi(toplam, gelen), style: const TextStyle(fontWeight: FontWeight.w800, color: Renk.lacivert, height: 1.25))),
          const Icon(Icons.chevron_right, color: Renk.gri),
        ]),
        if (toplam > 0) ...[
          const SizedBox(height: 10),
          ClipRRect(borderRadius: BorderRadius.circular(6), child: LinearProgressIndicator(value: gelen / toplam, minHeight: 10, color: katilimRengi((100 * gelen / toplam).round()), backgroundColor: const Color(0xFFDDE4EE))),
        ],
        if (son.isNotEmpty) ...[
          const SizedBox(height: 12),
          Row(children: [
            Expanded(child: Text(M.sonIdmanlar(son.length), style: const TextStyle(color: Renk.gri, fontSize: 13))),
            for (final d in son) Padding(padding: const EdgeInsets.only(left: 6), child: DurumRozeti(durum: '$d')),
          ]),
        ],
      ],
    );
  }

  Widget _aidat(Json c) {
    final borc = (c['debt'] as num?) ?? 0;
    final geciken = (c['overdue'] as num?) ?? 0;
    final renk = geciken > 0 ? Renk.kirmizi : (borc > 0 ? const Color(0xFF8A5300) : const Color(0xFF176B3F));
    final ode = borc > 0 && odemeBilgisiVar(widget.api);
    return Row(children: [
      Expanded(
        child: Material(
          color: geciken > 0 ? const Color(0xFFFBE0E0) : (borc > 0 ? const Color(0xFFFFF1D6) : const Color(0xFFDDF5E7)),
          borderRadius: BorderRadius.circular(16),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => _git(SporcuAidatSayfasi(api: widget.api, sporcuId: '${c['id']}', yonetici: false)),
            child: Container(
              constraints: const BoxConstraints(minHeight: 52),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(children: [
                Icon(borc > 0 ? Icons.account_balance_wallet : Icons.check_circle, color: renk, size: 22),
                const SizedBox(width: 10),
                Expanded(child: Text(borc > 0 ? '${geciken > 0 ? M.gecikenAidat : M.odenecekAidat}: ${widget.api.para(geciken > 0 ? geciken : borc)}' : M.aidatBorcuYok, style: TextStyle(fontWeight: FontWeight.w800, color: renk))),
                if (!ode) Icon(Icons.chevron_right, color: renk),
              ]),
            ),
          ),
        ),
      ),
      if (ode) ...[
        const SizedBox(width: 10),
        FilledButton(style: FilledButton.styleFrom(minimumSize: const Size(72, 52)), onPressed: () => odemeBilgisiAc(context, widget.api, '${c['full_name']}', borc), child: const Text(M.ode)),
      ],
    ]);
  }

  Widget _baglanti(IconData simge, String ad, Widget sayfa) => Expanded(
        child: TextButton.icon(
          style: TextButton.styleFrom(foregroundColor: Renk.ana, minimumSize: const Size(48, 48), padding: const EdgeInsets.symmetric(horizontal: 4)),
          onPressed: () => _git(sayfa),
          icon: Icon(simge, size: 20),
          label: FittedBox(fit: BoxFit.scaleDown, child: Text(ad, style: const TextStyle(fontWeight: FontWeight.w800))),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final c = widget.cocuk;
    final aktif = jsonEvet(c['is_active']);
    final idman = jsonHarita(c['next_training']);
    final mac = jsonHarita(c['next_match']);
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(26), boxShadow: [BoxShadow(color: Renk.ana.withValues(alpha: 0.22), blurRadius: 22, offset: const Offset(0, 10))]),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(26),
        clipBehavior: Clip.antiAlias,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _baslik(c),
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            alignment: Alignment.topCenter,
            child: !_acik
                ? const SizedBox(width: double.infinity)
                : Padding(
                    padding: const EdgeInsets.fromLTRB(14, 14, 14, 6),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      if (!aktif) const KartBolumu(children: [BilgiSatiri(Icons.info, M.pasifNot, renk: Renk.kirmizi)]),
                      if (idman.isNotEmpty) _idman(c, idman),
                      if (aktif && idman.isEmpty && c.containsKey('next_training')) const KartBolumu(children: [BilgiSatiri(Icons.event_busy, M.idmanPlanlanmadi)]),
                      if (mac.isNotEmpty) _mac(mac),
                      if (c['month'] != null) _devam(c),
                      _aidat(c),
                      const SizedBox(height: 4),
                      Row(children: [
                        if (aktif) _baglanti(Icons.date_range, M.digerIdmanlar, CocukIdmanlariSayfasi(api: widget.api, cocuk: c)),
                        _baglanti(Icons.badge, M.tumBilgiler, SporcuDetaySayfasi(api: widget.api, sporcu: c, yonetici: false, fotoYukleyebilir: false)),
                      ]),
                    ]),
                  ),
          ),
        ]),
      ),
    );
  }
}

/// Kartın içindeki açık zeminli bölüm.
class KartBolumu extends StatelessWidget {
  const KartBolumu({super.key, this.baslik, this.simge = Icons.event_available, this.onTap, required this.children});
  final String? baslik;
  final IconData simge;
  final VoidCallback? onTap;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Material(
          color: Color.lerp(Renk.ana, Colors.white, 0.955),
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: Color.lerp(Renk.ana, Colors.white, 0.85)!)),
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                if (baslik != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(children: [
                      Icon(simge, size: 18, color: Renk.ana),
                      const SizedBox(width: 7),
                      Expanded(child: Text(baslik!, style: TextStyle(fontSize: 14, color: Renk.ana, fontWeight: FontWeight.w800))),
                    ]),
                  ),
                ...children,
              ]),
            ),
          ),
        ),
      );
}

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
            Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: Text('${d.day}', style: const TextStyle(color: Renk.lacivert, fontSize: 24, height: 1.1, fontWeight: FontWeight.w900))),
          ]),
        ),
      ),
    );
  }
}

/// Saha adı ve yol tarifi düğmesi.
class SahaSatiri extends StatelessWidget {
  const SahaSatiri({super.key, required this.ad, required this.adres});
  final String ad;
  final String adres;
  @override
  Widget build(BuildContext context) {
    if (ad.isEmpty && adres.isEmpty) return const Padding(padding: EdgeInsets.only(top: 6), child: BilgiSatiri(Icons.place, M.sahaYok));
    final adresYazi = adres.isEmpty || adres.startsWith('https://') || RegExp(r'^[-\d., ]+$').hasMatch(adres) ? '' : adres;
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(children: [
        Icon(Icons.place, size: 18, color: Renk.ana),
        const SizedBox(width: 7),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(ad.isEmpty ? adresYazi : ad, style: const TextStyle(color: Renk.lacivert, fontWeight: FontWeight.w700)),
            if (ad.isNotEmpty && adresYazi.isNotEmpty) Text(adresYazi, style: const TextStyle(color: Renk.gri, fontSize: 12.5)),
          ]),
        ),
        TextButton.icon(
          style: TextButton.styleFrom(foregroundColor: Renk.ana, minimumSize: const Size(48, 48), padding: const EdgeInsets.symmetric(horizontal: 6)),
          onPressed: () => yolTarifiAc(context, ad, adres),
          icon: const Icon(Icons.directions, size: 20),
          label: const Text(M.yolTarifi, style: TextStyle(fontWeight: FontWeight.w800)),
        ),
      ]),
    );
  }
}

/// Katılacak ve Katılamayacak düğmeleri. Yanıt idman başlayana kadar değiştirilebilir.
class YanitDugmeleri extends StatefulWidget {
  const YanitDugmeleri({super.key, required this.api, required this.sporcuId, required this.idman});
  final Api api;
  final String sporcuId;

  /// Yanıt verilince satırdaki reply ve reason da güncellenir.
  final Json idman;
  @override
  State<YanitDugmeleri> createState() => _YanitDugmeleriState();
}

class _YanitDugmeleriState extends State<YanitDugmeleri> {
  bool _mesgul = false;

  Future<void> _gonder(String yanit) async {
    var mazeret = '';
    if (yanit == 'no') {
      final m = await mazeretSor(context, '${widget.idman['reason'] ?? ''}');
      if (m == null || !mounted) return;
      mazeret = m;
    }
    setState(() => _mesgul = true);
    try {
      await widget.api.istek('trainings/reply', method: 'POST', govde: {'athlete_id': widget.sporcuId, 'training_id': widget.idman['id'], 'reply': yanit, 'reason': mazeret});
      widget.idman['reply'] = yanit;
      widget.idman['reason'] = mazeret;
    } catch (e) {
      if (mounted) bilgiGoster(context, e.toString());
    }
    if (mounted) setState(() => _mesgul = false);
  }

  Widget _dugme(String yanit, String ad, IconData simge, Color renk) {
    final secili = widget.idman['reply'] == yanit;
    return Expanded(
      child: Semantics(
        selected: secili,
        child: OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            backgroundColor: secili ? renk : Colors.white,
            foregroundColor: secili ? Colors.white : renk,
            side: BorderSide(color: renk, width: 1.5),
            minimumSize: const Size(64, 50),
            padding: const EdgeInsets.symmetric(horizontal: 8),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
          onPressed: _mesgul ? null : () => _gonder(yanit),
          icon: Icon(simge, size: 20),
          label: FittedBox(fit: BoxFit.scaleDown, child: Text(ad, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15))),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.idman;
    final yanit = t['reply'];
    final mazeret = '${t['reason'] ?? ''}';
    final yazi = yanit == null ? null : '${M.yanitiniz}: ${yanit == 'yes' ? M.katilacak : M.katilamayacak}${mazeret.isEmpty ? '' : ' ($mazeret)'}';
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const SizedBox(height: 10),
      if (jsonEvet(t['can_reply']))
        Row(children: [_dugme('yes', M.katilacak, Icons.check, Renk.yesil), const SizedBox(width: 10), _dugme('no', M.katilamayacak, Icons.close, Renk.kirmizi)])
      else
        const Text(M.yanitKapandi, style: TextStyle(color: Renk.gri, fontSize: 13)),
      if (yazi == null && jsonEvet(t['can_reply'])) const Padding(padding: EdgeInsets.only(top: 9), child: Text(M.yanitBekliyor, style: TextStyle(fontWeight: FontWeight.w700, color: Color(0xFF8A5300)))),
      if (yazi != null) Padding(padding: const EdgeInsets.only(top: 9), child: Text(yazi, style: TextStyle(fontWeight: FontWeight.w800, color: yanit == 'yes' ? const Color(0xFF176B3F) : Renk.kirmizi))),
    ]);
  }
}

/// Hazır mazeretlerden seçtirir ya da yazdırır; vazgeçilirse null döner.
Future<String?> mazeretSor(BuildContext context, String ilk) async {
  final secim = await showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    builder: (c) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: 12),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Padding(padding: EdgeInsets.fromLTRB(20, 0, 20, 4), child: Text(M.mazeretBaslik, style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: Renk.lacivert))),
          const Padding(padding: EdgeInsets.fromLTRB(20, 0, 20, 8), child: Text(M.mazeretAciklama, style: TextStyle(color: Renk.gri))),
          for (final m in M.mazeretler) ListTile(title: Text(m, style: const TextStyle(fontWeight: FontWeight.w600)), trailing: const Icon(Icons.chevron_right), onTap: () => Navigator.pop(c, m)),
          ListTile(leading: Icon(Icons.edit, color: Renk.ana), title: Text(M.mazeretYaz, style: TextStyle(fontWeight: FontWeight.w700, color: Renk.ana)), onTap: () => Navigator.pop(c, '')),
        ]),
      ),
    ),
  );
  if (secim == null || secim.isNotEmpty || !context.mounted) return secim;
  String? yazilan;
  await formAc(context, baslik: M.mazeretBaslik, alanlar: const [Alan('reason', M.mazeret, tur: AlanTuru.uzunMetin, zorunlu: true)], ilk: {'reason': M.mazeretler.contains(ilk) ? '' : ilk}, kaydet: (d) async => yazilan = '${d['reason']}'.trim());
  return yazilan;
}

/// Çocuğun önündeki bütün idmanlar; her birine ya da bir tarih aralığına yanıt verilir.
class CocukIdmanlariSayfasi extends StatefulWidget {
  const CocukIdmanlariSayfasi({super.key, required this.api, required this.cocuk});
  final Api api;
  final Json cocuk;
  @override
  State<CocukIdmanlariSayfasi> createState() => _CocukIdmanlariSayfasiState();
}

class _CocukIdmanlariSayfasiState extends State<CocukIdmanlariSayfasi> with Yukleyici {
  @override
  Future<Json> getir() => widget.api.istek('child-trainings', sorgu: {'athlete_id': '${widget.cocuk['id']}'});

  Future<void> _aralik() async {
    final b = DateTime.now();
    final tamam = await formAc(
      context,
      baslik: M.aralikYanit,
      aciklama: M.aralikAciklama,
      alanlar: const [
        Alan('date_from', M.ilkGun, tur: AlanTuru.tarih, zorunlu: true),
        Alan('date_to', M.sonGun, tur: AlanTuru.tarih, zorunlu: true),
        Alan('reply', M.yanit, tur: AlanTuru.secim, secenekler: {'no': M.katilamayacak, 'yes': M.katilacak}, zorunlu: true),
        Alan('reason', M.mazeretGelmezse),
      ],
      ilk: {'athlete_id': widget.cocuk['id'], 'date_from': tarihYaz(b), 'date_to': tarihYaz(DateTime(b.year, b.month, b.day + 7)), 'reply': 'no'},
      kaydet: (d) => widget.api.istek('trainings/reply', method: 'POST', govde: d),
    );
    if (tamam && mounted) {
      bilgiGoster(context, M.kaydedildi);
      await yukle();
    }
  }

  @override
  Widget build(BuildContext context) {
    final satirlar = jsonSatirlar(veri['rows']);
    final hocalar = veri['coaches'] is List ? (veri['coaches'] as List).join(', ') : '';
    return Sayfa(
      api: widget.api,
      baslik: M.idmanlar,
      mesgul: mesgul,
      hata: hata,
      yenile: yukle,
      ustEk: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('${widget.cocuk['full_name']} · ${widget.cocuk['group_name']}', style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w800)),
        if (hocalar.isNotEmpty) Text('${M.hoca}: $hocalar', style: const TextStyle(color: Color(0xFFDCE9F7))),
      ]),
      cocuklar: [
        if (!mesgul && hata == null && satirlar.isEmpty) const BosDurum(simge: Icons.event_available, metin: M.idmanPlanlanmadi),
        if (satirlar.isNotEmpty) ...[
          FilledButton.icon(onPressed: mesgul ? null : _aralik, icon: const Icon(Icons.date_range), label: const Text(M.aralikYanit)),
          const SizedBox(height: 8),
          const Text(M.yanitNot, textAlign: TextAlign.center, style: TextStyle(color: Renk.gri, fontSize: 13)),
          const SizedBox(height: 14),
        ],
        for (final t in satirlar)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Kart(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  TakvimYapragi(tarih: '${t['training_date']}'),
                  const SizedBox(width: 13),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(gunTarih(t['training_date']), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: Renk.lacivert)),
                      Text('${t['start_time']} · ${t['duration_minutes']} dk', style: const TextStyle(color: Renk.gri, fontWeight: FontWeight.w600)),
                    ]),
                  ),
                  if ('${t['status']}' == 'cancelled') const Etiket((M.iptal, Color(0xFFFBE0E0), Color(0xFF9B2323))),
                ]),
                if ('${t['status']}' != 'cancelled') ...[
                  SahaSatiri(ad: '${t['venue_name'] ?? ''}', adres: '${t['venue_address'] ?? ''}'),
                  YanitDugmeleri(key: ValueKey('${t['id']}_${t['reply']}_${t['reason']}'), api: widget.api, sporcuId: '${widget.cocuk['id']}', idman: t),
                ],
              ]),
            ),
          ),
      ],
    );
  }
}

bool odemeBilgisiVar(Api api) => '${api.kulup['iban'] ?? ''}'.isNotEmpty || '${api.kulup['contact_phone'] ?? ''}'.isNotEmpty;
String ibanGoster(String s) => s.replaceAllMapped(RegExp('.{1,4}'), (m) => '${m[0]} ').trim();

/// Aidatın nasıl ödeneceği: IBAN'ı kopyala ya da kulübe WhatsApp'tan yaz.
Future<void> odemeBilgisiAc(BuildContext context, Api api, String cocukAdi, num borc) {
  final k = api.kulup;
  final iban = '${k['iban'] ?? ''}';
  final telefon = '${k['contact_phone'] ?? ''}';
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    builder: (c) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(cocukAdi, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Renk.lacivert)),
          Text('${M.odenecekAidat}: ${api.para(borc)}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Renk.kirmizi)),
          if (iban.isNotEmpty) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: Renk.soluk, borderRadius: BorderRadius.circular(16)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text(M.iban, style: TextStyle(color: Renk.gri, fontWeight: FontWeight.w600)),
                const SizedBox(height: 4),
                SelectableText(ibanGoster(iban), style: const TextStyle(fontSize: 18, height: 1.35, fontWeight: FontWeight.w900, color: Renk.lacivert)),
                if ('${k['iban_name'] ?? ''}'.isNotEmpty) Text('${M.alici}: ${k['iban_name']}', style: const TextStyle(color: Renk.lacivert, fontWeight: FontWeight.w600)),
              ]),
            ),
          ],
          if ('${k['pay_note'] ?? ''}'.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: Text('${k['pay_note']}', style: const TextStyle(color: Renk.gri))),
          const SizedBox(height: 16),
          if (iban.isNotEmpty)
            FilledButton.icon(
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: iban));
                if (!c.mounted) return;
                Navigator.pop(c);
                if (context.mounted) bilgiGoster(context, M.ibanKopyalandi);
              },
              icon: const Icon(Icons.copy),
              label: const Text(M.ibanKopyala),
            ),
          if (telefon.isNotEmpty) ...[
            const SizedBox(height: 10),
            FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: const Color(0xFF128C4B)),
              onPressed: () => whatsappAc(c, telefon, metin: M.odemeMesaji(cocukAdi)),
              icon: const Icon(Icons.chat),
              label: const Text(M.kulubeYaz),
            ),
          ],
        ]),
      ),
    ),
  );
}
