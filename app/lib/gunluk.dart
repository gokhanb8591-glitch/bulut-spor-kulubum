import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import 'api.dart';
import 'form.dart';
import 'maclar.dart';
import 'metinler.dart';
import 'paylas.dart';
import 'tema.dart';

int _n(dynamic v) => int.tryParse('$v') ?? 0;
String _ilkAd(dynamic ad) => '$ad'.trim().split(' ').first;

/// Açık alandaki idman için hava uyarısı; yalnız uyarı varsa görünür.
class HavaUyarisi extends StatefulWidget {
  const HavaUyarisi({super.key, required this.api});
  final Api api;
  @override
  State<HavaUyarisi> createState() => _HavaUyarisiState();
}

class _HavaUyarisiState extends State<HavaUyarisi> {
  List<Json> _rows = [];

  @override
  void initState() {
    super.initState();
    _yukle();
  }

  Future<void> _yukle() async {
    try {
      final d = await widget.api.istek('weather');
      if (mounted) setState(() => _rows = [for (final r in jsonSatirlar(d['rows'])) if ('${r['warn']}'.isNotEmpty) r]);
    } catch (_) {
      // Hava bilgisi gelmezse ana sayfa uyarısız görünür.
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_rows.isEmpty) return const SizedBox.shrink();
    final r = _rows.first;
    final agir = jsonEvet(r['severe']);
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Kart(
        renk: agir ? Renk.kirmiziZemin : Renk.turuncuZemin,
        child: Row(children: [
          Icon(agir ? Icons.thunderstorm_rounded : Icons.umbrella_rounded, color: agir ? Renk.kirmizi : Renk.koyuTuruncu, size: 28),
          const SizedBox(width: 13),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${r['warn']}', style: const TextStyle(color: Renk.yazi, height: 1.35, fontWeight: FontWeight.w700)),
              Text('${r['group_name']} · ${gunTarih(r['training_date'])} ${r['start_time']} · ${r['temp']}°', style: const TextStyle(color: Renk.yazi, fontSize: 13, height: 1.4)),
              const Text(M.havaKaynak, style: TextStyle(color: Renk.gri, fontSize: 11.5)),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// İdman sonunda çocukların velisine teslimi.
class TeslimSayfasi extends StatefulWidget {
  const TeslimSayfasi({super.key, required this.api, required this.idmanId});
  final Api api;
  final String idmanId;
  @override
  State<TeslimSayfasi> createState() => _TeslimSayfasiState();
}

class _TeslimSayfasiState extends State<TeslimSayfasi> with Yukleyici {
  bool _is = false;

  @override
  Future<Json> getir() => eskiyeDayan(() => widget.api.istek('handover', sorgu: {'training_id': widget.idmanId}));

  Future<void> _gonder(List<dynamic> idler, {String kim = '', bool geri = false}) async {
    setState(() => _is = true);
    try {
      final d = await widget.api.istek('handover', method: 'POST', govde: {'training_id': widget.idmanId, 'athlete_ids': idler, 'with': kim, if (geri) 'undo': 1});
      if (mounted) setState(() => veri = d);
    } catch (e) {
      if (mounted) bilgiGoster(context, e.toString());
    } finally {
      if (mounted) setState(() => _is = false);
    }
  }

  /// Kimin aldığını sorar; yol grubundaki veli ve kayıtlı veliler tek dokunuşla seçilir.
  Future<void> _teslim(Json s) async {
    final yol = jsonHarita(s['pickup']);
    final tel = '${yol['phone'] ?? s['guardian_phone'] ?? ''}';
    final kisiler = <String>{if (yol.isNotEmpty) '${yol['name']}', for (final k in (s['people'] as List? ?? const [])) '$k'};
    final kim = await showModalBottomSheet<String>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      builder: (c) => SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(20, 20, 20, 16 + MediaQuery.viewInsetsOf(c).bottom),
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(M.kimAldi('${s['full_name']}'), style: const TextStyle(color: Renk.yazi, fontSize: 18, fontWeight: FontWeight.w700)),
              const SizedBox(height: 14),
              for (final k in kisiler)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: OutlinedButton(style: OutlinedButton.styleFrom(minimumSize: const Size(48, 52)), onPressed: () => Navigator.pop(c, k), child: Text(k == '${yol['name']}' ? '$k · ${M.birlikteGidelim}' : k)),
                ),
              TextField(textInputAction: TextInputAction.done, onSubmitted: (v) => v.trim().isEmpty ? null : Navigator.pop(c, v.trim()), decoration: const InputDecoration(labelText: M.baskasi)),
              const SizedBox(height: 8),
              TextButton(onPressed: () => Navigator.pop(c, ''), child: const Text(M.adYazmadan)),
              if (tel.isNotEmpty) TextButton.icon(onPressed: () => telefonAc(context, tel), icon: const Icon(Icons.call_rounded, size: 20), label: Text(yol.isEmpty ? M.veliyiAra : M.kisiyiAra('${yol['name']}'))),
            ]),
          ),
        ),
      ),
    );
    if (kim != null && mounted) await _gonder([s['id']], kim: kim);
  }

  Widget _satir(Json s, bool bugun) {
    final yol = jsonHarita(s['pickup']);
    final gitti = s['left_at'] != null;
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 11, 10, 11),
      child: Row(children: [
        Avatar(api: widget.api, id: s['id'], ad: '${s['full_name']}', surum: s['photo_v'], boyut: 46),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${s['full_name']}', style: const TextStyle(color: Renk.yazi, fontSize: 15, fontWeight: FontWeight.w600)),
            if (gitti)
              Text(['${s['left_at']}', if ('${s['left_with']}'.isNotEmpty) '${s['left_with']}'].join(' · '), style: const TextStyle(color: Renk.yesil, fontSize: 13, fontWeight: FontWeight.w600))
            else if (yol.isNotEmpty)
              Text(M.alacak('${yol['name']}'), style: const TextStyle(color: Renk.koyuTuruncu, fontSize: 13, height: 1.35, fontWeight: FontWeight.w600))
            else if (s['arrived_at'] != null)
              Text(M.ulasti('${s['arrived_at']}'), style: const TextStyle(color: Renk.gri, fontSize: 13)),
          ]),
        ),
        if (bugun && !gitti) FilledButton(style: FilledButton.styleFrom(minimumSize: const Size(48, 46), padding: const EdgeInsets.symmetric(horizontal: 14)), onPressed: _is ? null : () => _teslim(s), child: const Text(M.teslimEt)),
        if (bugun && gitti) TextButton(onPressed: _is ? null : () => _gonder([s['id']], geri: true), child: const Text(M.geriAl)),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = jsonHarita(veri['training']);
    final rows = jsonSatirlar(veri['rows']);
    final bekleyen = [for (final r in rows) if (r['left_at'] == null) r];
    final giden = [for (final r in rows) if (r['left_at'] != null) r];
    final bugun = jsonEvet(veri['today']);
    return Sayfa(
      api: widget.api,
      baslik: M.teslim,
      mesgul: mesgul || _is,
      hata: hata,
      yenile: yukle,
      ustEk: veri.isEmpty
          ? null
          : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${t['group_name']} · ${t['start_time']}', style: const TextStyle(color: Renk.panelYazi, fontSize: 13.5, fontWeight: FontWeight.w600)),
              const SizedBox(height: 3),
              Text(bekleyen.isEmpty && rows.isNotEmpty ? M.hepsiTeslim : M.sahadaKalan(bekleyen.length), style: const TextStyle(color: Colors.white, fontSize: 23, letterSpacing: -0.6, fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              const Text(M.teslimAlt, style: TextStyle(color: Renk.panelYazi, fontSize: 13, height: 1.45)),
            ]),
      alt: !bugun || bekleyen.length < 2
          ? null
          : OutlinedButton(
              style: OutlinedButton.styleFrom(minimumSize: const Size(64, 50)),
              onPressed: _is
                  ? null
                  : () async {
                      if (await onayIste(context, M.hepsiTeslimSoru(bekleyen.length), evet: M.teslimEt) && mounted) await _gonder([for (final r in bekleyen) r['id']]);
                    },
              child: Text(M.kalanlariTeslim(bekleyen.length)),
            ),
      cocuklar: [
        if (veri.isNotEmpty && rows.isEmpty) const BosDurum(simge: Icons.how_to_reg_outlined, metin: M.teslimYok),
        if (bekleyen.isNotEmpty) ListeKarti(girinti: 72, satirlar: [for (final r in bekleyen) _satir(r, bugun)]),
        if (giden.isNotEmpty) ...[const Baslik(M.teslimEdilenler), ListeKarti(girinti: 72, satirlar: [for (final r in giden) _satir(r, bugun)])],
      ],
    );
  }
}

