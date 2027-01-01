import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'api.dart';
import 'canli.dart';
import 'form.dart';
import 'metinler.dart';
import 'tema.dart';
import 'yonetim.dart';

bool takimBransi(Api api) => jsonEvet(api.brans['team']);

/// Kulübün başka branştaki maçları kendi branşıyla gösterilir.
bool takimMaci(Api api, Json mac) => mac['team'] == null ? takimBransi(api) : jsonEvet(mac['team']);
String macBransi(Api api, Json mac) => '${mac['sport'] ?? api.brans['key'] ?? ''}';

/// "Cumartesi, 28 Ara" biçiminde tarih.
String gunTarih(dynamic v) {
  final d = DateTime.tryParse('$v');
  return d == null ? '$v' : '${d.day} ${M.aylar[d.month - 1]} ${M.gunler['${d.weekday}']}';
}

/// "2 Oca Cmt" biçiminde kısa tarih.
String kisaTarih(dynamic v) {
  final d = DateTime.tryParse('$v');
  return d == null ? '$v' : '${d.day} ${M.aylarKisa[d.month - 1]} ${M.kisaGunler[d.weekday - 1]}';
}

/// Bugünden kaç gün sonra (geçmiş için eksi).
int? gunFarki(dynamic v, [DateTime? simdi]) {
  final d = DateTime.tryParse('$v');
  if (d == null) return null;
  final b = simdi ?? DateTime.now();
  return DateTime.utc(d.year, d.month, d.day).difference(DateTime.utc(b.year, b.month, b.day)).inDays;
}

enum MacSonucu { galibiyet, maglubiyet, beraberlik }

MacSonucu? macSonucu(Json m) {
  final biz = int.tryParse('${m['our_score']}');
  final onlar = int.tryParse('${m['their_score']}');
  if ('${m['status']}' != 'played' || biz == null || onlar == null) return null;
  return biz > onlar ? MacSonucu.galibiyet : (biz < onlar ? MacSonucu.maglubiyet : MacSonucu.beraberlik);
}

/// Karttaki durum etiketi: metin, zemin ve yazı rengi.
(String, Color, Color) macEtiketi(Json m) {
  switch ('${m['status']}') {
    case 'cancelled':
      return (M.iptal, Renk.kirmiziZemin, Renk.kirmizi);
    case 'played':
      return switch (macSonucu(m)) {
        MacSonucu.galibiyet => (M.galibiyet, Renk.yesilZemin, Renk.yesil),
        MacSonucu.maglubiyet => (M.maglubiyet, Renk.kirmiziZemin, Renk.kirmizi),
        MacSonucu.beraberlik => (M.beraberlik, Renk.griZemin, Renk.gri),
        null => (M.tamamlandi, Renk.yesilZemin, Renk.yesil),
      };
  }
  final fark = gunFarki(m['match_date']) ?? 0;
  if (fark < 0) return (M.sonucBekleniyor, Renk.turuncuZemin, Renk.koyuTuruncu);
  return (fark == 0 ? M.bugun : (fark == 1 ? M.yarin : '$fark ${M.gunKaldi}'), Renk.soluk, Renk.ana);
}

class Etiket extends StatelessWidget {
  const Etiket(this.bilgi, {super.key});
  final (String, Color, Color) bilgi;
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(color: bilgi.$2, borderRadius: BorderRadius.circular(999)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(switch (bilgi.$3) { Renk.yesil => Icons.check_circle_rounded, Renk.kirmizi => Icons.error_rounded, Renk.gri => Icons.event_rounded, _ => Icons.schedule_rounded }, size: 13, color: bilgi.$3),
        const SizedBox(width: 5),
        Flexible(child: Text(bilgi.$1, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: bilgi.$3))),
      ]),
    );
  }
}

/// Skorun o an girildiği maç: 0 değil, 1 oynanıyor, 2 ara.
int macCanli(Json m) => int.tryParse('${m['live']}') ?? 0;

/// Yanıp sönmeyen, ama hemen göze çarpan kırmızı "CANLI" etiketi.
class CanliEtiketi extends StatelessWidget {
  const CanliEtiketi({super.key, this.ara = false, this.ek = ''});
  final bool ara;
  final String ek;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(color: ara ? Renk.koyuTuruncu : Renk.kirmizi, borderRadius: BorderRadius.circular(999)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(ara ? Icons.pause_rounded : Icons.circle, size: ara ? 13 : 9, color: Colors.white),
          const SizedBox(width: 6),
          Text([ara ? M.ara_ : M.canli, if (ek.isNotEmpty) ek].join(' · '), style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w700)),
        ]),
      );
}

