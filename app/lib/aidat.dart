import 'package:flutter/material.dart';

import 'api.dart';
import 'cocuk.dart' show odemeBilgisiAc, odemeBilgisiVar;
import 'form.dart';
import 'grafik.dart';
import 'maclar.dart' show Etiket;
import 'metinler.dart';
import 'pasif.dart';
import 'paylas.dart';
import 'tema.dart';

String buAy() => tarihYaz(DateTime.now()).substring(0, 7);

/// Bu aydan geriye ve ileriye ay seçenekleri.
Map<String, String> aySecenekleri({int geri = 6, int ileri = 12}) => {for (var i = -geri; i <= ileri; i++) ayKaydir(buAy(), i): ayAdi(ayKaydir(buAy(), i))};

(String, Color, Color) aidatEtiketi(dynamic durum) => switch ('$durum') {
      'paid' => (M.aidatDurumlari['paid']!, Renk.yesilZemin, Renk.yesil),
      'overdue' => (M.aidatDurumlari['overdue']!, Renk.kirmiziZemin, Renk.kirmizi),
      'partial' => (M.aidatDurumlari['partial']!, Renk.turuncuZemin, Renk.koyuTuruncu),
      _ => (M.aidatDurumlari['open']!, Renk.griZemin, Renk.gri),
    };

/// Tahsilat formu; tutar kalan borçla dolu gelir.
Future<bool> aidatAl(BuildContext context, Api api, Json aidat, String ad) async {
  final tamam = await formAc(
    context,
    baslik: '$ad · ${ayAdi('${aidat['period']}')}',
    alanlar: [
      Alan('amount', '${M.tutar} (${M.kalan.toLowerCase()} ${api.para(aidat['remaining'])})', tur: AlanTuru.sayi, zorunlu: true),
      const Alan('method', M.yontem, tur: AlanTuru.secim, secenekler: M.yontemler, zorunlu: true),
      const Alan('paid_on', M.tarihOdeme, tur: AlanTuru.tarih, zorunlu: true),
      const Alan('note', M.notKisa),
    ],
    ilk: {'charge_id': aidat['id'], 'amount': paraYaz(aidat['remaining']).replaceAll('.', ''), 'method': 'cash', 'paid_on': tarihYaz(DateTime.now())},
    kaydet: (d) => api.istek('dues/pay', method: 'POST', govde: d),
  );
  if (tamam && context.mounted) bilgiGoster(context, M.odemeAlindi);
  return tamam;
}

/// Borçlu ayları işaretletip hepsini birden tahsil eder.
class TopluTahsilatSayfasi extends StatefulWidget {
  const TopluTahsilatSayfasi({super.key, required this.api, required this.ad, required this.aylar, this.aktifId});
  final Api api;
  final String ad;
  final List<Json> aylar;

  /// Pasif sporcunun kimliği verilirse tahsilatla birlikte sporcu aktif edilir.
  final dynamic aktifId;
  @override
  State<TopluTahsilatSayfasi> createState() => _TopluTahsilatSayfasiState();
}

class _TopluTahsilatSayfasiState extends State<TopluTahsilatSayfasi> {
  late final Set<String> _secili = {for (final c in widget.aylar) if ('${c['due_date']}'.compareTo(tarihYaz(DateTime.now())) <= 0) '${c['id']}'};
  String _yontem = 'cash';
  bool _mesgul = false;
  String? _hata;

