import 'package:flutter/material.dart';

import 'api.dart';
import 'form.dart';
import 'metinler.dart';
import 'tema.dart';
import 'yonetim.dart';

bool takimBransi(Api api) => jsonEvet(api.brans['team']);

/// "Cumartesi, 28 Ara" biçiminde tarih.
String gunTarih(dynamic v) {
  final d = DateTime.tryParse('$v');
  return d == null ? '$v' : '${M.gunler['${d.weekday}']}, ${d.day} ${M.aylarKisa[d.month - 1]}';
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
      return (M.iptal, const Color(0xFFFBE0E0), const Color(0xFF9B2323));
    case 'played':
      return switch (macSonucu(m)) {
        MacSonucu.galibiyet => (M.galibiyet, const Color(0xFFDDF5E7), const Color(0xFF176B3F)),
        MacSonucu.maglubiyet => (M.maglubiyet, const Color(0xFFFBE0E0), const Color(0xFF9B2323)),
        MacSonucu.beraberlik => (M.beraberlik, const Color(0xFFE8EDF5), Renk.gri),
        null => (M.tamamlandi, const Color(0xFFDDF5E7), const Color(0xFF176B3F)),
      };
  }
  final fark = gunFarki(m['match_date']) ?? 0;
  if (fark < 0) return (M.sonucBekleniyor, const Color(0xFFFFF1D6), const Color(0xFF8A5300));
  return (fark == 0 ? M.bugun : (fark == 1 ? M.yarin : '$fark ${M.gunKaldi}'), Renk.turuncu, Renk.lacivert);
}

class Etiket extends StatelessWidget {
  const Etiket(this.bilgi, {super.key});
  final (String, Color, Color) bilgi;
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(color: bilgi.$2, borderRadius: BorderRadius.circular(999)),
      child: Text(bilgi.$1, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: bilgi.$3)),
    );
  }
}