/// Birlikte gidelim: velinin yol grupları.
class YolGrubuSayfasi extends StatefulWidget {
  const YolGrubuSayfasi({super.key, required this.api});
  final Api api;
  @override
  State<YolGrubuSayfasi> createState() => _YolGrubuSayfasiState();
}

class _YolGrubuSayfasiState extends State<YolGrubuSayfasi> with Yukleyici {
  bool _is = false;
  int _secili = 0;

  @override
  Future<Json> getir() => eskiyeDayan(() => widget.api.istek('carpools'));

  Future<void> _gonder(String yol, Json govde) async {
    setState(() => _is = true);
    try {
      final d = await widget.api.istek(yol, method: 'POST', govde: govde);
      if (mounted) setState(() => veri = d);
    } catch (e) {
      if (mounted) bilgiGoster(context, e.toString());
      if (mounted) await yukle();
    } finally {
      if (mounted) setState(() => _is = false);
    }
  }

  Future<void> _form(bool kodla) async {
    try {
      final cocuk = {for (final c in jsonSatirlar((await widget.api.istek('athletes'))['rows'])) if (jsonEvet(c['is_active'])) '${c['id']}': '${c['full_name']} · ${c['group_name']}'};
      if (!mounted) return;
      final tamam = await formAc(
        context,
        baslik: kodla ? M.kodlaKatil : M.yolGrubuKur,
        aciklama: M.yolKurallari,
        alanlar: [
          Alan('athlete_id', M.cocuk, tur: AlanTuru.secim, secenekler: cocuk, zorunlu: true),
          if (kodla) const Alan('code', M.davetKodu, zorunlu: true) else const Alan('name', M.yolGrubuAdi, zorunlu: true),
          const Alan('consent', M.kurallariOnayla, tur: AlanTuru.anahtar),
        ],
        ilk: {if (cocuk.length == 1) 'athlete_id': cocuk.keys.first, 'consent': false},
        kaydet: (d) => widget.api.istek('carpools', method: 'POST', govde: {...d, 'consent': jsonEvet(d['consent']) ? 1 : 0}),
      );
      if (tamam && mounted) await yukle();
    } catch (e) {
      if (mounted) bilgiGoster(context, e.toString());
    }
  }