/// İki takımı ya da yarışı büyük gösteren renkli bölüm (ana sayfa kartı ve ayrıntı sayfası).
class MacTablosu extends StatelessWidget {
  const MacTablosu({super.key, required this.api, required this.mac, required this.kulupAdi, this.arma = 58});
  final Api api;
  final Json mac;
  final String kulupAdi;
  final double arma;

  Widget _takim(String ad, bool biz) {
    return Expanded(
      child: Column(children: [
        Container(
          width: arma,
          height: arma,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
            boxShadow: const [BoxShadow(color: Color(0x26000000), blurRadius: 14, offset: Offset(0, 5))],
          ),
          clipBehavior: Clip.antiAlias,
          child: biz && api.kulup['logo_v'] != null ? KulupArmasi(api: api, boyut: arma * 0.66) : Text(basHarfler(ad), style: TextStyle(color: biz ? Renk.ana : Renk.gri, fontWeight: FontWeight.w700, fontSize: arma * 0.3)),
        ),
        const SizedBox(height: 8),
        Text(ad, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 13, height: 1.2)),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!takimMaci(api, mac)) {
      return Column(children: [
        Container(
          width: arma,
          height: arma,
          decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
          child: Icon(bransSimgesi(macBransi(api, mac)), color: Renk.ana, size: arma * 0.56),
        ),
        const SizedBox(height: 10),
        Text('${mac['title']}', textAlign: TextAlign.center, maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 20)),
        if ('${mac['result_note'] ?? ''}'.isNotEmpty)
          Padding(padding: const EdgeInsets.only(top: 6), child: Text('${mac['result_note']}', textAlign: TextAlign.center, style: TextStyle(color: Renk.vurgu, fontWeight: FontWeight.w600, fontSize: 16))),
      ]);
    }
    final ev = jsonEvet(mac['is_home']);
    final biz = _takim(kulupAdi, true);
    final rakip = _takim('${mac['opponent']}', false);
    final canli = macCanli(mac) > 0;
    final skorlu = canli || macSonucu(mac) != null;
    final bizim = canli ? mac['live_our'] : mac['our_score'];
    final onlarin = canli ? mac['live_their'] : mac['their_score'];
    final sol = ev ? bizim : onlarin;
    final sag = ev ? onlarin : bizim;
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      ev ? biz : rakip,
      SizedBox(
        width: 104,
        height: arma + 6,
        child: Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(children: [
              Text(skorlu ? '$sol - $sag' : '${mac['start_time']}', maxLines: 1, style: TextStyle(color: Colors.white, letterSpacing: -0.8, height: 1.15, fontWeight: FontWeight.w700, fontSize: skorlu ? 32 : 26)),
              Text(kisaTarih(mac['match_date']), style: const TextStyle(color: Renk.panelYazi, fontSize: 12.5, fontWeight: FontWeight.w500)),
            ]),
          ),
        ),
      ),
      ev ? rakip : biz,
    ]);
  }
}

/// Ana sayfadaki ve programın başındaki büyük, renkli kart.
class BuyukMacKarti extends StatelessWidget {
  const BuyukMacKarti({super.key, required this.api, required this.mac, required this.kulupAdi, required this.onTap});
  final Api api;
  final Json mac;
  final String kulupAdi;

