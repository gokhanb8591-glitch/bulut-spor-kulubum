import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'ayarlar.dart';
import 'metinler.dart';

typedef Json = Map<String, dynamic>;
Json jsonHarita(dynamic v) => v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};
List<Json> jsonSatirlar(dynamic v) => v is List ? v.whereType<Map>().map(jsonHarita).toList() : <Json>[];
bool jsonEvet(dynamic v) => v == true || v == 1 || v == '1';

/// 1234.5 → "1.234,50"; kuruş yoksa "1.234".
String paraYaz(dynamic v) {
  final kurus = ((num.tryParse('$v') ?? 0) * 100).round();
  final tam = (kurus.abs() ~/ 100).toString().replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+$)'), (m) => '${m[1]}.');
  final kalan = kurus.abs() % 100;
  return '${kurus < 0 ? '-' : ''}$tam${kalan == 0 ? '' : ',${kalan.toString().padLeft(2, '0')}'}';
}

class ApiHatasi implements Exception {
  final String mesaj;
  final int durum;
  const ApiHatasi(this.mesaj, [this.durum = 0]);
  @override
  String toString() => mesaj;
}

/// Yeni bir özellik eski sunucuda yoksa anlaşılır bir mesaj verir.
Future<Json> eskiyeDayan(Future<Json> Function() f) async {
  try {
    return await f();
  } on ApiHatasi catch (e) {
    if (e.durum == 404 && e.mesaj == M.bilinmeyenIslem) throw M.sunucuEski;
    rethrow;
  }
}

/// Sunucuyla konuşan tek sınıf. Çerez saklanmaz; yalnız Bearer anahtarı kullanılır.
class Api {
  static final oturumDegisti = StreamController<void>.broadcast();
  static const _depo = FlutterSecureStorage();
  static const _anahtarKey = 'bsk_oturum_v1';
  static const _sunucuKey = 'bsk_sunucu_v1';
  static const _kodKey = 'bsk_kulup_kodu_v1';
  static const _telefonKey = 'bsk_telefon_v1';
  static const _adKey = 'bsk_kullanici_v1';
  static const _sonKulupKey = 'bsk_son_kulup_v1';
  String? _anahtar;
  String sunucu = Ayarlar.varsayilanSunucu;
  bool get girisli => _anahtar != null;

  /// Yönetici başkasının ekranına bakarken kendi anahtarı burada bekler. Önizleme anahtarı cihaza yazılmaz.
  String? _yoneticiAnahtari;
  bool get onizleme => _yoneticiAnahtari != null;

  /// Kulübün branş şablonu (mevkiler, terimler). Giriş sonrası `me` yanıtından doldurulur.
  Json brans = {};

  /// Bu kişinin geçebildiği branşlar (kulübün lisansındakiler).
  List<Json> branslar = [];

  /// Oturum sahibinin rolü.
  String rol = '';
  String bransMetni(String anahtar, String yedek) => brans[anahtar] == null ? yedek : '${brans[anahtar]}';
  List<String> get mevkiler => [for (final m in (brans['positions'] is List ? brans['positions'] as List : const [])) '$m'];

  /// Kulüp bilgisi; `me` yanıtından doldurulur.
  Json kulup = {};
  String get simge => '${kulup['currency'] ?? 'TRY'}' == 'TRY' ? '₺' : '${kulup['currency']}';
  String para(dynamic v) => '${paraYaz(v)} $simge';

  /// Fotoğraflar yalnız oturum anahtarıyla indirilebilir.
  Map<String, String> get yetkiBasliklari => {if (_anahtar != null) 'Authorization': 'Bearer $_anahtar'};
  String fotoAdresi(dynamic sporcuId, dynamic surum) => _gorselAdresi('athlete-photo', sporcuId, surum);
  String haberFotoAdresi(dynamic haberId, dynamic surum) => _gorselAdresi('news-photo', haberId, surum);
  String logoAdresi() => _gorselAdresi('club-logo', kulup['id'], kulup['logo_v']);
  String _gorselAdresi(String yol, dynamic id, dynamic surum) {
    final taban = Uri.tryParse(sunucu);
    if (taban == null) return '';
    return taban.replace(queryParameters: {'r': yol, 'id': '$id', 'v': '$surum'}).toString();
  }

  /// QR kodun açtığı sayfa. Kod adresin # kısmındadır, sunucu kayıtlarına düşmez.
  String kodAdresi(String kod) => sunucu.endsWith('/api.php') ? '${sunucu.substring(0, sunucu.length - 7)}kod.html#$kod' : '';