  Future<void> _al() async {
    setState(() {
      _mesgul = true;
      _hata = null;
    });
    try {
      await widget.api.istek(widget.aktifId == null ? 'dues/pay-many' : 'passive/activate', method: 'POST', govde: {if (widget.aktifId != null) 'athlete_id': widget.aktifId, 'charge_ids': [for (final x in _secili) int.parse(x)], 'method': _yontem});
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _mesgul = false;
          _hata = e.toString();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final toplam = widget.aylar.where((c) => _secili.contains('${c['id']}')).fold<num>(0, (t, c) => t + (c['remaining'] as num));
    return Sayfa(
      api: widget.api,
      baslik: M.aidatAl,
      mesgul: _mesgul,
      hata: _hata,
      ustEk: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(widget.ad, style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w600)),
        Text(widget.api.para(toplam), style: TextStyle(color: Renk.vurgu, fontSize: 34, fontWeight: FontWeight.w700)),
      ]),
      alt: FilledButton.icon(onPressed: _mesgul || _secili.isEmpty ? null : _al, icon: const Icon(Icons.payments_rounded), label: FittedBox(fit: BoxFit.scaleDown, child: Text('${widget.aktifId == null ? M.tahsilEt : M.aidatAlAktif} · ${widget.api.para(toplam)}'))),
      cocuklar: [
        if (widget.aktifId != null) const BilgiSatiri(Icons.link_rounded, M.aktifNot),
        const Baslik(M.aylariSec),
        for (final c in widget.aylar)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Kart(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: CheckboxListTile(
                value: _secili.contains('${c['id']}'),
                activeColor: Renk.ana,
                title: Text(ayAdi('${c['period']}'), style: const TextStyle(fontWeight: FontWeight.w600, color: Renk.yazi)),
                subtitle: Text('${M.aidatDurumlari['${c['status']}']} · ${M.sonOdeme} ${tarihGoster(c['due_date'])}'),
                secondary: Text(widget.api.para(c['remaining']), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16, color: Renk.yazi)),
                onChanged: _mesgul ? null : (v) => setState(() => v == true ? _secili.add('${c['id']}') : _secili.remove('${c['id']}')),
              ),
            ),
          ),
        const Baslik(M.yontem),
        Secenekler(koyuZemin: false, secenekler: M.yontemler, secili: _yontem, sec: (y) => setState(() => _yontem = y)),
      ],
    );
  }
}

/// Yöneticinin aylık aidat sayfası.
class AidatSayfasi extends StatefulWidget {
  const AidatSayfasi({super.key, required this.api});
  final Api api;
  @override
  State<AidatSayfasi> createState() => _AidatSayfasiState();
}

class _AidatSayfasiState extends State<AidatSayfasi> with Yukleyici {
  String _ay = buAy();
  String _suzgec = '';
  String _ara = '';

  @override
  Future<Json> getir() => widget.api.istek('dues', sorgu: {'period': _ay});

  Future<void> _calistir(Future<String> Function() is_) async {
    setState(() => mesgul = true);
    try {
      final m = await is_();
      if (mounted) bilgiGoster(context, m);
    } catch (e) {
      if (mounted) bilgiGoster(context, e.toString());
    }
    if (mounted) await yukle();
  }

  Future<void> _olustur() => _calistir(() async => '${(await widget.api.istek('dues/generate', method: 'POST', govde: {'period': _ay}))['created']} ${M.aidatiOlusturuldu}');

  Future<void> _menu(String s) async {
    switch (s) {
      case 'muaf':
        await git(MuafSayfasi(api: widget.api));
      case 'pasif':
        await git(PasifSayfasi(api: widget.api));
      case 'hatirlat':
        if (!await onayIste(context, M.hatirlatSoru)) return;
        await _calistir(() async => '${(await widget.api.istek('dues/remind', method: 'POST', govde: {'period': _ay}))['count']} ${M.hatirlatildi}');
      case 'excel':
        await csvPaylas(context, 'aidat-$_ay', [
          [M.adSoyad, M.grup, M.tutar, 'Ödenen', M.kalan, M.durum],
          for (final r in jsonSatirlar(veri['rows'])) [r['full_name'], r['group_name'], (r['amount'] as num).toDouble(), (r['paid'] as num).toDouble(), (r['remaining'] as num).toDouble(), M.aidatDurumlari['${r['status']}']],
        ]);
    }
  }

