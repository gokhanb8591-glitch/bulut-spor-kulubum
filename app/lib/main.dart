import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'aidat.dart';
import 'api.dart';
import 'ayarlar.dart';
import 'bildirimler.dart';
import 'brans.dart';
import 'form.dart';
import 'giris.dart';
import 'haberler.dart';
import 'istatistik.dart';
import 'kadro.dart';
import 'maclar.dart';
import 'cocuk.dart';
import 'gelisim.dart';
import 'gorevler.dart';
import 'gunluk.dart';
import 'kazanc.dart';
import 'metinler.dart';
import 'ozet.dart';
import 'paylas.dart';
import 'panel.dart';
import 'takimlar.dart';
import 'takvim.dart';
import 'tema.dart';
import 'yoklamalar.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(const ['Plus Jakarta Sans'], await rootBundle.loadString('assets/fonts/OFL.txt'));
  });
  final api = Api();
  await api.yukle();
  runApp(Uygulama(api: api));
}

Color renkCoz(dynamic v, int yedek) {
  final s = '$v'.replaceAll('#', '');
  final n = s.length == 6 ? int.tryParse(s, radix: 16) : null;
  return Color(n == null ? yedek : 0xFF000000 | n);
}

class Uygulama extends StatefulWidget {
  const Uygulama({super.key, required this.api});
  final Api api;
  @override
  State<Uygulama> createState() => _UygulamaState();
}

class _UygulamaState extends State<Uygulama> {
  late final StreamSubscription<void> _abonelik;
  final _gezgin = GlobalKey<NavigatorState>();
  Color _renk = const Color(Ayarlar.anaRenk);
  int _oturum = 0;

  /// Girişten önce ve çıkıştan sonra, bu telefonda son açılan kulübün rengi kalır.
  void _sonKulupRengi() {
    final k = widget.api.sonKulup;
    if (k.isEmpty) return Renk.varsayilan();
    Renk.kulupRenkleri(renkCoz(k['color_primary'], Ayarlar.anaRenk), renkCoz(k['color_secondary'], Ayarlar.koyuRenk));
  }

  @override
  void initState() {
    super.initState();
    _sonKulupRengi();
    _renk = Renk.ana;
    _abonelik = Api.oturumDegisti.stream.listen((_) {
      _gezgin.currentState?.popUntil((r) => r.isFirst);
      _sonKulupRengi();
      widget.api.kulup = {};
      widget.api.brans = {};
      widget.api.branslar = [];
      widget.api.rol = '';
      _oturum++;
      if (mounted) setState(() => _renk = Renk.ana);
    });
  }

  @override
  void dispose() {
    _abonelik.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: Ayarlar.uygulamaAdi,
      navigatorKey: _gezgin,
      debugShowCheckedModeBanner: false,
      locale: const Locale('tr'),
      supportedLocales: const [Locale('tr')],
      localizationsDelegates: const [GlobalMaterialLocalizations.delegate, GlobalWidgetsLocalizations.delegate, GlobalCupertinoLocalizations.delegate],
      theme: temaOlustur(_renk),
      // Sayfaların üstü açık renktir; saat ve pil simgeleri koyu görünür.
      builder: (_, c) => AnnotatedRegion<SystemUiOverlayStyle>(value: const SystemUiOverlayStyle(statusBarColor: Colors.transparent, statusBarIconBrightness: Brightness.dark, statusBarBrightness: Brightness.light, systemNavigationBarColor: Colors.white, systemNavigationBarIconBrightness: Brightness.dark), child: c!),
      home: widget.api.girisli
          ? Kabuk(key: ValueKey('ana_$_oturum'), api: widget.api, renkDegisti: (c) => setState(() => _renk = c))
          : HesapSecSayfasi(key: const ValueKey('giris'), api: widget.api),
    );
  }
}

class Kabuk extends StatefulWidget {
  const Kabuk({super.key, required this.api, required this.renkDegisti});
  final Api api;
  final void Function(Color) renkDegisti;
  @override
  State<Kabuk> createState() => _KabukState();
}

class _KabukState extends State<Kabuk> {
  Json _ben = {};
  Json _kulup = {};
  bool _mesgul = true;
  String? _hata;
  int _sekme = 0;
  List<String> _sekmeler = [];
  final _gezgin = GlobalKey<NavigatorState>();

