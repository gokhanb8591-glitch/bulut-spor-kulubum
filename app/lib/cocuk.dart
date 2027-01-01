import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'aidat.dart';
import 'api.dart';
import 'form.dart';
import 'gelisim.dart';
import 'gorevler.dart';
import 'gunluk.dart';
import 'kadro.dart';
import 'maclar.dart';
import 'metinler.dart';
import 'paylas.dart';
import 'sporcu_yoklama.dart';
import 'takvim.dart';
import 'tema.dart';

/// Birden çok çocukta kartın sırası: aktif olanlar, içlerinde idmanı en yakın olan başta.
List<Json> cocukSirasi(List<Json> cocuklar) {
  String an(Json c) {
    final t = jsonHarita(c['next_training']);
    return '${jsonEvet(c['is_active']) ? 0 : 1} ${t.isEmpty ? '9999' : '${t['training_date']} ${t['start_time']}'}';
  }

  final sirali = cocuklar.indexed.toList()..sort((a, b) => an(a.$2) == an(b.$2) ? a.$1 - b.$1 : an(a.$2).compareTo(an(b.$2)));
  return [for (final (_, c) in sirali) c];
}

/// "Diğer idmanlar" listesi: çocuğun sonraki idmanları ve kardeşlerin sıradaki idmanı, tarih sırasıyla.
List<(Json, Json)> digerIdmanlar(Json cocuk, List<Json> kardesler) {
  final liste = [
    for (final t in jsonSatirlar(cocuk['upcoming'])) (cocuk, t),
    for (final k in kardesler)
      if (jsonHarita(k['next_training']).isNotEmpty) (k, jsonHarita(k['next_training'])),
  ];
  String an((Json, Json) x) => '${x.$2['training_date']} ${x.$2['start_time']}';
  return liste..sort((a, b) => an(a).compareTo(an(b)));
}

/// Velinin ana sayfasındaki tek çocuk kartı: aidat, sıradaki idman ve yanıtı, bu ayın devamı. Diğer idmanlar düğmeyle açılır.
/// Başlığa dokununca kapanıp açılır.
class CocukKarti extends StatefulWidget {
  const CocukKarti({super.key, required this.api, required this.cocuk, required this.yenile, this.acik = true, this.kardesler = const []});
  final Api api;
  final Json cocuk;

  /// Velinin diğer çocukları; idmanları "Diğer idmanlar" altında adlarıyla yazar.
  final List<Json> kardesler;
  final Future<void> Function() yenile;
  final bool acik;
  @override
  State<CocukKarti> createState() => _CocukKartiState();
}

class _CocukKartiState extends State<CocukKarti> {
  late bool _acik = widget.acik;
  bool _digerleri = false;

  Future<void> _git(Widget sayfa) async {
    await Navigator.push(context, MaterialPageRoute<void>(builder: (_) => sayfa));
    if (mounted) await widget.yenile();
  }

