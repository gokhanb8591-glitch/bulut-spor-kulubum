import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import 'api.dart';
import 'form.dart';
import 'grafik.dart';
import 'maclar.dart';
import 'metinler.dart';
import 'paylas.dart';
import 'tema.dart';

const _waYesil = Color(0xFF128C4B);

Future<Json> _eskiyeDayan(Future<Json> Function() f) async {
  try {
    return await f();
  } on ApiHatasi catch (e) {
    if (e.durum == 404) throw M.sunucuEski;
    rethrow;
  }
}

/// "Bu ay uygulama size ne getirdi": yönetim sayfasının başındaki kart ve kazanç sayfasının üstü.
class KazancOzeti extends StatelessWidget {
  const KazancOzeti({super.key, required this.api, required this.ay, this.baslik = M.buAyUygulama});
  final Api api;
  final Json ay;
  final String baslik;

  @override
  Widget build(BuildContext context) {
    final sporcu = int.tryParse('${ay['athletes']}') ?? 0;
    final para = num.tryParse('${ay['total']}') ?? 0;
    Widget kutu(String deger, String ad) => Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(deger, style: const TextStyle(color: Colors.white, fontSize: 29, letterSpacing: -1, height: 1.15, fontWeight: FontWeight.w700))),
            Text(ad, style: const TextStyle(color: Renk.panelYazi, fontSize: 12.5, height: 1.35)),
          ]),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(baslik, style: const TextStyle(color: Renk.panelYazi, fontSize: 13.5, fontWeight: FontWeight.w600)),
      const SizedBox(height: 12),
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [kutu('$sporcu', M.yeniSporcu), const SizedBox(width: 14), kutu(api.para(para), M.tahsilat)]),
    ]);
  }
}

class KazancSayfasi extends StatefulWidget {
  const KazancSayfasi({super.key, required this.api, required this.denemeAc});
  final Api api;

  /// Deneme idmanları sayfasını açar.
  final Future<void> Function() denemeAc;
  @override
  State<KazancSayfasi> createState() => _KazancSayfasiState();
}

class _KazancSayfasiState extends State<KazancSayfasi> with Yukleyici {
  String _ay = '${DateTime.now().year}-${'${DateTime.now().month}'.padLeft(2, '0')}';

  @override
  Future<Json> getir() => _eskiyeDayan(() => widget.api.istek('earnings', sorgu: {'period': _ay}));

  Widget _satir(IconData simge, Color renk, String ad, String alt, String deger) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(children: [
          SimgeRozeti(simge, boyut: 38, renk: renk),
          const SizedBox(width: 13),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(ad, style: const TextStyle(color: Renk.yazi, fontSize: 14, height: 1.3, fontWeight: FontWeight.w600)),
              Text(alt, style: const TextStyle(color: Renk.gri, fontSize: 12.5, height: 1.35)),
            ]),
          ),
          const SizedBox(width: 10),
          Text(deger, style: const TextStyle(color: Renk.yazi, fontSize: 16, fontWeight: FontWeight.w700)),
        ]),
      );

  Widget _kur(IconData simge, String ad, String alt, Future<void> Function() ac) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Kart(
          renk: Renk.turuncuZemin,
          onTap: () async {
            await ac();
            if (mounted) await yukle();
          },
          child: Row(children: [
            Icon(simge, color: Renk.koyuTuruncu),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(ad, style: const TextStyle(color: Renk.yazi, fontWeight: FontWeight.w700)),
                Text(alt, style: const TextStyle(color: Renk.yazi, fontSize: 12.5, height: 1.4)),
              ]),
            ),
            const Icon(Icons.chevron_right_rounded, color: Renk.koyuTuruncu),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final api = widget.api;
    final m = jsonHarita(veri['month']);
    final kur = jsonHarita(veri['setup']);
    Future<void> ac(Widget s) => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => s));
    return Sayfa(
      api: api,
      baslik: M.kazancPaneli,
      mesgul: mesgul,
      hata: hata,
      yenile: yukle,
      ustEk: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        AySecici(
          ay: _ay,
          sec: (a) {
            setState(() => _ay = a);
            yukle();
          },
        ),
        const SizedBox(height: 14),
        KazancOzeti(api: api, ay: m, baslik: M.uygulamaylaGelen),
      ]),
      cocuklar: [
        if (veri.isNotEmpty) ...[
          if (!jsonEvet(kur['trial'])) _kur(Icons.emoji_people_rounded, M.denemeKapali, M.kazancDenemeAc, widget.denemeAc),
          if (!jsonEvet(kur['remind'])) _kur(Icons.notifications_active_outlined, M.takipKapali, M.kazancTakipAc, () => ac(AidatTakipSayfasi(api: api))),
          if (!jsonEvet(kur['invite'])) _kur(Icons.card_giftcard_rounded, M.davetKapali, M.kazancDavetAc, () => ac(DavetlerSayfasi(api: api))),
          ListeKarti(girinti: 65, satirlar: [
            _satir(Icons.emoji_people_rounded, Renk.yesil, M.denemedenGelen, M.basvuruSayisi(int.tryParse('${veri['applied']}') ?? 0), '${m['athletes']}'),
            _satir(Icons.card_giftcard_rounded, Renk.koyuTuruncu, M.davetleGelen, M.davetleGelenAlt, '${m['invited']}'),
            _satir(Icons.payments_rounded, Renk.ana, M.hatirlatmaylaGelen, M.hatirlatmaylaGelenAlt(int.tryParse('${m['late_count']}') ?? 0), api.para(m['late'])),
            _satir(Icons.person_add_alt_1_rounded, Renk.ana, M.yenilerinAidati, M.yenilerinAidatiAlt, api.para(m['new_paid'])),
            _satir(Icons.replay_rounded, Renk.yesil, M.geriDonen, M.geriDonenAlt, '${veri['won_back']}'),
          ]),
          const Baslik(M.sonAltiAy),
          Kart(
            child: SutunGrafik(
              renkler: [Renk.ana],
              sutunlar: [
                for (final t in jsonSatirlar(veri['trend']))
                  Sutun(M.aylarKisa[int.parse('${t['period']}'.split('-')[1]) - 1], [(t['total'] as num).toDouble()], '${api.para(t['total'])}, ${t['athletes']} ${M.yeniSporcu}'),
              ],
            ),
          ),
          const SizedBox(height: 12),
          const Padding(padding: EdgeInsets.symmetric(horizontal: 4), child: Text(M.kazancAciklama, style: TextStyle(color: Renk.gri, fontSize: 12.5, height: 1.45))),
        ],
      ],
    );
  }
}