  /// İç sayfalar alt menünün üstünde açılır. Aynı sekmeye dokunmak o sekmenin başına döner, başka sekme açık sayfaları kapatır.
  /// Kaydedilmemiş yoklama gibi kapanmayı durduran bir sayfa varsa önce o sorar.
  void _sekmeSec(int i) {
    final gezgin = _gezgin.currentState;
    Route<dynamic>? ust;
    gezgin?.popUntil((r) {
      ust = r;
      return true;
    });
    if (gezgin != null && ust != null && !ust!.isFirst && ust!.popDisposition == RoutePopDisposition.doNotPop) {
      gezgin.maybePop();
      return;
    }
    gezgin?.popUntil((r) => r.isFirst);
    if (i != _sekme) setState(() => _sekme = i);
  }

  void _bransDegis() => _gezgin.currentState?.push(MaterialPageRoute<void>(builder: (_) => BransSecSayfasi(api: widget.api, yenile: _yukle)));

  @override
  void initState() {
    super.initState();
    _yukle();
  }

  Future<void> _yukle() async {
    setState(() {
      _mesgul = true;
      _hata = null;
    });
    try {
      final d = await widget.api.istek('me');
      if (!mounted) return;
      widget.api.brans = jsonHarita(d['sport']);
      widget.api.branslar = jsonSatirlar(d['sports']);
      widget.api.rol = '${jsonHarita(d['user'])['role']}';
      widget.api.kulup = jsonHarita(d['club']);
      Renk.kulupRenkleri(renkCoz(widget.api.kulup['color_primary'], Ayarlar.anaRenk), renkCoz(widget.api.kulup['color_secondary'], Ayarlar.koyuRenk));
      setState(() {
        _ben = jsonHarita(d['user']);
        _kulup = jsonHarita(d['club']);
      });
      widget.renkDegisti(Renk.ana);
      if (!widget.api.onizleme) unawaited(widget.api.sonKulupYaz().catchError((_) {}));
    } catch (e) {
      if (mounted) setState(() => _hata = e.toString());
    } finally {
      if (mounted) setState(() => _mesgul = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final api = widget.api;
    if (_ben.isEmpty) {
      return Scaffold(
        backgroundColor: Renk.zemin,
        body: Center(
          child: _mesgul
              ? const CircularProgressIndicator()
              : Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Text(_hata ?? M.islemOlmadi, textAlign: TextAlign.center, style: const TextStyle(color: Renk.yazi)),
                    const SizedBox(height: 16),
                    FilledButton(onPressed: _yukle, child: const Text(M.yenile)),
                    TextButton(onPressed: () => api.cikis(), child: const Text(M.cikis)),
                  ]),
                ),
        ),
      );
    }
    final rol = '${_ben['role']}';
    final yonetici = rol == 'admin';
    // Eski sunucu bu alanı göndermez; o durumda seçim ekranı açılmaz.
    if (yonetici && _kulup.containsKey('sport_confirmed') && !jsonEvet(_kulup['sport_confirmed'])) return BransSecSayfasi(api: api, yenile: _yukle, ilk: true);
    final saha = yonetici || rol == 'coach';
    const evSekmesi = NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home_rounded), label: M.anaSayfa);
    const takvimSekmesi = NavigationDestination(icon: Icon(Icons.calendar_month_outlined), selectedIcon: Icon(Icons.calendar_month_rounded), label: M.takvim);
    final sekmeler = <(NavigationDestination, Widget)>[
      (evSekmesi, OzetSayfasi(api: api, ben: _ben, kulup: _kulup, sekmeAc: (ad) => _sekmeSec(_sekmeler.indexOf(ad)), bransDegis: saha && api.branslar.length > 1 ? _bransDegis : null)),
      (NavigationDestination(icon: Icon(bransSimgesi('${api.brans['key']}')), label: api.bransMetni('events_label', M.maclar)), MaclarSayfasi(api: api, rol: rol, kulupAdi: '${_kulup['name']}')),
      if (saha) (NavigationDestination(icon: const Icon(Icons.groups_outlined), selectedIcon: const Icon(Icons.groups_rounded), label: api.bransMetni('roster_label', M.kadro)), KadroSayfasi(api: api, yonetici: yonetici)),
      // Yöneticide takvim ana sayfadan ve Yönetim'den, velide ana sayfadan ve Profil'den açılır.
      if (!saha) (NavigationDestination(icon: const Icon(Icons.groups_outlined), selectedIcon: const Icon(Icons.groups_rounded), label: takimBransi(api) ? M.takimlar : M.gruplar), TakimlarSayfasi(api: api, rol: rol)),
      if (!yonetici && rol != 'parent') (takvimSekmesi, TakvimSayfasi(api: api, rol: rol)),
      if (rol == 'parent' || yonetici) (const NavigationDestination(icon: Icon(Icons.payments_outlined), selectedIcon: Icon(Icons.payments_rounded), label: M.aidat), yonetici ? AidatSayfasi(api: api) : VeliAidatSayfasi(api: api)),
      if (yonetici)
        (const NavigationDestination(icon: Icon(Icons.dashboard_customize_outlined), selectedIcon: Icon(Icons.dashboard_customize_rounded), label: M.yonetim), YonetimSayfasi(api: api, kulup: _kulup, yenile: _yukle, sifreDegistir: () => sifreFormu(context, api)))
      else
        (NavigationDestination(icon: Icon(saha ? Icons.menu_rounded : Icons.person_outline_rounded), selectedIcon: Icon(saha ? Icons.menu_rounded : Icons.person_rounded), label: saha ? M.daha : M.profil), DahaSayfasi(api: api, ben: _ben, kulup: _kulup, yenile: _yukle)),
    ];
    _sekmeler = [for (final s in sekmeler) s.$1.label];
    final secili = _sekme >= 0 && _sekme < sekmeler.length ? _sekme : 0;
    return Scaffold(
      body: Column(children: [
        if (api.onizleme) OnizlemeSeridi(ad: '${_ben['full_name']}', bitir: api.onizlemeBitir),
        Expanded(
          child: MediaQuery.removePadding(
            context: context,
            removeTop: api.onizleme,
            child: NavigatorPopHandler(
              onPopWithResult: (_) => _gezgin.currentState?.maybePop(),
              child: Navigator(
                key: _gezgin,
                pages: [_SekmeSayfasi(key: ValueKey('$secili ${api.brans['key']}'), child: sekmeler[secili].$2)],
                onDidRemovePage: (_) {},
              ),
            ),
          ),
        ),
      ]),
      bottomNavigationBar: AltMenu(sekmeler: [for (final s in sekmeler) s.$1], secili: secili, sec: _sekmeSec),
    );
  }
}

