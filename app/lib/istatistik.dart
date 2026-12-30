import 'package:flutter/material.dart';

import 'api.dart';
import 'form.dart';
import 'grafik.dart';
import 'metinler.dart';
import 'paylas.dart';
import 'sporcu_yoklama.dart';
import 'tema.dart';
import 'yoklama.dart';
import 'yoklamalar.dart';
import 'yonetim.dart';

class IstatistikSayfasi extends StatefulWidget {
  const IstatistikSayfasi({super.key, required this.api, this.yonetici = false});
  final Api api;
  final bool yonetici;
  @override
  State<IstatistikSayfasi> createState() => _IstatistikSayfasiState();
}

class _IstatistikSayfasiState extends State<IstatistikSayfasi> with Yukleyici {
  String _donem = '30';
  String _grup = '';
  Map<String, String> _gruplar = {};

  @override
  Future<Json> getir() async {
    if (_gruplar.isEmpty) _gruplar = await secenekYukle(widget.api, 'groups');
    final b = DateTime.now();
    return widget.api.istek('stats', sorgu: {
      // Sezon 1 Ağustos'ta başlar ve geçen sezonun aynı günleriyle kıyaslanır.
      'date_from': tarihYaz(_donem == 'sezon' ? DateTime(b.month < 8 ? b.year - 1 : b.year, 8) : DateTime(b.year, b.month, b.day - int.parse(_donem) + 1)),
      if (_donem == 'sezon') 'compare': 'year',
      'date_to': tarihYaz(b),
      if (_grup.isNotEmpty) 'group_id': _grup,
    });
  }

  void _degis(void Function() f) {
    setState(f);
    yukle();
  }