/// İki takımı ya da yarışı büyük gösteren renkli bölüm (ana sayfa kartı ve ayrıntı sayfası).
class MacTablosu extends StatelessWidget {
  const MacTablosu({super.key, required this.api, required this.mac, required this.kulupAdi, this.arma = 64});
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
            color: biz ? Colors.white : Renk.lacivert,
            shape: BoxShape.circle,
            border: Border.all(color: biz ? Renk.turuncu : const Color(0x66FFFFFF), width: 3),
          ),
          clipBehavior: Clip.antiAlias,
          child: biz && api.kulup['logo_v'] != null ? KulupArmasi(api: api, boyut: arma * 0.66) : Text(basHarfler(ad), style: TextStyle(color: biz ? Renk.lacivert : Colors.white, fontWeight: FontWeight.w800, fontSize: arma * 0.34)),
        ),
        const SizedBox(height: 8),
        Text(ad, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13, height: 1.2)),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!takimBransi(api)) {
      return Column(children: [
        Container(
          width: arma,
          height: arma,
          decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
          child: Icon(bransSimgesi('${api.brans['key']}'), color: Renk.ana, size: arma * 0.56),
        ),
        const SizedBox(height: 10),
        Text('${mac['title']}', textAlign: TextAlign.center, maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 20)),
        if ('${mac['result_note'] ?? ''}'.isNotEmpty)
          Padding(padding: const EdgeInsets.only(top: 6), child: Text('${mac['result_note']}', textAlign: TextAlign.center, style: const TextStyle(color: Renk.turuncu, fontWeight: FontWeight.w800, fontSize: 16))),
      ]);
    }
    final ev = jsonEvet(mac['is_home']);
    final biz = _takim(kulupAdi, true);
    final rakip = _takim('${mac['opponent']}', false);
    final skorlu = macSonucu(mac) != null;
    final sol = ev ? mac['our_score'] : mac['their_score'];
    final sag = ev ? mac['their_score'] : mac['our_score'];
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      ev ? biz : rakip,
      SizedBox(
        width: skorlu ? 116 : 64,
        height: arma,
        child: Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(skorlu ? '$sol - $sag' : M.vs, maxLines: 1, style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: skorlu ? 34 : 24)),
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
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tur = takimBransi(api) ? '${mac['title'] ?? ''}' : '';
    final kadro = int.tryParse('${mac['squad_count']}') ?? 0;
    final cocuklar = [for (final x in (mac['my_children'] is List ? mac['my_children'] as List : const [])) '$x'];
    final alt = cocuklar.isNotEmpty ? '${cocuklar.join(', ')} ${M.kadroda}' : (kadro > 0 ? '${M.kadroAciklandi} ($kadro ${M.sporcu})' : '');
    return Material(
      borderRadius: BorderRadius.circular(24),
      clipBehavior: Clip.antiAlias,
      elevation: 6,
      shadowColor: const Color(0x66121F3C),
      child: InkWell(
        onTap: onTap,
        child: BransZemini(
          brans: '${api.brans['key'] ?? ''}',
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(children: [
              Row(children: [
                Expanded(
                  child: Text([mac['group_name'], if (tur.isNotEmpty) tur].join(' · '), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 14)),
                ),
                const SizedBox(width: 8),
                Etiket(macEtiketi(mac)),
              ]),
              const SizedBox(height: 18),
              MacTablosu(api: api, mac: mac, kulupAdi: kulupAdi),
              const SizedBox(height: 16),
              Text('${gunTarih(mac['match_date'])} · ${mac['start_time']}', style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w800)),
              if ('${mac['place'] ?? ''}'.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text('${mac['place']}', textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Color(0xFFDCE9F7), fontSize: 13)),
                ),
              if (alt.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    const Icon(Icons.groups, color: Renk.turuncu, size: 20),
                    const SizedBox(width: 6),
                    Flexible(child: Text(alt, style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w700))),
                  ]),
                ),
            ]),
          ),
        ),
      ),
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
    final d = DateTime.tryParse('${mac['match_date']}');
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
          Container(
            width: 58,
            height: 64,
            decoration: BoxDecoration(color: kenar, borderRadius: BorderRadius.circular(16)),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Text('${d?.day ?? '-'}', style: const TextStyle(color: Colors.white, fontSize: 24, height: 1.1, fontWeight: FontWeight.w900)),
              Text(d == null ? '' : M.aylarKisa[d.month - 1], style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w700)),
            ]),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(takim ? '${mac['opponent']}' : '${mac['title']}', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: Renk.lacivert)),
              Text(alt, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Renk.gri, fontSize: 13)),
              if (!takim && sonucMetni.isNotEmpty)
                Padding(padding: const EdgeInsets.only(top: 4), child: Text(sonucMetni, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Renk.yesil, fontSize: 14, fontWeight: FontWeight.w800))),
              const SizedBox(height: 6),
              Etiket(macEtiketi(mac)),
            ]),
          ),
          const SizedBox(width: 8),
          // Skor her yerde ev sahibi önce yazılır.
          if (sonuc != null)
            Text(ev ? '${mac['our_score']}-${mac['their_score']}' : '${mac['their_score']}-${mac['our_score']}', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 22, color: kenar))
          else if ('${mac['status']}' != 'played')
            Text('${mac['start_time']}', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: Renk.ana)),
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

  Widget _sekmeDugmesi(String ad, bool gecmis) {
    final secili = _gecmis == gecmis;
    return Expanded(
      child: Material(
        color: secili ? Colors.white : Colors.transparent,
        borderRadius: BorderRadius.circular(999),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _sekme(gecmis),
          child: Container(height: 44, alignment: Alignment.center, child: Text(ad, style: TextStyle(fontWeight: FontWeight.w800, color: secili ? Renk.lacivert : Renk.acikMavi))),
        ),
      ),
    );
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
                  : FilledButton.icon(
                      onPressed: () async {
                        if (await macFormu(context, api, null)) await _yukle();
                      },
                      style: FilledButton.styleFrom(backgroundColor: Renk.turuncu, foregroundColor: Renk.lacivert, minimumSize: const Size(48, 46)),
                      icon: const Icon(Icons.add),
                      label: Text(api.bransMetni('event_label', M.mac)),
                    ),
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(color: const Color(0x24FFFFFF), borderRadius: BorderRadius.circular(999)),
              child: Row(children: [_sekmeDugmesi(M.yaklasan, false), _sekmeDugmesi(M.sonuclar, true)]),
            ),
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
          Text('${ozet[anahtar]}', style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: Renk.lacivert)),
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
          height: 164,
          child: ListView(scrollDirection: Axis.horizontal, children: [
            for (final s in skorerler)
              Container(
                width: 116,
                margin: const EdgeInsets.only(right: 10),
                child: Kart(
                  padding: const EdgeInsets.all(10),
                  child: Column(children: [
                    Avatar(api: api, id: s['id'], ad: '${s['full_name']}', surum: s['photo_v'], boyut: 70, sporcu: true, forma: s['jersey_no']),
                    const SizedBox(height: 6),
                    Text('${s['full_name']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: Renk.lacivert)),
                    Text('${s['points']} ${api.bransMetni('player_score_label', M.puan)}', style: TextStyle(color: Renk.ana, fontWeight: FontWeight.w900, fontSize: 16)),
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
        Expanded(child: Text(metin, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15, color: Renk.lacivert))),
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
    return Scaffold(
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
                    IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.arrow_back, color: Colors.white), tooltip: M.geri),
                    Expanded(
                      child: Text(
                        _m.isEmpty ? '' : [_m['group_name'], if (takim && '${_m['title'] ?? ''}'.isNotEmpty) _m['title']].join(' · '),
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16),
                      ),
                    ),
                    if (_yazar && _m.isNotEmpty)
                      PopupMenuButton<String>(
                        enabled: !_mesgul,
                        icon: const Icon(Icons.more_vert, color: Colors.white),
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
                    if ('${_m['score_detail'] ?? ''}'.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text('${_m['score_detail']}', style: const TextStyle(color: Color(0xFFDCE9F7), fontWeight: FontWeight.w600))),
                    const SizedBox(height: 14),
                    Etiket(macEtiketi(_m)),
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
                    _bilgi(Icons.event, '${gunTarih(_m['match_date'])} · ${_m['start_time']}'),
                    _bilgi(Icons.place, ['${_m['place'] ?? ''}', if (takim) jsonEvet(_m['is_home']) ? M.evSahibi : M.deplasman].where((x) => x.isNotEmpty).join(' · ')),
                    _bilgi(Icons.info_outline, '${_m['note'] ?? ''}'),
                    if (takim) _bilgi(Icons.sports_score, '${_m['result_note'] ?? ''}'),
                  ]),
                ),
                if (_yazar && gunu && durum != 'cancelled')
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: FilledButton.icon(
                      onPressed: _mesgul ? null : _sonuc,
                      style: FilledButton.styleFrom(backgroundColor: Renk.turuncu, foregroundColor: Renk.lacivert),
                      icon: const Icon(Icons.scoreboard_outlined),
                      label: Text(durum == 'played' ? M.sonucuDuzenle : M.sonucGir),
                    ),
                  ),
                Baslik('${M.kadro}${kadroSayisi > 0 ? ' ($kadroSayisi)' : ''}'),
                if (kadroSayisi == 0) const Kart(child: SizedBox(width: double.infinity, child: Text(M.kadroSecilmedi, style: TextStyle(color: Renk.gri)))),
                if (!_yazar && kadroSayisi > 0)
                  Kart(
                    renk: cocuklar.isEmpty ? Colors.white : const Color(0xFFDDF5E7),
                    child: Row(children: [
                      Icon(cocuklar.isEmpty ? Icons.groups : Icons.check_circle, color: cocuklar.isEmpty ? Renk.gri : Renk.yesil),
                      const SizedBox(width: 10),
                      Expanded(child: Text(cocuklar.isEmpty ? '${M.kadroAciklandi} ($kadroSayisi ${M.sporcu})' : '${cocuklar.join(', ')} ${M.kadroda}', style: const TextStyle(fontWeight: FontWeight.w700, color: Renk.lacivert))),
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
                              Avatar(api: api, id: s['id'], ad: '${s['full_name']}', surum: s['photo_v'], boyut: 78, sporcu: true, forma: s['jersey_no']),
                              const SizedBox(height: 6),
                              Text('${s['full_name']}', textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13, height: 1.2, color: Renk.lacivert)),
                              if ((int.tryParse('${s['points']}') ?? 0) > 0) Text('${s['points']} ${api.bransMetni('player_score_label', M.puan)}', style: TextStyle(color: Renk.ana, fontWeight: FontWeight.w800, fontSize: 13)),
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
                      icon: const Icon(Icons.leaderboard),
                      label: const Text(M.skorGir),
                    ),
                  ),
              ],
            ]),
          ),
        ),
      ]),
    );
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
          child: Text(hepsi ? M.hepsiniKaldir : M.hepsiniSec, style: const TextStyle(color: Colors.white)),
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
                renk: secili ? const Color(0xFFDDF0FB) : Colors.white,
                onTap: _mesgul ? null : () => setState(() => secili ? _secili.remove(id) : _secili.add(id)),
                child: Row(children: [
                  Avatar(api: widget.api, id: s['id'], ad: '${s['full_name']}', surum: s['photo_v'], boyut: 60, sporcu: true, forma: s['jersey_no']),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${s['full_name']}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16, color: Renk.lacivert)),
                      Text([if (s['jersey_no'] != null) '#${s['jersey_no']}', if ('${s['position'] ?? ''}'.isNotEmpty) '${s['position']}'].join(' · '), style: const TextStyle(color: Renk.gri, fontSize: 13)),
                    ]),
                  ),
                  Icon(secili ? Icons.check_circle : Icons.circle_outlined, color: secili ? Renk.ana : const Color(0xFFB5BFD0), size: 30),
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