  /// Ayrıntısı açılamayan maçlarda boştur.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final tur = takimMaci(api, mac) ? '${mac['title'] ?? ''}' : '';
    final kadro = int.tryParse('${mac['squad_count']}') ?? 0;
    final cocuklar = [for (final x in (mac['my_children'] is List ? mac['my_children'] as List : const [])) '$x'];
    final alt = cocuklar.isNotEmpty ? '${cocuklar.join(', ')} ${M.kadroda}' : (kadro > 0 ? '${M.kadroAciklandi} ($kadro ${M.sporcu})' : (jsonEvet(mac['own']) ? M.cocugunuzunTakimi : ''));
    return RenkliKart(
          onTap: onTap,
          brans: macBransi(api, mac),
          child: Column(children: [
              Row(children: [
                Expanded(
                  child: Text([mac['group_name'], if (tur.isNotEmpty) tur].join(' · '), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 14)),
                ),
                const SizedBox(width: 8),
                macCanli(mac) > 0 ? CanliEtiketi(ara: macCanli(mac) == 2) : Etiket(macEtiketi(mac)),
              ]),
              const SizedBox(height: 18),
              MacTablosu(api: api, mac: mac, kulupAdi: kulupAdi),
              if (!takimMaci(api, mac)) Padding(padding: const EdgeInsets.only(top: 12), child: Text('${gunTarih(mac['match_date'])} · ${mac['start_time']}', style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w600))),
              if ('${mac['place'] ?? ''}'.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 14),
                  child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    const Icon(Icons.place_outlined, color: Renk.panelYazi, size: 16),
                    const SizedBox(width: 5),
                    Flexible(child: Text('${mac['place']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Renk.panelYazi, fontSize: 13))),
                  ]),
                ),
              if (alt.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    const Icon(Icons.groups_outlined, color: Renk.panelYazi, size: 17),
                    const SizedBox(width: 6),
                    Flexible(child: Text(alt, style: const TextStyle(color: Renk.panelYazi, fontSize: 13))),
                  ]),
                ),
            ]),
    );
  }
}

/// Listedeki küçük satır: solda tarih, ortada rakip, sağda skor ya da saat.
class MacSatiri extends StatelessWidget {
  const MacSatiri({super.key, required this.api, required this.mac, required this.onTap});
  final Api api;
  final Json mac;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final takim = takimBransi(api);
    final sonuc = macSonucu(mac);
    final ev = jsonEvet(mac['is_home']);
    final sonucMetni = '${mac['result_note'] ?? ''}';
    final kenar = switch (sonuc) {
      MacSonucu.galibiyet => Renk.yesil,
      MacSonucu.maglubiyet => Renk.kirmizi,
      _ when !takim && '${mac['status']}' == 'played' => Renk.yesil,
      _ => '${mac['status']}' == 'cancelled' ? Renk.kirmizi : Renk.ana,
    };
    final alt = [
      '${mac['group_name']}',
      if (takim && '${mac['title'] ?? ''}'.isNotEmpty) '${mac['title']}',
      if (takim) ev ? M.evSahibi : M.deplasman,
      if (!takim && '${mac['place'] ?? ''}'.isNotEmpty) '${mac['place']}',
    ].join(' · ');
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Kart(
        onTap: onTap,
        padding: const EdgeInsets.all(12),
        child: Row(children: [
          TakvimYapragi(tarih: '${mac['match_date']}', renk: kenar),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(takim ? '${mac['opponent']}' : '${mac['title']}', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15, letterSpacing: -0.2, color: Renk.yazi)),
              const SizedBox(height: 1),
              Text(alt, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Renk.gri, fontSize: 12.5, height: 1.35)),
              if (!takim && sonucMetni.isNotEmpty)
                Padding(padding: const EdgeInsets.only(top: 4), child: Text(sonucMetni, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Renk.yesil, fontSize: 14, fontWeight: FontWeight.w600))),
              const SizedBox(height: 6),
              macCanli(mac) > 0 ? CanliEtiketi(ara: macCanli(mac) == 2) : Etiket(macEtiketi(mac)),
            ]),
          ),
          const SizedBox(width: 8),
          // Skor her yerde ev sahibi önce yazılır.
          if (macCanli(mac) > 0)
            Text(ev ? '${mac['live_our']}-${mac['live_their']}' : '${mac['live_their']}-${mac['live_our']}', style: const TextStyle(fontWeight: FontWeight.w700, letterSpacing: -0.5, fontSize: 19, color: Renk.kirmizi))
          else if (sonuc != null)
            Text(ev ? '${mac['our_score']}-${mac['their_score']}' : '${mac['their_score']}-${mac['our_score']}', style: TextStyle(fontWeight: FontWeight.w700, letterSpacing: -0.5, fontSize: 19, color: kenar))
          else if ('${mac['status']}' != 'played')
            Text('${mac['start_time']}', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5, color: Renk.yazi)),
        ]),
      ),
    );
  }
}

/// Maç programı: yaklaşanlar ve sonuçlar.
class MaclarSayfasi extends StatefulWidget {
  const MaclarSayfasi({super.key, required this.api, required this.rol, required this.kulupAdi});
  final Api api;
  final String rol;
  final String kulupAdi;
  @override
  State<MaclarSayfasi> createState() => _MaclarSayfasiState();
}