  Widget _aidatSatiri(Json r) {
    final api = widget.api;
    final odendi = r['status'] == 'paid';
    final (durum, _, renk) = aidatEtiketi(r['status']);
    return InkWell(
      onTap: () => git(SporcuAidatSayfasi(api: api, sporcuId: '${r['athlete_id']}', yonetici: true)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 11, 12, 11),
        child: Row(children: [
          Avatar(api: api, id: r['athlete_id'], ad: '${r['full_name']}', surum: r['photo_v'], boyut: 42),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${r['full_name']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5, letterSpacing: -0.2, color: Renk.yazi)),
              const SizedBox(height: 2),
              Text.rich(TextSpan(children: [TextSpan(text: '${r['group_name']} · '), TextSpan(text: durum, style: TextStyle(color: renk, fontWeight: FontWeight.w600))]), style: const TextStyle(color: Renk.gri, fontSize: 12.5)),
            ]),
          ),
          const SizedBox(width: 8),
          Text(api.para(odendi ? r['amount'] : r['remaining']), style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14, color: odendi ? Renk.gri : Renk.yazi)),
          const SizedBox(width: 10),
          SizedBox(
            width: 52,
            child: odendi
                ? const Icon(Icons.check_circle_rounded, color: Renk.yesil, size: 22)
                : FilledButton(
                    style: FilledButton.styleFrom(minimumSize: const Size(52, 36), padding: EdgeInsets.zero, backgroundColor: Renk.soluk, foregroundColor: Renk.ana, shape: const StadiumBorder(), textStyle: const TextStyle(fontFamily: 'Jakarta', fontWeight: FontWeight.w600, fontSize: 13.5)),
                    onPressed: mesgul
                        ? null
                        : () async {
                            if (await aidatAl(context, api, r, '${r['full_name']}') && mounted) await yukle();
                          },
                    child: const Text(M.al),
                  ),
          ),
        ]),
      ),
    );
  }

  Widget _kisiSatiri(Json r, String alt, String? uyari, Color renk) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Kart(
          onTap: () => git(SporcuAidatSayfasi(api: widget.api, sporcuId: '${r['id']}', yonetici: true)),
          child: Row(children: [
            Avatar(api: widget.api, id: r['id'], ad: '${r['full_name']}', surum: r['photo_v'], boyut: 48),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${r['full_name']}', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16, color: Renk.yazi)),
                Text('${r['group_name']} · $alt', style: const TextStyle(color: Renk.gri, fontSize: 13)),
                if (uyari != null) Text(uyari, style: TextStyle(color: renk, fontWeight: FontWeight.w600, fontSize: 13)),
              ]),
            ),
            const Icon(Icons.chevron_right_rounded, color: Renk.gri),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final api = widget.api;
    final o = jsonHarita(veri['summary']);
    final toplam = (o['total'] as num?) ?? 0;
    final eksik = int.tryParse('${veri['missing']}') ?? 0;
    final asan = jsonSatirlar(veri['over_limit']);
    final hepsi = jsonSatirlar(veri['rows']);
    final satirlar = hepsi.where((r) => (_suzgec.isEmpty || (r['status'] == 'paid') == (_suzgec == 'paid')) && kucukHarf('${r['full_name']}').contains(kucukHarf(_ara))).toList();
    final gecici = '${veri['period']}' != _ay;
    final risk = jsonSatirlar(veri['at_risk']).where((r) => !jsonEvet(r['no_passive'])).toList();
    final korunan = jsonSatirlar(veri['protected']);
    final ozel = _suzgec == 'risk' || _suzgec == 'korunan';
    bool uyar(Json r) => kucukHarf('${r['full_name']}').contains(kucukHarf(_ara));
    return Sayfa(
      api: api,
      baslik: M.aidat,
      mesgul: mesgul,
      hata: hata,
      yenile: yukle,
      dugme: PopupMenuButton<String>(
        icon: Icon(Icons.more_vert_rounded, color: Renk.ana),
        onSelected: _menu,
        itemBuilder: (_) => [
          const PopupMenuItem(value: 'pasif', child: Text(M.pasifSporcular)),
          const PopupMenuItem(value: 'muaf', child: Text(M.muafListesi)),
          if (hepsi.isNotEmpty) const PopupMenuItem(value: 'hatirlat', child: Text(M.hatirlat)),
          if (hepsi.isNotEmpty) const PopupMenuItem(value: 'excel', child: Text(M.excel)),
        ],
      ),
      ustEk: Column(children: [
        AySecici(
          ay: _ay,
          ileri: 1,
          sec: (a) {
            setState(() => _ay = a);
            yukle();
          },
        ),
        const SizedBox(height: 16),
        Row(children: [
          Halka(oran: gecici || toplam <= 0 ? null : (100 * (o['paid'] as num) / toplam).floor()),
          const SizedBox(width: 18),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              FittedBox(fit: BoxFit.scaleDown, child: Text(gecici ? '-' : api.para(o['paid']), style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w700))),
              Text(gecici ? '' : '${M.toplanan} · ${o['paid_count']}/${o['count']} ${M.odeyen}', style: const TextStyle(color: Renk.panelYazi, fontSize: 13)),
              const SizedBox(height: 8),
              Text(gecici ? '' : '${M.kalan}: ${api.para(o['remaining'])}', style: TextStyle(color: Renk.vurgu, fontWeight: FontWeight.w600, fontSize: 15)),
              if (!gecici && ((o['overdue_total'] as num?) ?? 0) > 0) Text('${M.gecikenToplam}: ${api.para(o['overdue_total'])}', style: const TextStyle(color: Colors.white, fontSize: 13)),
            ]),
          ),
        ]),
      ]),
      cocuklar: gecici
          ? const []
          : [
              if (asan.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Kart(
                    renk: Renk.kirmiziZemin,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${asan.length} ${M.pasifOneri}', style: const TextStyle(fontWeight: FontWeight.w600, color: Renk.kirmizi)),
                      const SizedBox(height: 4),
                      Text(asan.map((x) => '${x['full_name']} (${api.para(x['debt'])})').join(', '), style: const TextStyle(color: Renk.yazi, fontSize: 13)),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: mesgul
                              ? null
                              : () async {
                                  if (!await onayIste(context, M.pasifeAlSoru)) return;
                                  await _calistir(() async {
                                    await api.istek('dues/passivate', method: 'POST', govde: {'athlete_ids': [for (final x in asan) x['id']]});
                                    return M.kaydedildi;
                                  });
                                },
                          child: const Text(M.pasifeAl),
                        ),
                      ),
                    ]),
                  ),
                ),
              if (eksik > 0 || hepsi.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Kart(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      if (hepsi.isEmpty) const Text(M.aidatYok, style: TextStyle(fontWeight: FontWeight.w600, color: Renk.yazi)),
                      if (eksik > 0) Text('$eksik ${M.sporcuyaYazilacak}', style: const TextStyle(color: Renk.gri)),
                      const SizedBox(height: 10),
                      FilledButton.icon(onPressed: mesgul ? null : _olustur, icon: const Icon(Icons.playlist_add_check_rounded), label: const Text(M.aidatOlustur)),
                    ]),
                  ),
                ),
              if (hepsi.isNotEmpty) ...[
                Secenekler(koyuZemin: false, secenekler: {'': '${M.hepsi} (${hepsi.length})', 'unpaid': '${M.odemeyenler} (${hepsi.where((r) => r['status'] != 'paid').length})', 'paid': M.odeyenler, if (veri['at_risk'] != null) 'risk': '${M.pasifeDusecekler} (${risk.length})', if (veri['protected'] != null) 'korunan': '${M.kuralDisi} (${korunan.length})'}, secili: _suzgec, sec: (s) => setState(() => _suzgec = s)),
                const SizedBox(height: 10),
                TextField(onChanged: (v) => setState(() => _ara = v), decoration: const InputDecoration(hintText: M.ara, prefixIcon: Icon(Icons.search_rounded), isDense: true)),
                const SizedBox(height: 12),
              ],
              if (_suzgec == 'risk') ...[
                if (risk.isEmpty) Kart(child: Text((int.tryParse('${api.kulup['passive_after_days']}') ?? 0) == 0 ? M.pasifKapali : M.riskYok, style: const TextStyle(color: Renk.gri))),
                for (final r in risk.where(uyar)) _kisiSatiri(r, '${r['months']} ${M.ay} · ${api.para(r['debt'])}', jsonEvet(r['over']) ? M.sinirAsti : M.sinirTarihi(tarihGoster(r['passive_on'])), jsonEvet(r['over']) ? Renk.kirmizi : Renk.koyuTuruncu),
              ],
              if (_suzgec == 'korunan') ...[
                if (korunan.isEmpty) const Kart(child: Text(M.kuralDisiYok, style: TextStyle(color: Renk.gri, height: 1.4))),
                for (final r in korunan.where(uyar)) _kisiSatiri(r, M.pasifeDusmesin, null, Renk.yesil),
              ],
              if (!ozel && satirlar.isNotEmpty) ListeKarti(satirlar: [for (final r in satirlar) _aidatSatiri(r)]),
            ],
    );
  }
}

