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
        'done' => (M.alindi, Renk.yesil, Icons.check_circle_rounded),
        'started' => (M.yarimKaldi, const Color(0xFFB87100), Icons.pending_rounded),
        'planned' => (M.bitmedi, Renk.gri, Icons.schedule_rounded),
        'cancelled' => (M.iptal, Renk.gri, Icons.event_busy_rounded),
        _ => (M.alinmadi, Renk.kirmizi, Icons.cancel_rounded),
      };

  Widget _satir(Json t) {
    final (ad, renk, simge) = _gorunum(yoklamaDurumu(t));
    final toplam = int.tryParse('${t['marked_count']}') ?? 0;
    final iptal = '${t['status']}' == 'cancelled';
    return InkWell(
      onTap: iptal ? null : () => git(YoklamaSayfasi(api: widget.api, idmanId: '${t['id']}', yonetici: widget.yonetici)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
        child: Row(children: [
          SimgeRozeti(simge, renk: renk),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${t['group_name']}', style: const TextStyle(fontSize: 14.5, letterSpacing: -0.2, fontWeight: FontWeight.w600, color: Renk.yazi)),
              Text(['${t['start_time']}', if (t['venue_name'] != null) '${t['venue_name']}'].join(' · '), style: const TextStyle(color: Renk.gri, fontSize: 12.5, height: 1.4)),
              Text(toplam > 0 && t['came_count'] != null ? '$ad · ${M.sporcudanGeldi(toplam, int.parse('${t['came_count']}'))}' : ad, style: TextStyle(color: renk, fontWeight: FontWeight.w500, fontSize: 12.5, height: 1.4)),
            ]),
          ),
          if (!iptal) const Icon(Icons.chevron_right_rounded, color: Color(0xFFB4BBC7), size: 22),
        ]),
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
          Sekmeler(
            adlar: ['${M.alinmadi} (${eksik.length})', '${M.alindi} (${alinan.length})', '${M.hepsi} (${hepsi.length})'],
            secili: const ['missing', 'done', ''].indexOf(_suzgec),
            sec: (i) => setState(() => _suzgec = const ['missing', 'done', ''][i]),
          ),
          const SizedBox(height: 10),
          Text('${M.bugun} ve son $_gun gün', textAlign: TextAlign.center, style: const TextStyle(color: Renk.gri, fontWeight: FontWeight.w600, fontSize: 13)),
          if (liste.isEmpty) BosDurum(simge: _suzgec == 'missing' && hepsi.isNotEmpty ? Icons.verified_rounded : Icons.event_busy_rounded, metin: _suzgec == 'missing' && hepsi.isNotEmpty ? M.hepsiAlinmis : M.kayitYok),
          for (final gun in {for (final t in liste) '${t['training_date']}'}) ...[
            Baslik(gunTarih(gun)),
            ListeKarti(satirlar: [for (final t in liste) if ('${t['training_date']}' == gun) _satir(t)]),
          ],
          const SizedBox(height: 20),
          if (_gun < 90)
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(minimumSize: const Size(64, 50)),
              onPressed: mesgul
                  ? null
                  : () {
                      _gun = _gun < 30 ? 30 : 90;
                      yukle();
                    },
              icon: const Icon(Icons.history_rounded),
              label: const Text(M.dahaEskiIdman),
            ),
        ],
      ],
    );
  }
}