class _MaclarSayfasiState extends State<MaclarSayfasi> {
  bool _gecmis = false;
  List<Json> _satirlar = [];
  Json _ozet = {};
  bool _mesgul = true;
  String? _hata;
  int _sira = 0;

  bool get _yazar => widget.rol == 'admin' || widget.rol == 'coach';

  @override
  void initState() {
    super.initState();
    _yukle();
  }

  Future<void> _yukle() async {
    final sira = ++_sira;
    setState(() {
      _mesgul = true;
      _hata = null;
    });
    try {
      final r = jsonSatirlar((await widget.api.istek('matches', sorgu: {'scope': _gecmis ? 'past' : 'upcoming'}))['rows']);
      final o = _gecmis ? await widget.api.istek('matches/summary') : <String, dynamic>{};
      if (mounted && sira == _sira) {
        setState(() {
          _satirlar = r;
          _ozet = o;
        });
      }
    } catch (e) {
      if (mounted && sira == _sira) setState(() => _hata = e.toString());
    } finally {
      if (mounted && sira == _sira) setState(() => _mesgul = false);
    }
  }

  void _sekme(bool gecmis) {
    if (_gecmis == gecmis) return;
    setState(() {
      _gecmis = gecmis;
      _satirlar = [];
    });
    _yukle();
  }

  Future<void> _ac(Json m) async {
    await Navigator.push(context, MaterialPageRoute<void>(builder: (_) => MacDetaySayfasi(api: widget.api, macId: '${m['id']}', rol: widget.rol, kulupAdi: widget.kulupAdi)));
    if (mounted) await _yukle();
  }

  @override
  Widget build(BuildContext context) {
    final api = widget.api;
    final buyuk = !_gecmis && _satirlar.isNotEmpty && '${_satirlar.first['status']}' == 'scheduled';
    return Material(
      color: Renk.zemin,
      child: Column(children: [
        UstBolum(
          brans: '${api.brans['key'] ?? ''}',
          child: Column(children: [
            SayfaBasligi(
              api.bransMetni('events_label', M.maclar),
              dugme: !_yazar
                  ? null
                  : EkleDugmesi(api.bransMetni('event_label', M.mac), onPressed: () async {
                      if (await macFormu(context, api, null)) await _yukle();
                    }),
            ),
            const SizedBox(height: 14),
            Sekmeler(adlar: const [M.yaklasan, M.sonuclar], secili: _gecmis ? 1 : 0, sec: (i) => _sekme(i == 1)),
          ]),
        ),
        if (_mesgul) const LinearProgressIndicator(minHeight: 3),
        Expanded(
          child: RefreshIndicator(
            onRefresh: _yukle,
            child: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.fromLTRB(16, 16, 16, 24), children: [
              if (_hata != null) Padding(padding: const EdgeInsets.all(8), child: Text(_hata!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
              if (!_mesgul && _hata == null && _satirlar.isEmpty) BosDurum(simge: bransSimgesi('${api.brans['key']}'), metin: _gecmis ? M.sonucYok : M.yaklasanYok),
              if (buyuk) Padding(padding: const EdgeInsets.only(bottom: 16), child: BuyukMacKarti(api: api, mac: _satirlar.first, kulupAdi: widget.kulupAdi, onTap: () => _ac(_satirlar.first))),
              if (_gecmis && takimBransi(api) && (int.tryParse('${_ozet['played']}') ?? 0) > 0) MacOzeti(api: api, ozet: _ozet),
              for (final m in _satirlar.skip(buyuk ? 1 : 0)) MacSatiri(api: api, mac: m, onTap: () => _ac(m)),
            ]),
          ),
        ),
      ]),
    );
  }
}

/// Galibiyet dökümü ve en skorer sporcular.
class MacOzeti extends StatelessWidget {
  const MacOzeti({super.key, required this.api, required this.ozet});
  final Api api;
  final Json ozet;
  Widget _sayi(String anahtar, String ad, Color renk) => Expanded(
        child: Column(children: [
          Text('${ozet[anahtar]}', style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w700, color: Renk.yazi)),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Container(width: 8, height: 8, decoration: BoxDecoration(color: renk, shape: BoxShape.circle)),
            const SizedBox(width: 5),
            Flexible(child: Text(ad, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Renk.gri, fontSize: 12))),
          ]),
        ]),
      );
  @override
  Widget build(BuildContext context) {
    final skorerler = jsonSatirlar(ozet['scorers']);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Kart(child: Row(children: [_sayi('won', M.galibiyetKisa, Renk.yesil), _sayi('drawn', M.beraberlikKisa, const Color(0xFFB5BFD0)), _sayi('lost', M.maglubiyetKisa, Renk.kirmizi)])),
      if (skorerler.isNotEmpty) ...[
        const Baslik(M.enSkorerler),
        SizedBox(
          height: 146,
          child: ListView(scrollDirection: Axis.horizontal, children: [
            for (final s in skorerler)
              Container(
                width: 116,
                margin: const EdgeInsets.only(right: 10),
                child: Kart(
                  padding: const EdgeInsets.all(10),
                  child: Column(children: [
                    Avatar(api: api, id: s['id'], ad: '${s['full_name']}', surum: s['photo_v'], boyut: 70),
                    const SizedBox(height: 6),
                    Text('${s['full_name']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: Renk.yazi)),
                    Text('${s['points']} ${api.bransMetni('player_score_label', M.puan)}', style: TextStyle(color: Renk.ana, fontWeight: FontWeight.w700, fontSize: 16)),
                  ]),
                ),
              ),
          ]),
        ),
      ],
      const SizedBox(height: 16),
    ]);
  }
}

