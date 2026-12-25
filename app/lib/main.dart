import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'api.dart';
import 'ayarlar.dart';
import 'form.dart';
import 'haberler.dart';
import 'kadro.dart';
import 'maclar.dart';
import 'metinler.dart';
import 'ozet.dart';
import 'tema.dart';
import 'yonetim.dart';
import 'yoklama.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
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

  @override
  void initState() {
    super.initState();
    _abonelik = Api.oturumDegisti.stream.listen((_) {
      _gezgin.currentState?.popUntil((r) => r.isFirst);
      if (mounted) setState(() => _renk = const Color(Ayarlar.anaRenk));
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
      home: widget.api.girisli
          ? Kabuk(key: const ValueKey('ana'), api: widget.api, renkDegisti: (c) => setState(() => _renk = c))
          : GirisSayfasi(key: const ValueKey('giris'), api: widget.api),
    );
  }
}

class GirisSayfasi extends StatefulWidget {
  const GirisSayfasi({super.key, required this.api});
  final Api api;
  @override
  State<GirisSayfasi> createState() => _GirisSayfasiState();
}

class _GirisSayfasiState extends State<GirisSayfasi> {
  final _kod = TextEditingController();
  final _telefon = TextEditingController();
  final _sifre = TextEditingController();
  bool _mesgul = false;
  String? _hata;

  @override
  void dispose() {
    _kod.dispose();
    _telefon.dispose();
    _sifre.dispose();
    super.dispose();
  }

  Future<void> _gir() async {
    setState(() {
      _mesgul = true;
      _hata = null;
    });
    try {
      await widget.api.giris(_kod.text, _telefon.text, _sifre.text);
    } catch (e) {
      if (mounted) {
        setState(() {
          _mesgul = false;
          _hata = e.toString();
        });
      }
    }
  }

  Future<void> _sunucu() async {
    await formAc(
      context,
      baslik: M.sunucuAyari,
      alanlar: const [Alan('adres', M.sunucuAdresi, zorunlu: true)],
      ilk: {'adres': widget.api.sunucu},
      kaydet: (d) => widget.api.sunucuAyarla('${d['adres']}'),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Renk.lacivert,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Container(
              constraints: const BoxConstraints(maxWidth: 420),
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(28)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Center(child: ClipRRect(borderRadius: BorderRadius.circular(24), child: Image.asset('assets/logo.png', width: 112, height: 112))),
                const SizedBox(height: 16),
                Text(Ayarlar.uygulamaAdi, textAlign: TextAlign.center, style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold, color: const Color(Ayarlar.koyuRenk))),
                const SizedBox(height: 24),
                TextField(controller: _kod, autocorrect: false, decoration: const InputDecoration(labelText: M.kulupKodu, prefixIcon: Icon(Icons.shield_outlined))),
                const SizedBox(height: 8),
                TextField(controller: _telefon, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: M.telefon, prefixIcon: Icon(Icons.phone))),
                const SizedBox(height: 8),
                TextField(controller: _sifre, obscureText: true, onSubmitted: (_) => _gir(), decoration: const InputDecoration(labelText: M.sifre, prefixIcon: Icon(Icons.lock_outline))),
                if (_hata != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(_hata!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
                const SizedBox(height: 20),
                FilledButton(onPressed: _mesgul ? null : _gir, child: Padding(padding: const EdgeInsets.all(12), child: Text(_mesgul ? '…' : M.girisYap))),
                TextButton(onPressed: _mesgul ? null : _sunucu, child: const Text(M.sunucuAyari)),
              ]),
            ),
          ),
        ),
      ),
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
      setState(() {
        _ben = jsonHarita(d['user']);
        _kulup = jsonHarita(d['club']);
      });
      widget.renkDegisti(renkCoz(_kulup['color_primary'], Ayarlar.anaRenk));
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
        backgroundColor: Renk.lacivert,
        body: Center(
          child: _mesgul
              ? const CircularProgressIndicator(color: Colors.white)
              : Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Text(_hata ?? M.islemOlmadi, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white)),
                    const SizedBox(height: 16),
                    FilledButton(onPressed: _yukle, child: const Text(M.yenile)),
                    TextButton(onPressed: () => api.cikis(), child: const Text(M.cikis, style: TextStyle(color: Colors.white))),
                  ]),
                ),
        ),
      );
    }
    final rol = '${_ben['role']}';
    final yonetici = rol == 'admin';
    final saha = yonetici || rol == 'coach';
    final sayfalar = <Widget>[
      OzetSayfasi(api: api, ben: _ben, kulup: _kulup),
      if (saha) IdmanlarSayfasi(api: api, yonetici: yonetici),
      if (saha) KadroSayfasi(api: api, yonetici: yonetici),
      MaclarSayfasi(api: api, rol: rol, kulupAdi: '${_kulup['name']}'),
      if (!saha) HaberlerSayfasi(api: api, rol: rol),
      DahaSayfasi(api: api, ben: _ben, kulup: _kulup, yenile: _yukle),
    ];
    final hedefler = <NavigationDestination>[
      const NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: M.anaSayfa),
      if (saha) const NavigationDestination(icon: Icon(Icons.fact_check_outlined), selectedIcon: Icon(Icons.fact_check), label: M.yoklamaKisa),
      if (saha) NavigationDestination(icon: const Icon(Icons.groups_outlined), selectedIcon: const Icon(Icons.groups), label: api.bransMetni('roster_label', M.kadro)),
      NavigationDestination(icon: Icon(bransSimgesi('${api.brans['key']}')), label: api.bransMetni('events_label', M.maclar)),
      if (!saha) const NavigationDestination(icon: Icon(Icons.newspaper_outlined), selectedIcon: Icon(Icons.newspaper), label: M.haberler),
      const NavigationDestination(icon: Icon(Icons.menu), label: M.daha),
    ];
    final secili = _sekme < sayfalar.length ? _sekme : 0;
    return Scaffold(
      body: KeyedSubtree(key: ValueKey(secili), child: sayfalar[secili]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: secili,
        backgroundColor: Colors.white,
        indicatorColor: const Color(0xFFD9ECF8),
        onDestinationSelected: (i) => setState(() => _sekme = i),
        destinations: hedefler,
      ),
    );
  }
}