/// Bir sporcunun aidat ayları ve ödemeleri. Veli yalnız görür.
class SporcuAidatSayfasi extends StatefulWidget {
  const SporcuAidatSayfasi({super.key, required this.api, required this.sporcuId, required this.yonetici});
  final Api api;
  final String sporcuId;
  final bool yonetici;
  @override
  State<SporcuAidatSayfasi> createState() => _SporcuAidatSayfasiState();
}

class _SporcuAidatSayfasiState extends State<SporcuAidatSayfasi> with Yukleyici {
  @override
  Future<Json> getir() => widget.api.istek('dues/athlete', sorgu: {'athlete_id': widget.sporcuId});

  Future<void> _form(String baslik, List<Alan> alanlar, Json ilk, String yol) async {
    if (await formAc(context, baslik: baslik, alanlar: alanlar, ilk: ilk, kaydet: (d) => widget.api.istek(yol, method: 'POST', govde: d)) && mounted) await yukle();
  }

  Future<void> _pasifKurali(bool deger) async {
    try {
      await widget.api.istek('dues/no-passive', method: 'POST', govde: {'athlete_id': widget.sporcuId, 'value': deger});
      if (mounted) bilgiGoster(context, M.kaydedildi);
    } catch (e) {
      if (mounted) bilgiGoster(context, e.toString());
    }
    if (mounted) await yukle();
  }