/// Ekleme ve düzenleme formu; alanlar branşa göre değişir.
Future<bool> macFormu(BuildContext context, Api api, Json? ilk, {String? tarih}) async {
  Map<String, String> gruplar;
  try {
    gruplar = await secenekYukle(api, 'groups');
  } catch (e) {
    if (context.mounted) bilgiGoster(context, e.toString());
    return false;
  }
  if (!context.mounted) return false;
  if (ilk != null) gruplar.putIfAbsent('${ilk['group_id']}', () => '${ilk['group_name']}');
  if (gruplar.isEmpty) {
    bilgiGoster(context, M.grupYok);
    return false;
  }
  final takim = takimBransi(api);
  return formAc(
    context,
    baslik: api.bransMetni('event_label', M.mac),
    alanlar: [
      Alan('group_id', M.grup, tur: AlanTuru.secim, secenekler: gruplar, zorunlu: true),
      if (takim) const Alan('opponent', M.rakip, zorunlu: true),
      Alan('title', takim ? M.karsilasmaTuru : M.etkinlikAdi, zorunlu: !takim),
      const Alan('match_date', M.tarih, tur: AlanTuru.tarih, zorunlu: true),
      const Alan('start_time', M.saat, tur: AlanTuru.saat, zorunlu: true),
      if (takim) const Alan('is_home', M.icSaha, tur: AlanTuru.anahtar),
      const Alan('place', M.yer),
      const Alan('note', M.not, tur: AlanTuru.uzunMetin),
    ],
    ilk: ilk ?? {'is_home': true, if (tarih != null) 'match_date': tarih, if (gruplar.length == 1) 'group_id': gruplar.keys.first},
    kaydet: (d) => api.istek('matches', method: 'POST', govde: d),
  );
}

class MacDetaySayfasi extends StatefulWidget {
  const MacDetaySayfasi({super.key, required this.api, required this.macId, required this.rol, required this.kulupAdi});
  final Api api;
  final String macId;
  final String rol;
  final String kulupAdi;
  @override
  State<MacDetaySayfasi> createState() => _MacDetaySayfasiState();
}

class _MacDetaySayfasiState extends State<MacDetaySayfasi> {
  Json _m = {};
  List<Json> _sporcular = [];
  bool _mesgul = true;
  String? _hata;