  Widget _baslik(Json c) {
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
                width: 64,
                height: 64,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), border: Border.all(color: Colors.white, width: 2), boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 10, offset: Offset(0, 4))]),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: SporcuGorseli(api: widget.api, sporcu: c),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${c['full_name']}', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 19, letterSpacing: -0.4, height: 1.15, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  Text(['${c['group_name']}', if ('${c['position'] ?? ''}'.isNotEmpty) '${c['position']}'].join(' · '), style: const TextStyle(color: Renk.panelYazi, fontSize: 13, fontWeight: FontWeight.w500)),
                ]),
              ),
              AnimatedRotation(turns: _acik ? 0.5 : 0, duration: const Duration(milliseconds: 200), child: const Icon(Icons.expand_more_rounded, color: Colors.white, size: 26)),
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
      simge: Icons.event_available_rounded,
      children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          TakvimYapragi(tarih: '${t['training_date']}'),
          const SizedBox(width: 13),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${gunTarih(t['training_date'])} · ${t['start_time']}', style: const TextStyle(fontSize: 15, letterSpacing: -0.2, height: 1.3, fontWeight: FontWeight.w600, color: Renk.yazi)),
              if (hocalar.isNotEmpty) BilgiSatiri(Icons.sports_rounded, '${M.hoca}: $hocalar'),
              if (t['duration_minutes'] != null) BilgiSatiri(Icons.schedule_rounded, '${t['duration_minutes']} dk'),
            ]),
          ),
        ]),
        SahaSatiri(ad: '${t['venue_name'] ?? ''}', adres: '${t['venue_address'] ?? ''}'),
        YanitDugmeleri(key: ValueKey('yanit_${c['id']}_${t['id']}'), api: widget.api, sporcuId: '${c['id']}', idman: t),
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
          Icon(Icons.fact_check_rounded, size: 20, color: Renk.ana),
          const SizedBox(width: 8),
          Expanded(child: Text(toplam == 0 ? M.buAyYoklamaYok : M.buAyKatildi(toplam, gelen), style: const TextStyle(fontWeight: FontWeight.w600, color: Renk.yazi, height: 1.25))),
          const Icon(Icons.chevron_right_rounded, color: Renk.gri),
        ]),
        if (toplam > 0) ...[
          const SizedBox(height: 10),
          ClipRRect(borderRadius: BorderRadius.circular(6), child: LinearProgressIndicator(value: gelen / toplam, minHeight: 6, color: katilimRengi((100 * gelen / toplam).round()), backgroundColor: Renk.griZemin)),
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
    final renk = geciken > 0 ? Renk.kirmizi : (borc > 0 ? Renk.koyuTuruncu : Renk.yesil);
    final ode = borc > 0 && odemeBilgisiVar(widget.api);
    return Row(children: [
      Expanded(
        child: Material(
          color: geciken > 0 ? Renk.kirmiziZemin : (borc > 0 ? Renk.turuncuZemin : Renk.yesilZemin),
          borderRadius: BorderRadius.circular(16),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => _git(SporcuAidatSayfasi(api: widget.api, sporcuId: '${c['id']}', yonetici: false)),
            child: Container(
              constraints: const BoxConstraints(minHeight: 52),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(children: [
                Icon(borc > 0 ? Icons.account_balance_wallet_rounded : Icons.check_circle_rounded, color: renk, size: 22),
                const SizedBox(width: 10),
                Expanded(child: Text(borc > 0 ? '${geciken > 0 ? M.gecikenAidat : M.odenecekAidat}: ${widget.api.para(geciken > 0 ? geciken : borc)}' : M.aidatBorcuYok, style: TextStyle(fontWeight: FontWeight.w600, color: renk))),
                if (!ode) Icon(Icons.chevron_right_rounded, color: renk),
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

  /// Oyuncu kartı, evde görev, sınav ve asistan; eski sunucuda görünmez.
  Widget _kisayollar(Json c) {
    final gorev = int.tryParse('${c['open_tasks']}') ?? 0;
    final puan = int.tryParse('${c['overall']}');
    final id = '${c['id']}';
    Widget dugme(IconData simge, String ad, Widget sayfa, {String? sayi, Color? sayiRengi}) => Expanded(
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => _git(sayfa),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(children: [
                Badge(
                  isLabelVisible: sayi != null,
                  label: Text(sayi ?? ''),
                  backgroundColor: sayiRengi ?? Renk.kirmizi,
                  largeSize: 20,
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  textStyle: const TextStyle(fontFamily: 'Jakarta', fontSize: 11.5, fontWeight: FontWeight.w800),
                  offset: const Offset(9, -5),
                  child: SimgeRozeti(simge, boyut: 46),
                ),
                const SizedBox(height: 7),
                FittedBox(fit: BoxFit.scaleDown, child: Text(ad, style: const TextStyle(color: Renk.yazi, fontSize: 12, fontWeight: FontWeight.w600))),
              ]),
            ),
          ),
        );
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 12, 10, 6),
      child: Row(children: [
        dugme(Icons.style_rounded, M.gelisim, GelisimSayfasi(api: widget.api, sporcuId: id), sayi: puan == null ? null : '$puan', sayiRengi: puan == null ? null : kartSeviyesi(puan).$3),
        dugme(Icons.home_work_rounded, M.gorevlerKisa, GorevlerSayfasi(api: widget.api, sporcuId: id), sayi: gorev > 0 ? '$gorev' : null),
        dugme(Icons.school_rounded, M.sinavKisa, SinavlarSayfasi(api: widget.api, sporcuId: id)),
        dugme(Icons.forum_rounded, M.asistanKisa, asistanSayfasi(widget.api)),
      ]),
    );
  }

  Widget _baglanti(IconData simge, String ad, Widget sayfa) => Expanded(
        child: TextButton.icon(
          style: TextButton.styleFrom(foregroundColor: Renk.ana, minimumSize: const Size(48, 48), padding: const EdgeInsets.symmetric(horizontal: 4)),
          onPressed: () => _git(sayfa),
          icon: Icon(simge, size: 20),
          label: FittedBox(fit: BoxFit.scaleDown, child: Text(ad, style: const TextStyle(fontWeight: FontWeight.w600))),
        ),
      );

  /// "Diğer idmanlar"a basınca kartın içinde açılan sıradaki idmanlar.
  List<Widget> _siradakiler(Json c) {
    final liste = digerIdmanlar(c, widget.kardesler);
    return [
      const Divider(height: 1),
      if (liste.isEmpty) const Padding(padding: EdgeInsets.fromLTRB(18, 14, 18, 2), child: Text(M.idmanPlanlanmadi, style: TextStyle(color: Renk.gri))),
      for (final (i, (k, t)) in liste.indexed) ...[
        if (i > 0) const Divider(height: 1, indent: 77),
        IdmanSatiri(key: ValueKey('sira_${k['id']}_${t['id']}'), api: widget.api, sporcuId: '${k['id']}', idman: t, kisi: widget.kardesler.isEmpty ? null : '${'${k['full_name']}'.split(' ').first} · ${k['group_name']}'),
      ],
      Padding(
        padding: const EdgeInsets.fromLTRB(14, 8, 14, 10),
        child: OutlinedButton.icon(
          style: OutlinedButton.styleFrom(foregroundColor: Renk.ana, minimumSize: const Size(64, 48)),
          onPressed: () => _git(CocukIdmanlariSayfasi(api: widget.api, cocuk: c)),
          icon: const Icon(Icons.calendar_view_week_rounded, size: 20),
          label: const Text(M.tumIdmanlar),
        ),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.cocuk;
    final aktif = jsonEvet(c['is_active']);
    final idman = jsonHarita(c['next_training']);
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(24), boxShadow: Kart.golge),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        clipBehavior: Clip.antiAlias,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _baslik(c),
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            alignment: Alignment.topCenter,
            child: !_acik
                ? const SizedBox(width: double.infinity)
                : Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      if (!aktif) const KartBolumu(children: [BilgiSatiri(Icons.info_rounded, M.pasifNot, renk: Renk.kirmizi)]),
                      if (widget.api.rol != 'athlete') Padding(padding: const EdgeInsets.fromLTRB(14, 14, 14, 2), child: _aidat(c)),
                      if (jsonHarita(c['arrival']).isNotEmpty) GelisDurumu(ad: '${c['full_name']}', durum: jsonHarita(c['arrival'])),
                      if (c.containsKey('open_tasks')) _kisayollar(c),
                      if (idman.isNotEmpty) _idman(c, idman),
                      if (aktif && idman.isEmpty && c.containsKey('next_training')) const KartBolumu(children: [BilgiSatiri(Icons.event_busy_rounded, M.idmanPlanlanmadi)]),
                      if (c['month'] != null) _devam(c),
                      const SizedBox(height: 4),
                      Row(children: [
                        if (aktif)
                          Expanded(
                            child: TextButton.icon(
                              style: TextButton.styleFrom(foregroundColor: Renk.ana, minimumSize: const Size(48, 48), padding: const EdgeInsets.symmetric(horizontal: 4)),
                              // Eski sunucu sıradaki idmanları göndermez; o durumda sayfa açılır.
                              onPressed: () => c['upcoming'] is List ? setState(() => _digerleri = !_digerleri) : _git(CocukIdmanlariSayfasi(api: widget.api, cocuk: c)),
                              icon: Icon(_digerleri ? Icons.expand_less_rounded : Icons.date_range_rounded, size: 20),
                              label: const FittedBox(fit: BoxFit.scaleDown, child: Text(M.digerIdmanlar, style: TextStyle(fontWeight: FontWeight.w600))),
                            ),
                          ),
                        _baglanti(Icons.badge_rounded, M.tumBilgiler, SporcuDetaySayfasi(api: widget.api, sporcu: c, yonetici: false, fotoYukleyebilir: false)),
                      ]),
                      if (_digerleri) ..._siradakiler(c),
                    ]),
                  ),
          ),
        ]),
      ),
    );
  }
}

