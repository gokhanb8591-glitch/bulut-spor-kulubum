import 'package:flutter/material.dart';

import 'api.dart';
import 'haberler.dart';
import 'form.dart';
import 'maclar.dart';
import 'metinler.dart';
import 'paylas.dart';
import 'tema.dart';

/// Devamı bozulan çocuklar; yönetici bırakmadan önce veliyi arar.
class RisklerSayfasi extends StatefulWidget {
  const RisklerSayfasi({super.key, required this.api});
  final Api api;
  @override
  State<RisklerSayfasi> createState() => _RisklerSayfasiState();
}

class _RisklerSayfasiState extends State<RisklerSayfasi> with Yukleyici {
  @override
  Future<Json> getir() async {
    try {
      return await widget.api.istek('risks');
    } on ApiHatasi catch (e) {
      if (e.durum == 404) throw M.sunucuEski;
      rethrow;
    }
  }

  Future<void> _gorustum(Json s) async {
    final tamam = await formAc(context, baslik: '${s['full_name']}', alanlar: const [Alan('note', M.gorusmeNotu, tur: AlanTuru.uzunMetin)], ilk: {'athlete_id': s['id']}, kaydet: (d) => widget.api.istek('risks/contact', method: 'POST', govde: d));
    if (tamam && mounted) await yukle();
  }

  Future<void> _kaldir(Json s) async {
    try {
      await widget.api.istek('risks/contact', method: 'POST', govde: {'athlete_id': s['id'], 'undo': 1});
      if (mounted) await yukle();
    } catch (e) {
      if (mounted) bilgiGoster(context, e.toString());
    }
  }

  Widget _kart(Json s, bool gorusuldu) {
    final yuksek = s['level'] == 'high';
    final tel = '${s['phone'] ?? ''}';
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Kart(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Avatar(api: widget.api, id: s['id'], ad: '${s['full_name']}', surum: s['photo_v'], boyut: 46),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${s['full_name']}', style: const TextStyle(color: Renk.yazi, fontSize: 15.5, fontWeight: FontWeight.w700)),
                Text(['${s['group_name']}', if ('${s['parent_name'] ?? ''}'.isNotEmpty) '${s['parent_name']}'].join(' · '), style: const TextStyle(color: Renk.gri, fontSize: 12.5, height: 1.4)),
              ]),
            ),
          ]),
          const SizedBox(height: 10),
          if (!gorusuldu) Padding(padding: const EdgeInsets.only(bottom: 6), child: Etiket(yuksek ? (M.riskYuksek, Renk.kirmiziZemin, Renk.kirmizi) : (M.riskOrta, Renk.turuncuZemin, Renk.koyuTuruncu))),
          for (final n in (s['reasons'] as List? ?? const [])) BilgiSatiri(Icons.trending_down_rounded, '$n'),
          if (s['last_seen'] != null) BilgiSatiri(Icons.event_available_rounded, M.sonGelis(gunTarih(s['last_seen']))),
          if (gorusuldu) ...[
            BilgiSatiri(Icons.check_circle_rounded, '${s['contacted_by'] ?? ''} · ${neZaman(s['contacted_at'])}', renk: Renk.yesil),
            if ('${s['contact_note']}'.isNotEmpty) BilgiSatiri(Icons.notes_rounded, '${s['contact_note']}'),
            TextButton(onPressed: () => _kaldir(s), child: const Text(M.isaretiKaldir)),
          ] else ...[
            const SizedBox(height: 12),
            Row(children: [
              if (tel.isNotEmpty) ...[
                IconButton.filled(style: IconButton.styleFrom(backgroundColor: const Color(0xFF128C4B), minimumSize: const Size(48, 46)), tooltip: M.whatsapp, onPressed: () => whatsappAc(context, tel, metin: M.ozledikMetni('${widget.api.kulup['name'] ?? ''}', '${s['full_name']}'.split(' ').first)), icon: const Icon(Icons.chat_rounded, size: 20)),
                const SizedBox(width: 8),
                IconButton.filledTonal(style: IconButton.styleFrom(backgroundColor: Renk.soluk, foregroundColor: Renk.ana, minimumSize: const Size(48, 46)), tooltip: M.telefon, onPressed: () => telefonAc(context, tel), icon: const Icon(Icons.phone_rounded, size: 20)),
                const SizedBox(width: 8),
              ],
              Expanded(child: OutlinedButton(onPressed: () => _gorustum(s), child: const Text(M.gorustum))),
            ]),
          ],
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final satirlar = jsonSatirlar(veri['rows']);
    final gorusulen = jsonSatirlar(veri['contacted']);
    return Sayfa(
      api: widget.api,
      baslik: M.ayrilabilir,
      mesgul: mesgul,
      hata: hata,
      yenile: yukle,
      cocuklar: [
        if (veri.isNotEmpty) ...[
          const Padding(padding: EdgeInsets.fromLTRB(4, 4, 4, 16), child: Text(M.ayrilabilirAciklama, style: TextStyle(color: Renk.gri, fontSize: 13, height: 1.45))),
          if (satirlar.isEmpty) const BosDurum(simge: Icons.sentiment_satisfied_alt_rounded, metin: M.ayrilabilirYok),
          for (final s in satirlar) _kart(s, false),
          if (gorusulen.isNotEmpty) const Baslik(M.gorusulenler),
          for (final s in gorusulen) _kart(s, true),
        ],
      ],
    );
  }
}
