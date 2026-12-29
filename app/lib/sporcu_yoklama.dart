import 'package:flutter/material.dart';

import 'api.dart';
import 'form.dart';
import 'grafik.dart';
import 'metinler.dart';
import 'tema.dart';

/// Bir sporcunun yoklama istatistiği ve bütün idmanları. Yönetici, grubun hocası ve velisi görür.
class SporcuGecmisSayfasi extends StatefulWidget {
  const SporcuGecmisSayfasi({super.key, required this.api, required this.sporcu});
  final Api api;
  final Json sporcu;
  @override
  State<SporcuGecmisSayfasi> createState() => _SporcuGecmisSayfasiState();
}

class _SporcuGecmisSayfasiState extends State<SporcuGecmisSayfasi> with Yukleyici {
  @override
  Future<Json> getir() async {
    final id = '${widget.sporcu['id']}';
    final gecmis = await widget.api.istek('athlete-attendance', sorgu: {'athlete_id': id});
    return {...await widget.api.istek('athlete-card', sorgu: {'id': id}), ...gecmis};
  }

  Widget _sayi(dynamic n, String ad) => Expanded(
        child: Column(children: [
          Text('${n ?? '-'}', style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w900)),
          Text(ad, textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFFDCE9F7), fontSize: 12)),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final s = jsonHarita(veri['athlete']);
    final k = {for (final e in jsonHarita(veri['attendance']).entries) e.key: int.tryParse('${e.value}') ?? 0};
    final gelen = (k['present'] ?? 0) + (k['late'] ?? 0);
    final toplam = k.values.fold<int>(0, (a, b) => a + b);
    final aylar = jsonSatirlar(veri['months']);
    final satirlar = jsonSatirlar(veri['rows']);
    return Sayfa(
      api: widget.api,
      baslik: M.yoklamaKisa,
      mesgul: mesgul,
      hata: hata,
      yenile: yukle,
      ustEk: veri.isEmpty
          ? null
          : Column(children: [
              Row(children: [
                Halka(oran: toplam == 0 ? null : (100 * gelen / toplam).round()),
                const SizedBox(width: 18),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${s['full_name']}', style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w900)),
                    const SizedBox(height: 4),
                    Text('$toplam ${M.idmanSayisi} · $gelen ${M.katilim}', style: const TextStyle(color: Color(0xFFDCE9F7))),
                    if (veri['group_rate'] != null) Text(M.grupOrtalamasi(int.parse('${veri['group_rate']}')), style: const TextStyle(color: Color(0xFFDCE9F7))),
                    if ((int.tryParse('${veri['streak']}') ?? 0) > 1) Text(M.seri(int.parse('${veri['streak']}')), style: const TextStyle(color: Renk.turuncu, fontWeight: FontWeight.w800)),
                  ]),
                ),
              ]),
              const SizedBox(height: 14),
              Row(children: [
                _sayi(k['absent'], M.gelmeme),
                _sayi(k['excused'], M.yoklamaDurumlari['excused']!.toLowerCase().replaceAll('i̇', 'i')),
                _sayi(k['late'], M.gecKalma),
                if (veri['late_avg'] != null) _sayi('${veri['late_avg']} dk', M.ortGec),
              ]),
            ]),
      cocuklar: [
        if (!mesgul && hata == null && satirlar.isEmpty) const BosDurum(simge: Icons.fact_check_outlined, metin: M.veriYok),
        if (aylar.isNotEmpty) ...[
          const Baslik(M.aylaraGore),
          Kart(
            child: SutunGrafik(
              renkler: [Renk.ana],
              enBuyuk: 100,
              sutunlar: [
                for (final a in aylar)
                  Sutun(M.aylarKisa[int.parse('${a['period']}'.split('-')[1]) - 1], [100 * (a['came'] as int) / (a['total'] as int)], M.sporcudanAy(a['total'] as int, a['came'] as int)),
              ],
            ),
          ),
        ],
        if (satirlar.isNotEmpty) const Baslik(M.butunIdmanlar),
        for (final r in satirlar)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Kart(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              child: Row(children: [
                DurumRozeti(durum: '${r['status']}', boyut: 34),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${tarihGoster(r['training_date'])} · ${r['start_time']}', style: const TextStyle(fontWeight: FontWeight.w800, color: Renk.lacivert)),
                    Text([M.yoklamaDurumlari['${r['status']}'] ?? '${r['status']}', if (r['late_minutes'] != null) '${r['late_minutes']} dk', if ('${r['note'] ?? ''}'.isNotEmpty) '${r['note']}'].join(' · '), style: const TextStyle(color: Renk.gri, fontSize: 13)),
                  ]),
                ),
              ]),
            ),
          ),
      ],
    );
  }
}