  Widget _yon(Json p, Json t, String yon) {
    final y = jsonHarita(t[yon]);
    final benim = jsonEvet(y['mine']);
    final var_ = y['driver'] != null;
    final cocuklar = y['kids'] is List ? (y['kids'] as List).join(', ') : '';
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(yon == 'go' ? Icons.north_east_rounded : Icons.south_west_rounded, size: 20, color: Renk.ana),
          const SizedBox(width: 9),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(yon == 'go' ? M.gidis : M.donus, style: const TextStyle(color: Renk.gri, fontSize: 12.5)),
              Text(var_ ? (benim ? M.benGoturuyorum : '${y['driver']}') : M.arabaYok, style: TextStyle(color: var_ ? Renk.yazi : Renk.koyuTuruncu, fontWeight: FontWeight.w700)),
              if (cocuklar.isNotEmpty) Text(cocuklar, style: const TextStyle(color: Renk.gri, fontSize: 13, height: 1.35)),
            ]),
          ),
          if (!var_) FilledButton(style: FilledButton.styleFrom(minimumSize: const Size(48, 46)), onPressed: _is ? null : () => _gonder('carpools/ride', {'id': p['id'], 'training_id': t['id'], 'direction': yon, 'take': 1}), child: const Text(M.benAlirim)),
          if (benim) TextButton(onPressed: _is ? null : () => _gonder('carpools/ride', {'id': p['id'], 'training_id': t['id'], 'direction': yon, 'take': 0}), child: const Text(M.birak)),
        ]),
        for (final c in jsonSatirlar(y['my_kids']))
          if (!benim && var_)
            InkWell(
              onTap: _is ? null : () => _gonder('carpools/ride', {'id': p['id'], 'training_id': t['id'], 'direction': yon, 'athlete_id': c['id'], 'in': jsonEvet(c['in']) ? 0 : 1}),
              child: Padding(
                padding: const EdgeInsets.only(left: 26),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 42),
                  child: Row(children: [
                    Icon(jsonEvet(c['in']) ? Icons.check_box_rounded : Icons.check_box_outline_blank_rounded, size: 21, color: Renk.ana),
                    const SizedBox(width: 8),
                    Expanded(child: Text(M.onlarlaGider('${c['name']}'), style: const TextStyle(color: Renk.yazi, fontSize: 13.5))),
                  ]),
                ),
              ),
            ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final api = widget.api;
    final acik = jsonEvet(veri['open']);
    final rows = jsonSatirlar(veri['rows']);
    final p = rows.isEmpty ? <String, dynamic>{} : rows[_secili.clamp(0, rows.length - 1)];
    final sahibi = jsonEvet(p['owner']);
    return Sayfa(
      api: api,
      baslik: M.birlikteGidelim,
      mesgul: mesgul || _is,
      hata: hata,
      yenile: yukle,
      ustEk: p.isEmpty
          ? null
          : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (rows.length > 1) Padding(padding: const EdgeInsets.only(bottom: 14), child: Secenekler(secenekler: {for (final (i, r) in rows.indexed) '$i': '${r['name']}'}, secili: '${_secili.clamp(0, rows.length - 1)}', sec: (i) => setState(() => _secili = int.parse(i)))),
              Text('${p['name']}', style: const TextStyle(color: Colors.white, fontSize: 21, letterSpacing: -0.5, fontWeight: FontWeight.w700)),
              Text('${p['group_name']}', style: const TextStyle(color: Renk.panelYazi, fontSize: 13)),
              const SizedBox(height: 14),
              FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: Renk.ana),
                onPressed: () => SharePlus.instance.share(ShareParams(text: M.yolDaveti('${p['name']}', '${p['group_name']}', '${p['code']}'))),
                icon: const Icon(Icons.person_add_alt_1_rounded, size: 19),
                label: Text(M.davetKoduGonder('${p['code']}')),
              ),
            ]),
      cocuklar: [
        if (veri.isNotEmpty && !acik) const BosDurum(simge: Icons.directions_car_outlined, metin: M.yolKapali),
        if (acik && rows.isEmpty) const BosDurum(simge: Icons.directions_car_outlined, metin: M.yolYok),
        if (p.isNotEmpty) ...[
          const Baslik(M.onumuzdekiIdmanlar),
          if (jsonSatirlar(p['trainings']).isEmpty) const Kart(child: Text(M.idmanPlanlanmadi, style: TextStyle(color: Renk.gri))),
          for (final t in jsonSatirlar(p['trainings']))
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Kart(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${gunTarih(t['training_date'])} · ${t['start_time']}', style: const TextStyle(color: Renk.yazi, fontSize: 15.5, fontWeight: FontWeight.w700)),
                  if (t['venue_name'] != null) Text('${t['venue_name']}', style: const TextStyle(color: Renk.gri, fontSize: 13)),
                  _yon(p, t, 'go'),
                  _yon(p, t, 'back'),
                ]),
              ),
            ),
          const Baslik(M.gruptakiVeliler),
          ListeKarti(girinti: 16, satirlar: [
            for (final u in jsonSatirlar(p['members']))
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(jsonEvet(u['me']) ? '${u['name']} (${M.siz})' : '${u['name']}', style: const TextStyle(color: Renk.yazi, fontWeight: FontWeight.w600)),
                      Text('${(u['kids'] as List? ?? const []).join(', ')} · ${M.ikiAydaSurus(_n(u['rides']))}', style: const TextStyle(color: Renk.gri, fontSize: 13)),
                    ]),
                  ),
                  if (!jsonEvet(u['me'])) IconButton(tooltip: M.telefon, onPressed: () => telefonAc(context, '${u['phone']}'), icon: Icon(Icons.call_rounded, color: Renk.ana)),
                  if (!jsonEvet(u['me']) && sahibi)
                    IconButton(
                      tooltip: M.cikar,
                      onPressed: () async {
                        if (await onayIste(context, M.cikarSoru('${u['name']}'), evet: M.cikar) && mounted) await _gonder('carpools/leave', {'id': p['id'], 'member': u['key']});
                      },
                      icon: const Icon(Icons.person_remove_outlined, color: Renk.kirmizi),
                    ),
                ]),
              ),
          ]),
          const SizedBox(height: 8),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: Renk.kirmizi),
            onPressed: _is
                ? null
                : () async {
                    if (await onayIste(context, M.ayrilSoru, evet: M.ayril) && mounted) await _gonder('carpools/leave', {'id': p['id']});
                  },
            child: const Text(M.gruptanAyril),
          ),
        ],
        if (acik && !api.onizleme) ...[
          const SizedBox(height: 10),
          Row(children: [
            Expanded(child: OutlinedButton(style: OutlinedButton.styleFrom(minimumSize: const Size(48, 50)), onPressed: () => _form(true), child: const FittedBox(child: Text(M.kodlaKatil)))),
            const SizedBox(width: 10),
            Expanded(child: FilledButton(onPressed: () => _form(false), child: const FittedBox(child: Text(M.yolGrubuKur)))),
          ]),
        ],
      ],
    );
  }
}