/// Alt menüdeki bir sekme; sekmeler arasında geçişte sayfa kaymaz.
class _SekmeSayfasi extends Page<void> {
  const _SekmeSayfasi({required super.key, required this.child});
  final Widget child;
  @override
  Route<void> createRoute(BuildContext context) => PageRouteBuilder<void>(
        settings: this,
        transitionDuration: Duration.zero,
        reverseTransitionDuration: Duration.zero,
        pageBuilder: (c, _, __) => (ModalRoute.of(c)!.settings as _SekmeSayfasi).child,
      );
}

/// Alt menü. Uzun sekme adları (ör. Müsabakalar) dar ekranda küçülür, bölünmez.
class AltMenu extends StatelessWidget {
  const AltMenu({super.key, required this.sekmeler, required this.secili, required this.sec});
  final List<NavigationDestination> sekmeler;
  final int secili;
  final void Function(int) sec;
  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: const BoxDecoration(color: Colors.white, boxShadow: [BoxShadow(color: Color(0x0F101828), blurRadius: 18, offset: Offset(0, -4))]),
        child: Material(
          color: Colors.transparent,
          child: SafeArea(
            top: false,
            child: SizedBox(
              height: 66,
              child: Row(children: [
                for (final (i, s) in sekmeler.indexed)
                  Expanded(
                    child: Semantics(
                      selected: i == secili,
                      button: true,
                      child: InkResponse(
                        onTap: () => sec(i),
                        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            width: 54,
                            height: 32,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(color: i == secili ? Renk.soluk : const Color(0x00FFFFFF), borderRadius: BorderRadius.circular(16)),
                            child: IconTheme(data: IconThemeData(size: 23, color: i == secili ? Renk.ana : Renk.gri), child: i == secili ? s.selectedIcon ?? s.icon : s.icon),
                          ),
                          const SizedBox(height: 4),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: FittedBox(fit: BoxFit.scaleDown, child: Text(s.label, maxLines: 1, style: TextStyle(fontSize: 11, height: 1.2, color: i == secili ? Renk.ana : Renk.gri, fontWeight: i == secili ? FontWeight.w600 : FontWeight.w500))),
                          ),
                        ]),
                      ),
                    ),
                  ),
              ]),
            ),
          ),
        ),
      );
}

