import 'package:flutter/material.dart';

import 'aidat.dart';
import 'api.dart';
import 'form.dart';
import 'maclar.dart' show Etiket, gunTarih;
import 'metinler.dart';
import 'tema.dart';

/// Pasif sporcunun borcu varsa aylarını seçtirip tahsil eder ve aynı işlemde aktif eder. Grubu ve veli bağı değişmez.
Future<bool> aktifEt(BuildContext context, Api api, Json s) async {
  try {
    final borclular = jsonSatirlar((await api.istek('dues/athlete', sorgu: {'athlete_id': '${s['id']}'}))['charges']).where((c) => (c['remaining'] as num) > 0).toList().reversed.toList();
    if (!context.mounted) return false;
    var tamam = false;
    if (borclular.isEmpty) {
      if (!await onayIste(context, M.aktifSoru('${s['full_name']}'), evet: M.aktifEt)) return false;
      await api.istek('passive/activate', method: 'POST', govde: {'athlete_id': s['id']});
      tamam = true;
    } else {
      tamam = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => TopluTahsilatSayfasi(api: api, ad: '${s['full_name']}', aylar: borclular, aktifId: s['id']))) == true;
    }
    if (tamam && context.mounted) bilgiGoster(context, M.aktifOldu('${s['full_name']}'));
    return tamam;
  } catch (e) {
    if (context.mounted) bilgiGoster(context, e is ApiHatasi && e.durum == 404 ? M.sunucuEski : e.toString());
    return false;
  }
}

/// Pasife düşme ayarı ile pasif ve geciken sporcular.
class PasifSayfasi extends StatefulWidget {
  const PasifSayfasi({super.key, required this.api});
  final Api api;
  @override
  State<PasifSayfasi> createState() => _PasifSayfasiState();
}

class _PasifSayfasiState extends State<PasifSayfasi> with Yukleyici {
  static const _gunler = ['15', '30', '45', '60', '90'];
  final _yazilan = TextEditingController();
  bool? _acik;
  String? _gun;
  bool _elle = false;
  bool _kaydediyor = false;
  int _sekme = 0;

  @override
  Future<Json> getir() => widget.api.istek('passive');

  @override
  void dispose() {
    _yazilan.dispose();
    super.dispose();
  }

  bool get _kayitliAcik => jsonEvet(veri['auto']);
  int get _kayitliGun => int.tryParse('${veri['days']}') ?? 0;
  bool get _acikMi => _acik ?? _kayitliAcik;
  int get _secilenGun => _elle ? int.tryParse(_yazilan.text.trim()) ?? 0 : int.tryParse(_gun ?? '') ?? (_kayitliGun == 0 ? 30 : _kayitliGun);

  List<Json> get _gecikenler => jsonSatirlar(veri['overdue']);
  int _dusecek(int gun) => gun < 1 ? 0 : _gecikenler.where((r) => !jsonEvet(r['no_passive']) && (r['overdue_days'] as int) > gun).length;

  Future<void> _kaydet() async {
    final gun = _secilenGun;
    if (_acikMi && (gun < 1 || gun > 365)) return bilgiGoster(context, M.pasifGunHata);
    final n = _acikMi ? _dusecek(gun) : 0;
    final gelecek = DateTime.now().add(Duration(days: int.tryParse('${veri['lock_days']}') ?? 30));
    if (!await onayIste(context, [_acikMi ? M.pasifOnay(gun) : M.pasifKapatOnay, if (n > 0) M.simdiDusecek(n), M.ayarUyari(gunTarih(tarihYaz(gelecek)))].join('\n\n'), evet: M.kaydet) || !mounted) return;
    setState(() => _kaydediyor = true);
    try {
      final r = await widget.api.istek('passive/settings', method: 'POST', govde: {'auto': _acikMi, 'days': gun < 1 ? _kayitliGun : gun});
      if (!mounted) return;
      setState(() {
        veri = r;
        _acik = null;
        _gun = null;
        _elle = false;
      });
      final dusen = int.tryParse('${r['passivated']}') ?? 0;
      bilgiGoster(context, dusen > 0 ? M.pasifeDustu(dusen) : M.kaydedildi);
    } catch (e) {
      if (mounted) bilgiGoster(context, e.toString());
    }
    if (mounted) setState(() => _kaydediyor = false);
  }