/// Veli: sınavlar ve çakışan idmanların programı.
class SinavlarSayfasi extends StatefulWidget {
  const SinavlarSayfasi({super.key, required this.api, required this.sporcuId});
  final Api api;
  final String sporcuId;
  @override
  State<SinavlarSayfasi> createState() => _SinavlarSayfasiState();
}

class _SinavlarSayfasiState extends State<SinavlarSayfasi> with Yukleyici {
  final Map<String, String> _secim = {};
  bool _is = false;

  @override
  Future<Json> getir() => eskiyeDayan(() => widget.api.istek('exams', sorgu: {'athlete_id': widget.sporcuId}));

  Future<void> _gonder(String yol, Json govde, {String? mesaj}) async {
    setState(() => _is = true);
    try {
      final d = await widget.api.istek(yol, method: 'POST', govde: govde);
      if (!mounted) return;
      setState(() => veri = d);
      if (mesaj != null) bilgiGoster(context, mesaj);
    } catch (e) {
      if (mounted) bilgiGoster(context, e.toString());
    } finally {
      if (mounted) setState(() => _is = false);
    }
  }

  Future<void> _ekle() async {
    final tamam = await formAc(
      context,
      baslik: M.sinavEkle,
      aciklama: M.sinavFormu,
      alanlar: const [Alan('title', M.sinavAdi, zorunlu: true), Alan('exam_date', M.sinavTarihi, tur: AlanTuru.tarih, zorunlu: true)],
      ilk: {'athlete_id': widget.sporcuId},
      kaydet: (d) => widget.api.istek('exams', method: 'POST', govde: d),
    );
    if (tamam && mounted) await yukle();
  }