Future<void> sifreFormu(BuildContext context, Api api) async {
  final tamam = await formAc(
    context,
    baslik: M.sifreDegistir,
    alanlar: const [Alan('current_password', M.mevcutSifre, tur: AlanTuru.sifre, zorunlu: true), Alan('new_password', M.yeniSifre, tur: AlanTuru.sifre, zorunlu: true)],
    kaydet: (d) => api.istek('users/password', method: 'POST', govde: d),
  );
  if (tamam && context.mounted) bilgiGoster(context, M.sifreDegisti);
}

/// Hocada Daha, veli ve sporcuda Profil sekmesi.
class DahaSayfasi extends StatelessWidget {
  const DahaSayfasi({super.key, required this.api, required this.ben, required this.kulup, required this.yenile});
  final Api api;
  final Json ben;
  final Json kulup;
  final Future<void> Function() yenile;

  void _ac(BuildContext context, Widget sayfa) {
    Navigator.push(context, MaterialPageRoute<void>(builder: (_) => sayfa)).then((_) => yenile());
  }

  Widget _satir(IconData simge, String baslik, VoidCallback ac, {String? alt, Color? renk}) {
    return InkWell(
      onTap: ac,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
        child: Row(children: [
          SimgeRozeti(simge, boyut: 38, renk: renk),
          const SizedBox(width: 14),
          Expanded(child: Text(baslik, style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w500, color: renk ?? Renk.yazi))),
          if (alt != null) Text(alt, style: const TextStyle(color: Renk.gri, fontSize: 13)),
          const SizedBox(width: 4),
          const Icon(Icons.chevron_right_rounded, color: Color(0xFFB4BBC7), size: 22),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final rol = '${ben['role']}';
    final hoca = rol == 'coach';
    final telefon = '${kulup['contact_phone'] ?? ''}';
    return Column(children: [
      UstBolum(brans: '${api.brans['key'] ?? ''}', child: SayfaBasligi(hoca ? M.daha : M.profil)),
      Expanded(
        child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 32), children: [
          RenkliKart(
            brans: '${api.brans['key'] ?? ''}',
            child: Row(children: [
              Container(
                width: 60,
                height: 60,
                alignment: Alignment.center,
                decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                child: Text(basHarfler('${ben['full_name']}'), style: TextStyle(color: Renk.ana, fontSize: 20, fontWeight: FontWeight.w700)),
              ),
              const SizedBox(width: 15),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${ben['full_name']}', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 19, height: 1.2, letterSpacing: -0.4, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 3),
                  Text([M.roller[rol] ?? rol, if ('${ben['username'] ?? ''}'.isNotEmpty) '${ben['username']}' else if ('${ben['phone'] ?? ''}'.isNotEmpty) '${ben['phone']}'].join(' · '), style: const TextStyle(color: Renk.panelYazi, fontSize: 13, fontWeight: FontWeight.w500)),
                  Text('${kulup['name']}', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Renk.panelYazi, fontSize: 13)),
                ]),
              ),
            ]),
          ),
          if (rol == 'parent') _Cocuklarim(api: api, ac: (s) => _ac(context, s)),
          const Baslik(M.uygulama),
          ListeKarti(girinti: 66, satirlar: [
            _satir(Icons.calendar_month_outlined, M.takvim, () => _ac(context, TakvimSayfasi(api: api, rol: rol))),
            _satir(Icons.newspaper_rounded, M.haberler, () => _ac(context, HaberlerSayfasi(api: api, rol: rol))),
            _satir(Icons.notifications_none_rounded, M.bildirimler, () => _ac(context, BildirimlerSayfasi(api: api, rol: rol))),
            if (!hoca) _satir(Icons.forum_outlined, M.asistan, () => _ac(context, asistanSayfasi(api)), alt: M.asistanAlt),
            if (rol == 'parent') _satir(Icons.directions_car_outlined, M.birlikteGidelim, () => _ac(context, YolGrubuSayfasi(api: api)), alt: M.birlikteGidelimAlt),
            if (hoca) _satir(Icons.style_outlined, M.oyuncuKartlari, () => _ac(context, KartlarSayfasi(api: api)), alt: M.oyuncuKartlariAlt),
            if (hoca) _satir(Icons.home_work_outlined, M.evdeGorevler, () => _ac(context, HocaGorevleriSayfasi(api: api))),
            if (hoca) _satir(Icons.leaderboard_outlined, M.kulupLigi, () => _ac(context, LigSayfasi(api: api))),
            if (hoca) _satir(Icons.school_outlined, M.sinavDonemi, () => _ac(context, SinavOnaySayfasi(api: api))),
            if (rol == 'parent') _satir(Icons.card_giftcard_rounded, M.arkadasGetir, () => _ac(context, DavetSayfasi(api: api)), alt: M.arkadasGetirAlt),
            if (rol == 'parent') _satir(Icons.payments_outlined, M.aidat, () => _ac(context, VeliAidatSayfasi(api: api))),
            if (hoca) _satir(Icons.fact_check_outlined, M.yoklamalar, () => _ac(context, YoklamalarSayfasi(api: api, yonetici: false))),
            if (hoca) _satir(Icons.insights_rounded, M.istatistik, () => _ac(context, IstatistikSayfasi(api: api, yonetici: false))),
          ]),
          if (!hoca && telefon.isNotEmpty) ...[
            const Baslik(M.kulubeUlas),
            ListeKarti(girinti: 66, satirlar: [
              _satir(Icons.call_outlined, M.kulubuAra, () => telefonAc(context, telefon), alt: telefon),
              _satir(Icons.chat_outlined, M.kulubeWhatsapp, () => whatsappAc(context, telefon)),
            ]),
          ],
          if (!api.onizleme) ...[
            const Baslik(M.hesap),
            ListeKarti(girinti: 66, satirlar: [
              _satir(Icons.lock_outline_rounded, M.sifreDegistir, () => sifreFormu(context, api)),
              _satir(Icons.logout_rounded, M.cikis, () => api.cikis(), renk: Renk.kirmizi),
            ]),
          ],
        ]),
      ),
    ]);
  }
}

