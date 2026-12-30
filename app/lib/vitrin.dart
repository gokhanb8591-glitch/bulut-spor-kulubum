import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'api.dart';
import 'form.dart';
import 'grafik.dart';
import 'haberler.dart';
import 'maclar.dart';
import 'metinler.dart';
import 'takvim.dart';
import 'tema.dart';

// Ana sayfanın büyük parçaları: renkli üst bölüm, günün özeti, hafta ve idman çizelgesi, aidat, son sonuç, haberler.

int _sayi(dynamic v) => int.tryParse('$v') ?? 0;

/// Ana sayfanın kaymayan renkli üst şeridi: arma, karşılama ve bildirimler.
class VitrinUstu extends StatelessWidget {
  const VitrinUstu({super.key, required this.api, required this.ad, required this.kulupAdi, required this.zil, required this.mesgul});
  final Api api;
  final String ad;
  final String kulupAdi;
  final Widget zil;
  final bool mesgul;
  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: Material(
          color: Renk.gecis.first,
          child: SafeArea(
            bottom: false,
            child: Column(children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 12, 14, 9),
                child: Row(children: [
                  KulupArmasi(api: api, boyut: 50, cerceve: true),
                  const SizedBox(width: 13),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${M.merhaba} $ad', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Renk.panelYazi, fontSize: 13, fontWeight: FontWeight.w500)),
                      const SizedBox(height: 1),
                      Text(kulupAdi, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(height: 1.2, color: Colors.white, fontSize: 16.5, letterSpacing: -0.4, fontWeight: FontWeight.w700)),
                    ]),
                  ),
                  const SizedBox(width: 8),
                  zil,
                ]),
              ),
              SizedBox(height: 3, child: mesgul ? LinearProgressIndicator(minHeight: 3, color: Renk.vurgu, backgroundColor: const Color(0x22FFFFFF)) : null),
            ]),
          ),
        ),
      );
}

/// Üst şeridin devamı: branş, tarih ve sıradaki maç. [bindirme] kartı renkli bölümün alt kenarına biner.
class Vitrin extends StatelessWidget {
  const Vitrin({super.key, required this.api, required this.mac, required this.kulupAdi, required this.macAc, this.bransDegis, this.bindirme});
  final Api api;
  final Json mac;
  final String kulupAdi;
  final VoidCallback macAc;
  final VoidCallback? bransDegis;
  final Widget? bindirme;