  String _tercih(Json e, Json t) => _secim['${e['id']}_${t['id']}'] ?? '${t['choice'] ?? t['advice']}';

  Widget _kart(Json e) {
    final tr = [for (final t in jsonSatirlar(e['trainings'])) if (jsonEvet(t['open'])) t];
    final durum = '${e['status']}';
    final degisti = tr.any((t) => _secim.containsKey('${e['id']}_${t['id']}') && _secim['${e['id']}_${t['id']}'] != '${t['choice'] ?? ''}');
    final don = jsonHarita(e['return']);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Kart(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            TakvimYapragi(tarih: '${e['exam_date']}'),
            const SizedBox(width: 13),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${e['title']}', style: const TextStyle(color: Renk.yazi, fontSize: 16, fontWeight: FontWeight.w700)),
                Text(gunTarih(e['exam_date']), style: const TextStyle(color: Renk.gri, fontSize: 13)),
              ]),
            ),
            if (!widget.api.onizleme)
              IconButton(
                tooltip: M.sil,
                onPressed: _is
                    ? null
                    : () async {
                        if (await onayIste(context, M.sinavSilSoru, evet: M.sil) && mounted) await _gonder('exams/delete', {'id': e['id']});
                      },
                icon: const Icon(Icons.delete_outline_rounded, color: Renk.gri),
              ),
          ]),
          const SizedBox(height: 8),
          if (M.sinavDurumu[durum] != null) Padding(padding: const EdgeInsets.only(bottom: 4), child: Align(alignment: Alignment.centerLeft, child: Etiket((M.sinavDurumu[durum]!, durum == 'ok' ? Renk.yesilZemin : Renk.turuncuZemin, durum == 'ok' ? Renk.yesil : Renk.koyuTuruncu)))),
          if ('${e['reply']}'.isNotEmpty) BilgiSatiri(Icons.sports_rounded, '${M.hoca}: ${e['reply']}'),
          if (tr.isEmpty) const Padding(padding: EdgeInsets.only(top: 6), child: Text(M.cakismaYok, style: TextStyle(color: Renk.gri, height: 1.4))),
          if (tr.isNotEmpty) const Padding(padding: EdgeInsets.only(top: 8, bottom: 2), child: Text(M.cakisanlar, style: TextStyle(color: Renk.gri, fontSize: 13))),
          for (final t in tr) ...[
            const SizedBox(height: 10),
            Text('${gunTarih(t['training_date'])} · ${t['start_time']} · ${_n(t['days_before']) == 0 ? M.sinavGunu : M.kacGunOnce(_n(t['days_before']))}', style: const TextStyle(color: Renk.yazi, fontSize: 13.5, fontWeight: FontWeight.w600)),
            const SizedBox(height: 7),
            Row(children: [
              for (final c in const ['skip', 'light', 'come'])
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: Material(
                      color: _tercih(e, t) == c ? Renk.ana : Renk.soluk,
                      borderRadius: BorderRadius.circular(12),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: _is || widget.api.onizleme ? null : () => setState(() => _secim['${e['id']}_${t['id']}'] = c),
                        child: SizedBox(height: 46, child: Center(child: FittedBox(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 6), child: Text(M.sinavSecimi[c]!, style: TextStyle(color: _tercih(e, t) == c ? Colors.white : Renk.gri, fontSize: 13, fontWeight: FontWeight.w600)))))),
                      ),
                    ),
                  ),
                ),
            ]),
          ],
          if (don.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: BilgiSatiri(Icons.keyboard_return_rounded, M.donusIdmani('${gunTarih(don['training_date'])} ${don['start_time']}'), renk: Renk.yesil)),
          if (tr.isNotEmpty && !widget.api.onizleme && (durum == 'new' || durum == 'no' || degisti)) ...[
            const SizedBox(height: 14),
            FilledButton(
              onPressed: _is ? null : () => _gonder('exams/plan', {'id': e['id'], 'items': [for (final t in tr) {'training_id': t['id'], 'choice': _tercih(e, t)}]}, mesaj: M.hocayaGitti),
              child: const Text(M.hocayaGonder),
            ),
          ],
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final rows = jsonSatirlar(veri['rows']);
    return Sayfa(
      api: widget.api,
      baslik: M.sinavDonemi,
      mesgul: mesgul || _is,
      hata: hata,
      yenile: yukle,
      dugme: widget.api.onizleme ? null : EkleDugmesi(M.sinavEkle, onPressed: _ekle),
      cocuklar: [
        if (veri.isNotEmpty && rows.isEmpty) const BosDurum(simge: Icons.school_outlined, metin: M.sinavYok),
        for (final e in rows) _kart(e),
      ],
    );
  }
}