/// Asistanın cevaplarından açılan sayfalarıyla birlikte.
Widget asistanSayfasi(Api api) => AsistanSayfasi(
      api: api,
      ac: (hedef, id) => switch (hedef) {
        'dues' when api.rol == 'parent' => VeliAidatSayfasi(api: api),
        'trainings' => TakvimSayfasi(api: api, rol: api.rol),
        'matches' => MaclarSayfasi(api: api, rol: api.rol, kulupAdi: '${api.kulup['name']}'),
        'attendance' when id != null => SporcuGecmisSayfasi(api: api, sporcu: {'id': id}),
        'card' when id != null => GelisimSayfasi(api: api, sporcuId: id),
        'exams' when id != null => SinavlarSayfasi(api: api, sporcuId: id),
        _ => null,
      },
    );

/// Kartın içindeki bölüm; altında ince bir çizgi vardır.
class KartBolumu extends StatelessWidget {
  const KartBolumu({super.key, this.baslik, this.simge = Icons.event_available_rounded, this.onTap, required this.children});
  final String? baslik;
  final IconData simge;
  final VoidCallback? onTap;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 14, 16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (baslik != null) Padding(padding: const EdgeInsets.only(bottom: 11), child: Text(baslik!, style: const TextStyle(fontSize: 12.5, color: Renk.gri, fontWeight: FontWeight.w500))),
              ...children,
            ]),
          ),
        ),
        const Divider(height: 1),
      ]);
}

