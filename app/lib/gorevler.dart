import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:easy_video_editor/easy_video_editor.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';

import 'api.dart';
import 'form.dart';
import 'maclar.dart';
import 'metinler.dart';
import 'tema.dart';
import 'yonetim.dart';

/// Videoyu kısa süreli bağlantıyla telefonun tarayıcısında açar.
Future<void> videoAc(BuildContext context, Api api, dynamic videoId) async {
  try {
    final r = await api.istek('tasks/video-link', sorgu: {'id': '$videoId'});
    final acildi = await launchUrl(api.videoAdresi('${r['token']}'), mode: LaunchMode.externalApplication);
    if (!acildi && context.mounted) bilgiGoster(context, M.acilamadi);
  } catch (e) {
    if (context.mounted) bilgiGoster(context, e.toString());
  }
}

Future<void> _ornekAc(BuildContext context, String adres) async {
  var oldu = false;
  try {
    oldu = await launchUrl(Uri.parse(adres), mode: LaunchMode.externalApplication);
  } catch (_) {}
  if (!oldu && context.mounted) bilgiGoster(context, M.acilamadi);
}

/// Veli ve sporcu: haftanın evde görevleri ve video gönderme.
class GorevlerSayfasi extends StatefulWidget {
  const GorevlerSayfasi({super.key, required this.api, required this.sporcuId});
  final Api api;
  final String sporcuId;
  @override
  State<GorevlerSayfasi> createState() => _GorevlerSayfasiState();
}

class _GorevlerSayfasiState extends State<GorevlerSayfasi> with Yukleyici {
  /// Gönderilen görev ve 0-1 arası ilerleme; 0 iken video küçültülüyordur.
  String? _giden;
  double _oran = 0;

  @override
  Future<Json> getir() => eskiyeDayan(() => widget.api.istek('tasks', sorgu: {'athlete_id': widget.sporcuId}));

  Future<void> _gonder(Json g) async {
    if (!await onayIste(context, M.videoOnayi(int.tryParse('${veri['days']}') ?? 14), evet: M.videoCek) || !mounted) return;
    final kaynak = await fotoKaynagiSec(context);
    if (kaynak == null || !mounted) return;
    String? kucuk;
    try {
      final dosya = await ImagePicker().pickVideo(source: kaynak, maxDuration: const Duration(seconds: 30));
      if (dosya == null || !mounted) return;
      setState(() {
        _giden = '${g['id']}';
        _oran = 0;
      });
      try {
        kucuk = await VideoEditorBuilder(videoPath: dosya.path).trim(startTimeMs: 0, endTimeMs: 30000).compress(resolution: VideoResolution.p480).export();
      } catch (_) {
        // Telefon küçültemezse, kısa sürede çekilmiş video olduğu gibi gönderilir.
      }
      await _yukle(g, File(kucuk ?? dosya.path));
      if (mounted) bilgiGoster(context, M.videoGitti);
    } catch (e) {
      if (mounted) bilgiGoster(context, e is ApiHatasi ? e.mesaj : M.videoOlmadi);
    } finally {
      if (kucuk != null) {
        try {
          await File(kucuk).delete();
        } catch (_) {
          // Geçici dosyayı telefon kendisi de temizler.
        }
      }
      if (mounted) {
        setState(() => _giden = null);
        await yukle();
      }
    }
  }

  Future<void> _yukle(Json g, File dosya) async {
    final boy = await dosya.length();
    final enCok = (int.tryParse('${veri['max_mb']}') ?? 60) * 1048576;
    if (boy > enCok) throw const ApiHatasi(M.videoBuyuk);
    final parca = int.tryParse('${veri['chunk']}') ?? 1048576;
    final ac = await dosya.open();
    try {
      var yer = 0;
      var hataSayisi = 0;
      while (yer < boy) {
        await ac.setPosition(yer);
        final Uint8List bayt = await ac.read(parca);
        try {
          final r = await widget.api.istek('tasks/upload', method: 'POST', govde: {'task_id': g['id'], 'athlete_id': widget.sporcuId, 'size': boy, 'offset': yer, 'consent': 1, 'data': base64Encode(bayt)});
          yer = int.tryParse('${r['next']}') ?? boy;
          hataSayisi = 0;
        } on ApiHatasi catch (e) {
          // İnternet koparsa aynı parça yeniden gönderilir; sunucu elindekini tekrar yazmaz.
          if (e.durum != 0 || ++hataSayisi > 4) rethrow;
          await Future<void>.delayed(Duration(seconds: 2 * hataSayisi));
        }
        if (mounted) setState(() => _oran = yer / boy);
      }
    } finally {
      await ac.close();
    }
  }