  /// Girişsiz deneme başvurusu sayfasının adresi ve kulübün herkese açık logosu.
  String denemeAdresi(String kulupKodu) => sunucu.endsWith('/api.php') ? '${sunucu.substring(0, sunucu.length - 7)}deneme.html?k=$kulupKodu' : '';
  /// Görev videosunun kısa süreli izleme adresi.
  Uri videoAdresi(String anahtar) => Uri.parse(sunucu).replace(queryParameters: {'r': 'media', 't': anahtar});
  String denemeLogoAdresi(dynamic kulupKodu, dynamic surum) => Uri.parse(sunucu).replace(queryParameters: {'r': 'trial/logo', 'code': '$kulupKodu', 'v': '$surum'}).toString();

  Future<void> yukle() async {
    _anahtar = await _depo.read(key: _anahtarKey);
    final kayitli = await _depo.read(key: _sunucuKey);
    if (kayitli != null && kayitli.isNotEmpty) sunucu = kayitli;
    try {
      sonKulup = jsonHarita(jsonDecode(await _depo.read(key: _sonKulupKey) ?? '{}'));
    } catch (_) {
      sonKulup = {};
    }
  }

  /// Bu telefonda son açılan kulübün adı, rengi ve logosu; giriş ekranı kulübün kendi uygulaması gibi görünür. Kişisel bilgi tutulmaz.
  Json sonKulup = {};
  Future<void> sonKulupYaz() async {
    final yeni = {for (final k in const ['name', 'color_primary', 'color_secondary', 'logo_v']) k: kulup[k]};
    String? logo = yeni['logo_v'] != null && sonKulup['logo_v'] == yeni['logo_v'] && sonKulup['name'] == yeni['name'] ? sonKulup['logo'] as String? : null;
    if (logo == null && yeni['logo_v'] != null) {
      final istemci = HttpClient()..connectionTimeout = const Duration(seconds: 15);
      try {
        final req = await istemci.getUrl(Uri.parse(logoAdresi()));
        req.followRedirects = false;
        yetkiBasliklari.forEach(req.headers.set);
        final yanit = await req.close().timeout(const Duration(seconds: 20));
        final parca = await yanit.fold<List<int>>([], (a, b) => a..addAll(b));
        if (yanit.statusCode == 200 && parca.length < 400000) logo = base64Encode(parca);
      } finally {
        istemci.close(force: true);
      }
    }
    sonKulup = {...yeni, if (logo != null) 'logo': logo};
    await _depo.write(key: _sonKulupKey, value: jsonEncode(sonKulup));
  }

  Future<void> sunucuAyarla(String adres) async {
    await _depo.delete(key: _sonKulupKey);
    sonKulup = {};
    sunucu = adres.trim();
    await _depo.write(key: _sunucuKey, value: sunucu);
  }

  Future<Json> istek(String yol, {String method = 'GET', Json? govde, Map<String, String>? sorgu}) async {
    final deneme = method == 'GET' ? 2 : 1;
    for (var i = 1;; i++) {
      try {
        return await _tekIstek(yol, method: method, govde: govde, sorgu: sorgu);
      } on ApiHatasi catch (e) {
        final gecici = e.durum == 0 || e.durum == 408 || e.durum >= 500;
        if (!gecici || i >= deneme) rethrow;
        await Future<void>.delayed(Duration(milliseconds: 500 * i));
      }
    }
  }

  Future<Json> _tekIstek(String yol, {required String method, Json? govde, Map<String, String>? sorgu}) async {
    if (sunucu.isEmpty) throw const ApiHatasi(M.sunucuYok);
    final taban = Uri.tryParse(sunucu);
    if (taban == null || taban.host.isEmpty) throw const ApiHatasi(M.sunucuYok);
    final yerel = taban.host == 'localhost' || taban.host == '10.0.2.2' || taban.host.startsWith('192.168.');
    if (taban.scheme != 'https' && !yerel) throw const ApiHatasi(M.guvenliAdres);
    final uri = taban.replace(queryParameters: {'r': yol, ...?sorgu});
    final istemci = HttpClient()..connectionTimeout = const Duration(seconds: 15);
    try {
      final req = await istemci.openUrl(method, uri).timeout(const Duration(seconds: 20));
      req.followRedirects = false; // Oturum anahtarı başka adrese taşınamaz.
      req.headers.set(HttpHeaders.acceptHeader, 'application/json');
      if (_anahtar != null) req.headers.set(HttpHeaders.authorizationHeader, 'Bearer $_anahtar');
      if (method != 'GET') {
        req.headers.contentType = ContentType.json;
        req.add(utf8.encode(jsonEncode(govde ?? <String, dynamic>{})));
      }
      final yanit = await req.close().timeout(const Duration(seconds: 30));
      final metin = await utf8.decoder.bind(yanit).join().timeout(const Duration(seconds: 30));
      Json zarf;
      try {
        zarf = jsonHarita(jsonDecode(metin));
      } catch (_) {
        throw ApiHatasi(M.gecersizYanit, yanit.statusCode);
      }
      if (yanit.statusCode < 200 || yanit.statusCode >= 300 || zarf['success'] != true) {
        if (yanit.statusCode == 401 && onizleme) {
          onizlemeBitir();
        } else if (yanit.statusCode == 401 && yol != 'login' && yol != 'login-code' && !yol.startsWith('code/')) {
          _anahtar = null;
          await _depo.delete(key: _anahtarKey);
          oturumDegisti.add(null);
        }
        throw ApiHatasi((zarf['message'] ?? M.islemOlmadi).toString(), yanit.statusCode);
      }
      return jsonHarita(zarf['data']);
    } on TimeoutException {
      throw const ApiHatasi(M.zamanAsimi);
    } on SocketException {
      throw const ApiHatasi(M.internetYok);
    } on HandshakeException {
      throw const ApiHatasi(M.internetYok);
    } on HttpException {
      throw const ApiHatasi(M.internetYok);
    } finally {
      istemci.close(force: true);
    }
  }