/// Saha adı ve yol tarifi düğmesi.
class SahaSatiri extends StatelessWidget {
  const SahaSatiri({super.key, required this.ad, required this.adres});
  final String ad;
  final String adres;
  @override
  Widget build(BuildContext context) {
    if (ad.isEmpty && adres.isEmpty) return const Padding(padding: EdgeInsets.only(top: 6), child: BilgiSatiri(Icons.place_rounded, M.sahaYok));
    final adresYazi = adres.isEmpty || adres.startsWith('https://') || RegExp(r'^[-\d., ]+$').hasMatch(adres) ? '' : adres;
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(children: [
        Icon(Icons.place_rounded, size: 18, color: Renk.ana),
        const SizedBox(width: 7),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(ad.isEmpty ? adresYazi : ad, style: const TextStyle(color: Renk.yazi, fontWeight: FontWeight.w600)),
            if (ad.isNotEmpty && adresYazi.isNotEmpty) Text(adresYazi, style: const TextStyle(color: Renk.gri, fontSize: 12.5)),
          ]),
        ),
        TextButton.icon(
          style: TextButton.styleFrom(foregroundColor: Renk.ana, minimumSize: const Size(48, 48), padding: const EdgeInsets.symmetric(horizontal: 6)),
          onPressed: () => yolTarifiAc(context, ad, adres),
          icon: const Icon(Icons.directions_rounded, size: 20),
          label: const Text(M.yolTarifi, style: TextStyle(fontWeight: FontWeight.w600)),
        ),
      ]),
    );
  }
}

/// Katılacak ve Katılamayacak düğmeleri. Yanıt idman başlayana kadar değiştirilebilir.
class YanitDugmeleri extends StatefulWidget {
  const YanitDugmeleri({super.key, required this.api, required this.sporcuId, required this.idman, this.degisti});
  final Api api;
  final String sporcuId;

  /// Yanıt verilince satırdaki reply ve reason da güncellenir.
  final Json idman;
  final VoidCallback? degisti;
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
      widget.degisti?.call();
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
            side: BorderSide(color: secili ? renk : Renk.cizgi, width: 1.2),
            minimumSize: const Size(64, 46),
            padding: const EdgeInsets.symmetric(horizontal: 8),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
          onPressed: _mesgul ? null : () => _gonder(yanit),
          icon: Icon(simge, size: 20),
          label: FittedBox(fit: BoxFit.scaleDown, child: Text(ad, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14))),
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
        Row(children: [_dugme('yes', M.katilacak, Icons.check_rounded, Renk.yesil), const SizedBox(width: 10), _dugme('no', M.katilamayacak, Icons.close_rounded, Renk.kirmizi)])
      else
        const Text(M.yanitKapandi, style: TextStyle(color: Renk.gri, fontSize: 13)),
      if (yazi == null && jsonEvet(t['can_reply'])) const Padding(padding: EdgeInsets.only(top: 9), child: Text(M.yanitBekliyor, style: TextStyle(fontWeight: FontWeight.w600, color: Renk.koyuTuruncu))),
      if (yazi != null) Padding(padding: const EdgeInsets.only(top: 9), child: Text(yazi, style: TextStyle(fontWeight: FontWeight.w600, color: yanit == 'yes' ? Renk.yesil : Renk.kirmizi))),
    ]);
  }
}