  Widget _kart(Json g) {
    final durum = '${g['status'] ?? ''}';
    final acik = jsonEvet(g['open']);
    final gidiyor = _giden == '${g['id']}';
    final fark = gunFarki(g['due_date']) ?? 0;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Kart(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: Text('${g['title']}', style: const TextStyle(color: Renk.yazi, fontSize: 16.5, height: 1.3, fontWeight: FontWeight.w700))),
            const SizedBox(width: 10),
            Etiket(durum == 'ok' ? (M.puanKazandi('${g['points']}'), Renk.yesilZemin, Renk.yesil) : (M.puanDegeri('${g['points']}'), Renk.turuncuZemin, Renk.koyuTuruncu)),
          ]),
          if ('${g['detail']}'.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text('${g['detail']}', style: const TextStyle(color: Renk.yazi, height: 1.5))),
          const SizedBox(height: 4),
          BilgiSatiri(Icons.event_rounded, fark < 0 ? M.gorevDoldu(gunTarih(g['due_date'])) : M.gorevSonGun(gunTarih(g['due_date']))),
          if (durum == 'sent') const BilgiSatiri(Icons.hourglass_top_rounded, M.hocaBakacak),
          if (durum == 'ok') BilgiSatiri(Icons.check_circle_rounded, '${g['reply']}'.isEmpty ? M.hocaOnayladi : '${M.hoca}: ${g['reply']}', renk: Renk.yesil),
          if (durum == 'redo') BilgiSatiri(Icons.replay_rounded, '${g['reply']}'.isEmpty ? M.yenidenCek : '${M.hoca}: ${g['reply']}', renk: Renk.koyuTuruncu),
          if (gidiyor) ...[
            const SizedBox(height: 12),
            ClipRRect(borderRadius: BorderRadius.circular(6), child: LinearProgressIndicator(value: _oran == 0 ? null : _oran, minHeight: 8, color: Renk.ana, backgroundColor: Renk.griZemin)),
            const SizedBox(height: 6),
            Text(_oran == 0 ? M.videoHazirlaniyor : M.videoGidiyor((_oran * 100).round()), style: const TextStyle(color: Renk.gri, fontSize: 13)),
          ] else if ('${g['link']}'.isNotEmpty || acik || jsonEvet(g['has_video'])) ...[
            const SizedBox(height: 12),
            Wrap(spacing: 8, runSpacing: 8, children: [
              if (acik && !widget.api.onizleme) FilledButton.icon(style: FilledButton.styleFrom(minimumSize: const Size(48, 48)), onPressed: _giden != null ? null : () => _gonder(g), icon: const Icon(Icons.videocam_rounded, size: 20), label: Text(durum.isEmpty ? M.videoGonder : M.videoYenile)),
              if ('${g['link']}'.isNotEmpty) OutlinedButton.icon(style: OutlinedButton.styleFrom(minimumSize: const Size(48, 48)), onPressed: () => _ornekAc(context, '${g['link']}'), icon: const Icon(Icons.play_circle_outline_rounded, size: 20), label: const Text(M.ornekVideo)),
              if (jsonEvet(g['has_video'])) TextButton(onPressed: () => videoAc(context, widget.api, g['video_id']), child: const Text(M.videoyuIzle)),
            ]),
          ],
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final rows = jsonSatirlar(veri['rows']);
    final acik = [for (final r in rows) if (jsonEvet(r['open'])) r];
    final eski = [for (final r in rows) if (!jsonEvet(r['open'])) r];
    return Sayfa(
      api: widget.api,
      baslik: M.evdeGorevler,
      mesgul: mesgul,
      hata: hata,
      yenile: _giden != null ? null : yukle,
      cocuklar: [
        if (veri.isNotEmpty && rows.isEmpty) const BosDurum(simge: Icons.home_work_outlined, metin: M.gorevYok),
        for (final g in acik) _kart(g),
        if (eski.isNotEmpty) const Baslik(M.oncekiGorevler),
        for (final g in eski) _kart(g),
        if (rows.isNotEmpty) Padding(padding: const EdgeInsets.symmetric(horizontal: 6), child: Text(M.videoGizlilik(int.tryParse('${veri['days']}') ?? 14), style: const TextStyle(color: Renk.gri, fontSize: 12.5, height: 1.45))),
      ],
    );
  }
}