  Widget _cam(IconData simge, String yazi) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(color: const Color(0x1FFFFFFF), borderRadius: BorderRadius.circular(999)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(simge, color: Colors.white, size: 15),
          const SizedBox(width: 6),
          Flexible(child: Text(yazi, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w500))),
        ]),
      );

  Widget _macBolumu() {
    final takim = takimBransi(api);
    final tur = takim ? '${mac['title'] ?? ''}' : '';
    final kadro = _sayi(mac['squad_count']);
    final cocuklar = [for (final x in (mac['my_children'] is List ? mac['my_children'] as List : const [])) '$x'];
    return InkWell(
      onTap: macAc,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 6),
        child: Column(children: [
          Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${M.siradaki} ${api.bransMetni('event_label', M.mac).toLowerCase()}', style: TextStyle(color: Renk.vurgu, fontSize: 12.5, fontWeight: FontWeight.w600)),
                const SizedBox(height: 2),
                Text([mac['group_name'], if (tur.isNotEmpty) tur].join(' · '), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 15, letterSpacing: -0.2)),
              ]),
            ),
            const SizedBox(width: 8),
            Etiket(macEtiketi(mac)),
          ]),
          const SizedBox(height: 18),
          MacTablosu(api: api, mac: mac, kulupAdi: kulupAdi, arma: 74),
          if (!takim) Padding(padding: const EdgeInsets.only(top: 10), child: Text('${gunTarih(mac['match_date'])} · ${mac['start_time']}', style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w600))),
          const SizedBox(height: 16),
          Wrap(alignment: WrapAlignment.center, spacing: 8, runSpacing: 8, children: [
            if ('${mac['place'] ?? ''}'.isNotEmpty) _cam(Icons.place_rounded, '${mac['place']}'),
            if (cocuklar.isNotEmpty) _cam(Icons.groups_rounded, '${cocuklar.join(', ')} ${M.kadroda}') else if (kadro > 0) _cam(Icons.groups_rounded, M.kadroHazir(kadro)),
          ]),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final renk = Renk.gecis;
    final brans = '${api.brans['key'] ?? ''}';
    return Stack(children: [
      Positioned.fill(
        bottom: bindirme == null ? 0 : 50,
        child: ClipRRect(
          borderRadius: const BorderRadius.vertical(bottom: Radius.circular(34)),
          child: DecoratedBox(
            decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [renk.first, renk.last])),
            child: DecoratedBox(
              // Köşedeki ışık logonun ikinci rengindendir.
              decoration: BoxDecoration(gradient: RadialGradient(center: const Alignment(1.1, 0.9), radius: 1.1, colors: [Renk.vurgu.withValues(alpha: 0.22), Renk.vurgu.withValues(alpha: 0)])),
              child: CustomPaint(painter: BransDeseni(brans, renk: const Color(0x1CFFFFFF))),
            ),
          ),
        ),
      ),
      Material(
        color: Colors.transparent,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 6, 18, 6),
            child: Row(children: [
              Semantics(
                button: bransDegis != null,
                label: bransDegis == null ? null : M.bransGec,
                child: Material(
                  color: bransDegis == null ? Colors.transparent : const Color(0x26FFFFFF),
                  borderRadius: BorderRadius.circular(20),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(20),
                    onTap: bransDegis,
                    child: Padding(
                      padding: bransDegis == null ? const EdgeInsets.symmetric(vertical: 9) : const EdgeInsets.fromLTRB(12, 9, 8, 9),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Icon(bransSimgesi(brans), size: 18, color: Colors.white),
                        const SizedBox(width: 7),
                        Text(api.bransMetni('label', ''), style: const TextStyle(color: Colors.white, fontSize: 13.5, fontWeight: FontWeight.w600)),
                        if (bransDegis != null) const Padding(padding: EdgeInsets.only(left: 2), child: Icon(Icons.expand_more_rounded, size: 20, color: Colors.white)),
                      ]),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(child: Text(gunTarih(tarihYaz(DateTime.now())), textAlign: TextAlign.end, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Renk.panelYazi, fontSize: 13, fontWeight: FontWeight.w500))),
            ]),
          ),
          if (mac.isNotEmpty) _macBolumu(),
          SizedBox(height: bindirme == null ? 18 : 16),
          if (bindirme != null) Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: bindirme),
        ]),
      ),
    ]);
  }
}

/// Günün özeti: katılım halkası, alınan yoklamalar ve sporcu sayısı.
class GunOzeti extends StatelessWidget {
  const GunOzeti({super.key, required this.oran, required this.idmanlar, required this.sporcu, required this.katilimAc, required this.idmanAc, required this.kadroAc});
  final int? oran;
  final List<Json> idmanlar;
  final String sporcu;
  final VoidCallback katilimAc;
  final VoidCallback idmanAc;
  final VoidCallback kadroAc;

  Widget _bir(Widget ust, String ad, VoidCallback ac) => Expanded(
        child: InkWell(
          onTap: ac,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(4, 16, 4, 14),
            child: Column(children: [
              MediaQuery.withNoTextScaling(child: ust),
              const SizedBox(height: 9),
              FittedBox(fit: BoxFit.scaleDown, child: Text(ad, style: const TextStyle(color: Renk.gri, fontSize: 12.5, fontWeight: FontWeight.w500))),
            ]),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final gecerli = idmanlar.where((t) => '${t['status']}' != 'cancelled').toList();
    final alinan = gecerli.where((t) => '${t['status']}' != 'scheduled').length;
    const b = 66.0;
    return Kart(
      padding: EdgeInsets.zero,
      child: Row(children: [
        _bir(Halka(oran: oran, boyut: b, renk: katilimRengi(oran), zemin: Renk.griZemin, yaziRengi: Renk.yazi), M.aylikKatilim, katilimAc),
        _bir(
          Halka(oran: gecerli.isEmpty ? 0 : (100 * alinan / gecerli.length).round(), yazi: gecerli.isEmpty ? '0' : '$alinan/${gecerli.length}', boyut: b, renk: Renk.ana, zemin: Renk.soluk, yaziRengi: Renk.yazi),
          gecerli.isEmpty ? M.bugunIdman : M.bugunYoklama,
          idmanAc,
        ),
        _bir(
          Container(
            width: b,
            height: b,
            alignment: Alignment.center,
            decoration: BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: Renk.gecis)),
            child: Text(sporcu, style: const TextStyle(color: Colors.white, fontSize: 22, letterSpacing: -0.5, fontWeight: FontWeight.w700)),
          ),
          M.sporcu,
          kadroAc,
        ),
      ]),
    );
  }
}