/// Hazır mazeretlerden seçtirir ya da yazdırır; vazgeçilirse null döner.
Future<String?> mazeretSor(BuildContext context, String ilk) async {
  final secim = await showModalBottomSheet<String>(
    context: context,
    useRootNavigator: true,
    showDragHandle: true,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    builder: (c) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: 12),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Padding(padding: EdgeInsets.fromLTRB(20, 0, 20, 4), child: Text(M.mazeretBaslik, style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: Renk.yazi))),
          const Padding(padding: EdgeInsets.fromLTRB(20, 0, 20, 8), child: Text(M.mazeretAciklama, style: TextStyle(color: Renk.gri))),
          for (final m in M.mazeretler) ListTile(title: Text(m, style: const TextStyle(fontWeight: FontWeight.w600)), trailing: const Icon(Icons.chevron_right_rounded), onTap: () => Navigator.pop(c, m)),
          ListTile(leading: Icon(Icons.edit_rounded, color: Renk.ana), title: Text(M.mazeretYaz, style: TextStyle(fontWeight: FontWeight.w600, color: Renk.ana)), onTap: () => Navigator.pop(c, '')),
        ]),
      ),
    ),
  );
  if (secim == null || secim.isNotEmpty || !context.mounted) return secim;
  String? yazilan;
  await formAc(context, baslik: M.mazeretBaslik, alanlar: const [Alan('reason', M.mazeret, tur: AlanTuru.uzunMetin, zorunlu: true)], ilk: {'reason': M.mazeretler.contains(ilk) ? '' : ilk}, kaydet: (d) async => yazilan = '${d['reason']}'.trim());
  return yazilan;
}

/// Tek satırlık idman: gün, saat, saha ve verilen yanıt. Dokununca yol tarifi ve yanıt düğmeleri açılır.
class IdmanSatiri extends StatefulWidget {
  const IdmanSatiri({super.key, required this.api, required this.sporcuId, required this.idman, this.acik = false, this.kisi});
  final Api api;
  final String sporcuId;
  final Json idman;
  final bool acik;

  /// Birden çok çocuğun idmanı aynı listedeyse kimin olduğu.
  final String? kisi;
  @override
  State<IdmanSatiri> createState() => _IdmanSatiriState();
}

class _IdmanSatiriState extends State<IdmanSatiri> {
  late bool _acik = widget.acik;

  (String, Color, Color) _etiket(Json t) => switch (t['reply']) {
        'yes' => (M.katilacak, Renk.yesilZemin, Renk.yesil),
        'no' => (M.katilamayacak, Renk.kirmiziZemin, Renk.kirmizi),
        _ => (M.yanitla, Renk.turuncuZemin, Renk.koyuTuruncu),
      };

  @override
  Widget build(BuildContext context) {
    final t = widget.idman;
    final iptal = '${t['status']}' == 'cancelled';
    final gun = DateTime.tryParse('${t['training_date']}');
    final saha = '${t['venue_name'] ?? ''}';
    final etiket = iptal ? const Etiket((M.iptal, Renk.kirmiziZemin, Renk.kirmizi)) : (t['reply'] != null || jsonEvet(t['can_reply']) ? Etiket(_etiket(t)) : null);
    // Dar ekranda ya da uzun yanıtta etiket yazının altına iner, gün ve saat kesilmez.
    final altta = MediaQuery.sizeOf(context).width < 360 || t['reply'] == 'no';
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Semantics(
        button: !iptal,
        expanded: _acik,
        child: InkWell(
          onTap: iptal ? null : () => setState(() => _acik = !_acik),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
            child: Row(children: [
              TakvimYapragi(tarih: '${t['training_date']}', renk: iptal ? Renk.gri : null),
              const SizedBox(width: 13),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${gun == null ? '' : '${M.gunler['${gun.weekday}']} · '}${t['start_time']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14.5, letterSpacing: -0.2, fontWeight: FontWeight.w600, color: iptal ? Renk.gri : Renk.yazi, decoration: iptal ? TextDecoration.lineThrough : null)),
                  if (widget.kisi != null) Padding(padding: const EdgeInsets.only(top: 2), child: Text(widget.kisi!, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: Renk.ana, fontSize: 12.5, fontWeight: FontWeight.w600))),
                  const SizedBox(height: 3),
                  Text([if (saha.isNotEmpty) saha, '${t['duration_minutes']} dk'].join(' · '), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Renk.gri, fontSize: 12.5)),
                  if (altta && etiket != null) Padding(padding: const EdgeInsets.only(top: 6), child: etiket),
                ]),
              ),
              const SizedBox(width: 8),
              if (!altta && etiket != null) etiket,
              if (!iptal) AnimatedRotation(turns: _acik ? 0.5 : 0, duration: const Duration(milliseconds: 180), child: const Icon(Icons.expand_more_rounded, color: Color(0xFFB4BBC7), size: 22)),
            ]),
          ),
        ),
      ),
      if (_acik && !iptal)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 14, 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SahaSatiri(ad: saha, adres: '${t['venue_address'] ?? ''}'),
            YanitDugmeleri(api: widget.api, sporcuId: widget.sporcuId, idman: t, degisti: () => setState(() {})),
          ]),
        ),
    ]);
  }
}