/// Hoca ve yönetici: onay bekleyen sınav programları.
class SinavOnaySayfasi extends StatefulWidget {
  const SinavOnaySayfasi({super.key, required this.api});
  final Api api;
  @override
  State<SinavOnaySayfasi> createState() => _SinavOnaySayfasiState();
}

class _SinavOnaySayfasiState extends State<SinavOnaySayfasi> with Yukleyici {
  @override
  Future<Json> getir() => eskiyeDayan(() => widget.api.istek('exams'));

  Future<void> _karar(Json e, bool onay) async {
    final tamam = await formAc(
      context,
      baslik: '${e['full_name']}',
      aciklama: onay ? M.sinavOnayAciklama : M.sinavOneriAciklama,
      alanlar: [Alan('reply', M.velisineNot, tur: AlanTuru.uzunMetin, zorunlu: !onay)],
      ilk: {'id': e['id'], 'ok': onay ? 1 : 0},
      kaydet: (d) => widget.api.istek('exams/decide', method: 'POST', govde: d),
    );
    if (tamam && mounted) await yukle();
  }

  @override
  Widget build(BuildContext context) {
    final rows = jsonSatirlar(veri['rows']);
    return Sayfa(
      api: widget.api,
      baslik: M.sinavDonemi,
      mesgul: mesgul,
      hata: hata,
      yenile: yukle,
      cocuklar: [
        if (veri.isNotEmpty && rows.isEmpty) const BosDurum(simge: Icons.school_outlined, metin: M.sinavBekleyenYok),
        for (final e in rows)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Kart(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  Avatar(api: widget.api, id: e['athlete_id'], ad: '${e['full_name']}', surum: e['photo_v'], boyut: 46),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${e['full_name']}', style: const TextStyle(color: Renk.yazi, fontSize: 15.5, fontWeight: FontWeight.w700)),
                      Text('${e['title']} · ${gunTarih(e['exam_date'])}', style: const TextStyle(color: Renk.gri, fontSize: 13)),
                    ]),
                  ),
                  if (e['status'] == 'ok') const Etiket((M.onaylandi, Renk.yesilZemin, Renk.yesil)),
                ]),
                const SizedBox(height: 8),
                for (final t in jsonSatirlar(e['trainings']))
                  if (t['choice'] != null) BilgiSatiri(t['choice'] == 'skip' ? Icons.event_busy_rounded : (t['choice'] == 'light' ? Icons.spa_rounded : Icons.check_rounded), '${gunTarih(t['training_date'])} ${t['start_time']}: ${M.sinavSecimi['${t['choice']}']}'),
                if (e['status'] == 'waiting' && !widget.api.onizleme) ...[
                  const SizedBox(height: 12),
                  Row(children: [
                    Expanded(child: OutlinedButton(style: OutlinedButton.styleFrom(minimumSize: const Size(48, 46)), onPressed: () => _karar(e, false), child: const FittedBox(child: Text(M.onerimVar)))),
                    const SizedBox(width: 10),
                    Expanded(child: FilledButton(style: FilledButton.styleFrom(minimumSize: const Size(48, 46)), onPressed: () => _karar(e, true), child: const Text(M.onayla))),
                  ]),
                ],
              ]),
            ),
          ),
      ],
    );
  }
}

/// Velinin her an soru sorabildiği kulüp asistanı.
class AsistanSayfasi extends StatefulWidget {
  const AsistanSayfasi({super.key, required this.api, required this.ac});
  final Api api;

  /// Cevabın ilgili olduğu sayfayı açar; sayfa yoksa null döner.
  final Widget? Function(String hedef, String? sporcuId) ac;
  @override
  State<AsistanSayfasi> createState() => _AsistanSayfasiState();
}

class _AsistanSayfasiState extends State<AsistanSayfasi> {
  final _yazi = TextEditingController();
  final _kaydir = ScrollController();
  final List<(bool, String, Json)> _konusma = [];
  bool _bekliyor = false;

  @override
  void dispose() {
    _yazi.dispose();
    _kaydir.dispose();
    super.dispose();
  }

  Future<void> _sor(String soru) async {
    final s = soru.trim();
    if (s.isEmpty || _bekliyor) return;
    _yazi.clear();
    setState(() {
      _konusma.add((true, s, const {}));
      _bekliyor = true;
    });
    _asagi();
    try {
      final r = await eskiyeDayan(() => widget.api.istek('ask', method: 'POST', govde: {'text': s}));
      if (mounted) setState(() => _konusma.add((false, '${r['answer']}', r)));
    } catch (e) {
      if (mounted) setState(() => _konusma.add((false, e.toString(), const {})));
    } finally {
      if (mounted) setState(() => _bekliyor = false);
      _asagi();
    }
  }