  Future<void> _odemeIptal(Json p) async {
    if (!await onayIste(context, M.odemeIptal)) return;
    try {
      await widget.api.istek('dues/pay-cancel', method: 'POST', govde: {'id': p['id']});
    } catch (e) {
      if (mounted) bilgiGoster(context, e.toString());
    }
    if (mounted) await yukle();
  }

  @override
  Widget build(BuildContext context) {
    final api = widget.api;
    final s = jsonHarita(veri['athlete']);
    final ad = '${s['full_name'] ?? ''}';
    final borc = (veri['debt'] as num?) ?? 0;
    final aylar = jsonSatirlar(veri['charges']);
    final odemeler = jsonSatirlar(veri['payments']);
    final borclular = aylar.where((c) => (c['remaining'] as num) > 0).toList().reversed.toList();
    return Sayfa(
      api: api,
      baslik: ad.isEmpty ? M.aidat : ad,
      mesgul: mesgul,
      hata: hata,
      yenile: yukle,
      dugme: !widget.yonetici || s.isEmpty
          ? null
          : PopupMenuButton<String>(
              icon: Icon(Icons.more_vert_rounded, color: Renk.ana),
              onSelected: (v) => v == 'pasif'
                  ? _pasifKurali(!jsonEvet(s['no_passive']))
                  : v == 'muaf'
                  ? muafFormu(context, api, sporcuId: widget.sporcuId, ad: ad).then((r) => r && mounted ? yukle() : null)
                  : _form(M.ozelTutar, const [Alan('amount', M.ozelTutarAlan, tur: AlanTuru.sayi)], {'athlete_id': widget.sporcuId, 'amount': s['custom_amount'] == null ? '' : paraYaz(s['custom_amount']).replaceAll('.', '')}, 'dues/custom'),
              itemBuilder: (_) => [
                const PopupMenuItem(value: 'muaf', child: Text(M.muafEkle)),
                const PopupMenuItem(value: 'ozel', child: Text(M.ozelTutar)),
                if (s['no_passive'] != null) PopupMenuItem(value: 'pasif', child: Text(jsonEvet(s['no_passive']) ? M.pasifKurali : M.pasifeDusmesin)),
              ],
            ),
      ustEk: veri.isEmpty
          ? null
          : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(borc > 0 ? M.borc : M.borcYok, style: const TextStyle(color: Renk.panelYazi, fontWeight: FontWeight.w600)),
              if (borc > 0) Text(api.para(borc), style: TextStyle(color: Renk.vurgu, fontSize: 32, fontWeight: FontWeight.w700)),
              if (s['custom_amount'] != null) Text('${M.ozelTutar}: ${api.para(s['custom_amount'])}', style: const TextStyle(color: Colors.white)),
              if (jsonEvet(s['no_passive'])) const Text(M.pasifeDusmesin, style: TextStyle(color: Colors.white)),
              for (final e in jsonSatirlar(veri['exemptions'])) Text('${M.muaf}: ${muafAraligi(e)}', style: const TextStyle(color: Colors.white)),
            ]),
      cocuklar: veri.isEmpty
          ? const []
          : [
              if (widget.yonetici && borclular.length > 1)
                FilledButton.icon(
                  onPressed: mesgul
                      ? null
                      : () async {
                          final r = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => TopluTahsilatSayfasi(api: api, ad: ad, aylar: borclular)));
                          if (r != true || !context.mounted) return;
                          bilgiGoster(context, M.odemeAlindi);
                          await yukle();
                        },
                  icon: const Icon(Icons.library_add_check_rounded),
                  label: const Text(M.topluAl),
                ),
              if (!widget.yonetici && borc > 0 && odemeBilgisiVar(api)) FilledButton.icon(onPressed: () => odemeBilgisiAc(context, api, ad, borc), icon: const Icon(Icons.account_balance_rounded), label: const Text(M.ode)),
              const Baslik(M.aylik),
              if (aylar.isEmpty) const Kart(child: SizedBox(width: double.infinity, child: Text(M.kayitYok, style: TextStyle(color: Renk.gri)))),
              for (final c in aylar)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Kart(
                    onTap: !widget.yonetici ? null : () => _form(M.tutariDegistir, const [Alan('amount', M.tutar, tur: AlanTuru.sayi, zorunlu: true), Alan('note', M.notKisa)], {'id': c['id'], 'amount': paraYaz(c['amount']).replaceAll('.', ''), 'note': c['note']}, 'dues/charge'),
                    child: Row(children: [
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(ayAdi('${c['period']}'), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16, color: Renk.yazi)),
                          Text('${api.para(c['amount'])} · ${M.sonOdeme} ${tarihGoster(c['due_date'])}', style: const TextStyle(color: Renk.gri, fontSize: 13)),
                          if ((c['discount'] as num) > 0) Text('${api.para(c['discount'])} ${M.kardesIndirimi}', style: const TextStyle(color: Renk.yesil, fontSize: 13)),
                          const SizedBox(height: 6),
                          Etiket(aidatEtiketi(c['status'])),
                        ]),
                      ),
                      if (c['status'] != 'paid')
                        widget.yonetici
                            ? FilledButton(
                                onPressed: mesgul
                                    ? null
                                    : () async {
                                        if (await aidatAl(context, api, c, ad) && mounted) await yukle();
                                      },
                                child: const Text(M.aidatAl),
                              )
                            : Text(api.para(c['remaining']), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 18, color: Renk.yazi)),
                    ]),
                  ),
                ),
              const Baslik(M.odemeler),
              if (odemeler.isEmpty) const Kart(child: SizedBox(width: double.infinity, child: Text(M.odemeYok, style: TextStyle(color: Renk.gri)))),
              for (final p in odemeler)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Kart(
                    child: Row(children: [
                      const Icon(Icons.check_circle_rounded, color: Renk.yesil),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(api.para(p['amount']), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16, color: Renk.yazi)),
                          Text([tarihGoster(p['paid_on']), M.yontemler['${p['method']}'], ayAdi('${p['period']}'), if ('${p['note'] ?? ''}'.isNotEmpty) p['note']].join(' · '), style: const TextStyle(color: Renk.gri, fontSize: 13)),
                        ]),
                      ),
                      if (widget.yonetici) IconButton(onPressed: mesgul ? null : () => _odemeIptal(p), icon: const Icon(Icons.undo_rounded, color: Renk.gri), tooltip: M.iptalEtOdeme),
                    ]),
                  ),
                ),
            ],
    );
  }
}

