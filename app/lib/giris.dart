import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import 'api.dart';
import 'ayarlar.dart';
import 'deneme.dart';
import 'form.dart';
import 'kod.dart';
import 'metinler.dart';
import 'tema.dart';

/// Giriş ekranlarının renkli üst bölümü. [simge] boşsa uygulamanın logosu görünür.
class GirisUstu extends StatelessWidget {
  const GirisUstu({super.key, required this.baslik, required this.alt, this.simge, this.yukseklik = 236, this.logo});
  final String baslik;
  final String alt;
  final IconData? simge;
  final double yukseklik;

  /// Kulübün logosu; yoksa uygulamanın kendi logosu görünür.
  final Uint8List? logo;
  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: BoxConstraints(minHeight: yukseklik),
      decoration: BoxDecoration(borderRadius: const BorderRadius.vertical(bottom: Radius.circular(36)), gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: Renk.gecis)),
      child: CustomPaint(
        painter: BransDeseni('football'),
        child: SafeArea(
          bottom: false,
          child: Stack(children: [
            if (Navigator.canPop(context)) Positioned(left: 6, top: 6, child: IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.arrow_back_rounded, color: Colors.white), tooltip: M.geri)),
            Center(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 30, 24, 26),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Container(
                    width: simge == null ? 104 : 76,
                    height: simge == null ? 104 : 76,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(simge == null ? 28 : 24), boxShadow: const [BoxShadow(color: Color(0x33101828), blurRadius: 24, offset: Offset(0, 10))]),
                    child: simge == null && logo != null ? Image.memory(logo!, width: 80, height: 80, fit: BoxFit.contain, gaplessPlayback: true, errorBuilder: (_, __, ___) => Image.asset('assets/logo.png', width: 84, height: 84)) : simge == null ? Image.asset('assets/logo.png', width: 84, height: 84) : Icon(simge, color: Renk.ana, size: 38),
                  ),
                  const SizedBox(height: 16),
                  Text(baslik, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 23, letterSpacing: -0.5, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  Text(alt, textAlign: TextAlign.center, style: const TextStyle(color: Renk.panelYazi, fontSize: 13.5, height: 1.4)),
                ]),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Uygulama ilk açılınca: kulüp yönetimi, veli ya da sporcu.
class HesapSecSayfasi extends StatelessWidget {
  const HesapSecSayfasi({super.key, required this.api});
  final Api api;

  Future<void> _sunucu(BuildContext context) => formAc(
        context,
        baslik: M.sunucuAyari,
        alanlar: const [Alan('adres', M.sunucuAdresi, zorunlu: true)],
        ilk: {'adres': api.sunucu},
        kaydet: (d) => api.sunucuAyarla('${d['adres']}'),
      );

  Uint8List? _logo() {
    try {
      final l = api.sonKulup['logo'];
      return l is String ? base64Decode(l) : null;
    } catch (_) {
      return null;
    }
  }

