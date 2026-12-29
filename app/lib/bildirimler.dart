import 'package:flutter/material.dart';

import 'aidat.dart';
import 'api.dart';
import 'haberler.dart';
import 'maclar.dart';
import 'metinler.dart';
import 'sporcu_yoklama.dart';
import 'takvim.dart';
import 'tema.dart';
import 'yoklama.dart';

class BildirimlerSayfasi extends StatefulWidget {
  const BildirimlerSayfasi({super.key, required this.api, required this.rol});
  final Api api;
  final String rol;
  @override
  State<BildirimlerSayfasi> createState() => _BildirimlerSayfasiState();
}

class _BildirimlerSayfasiState extends State<BildirimlerSayfasi> with Yukleyici {
  static const _simgeler = {
    'news': (Icons.newspaper, Color(0xFF7A3FA0)),
    'match': (Icons.emoji_events, Color(0xFFC77700)),
    'payment': (Icons.check_circle, Renk.yesil),
    'dues': (Icons.payments, Renk.mavi),
    'remind': (Icons.notification_important, Renk.kirmizi),
    'attendance': (Icons.fact_check, Renk.kirmizi),
    'training': (Icons.event_busy, Renk.kirmizi),
    'reply': (Icons.event_busy, Color(0xFFC77700)),
    'correction': (Icons.rule, Renk.mavi),
  };

  @override
  Future<Json> getir() => widget.api.istek('notifications');

  Future<void> _okundu([dynamic id]) async {
    try {
      await widget.api.istek('notifications/read', method: 'POST', govde: {if (id != null) 'id': id});
    } catch (_) {
      // Okundu bilgisi yazılamazsa bildirim yeni görünmeye devam eder.
    }
  }

  Future<void> _ac(Json b) async {
    if (!jsonEvet(b['is_read'])) await _okundu(b['id']);
    if (!mounted) return;
    final Widget? hedef = switch ('${b['kind']}') {
      'match' => MacDetaySayfasi(api: widget.api, macId: '${b['ref_id']}', rol: widget.rol, kulupAdi: '${widget.api.kulup['name']}'),
      'news' => HaberlerSayfasi(api: widget.api, rol: widget.rol),
      'payment' || 'remind' => SporcuAidatSayfasi(api: widget.api, sporcuId: '${b['ref_id']}', yonetici: widget.rol == 'admin'),
      'reply' || 'attendance' => SporcuGecmisSayfasi(api: widget.api, sporcu: {'id': b['ref_id']}),
      'training' => TakvimSayfasi(api: widget.api, rol: widget.rol),
      'dues' when widget.rol == 'parent' => VeliAidatSayfasi(api: widget.api),
      'correction' when widget.rol == 'admin' => DuzeltmelerSayfasi(api: widget.api),
      _ => null,
    };
    if (hedef == null) {
      await yukle();
    } else {
      await git(hedef);
    }
  }

  @override
  Widget build(BuildContext context) {
    final satirlar = jsonSatirlar(veri['rows']);
    return Sayfa(
      api: widget.api,
      baslik: M.bildirimler,
      mesgul: mesgul,
      hata: hata,
      yenile: yukle,
      dugme: (int.tryParse('${veri['unread']}') ?? 0) == 0
          ? null
          : IconButton(
              onPressed: () async {
                await _okundu();
                if (mounted) await yukle();
              },
              icon: const Icon(Icons.done_all, color: Colors.white),
              tooltip: M.hepsiOkundu,
            ),
      cocuklar: [
        if (!mesgul && hata == null && satirlar.isEmpty) const BosDurum(simge: Icons.notifications_none, metin: M.bildirimYok),
        for (final b in satirlar)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Kart(
              renk: jsonEvet(b['is_read']) ? Colors.white : const Color(0xFFE4F1FB),
              onTap: () => _ac(b),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Builder(builder: (_) {
                  final (simge, renk) = _simgeler['${b['kind']}'] ?? (Icons.notifications, Renk.ana);
                  return CircleAvatar(radius: 22, backgroundColor: renk, child: Icon(simge, color: Colors.white, size: 22));
                }),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${b['title']}', style: TextStyle(fontWeight: jsonEvet(b['is_read']) ? FontWeight.w600 : FontWeight.w800, fontSize: 15, color: Renk.lacivert)),
                    if ('${b['body']}'.isNotEmpty) Text('${b['body']}', style: const TextStyle(color: Renk.gri, fontSize: 13)),
                    const SizedBox(height: 4),
                    Text(neZaman(b['created_at']), style: const TextStyle(color: Renk.gri, fontSize: 12)),
                  ]),
                ),
              ]),
            ),
          ),
      ],
    );
  }
}

/// Üst bölümdeki zil; okunmamış sayısını gösterir.
class BildirimZili extends StatelessWidget {
  const BildirimZili({super.key, required this.sayi, required this.onPressed});
  final int sayi;
  final VoidCallback onPressed;
  @override
  Widget build(BuildContext context) => IconButton(
        onPressed: onPressed,
        tooltip: M.bildirimler,
        style: IconButton.styleFrom(backgroundColor: const Color(0x24FFFFFF), minimumSize: const Size(48, 48)),
        icon: Badge(isLabelVisible: sayi > 0, backgroundColor: Renk.turuncu, textColor: Renk.lacivert, label: Text(sayi > 99 ? '99+' : '$sayi'), child: const Icon(Icons.notifications, color: Colors.white)),
      );
}