  bool get _yazar => widget.rol == 'admin' || widget.rol == 'coach';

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
      final d = await widget.api.istek('match', sorgu: {'id': widget.macId});
      if (mounted) {
        setState(() {
          _m = jsonHarita(d['match']);
          _sporcular = jsonSatirlar(d['roster']);
        });
      }
    } catch (e) {
      if (mounted) setState(() => _hata = e.toString());
    } finally {
      if (mounted) setState(() => _mesgul = false);
    }
  }

  Future<void> _gonder(String yol, Json govde) async {
    setState(() => _mesgul = true);
    try {
      await widget.api.istek(yol, method: 'POST', govde: govde);
      if (mounted) bilgiGoster(context, M.kaydedildi);
    } catch (e) {
      if (mounted) bilgiGoster(context, e.toString());
    }
    if (mounted) await _yukle();
  }

  Future<void> _sonuc() async {
    final api = widget.api;
    final takim = takimBransi(api);
    final birim = api.bransMetni('score_label', '');
    final ek = api.bransMetni('score_detail_label', '');
    final tamam = await formAc(
      context,
      baslik: M.sonucGir,
      alanlar: [
        if (takim) ...[
          Alan('our_score', '${M.bizimSkor}${birim.isEmpty ? '' : ' ($birim)'}', tur: AlanTuru.sayi, zorunlu: true),
          Alan('their_score', '${M.rakipSkor}${birim.isEmpty ? '' : ' ($birim)'}', tur: AlanTuru.sayi, zorunlu: true),
          if (ek.isNotEmpty) Alan('score_detail', ek),
          const Alan('result_note', M.macNotu, tur: AlanTuru.uzunMetin),
        ] else
          const Alan('result_note', M.sonuc, tur: AlanTuru.uzunMetin, zorunlu: true),
      ],
      ilk: {for (final k in const ['id', 'our_score', 'their_score', 'score_detail', 'result_note']) k: _m[k]},
      kaydet: (d) => api.istek('matches/result', method: 'POST', govde: d),
    );
    if (tamam && mounted) await _yukle();
  }

  Future<void> _kadro() async {
    final r = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => KadroSecSayfasi(api: widget.api, macId: widget.macId, sporcular: _sporcular)));
    if (r == true && mounted) await _yukle();
  }

  Future<void> _skorlar(List<Json> kadro) async {
    final birim = widget.api.bransMetni('player_score_label', M.puan);
    final tamam = await formAc(
      context,
      baslik: M.skorGir,
      alanlar: [for (final s in kadro) Alan('${s['id']}', '${s['full_name']} ($birim)', tur: AlanTuru.sayi)],
      ilk: {for (final s in kadro) '${s['id']}': s['points']},
      kaydet: (d) => widget.api.istek('matches/points', method: 'POST', govde: {'id': widget.macId, 'points': d}),
    );
    if (tamam && mounted) await _yukle();
  }

  Future<void> _sil() async {
    if (!await onayIste(context, M.kaliciSil, evet: M.sil) || !mounted) return;
    setState(() => _mesgul = true);
    try {
      await widget.api.istek('matches/delete', method: 'POST', govde: {'id': widget.macId});
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        setState(() => _mesgul = false);
        bilgiGoster(context, e.toString());
      }
    }
  }

  Future<void> _menu(String secim) async {
    switch (secim) {
      case 'duzenle':
        if (await macFormu(context, widget.api, _m) && mounted) await _yukle();
      case 'iptal':
        await _gonder('matches/cancel', {'id': widget.macId, 'cancelled': '${_m['status']}' != 'cancelled'});
      case 'sonucsil':
        await _gonder('matches/result', {'id': widget.macId});
      case 'sil':
        await _sil();
    }
  }

  Widget _bilgi(IconData simge, String metin) {
    if (metin.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(simge, color: Renk.ana, size: 22),
        const SizedBox(width: 12),
        Expanded(child: Text(metin, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15, color: Renk.yazi))),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final api = widget.api;
    final durum = '${_m['status']}';
    final takim = takimBransi(api);
    final kadro = _sporcular.where((s) => jsonEvet(s['in_squad'])).toList();
    final gunu = (gunFarki(_m['match_date']) ?? 1) <= 0;
    final cocuklar = [for (final x in (_m['my_children'] is List ? _m['my_children'] as List : const [])) '$x'];
    final kadroSayisi = int.tryParse('${_m['squad_count']}') ?? 0;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
      body: Column(children: [
        ClipRRect(
          borderRadius: const BorderRadius.vertical(bottom: Radius.circular(28)),
          child: BransZemini(
            brans: '${api.brans['key'] ?? ''}',
            simgeBoyutu: 260,
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 8, 24),
                child: Column(children: [
                  Row(children: [
                    IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.arrow_back_rounded, color: Colors.white), tooltip: M.geri),
                    Expanded(
                      child: Text(
                        _m.isEmpty ? '' : [_m['group_name'], if (takim && '${_m['title'] ?? ''}'.isNotEmpty) _m['title']].join(' · '),
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 16),
                      ),
                    ),
                    if (_yazar && _m.isNotEmpty)
                      PopupMenuButton<String>(
                        enabled: !_mesgul,
                        icon: const Icon(Icons.more_vert_rounded, color: Colors.white),
                        onSelected: _menu,
                        itemBuilder: (_) => [
                          const PopupMenuItem(value: 'duzenle', child: Text(M.duzenle)),
                          if (durum == 'played') const PopupMenuItem(value: 'sonucsil', child: Text(M.sonucuSil)) else PopupMenuItem(value: 'iptal', child: Text(durum == 'cancelled' ? M.iptaliGeriAl : M.iptalEtKisa)),
                          if (widget.rol == 'admin') const PopupMenuItem(value: 'sil', child: Text(M.sil)),
                        ],
                      )
                    else
                      const SizedBox(width: 48),
                  ]),
                  if (_m.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    Padding(padding: const EdgeInsets.only(right: 8), child: MacTablosu(api: api, mac: _m, kulupAdi: widget.kulupAdi, arma: 84)),
                    if ('${_m['score_detail'] ?? ''}'.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text('${_m['score_detail']}', style: const TextStyle(color: Renk.panelYazi, fontWeight: FontWeight.w600))),
                    const SizedBox(height: 14),
                    macCanli(_m) > 0 ? CanliEtiketi(ara: macCanli(_m) == 2) : Etiket(macEtiketi(_m)),
                  ],
                ]),
              ),
            ),
          ),
        ),
        if (_mesgul) const LinearProgressIndicator(minHeight: 3),
        Expanded(
          child: RefreshIndicator(
            onRefresh: _yukle,
            child: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.fromLTRB(16, 16, 16, 24), children: [
              if (_hata != null) Padding(padding: const EdgeInsets.all(8), child: Text(_hata!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
              if (_m.isNotEmpty) ...[
                Kart(
                  child: Column(children: [
                    _bilgi(Icons.event_rounded, '${gunTarih(_m['match_date'])} · ${_m['start_time']}'),
                    _bilgi(Icons.place_rounded, ['${_m['place'] ?? ''}', if (takim) jsonEvet(_m['is_home']) ? M.evSahibi : M.deplasman].where((x) => x.isNotEmpty).join(' · ')),
                    _bilgi(Icons.info_outline_rounded, '${_m['note'] ?? ''}'),
                    if (takim) _bilgi(Icons.sports_score_rounded, '${_m['result_note'] ?? ''}'),
                  ]),
                ),
                // Canlı skor alanı gelmeyen eski sunucuda düğme görünmez.
                if (takim && _m['live'] != null && durum == 'scheduled' && (macCanli(_m) > 0 || (_yazar && gunFarki(_m['match_date']) == 0)))
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(backgroundColor: macCanli(_m) > 0 ? Renk.kirmizi : null),
                      onPressed: _mesgul
                          ? null
                          : () async {
                              await Navigator.push(context, MaterialPageRoute<void>(builder: (_) => CanliSayfasi(api: api, mac: _m, kulupAdi: widget.kulupAdi, yazar: _yazar)));
                              if (mounted) await _yukle();
                            },
                      icon: const Icon(Icons.sensors_rounded),
                      label: Text(!_yazar ? M.canliIzle : (macCanli(_m) > 0 ? M.canliYonet : M.canliBaslat)),
                    ),
                  ),
                if (_yazar && gunu && durum != 'cancelled' && macCanli(_m) == 0)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: FilledButton.icon(
                      onPressed: _mesgul ? null : _sonuc,
                      style: FilledButton.styleFrom(),
                      icon: const Icon(Icons.scoreboard_outlined),
                      label: Text(durum == 'played' ? M.sonucuDuzenle : M.sonucGir),
                    ),
                  ),
                Baslik('${M.kadro}${kadroSayisi > 0 ? ' ($kadroSayisi)' : ''}'),
                if (kadroSayisi == 0) const Kart(child: SizedBox(width: double.infinity, child: Text(M.kadroSecilmedi, style: TextStyle(color: Renk.gri)))),
                if (!_yazar && kadroSayisi > 0)
                  Kart(
                    renk: cocuklar.isEmpty ? Colors.white : Renk.yesilZemin,
                    child: Row(children: [
                      Icon(cocuklar.isEmpty ? Icons.groups_rounded : Icons.check_circle_rounded, color: cocuklar.isEmpty ? Renk.gri : Renk.yesil),
                      const SizedBox(width: 10),
                      Expanded(child: Text(cocuklar.isEmpty ? '${M.kadroAciklandi} ($kadroSayisi ${M.sporcu})' : '${cocuklar.join(', ')} ${M.kadroda}', style: const TextStyle(fontWeight: FontWeight.w600, color: Renk.yazi))),
                    ]),
                  ),
                if (kadro.isNotEmpty)
                  Kart(
                    child: LayoutBuilder(builder: (c, olcu) {
                      final en = (olcu.maxWidth - 24) / 3;
                      return Wrap(spacing: 12, runSpacing: 16, children: [
                        for (final s in kadro)
                          SizedBox(
                            width: en,
                            child: Column(children: [
                              Avatar(api: api, id: s['id'], ad: '${s['full_name']}', surum: s['photo_v'], boyut: 78),
                              const SizedBox(height: 6),
                              Text('${s['full_name']}', textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13, height: 1.2, color: Renk.yazi)),
                              if ((int.tryParse('${s['points']}') ?? 0) > 0) Text('${s['points']} ${api.bransMetni('player_score_label', M.puan)}', style: TextStyle(color: Renk.ana, fontWeight: FontWeight.w600, fontSize: 13)),
                            ]),
                          ),
                      ]);
                    }),
                  ),
                if (_yazar && durum != 'cancelled')
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: FilledButton.icon(onPressed: _mesgul ? null : _kadro, icon: const Icon(Icons.group_add_outlined), label: const Text(M.kadroSec)),
                  ),
                if (_yazar && takim && durum == 'played' && kadro.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(minimumSize: const Size(64, 50), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
                      onPressed: _mesgul ? null : () => _skorlar(kadro),
                      icon: const Icon(Icons.leaderboard_rounded),
                      label: const Text(M.skorGir),
                    ),
                  ),
              ],
            ]),
          ),
        ),
      ]),
    ));
  }
}