class DahaSayfasi extends StatelessWidget {
  const DahaSayfasi({super.key, required this.api, required this.ben, required this.kulup, required this.yenile});
  final Api api;
  final Json ben;
  final Json kulup;
  final Future<void> Function() yenile;

  void _ac(BuildContext context, Widget sayfa) {
    Navigator.push(context, MaterialPageRoute<void>(builder: (_) => sayfa)).then((_) => yenile());
  }

  Widget _satir(IconData simge, String baslik, VoidCallback ac) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Kart(
        onTap: ac,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        child: Row(children: [
          Container(width: 40, height: 40, decoration: BoxDecoration(color: const Color(0xFFE8F1FA), borderRadius: BorderRadius.circular(12)), child: Icon(simge, color: Renk.mavi)),
          const SizedBox(width: 12),
          Expanded(child: Text(baslik, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: Renk.lacivert))),
          const Icon(Icons.chevron_right, color: Renk.gri),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final rol = '${ben['role']}';
    final yonetici = rol == 'admin';
    return Column(children: [
      UstBolum(
        brans: '${api.brans['key'] ?? ''}',
        child: Row(children: [
          Avatar(api: api, id: 0, ad: '${ben['full_name']}', boyut: 52),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${ben['full_name']}', style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800)),
              Text('${M.roller[rol] ?? rol} · ${kulup['name']} · ${api.bransMetni('label', '')}', style: const TextStyle(color: Renk.acikMavi, fontSize: 13)),
            ]),
          ),
        ]),
      ),
      Expanded(
        child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
          if (yonetici || rol == 'coach') ...[const SizedBox(height: 14), _satir(Icons.newspaper, M.haberler, () => _ac(context, HaberlerSayfasi(api: api, rol: rol)))],
          if (yonetici) ...[
            const Baslik(M.yonetim),
            _satir(Icons.rule, M.duzeltmeler, () => _ac(context, DuzeltmelerSayfasi(api: api))),
            _satir(Icons.badge_outlined, M.uyeler, () => _ac(context, UyelerSayfasi(api: api))),
            _satir(Icons.category_outlined, M.gruplar, () => _ac(context, GruplarSayfasi(api: api))),
            _satir(Icons.place_outlined, M.sahalar, () => _ac(context, SahalarSayfasi(api: api))),
            _satir(Icons.schedule, M.idmanSaatleri, () => _ac(context, SaatlerSayfasi(api: api))),
            _satir(Icons.settings_outlined, M.kulupAyarlari, () => _ac(context, KulupAyarSayfasi(api: api, kulup: kulup))),
          ],
          const Baslik(M.hesap),
          _satir(Icons.password, M.sifreDegistir, () async {
            final tamam = await formAc(
              context,
              baslik: M.sifreDegistir,
              alanlar: const [Alan('current_password', M.mevcutSifre, tur: AlanTuru.sifre, zorunlu: true), Alan('new_password', M.yeniSifre, tur: AlanTuru.sifre, zorunlu: true)],
              kaydet: (d) => api.istek('users/password', method: 'POST', govde: d),
            );
            if (tamam && context.mounted) bilgiGoster(context, M.sifreDegisti);
          }),
          _satir(Icons.logout, M.cikis, () => api.cikis()),
        ]),
      ),
    ]);
  }
}