/// Bugünden başlayan yedi gün; altındaki noktalar o günün idmanlarıdır.
class HaftaSeridi extends StatelessWidget {
  const HaftaSeridi({super.key, required this.idmanlar, required this.sec});
  final List<Json> idmanlar;
  final void Function(DateTime) sec;
  @override
  Widget build(BuildContext context) {
    final b = DateTime.now();
    return MediaQuery.withNoTextScaling(
      child: Row(children: [
        for (var i = 0; i < 7; i++)
          Builder(builder: (_) {
            final d = DateTime(b.year, b.month, b.day + i);
            final n = idmanlar.where((t) => '${t['training_date']}' == tarihYaz(d) && '${t['status']}' != 'cancelled').length;
            final bugun = i == 0;
            return Expanded(
              child: Semantics(
                button: true,
                label: '${gunTarih(tarihYaz(d))}, $n ${M.idman}',
                excludeSemantics: true,
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => sec(d),
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 2),
                    padding: const EdgeInsets.symmetric(vertical: 9),
                    decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), gradient: bugun ? LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: Renk.gecis) : null),
                    child: Column(children: [
                      Text(M.kisaGunler[d.weekday - 1], style: TextStyle(color: bugun ? Renk.panelYazi : Renk.gri, fontSize: 11.5, fontWeight: FontWeight.w500)),
                      const SizedBox(height: 3),
                      Text('${d.day}', style: TextStyle(color: bugun ? Colors.white : (n > 0 ? Renk.yazi : Renk.gri), fontSize: 17, height: 1.2, letterSpacing: -0.3, fontWeight: n > 0 || bugun ? FontWeight.w700 : FontWeight.w500)),
                      const SizedBox(height: 5),
                      SizedBox(
                        height: 5,
                        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                          for (var k = 0; k < (n > 3 ? 3 : n); k++) Container(width: 5, height: 5, margin: const EdgeInsets.symmetric(horizontal: 1.2), decoration: BoxDecoration(color: bugun ? Colors.white : Renk.ana, shape: BoxShape.circle)),
                        ]),
                      ),
                    ]),
                  ),
                ),
              ),
            );
          }),
      ]),
    );
  }
}

/// Bugünün idmanları saat çizelgesi olarak; yoklaması bekleyen satırda düğme vardır.
class GunCizelgesi extends StatelessWidget {
  const GunCizelgesi({super.key, required this.idmanlar, required this.ac});
  final List<Json> idmanlar;
  final void Function(Json) ac;