/// Maç kadrosunu işaretleyerek seçme.
class KadroSecSayfasi extends StatefulWidget {
  const KadroSecSayfasi({super.key, required this.api, required this.macId, required this.sporcular});
  final Api api;
  final String macId;
  final List<Json> sporcular;
  @override
  State<KadroSecSayfasi> createState() => _KadroSecSayfasiState();
}

class _KadroSecSayfasiState extends State<KadroSecSayfasi> {
  late final Set<int> _secili = {for (final s in widget.sporcular) if (jsonEvet(s['in_squad'])) int.parse('${s['id']}')};
  bool _mesgul = false;

  Future<void> _kaydet() async {
    setState(() => _mesgul = true);
    try {
      await widget.api.istek('matches/squad', method: 'POST', govde: {'id': widget.macId, 'athlete_ids': _secili.toList()});
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() => _mesgul = false);
        bilgiGoster(context, e.toString());
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final hepsi = _secili.length == widget.sporcular.length && _secili.isNotEmpty;
    return Scaffold(
      appBar: AppBar(title: const Text(M.kadroSec), actions: [
        TextButton(
          onPressed: _mesgul
              ? null
              : () => setState(() {
                    if (hepsi) {
                      _secili.clear();
                    } else {
                      _secili.addAll([for (final s in widget.sporcular) int.parse('${s['id']}')]);
                    }
                  }),
          child: Text(hepsi ? M.hepsiniKaldir : M.hepsiniSec),
        ),
      ]),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        if (widget.sporcular.isEmpty) const Text(M.kayitYok),
        for (final s in widget.sporcular)
          Builder(builder: (_) {
            final id = int.parse('${s['id']}');
            final secili = _secili.contains(id);
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Kart(
                renk: secili ? Renk.soluk : Colors.white,
                onTap: _mesgul ? null : () => setState(() => secili ? _secili.remove(id) : _secili.add(id)),
                child: Row(children: [
                  Avatar(api: widget.api, id: s['id'], ad: '${s['full_name']}', surum: s['photo_v'], boyut: 60),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${s['full_name']}', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16, color: Renk.yazi)),
                      Text([if (s['jersey_no'] != null) '#${s['jersey_no']}', if ('${s['position'] ?? ''}'.isNotEmpty) '${s['position']}'].join(' · '), style: const TextStyle(color: Renk.gri, fontSize: 13)),
                    ]),
                  ),
                  Icon(secili ? Icons.check_circle_rounded : Icons.circle_outlined, color: secili ? Renk.ana : const Color(0xFFB5BFD0), size: 30),
                ]),
              ),
            );
          }),
      ]),
      bottomNavigationBar: Container(
        color: Colors.white,
        child: SafeArea(
          child: Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 12), child: FilledButton(onPressed: _mesgul ? null : _kaydet, child: Text('${M.kaydet} (${_secili.length} ${M.secildi})'))),
        ),
      ),
    );
  }
}