/// Hoca ve yönetici: verilen görevler.
class HocaGorevleriSayfasi extends StatefulWidget {
  const HocaGorevleriSayfasi({super.key, required this.api});
  final Api api;
  @override
  State<HocaGorevleriSayfasi> createState() => _HocaGorevleriSayfasiState();
}

class _HocaGorevleriSayfasiState extends State<HocaGorevleriSayfasi> with Yukleyici {
  @override
  Future<Json> getir() => eskiyeDayan(() => widget.api.istek('tasks'));

  Future<void> _form([Json? g]) async {
    try {
      final gruplar = await secenekYukle(widget.api, 'groups');
      if (!mounted) return;
      final tamam = await formAc(
        context,
        baslik: g == null ? M.yeniGorev : M.goreviDuzenle,
        aciklama: M.gorevFormu,
        alanlar: [
          if (g == null) Alan('group_id', M.grup, tur: AlanTuru.secim, secenekler: gruplar, zorunlu: true),
          const Alan('title', M.gorevAdi, zorunlu: true),
          const Alan('detail', M.nasilYapilacak, tur: AlanTuru.uzunMetin),
          const Alan('link', M.ornekBaglanti),
          const Alan('points', M.gorevPuani, tur: AlanTuru.sayi, zorunlu: true),
          const Alan('due_date', M.sonGunu, tur: AlanTuru.tarih, zorunlu: true),
        ],
        ilk: g ?? {'points': '20', 'due_date': tarihYaz(DateTime.now().add(const Duration(days: 7))), if (gruplar.length == 1) 'group_id': gruplar.keys.first},
        kaydet: (d) => widget.api.istek('tasks', method: 'POST', govde: d),
      );
      if (tamam && mounted) await yukle();
    } catch (e) {
      if (mounted) bilgiGoster(context, e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final rows = jsonSatirlar(veri['rows']);
    return Sayfa(
      api: widget.api,
      baslik: M.evdeGorevler,
      mesgul: mesgul,
      hata: hata,
      yenile: yukle,
      dugme: widget.api.onizleme ? null : EkleDugmesi(M.gorevVer, onPressed: _form),
      cocuklar: [
        if (veri.isNotEmpty && rows.isEmpty) const BosDurum(simge: Icons.home_work_outlined, metin: M.gorevVerilmedi),
        for (final g in rows)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Kart(
              onTap: () => git(GorevVideolariSayfasi(api: widget.api, gorev: g, duzenle: () => _form(g))),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(child: Text('${g['title']}', style: const TextStyle(color: Renk.yazi, fontSize: 15.5, height: 1.3, fontWeight: FontWeight.w700))),
                  if ((int.tryParse('${g['waiting']}') ?? 0) > 0) Etiket((M.videoBekliyor('${g['waiting']}'), Renk.turuncuZemin, Renk.koyuTuruncu)),
                ]),
                const SizedBox(height: 3),
                Text('${g['group_name']} · ${M.gorevSonGun(gunTarih(g['due_date']))}', style: const TextStyle(color: Renk.gri, fontSize: 13)),
                const SizedBox(height: 10),
                ClipRRect(borderRadius: BorderRadius.circular(6), child: LinearProgressIndicator(value: (int.tryParse('${g['athletes']}') ?? 0) == 0 ? 0 : ((int.tryParse('${g['done']}') ?? 0) / int.parse('${g['athletes']}')).clamp(0, 1), minHeight: 6, color: Renk.yesil, backgroundColor: Renk.griZemin)),
                const SizedBox(height: 6),
                Text(M.gorevTamam('${g['done']}', '${g['athletes']}'), style: const TextStyle(color: Renk.gri, fontSize: 12.5)),
              ]),
            ),
          ),
      ],
    );
  }
}