  void _asagi() => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_kaydir.hasClients) _kaydir.animateTo(_kaydir.position.maxScrollExtent, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
      });

  Widget _balon(bool ben, String metin, Json ek) {
    final hedef = '${ek['go'] ?? ''}';
    final sayfa = hedef.isEmpty ? null : widget.ac(hedef, ek['athlete_id']?.toString());
    final tel = '${widget.api.kulup['contact_phone'] ?? ''}';
    return Align(
      alignment: ben ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.8),
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.fromLTRB(15, 11, 15, 11),
        decoration: BoxDecoration(
          color: ben ? Renk.ana : Colors.white,
          borderRadius: BorderRadius.only(topLeft: const Radius.circular(20), topRight: const Radius.circular(20), bottomLeft: Radius.circular(ben ? 20 : 6), bottomRight: Radius.circular(ben ? 6 : 20)),
          boxShadow: ben ? null : Kart.golge,
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(metin, style: TextStyle(color: ben ? Colors.white : Renk.yazi, fontSize: 15, height: 1.5)),
          if (sayfa != null || ek['copy'] != null || (hedef == 'contact' && tel.isNotEmpty))
            Wrap(spacing: 4, children: [
              if (sayfa != null) TextButton(style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 4), minimumSize: const Size(48, 44)), onPressed: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => sayfa)), child: const Text(M.ayrintiGor)),
              if (ek['copy'] != null)
                TextButton(
                  style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 4), minimumSize: const Size(48, 44)),
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: '${ek['copy']}'));
                    if (mounted) bilgiGoster(context, M.kopyalandi);
                  },
                  child: const Text(M.ibanKopyala),
                ),
              if (hedef == 'contact' && tel.isNotEmpty) TextButton(style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 4), minimumSize: const Size(48, 44)), onPressed: () => telefonAc(context, tel), child: const Text(M.kulubuAra)),
            ]),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Sayfa(
      api: widget.api,
      baslik: M.asistan,
      kaydirma: _kaydir,
      mesgul: _bekliyor,
      alt: widget.api.onizleme
          ? null
          : Padding(
              padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
              child: Row(children: [
                Expanded(child: TextField(controller: _yazi, maxLength: 200, textInputAction: TextInputAction.send, onSubmitted: _sor, decoration: const InputDecoration(hintText: M.sorunuzuYazin, counterText: '', isDense: true))),
                const SizedBox(width: 8),
                IconButton.filled(style: IconButton.styleFrom(backgroundColor: Renk.ana, minimumSize: const Size(50, 50)), tooltip: M.gonder, onPressed: _bekliyor ? null : () => _sor(_yazi.text), icon: const Icon(Icons.arrow_upward_rounded)),
              ]),
            ),
      cocuklar: [
        const SizedBox(height: 8),
        _balon(false, M.asistanMerhaba, const {}),
        for (final (ben, metin, ek) in _konusma) _balon(ben, metin, ek),
        if (!widget.api.onizleme)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Wrap(spacing: 8, runSpacing: 8, children: [
              for (final s in M.hazirSorular)
                if (widget.api.rol != 'athlete' || s != M.hazirSorular[1]) ActionChip(label: Text(s), backgroundColor: Colors.white, side: BorderSide(color: Renk.cizgi), labelStyle: TextStyle(color: Renk.ana, fontWeight: FontWeight.w600, fontSize: 13), onPressed: () => _sor(s)),
            ]),
          ),
      ],
    );
  }
}

/// Yönetici: asistanın cevaplayamadığı sorular ve kulübün kendi cevapları.
class AsistanCevaplariSayfasi extends StatefulWidget {
  const AsistanCevaplariSayfasi({super.key, required this.api});
  final Api api;
  @override
  State<AsistanCevaplariSayfasi> createState() => _AsistanCevaplariSayfasiState();
}

class _AsistanCevaplariSayfasiState extends State<AsistanCevaplariSayfasi> with Yukleyici {
  @override
  Future<Json> getir() => eskiyeDayan(() => widget.api.istek('answers'));

  Future<void> _form([Json? r]) async {
    final tamam = await formAc(
      context,
      baslik: r == null ? M.cevapEkle : M.cevapYaz,
      aciklama: M.cevapFormu,
      alanlar: const [Alan('question', M.soru, zorunlu: true), Alan('answer', M.cevap, tur: AlanTuru.uzunMetin, zorunlu: true)],
      ilk: r,
      kaydet: (d) => widget.api.istek('answers', method: 'POST', govde: d),
    );
    if (tamam && mounted) await yukle();
  }