  Widget _kisi(Json s, String deger, Color renk, [String? alt]) => InkWell(
        onTap: () => git(SporcuGecmisSayfasi(api: widget.api, sporcu: s)),
        child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(children: [
          Avatar(api: widget.api, id: s['id'], ad: '${s['full_name']}', surum: s['photo_v'], boyut: 40),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${s['full_name']}', style: const TextStyle(fontWeight: FontWeight.w600, color: Renk.yazi)),
              Text(alt ?? '${s['group_name']}', style: const TextStyle(color: Renk.gri, fontSize: 12)),
            ]),
          ),
          Container(width: 10, height: 10, decoration: BoxDecoration(color: renk, shape: BoxShape.circle)),
          const SizedBox(width: 8),
          Text(deger, style: const TextStyle(fontWeight: FontWeight.w600, color: Renk.yazi)),
        ]),
        ),
      );

  Widget _bolum(List<Widget> satirlar, [String? aciklama]) => Kart(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (aciklama != null) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(aciklama, style: const TextStyle(color: Renk.gri, fontSize: 13, height: 1.35))),
          ...satirlar,
        ]),
      );

  Widget _sayi(dynamic n, String ad) => Expanded(
        child: Column(children: [
          Text('${n ?? 0}', style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w700)),
          Text(ad, textAlign: TextAlign.center, style: const TextStyle(color: Renk.panelYazi, fontSize: 12)),
        ]),
      );

  String _slot(String s) {
    final p = s.split(' ');
    return '${M.gunler[p.first] ?? p.first} ${p.last}';
  }

  @override
  Widget build(BuildContext context) {
    final o = jsonHarita(veri['summary']);
    final once = jsonHarita(veri['previous']);
    final sporcular = jsonSatirlar(veri['athletes']);
    final fark = o.isEmpty || once.isEmpty ? null : (o['rate'] as int) - (once['rate'] as int);
    final kisiler = {for (final s in sporcular) '${s['id']}': s};
    List<Json> sec(String anahtar) => [for (final id in (veri[anahtar] is List ? veri[anahtar] as List : const [])) if (kisiler['$id'] != null) kisiler['$id']!];
    final dikkat = sec('attention')..sort((a, b) => (a['rate'] as int).compareTo(b['rate'] as int));
    final tam = sec('perfect');
    final dusen = jsonSatirlar(veri['declining']).where((d) => kisiler['${d['id']}'] != null).toList();
    final cizelge = jsonHarita(veri['grid']);
    final gec = sporcular.where((s) => (s['late'] as int) > 0).toList()..sort((a, b) => (b['late'] as int).compareTo(a['late'] as int));
    return Sayfa(
      api: widget.api,
      baslik: M.istatistik,
      mesgul: mesgul,
      hata: hata,
      yenile: yukle,
      dugme: sporcular.isEmpty
          ? null
          : IconButton(
              tooltip: M.excel,
              icon: Icon(Icons.table_view_rounded, color: Renk.ana),
              onPressed: () => csvPaylas(context, 'yoklama-${veri['date_from']}-${veri['date_to']}', [
                [M.adSoyad, M.grup, M.idmanSayisi, ...M.yoklamaDurumlari.values, M.habersiz, '${M.katilimOrani} (%)'],
                for (final s in sporcular) [s['full_name'], s['group_name'], s['total'], s['present'], s['absent'], s['excused'], s['late'], s['unnotified'], s['rate']],
              ]),
            ),
      ustEk: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Secenekler(secenekler: M.donemler, secili: _donem, sec: (d) => _degis(() => _donem = d)),
        if (_gruplar.length > 1) ...[
          const SizedBox(height: 8),
          Secenekler(secenekler: {'': M.butunGruplar, ..._gruplar}, secili: _grup, sec: (g) => _degis(() => _grup = g)),
        ],
        const SizedBox(height: 16),
        Row(children: [
          Halka(oran: o['rate'] as int?),
          const SizedBox(width: 18),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text(M.katilimOrani, style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w600)),
              if (fark != null)
                Row(children: [
                  Icon(fark > 0 ? Icons.trending_up_rounded : (fark < 0 ? Icons.trending_down_rounded : Icons.trending_flat_rounded), color: Renk.vurgu, size: 20),
                  const SizedBox(width: 6),
                  Expanded(child: Text('${fark > 0 ? '+' : ''}$fark ${M.puan}, ${_donem == 'sezon' ? M.gecenSezon : M.oncekiDonem}', style: const TextStyle(color: Renk.panelYazi, fontSize: 13))),
                ]),
            ]),
          ),
        ]),
        const SizedBox(height: 14),
        Row(children: [_sayi(veri['training_count'], M.idmanSayisi), _sayi(o['absent'], M.gelmeme), if (veri['unnotified'] != null) _sayi(veri['unnotified'], M.habersiz), _sayi(o['late'], M.gecKalma)]),
      ]),
      cocuklar: [
        if ((int.tryParse('${veri['missing_attendance']}') ?? 0) > 0)
          Kart(
            renk: Renk.turuncuZemin,
            onTap: () => git(YoklamalarSayfasi(api: widget.api, yonetici: widget.yonetici)),
            child: Row(children: [
              const Icon(Icons.warning_amber_rounded, color: Renk.koyuTuruncu),
              const SizedBox(width: 10),
              Expanded(child: Text(M.yoklamasizUyari(int.parse('${veri['missing_attendance']}')), style: const TextStyle(color: Color(0xFF6B4200), fontWeight: FontWeight.w600, height: 1.3))),
              const Icon(Icons.chevron_right_rounded, color: Renk.koyuTuruncu),
            ]),
          ),
        if (!mesgul && hata == null && o.isEmpty) const BosDurum(simge: Icons.insights_rounded, metin: M.veriYok),
        if (o.isNotEmpty) ...[
          if (dikkat.isNotEmpty) ...[
            const Baslik(M.dikkat),
            _bolum([for (final s in dikkat) _kisi(s, '%${s['rate']}', Renk.kirmizi, (s['streak_missed'] as int) >= 2 ? '${s['group_name']} · ${M.ustUste(s['streak_missed'] as int)}' : null)], M.dikkatAciklama),
          ],
          if (dusen.isNotEmpty) ...[
            const Baslik(M.dusenler),
            _bolum([for (final d in dusen) _kisi(kisiler['${d['id']}']!, '%${d['now']}', Renk.turuncu, '${d['group_name'] ?? kisiler['${d['id']}']!['group_name']} · ${M.once} %${d['before']}')], M.dususAciklama),
          ],
          const Baslik(M.haftalik),
          Kart(
            child: SutunGrafik(
              renkler: [Renk.ana],
              enBuyuk: 100,
              sutunlar: [
                for (final h in jsonSatirlar(veri['weeks'])) Sutun('${int.parse('${h['label']}'.split('-')[2])} ${M.aylarKisa[int.parse('${h['label']}'.split('-')[1]) - 1]}', [(h['rate'] as num).toDouble()], '%${h['rate']}'),
              ],
            ),
          ),
          for (final (ad, anahtar) in const [(M.grupKatilim, 'groups'), (M.saatKatilim, 'slots'), (M.sahaKatilim, 'venues')])
            if (jsonSatirlar(veri[anahtar]).length > 1) ...[
              Baslik(ad),
              Kart(child: Column(children: [for (final g in jsonSatirlar(veri[anahtar])) CubukSatiri(ad: anahtar == 'slots' ? _slot('${g['label']}') : '${g['label']}', oran: g['rate'] as int, deger: '%${g['rate']}')])),
            ],
          const Baslik(M.cizelge),
          if (cizelge.isEmpty)
            const Kart(child: Text(M.cizelgeGrup, style: TextStyle(color: Renk.gri)))
          else
            YoklamaCizelgesi(veri: cizelge, ac: (id) => git(YoklamaSayfasi(api: widget.api, idmanId: id, yonetici: widget.yonetici))),
          if (gec.isNotEmpty) ...[const Baslik(M.gecKalanlar), _bolum([for (final s in gec.take(8)) _kisi(s, '${s['late']} ${M.kez}', Renk.turuncu, s['late_avg'] == null ? null : '${s['group_name']} · ${M.ortalama} ${s['late_avg']} dk')])],
          if (tam.isNotEmpty) ...[const Baslik(M.hicKacirmayan), _bolum([for (final s in tam) _kisi(s, '${s['total']}/${s['total']}', Renk.yesil)])],
          const Baslik(M.butunSporcular),
          Kart(child: Column(children: [for (final s in sporcular) _kisi(s, '%${s['rate']}', katilimRengi(s['rate']))])),
        ],
      ],
    );
  }
}