  Widget _kart(BuildContext context, IconData simge, String ad, String alt, Widget sayfa) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Kart(
          padding: const EdgeInsets.fromLTRB(16, 18, 12, 18),
          onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => sayfa)),
          child: Row(children: [
            SimgeRozeti(simge, boyut: 54, dolu: true),
            const SizedBox(width: 16),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(ad, style: const TextStyle(color: Renk.yazi, fontSize: 16.5, letterSpacing: -0.3, fontWeight: FontWeight.w700)),
                const SizedBox(height: 3),
                Text(alt, style: const TextStyle(color: Renk.gri, fontSize: 13, height: 1.35)),
              ]),
            ),
            const Icon(Icons.chevron_right_rounded, color: Color(0xFFB4BBC7)),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: Renk.zemin,
        body: ListView(padding: EdgeInsets.zero, children: [
          GirisUstu(baslik: '${api.sonKulup['name'] ?? Ayarlar.uygulamaAdi}', alt: M.hesapSec, yukseklik: 300, logo: _logo()),
          Center(
            child: Container(
              constraints: const BoxConstraints(maxWidth: 480),
              padding: const EdgeInsets.fromLTRB(20, 28, 20, 16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                _kart(context, Icons.shield_rounded, M.yonetimHesabi, M.yonetimHesabiAlt, GirisSayfasi(api: api)),
                _kart(context, Icons.family_restroom_rounded, M.veliHesabi, M.veliHesabiAlt, UyeGirisSayfasi(api: api, sporcu: false)),
                _kart(context, Icons.directions_run_rounded, M.sporcuHesabi, M.sporcuHesabiAlt, UyeGirisSayfasi(api: api, sporcu: true)),
                _kart(context, Icons.emoji_people_rounded, M.denemeIdmani, M.denemeIdmaniAlt, Ayarlar.kulupKodu.isEmpty ? DenemeKulupSayfasi(api: api) : DenemeFormSayfasi(api: api, kod: Ayarlar.kulupKodu)),
                if (Ayarlar.kulupKodu.isEmpty) TextButton(onPressed: () => _sunucu(context), child: const Text(M.sunucuAyari, style: TextStyle(color: Renk.gri))),
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}

/// QR kodu okutur; içindeki kodu döner.
Future<String?> qrOkut(BuildContext context) => Navigator.of(context, rootNavigator: true).push<String>(MaterialPageRoute(builder: (_) => const _QrSayfasi()));

class _QrSayfasi extends StatefulWidget {
  const _QrSayfasi();
  @override
  State<_QrSayfasi> createState() => _QrSayfasiState();
}

class _QrSayfasiState extends State<_QrSayfasi> {
  bool _bitti = false;

  void _okundu(BarcodeCapture c) {
    for (final b in c.barcodes) {
      final kod = kodBul(b.rawValue ?? '');
      if (_bitti || !RegExp(r'^[A-Z0-9]{4}-[A-Z0-9]{4}$').hasMatch(kod)) continue;
      _bitti = true;
      Navigator.pop(context, kod);
      return;
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(title: const Text(M.qrOkut)),
        body: Stack(fit: StackFit.expand, children: [
          MobileScanner(
            onDetect: _okundu,
            errorBuilder: (_, __) => const Center(child: Padding(padding: EdgeInsets.all(32), child: Text(M.kameraYok, textAlign: TextAlign.center, style: TextStyle(color: Colors.white, height: 1.5)))),
          ),
          IgnorePointer(child: Center(child: Container(width: 240, height: 240, decoration: BoxDecoration(border: Border.all(color: Colors.white, width: 3), borderRadius: BorderRadius.circular(28))))),
          const Positioned(left: 24, right: 24, bottom: 48, child: SafeArea(child: Text(M.qrTut, textAlign: TextAlign.center, style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600, height: 1.4)))),
        ]),
      );
}

/// Kod yazma kutusu ve yanında QR okutma.
class KodKutusu extends StatelessWidget {
  const KodKutusu({super.key, required this.kutu, required this.tamam});
  final TextEditingController kutu;
  final VoidCallback tamam;
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        TextField(
          controller: kutu,
          autocorrect: false,
          textCapitalization: TextCapitalization.characters,
          onSubmitted: (_) => tamam(),
          style: const TextStyle(fontSize: 20, letterSpacing: 2, fontWeight: FontWeight.w600),
          decoration: const InputDecoration(labelText: M.kodYaz, hintText: 'K7QM-4TXP', prefixIcon: Icon(Icons.vpn_key_outlined, size: 21)),
        ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(minimumSize: const Size(64, 50)),
          onPressed: () async {
            final kod = await qrOkut(context);
            if (kod == null) return;
            kutu.text = kod;
            tamam();
          },
          icon: const Icon(Icons.qr_code_scanner_rounded, size: 21),
          label: const Text(M.qrOkut),
        ),
      ]);
}

enum _Adim { kod, bilgi, onay }

/// Veli ve sporcunun kodla kaydı, aynı kodla hesabını geri alması ve kullanıcı adıyla girişi.
class UyeGirisSayfasi extends StatefulWidget {
  const UyeGirisSayfasi({super.key, required this.api, required this.sporcu});
  final Api api;
  final bool sporcu;
  @override
  State<UyeGirisSayfasi> createState() => _UyeGirisSayfasiState();
}

class _UyeGirisSayfasiState extends State<UyeGirisSayfasi> {
  final _k = {for (final a in const ['kod', 'ad', 'telefon', 'eposta', 'kullanici', 'sifre', 'tekrar', 'veli', 'pin', 'girisAd', 'girisSifre']) a: TextEditingController()};
  late bool _sporcu = widget.sporcu;
  int _sekme = 0;
  _Adim _adim = _Adim.kod;
  Json _kim = {};
  bool _dogrulandi = false;
  String _jeton = '';
  String _posta = '';
  bool _mesgul = false;
  String? _hata;

  bool get _kullanilmis => jsonEvet(_kim['used']);
  String _y(String a) => _k[a]!.text.trim();

  @override
  void initState() {
    super.initState();
    widget.api.sonKullanici().then((ad) {
      if (!mounted || ad.isEmpty || _adim != _Adim.kod || _y('kod').isNotEmpty) return;
      _k['girisAd']!.text = ad;
      setState(() => _sekme = 1);
    }).catchError((_) {});
  }

  @override
  void dispose() {
    for (final c in _k.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _yap(Future<void> Function() is_) async {
    if (_mesgul) return;
    setState(() {
      _mesgul = true;
      _hata = null;
    });
    try {
      await is_();
    } on ApiHatasi catch (e) {
      if (mounted) setState(() => _hata = e.durum == 404 ? M.sunucuEski : e.mesaj);
    } catch (e) {
      if (mounted) setState(() => _hata = e.toString());
    } finally {
      if (mounted) setState(() => _mesgul = false);
    }
  }

  void _sifreDenetle() {
    if (_k['sifre']!.text.length < 8) throw const ApiHatasi(M.sifreKisa);
    if (_k['sifre']!.text != _k['tekrar']!.text) throw const ApiHatasi(M.sifreFarkli);
  }

  void _bos(Map<String, String> alanlar) {
    for (final e in alanlar.entries) {
      if (_y(e.key).isEmpty) throw ApiHatasi('${e.value}: ${M.zorunlu}');
    }
  }

  Future<void> _kodSor() => _yap(() async {
        final kod = kodBul(_y('kod'));
        final k = await widget.api.uyeKoduSor(kod);
        if (!mounted) return;
        // Yöneticinin kişiye verdiği tek kullanımlık giriş kodu.
        if (k['kind'] == 'login') {
          await Navigator.push(context, MaterialPageRoute<void>(builder: (_) => KodlaGirSayfasi(api: widget.api, kod: kod)));
          return;
        }
        setState(() {
          _k['kod']!.text = kod;
          _kim = k;
          // Kod kimin olduğunu söyler; yanlış kutudan girilse de doğru ekran açılır.
          _sporcu = k['kind'] == 'athlete';
          _dogrulandi = false;
          _adim = _Adim.bilgi;
        });
      });

  Future<void> _basla({bool yeniden = false}) => _yap(() async {
        final govde = <String, dynamic>{'code': _y('kod')};
        if (_sporcu) {
          _bos({'veli': M.ebeveynTelefonu});
          govde['parent_phone'] = _y('veli');
          if (_dogrulandi) {
            _bos({'kullanici': M.kullaniciAdi});
            _sifreDenetle();
            govde.addAll({'username': _y('kullanici'), 'password': _k['sifre']!.text, 'phone': _y('telefon')});
          }
        } else if (!_kullanilmis) {
          _bos({'ad': M.adSoyad, 'telefon': M.telefon, 'eposta': M.eposta, 'kullanici': M.kullaniciAdi});
          _sifreDenetle();
          govde.addAll({'full_name': _y('ad'), 'phone': _y('telefon'), 'email': _y('eposta'), 'username': _y('kullanici'), 'password': _k['sifre']!.text});
        }
        final r = await widget.api.uyeKoduBasla(govde);
        if (!mounted || r['auth'] != null) return;
        setState(() {
          if (jsonEvet(r['verified'])) {
            _dogrulandi = true;
          } else {
            _jeton = '${r['token']}';
            _posta = '${r['email_hint']}';
            _k['pin']!.clear();
            _adim = _Adim.onay;
          }
        });
        if (yeniden) bilgiGoster(context, M.yenidenGitti);
      });

  Future<void> _bitir() => _yap(() async {
        _bos({'pin': M.dogrulamaKodu});
        if (_kullanilmis) _sifreDenetle();
        await widget.api.uyeKoduBitir({'token': _jeton, 'pin': _y('pin'), if (_kullanilmis) 'password': _k['sifre']!.text});
      });

  Future<void> _gir() => _yap(() async {
        _bos({'girisAd': M.kullaniciAdi, 'girisSifre': M.sifre});
        await widget.api.kullaniciGiris(_y('girisAd'), _k['girisSifre']!.text);
      });

  void _geri() => setState(() {
        _hata = null;
        if (_adim == _Adim.onay) {
          _adim = _Adim.bilgi;
        } else {
          _adim = _Adim.kod;
          _kim = {};
        }
      });

  Widget _alan(String ad, String etiket, IconData simge, {TextInputType? tur, bool gizli = false, VoidCallback? tamam, Iterable<String>? oneri}) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextField(
          controller: _k[ad],
          obscureText: gizli,
          keyboardType: tur,
          autocorrect: false,
          autofillHints: oneri,
          textCapitalization: ad == 'ad' ? TextCapitalization.words : TextCapitalization.none,
          onSubmitted: tamam == null ? null : (_) => tamam(),
          decoration: InputDecoration(labelText: etiket, prefixIcon: Icon(simge, size: 21)),
        ),
      );

  Widget _yazi(String s) => Padding(padding: const EdgeInsets.only(bottom: 16), child: Text(s, style: const TextStyle(color: Renk.gri, height: 1.45)));
  Widget _dugme(String ad, VoidCallback f) => Padding(padding: const EdgeInsets.only(top: 8), child: FilledButton(style: FilledButton.styleFrom(minimumSize: const Size(64, 54)), onPressed: _mesgul ? null : f, child: Text(_mesgul ? '…' : ad)));
  List<Widget> _sifreler() => [
        _alan('sifre', M.sifreBelirle, Icons.lock_outline_rounded, gizli: true),
        _alan('tekrar', M.sifreTekrar, Icons.lock_outline_rounded, gizli: true),
      ];

  /// Kodun ait olduğu çocuk: yanlış kod burada fark edilir.
  Widget _cocukKarti() => Padding(
        padding: const EdgeInsets.only(bottom: 18),
        child: Kart(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              SimgeRozeti(_sporcu ? Icons.directions_run_rounded : Icons.family_restroom_rounded, boyut: 46),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${_kim['child']}', style: const TextStyle(color: Renk.yazi, fontSize: 18, letterSpacing: -0.3, fontWeight: FontWeight.w700)),
                  Text('${_kim['group_name']} · ${_kim['club_name']}', style: const TextStyle(color: Renk.gri, fontSize: 13, height: 1.4)),
                ]),
              ),
              Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5), decoration: BoxDecoration(color: Renk.soluk, borderRadius: BorderRadius.circular(999)), child: Text('${_kim['label']}', style: TextStyle(color: Renk.ana, fontSize: 12, fontWeight: FontWeight.w600))),
            ]),
            const SizedBox(height: 12),
            Text(_sporcu ? M.buSizMi : M.buCocukMu, style: const TextStyle(color: Renk.gri, fontSize: 13, height: 1.45)),
          ]),
        ),
      );

  List<Widget> _kodAdimi() => [
        _yazi(_sporcu ? M.sporcuKoduGirin : M.veliKoduGirin),
        KodKutusu(kutu: _k['kod']!, tamam: _kodSor),
        const SizedBox(height: 4),
        _dugme(M.devam, _kodSor),
        const SizedBox(height: 14),
        const Text(M.kodUnuttum, textAlign: TextAlign.center, style: TextStyle(color: Renk.gri, fontSize: 13, height: 1.45)),
      ];

  List<Widget> _bilgiAdimi() {
    if (_sporcu) {
      return [
        _cocukKarti(),
        if (_dogrulandi) ...[
          const Padding(padding: EdgeInsets.only(bottom: 16), child: Row(children: [Icon(Icons.check_circle_rounded, color: Renk.yesil), SizedBox(width: 10), Text(M.dogrulamaYapildi, style: TextStyle(color: Renk.yesil, fontWeight: FontWeight.w700))])),
          _alan('kullanici', M.kullaniciAdiSec, Icons.alternate_email_rounded),
          _alan('telefon', M.kendiTelefonunuz, Icons.phone_outlined, tur: TextInputType.phone),
          ..._sifreler(),
          _dugme(M.kaydiBitir, _basla),
        ] else ...[
          _yazi(_kullanilmis ? '${M.kodKullanilmis} ${M.veliyeKodGidecek}' : M.ebeveynNeden),
          _alan('veli', M.ebeveynTelefonu, Icons.phone_outlined, tur: TextInputType.phone, tamam: _basla),
          _dugme(_kullanilmis ? M.dogrulamaGonder : M.devam, _basla),
        ],
      ];
    }
    if (_kullanilmis) {
      return [
        _cocukKarti(),
        _yazi('${M.kodKullanilmis} ${_kim['email_hint'] == null ? '' : M.kodGidecek('${_kim['email_hint']}')}'),
        _dugme(M.dogrulamaGonder, _basla),
      ];
    }
    return [
      _cocukKarti(),
      _alan('ad', M.adinizSoyadiniz, Icons.person_outline_rounded, oneri: const [AutofillHints.name]),
      _alan('telefon', M.telefonunuz, Icons.phone_outlined, tur: TextInputType.phone, oneri: const [AutofillHints.telephoneNumber]),
      _alan('eposta', M.eposta, Icons.mail_outline_rounded, tur: TextInputType.emailAddress, oneri: const [AutofillHints.email]),
      const Padding(padding: EdgeInsets.fromLTRB(4, 0, 4, 14), child: Text(M.epostaNeden, style: TextStyle(color: Renk.gri, fontSize: 12.5, height: 1.45))),
      _alan('kullanici', M.kullaniciAdiSec, Icons.alternate_email_rounded),
      ..._sifreler(),
      _dugme(M.devam, _basla),
    ];
  }

  List<Widget> _onayAdimi() => [
        _yazi(M.kodGitti(_posta)),
        TextField(
          controller: _k['pin'],
          keyboardType: TextInputType.number,
          autofillHints: const [AutofillHints.oneTimeCode],
          maxLength: 6,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 28, letterSpacing: 10, fontWeight: FontWeight.w700),
          decoration: const InputDecoration(labelText: M.dogrulamaKodu, counterText: ''),
        ),
        const SizedBox(height: 14),
        if (_kullanilmis) ..._sifreler(),
        _dugme(_kullanilmis ? M.girisYap : M.kaydiBitir, _bitir),
        TextButton(onPressed: _mesgul ? null : () => _basla(yeniden: true), child: const Text(M.yenidenGonder)),
      ];

  @override
  Widget build(BuildContext context) {
    final kodda = _adim == _Adim.kod;
    return PopScope(
      canPop: kodda,
      onPopInvokedWithResult: (cikti, _) {
        if (!cikti) _geri();
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: kodda ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
        child: Scaffold(
          backgroundColor: Renk.zemin,
          body: ListView(padding: EdgeInsets.zero, children: [
            if (kodda) GirisUstu(baslik: _sporcu ? M.sporcuHesabi : M.veliHesabi, alt: _sporcu ? M.sporcuHesabiAlt : M.veliHesabiAlt, simge: _sporcu ? Icons.directions_run_rounded : Icons.family_restroom_rounded),
            Center(
              child: Container(
                constraints: const BoxConstraints(maxWidth: 480),
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  if (kodda) ...[
                    Sekmeler(adlar: const [M.kodlaKaydol, M.hesabimVar], secili: _sekme, sec: (i) => setState(() {
                          _sekme = i;
                          _hata = null;
                        })),
                    const SizedBox(height: 20),
                  ] else
                    SafeArea(
                      bottom: false,
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: Row(children: [
                          IconButton(onPressed: _mesgul ? null : _geri, icon: Icon(Icons.arrow_back_rounded, color: Renk.ana), tooltip: M.geri),
                          Expanded(child: Text(_adim == _Adim.onay ? M.dogrulamaKodu : (_sporcu ? M.sporcuHesabi : M.veliHesabi), style: const TextStyle(color: Renk.yazi, fontSize: 23, letterSpacing: -0.6, fontWeight: FontWeight.w700))),
                        ]),
                      ),
                    ),
                  if (kodda && _sekme == 1) ...[
                    _alan('girisAd', M.kullaniciAdiYaTel, Icons.person_outline_rounded, oneri: const [AutofillHints.username]),
                    _alan('girisSifre', M.sifre, Icons.lock_outline_rounded, gizli: true, tamam: _gir, oneri: const [AutofillHints.password]),
                    _dugme(M.girisYap, _gir),
                    const SizedBox(height: 14),
                    const Text(M.kodUnuttum, textAlign: TextAlign.center, style: TextStyle(color: Renk.gri, fontSize: 13, height: 1.45)),
                  ] else
                    ...switch (_adim) { _Adim.kod => _kodAdimi(), _Adim.bilgi => _bilgiAdimi(), _Adim.onay => _onayAdimi() },
                  if (_hata != null) Padding(padding: const EdgeInsets.only(top: 14), child: Text(_hata!, textAlign: TextAlign.center, style: const TextStyle(color: Renk.kirmizi, fontWeight: FontWeight.w500, height: 1.4))),
                ]),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Girişli velinin kardeşi aynı hesaba eklemesi. Eklenirse true döner.
Future<bool> cocukEkle(BuildContext context, Api api) async => await Navigator.of(context, rootNavigator: true).push<bool>(MaterialPageRoute(builder: (_) => _CocukEkleSayfasi(api: api))) == true;

class _CocukEkleSayfasi extends StatefulWidget {
  const _CocukEkleSayfasi({required this.api});
  final Api api;
  @override
  State<_CocukEkleSayfasi> createState() => _CocukEkleSayfasiState();
}

class _CocukEkleSayfasiState extends State<_CocukEkleSayfasi> {
  final _kod = TextEditingController();
  bool _mesgul = false;
  String? _hata;

  @override
  void dispose() {
    _kod.dispose();
    super.dispose();
  }

  Future<void> _ekle() async {
    if (_mesgul) return;
    setState(() {
      _mesgul = true;
      _hata = null;
    });
    try {
      final kod = kodBul(_kod.text);
      final k = await widget.api.istek('family/add', method: 'POST', govde: {'code': kod});
      if (!mounted || !await onayIste(context, M.cocukSoru('${k['child']}', '${k['group_name']}'), evet: M.ekle)) return;
      await widget.api.istek('family/add', method: 'POST', govde: {'code': kod, 'confirm': 1});
      if (!mounted) return;
      bilgiGoster(context, M.cocukEklendi('${k['child']}'));
      Navigator.pop(context, true);
    } on ApiHatasi catch (e) {
      if (mounted) setState(() => _hata = e.durum == 404 ? M.sunucuEski : e.mesaj);
    } finally {
      if (mounted) setState(() => _mesgul = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text(M.cocukEkle)),
        body: ListView(padding: const EdgeInsets.fromLTRB(20, 12, 20, 32), children: [
          const Text(M.cocukEkleAlt, style: TextStyle(color: Renk.gri, height: 1.45)),
          const SizedBox(height: 18),
          KodKutusu(kutu: _kod, tamam: _ekle),
          if (_hata != null) Padding(padding: const EdgeInsets.only(top: 14), child: Text(_hata!, style: const TextStyle(color: Renk.kirmizi, fontWeight: FontWeight.w500))),
          const SizedBox(height: 14),
          FilledButton(style: FilledButton.styleFrom(minimumSize: const Size(64, 54)), onPressed: _mesgul ? null : _ekle, child: Text(_mesgul ? '…' : M.devam)),
        ]),
      );
}

/// Yönetici ve hocanın girişi: kulüp kodu, telefon, şifre.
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
  void initState() {
    super.initState();
    widget.api.sonGiris().then((s) {
      if (!mounted || _kod.text.isNotEmpty || _telefon.text.isNotEmpty) return;
      _kod.text = s.$1;
      _telefon.text = s.$2;
    }).catchError((_) {});
  }

  void _unuttum() => showDialog<void>(
        context: context,
        builder: (c) => AlertDialog(title: const Text(M.sifremiUnuttum), content: const Text(M.unuttumAciklama, style: TextStyle(height: 1.45)), actions: [FilledButton(onPressed: () => Navigator.pop(c), child: const Text(M.tamam))]),
      );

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
      await widget.api.giris(Ayarlar.kulupKodu.isEmpty ? _kod.text : Ayarlar.kulupKodu, _telefon.text, _sifre.text);
    } catch (e) {
      if (mounted) {
        setState(() {
          _mesgul = false;
          _hata = e.toString();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: Colors.white,
        body: LayoutBuilder(
          builder: (_, o) => SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: o.maxHeight),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const GirisUstu(baslik: M.yonetimHesabi, alt: M.yonetimHesabiAlt, simge: Icons.shield_rounded),
                Center(
                  child: Container(
                    constraints: const BoxConstraints(maxWidth: 440),
                    padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      if (Ayarlar.kulupKodu.isEmpty) ...[
                        TextField(controller: _kod, autocorrect: false, decoration: const InputDecoration(labelText: M.kulupKodu, prefixIcon: Icon(Icons.shield_outlined, size: 21))),
                        const SizedBox(height: 12),
                      ],
                      TextField(controller: _telefon, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: M.telefon, prefixIcon: Icon(Icons.phone_outlined, size: 21))),
                      const SizedBox(height: 12),
                      TextField(controller: _sifre, obscureText: true, onSubmitted: (_) => _gir(), decoration: const InputDecoration(labelText: M.sifre, prefixIcon: Icon(Icons.lock_outline_rounded, size: 21))),
                      if (_hata != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(_hata!, style: const TextStyle(color: Renk.kirmizi, fontWeight: FontWeight.w500))),
                      const SizedBox(height: 20),
                      FilledButton(style: FilledButton.styleFrom(minimumSize: const Size(64, 54)), onPressed: _mesgul ? null : _gir, child: Text(_mesgul ? '…' : M.girisYap)),
                      const SizedBox(height: 10),
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(minimumSize: const Size(64, 54)),
                        onPressed: _mesgul ? null : () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => KodlaGirSayfasi(api: widget.api))),
                        icon: const Icon(Icons.vpn_key_outlined, size: 20),
                        label: const Text(M.kodumVar),
                      ),
                      const SizedBox(height: 4),
                      Center(child: TextButton(onPressed: _unuttum, child: const Text(M.sifremiUnuttum, style: TextStyle(color: Renk.gri)))),
                    ]),
                  ),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