  Widget _ayar() {
    final kilit = veri['locked_until'];
    final gun = _secilenGun;
    final degisti = _acikMi != _kayitliAcik || (_acikMi && gun != _kayitliGun);
    final n = _dusecek(gun);
    final secili = _elle || !_gunler.contains('$gun') ? '' : '$gun';
    return Kart(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          SimgeRozeti(Icons.timer_outlined, renk: _acikMi ? Renk.yesil : Renk.gri),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text(M.pasifAyar, style: TextStyle(color: Renk.yazi, fontSize: 15.5, height: 1.25, letterSpacing: -0.2, fontWeight: FontWeight.w700)),
              const SizedBox(height: 2),
              Text(_acikMi ? M.pasifAcik(gun) : M.pasifKapaliAlt, style: const TextStyle(color: Renk.gri, fontSize: 13, height: 1.35)),
            ]),
          ),
          const SizedBox(width: 8),
          if (kilit != null) Etiket(_acikMi ? (M.acikYazi, Renk.yesilZemin, Renk.yesil) : (M.kapaliYazi, Renk.griZemin, Renk.gri)) else Switch(value: _acikMi, onChanged: _kaydediyor ? null : (v) => setState(() => _acik = v)),
        ]),
        if (_acikMi && kilit == null) ...[
          const SizedBox(height: 16),
          const Text(M.kacGun, style: TextStyle(color: Renk.yazi, fontSize: 13.5, fontWeight: FontWeight.w600)),
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final (deger, ad) in [for (final g in _gunler) (g, '$g gün'), ('', _secilenGun > 0 && secili.isEmpty && !_elle ? '$gun gün' : M.baskaGun)])
              ChoiceChip(
                label: Text(ad),
                selected: deger == secili,
                showCheckmark: false,
                selectedColor: Renk.ana,
                backgroundColor: Colors.white,
                side: BorderSide(color: deger == secili ? Renk.ana : Renk.cizgi),
                shape: const StadiumBorder(),
                labelStyle: TextStyle(fontFamily: 'Jakarta', fontSize: 13.5, fontWeight: FontWeight.w600, color: deger == secili ? Colors.white : Renk.gri),
                onSelected: _kaydediyor
                    ? null
                    : (_) => setState(() {
                          if (deger.isEmpty && !_elle) _yazilan.text = '$gun';
                          _elle = deger.isEmpty;
                          _gun = deger.isEmpty ? _gun : deger;
                        }),
              ),
          ]),
          if (_elle) ...[
            const SizedBox(height: 12),
            TextField(controller: _yazilan, keyboardType: TextInputType.number, maxLength: 3, onChanged: (_) => setState(() {}), decoration: const InputDecoration(labelText: M.gunYazin, counterText: '')),
          ],
          if (degisti && gun > 0) Padding(padding: const EdgeInsets.only(top: 12), child: Text(n > 0 ? M.simdiDusecek(n) : M.simdiDusmez, style: TextStyle(color: n > 0 ? Renk.kirmizi : Renk.yesil, fontSize: 13, fontWeight: FontWeight.w600))),
        ],
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(color: Renk.turuncuZemin, borderRadius: BorderRadius.circular(14)),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(kilit == null ? Icons.warning_amber_rounded : Icons.lock_clock_outlined, color: Renk.koyuTuruncu, size: 21),
            const SizedBox(width: 10),
            Expanded(child: Text(kilit == null ? M.aydaBir : M.kilitli(gunTarih(kilit)), style: const TextStyle(color: Renk.yazi, fontSize: 13, height: 1.4, fontWeight: FontWeight.w500))),
          ]),
        ),
        if (degisti && kilit == null) ...[
          const SizedBox(height: 14),
          FilledButton(onPressed: _kaydediyor ? null : _kaydet, child: const Text(M.kaydet)),
        ],
      ]),
    );
  }

  Widget _kisi(Json r, {required List<String> alt, String? uyari, Color uyariRengi = Renk.kirmizi, Widget? dugme}) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Kart(
          onTap: () => git(SporcuAidatSayfasi(api: widget.api, sporcuId: '${r['id']}', yonetici: true)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Avatar(api: widget.api, id: r['id'], ad: '${r['full_name']}', surum: r['photo_v'], boyut: 48),
              const SizedBox(width: 13),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${r['full_name']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Renk.yazi, fontSize: 15, letterSpacing: -0.2, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 2),
                  Text(alt.join(' · '), style: const TextStyle(color: Renk.gri, fontSize: 12.5, height: 1.35)),
                  if (uyari != null) Text(uyari, style: TextStyle(color: uyariRengi, fontSize: 12.5, height: 1.4, fontWeight: FontWeight.w600)),
                ]),
              ),
              if (((r['debt'] as num?) ?? 0) > 0)
                Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Text(widget.api.para(r['debt']), style: const TextStyle(color: Renk.kirmizi, fontSize: 15, fontWeight: FontWeight.w700)),
                  Text('${r['months']} ${M.ay}', style: const TextStyle(color: Renk.gri, fontSize: 12)),
                ]),
            ]),
            if (dugme != null) ...[const SizedBox(height: 13), dugme],
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final pasifler = jsonSatirlar(veri['rows']);
    final gecikenler = _gecikenler;
    final bransli = widget.api.branslar.length > 1;
    return Sayfa(
      api: widget.api,
      baslik: M.pasifSporcular,
      mesgul: mesgul || _kaydediyor,
      hata: hata,
      yenile: yukle,
      cocuklar: veri.isEmpty
          ? const []
          : [
              _ayar(),
              const SizedBox(height: 18),
              Sekmeler(adlar: ['${M.pasifler} (${pasifler.length})', '${M.gecikenler} (${gecikenler.length})'], secili: _sekme, sec: (i) => setState(() => _sekme = i)),
              const SizedBox(height: 14),
              if (_sekme == 0) ...[
                if (pasifler.isEmpty) const BosDurum(simge: Icons.sentiment_satisfied_alt_rounded, metin: M.pasifYok),
                if (pasifler.isNotEmpty) const Padding(padding: EdgeInsets.fromLTRB(4, 0, 4, 12), child: Text(M.bagKopmaz, style: TextStyle(color: Renk.gri, fontSize: 13, height: 1.4))),
                for (final r in pasifler)
                  _kisi(
                    r,
                    alt: ['${r['group_name']}', if (bransli && !'${r['group_name']}'.contains('${r['sport_label']}')) '${r['sport_label']}'],
                    uyari: [if (r['passive_reason'] == 'debt') M.borctanDustu else if (r['passive_reason'] == 'manual') M.elleAlindi else M.pasif, if (r['passive_since'] != null) tarihGoster(r['passive_since'])].join(' · '),
                    uyariRengi: r['passive_reason'] == 'debt' ? Renk.kirmizi : Renk.gri,
                    dugme: FilledButton.icon(
                      style: FilledButton.styleFrom(minimumSize: const Size(64, 46)),
                      onPressed: mesgul
                          ? null
                          : () async {
                              if (await aktifEt(context, widget.api, r) && mounted) await yukle();
                            },
                      icon: Icon((r['debt'] as num) > 0 ? Icons.payments_rounded : Icons.check_circle_outline_rounded),
                      label: FittedBox(fit: BoxFit.scaleDown, child: Text((r['debt'] as num) > 0 ? M.aidatAlAktif : M.aktifEt)),
                    ),
                  ),
              ] else ...[
                if (gecikenler.isEmpty) const BosDurum(simge: Icons.check_circle_outline_rounded, metin: M.gecikenYok),
                for (final r in gecikenler)
                  _kisi(
                    r,
                    alt: ['${r['group_name']}', M.gecikti(r['overdue_days'] as int)],
                    uyari: jsonEvet(r['no_passive'])
                        ? M.pasifeDusmesin
                        : !_kayitliAcik
                            ? null
                            : M.kalanGun(_kayitliGun + 1 - (r['overdue_days'] as int)),
                    uyariRengi: jsonEvet(r['no_passive']) ? Renk.yesil : Renk.koyuTuruncu,
                  ),
              ],
            ],
    );
  }
}