/// Sporcu ve idman çizelgesi: solda adlar sabit, sağda idmanlar yana kayar; en yeni idman sağdadır.
class YoklamaCizelgesi extends StatelessWidget {
  const YoklamaCizelgesi({super.key, required this.veri, required this.ac});
  final Json veri;
  final void Function(String idmanId) ac;
  static const _satir = 36.0;
  static const _hucre = 36.0;
  @override
  Widget build(BuildContext context) {
    final idmanlar = jsonSatirlar(veri['sessions']);
    final satirlar = jsonSatirlar(veri['rows']);
    return Kart(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text(M.cizelgeAciklama, style: TextStyle(color: Renk.gri, fontSize: 13)),
        const SizedBox(height: 8),
        Wrap(spacing: 14, runSpacing: 6, children: [
          for (final e in M.yoklamaDurumlari.entries) Row(mainAxisSize: MainAxisSize.min, children: [DurumRozeti(durum: e.key, boyut: 20), const SizedBox(width: 5), Text(e.value, style: const TextStyle(color: Renk.gri, fontSize: 12.5))]),
        ]),
        const SizedBox(height: 12),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(
            width: 112,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const SizedBox(height: 44),
              for (final s in satirlar) SizedBox(height: _satir, child: Align(alignment: Alignment.centerLeft, child: Text('${s['full_name']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600, color: Renk.yazi, fontSize: 13)))),
            ]),
          ),
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              reverse: true,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  for (final t in idmanlar)
                    InkWell(
                      onTap: () => ac('${t['id']}'),
                      child: SizedBox(
                        width: _hucre,
                        height: 44,
                        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                          Text('${int.parse('${t['date']}'.substring(8))}', style: TextStyle(fontWeight: FontWeight.w700, color: Renk.ana)),
                          Text(M.aylarKisa[int.parse('${t['date']}'.substring(5, 7)) - 1], style: const TextStyle(fontSize: 11, color: Renk.gri)),
                        ]),
                      ),
                    ),
                ]),
                for (final s in satirlar)
                  Row(children: [
                    for (final d in (s['cells'] as List)) SizedBox(width: _hucre, height: _satir, child: Center(child: d == null ? const Text('·', style: TextStyle(color: Renk.gri)) : DurumRozeti(durum: '$d'))),
                  ]),
              ]),
            ),
          ),
        ]),
      ]),
    );
  }
}
