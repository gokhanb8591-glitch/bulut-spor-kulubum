import 'package:flutter/material.dart';

import 'api.dart';
import 'form.dart';
import 'grafik.dart';
import 'metinler.dart';
import 'paylas.dart';
import 'tema.dart';
import 'yonetim.dart';

class IstatistikSayfasi extends StatefulWidget {
  const IstatistikSayfasi({super.key, required this.api});
  final Api api;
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
      'date_from': tarihYaz(DateTime(b.year, b.month, b.day - int.parse(_donem) + 1)),
      'date_to': tarihYaz(b),
      if (_grup.isNotEmpty) 'group_id': _grup,
    });
  }

  void _degis(void Function() f) {
    setState(f);
    yukle();
  }

  Widget _kisi(Json s, String deger, Color renk) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(children: [
          Avatar(api: widget.api, id: s['id'], ad: '${s['full_name']}', surum: s['photo_v'], boyut: 40),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${s['full_name']}', style: const TextStyle(fontWeight: FontWeight.w700, color: Renk.lacivert)),
              Text('${s['group_name']}', style: const TextStyle(color: Renk.gri, fontSize: 12)),
            ]),
          ),
          Container(width: 10, height: 10, decoration: BoxDecoration(color: renk, shape: BoxShape.circle)),
          const SizedBox(width: 8),
          Text(deger, style: const TextStyle(fontWeight: FontWeight.w800, color: Renk.lacivert)),
        ]),
      );

  Widget _sayi(dynamic n, String ad) => Expanded(
        child: Column(children: [
          Text('${n ?? 0}', style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w900)),
          Text(ad, textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFFDCE9F7), fontSize: 12)),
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
    final dusen = sporcular.where((s) => s['prev_rate'] != null && (s['prev_rate'] as int) - (s['rate'] as int) >= 10).toList()..sort((a, b) => ((b['prev_rate'] as int) - (b['rate'] as int)).compareTo((a['prev_rate'] as int) - (a['rate'] as int)));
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
              icon: const Icon(Icons.table_view, color: Colors.white),
              onPressed: () => csvPaylas(context, 'yoklama-${veri['date_from']}-${veri['date_to']}', [
                [M.adSoyad, M.grup, M.idmanSayisi, ...M.yoklamaDurumlari.values, '${M.katilimOrani} (%)'],
                for (final s in sporcular) [s['full_name'], s['group_name'], s['total'], s['present'], s['absent'], s['excused'], s['late'], s['rate']],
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
              const Text(M.katilimOrani, style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800)),
              if (fark != null)
                Row(children: [
                  Icon(fark > 0 ? Icons.trending_up : (fark < 0 ? Icons.trending_down : Icons.trending_flat), color: Renk.turuncu, size: 20),
                  const SizedBox(width: 6),
                  Expanded(child: Text('${fark > 0 ? '+' : ''}$fark ${M.puan}, ${M.oncekiDonem}', style: const TextStyle(color: Color(0xFFDCE9F7), fontSize: 13))),
                ]),
            ]),
          ),
        ]),
        const SizedBox(height: 14),
        Row(children: [_sayi(veri['training_count'], M.idmanSayisi), _sayi(o['absent'], M.gelmeme), _sayi(o['late'], M.gecKalma)]),
      ]),
      cocuklar: [
        if (!mesgul && hata == null && o.isEmpty) const BosDurum(simge: Icons.insights, metin: M.veriYok),
        if (o.isNotEmpty) ...[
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
          if (dusen.isNotEmpty) ...[const Baslik(M.dusenler), Kart(child: Column(children: [for (final s in dusen.take(5)) _kisi(s, '%${s['prev_rate']} → %${s['rate']}', Renk.kirmizi)]))],
          if (gec.isNotEmpty) ...[const Baslik(M.gecKalanlar), Kart(child: Column(children: [for (final s in gec.take(5)) _kisi(s, '${s['late']} ${M.kez}', Renk.turuncu)]))],
          const Baslik(M.butunSporcular),
          Kart(child: Column(children: [for (final s in sporcular) _kisi(s, '%${s['rate']}', katilimRengi(s['rate']))])),
        ],
      ],
    );
  }
}
