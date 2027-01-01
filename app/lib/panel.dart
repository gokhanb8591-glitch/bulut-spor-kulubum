import 'package:flutter/material.dart';

import 'aidat.dart';
import 'api.dart';
import 'bildirimler.dart';
import 'brans.dart';
import 'denemeler.dart';
import 'form.dart';
import 'gorunum.dart';
import 'haberler.dart';
import 'istatistik.dart';
import 'kadro.dart';
import 'kasa.dart';
import 'gelisim.dart';
import 'gorevler.dart';
import 'gunluk.dart';
import 'kazanc.dart';
import 'kodlar.dart';
import 'maclar.dart';
import 'metinler.dart';
import 'pasif.dart';
import 'riskler.dart';
import 'takvim.dart';
import 'tema.dart';
import 'yoklama.dart';
import 'yoklamalar.dart';
import 'yonetim.dart';
import 'yukle.dart';

/// Paneldeki bir iş: adı, altındaki canlı bilgi ve açtığı yer. [arama] kutuda aranınca bulunacağı diğer kelimelerdir.
class PanelIsi {
  const PanelIsi(this.simge, this.ad, this.ac, {this.alt = '', this.arama = '', this.renk});
  final IconData simge;
  final String ad;
  final String alt;
  final String arama;
  final Color? renk;
  final Future<void> Function() ac;
}

/// Yöneticinin son sekmesi: kulübün bütün işleri tek yerde.
class YonetimSayfasi extends StatefulWidget {
  const YonetimSayfasi({super.key, required this.api, required this.kulup, required this.yenile, required this.sifreDegistir});
  final Api api;
  final Json kulup;
  final Future<void> Function() yenile;
  final VoidCallback sifreDegistir;
  @override
  State<YonetimSayfasi> createState() => _YonetimSayfasiState();
}

class _YonetimSayfasiState extends State<YonetimSayfasi> with Yukleyici {
  final _kutu = TextEditingController();
  String _ara = '';

  @override
  Future<Json> getir() async {
    try {
      return await widget.api.istek('panel');
    } on ApiHatasi catch (e) {
      if (e.durum == 404) throw M.sunucuEski;
      rethrow;
    }
  }

  @override
  void dispose() {
    _kutu.dispose();
    super.dispose();
  }

  Future<void> _ac(Widget sayfa) => git(sayfa);

  /// Kulüp bilgisini de değiştirebilen sayfalar; dönünce bütün uygulama yenilenir.
  Future<void> _kulupAc(Widget sayfa) async {
    await Navigator.push(context, MaterialPageRoute<void>(builder: (_) => sayfa));
    await widget.yenile();
  }

  Future<void> _formla(Future<bool> Function() form) async {
    try {
      if (await form() && mounted) await yukle();
    } catch (e) {
      if (mounted) bilgiGoster(context, e.toString());
    }
  }

