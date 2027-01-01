import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

import 'api.dart';
import 'form.dart';
import 'maclar.dart';
import 'metinler.dart';
import 'paylas.dart';
import 'tema.dart';
import 'yonetim.dart';

/// Tesise asılacak A4 deneme idmanı afişi.
Future<Uint8List> denemeAfisi(Api api, String adres, String telefon) async {
  Future<pw.Font> yazi(String a) async => pw.Font.ttf(await rootBundle.load('assets/fonts/PJS-$a.ttf'));
  final belge = pw.Document(theme: pw.ThemeData.withFont(base: await yazi('500'), bold: await yazi('800')));
  final renk = PdfColor.fromInt(Renk.ana.toARGB32());
  final t = uluslararasiNo(telefon);
  final no = t.length == 12 ? '0${t.substring(2, 5)} ${t.substring(5, 8)} ${t.substring(8, 10)} ${t.substring(10)}' : telefon;
  belge.addPage(pw.Page(
    pageFormat: PdfPageFormat.a4,
    margin: pw.EdgeInsets.zero,
    build: (_) => pw.Container(
      color: renk,
      padding: const pw.EdgeInsets.all(46),
      child: pw.Column(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [
        pw.Column(children: [
          pw.Text('${api.kulup['name'] ?? ''}', textAlign: pw.TextAlign.center, style: pw.TextStyle(color: PdfColors.white, fontSize: 25, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 24),
          pw.Text(M.afisBaslik, textAlign: pw.TextAlign.center, style: pw.TextStyle(color: PdfColors.white, fontSize: 54, lineSpacing: 2, fontWeight: pw.FontWeight.bold)),
        ]),
        pw.Center(
          child: pw.Container(
            padding: const pw.EdgeInsets.all(26),
            decoration: pw.BoxDecoration(color: PdfColors.white, borderRadius: pw.BorderRadius.circular(28)),
            child: pw.BarcodeWidget(barcode: pw.Barcode.qrCode(), data: adres, width: 260, height: 260, drawText: false),
          ),
        ),
        pw.Column(children: [
          pw.Text(M.afisAlt, textAlign: pw.TextAlign.center, style: const pw.TextStyle(color: PdfColors.white, fontSize: 19, lineSpacing: 4)),
          pw.SizedBox(height: 18),
          pw.Text('WhatsApp: $no', textAlign: pw.TextAlign.center, style: pw.TextStyle(color: PdfColors.white, fontSize: 23, fontWeight: pw.FontWeight.bold)),
        ]),
      ]),
    ),
  ));
  return belge.save();
}

/// Kulübün deneme başvuruları. Hoca yalnız kendi gruplarına gelecek çocukları görür.
class DenemelerSayfasi extends StatefulWidget {
  const DenemelerSayfasi({super.key, required this.api, required this.yonetici});
  final Api api;
  final bool yonetici;
  @override
  State<DenemelerSayfasi> createState() => _DenemelerSayfasiState();
}

class _DenemelerSayfasiState extends State<DenemelerSayfasi> with Yukleyici {
  String _durum = '';
  bool _is = false;

  @override
  Future<Json> getir() async {
    try {
      return await widget.api.istek('trials');
    } on ApiHatasi catch (e) {
      if (e.durum == 404) throw M.sunucuEski;
      rethrow;
    }
  }

  Json get _ayar => jsonHarita(veri['settings']);
  String get _kulup => '${widget.api.kulup['name'] ?? ''}';

  Future<void> _yap(Future<void> Function() f) async {
    setState(() => _is = true);
    try {
      await f();
      if (mounted) await yukle();
    } catch (e) {
      if (mounted) bilgiGoster(context, e is ApiHatasi ? e.mesaj : M.acilamadi);
    } finally {
      if (mounted) setState(() => _is = false);
    }
  }

  Future<void> _durumYaz(Json d, String durum) => _yap(() => widget.api.istek('trials', method: 'POST', govde: {'id': d['id'], 'status': durum}));

  Future<void> _ayarla() async {
    final tamam = await formAc(
      context,
      baslik: M.denemeIdmani,
      alanlar: [
        const Alan('open', M.denemeAcAlan, tur: AlanTuru.anahtar),
        const Alan('contact_phone', M.whatsappNo, zorunlu: true),
        Alan('city', M.il, tur: AlanTuru.secim, secenekler: {for (final x in (veri['cities'] as List? ?? const [])) '$x': '$x'}),
        const Alan('note', M.denemeNotu, tur: AlanTuru.uzunMetin),
      ],
      ilk: {..._ayar, 'open': jsonEvet(_ayar['open']) || '${_ayar['contact_phone']}'.isEmpty},
      kaydet: (d) => widget.api.istek('trials/settings', method: 'POST', govde: d),
    );
    if (tamam && mounted) await yukle();
  }

  Future<void> _gunVer(Json d) async {
    final api = widget.api;
    try {
      final gruplar = await secenekYukle(api, 'groups', butunBranslar: true);
      if (!mounted) return;
      Json r = {};
      final tamam = await formAc(
        context,
        baslik: '${d['child_name']}',
        alanlar: [
          Alan('group_id', M.grup, tur: AlanTuru.secim, secenekler: gruplar, zorunlu: true),
          const Alan('trial_date', M.tarih, tur: AlanTuru.tarih, zorunlu: true),
          const Alan('start_time', M.saat, tur: AlanTuru.saat, zorunlu: true),
        ],
        ilk: {'id': d['id'], 'group_id': d['group_id'], 'trial_date': d['trial_date'], 'start_time': d['start_time']},
        kaydet: (x) async => r = jsonHarita((await api.istek('trials', method: 'POST', govde: {...x, 'status': 'planned'}))['row']),
      );
      if (!tamam || !mounted) return;
      await yukle();
      if (mounted) await _yaz(r);
    } catch (e) {
      if (mounted) bilgiGoster(context, e.toString());
    }
  }

  /// Duruma uygun hazır mesajla veliye yazar.
  Future<void> _yaz(Json d) {
    final cocuk = '${d['child_name']}';
    return whatsappAc(
      context,
      '${d['phone']}',
      metin: switch ('${d['status']}') {
        'planned' => M.randevuMetni(_kulup, cocuk, '${d['when']}', '${d['venue_name'] ?? ''}', '${_ayar['note'] ?? ''}'),
        'came' => M.denemeSonrasi(_kulup, cocuk),
        'missed' => M.denemeKacti(_kulup, cocuk),
        _ => null,
      },
    );
  }

  Future<void> _kadroyaAl(Json d) async {
    try {
      final tamam = await sporcuFormu(context, widget.api, {
        'trial_id': d['id'],
        'full_name': d['child_name'],
        'birth_date': '${d['birth_year']}-01-01',
        'group_id': d['group_id'],
        'guardian_name': d['parent_name'],
        'guardian_phone': d['phone'],
        'is_active': true,
      });
      if (tamam && mounted) await yukle();
    } catch (e) {
      if (mounted) bilgiGoster(context, e.toString());
    }
  }

  Widget _tanitim() {
    final api = widget.api;
    final acik = jsonEvet(_ayar['open']);
    final adres = api.denemeAdresi('${veri['code']}');
    final cam = OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: Color(0x66FFFFFF)), minimumSize: const Size(48, 46), padding: const EdgeInsets.symmetric(horizontal: 10));
    return RenkliKart(
      brans: '${api.brans['key'] ?? ''}',
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(acik ? M.denemeAcik : M.denemeKapali, style: const TextStyle(color: Colors.white, fontSize: 19, letterSpacing: -0.4, fontWeight: FontWeight.w700)),
        const SizedBox(height: 5),
        Text(acik ? M.denemeAcikAlt : M.denemeKapaliAlt, style: const TextStyle(color: Renk.panelYazi, fontSize: 13, height: 1.45)),
        const SizedBox(height: 16),
        if (!acik)
          FilledButton(style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: Renk.ana), onPressed: _ayarla, child: const Text(M.ac_))
        else
          Row(children: [
            if (adres.isNotEmpty) ...[
              Expanded(child: OutlinedButton(style: cam, onPressed: _is ? null : () => _yap(() => SharePlus.instance.share(ShareParams(text: M.denemeDavet(_kulup, adres)))), child: const FittedBox(child: Text(M.baglantiPaylas)))),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton(
                  style: cam,
                  onPressed: _is
                      ? null
                      : () => _yap(() async {
                            final pdf = await denemeAfisi(api, adres, '${_ayar['contact_phone']}');
                            await SharePlus.instance.share(ShareParams(files: [XFile.fromData(pdf, mimeType: 'application/pdf')], fileNameOverrides: ['deneme-idmani-afisi.pdf']));
                          }),
                  child: const FittedBox(child: Text(M.afis)),
                ),
              ),
              const SizedBox(width: 8),
            ],
            Expanded(child: OutlinedButton(style: cam, onPressed: _ayarla, child: const FittedBox(child: Text(M.ayarlar)))),
          ]),
      ]),
    );
  }

  Widget _kart(Json d) {
    final durum = '${d['status']}';
    final y = widget.yonetici;
    final gunu = (gunFarki(d['trial_date']) ?? 1) <= 0;
    final (zemin, yazi) = switch (durum) { 'new' => (Renk.soluk, Renk.ana), 'planned' => (Renk.turuncuZemin, Renk.koyuTuruncu), 'came' || 'joined' => (Renk.yesilZemin, Renk.yesil), 'missed' => (Renk.kirmiziZemin, Renk.kirmizi), _ => (Renk.griZemin, Renk.gri) };
    Widget dolu(String ad, VoidCallback f) => FilledButton(style: FilledButton.styleFrom(minimumSize: const Size(48, 44), padding: const EdgeInsets.symmetric(horizontal: 16)), onPressed: _is ? null : f, child: Text(ad));
    Widget bos(String ad, VoidCallback f) => OutlinedButton(style: OutlinedButton.styleFrom(minimumSize: const Size(48, 44), padding: const EdgeInsets.symmetric(horizontal: 14)), onPressed: _is ? null : f, child: Text(ad));
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Kart(
        padding: EdgeInsets.fromLTRB(16, 14, y ? 4 : 16, 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${d['child_name']}', style: const TextStyle(color: Renk.yazi, fontSize: 16, letterSpacing: -0.2, fontWeight: FontWeight.w700)),
                Text(['${d['birth_year']}', if (d['group_name'] != null) '${d['group_name']}', if ('${d['parent_name']}'.isNotEmpty) '${d['parent_name']}'].join(' · '), style: const TextStyle(color: Renk.gri, fontSize: 12.5, height: 1.45)),
              ]),
            ),
            const SizedBox(width: 8),
            Etiket((M.denemeDurum[durum] ?? durum, zemin, yazi)),
            if (y)
              PopupMenuButton<String>(
                icon: const Icon(Icons.more_vert_rounded, color: Renk.gri, size: 21),
                onSelected: (s) async {
                  if (s == 'gun') return _gunVer(d);
                  if (s != 'sil') return _durumYaz(d, s);
                  if (await onayIste(context, M.basvuruSil, evet: M.sil)) await _yap(() => widget.api.istek('trials/delete', method: 'POST', govde: {'id': d['id']}));
                },
                itemBuilder: (_) => [
                  if (durum == 'planned' || durum == 'came') const PopupMenuItem(value: 'gun', child: Text(M.gunuDegistir)),
                  if (durum == 'closed') const PopupMenuItem(value: 'new', child: Text(M.basvuruAc)) else if (durum != 'joined') const PopupMenuItem(value: 'closed', child: Text(M.basvuruKapat)),
                  const PopupMenuItem(value: 'sil', child: Text(M.sil)),
                ],
              ),
          ]),
          if ('${d['when']}'.isNotEmpty) BilgiSatiri(Icons.event_rounded, '${d['when']}${d['venue_name'] == null ? '' : ' · ${d['venue_name']}'}'),
          if ('${d['inviter'] ?? ''}'.isNotEmpty) BilgiSatiri(Icons.card_giftcard_rounded, M.davetEden('${d['inviter']}')),
          if ('${d['note']}'.isNotEmpty) BilgiSatiri(Icons.notes_rounded, '${d['note']}'),
          if (durum != 'joined' && durum != 'closed' && (y || gunu)) ...[
            const SizedBox(height: 12),
            Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
              if (y && (durum == 'new' || durum == 'missed')) dolu(M.gunVer, () => _gunVer(d)),
              if (durum == 'planned' && gunu) ...[dolu(M.geldi, () => _durumYaz(d, 'came')), bos(M.gelmediKisa, () => _durumYaz(d, 'missed'))],
              if (y && durum == 'came') dolu(M.kadroyaAl, () => _kadroyaAl(d)),
              if (y) IconButton.filled(style: IconButton.styleFrom(backgroundColor: const Color(0xFF128C4B), minimumSize: const Size(48, 44)), onPressed: () => _yaz(d), icon: const Icon(Icons.chat_rounded, size: 20), tooltip: M.whatsapp),
              if (y) IconButton.filledTonal(style: IconButton.styleFrom(backgroundColor: Renk.soluk, foregroundColor: Renk.ana, minimumSize: const Size(48, 44)), onPressed: () => telefonAc(context, '${d['phone']}'), icon: const Icon(Icons.phone_rounded, size: 20), tooltip: M.telefon),
            ]),
          ],
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hepsi = jsonSatirlar(veri['rows']);
    final sayi = jsonHarita(veri['counts']);
    final liste = [for (final d in hepsi) if (_durum.isEmpty || d['status'] == _durum) d];
    String n(String k) => '${sayi[k] ?? 0}';
    return Sayfa(
      api: widget.api,
      baslik: M.denemeler,
      mesgul: mesgul || _is,
      hata: hata,
      yenile: yukle,
      cocuklar: [
        if (widget.yonetici && veri.isNotEmpty) ...[
          _tanitim(),
          const SizedBox(height: 14),
          if ((int.tryParse(n('total')) ?? 0) > 0) ...[
            SayiSeridi([
              for (final k in const ['new', 'planned', 'came', 'joined']) SayiKutusu(sayi: n(k), etiket: M.denemeDurum[k]!, renk: k == 'joined' ? Renk.yesil : null, onTap: () => setState(() => _durum = _durum == k ? '' : k)),
            ]),
            const SizedBox(height: 14),
            Secenekler(secenekler: {'': M.hepsi, for (final k in M.denemeDurum.entries) if (n(k.key) != '0') k.key: k.value}, secili: _durum, koyuZemin: false, sec: (d) => setState(() => _durum = d)),
            const SizedBox(height: 14),
          ],
        ],
        if (!mesgul && hata == null && liste.isEmpty) const BosDurum(simge: Icons.emoji_people_rounded, metin: M.denemeYok),
        for (final d in liste) _kart(d),
      ],
    );
  }
}