  /// Girişte son yazılan kulüp kodu ve telefon. Şifre saklanmaz.
  Future<(String, String)> sonGiris() async => (await _depo.read(key: _kodKey) ?? '', await _depo.read(key: _telefonKey) ?? '');

  /// Kodun kime ait olduğunu sorar; kod harcanmaz.
  Future<Json> kodSor(String kod) => istek('login-code', method: 'POST', govde: {'code': kod});
  Future<void> kodlaGir(String kod, String sifre) async {
    final veri = await istek('login-code', method: 'POST', govde: {'code': kod, 'password': sifre});
    await _oturumAc(veri, '${veri['club_code']}', '${veri['phone']}');
  }

  Future<void> giris(String kulupKodu, String telefon, String sifre) async {
    final veri = await istek('login', method: 'POST', govde: {'club_code': kulupKodu.trim(), 'phone': telefon.trim(), 'password': sifre});
    await _oturumAc(veri, kulupKodu.trim(), telefon.trim());
  }

  // Çocuğa ait üye kodları
  Future<String> sonKullanici() async => await _depo.read(key: _adKey) ?? '';
  Future<Json> uyeKoduSor(String kod) => istek('code/check', method: 'POST', govde: {'code': kod});

  /// Kayıt ya da hesabı geri alma isteği. Sporcuda hesap hemen açılırsa oturum da açılır.
  Future<Json> uyeKoduBasla(Json govde) async {
    final veri = await istek('code/start', method: 'POST', govde: govde);
    if (veri['auth'] != null) await _uyeOturumu(veri);
    return veri;
  }

  Future<void> uyeKoduBitir(Json govde) async => _uyeOturumu(await istek('code/confirm', method: 'POST', govde: govde));
  Future<void> kullaniciGiris(String ad, String sifre) async => _uyeOturumu({...await istek('login', method: 'POST', govde: {'username': ad.trim(), 'password': sifre}), 'username': ad.trim()});
  Future<void> _uyeOturumu(Json veri) async {
    await _depo.write(key: _adKey, value: '${veri['username'] ?? ''}');
    await _anahtarYaz(veri);
  }

  Future<void> _oturumAc(Json veri, String kulupKodu, String telefon) async {
    await _depo.write(key: _kodKey, value: kulupKodu);
    await _depo.write(key: _telefonKey, value: telefon);
    await _anahtarYaz(veri);
  }

  Future<void> _anahtarYaz(Json veri) async {
    final anahtar = jsonHarita(veri['auth'])['access_token']?.toString() ?? '';
    if (!RegExp(r'^[a-f0-9]{64}$').hasMatch(anahtar)) throw const ApiHatasi(M.gecersizYanit);
    await _depo.write(key: _anahtarKey, value: anahtar);
    _anahtar = anahtar;
    oturumDegisti.add(null);
  }

  Future<void> onizlemeBaslat(String uyeId) async {
    final veri = await istek('preview', method: 'POST', govde: {'user_id': uyeId});
    final anahtar = jsonHarita(veri['auth'])['access_token']?.toString() ?? '';
    if (!RegExp(r'^[a-f0-9]{64}$').hasMatch(anahtar)) throw const ApiHatasi(M.gecersizYanit);
    _yoneticiAnahtari = _anahtar;
    _anahtar = anahtar;
    oturumDegisti.add(null);
  }

  void onizlemeBitir() {
    if (!onizleme) return;
    _anahtar = _yoneticiAnahtari;
    _yoneticiAnahtari = null;
    oturumDegisti.add(null);
  }

  Future<void> cikis() async {
    if (onizleme) return onizlemeBitir();
    try {
      await istek('logout', method: 'POST');
    } on ApiHatasi {
      // Sunucuya ulaşılamasa da cihazdaki oturum kapatılır.
    }
    _anahtar = null;
    await _depo.delete(key: _anahtarKey);
    oturumDegisti.add(null);
  }
}