  Widget _kazanc() => KazancSayfasi(api: widget.api, denemeAc: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => DenemelerSayfasi(api: widget.api, yonetici: true))));
  int _n(String bolum, String ad) => int.tryParse('${jsonHarita(veri[bolum])[ad]}') ?? 0;
  String _adet(String ad, String birim) => veri.isEmpty ? '' : '${_n('counts', ad)} $birim';

  Map<String, List<PanelIsi>> _isler() {
    final api = widget.api;
    final aidat = jsonHarita(veri['dues']);
    final maclar = api.bransMetni('events_label', M.maclar);
    return {
      M.sporcuUye: [
        PanelIsi(Icons.groups_rounded, api.bransMetni('roster_label', M.kadro), () => _ac(KadroSayfasi(api: api, yonetici: true)), alt: _adet('athletes', 'aktif sporcu'), arama: 'sporcu oyuncu çocuk kadro liste'),
        PanelIsi(Icons.vpn_key_outlined, M.uyeKodlari, () => _ac(KodlarSayfasi(api: api)), alt: M.uyeKodlariAlt, arama: 'veli kodu sporcu kodu lisans qr fiş whatsapp eşleştir kalan'),
        PanelIsi(Icons.upload_file_rounded, M.sporcuEkleBaslik, () => _ac(SporcuEkleSayfasi(api: api)), alt: 'Excel, PDF, elle', arama: 'yükle liste şablon oyuncu çocuk toplu'),
        PanelIsi(Icons.person_off_outlined, M.pasifSporcular, () => _ac(PasifSayfasi(api: api)), alt: _adet('passive', 'pasif'), arama: 'pasife düşme aktif et borç gün ayar'),
        PanelIsi(Icons.emoji_people_rounded, M.denemeler, () => _ac(DenemelerSayfasi(api: api, yonetici: true)), alt: _n('todo', 'trials') > 0 ? M.yeniBasvuru(_n('todo', 'trials')) : M.denemeBasvuruAlt, arama: 'deneme başvuru randevu whatsapp afiş qr yeni aday'),
        PanelIsi(Icons.trending_down_rounded, M.ayrilabilir, () => _ac(RisklerSayfasi(api: api)), alt: M.ayrilabilirAlt, arama: 'bırakan devamsız risk ayrılan gelmeyen'),
        PanelIsi(Icons.badge_outlined, M.uyeler, () => _ac(UyelerSayfasi(api: api)), alt: _adet('users', 'hesap'), arama: 'veli hoca antrenör yönetici giriş kodu şifre rol yetki'),
        PanelIsi(Icons.category_outlined, M.gruplar, () => _ac(GruplarSayfasi(api: api)), alt: _adet('groups', 'grup'), arama: 'takım yaş'),
      ],
      '${M.idman} ve ${api.bransMetni('event_label', M.mac).toLowerCase()}': [
        PanelIsi(Icons.fact_check_outlined, M.yoklamalar, () => _ac(YoklamalarSayfasi(api: api, yonetici: true)), alt: veri.isEmpty ? '' : M.bugunIdmanSayisi(_n('counts', 'today')), arama: 'devam katılım idman'),
        PanelIsi(Icons.calendar_month_outlined, M.takvim, () => _ac(TakvimSayfasi(api: api, rol: 'admin')), alt: M.takvimAlt, arama: 'idman program ekle'),
        PanelIsi(bransSimgesi('${api.brans['key']}'), maclar, () => _ac(MaclarSayfasi(api: api, rol: 'admin', kulupAdi: '${widget.kulup['name']}')), alt: _adet('matches', 'yaklaşan'), arama: 'maç yarış müsabaka skor sonuç kadro'),
        PanelIsi(Icons.schedule_rounded, M.idmanSaatleri, () => _ac(SaatlerSayfasi(api: api)), alt: _adet('schedules', 'haftalık saat'), arama: 'program gün'),
        PanelIsi(Icons.place_outlined, M.sahalar, () => _ac(SahalarSayfasi(api: api)), alt: _adet('venues', 'yer'), arama: 'salon havuz adres konum yol tarifi'),
        PanelIsi(Icons.rule_rounded, M.duzeltmeler, () => _ac(DuzeltmelerSayfasi(api: api)), alt: veri.isEmpty ? '' : '${_n('todo', 'corrections')} bekliyor', arama: 'yoklama onay'),
        PanelIsi(Icons.style_outlined, M.oyuncuKartlari, () => _ac(KartlarSayfasi(api: api)), alt: M.oyuncuKartlariAlt, arama: 'puan gelişim mektup not rozet'),
        PanelIsi(Icons.home_work_outlined, M.evdeGorevler, () => _ac(HocaGorevleriSayfasi(api: api)), alt: M.gorevVer, arama: 'ödev video haftalık'),
        PanelIsi(Icons.leaderboard_outlined, M.kulupLigi, () => _ac(LigSayfasi(api: api)), alt: M.buSezon, arama: 'puan sıralama'),
        PanelIsi(Icons.school_outlined, M.sinavDonemi, () => _ac(SinavOnaySayfasi(api: api)), alt: M.sinavDonemiAlt, arama: 'yazılı lgs okul'),
        PanelIsi(Icons.insights_rounded, M.istatistik, () => _ac(IstatistikSayfasi(api: api, yonetici: true)), alt: M.istatistikAlt, arama: 'rapor katılım oran'),
      ],
      M.para: [
        PanelIsi(Icons.trending_up_rounded, M.kazancPaneli, () => _ac(_kazanc()), alt: M.kazancPaneliAlt, arama: 'kazanç getiri gelir rapor'),
        PanelIsi(Icons.notifications_active_outlined, M.aidatTakibi, () => _ac(AidatTakipSayfasi(api: api)), alt: M.aidatTakibiAlt, arama: 'hatırlatma otomatik geciken borç whatsapp'),
        PanelIsi(Icons.card_giftcard_rounded, M.veliDaveti, () => _ac(DavetlerSayfasi(api: api)), alt: M.veliDavetiAlt, arama: 'davet arkadaş ödül referans indirim'),
        PanelIsi(Icons.payments_outlined, M.aidat, () => _ac(AidatSayfasi(api: api)), alt: veri.isEmpty ? '' : '${aidat['paid_count']}/${aidat['count']} ${M.odeyen}', arama: 'ödeme tahsilat borç geciken hatırlat'),
        PanelIsi(Icons.account_balance_wallet_outlined, M.kasa, () => _ac(KasaSayfasi(api: api)), alt: veri.isEmpty ? '' : api.para(veri['balance']), arama: 'gelir gider para'),
        PanelIsi(Icons.volunteer_activism_outlined, M.muafListesi, () => _ac(MuafSayfasi(api: api)), alt: _adet('exemptions', 'muaf'), arama: 'burs ücretsiz'),
      ],
      M.kulubunuz: [
        PanelIsi(Icons.settings_outlined, M.kulupAyarlari, () => _kulupAc(KulupAyarSayfasi(api: api, kulup: widget.kulup)), alt: M.kulupAyarAlt, arama: 'iban aidat tutarı kardeş indirimi telefon ad'),
        PanelIsi(Icons.newspaper_rounded, M.haberler, () => _ac(HaberlerSayfasi(api: api, rol: 'admin')), alt: M.haberAlt, arama: 'duyuru haber'),
        PanelIsi(bransSimgesi('${api.brans['key']}'), api.branslar.length > 1 ? M.bransGec : M.brans, () => _kulupAc(BransSecSayfasi(api: api, yenile: widget.yenile)), alt: api.bransMetni('label', ''), arama: 'lisans hak paket'),
        PanelIsi(Icons.forum_outlined, M.asistan, () => _ac(AsistanCevaplariSayfasi(api: api)), alt: M.asistanYoneticiAlt, arama: 'soru cevap otomatik'),
        PanelIsi(Icons.where_to_vote_outlined, M.gelisTeslim, () => _ac(GunlukAyarSayfasi(api: api)), alt: M.gelisTeslimAlt, arama: 'ulaştı teslim birlikte gidelim araba bildirim'),
        PanelIsi(Icons.palette_outlined, M.gorunum, () => _kulupAc(GorunumSayfasi(api: api, yenile: widget.yenile)), alt: M.gorunumAlt, arama: 'logo renk tema'),
      ],
      M.izleme: [
        PanelIsi(Icons.family_restroom_rounded, M.veliGozuyle, () => onizlemeAc(context, api, 'parent'), arama: 'veli ekranı'),
        PanelIsi(Icons.sports_rounded, M.hocaGozuyle, () => onizlemeAc(context, api, 'coach'), arama: 'hoca ekranı'),
        PanelIsi(Icons.history_rounded, M.islemGecmisi, () => _ac(IslemGecmisiSayfasi(api: api)), alt: M.gecmisAlt, arama: 'kim ne yaptı kayıt log'),
        PanelIsi(Icons.notifications_none_rounded, M.bildirimler, () => _ac(BildirimlerSayfasi(api: api, rol: 'admin')), arama: 'bildirim'),
      ],
      M.hesap: [
        PanelIsi(Icons.lock_outline_rounded, M.sifreDegistir, () async => widget.sifreDegistir(), arama: 'şifre parola'),
        PanelIsi(Icons.logout_rounded, M.cikis, () => api.cikis(), renk: Renk.kirmizi, arama: 'çıkış oturum'),
      ],
    };
  }

  /// Yöneticiyi bekleyen işler; olmayan yazılmaz.
  List<(IconData, String, Color, Future<void> Function())> _bekleyenler() {
    final api = widget.api;
    return [
      for (final u in jsonSatirlar(veri['license_warnings'])) (Icons.workspace_premium_outlined, '${u['text']}', Renk.koyuTuruncu, () => _kulupAc(BransSecSayfasi(api: api, yenile: widget.yenile))),
      if (_n('todo', 'trials') > 0) (Icons.emoji_people_rounded, M.yeniBasvuru(_n('todo', 'trials')), Renk.yesil, () => _ac(DenemelerSayfasi(api: api, yonetici: true))),
      if (_n('todo', 'attendance') > 0) (Icons.fact_check_outlined, M.bekleyenYoklama(_n('todo', 'attendance')), Renk.kirmizi, () => _ac(YoklamalarSayfasi(api: api, yonetici: true))),
      if (_n('todo', 'corrections') > 0) (Icons.rule_rounded, '${_n('todo', 'corrections')} ${M.bekleyenIstek}', Renk.koyuTuruncu, () => _ac(DuzeltmelerSayfasi(api: api))),
      if (_n('todo', 'exams') > 0) (Icons.school_outlined, M.sinavBekliyor(_n('todo', 'exams')), Renk.koyuTuruncu, () => _ac(SinavOnaySayfasi(api: api))),
      if (_n('todo', 'videos') > 0) (Icons.videocam_outlined, M.videoBekleyen(_n('todo', 'videos')), Renk.yesil, () => _ac(HocaGorevleriSayfasi(api: api))),
      if (_n('todo', 'questions') > 0) (Icons.forum_outlined, M.cevapBekleyen(_n('todo', 'questions')), Renk.koyuTuruncu, () => _ac(AsistanCevaplariSayfasi(api: api))),
      if (_n('todo', 'risks') > 0) (Icons.trending_down_rounded, M.ayrilabilirSayi(_n('todo', 'risks')), Renk.kirmizi, () => _ac(RisklerSayfasi(api: api))),
      if (_n('todo', 'over_limit') > 0) (Icons.person_off_outlined, '${_n('todo', 'over_limit')} ${M.pasifOneri}', Renk.kirmizi, () => _ac(AidatSayfasi(api: api))),
      if (_n('todo', 'dues_missing') > 0) (Icons.playlist_add_check_rounded, '${_n('todo', 'dues_missing')} ${M.sporcuyaYazilacak}', Renk.koyuTuruncu, () => _ac(AidatSayfasi(api: api))),
      if ((int.tryParse('${veri['debtors']}') ?? 0) > 0) (Icons.payments_outlined, M.gecikenSporcu(int.parse('${veri['debtors']}'), api.para(jsonHarita(veri['dues'])['overdue_total'])), Renk.kirmizi, () => _ac(AidatSayfasi(api: api))),
      if (_n('todo', 'reminders') > 0) (Icons.chat_rounded, M.yazilacakVeli(_n('todo', 'reminders')), Renk.yesil, () => _ac(AidatTakipSayfasi(api: api))),
      if (_n('todo', 'rewards') > 0) (Icons.card_giftcard_rounded, M.bekleyenOdul(_n('todo', 'rewards')), Renk.koyuTuruncu, () => _ac(DavetlerSayfasi(api: api))),
      if (_n('todo', 'no_parent') > 0) (Icons.link_off_rounded, M.velisizSporcu(_n('todo', 'no_parent')), Renk.koyuTuruncu, () => _ac(KadroSayfasi(api: api, yonetici: true, velisiz: true))),
    ];
  }

  Widget _satir(IconData simge, String ad, Future<void> Function() ac, {Color? renk, String alt = ''}) => InkWell(
        onTap: ac,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 11, 12, 11),
          child: Row(children: [
            SimgeRozeti(simge, boyut: 38, renk: renk),
            const SizedBox(width: 13),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(ad, style: const TextStyle(color: Renk.yazi, fontSize: 14, height: 1.35, fontWeight: FontWeight.w600)),
                if (alt.isNotEmpty) Text(alt, style: const TextStyle(color: Renk.gri, fontSize: 12.5)),
              ]),
            ),
            const SizedBox(width: 6),
            const Icon(Icons.chevron_right_rounded, color: Color(0xFFB4BBC7), size: 22),
          ]),
        ),
      );

  Widget _kutucuk(PanelIsi i) => Kart(
        padding: const EdgeInsets.fromLTRB(14, 14, 12, 14),
        onTap: i.ac,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SimgeRozeti(i.simge, boyut: 40, renk: i.renk),
          const SizedBox(height: 12),
          Text(i.ad, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: i.renk ?? Renk.yazi, fontSize: 14, height: 1.25, letterSpacing: -0.2, fontWeight: FontWeight.w600)),
          if (i.alt.isNotEmpty) ...[const SizedBox(height: 3), Text(i.alt, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Renk.gri, fontSize: 12.5))],
        ]),
      );

  Widget _izgara(List<PanelIsi> isler) => Column(children: [
        for (var i = 0; i < isler.length; i += 2)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            // Tek kalan iş bütün satırı kaplar.
            child: i + 1 == isler.length
                ? Kart(padding: EdgeInsets.zero, child: _satir(isler[i].simge, isler[i].ad, isler[i].ac, renk: isler[i].renk, alt: isler[i].alt))
                : IntrinsicHeight(
                    child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Expanded(child: _kutucuk(isler[i])),
                      const SizedBox(width: 12),
                      Expanded(child: _kutucuk(isler[i + 1])),
                    ]),
                  ),
          ),
      ]);

  Widget _hizli() {
    final api = widget.api;
    final isler = <(IconData, String, Future<void> Function())>[
      (Icons.person_add_alt_1_rounded, M.sporcuEkle, () => _ac(SporcuEkleSayfasi(api: api))),
      (Icons.payments_rounded, M.aidatAl, () => _ac(AidatSayfasi(api: api))),
      (bransSimgesi('${api.brans['key']}'), api.bransMetni('event_label', M.mac), () => _formla(() => macFormu(context, api, null))),
      (Icons.campaign_rounded, M.haber, () => _formla(() => haberFormu(context, api, 'admin', null))),
    ];
    return Kart(
      padding: const EdgeInsets.fromLTRB(6, 14, 6, 12),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (final (simge, ad, ac) in isler)
          Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: ac,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
                child: Column(children: [
                  Container(width: 48, height: 48, decoration: BoxDecoration(color: Renk.ana, borderRadius: BorderRadius.circular(16)), child: Icon(simge, color: Colors.white, size: 24)),
                  const SizedBox(height: 8),
                  FittedBox(fit: BoxFit.scaleDown, child: Text(ad, style: const TextStyle(color: Renk.yazi, fontWeight: FontWeight.w600, fontSize: 12.5))),
                ]),
              ),
            ),
          ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final api = widget.api;
    final isler = _isler();
    final aranan = kucukHarf(_ara.trim());
    final bulunan = aranan.isEmpty ? const <PanelIsi>[] : [for (final l in isler.values) ...l.where((i) => kucukHarf('${i.ad} ${i.arama}').contains(aranan))];
    final bekleyen = _bekleyenler();
    return Material(
      color: Renk.zemin,
      child: Column(children: [
        UstBolum(
          brans: '${api.brans['key'] ?? ''}',
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              const Expanded(child: SayfaBasligi(M.yonetim)),
              KulupArmasi(api: api, boyut: 40),
            ]),
            const SizedBox(height: 12),
            TextField(
              controller: _kutu,
              onChanged: (v) => setState(() => _ara = v),
              decoration: InputDecoration(
                hintText: M.panelAra,
                prefixIcon: const Icon(Icons.search_rounded),
                isDense: true,
                suffixIcon: _ara.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.close_rounded, size: 20),
                        tooltip: M.temizle,
                        onPressed: () => setState(() {
                          _kutu.clear();
                          _ara = '';
                        }),
                      ),
              ),
            ),
          ]),
        ),
        SizedBox(height: 3, child: mesgul ? LinearProgressIndicator(minHeight: 3, color: Renk.ana) : null),
        Expanded(
          child: RefreshIndicator(
            onRefresh: yukle,
            child: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
              if (hata != null) Padding(padding: const EdgeInsets.fromLTRB(4, 0, 4, 12), child: Text(hata!, style: const TextStyle(color: Renk.kirmizi))),
              if (aranan.isNotEmpty) ...[
                if (bulunan.isEmpty) const BosDurum(simge: Icons.search_off_rounded, metin: M.aramaBos),
                if (bulunan.isNotEmpty) ListeKarti(girinti: 65, satirlar: [for (final i in bulunan) _satir(i.simge, i.ad, i.ac, renk: i.renk, alt: i.alt)]),
              ] else ...[
                if (veri.isNotEmpty) ...[
                  if (jsonHarita(veri['earnings']).isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 14), child: RenkliKart(brans: '${api.brans['key'] ?? ''}', onTap: () => _ac(_kazanc()), child: KazancOzeti(api: api, ay: jsonHarita(veri['earnings'])))),
                  SayiSeridi([
                    SayiKutusu(sayi: '${_n('counts', 'athletes')}', etiket: M.aktifSporcu, onTap: () => _ac(KadroSayfasi(api: api, yonetici: true))),
                    SayiKutusu(sayi: '${_n('counts', 'passive')}', etiket: M.pasif, renk: _n('counts', 'passive') > 0 ? Renk.koyuTuruncu : null, onTap: () => _ac(PasifSayfasi(api: api))),
                    SayiKutusu(sayi: '${_n('counts', 'parents')}', etiket: M.roller['parent']!, onTap: () => _ac(UyelerSayfasi(api: api))),
                    SayiKutusu(sayi: '${_n('counts', 'coaches')}', etiket: M.roller['coach']!, onTap: () => _ac(UyelerSayfasi(api: api))),
                  ]),
                  const Baslik(M.bekleyenIsler),
                  if (bekleyen.isEmpty)
                    const Kart(child: Row(children: [Icon(Icons.check_circle_rounded, color: Renk.yesil), SizedBox(width: 12), Expanded(child: Text(M.bekleyenYok, style: TextStyle(color: Renk.yazi, fontWeight: FontWeight.w600)))]))
                  else
                    ListeKarti(girinti: 65, satirlar: [for (final (simge, ad, renk, ac) in bekleyen) _satir(simge, ad, ac, renk: renk)]),
                ],
                const Baslik(M.hizliIslem),
                _hizli(),
                for (final b in isler.entries) ...[Baslik(b.key), _izgara(b.value)],
              ],
            ]),
          ),
        ),
      ]),
    );
  }
}