  Widget _satir(BuildContext context, Json t, bool ilk, bool son) {
    final durum = '${t['status']}';
    final bekliyor = durum == 'scheduled';
    final iptal = durum == 'cancelled';
    final renk = iptal ? Renk.kirmizi : (bekliyor ? Renk.turuncu : Renk.yesil);
    final dar = MediaQuery.sizeOf(context).width < 370 || MediaQuery.textScalerOf(context).scale(10) > 12;
    final evet = _sayi(t['reply_yes']);
    final hayir = _sayi(t['reply_no']);
    final dugme = FilledButton(
      onPressed: () => ac(t),
      style: FilledButton.styleFrom(minimumSize: const Size(64, 42), padding: const EdgeInsets.symmetric(horizontal: 15), shape: const StadiumBorder(), textStyle: const TextStyle(fontFamily: 'Jakarta', fontSize: 13, fontWeight: FontWeight.w600)),
      child: const Text(M.yoklamaAl),
    );
    Widget cizgi(bool gorunur) => Expanded(child: Container(width: 2, color: gorunur ? Renk.cizgi : Colors.transparent));
    return InkWell(
      onTap: () => ac(t),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SizedBox(
              width: 48,
              child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                FittedBox(fit: BoxFit.scaleDown, child: Text('${t['start_time']}', style: const TextStyle(color: Renk.yazi, fontSize: 16, letterSpacing: -0.4, fontWeight: FontWeight.w700))),
                const SizedBox(height: 1),
                FittedBox(fit: BoxFit.scaleDown, child: Text('${t['duration_minutes']} dk', style: const TextStyle(color: Renk.gri, fontSize: 12))),
              ]),
            ),
            const SizedBox(width: 8),
            Column(children: [
              cizgi(!ilk),
              Container(width: 14, height: 14, decoration: BoxDecoration(color: Colors.white, shape: BoxShape.circle, border: Border.all(color: renk, width: 4))),
              cizgi(!son),
            ]),
            const SizedBox(width: 12),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 14),
                child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${t['group_name']}', style: TextStyle(color: Renk.yazi, fontSize: 15, height: 1.25, letterSpacing: -0.2, fontWeight: FontWeight.w600, decoration: iptal ? TextDecoration.lineThrough : null)),
                  if (t['venue_name'] != null) Text('${t['venue_name']}', style: const TextStyle(color: Renk.gri, fontSize: 12.5, height: 1.45)),
                  if (bekliyor && evet + hayir > 0) Padding(padding: const EdgeInsets.only(top: 5), child: YanitSayilari(evet: '$evet', hayir: '$hayir')),
                  if (!bekliyor) Padding(padding: const EdgeInsets.only(top: 6), child: Etiket((M.idmanDurumlari[durum] ?? durum, iptal ? Renk.kirmiziZemin : Renk.yesilZemin, renk))),
                  if (bekliyor && dar) Padding(padding: const EdgeInsets.only(top: 9), child: dugme),
                ]),
              ),
            ),
            if (bekliyor && !dar) Center(child: Padding(padding: const EdgeInsets.only(left: 8), child: dugme)) else if (!bekliyor) const Icon(Icons.chevron_right_rounded, color: Color(0xFFB4BBC7)),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (idmanlar.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 20),
            child: Row(children: [
              const SimgeRozeti(Icons.event_available_rounded, boyut: 40),
              const SizedBox(width: 13),
              const Expanded(child: Text(M.bugunIdmanYok, style: TextStyle(color: Renk.gri, fontWeight: FontWeight.w500))),
            ]),
          ),
        for (final (i, t) in idmanlar.indexed) _satir(context, t, i == 0, i == idmanlar.length - 1),
      ]);
}

/// Bu ayın aidatı: ödeyen oranı halkada, altında kalan ve geciken tutar.
class AidatOzeti extends StatelessWidget {
  const AidatOzeti({super.key, required this.api, required this.dokum, required this.onTap});
  final Api api;
  final Json dokum;
  final VoidCallback onTap;