  Future<void> _sil(Json r) async {
    if (!await onayIste(context, '${r['question']}\n\n${M.soruSilinsinMi}', evet: M.sil)) return;
    try {
      final d = await widget.api.istek('answers/delete', method: 'POST', govde: {'id': r['id']});
      if (mounted) setState(() => veri = d);
    } catch (e) {
      if (mounted) bilgiGoster(context, e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final rows = jsonSatirlar(veri['rows']);
    final bekleyen = [for (final r in rows) if ('${r['answer']}'.isEmpty) r];
    final hazir = [for (final r in rows) if ('${r['answer']}'.isNotEmpty) r];
    Widget satir(Json r) => InkWell(
          onTap: () => _form(r),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 11, 6, 11),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${r['question']}', style: const TextStyle(color: Renk.yazi, height: 1.35, fontWeight: FontWeight.w600)),
                  Text('${r['answer']}'.isEmpty ? M.kezSoruldu(_n(r['asked'])) : '${r['answer']}', maxLines: 3, overflow: TextOverflow.ellipsis, style: TextStyle(color: '${r['answer']}'.isEmpty ? Renk.koyuTuruncu : Renk.gri, fontSize: 13, height: 1.4)),
                ]),
              ),
              IconButton(tooltip: M.sil, onPressed: () => _sil(r), icon: const Icon(Icons.close_rounded, color: Renk.gri, size: 21)),
            ]),
          ),
        );
    return Sayfa(
      api: widget.api,
      baslik: M.asistan,
      mesgul: mesgul,
      hata: hata,
      yenile: yukle,
      dugme: EkleDugmesi(M.cevapEkle, onPressed: _form),
      cocuklar: [
        const Padding(padding: EdgeInsets.fromLTRB(4, 4, 4, 14), child: Text(M.asistanYonetici, style: TextStyle(color: Renk.gri, fontSize: 13, height: 1.5))),
        if (bekleyen.isNotEmpty) ...[Baslik(M.cevapBekleyen(bekleyen.length)), ListeKarti(girinti: 16, satirlar: [for (final r in bekleyen) satir(r)])],
        if (hazir.isNotEmpty) ...[const Baslik(M.kulubunCevaplari), ListeKarti(girinti: 16, satirlar: [for (final r in hazir) satir(r)])],
      ],
    );
  }
}

/// Yönetici: geliş haberi ve yol grubu ayarları.
class GunlukAyarSayfasi extends StatefulWidget {
  const GunlukAyarSayfasi({super.key, required this.api});
  final Api api;
  @override
  State<GunlukAyarSayfasi> createState() => _GunlukAyarSayfasiState();
}

class _GunlukAyarSayfasiState extends State<GunlukAyarSayfasi> with Yukleyici {
  @override
  Future<Json> getir() => eskiyeDayan(() => widget.api.istek('daily/settings'));

  Future<void> _yaz(String ad, bool v) async {
    try {
      final d = await widget.api.istek('daily/settings', method: 'POST', govde: {ad: v ? 1 : 0});
      if (mounted) setState(() => veri = d);
    } catch (e) {
      if (mounted) bilgiGoster(context, e.toString());
    }
  }

  Widget _ayar(String ad, String baslik, String alt) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Kart(
          padding: const EdgeInsets.fromLTRB(16, 6, 10, 14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SwitchListTile(contentPadding: EdgeInsets.zero, title: Text(baslik, style: const TextStyle(fontWeight: FontWeight.w600)), value: jsonEvet(veri[ad]), onChanged: (v) => _yaz(ad, v)),
            Text(alt, style: const TextStyle(color: Renk.gri, fontSize: 13, height: 1.5)),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) => Sayfa(
        api: widget.api,
        baslik: M.gelisTeslim,
        mesgul: mesgul,
        hata: hata,
        yenile: yukle,
        cocuklar: [
          if (veri.isNotEmpty) ...[_ayar('arrival_notice', M.gelisHaberi, M.gelisHaberiAlt), _ayar('carpool_open', M.birlikteGidelim, M.yolAyarAlt)],
        ],
      );
}

/// Velinin kartında bugünkü geliş ve teslim durumu.
class GelisDurumu extends StatelessWidget {
  const GelisDurumu({super.key, required this.ad, required this.durum});
  final String ad;
  final Json durum;
  @override
  Widget build(BuildContext context) {
    final gitti = durum['left'] != null;
    final kim = '${durum['with'] ?? ''}';
    return Container(
      margin: const EdgeInsets.fromLTRB(14, 14, 14, 0),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(color: Renk.yesilZemin, borderRadius: BorderRadius.circular(16)),
      child: Row(children: [
        Icon(gitti ? Icons.home_rounded : Icons.where_to_vote_rounded, color: Renk.yesil, size: 26),
        const SizedBox(width: 11),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(gitti ? M.teslimEdildi('${durum['left']}') : M.idmanaUlasti(_ilkAd(ad)), style: const TextStyle(color: Renk.yesil, fontWeight: FontWeight.w700)),
            Text(gitti ? (kim.isEmpty ? M.ulasti('${durum['arrived']}') : M.teslimAlan(kim)) : M.ulasti('${durum['arrived']}'), style: const TextStyle(color: Renk.yazi, fontSize: 13)),
          ]),
        ),
      ]),
    );
  }
}