/// Kulüpte kim, ne zaman, ne yaptı.
class IslemGecmisiSayfasi extends StatefulWidget {
  const IslemGecmisiSayfasi({super.key, required this.api});
  final Api api;
  @override
  State<IslemGecmisiSayfasi> createState() => _IslemGecmisiSayfasiState();
}

class _IslemGecmisiSayfasiState extends State<IslemGecmisiSayfasi> with Yukleyici {
  final List<Json> _eski = [];
  bool _devam = false;
  bool _ekleniyor = false;

  @override
  Future<Json> getir() async {
    final r = await widget.api.istek('history');
    _eski.clear();
    _devam = jsonEvet(r['more']);
    return r;
  }

  Future<void> _dahaEski(int son) async {
    setState(() => _ekleniyor = true);
    try {
      final r = await widget.api.istek('history', sorgu: {'before': '$son'});
      _eski.addAll(jsonSatirlar(r['rows']));
      _devam = jsonEvet(r['more']);
    } catch (e) {
      if (mounted) bilgiGoster(context, e.toString());
    }
    if (mounted) setState(() => _ekleniyor = false);
  }

  static (IconData, Color?) _simge(String islem) => switch (islem.split('.').first) {
        'dues' || 'exemption' || 'cash' => (Icons.payments_outlined, islem.endsWith('cancel') ? Renk.kirmizi : Renk.yesil),
        'athlete' => (islem == 'athlete.passive_debt' ? Icons.person_off_outlined : Icons.person_outline_rounded, islem == 'athlete.passive_debt' || islem == 'athlete.erase' ? Renk.kirmizi : null),
        'attendance' || 'correction' => (Icons.fact_check_outlined, null),
        'training' || 'match' => (Icons.event_outlined, null),
        'news' => (Icons.newspaper_rounded, null),
        'user' || 'preview' => (Icons.badge_outlined, null),
        _ => (Icons.settings_outlined, null),
      };