/// Geciken aidatların takibi: uygulama bildirimi kendiliğinden gider, WhatsApp mesajları sıraya dizilir.
class AidatTakipSayfasi extends StatefulWidget {
  const AidatTakipSayfasi({super.key, required this.api});
  final Api api;
  @override
  State<AidatTakipSayfasi> createState() => _AidatTakipSayfasiState();
}

class _AidatTakipSayfasiState extends State<AidatTakipSayfasi> with Yukleyici {
  bool _is = false;

  @override
  Future<Json> getir() => _eskiyeDayan(() => widget.api.istek('reminders'));

  Future<void> _ayar(bool v) async {
    setState(() => _is = true);
    try {
      await widget.api.istek('reminders/settings', method: 'POST', govde: {'auto': v});
      if (mounted) await yukle();
    } catch (e) {
      if (mounted) bilgiGoster(context, e.toString());
    } finally {
      if (mounted) setState(() => _is = false);
    }
  }

  Future<void> _yaz(Json r) async {
    await whatsappAc(context, '${r['phone']}', metin: '${r['text']}');
    try {
      await widget.api.istek('reminders/sent', method: 'POST', govde: {'athlete_id': r['id']});
      if (mounted) await yukle();
    } catch (e) {
      if (mounted) bilgiGoster(context, e.toString());
    }
  }