  Widget _kutu(String ad, String deger, Color renk, Color zemin) => Expanded(
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 11, 12, 12),
          decoration: BoxDecoration(color: zemin, borderRadius: BorderRadius.circular(16)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(ad, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: renk, fontSize: 12.5, fontWeight: FontWeight.w500)),
            const SizedBox(height: 3),
            FittedBox(fit: BoxFit.scaleDown, child: Text(deger, style: TextStyle(color: renk, fontSize: 17, letterSpacing: -0.4, fontWeight: FontWeight.w700))),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final toplam = (dokum['total'] as num?) ?? 0;
    final odenen = (dokum['paid'] as num?) ?? 0;
    final geciken = (dokum['overdue_total'] as num?) ?? 0;
    final eksik = _sayi(dokum['missing']);
    final oran = toplam <= 0 ? 0 : (100 * odenen / toplam).clamp(0, 100).floor();
    return Kart(
      padding: const EdgeInsets.all(16),
      onTap: onTap,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          MediaQuery.withNoTextScaling(child: Halka(oran: oran, boyut: 82, renk: Renk.ana, zemin: Renk.soluk, yaziRengi: Renk.yazi)),
          const SizedBox(width: 16),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text(M.buAyAidat, style: TextStyle(color: Renk.gri, fontSize: 13, fontWeight: FontWeight.w500)),
              const SizedBox(height: 2),
              FittedBox(fit: BoxFit.scaleDown, child: Text(api.para(odenen), style: const TextStyle(color: Renk.yazi, fontSize: 27, height: 1.2, letterSpacing: -0.9, fontWeight: FontWeight.w800))),
              const SizedBox(height: 3),
              Text(eksik > 0 && toplam <= 0 ? '$eksik ${M.sporcuyaYazilacak}' : '${dokum['paid_count']}/${dokum['count']} ${M.sporcu} ${M.odeyen}', style: const TextStyle(color: Renk.gri, fontSize: 13)),
            ]),
          ),
          const Icon(Icons.chevron_right_rounded, color: Color(0xFFB4BBC7)),
        ]),
        if (toplam > 0) ...[
          const SizedBox(height: 15),
          Row(children: [
            _kutu(M.kalan, api.para(dokum['remaining']), Renk.ana, Renk.soluk),
            const SizedBox(width: 10),
            geciken > 0 ? _kutu(M.gecikenKisa, api.para(geciken), Renk.kirmizi, Renk.kirmiziZemin) : _kutu(M.gecikenKisa, M.yok, Renk.yesil, Renk.yesilZemin),
          ]),
        ],
      ]),
    );
  }
}

/// Son maçın skor tahtası.
class SonucKarti extends StatelessWidget {
  const SonucKarti({super.key, required this.api, required this.mac, required this.kulupAdi, required this.onTap});
  final Api api;
  final Json mac;
  final String kulupAdi;
  final VoidCallback onTap;

  Widget _takim(String ad, bool biz) => Expanded(
        child: Column(children: [
          Container(
            width: 54,
            height: 54,
            alignment: Alignment.center,
            clipBehavior: Clip.antiAlias,
            decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle, boxShadow: Kart.golge),
            child: biz && api.kulup['logo_v'] != null ? KulupArmasi(api: api, boyut: 36) : Text(basHarfler(ad), style: TextStyle(color: biz ? Renk.ana : Renk.gri, fontWeight: FontWeight.w700, fontSize: 16)),
          ),
          const SizedBox(height: 8),
          Text(ad, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: Renk.yazi, fontWeight: biz ? FontWeight.w600 : FontWeight.w500, fontSize: 12.5, height: 1.25)),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final sonuc = macSonucu(mac);
    if (!takimBransi(api) || sonuc == null) return MacSatiri(api: api, mac: mac, onTap: onTap);
    final etiket = macEtiketi(mac);
    final ev = jsonEvet(mac['is_home']);
    final biz = _takim(kulupAdi, true);
    final rakip = _takim('${mac['opponent']}', false);
    return DecoratedBox(
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(20), boxShadow: Kart.golge),
      child: Material(
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        color: Colors.white,
        child: Ink(
          decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [etiket.$2, Colors.white])),
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 18),
              child: Column(children: [
                Row(children: [
                  Expanded(child: Text(['${mac['group_name']}', if ('${mac['title'] ?? ''}'.isNotEmpty) '${mac['title']}', kisaTarih(mac['match_date'])].join(' · '), maxLines: 2, style: const TextStyle(color: Renk.gri, fontSize: 12.5, fontWeight: FontWeight.w500))),
                  const SizedBox(width: 8),
                  Etiket((etiket.$1, Colors.white, etiket.$3)),
                ]),
                const SizedBox(height: 14),
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  ev ? biz : rakip,
                  SizedBox(
                    width: 116,
                    height: 54,
                    child: Center(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        // Skor her yerde ev sahibi önce yazılır.
                        child: Text(ev ? '${mac['our_score']} - ${mac['their_score']}' : '${mac['their_score']} - ${mac['our_score']}', style: TextStyle(color: etiket.$3 == Renk.gri ? Renk.yazi : etiket.$3, fontSize: 32, letterSpacing: -1, fontWeight: FontWeight.w800)),
                      ),
                    ),
                  ),
                  ev ? rakip : biz,
                ]),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// Birden çok çocuğu olan velide kartın hangi çocuğu göstereceği. Geciken aidatı olan çocukta kırmızı nokta vardır.