  @override
  Widget build(BuildContext context) {
    final satirlar = [...jsonSatirlar(veri['rows']), ..._eski];
    final gunler = <String, List<Json>>{};
    for (final r in satirlar) {
      (gunler['${r['created_at']}'.split(' ').first] ??= []).add(r);
    }
    return Sayfa(
      api: widget.api,
      baslik: M.islemGecmisi,
      mesgul: mesgul || _ekleniyor,
      hata: hata,
      yenile: yukle,
      cocuklar: [
        if (!mesgul && hata == null && satirlar.isEmpty) const BosDurum(simge: Icons.history_rounded, metin: M.kayitYok),
        for (final g in gunler.entries) ...[
          Baslik(gunTarih(g.key)),
          ListeKarti(girinti: 65, satirlar: [
            for (final r in g.value)
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 11, 14, 11),
                child: Row(children: [
                  SimgeRozeti(_simge('${r['action']}').$1, boyut: 38, renk: _simge('${r['action']}').$2),
                  const SizedBox(width: 13),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${r['text']}${'${r['target']}'.isEmpty ? '' : ': ${r['target']}'}', style: const TextStyle(color: Renk.yazi, fontSize: 14, height: 1.3, fontWeight: FontWeight.w600)),
                      const SizedBox(height: 2),
                      Text(['${r['who']}', if (r['amount'] != null) widget.api.para(r['amount'])].join(' · '), style: const TextStyle(color: Renk.gri, fontSize: 12.5)),
                    ]),
                  ),
                  const SizedBox(width: 8),
                  Text('${r['created_at']}'.split(' ').last.substring(0, 5), style: const TextStyle(color: Renk.gri, fontSize: 12.5)),
                ]),
              ),
          ]),
        ],
        if (_devam && satirlar.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 14), child: OutlinedButton(onPressed: _ekleniyor ? null : () => _dahaEski(satirlar.last['id'] as int), child: const Text(M.dahaEskiKayit))),
      ],
    );
  }
}