/// İdmanın hangi başlığın altına yazılacağı: bu hafta, gelecek hafta ya da ayın adı.
String idmanBolumu(dynamic tarih, [DateTime? simdi]) {
  final d = DateTime.tryParse('$tarih');
  if (d == null) return '';
  final s = simdi ?? DateTime.now();
  final hafta = DateTime.utc(d.year, d.month, d.day).difference(DateTime.utc(s.year, s.month, s.day - (s.weekday - 1))).inDays ~/ 7;
  return hafta <= 0 ? M.buHafta : (hafta == 1 ? M.gelecekHafta : '${M.aylar[d.month - 1]} ${d.year}');
}

/// Çocuğun bütün idmanları: gelecektekiler ve yoklaması alınmış olanlar. Gelecek idmanların her birine ya da bir tarih aralığına yanıt verilir.
class CocukIdmanlariSayfasi extends StatefulWidget {
  const CocukIdmanlariSayfasi({super.key, required this.api, required this.cocuk});
  final Api api;
  final Json cocuk;
  @override
  State<CocukIdmanlariSayfasi> createState() => _CocukIdmanlariSayfasiState();
}

class _CocukIdmanlariSayfasiState extends State<CocukIdmanlariSayfasi> with Yukleyici {
  int _sekme = 0;

  @override
  Future<Json> getir() async {
    final id = {'athlete_id': '${widget.cocuk['id']}'};
    final r = await Future.wait([widget.api.istek('child-trainings', sorgu: id), widget.api.istek('athlete-attendance', sorgu: id)]);
    return {...r[0], 'past': r[1]['rows']};
  }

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
    final hocalar = veri['coaches'] is List ? (veri['coaches'] as List).join(', ') : '';
    final gelecek = jsonSatirlar(veri['rows']);
    final gecmis = jsonSatirlar(veri['past']);
    final gelen = gecmis.where((r) => r['status'] == 'present' || r['status'] == 'late').length;
    final yanitsiz = gelecek.where((t) => t['reply'] == null && jsonEvet(t['can_reply'])).length;
    Map<String, List<Json>> bolumle(List<Json> l, String Function(Json) ad) {
      final o = <String, List<Json>>{};
      for (final t in l) {
        (o[ad(t)] ??= []).add(t);
      }
      return o;
    }