class CocukSecici extends StatelessWidget {
  const CocukSecici({super.key, required this.api, required this.cocuklar, required this.secili, required this.sec});
  final Api api;
  final List<Json> cocuklar;
  final String secili;
  final void Function(String) sec;
  @override
  Widget build(BuildContext context) {
    final adlar = [for (final c in cocuklar) '${c['full_name']}'.split(' ').first];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      clipBehavior: Clip.none,
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(children: [
        for (final (i, c) in cocuklar.indexed)
          Builder(builder: (_) {
            final bu = '${c['id']}' == secili;
            final geciken = ((c['overdue'] as num?) ?? 0) > 0;
            // Aynı çocuk iki branştaysa adının yanına grubu yazılır.
            final ad = adlar.where((a) => a == adlar[i]).length > 1 ? '${adlar[i]} · ${c['group_name']}' : adlar[i];
            return Padding(
              padding: const EdgeInsets.only(right: 9),
              child: Semantics(
                selected: bu,
                button: true,
                label: geciken ? '$ad, ${M.gecikenAidat}' : ad,
                excludeSemantics: true,
                child: Material(
                  color: bu ? Renk.ana : Colors.white,
                  shape: StadiumBorder(side: bu ? BorderSide.none : BorderSide(color: Renk.cizgi)),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => sec('${c['id']}'),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(6, 6, 15, 6),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Badge(isLabelVisible: geciken, backgroundColor: Renk.kirmizi, smallSize: 10, child: Avatar(api: api, id: c['id'], ad: '${c['full_name']}', surum: c['photo_v'], boyut: 36)),
                        const SizedBox(width: 9),
                        Text(ad, style: TextStyle(color: bu ? Colors.white : Renk.yazi, fontSize: 13.5, fontWeight: FontWeight.w600)),
                      ]),
                    ),
                  ),
                ),
              ),
            );
          }),
      ]),
    );
  }
}

/// Kulübün sıradaki maçları: yana kayan kartlar, altında hangi kartta olunduğunu gösteren noktalar.
class MacSeridi extends StatefulWidget {
  const MacSeridi({super.key, required this.api, required this.maclar, required this.kulupAdi, required this.ac});
  final Api api;
  final List<Json> maclar;
  final String kulupAdi;
  final void Function(Json) ac;
  @override
  State<MacSeridi> createState() => _MacSeridiState();
}

class _MacSeridiState extends State<MacSeridi> {
  final _kaydirma = ScrollController();
  int _no = 0;

  @override
  void dispose() {
    _kaydirma.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final maclar = widget.maclar;
    final tek = maclar.length == 1;
    const ara = 12.0;
    final en = MediaQuery.sizeOf(context).width - (tek ? 32 : 52);
    return Column(children: [
      NotificationListener<ScrollNotification>(
        onNotification: (n) {
          final sonda = n.metrics.pixels >= n.metrics.maxScrollExtent - 2;
          final no = sonda ? maclar.length - 1 : (n.metrics.pixels / (en + ara)).round().clamp(0, maclar.length - 1);
          if (no != _no) setState(() => _no = no);
          return true;
        },
        child: SingleChildScrollView(
          controller: _kaydirma,
          scrollDirection: Axis.horizontal,
          clipBehavior: Clip.none,
          physics: _KartKartKay(en + ara),
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: IntrinsicHeight(
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (final (i, m) in maclar.indexed) ...[
                if (i > 0) const SizedBox(width: ara),
                SizedBox(width: en, child: BuyukMacKarti(api: widget.api, mac: m, kulupAdi: widget.kulupAdi, onTap: m['own'] == null || jsonEvet(m['own']) ? () => widget.ac(m) : null)),
              ],
            ]),
          ),
        ),
      ),
      if (!tek)
        Padding(
          padding: const EdgeInsets.only(top: 14),
          child: ExcludeSemantics(
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              for (var i = 0; i < maclar.length; i++)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  width: i == _no ? 20 : 7,
                  height: 7,
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  decoration: BoxDecoration(color: i == _no ? Renk.ana : Renk.acik(Renk.ana, 0.72), borderRadius: BorderRadius.circular(4)),
                ),
            ]),
          ),
        ),
    ]);
  }
}

