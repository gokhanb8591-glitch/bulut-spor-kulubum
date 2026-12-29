import 'package:flutter/material.dart';

import 'api.dart';
import 'form.dart';
import 'maclar.dart';
import 'metinler.dart';
import 'tema.dart';
import 'yoklama.dart';

/// Bir idmanın yoklama durumu: done, started, missing, planned ya da cancelled.
String yoklamaDurumu(Json t, [DateTime? simdi]) {
  final durum = '${t['status']}';
  if (durum == 'cancelled') return 'cancelled';
  if (durum == 'completed' || durum == 'approved') return 'done';
  final bas = DateTime.tryParse('${t['training_date']} ${t['start_time']}');
  final bitti = bas != null && !bas.add(Duration(minutes: int.tryParse('${t['duration_minutes']}') ?? 0)).isAfter(simdi ?? DateTime.now());
  final isaretli = (int.tryParse('${t['marked_count']}') ?? 0) > 0;
  return isaretli ? 'started' : (bitti ? 'missing' : 'planned');
}

/// Son günlerin bütün idmanları: hangisinin yoklaması alınmış, hangisininki alınmamış.
class YoklamalarSayfasi extends StatefulWidget {
  const YoklamalarSayfasi({super.key, required this.api, required this.yonetici});
  final Api api;
  final bool yonetici;
  @override
  State<YoklamalarSayfasi> createState() => _YoklamalarSayfasiState();
}

class _YoklamalarSayfasiState extends State<YoklamalarSayfasi> with Yukleyici {
  String _suzgec = 'missing';
  int _gun = 14;

  @override
  Future<Json> getir() {
    final b = DateTime.now();
    return widget.api.istek('trainings', sorgu: {'date_from': tarihYaz(DateTime(b.year, b.month, b.day - _gun)), 'date_to': tarihYaz(b)});
  }

  static (String, Color, IconData) _gorunum(String d) => switch (d) {
        'done' => (M.alindi, Renk.yesil, Icons.check_circle),
        'started' => (M.yarimKaldi, const Color(0xFFB87100), Icons.pending),
        'planned' => (M.bitmedi, Renk.gri, Icons.schedule),
        'cancelled' => (M.iptal, Renk.gri, Icons.event_busy),
        _ => (M.alinmadi, Renk.kirmizi, Icons.cancel),
      };

  Widget _sekme(String anahtar, int sayi, String ad, IconData simge, Color renk) {
    final secili = _suzgec == anahtar;
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Material(
          color: secili ? renk : Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: BorderSide(color: renk, width: 1.6)),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => setState(() => _suzgec = anahtar),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 4),
              child: Column(children: [
                Text('$sayi', style: TextStyle(color: secili ? Colors.white : renk, fontSize: 27, height: 1.1, fontWeight: FontWeight.w900)),
                const SizedBox(height: 2),
                FittedBox(
                  child: Row(children: [
                    Icon(simge, size: 16, color: secili ? Colors.white : renk),
                    const SizedBox(width: 4),
                    Text(ad, style: TextStyle(color: secili ? Colors.white : Renk.lacivert, fontWeight: FontWeight.w800)),
                  ]),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }

  Widget _satir(Json t) {
    final (ad, renk, simge) = _gorunum(yoklamaDurumu(t));
    final toplam = int.tryParse('${t['marked_count']}') ?? 0;
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: BorderSide(color: renk.withValues(alpha: 0.28))),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: '${t['status']}' == 'cancelled' ? null : () => git(YoklamaSayfasi(api: widget.api, idmanId: '${t['id']}', yonetici: widget.yonetici)),
          child: IntrinsicHeight(
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Container(width: 7, color: renk),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(13, 12, 8, 12),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${t['group_name']}', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: Renk.lacivert)),
                    Text(['${t['start_time']}', if (t['venue_name'] != null) '${t['venue_name']}'].join(' · '), style: const TextStyle(color: Renk.gri, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 6),
                    Row(children: [
                      Icon(simge, size: 18, color: renk),
                      const SizedBox(width: 6),
                      Expanded(child: Text(toplam > 0 && t['came_count'] != null ? '$ad · ${M.sporcudanGeldi(toplam, int.parse('${t['came_count']}'))}' : ad, style: TextStyle(color: renk, fontWeight: FontWeight.w800, fontSize: 13.5))),
                    ]),
                  ]),
                ),
              ),
              if ('${t['status']}' != 'cancelled') const Padding(padding: EdgeInsets.only(right: 8), child: Icon(Icons.chevron_right, color: Renk.gri)),
            ]),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hepsi = jsonSatirlar(veri['rows']).reversed.toList();
    bool acik(Json t) => const ['missing', 'started'].contains(yoklamaDurumu(t));
    final eksik = hepsi.where(acik).toList();
    final alinan = hepsi.where((t) => yoklamaDurumu(t) == 'done').toList();
    final liste = switch (_suzgec) { 'missing' => eksik, 'done' => alinan, _ => hepsi };
    return Sayfa(
      api: widget.api,
      baslik: M.yoklamalar,
      mesgul: mesgul,
      hata: hata,
      yenile: yukle,
      cocuklar: [
        if (veri.isNotEmpty) ...[
          Row(children: [
            _sekme('missing', eksik.length, M.alinmadi, Icons.cancel, eksik.isEmpty ? Renk.yesil : Renk.kirmizi),
            _sekme('done', alinan.length, M.alindi, Icons.check_circle, Renk.yesil),
            _sekme('', hepsi.length, M.hepsi, Icons.list_alt, Renk.ana),
          ]),
          const SizedBox(height: 10),
          Text('${M.bugun} ve son $_gun gün', textAlign: TextAlign.center, style: const TextStyle(color: Renk.gri, fontWeight: FontWeight.w600, fontSize: 13)),
          if (liste.isEmpty) BosDurum(simge: _suzgec == 'missing' && hepsi.isNotEmpty ? Icons.verified : Icons.event_busy, metin: _suzgec == 'missing' && hepsi.isNotEmpty ? M.hepsiAlinmis : M.kayitYok),
          for (final (i, t) in liste.indexed) ...[
            if (i == 0 || liste[i - 1]['training_date'] != t['training_date']) Baslik(gunTarih(t['training_date'])),
            _satir(t),
          ],
          if (_gun < 90)
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(minimumSize: const Size(64, 50)),
              onPressed: mesgul
                  ? null
                  : () {
                      _gun = _gun < 30 ? 30 : 90;
                      yukle();
                    },
              icon: const Icon(Icons.history),
              label: const Text(M.dahaEskiIdman),
            ),
        ],
      ],
    );
  }
}