    return Sayfa(
      api: widget.api,
      baslik: M.idmanlar,
      mesgul: mesgul,
      hata: hata,
      yenile: yukle,
      ustEk: Row(children: [
        Container(padding: const EdgeInsets.all(2), decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle), child: Avatar(api: widget.api, id: widget.cocuk['id'], ad: '${widget.cocuk['full_name']}', surum: widget.cocuk['photo_v'], boyut: 52)),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${widget.cocuk['full_name']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 18, letterSpacing: -0.3, fontWeight: FontWeight.w700)),
            const SizedBox(height: 2),
            Text(['${widget.cocuk['group_name']}', if (hocalar.isNotEmpty) '${M.hoca}: $hocalar'].join(' · '), style: const TextStyle(color: Renk.panelYazi, fontSize: 13, height: 1.35)),
            if (gecmis.isNotEmpty) Text('${gecmis.length} idmanın $gelen tanesine katıldı', style: TextStyle(color: Renk.vurgu, fontSize: 13, height: 1.5, fontWeight: FontWeight.w600)),
          ]),
        ),
      ]),
      cocuklar: veri.isEmpty
          ? const []
          : [
              Sekmeler(adlar: ['${M.gelecek} (${gelecek.length})', '${M.gecmis} (${gecmis.length})'], secili: _sekme, sec: (i) => setState(() => _sekme = i)),
              if (_sekme == 0) ...[
                if (gelecek.isEmpty) const BosDurum(simge: Icons.event_available_rounded, metin: M.idmanPlanlanmadi),
                if (yanitsiz > 0) ...[
                  const SizedBox(height: 14),
                  OutlinedButton.icon(style: OutlinedButton.styleFrom(foregroundColor: Renk.ana, backgroundColor: Colors.white, minimumSize: const Size(64, 48)), onPressed: mesgul ? null : _aralik, icon: const Icon(Icons.date_range_rounded, size: 20), label: const FittedBox(child: Text(M.aralikYanit))),
                ],
                for (final b in bolumle(gelecek, (t) => idmanBolumu(t['training_date'])).entries) ...[
                  Baslik(b.key),
                  ListeKarti(girinti: 77, satirlar: [for (final t in b.value) IdmanSatiri(key: ValueKey('${t['id']}_${t['reply']}_${t['reason']}'), api: widget.api, sporcuId: '${widget.cocuk['id']}', idman: t, acik: identical(t, gelecek.first))]),
                ],
                if (gelecek.isNotEmpty) const Padding(padding: EdgeInsets.fromLTRB(4, 14, 4, 0), child: Text(M.yanitNot, textAlign: TextAlign.center, style: TextStyle(color: Renk.gri, fontSize: 13, height: 1.4))),
              ] else ...[
                if (gecmis.isEmpty) const BosDurum(simge: Icons.fact_check_outlined, metin: M.gecmisYok),
                for (final b in bolumle(gecmis, (t) => ayAdi('${t['training_date']}'.substring(0, 7))).entries) ...[
                  Baslik(b.key),
                  ListeKarti(girinti: 77, satirlar: [
                    for (final r in b.value)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(14, 12, 16, 12),
                        child: Row(children: [
                          TakvimYapragi(tarih: '${r['training_date']}'),
                          const SizedBox(width: 13),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text('${M.gunler['${DateTime.parse('${r['training_date']}').weekday}']} · ${r['start_time']}', style: const TextStyle(fontSize: 14.5, letterSpacing: -0.2, fontWeight: FontWeight.w600, color: Renk.yazi)),
                              const SizedBox(height: 3),
                              Text([M.yoklamaDurumlari['${r['status']}'] ?? '${r['status']}', if (r['late_minutes'] != null) '${r['late_minutes']} dk', if ('${r['note'] ?? ''}'.isNotEmpty) '${r['note']}'].join(' · '), style: const TextStyle(color: Renk.gri, fontSize: 12.5)),
                            ]),
                          ),
                          const SizedBox(width: 8),
                          DurumRozeti(durum: '${r['status']}', boyut: 32),
                        ]),
                      ),
                  ]),
                ],
              ],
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
    useRootNavigator: true,
    showDragHandle: true,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    builder: (c) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(cocukAdi, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: Renk.yazi)),
          Text('${M.odenecekAidat}: ${api.para(borc)}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Renk.kirmizi)),
          if (iban.isNotEmpty) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: Renk.soluk, borderRadius: BorderRadius.circular(16)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text(M.iban, style: TextStyle(color: Renk.gri, fontWeight: FontWeight.w600)),
                const SizedBox(height: 4),
                SelectableText(ibanGoster(iban), style: const TextStyle(fontSize: 18, height: 1.35, fontWeight: FontWeight.w700, color: Renk.yazi)),
                if ('${k['iban_name'] ?? ''}'.isNotEmpty) Text('${M.alici}: ${k['iban_name']}', style: const TextStyle(color: Renk.yazi, fontWeight: FontWeight.w600)),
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
              icon: const Icon(Icons.copy_rounded),
              label: const Text(M.ibanKopyala),
            ),
          if (telefon.isNotEmpty) ...[
            const SizedBox(height: 10),
            FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: const Color(0xFF128C4B)),
              onPressed: () => whatsappAc(c, telefon, metin: M.odemeMesaji(cocukAdi)),
              icon: const Icon(Icons.chat_rounded),
              label: const Text(M.kulubeYaz),
            ),
          ],
        ]),
      ),
    ),
  );
}