/// Kaydırma bırakılınca en yakın kartın başında durur.
class _KartKartKay extends ScrollPhysics {
  const _KartKartKay(this.adim, {super.parent});
  final double adim;
  @override
  _KartKartKay applyTo(ScrollPhysics? ancestor) => _KartKartKay(adim, parent: buildParent(ancestor));

  @override
  Simulation? createBallisticSimulation(ScrollMetrics position, double velocity) {
    if ((velocity <= 0 && position.pixels <= position.minScrollExtent) || (velocity >= 0 && position.pixels >= position.maxScrollExtent)) return super.createBallisticSimulation(position, velocity);
    final hiz = toleranceFor(position);
    final kart = position.pixels / adim + (velocity < -hiz.velocity ? -0.5 : (velocity > hiz.velocity ? 0.5 : 0));
    final hedef = (kart.roundToDouble() * adim).clamp(position.minScrollExtent, position.maxScrollExtent);
    return hedef == position.pixels ? null : ScrollSpringSimulation(spring, position.pixels, hedef, velocity, tolerance: hiz);
  }

  @override
  bool get allowImplicitScrolling => false;
}

/// Yana kayan haber kartları.
class HaberSeridi extends StatelessWidget {
  const HaberSeridi({super.key, required this.api, required this.haberler, required this.ac});
  final Api api;
  final List<Json> haberler;
  final void Function(Json) ac;
  @override
  Widget build(BuildContext context) {
    final en = MediaQuery.sizeOf(context).width;
    if (haberler.length == 1) return Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: BuyukHaberKarti(api: api, haber: haberler.first, onTap: () => ac(haberler.first)));
    return SizedBox(
      height: 234,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: haberler.length,
        separatorBuilder: (_, __) => const SizedBox(width: 12),
        itemBuilder: (_, i) => SizedBox(width: (en * 0.76).clamp(220, 340).toDouble(), child: BuyukHaberKarti(api: api, haber: haberler[i], onTap: () => ac(haberler[i]))),
      ),
    );
  }
}

/// Yöneticinin veli ya da hoca gözüyle bakma kartı.
class GozKarti extends StatelessWidget {
  const GozKarti({super.key, required this.simge, required this.ad, required this.alt, required this.onTap});
  final IconData simge;
  final String ad;
  final String alt;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Expanded(
        child: DecoratedBox(
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(20), boxShadow: Kart.golge),
          child: Material(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            clipBehavior: Clip.antiAlias,
            child: Ink(
              decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Colors.white, Renk.acik(Renk.ana, 0.8)])),
              child: InkWell(
                onTap: onTap,
                child: Stack(children: [
                  Positioned(right: -14, bottom: -16, child: Icon(simge, size: 88, color: Renk.ana.withValues(alpha: 0.10))),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(15, 15, 12, 16),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      SimgeRozeti(simge, boyut: 42, dolu: true),
                      const SizedBox(height: 13),
                      FittedBox(fit: BoxFit.scaleDown, child: Text(ad, style: const TextStyle(color: Renk.yazi, fontSize: 15, letterSpacing: -0.2, fontWeight: FontWeight.w700))),
                      const SizedBox(height: 2),
                      Text(alt, style: const TextStyle(color: Renk.gri, fontSize: 12.5, height: 1.35)),
                    ]),
                  ),
                ]),
              ),
            ),
          ),
        ),
      );
}