  Widget _kart(Json r) {
    final gun = int.tryParse('${r['days']}') ?? 0;
    final sirada = jsonEvet(r['waiting']);
    final tel = '${r['phone']}'.isNotEmpty;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Kart(
        padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
        child: Row(children: [
          Avatar(api: widget.api, id: r['id'], ad: '${r['full_name']}', surum: r['photo_v'], boyut: 44),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${r['full_name']}', style: const TextStyle(color: Renk.yazi, fontSize: 15, fontWeight: FontWeight.w700)),
              Text('${widget.api.para(r['debt'])} · ${gun <= 0 ? M.sonGunYakin : M.gunGecti(gun)}', style: TextStyle(color: gun > 0 ? Renk.kirmizi : Renk.gri, fontSize: 13, height: 1.4, fontWeight: FontWeight.w600)),
              Text(!tel ? M.telefonYok : (r['whatsapp_at'] == null ? '${r['group_name']}' : M.yazildi(gunTarih('${r['whatsapp_at']}'.split(' ').first))), style: const TextStyle(color: Renk.gri, fontSize: 12.5, height: 1.4)),
            ]),
          ),
          const SizedBox(width: 8),
          if (tel) IconButton.filled(style: IconButton.styleFrom(backgroundColor: sirada ? _waYesil : Renk.griZemin, foregroundColor: sirada ? Colors.white : Renk.gri, minimumSize: const Size(48, 48)), tooltip: M.whatsapp, onPressed: () => _yaz(r), icon: const Icon(Icons.chat_rounded, size: 21)),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final api = widget.api;
    final rows = jsonSatirlar(veri['rows']);
    final sirada = rows.where((r) => jsonEvet(r['waiting'])).toList();
    final diger = rows.where((r) => !jsonEvet(r['waiting'])).toList();
    final ay = jsonHarita(veri['month']);
    return Sayfa(
      api: api,
      baslik: M.aidatTakibi,
      mesgul: mesgul || _is,
      hata: hata,
      yenile: yukle,
      cocuklar: [
        if (veri.isNotEmpty) ...[
          Kart(
            padding: const EdgeInsets.fromLTRB(16, 6, 10, 14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text(M.kendiligindenHatirlat), value: jsonEvet(veri['auto']), onChanged: _is ? null : _ayar),
              const Text(M.kendiligindenAlt, style: TextStyle(color: Renk.gri, fontSize: 13, height: 1.45)),
            ]),
          ),
          const SizedBox(height: 14),
          SayiSeridi([
            SayiKutusu(sayi: '${ay['sent'] ?? 0}', etiket: M.hatirlatmaSayisi),
            SayiKutusu(sayi: api.para(ay['amount']), etiket: M.hatirlatmaSonrasi, renk: Renk.yesil),
          ]),
          if (rows.isEmpty) const Padding(padding: EdgeInsets.only(top: 20), child: BosDurum(simge: Icons.check_circle_outline_rounded, metin: M.gecikenKalmadi)),
          if (sirada.isNotEmpty) ...[
            Baslik(M.bugunYazilacak(sirada.length)),
            const Padding(padding: EdgeInsets.fromLTRB(4, 0, 4, 12), child: Text(M.bugunYazilacakAlt, style: TextStyle(color: Renk.gri, fontSize: 13, height: 1.45))),
            for (final r in sirada) _kart(r),
          ],
          if (diger.isNotEmpty) const Baslik(M.takiptekiler),
          for (final r in diger) _kart(r),
        ],
      ],
    );
  }
}

/// Yönetici: davet ayarı, gelen davetler ve ödüller.
class DavetlerSayfasi extends StatefulWidget {
  const DavetlerSayfasi({super.key, required this.api});
  final Api api;
  @override
  State<DavetlerSayfasi> createState() => _DavetlerSayfasiState();
}

class _DavetlerSayfasiState extends State<DavetlerSayfasi> with Yukleyici {
  @override
  Future<Json> getir() => _eskiyeDayan(() => widget.api.istek('invites'));
  Json get _ayar => jsonHarita(veri['settings']);

  Future<void> _ayarla() async {
    final tamam = await formAc(
      context,
      baslik: M.veliDaveti,
      alanlar: const [Alan('open', M.davetAcik, tur: AlanTuru.anahtar), Alan('text', M.odulMetni), Alan('amount', M.odulTutari)],
      ilk: {..._ayar, 'open': true, 'amount': (num.tryParse('${_ayar['amount']}') ?? 0) == 0 ? '' : '${_ayar['amount']}'},
      kaydet: (d) => widget.api.istek('invites/settings', method: 'POST', govde: d),
    );
    if (tamam && mounted) await yukle();
  }