String muafAraligi(Json e) => e['to_period'] == null ? '${ayAdi('${e['from_period']}')} · ${M.suresiz}' : '${ayAdi('${e['from_period']}')} - ${ayAdi('${e['to_period']}')}';

Future<bool> muafFormu(BuildContext context, Api api, {String? sporcuId, String? ad}) async {
  var sporcular = <String, String>{if (sporcuId != null) sporcuId: ad ?? ''};
  if (sporcuId == null) {
    try {
      sporcular = {for (final s in jsonSatirlar((await api.istek('athletes', sorgu: {'active': '1'}))['rows'])) '${s['id']}': '${s['full_name']} (${s['group_name']})'};
    } catch (e) {
      if (context.mounted) bilgiGoster(context, e.toString());
      return false;
    }
  }
  if (!context.mounted) return false;
  return formAc(
    context,
    baslik: M.muafEkle,
    aciklama: M.muafAciklama,
    alanlar: [
      Alan('athlete_id', M.adSoyad, tur: AlanTuru.secim, secenekler: sporcular, zorunlu: true),
      Alan('from_period', M.baslangicAyi, tur: AlanTuru.secim, secenekler: aySecenekleri(), zorunlu: true),
      Alan('to_period', M.bitisAyi, tur: AlanTuru.secim, secenekler: {'': M.suresiz, ...aySecenekleri(geri: 0, ileri: 24)}),
      const Alan('reason', M.neden),
    ],
    ilk: {'athlete_id': sporcuId, 'from_period': buAy(), 'to_period': ''},
    kaydet: (d) => api.istek('exemptions', method: 'POST', govde: d),
  );
}

