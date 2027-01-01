import 'package:flutter/material.dart';

import 'aidat.dart';
import 'api.dart';
import 'denemeler.dart';
import 'gelisim.dart';
import 'gorevler.dart';
import 'gunluk.dart';
import 'haberler.dart';
import 'kazanc.dart';
import 'maclar.dart';
import 'metinler.dart';
import 'kodlar.dart';
import 'pasif.dart';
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
    'news': (Icons.newspaper_rounded, Color(0xFF7A3FA0)),
    'match': (Icons.emoji_events_rounded, Color(0xFFC77700)),
    'payment': (Icons.check_circle_rounded, Renk.yesil),
    'dues': (Icons.payments_rounded, Renk.mavi),
    'remind': (Icons.notification_important_rounded, Renk.kirmizi),
    'attendance': (Icons.fact_check_rounded, Renk.kirmizi),
    'training': (Icons.event_busy_rounded, Renk.kirmizi),
    'reply': (Icons.event_busy_rounded, Color(0xFFC77700)),
    'correction': (Icons.rule_rounded, Renk.mavi),
    'trial': (Icons.emoji_people_rounded, Renk.yesil),
    'invite': (Icons.card_giftcard_rounded, Color(0xFFC77700)),
    'card': (Icons.style_rounded, Color(0xFFC77700)),
    'letter': (Icons.mail_rounded, Renk.mavi),
    'task': (Icons.home_work_rounded, Renk.yesil),
    'taskvideo': (Icons.videocam_rounded, Renk.mavi),
    'arrival': (Icons.where_to_vote_rounded, Renk.yesil),
    'carpool': (Icons.directions_car_rounded, Renk.mavi),
    'exam': (Icons.school_rounded, Color(0xFF7A3FA0)),
    'member': (Icons.how_to_reg_rounded, Renk.yesil),
    'passive': (Icons.person_off_rounded, Renk.kirmizi),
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
      'member' when widget.rol == 'admin' => SporcuKodlariSayfasi(api: widget.api, sporcuId: '${b['ref_id']}'),
      'trial' when widget.rol == 'admin' || widget.rol == 'coach' => DenemelerSayfasi(api: widget.api, yonetici: widget.rol == 'admin'),
      'invite' when widget.rol == 'parent' => DavetSayfasi(api: widget.api),
      'card' => GelisimSayfasi(api: widget.api, sporcuId: '${b['ref_id']}'),
      'letter' => MektupSayfasi(api: widget.api, sporcuId: '${b['ref_id']}'),
      'taskvideo' => HocaGorevleriSayfasi(api: widget.api),
      'carpool' when widget.rol == 'parent' => YolGrubuSayfasi(api: widget.api),
      'exam' => widget.rol == 'parent' || widget.rol == 'athlete' ? SinavlarSayfasi(api: widget.api, sporcuId: '${b['ref_id']}') : SinavOnaySayfasi(api: widget.api),
      'passive' when widget.rol == 'admin' => PasifSayfasi(api: widget.api),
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
              icon: Icon(Icons.done_all_rounded, color: Renk.ana),
              tooltip: M.hepsiOkundu,
            ),
      cocuklar: [
        if (!mesgul && hata == null && satirlar.isEmpty) const BosDurum(simge: Icons.notifications_none_rounded, metin: M.bildirimYok),
        for (final b in satirlar)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Kart(
              renk: jsonEvet(b['is_read']) ? Colors.white : Renk.soluk,
              onTap: () => _ac(b),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Builder(builder: (_) {
                  final (simge, renk) = _simgeler['${b['kind']}'] ?? (Icons.notifications_rounded, Renk.ana);
                  return SimgeRozeti(simge, renk: renk);
                }),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${b['title']}', style: TextStyle(fontWeight: jsonEvet(b['is_read']) ? FontWeight.w500 : FontWeight.w600, fontSize: 14.5, color: Renk.yazi)),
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
        style: IconButton.styleFrom(minimumSize: const Size(46, 46), backgroundColor: Colors.white, shadowColor: const Color(0x33101828), elevation: 2),
        icon: Badge(isLabelVisible: sayi > 0, backgroundColor: Renk.kirmizi, textColor: Colors.white, label: Text(sayi > 99 ? '99+' : '$sayi'), child: const Icon(Icons.notifications_none_rounded, size: 23, color: Renk.yazi)),
      );
}