/// Profildeki çocuk listesi; dokununca çocuğun bütün bilgileri açılır.
class _Cocuklarim extends StatefulWidget {
  const _Cocuklarim({required this.api, required this.ac});
  final Api api;
  final void Function(Widget) ac;
  @override
  State<_Cocuklarim> createState() => _CocuklarimState();
}

class _CocuklarimState extends State<_Cocuklarim> with Yukleyici {
  @override
  Future<Json> getir() => widget.api.istek('athletes');

  Future<void> _ekle() async {
    if (await cocukEkle(context, widget.api) && mounted) await yukle();
  }

  @override
  Widget build(BuildContext context) {
    final cocuklar = jsonSatirlar(veri['rows']);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const Baslik(M.cocuklarim),
      ListeKarti(girinti: 74, satirlar: [
        if (!widget.api.onizleme)
          InkWell(
            onTap: _ekle,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
              child: Row(children: [
                const SimgeRozeti(Icons.person_add_alt_1_rounded, boyut: 46),
                const SizedBox(width: 14),
                const Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(M.cocukEkle, style: TextStyle(color: Renk.yazi, fontSize: 15, fontWeight: FontWeight.w600)),
                    SizedBox(height: 2),
                    Text(M.cocukEkleAlt, style: TextStyle(color: Renk.gri, fontSize: 12.5, height: 1.35)),
                  ]),
                ),
              ]),
            ),
          ),
        for (final c in cocuklar)
          InkWell(
            onTap: () => widget.ac(SporcuDetaySayfasi(api: widget.api, sporcu: c, yonetici: false, fotoYukleyebilir: false)),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
              child: Row(children: [
                Avatar(api: widget.api, id: c['id'], ad: '${c['full_name']}', surum: c['photo_v'], boyut: 46),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${c['full_name']}', style: const TextStyle(color: Renk.yazi, fontSize: 15, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 2),
                    Text(jsonEvet(c['is_active']) ? ['${c['group_name']}', if ('${c['position'] ?? ''}'.isNotEmpty) '${c['position']}'].join(' · ') : M.pasif, style: const TextStyle(color: Renk.gri, fontSize: 12.5)),
                  ]),
                ),
                const Icon(Icons.chevron_right_rounded, color: Color(0xFFB4BBC7), size: 22),
              ]),
            ),
          ),
      ]),
    ]);
  }
}

/// Yönetici başkasının ekranına bakarken en üstte duran şerit.
class OnizlemeSeridi extends StatelessWidget {
  const OnizlemeSeridi({super.key, required this.ad, required this.bitir});
  final String ad;
  final VoidCallback bitir;
  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: Material(
          color: Renk.yazi,
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
              child: Row(children: [
                const Icon(Icons.visibility_outlined, color: Colors.white, size: 18),
                const SizedBox(width: 8),
                Expanded(child: Text(M.onizlemede(ad), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w500))),
                TextButton(onPressed: bitir, style: TextButton.styleFrom(foregroundColor: Colors.white), child: const Text(M.yoneticiyeDon, style: TextStyle(decoration: TextDecoration.underline, decorationColor: Colors.white))),
              ]),
            ),
          ),
        ),
      );
}