class MuafSayfasi extends StatelessWidget {
  const MuafSayfasi({super.key, required this.api});
  final Api api;
  @override
  Widget build(BuildContext context) {
    return ListeSayfasi(
      baslik: M.muafListesi,
      yukle: () async => jsonSatirlar((await api.istek('exemptions'))['rows']),
      ekle: (c) => muafFormu(c, api),
      satir: (c, s, yenile) => ListTile(
        title: Text('${s['full_name']} · ${s['group_name']}', style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text([muafAraligi(s), if ('${s['reason']}'.isNotEmpty) s['reason'], if (!jsonEvet(s['is_active'])) M.suresiDoldu].join(' · ')),
        trailing: IconButton(
          icon: const Icon(Icons.delete_outline_rounded),
          tooltip: M.sil,
          onPressed: () async {
            if (!await onayIste(c, M.silinsinMi, evet: M.sil)) return;
            try {
              await api.istek('exemptions/delete', method: 'POST', govde: {'id': s['id']});
            } catch (e) {
              if (c.mounted) bilgiGoster(c, e.toString());
            }
            await yenile();
          },
        ),
      ),
    );
  }
}

/// Velinin çocukları ve borçları.
class VeliAidatSayfasi extends StatefulWidget {
  const VeliAidatSayfasi({super.key, required this.api});
  final Api api;
  @override
  State<VeliAidatSayfasi> createState() => _VeliAidatSayfasiState();
}

class _VeliAidatSayfasiState extends State<VeliAidatSayfasi> with Yukleyici {
  @override
  Future<Json> getir() => widget.api.istek('home');

  @override
  Widget build(BuildContext context) {
    final cocuklar = jsonSatirlar(veri['children']);
    final toplam = cocuklar.fold<num>(0, (t, c) => t + ((c['debt'] as num?) ?? 0));
    return Sayfa(
      api: widget.api,
      baslik: M.aidat,
      mesgul: mesgul,
      hata: hata,
      yenile: yukle,
      ustEk: veri.isEmpty ? null : Text(toplam > 0 ? '${M.borc}: ${widget.api.para(toplam)}' : M.borcYok, style: TextStyle(color: toplam > 0 ? Renk.vurgu : Colors.white, fontSize: 26, fontWeight: FontWeight.w700)),
      cocuklar: [
        if (!mesgul && hata == null && cocuklar.isEmpty) const BosDurum(simge: Icons.payments_outlined, metin: M.kayitYok),
        for (final c in cocuklar)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Kart(
              onTap: () => git(SporcuAidatSayfasi(api: widget.api, sporcuId: '${c['id']}', yonetici: false)),
              child: Row(children: [
                Avatar(api: widget.api, id: c['id'], ad: '${c['full_name']}', surum: c['photo_v'], boyut: 72),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${c['full_name']}', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 17, color: Renk.yazi)),
                    Text('${c['group_name']}', style: const TextStyle(color: Renk.gri)),
                    const SizedBox(height: 4),
                    Text(((c['debt'] as num?) ?? 0) > 0 ? '${M.borc}: ${widget.api.para(c['debt'])}' : M.borcYok, style: TextStyle(fontWeight: FontWeight.w600, color: ((c['debt'] as num?) ?? 0) > 0 ? Renk.kirmizi : Renk.yesil)),
                  ]),
                ),
                const Icon(Icons.chevron_right_rounded, color: Renk.gri),
              ]),
            ),
          ),
      ],
    );
  }
}