/// Bir görevin videoları; hoca izleyip onaylar ya da yeniden ister.
class GorevVideolariSayfasi extends StatefulWidget {
  const GorevVideolariSayfasi({super.key, required this.api, required this.gorev, this.duzenle});
  final Api api;
  final Json gorev;
  final Future<void> Function()? duzenle;
  @override
  State<GorevVideolariSayfasi> createState() => _GorevVideolariSayfasiState();
}

class _GorevVideolariSayfasiState extends State<GorevVideolariSayfasi> with Yukleyici {
  @override
  Future<Json> getir() => eskiyeDayan(() => widget.api.istek('tasks/videos', sorgu: {'task_id': '${widget.gorev['id']}'}));

  Future<void> _karar(Json r, bool onay) async {
    final tamam = await formAc(
      context,
      baslik: '${r['full_name']}',
      aciklama: onay ? M.gorevOnayAciklama : M.yenidenAciklama,
      alanlar: [Alan('reply', M.velisineNot, tur: AlanTuru.uzunMetin, zorunlu: !onay)],
      ilk: {'id': r['id'], 'ok': onay ? 1 : 0},
      kaydet: (d) => widget.api.istek('tasks/review', method: 'POST', govde: d),
    );
    if (tamam && mounted) await yukle();
  }

  Future<void> _sil() async {
    if (!await onayIste(context, M.gorevSilSoru, evet: M.sil)) return;
    try {
      await widget.api.istek('tasks/delete', method: 'POST', govde: {'id': widget.gorev['id']});
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) bilgiGoster(context, e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = veri.isEmpty ? widget.gorev : jsonHarita(veri['task']);
    final rows = jsonSatirlar(veri['rows']);
    return Sayfa(
      api: widget.api,
      baslik: '${t['title'] ?? M.evdeGorevler}',
      mesgul: mesgul,
      hata: hata,
      yenile: yukle,
      dugme: widget.api.onizleme
          ? null
          : PopupMenuButton<String>(
              icon: Icon(Icons.more_vert_rounded, color: Renk.ana),
              onSelected: (s) async {
                if (s == 'sil') return _sil();
                await widget.duzenle?.call();
                if (mounted) await yukle();
              },
              itemBuilder: (_) => [if (widget.duzenle != null) const PopupMenuItem(value: 'duzenle', child: Text(M.goreviDuzenle)), const PopupMenuItem(value: 'sil', child: Text(M.sil))],
            ),
      cocuklar: [
        for (final r in rows)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Kart(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  Avatar(api: widget.api, id: r['athlete_id'], ad: '${r['full_name']}', surum: r['photo_v'], boyut: 42),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${r['full_name']}', style: const TextStyle(color: Renk.yazi, fontSize: 15, fontWeight: FontWeight.w600)),
                      Text(M.videoDurumu['${r['status'] ?? ''}'] ?? '', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: r['status'] == 'ok' ? Renk.yesil : (r['status'] == 'sent' ? Renk.koyuTuruncu : Renk.gri))),
                    ]),
                  ),
                  if (jsonEvet(r['has_video'])) IconButton.filledTonal(style: IconButton.styleFrom(backgroundColor: Renk.soluk, foregroundColor: Renk.ana, minimumSize: const Size(48, 48)), tooltip: M.videoyuIzle, onPressed: () => videoAc(context, widget.api, r['id']), icon: const Icon(Icons.play_arrow_rounded)),
                ]),
                if (r['status'] == 'sent' && !widget.api.onizleme) ...[
                  const SizedBox(height: 11),
                  Row(children: [
                    Expanded(child: OutlinedButton(style: OutlinedButton.styleFrom(minimumSize: const Size(48, 46)), onPressed: () => _karar(r, false), child: const FittedBox(child: Text(M.yenidenIste)))),
                    const SizedBox(width: 10),
                    Expanded(child: FilledButton(style: FilledButton.styleFrom(minimumSize: const Size(48, 46)), onPressed: () => _karar(r, true), child: const Text(M.onayla))),
                  ]),
                ],
              ]),
            ),
          ),
      ],
    );
  }
}
