import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'api.dart';
import 'ayarlar.dart';
import 'form.dart';
import 'metinler.dart';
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
      theme: ThemeData(colorScheme: ColorScheme.fromSeed(seedColor: _renk), useMaterial3: true),
      home: widget.api.girisli
          ? AnaSayfa(key: const ValueKey('ana'), api: widget.api, renkDegisti: (c) => setState(() => _renk = c))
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
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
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

class AnaSayfa extends StatefulWidget {
  const AnaSayfa({super.key, required this.api, required this.renkDegisti});
  final Api api;
  final void Function(Color) renkDegisti;
  @override
  State<AnaSayfa> createState() => _AnaSayfaState();
}

class _AnaSayfaState extends State<AnaSayfa> {
  Json _ben = {};
  Json _kulup = {};
  bool _mesgul = true;
  String? _hata;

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

  void _ac(Widget sayfa) {
    Navigator.push(context, MaterialPageRoute<void>(builder: (_) => sayfa)).then((_) {
      if (mounted) _yukle();
    });
  }

  Future<void> _sifreDegistir() async {
    final tamam = await formAc(
      context,
      baslik: M.sifreDegistir,
      alanlar: const [Alan('current_password', M.mevcutSifre, tur: AlanTuru.sifre, zorunlu: true), Alan('new_password', M.yeniSifre, tur: AlanTuru.sifre, zorunlu: true)],
      kaydet: (d) => widget.api.istek('users/password', method: 'POST', govde: d),
    );
    if (tamam && mounted) bilgiGoster(context, M.sifreDegisti);
  }

  Widget _kart(IconData simge, String baslik, VoidCallback ac) {
    return Card(child: ListTile(leading: Icon(simge), title: Text(baslik), trailing: const Icon(Icons.chevron_right), onTap: ac));
  }

  @override
  Widget build(BuildContext context) {
    final api = widget.api;
    final rol = '${_ben['role'] ?? ''}';
    final yonetici = rol == 'admin';
    return Scaffold(
      appBar: AppBar(title: Text(_kulup['name'] == null ? Ayarlar.uygulamaAdi : '${_kulup['name']}'), actions: [IconButton(onPressed: _mesgul ? null : _yukle, icon: const Icon(Icons.refresh), tooltip: M.yenile)]),
      body: ListView(padding: const EdgeInsets.all(12), children: [
        if (_mesgul) const LinearProgressIndicator(),
        if (_hata != null) Padding(padding: const EdgeInsets.all(12), child: Text(_hata!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
        if (_ben.isNotEmpty) ListTile(leading: const CircleAvatar(child: Icon(Icons.person)), title: Text('${_ben['full_name']}'), subtitle: Text(M.roller[rol] ?? rol)),
        if (yonetici || rol == 'coach') _kart(Icons.fact_check_outlined, M.yoklama, () => _ac(IdmanlarSayfasi(api: api, yonetici: yonetici))),
        if (yonetici) _kart(Icons.rule, M.duzeltmeler, () => _ac(DuzeltmelerSayfasi(api: api))),
        if (yonetici || rol == 'coach') _kart(Icons.groups_outlined, M.sporcular, () => _ac(SporcularSayfasi(api: api, yonetici: yonetici))),
        if (rol == 'parent') _kart(Icons.family_restroom, M.cocuklarim, () => _ac(SporcularSayfasi(api: api, yonetici: false, veli: true))),
        if (yonetici) ...[
          _kart(Icons.badge_outlined, M.uyeler, () => _ac(UyelerSayfasi(api: api))),
          _kart(Icons.category_outlined, M.gruplar, () => _ac(GruplarSayfasi(api: api))),
          _kart(Icons.place_outlined, M.sahalar, () => _ac(SahalarSayfasi(api: api))),
          _kart(Icons.schedule, M.idmanSaatleri, () => _ac(SaatlerSayfasi(api: api))),
          _kart(Icons.settings_outlined, M.kulupAyarlari, () => _ac(KulupAyarSayfasi(api: api, kulup: _kulup))),
        ],
        const Divider(),
        _kart(Icons.password, M.sifreDegistir, _sifreDegistir),
        _kart(Icons.logout, M.cikis, () => api.cikis()),
      ]),
    );
  }
}