  Future<void> _odul(Json r, bool indirim) async {
    if (!await onayIste(context, indirim ? M.odulIndirSoru(widget.api.para(_ayar['amount']), '${r['inviter']}') : M.odulVerildiSoru('${r['inviter']}'), evet: M.odulVer) || !mounted) return;
    try {
      await widget.api.istek('invites/reward', method: 'POST', govde: {'id': r['id'], 'discount': indirim ? 1 : 0});
      if (mounted) await yukle();
    } catch (e) {
      if (mounted) bilgiGoster(context, e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final rows = jsonSatirlar(veri['rows']);
    final acik = jsonEvet(_ayar['open']);
    final indirim = (num.tryParse('${_ayar['amount']}') ?? 0) > 0;
    return Sayfa(
      api: widget.api,
      baslik: M.veliDaveti,
      mesgul: mesgul,
      hata: hata,
      yenile: yukle,
      ustEk: veri.isEmpty
          ? null
          : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(acik ? M.davetAcik_ : M.davetKapali, style: const TextStyle(color: Colors.white, fontSize: 19, letterSpacing: -0.4, fontWeight: FontWeight.w700)),
              const SizedBox(height: 5),
              Text(acik && '${_ayar['text']}'.isNotEmpty ? M.odul('${_ayar['text']}') : M.davetAciklama, style: const TextStyle(color: Renk.panelYazi, fontSize: 13, height: 1.45)),
              const SizedBox(height: 14),
              FilledButton(style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: Renk.ana), onPressed: _ayarla, child: Text(acik ? M.ayarlar : M.davetAc)),
            ]),
      cocuklar: [
        if (veri.isNotEmpty && rows.isEmpty) const BosDurum(simge: Icons.card_giftcard_rounded, metin: M.davetYok),
        for (final r in rows)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Kart(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: Text('${r['child_name']}', style: const TextStyle(color: Renk.yazi, fontSize: 15.5, fontWeight: FontWeight.w700))),
                  Etiket(r['status'] == 'joined' ? (M.denemeDurum['joined']!, Renk.yesilZemin, Renk.yesil) : (M.denemeDurum['${r['status']}'] ?? '', Renk.soluk, Renk.ana)),
                ]),
                const SizedBox(height: 4),
                BilgiSatiri(Icons.card_giftcard_rounded, M.davetEden('${r['inviter']}')),
                if (r['rewarded_at'] != null) BilgiSatiri(Icons.check_circle_rounded, '${r['reward_note']}', renk: Renk.yesil),
                if (r['status'] == 'joined' && r['rewarded_at'] == null) ...[
                  const SizedBox(height: 10),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    if (indirim) FilledButton(onPressed: () => _odul(r, true), child: Text(M.aidattanDus(widget.api.para(_ayar['amount'])))),
                    OutlinedButton(style: OutlinedButton.styleFrom(minimumSize: const Size(48, 48)), onPressed: () => _odul(r, false), child: const Text(M.eldenVerildi)),
                  ]),
                ],
              ]),
            ),
          ),
      ],
    );
  }
}

/// Veli: kendi davet bağlantısı. Davet ettiği çocukların adı gösterilmez, yalnız sayısı yazar.
class DavetSayfasi extends StatefulWidget {
  const DavetSayfasi({super.key, required this.api});
  final Api api;
  @override
  State<DavetSayfasi> createState() => _DavetSayfasiState();
}

class _DavetSayfasiState extends State<DavetSayfasi> with Yukleyici {
  @override
  Future<Json> getir() => _eskiyeDayan(() => widget.api.istek('invite'));

  Future<void> _paylas() async {
    final adres = '${widget.api.denemeAdresi('${veri['code']}')}&d=${veri['token']}';
    try {
      await SharePlus.instance.share(ShareParams(text: M.davetMesaji('${veri['club']}', adres)));
    } catch (_) {
      if (mounted) bilgiGoster(context, M.acilamadi);
    }
  }

  @override
  Widget build(BuildContext context) {
    final n = jsonHarita(veri['counts']);
    final acik = jsonEvet(veri['open']);
    return Sayfa(
      api: widget.api,
      baslik: M.arkadasGetir,
      mesgul: mesgul,
      hata: hata,
      yenile: yukle,
      ustEk: !acik
          ? null
          : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const Icon(Icons.card_giftcard_rounded, color: Colors.white, size: 44),
              const SizedBox(height: 12),
              const Text(M.davetBaslik, textAlign: TextAlign.center, style: TextStyle(color: Colors.white, fontSize: 20, letterSpacing: -0.4, height: 1.25, fontWeight: FontWeight.w700)),
              if ('${veri['reward']}'.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text(M.odul('${veri['reward']}'), textAlign: TextAlign.center, style: const TextStyle(color: Renk.panelYazi, height: 1.4))),
              const SizedBox(height: 16),
              FilledButton.icon(style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: Renk.ana, minimumSize: const Size(64, 52)), onPressed: '${veri['token']}'.isEmpty ? null : _paylas, icon: const Icon(Icons.share_rounded), label: const Text(M.davetPaylas)),
            ]),
      cocuklar: [
        if (veri.isNotEmpty && !acik) const BosDurum(simge: Icons.card_giftcard_rounded, metin: M.davetVeliKapali),
        if (acik) ...[
          SayiSeridi([
            SayiKutusu(sayi: '${n['applied']}', etiket: M.davetBasvuran),
            SayiKutusu(sayi: '${n['came']}', etiket: M.davetDenedi),
            SayiKutusu(sayi: '${n['joined']}', etiket: M.davetKatildi, renk: Renk.yesil),
          ]),
          const SizedBox(height: 14),
          const Padding(padding: EdgeInsets.symmetric(horizontal: 4), child: Text(M.davetGizlilik, style: TextStyle(color: Renk.gri, fontSize: 13, height: 1.45))),
        ],
      ],
    );
  }
}
