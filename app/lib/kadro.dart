import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import 'aidat.dart';
import 'api.dart';
import 'form.dart';
import 'gelisim.dart';
import 'grafik.dart';
import 'kod.dart';
import 'kodlar.dart';
import 'maclar.dart';
import 'metinler.dart';
import 'paylas.dart';
import 'sporcu_yoklama.dart';
import 'tema.dart';
import 'yonetim.dart';
import 'yukle.dart';

/// Kadro: grup sekmeleri ve fotoğraflı sporcu kartları.
class KadroSayfasi extends StatefulWidget {
  const KadroSayfasi({super.key, required this.api, required this.yonetici, this.velisiz = false});
  final Api api;

  /// Yalnız veli hesabı olmayan aktif sporcular.
  final bool velisiz;
  final bool yonetici;
  @override
  State<KadroSayfasi> createState() => _KadroSayfasiState();
}

class _KadroSayfasiState extends State<KadroSayfasi> with Yukleyici {
  String _grup = '';
  String _ara = '';

  @override
  Future<Json> getir() async {
    final r = await Future.wait([widget.api.istek('groups'), widget.api.istek('athletes')]);
    return {'groups': r[0]['rows'], 'athletes': r[1]['rows']};
  }

  Future<void> _ekle() async {
    try {
      await git(SporcuEkleSayfasi(api: widget.api, grup: _grup));
    } catch (e) {
      if (mounted) bilgiGoster(context, e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final api = widget.api;
    final gruplar = jsonSatirlar(veri['groups']);
    final aranan = kucukHarf(_ara.trim());
    final liste = jsonSatirlar(veri['athletes']).where((s) => (!widget.velisiz || (jsonEvet(s['is_active']) && !jsonEvet(s['has_parent']) && !jsonEvet(s['has_account']))) && (_grup.isEmpty || '${s['group_id']}' == _grup) && kucukHarf('${s['full_name']} ${s['jersey_no'] ?? ''}').contains(aranan)).toList()
      ..sort((a, b) => (jsonEvet(a['is_active']) ? 0 : 1).compareTo(jsonEvet(b['is_active']) ? 0 : 1));
    return Material(
      color: Renk.zemin,
      child: Column(children: [
        UstBolum(
          brans: '${api.brans['key'] ?? ''}',
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SayfaBasligi(widget.velisiz ? M.velisizBaslik : api.bransMetni('roster_label', M.kadro), dugme: widget.yonetici ? EkleDugmesi(M.sporcuEkle, onPressed: _ekle) : null),
            const SizedBox(height: 12),
            TextField(
              onChanged: (v) => setState(() => _ara = v),
              decoration: const InputDecoration(hintText: M.ara, prefixIcon: Icon(Icons.search_rounded), isDense: true),
            ),
            if (gruplar.length > 1) ...[
              const SizedBox(height: 10),
              Secenekler(secenekler: {'': M.hepsi, for (final g in gruplar) '${g['id']}': '${g['name']}'}, secili: _grup, koyuZemin: false, sec: (g) => setState(() => _grup = g)),
            ],
          ]),
        ),
        SizedBox(height: 3, child: mesgul ? LinearProgressIndicator(minHeight: 3, color: Renk.ana) : null),
        Expanded(
          child: RefreshIndicator(
            onRefresh: yukle,
            child: CustomScrollView(physics: const AlwaysScrollableScrollPhysics(), slivers: [
              if (hata != null) SliverToBoxAdapter(child: Padding(padding: const EdgeInsets.all(16), child: Text(hata!, style: TextStyle(color: Theme.of(context).colorScheme.error)))),
              if (!mesgul && hata == null && liste.isEmpty) const SliverToBoxAdapter(child: BosDurum(simge: Icons.groups_outlined, metin: M.kayitYok)),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                sliver: SliverGrid(
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 240, mainAxisSpacing: 14, crossAxisSpacing: 14, mainAxisExtent: 216),
                  delegate: SliverChildBuilderDelegate(
                    (c, i) => SporcuKarti(api: api, sporcu: liste[i], onTap: () => git(SporcuDetaySayfasi(api: api, sporcu: liste[i], yonetici: widget.yonetici, fotoYukleyebilir: true))),
                    childCount: liste.length,
                  ),
                ),
              ),
            ]),
          ),
        ),
      ]),
    );
  }
}

/// Sporcunun kart boyunda fotoğrafı; yoksa forma numaralı kulüp kartı.
class SporcuGorseli extends StatelessWidget {
  const SporcuGorseli({super.key, required this.api, required this.sporcu, this.koyu = false});
  final Api api;
  final Json sporcu;
  final bool koyu;
  @override
  Widget build(BuildContext context) {
    final figur = FormaKarti(brans: '${api.brans['key'] ?? ''}', ad: '${sporcu['full_name'] ?? ''}', forma: sporcu['jersey_no'], koyu: koyu);
    if ('${sporcu['photo_v'] ?? ''}'.isEmpty) return figur;
    return Image.network(
      api.fotoAdresi(sporcu['id'], sporcu['photo_v']),
      headers: api.yetkiBasliklari,
      width: double.infinity,
      height: double.infinity,
      fit: BoxFit.cover,
      alignment: const Alignment(0, -0.4),
      gaplessPlayback: true,
      frameBuilder: (_, resim, kare, __) => kare == null ? figur : resim,
      errorBuilder: (_, __, ___) => figur,
    );
  }
}

/// Kadrodaki büyük sporcu kartı.
class SporcuKarti extends StatelessWidget {
  const SporcuKarti({super.key, required this.api, required this.sporcu, required this.onTap});
  final Api api;
  final Json sporcu;
  final VoidCallback onTap;

  Widget _rozet(Widget child, Color renk) => Container(padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4), decoration: BoxDecoration(color: renk, borderRadius: BorderRadius.circular(999)), child: child);

  @override
  Widget build(BuildContext context) {
    final s = sporcu;
    final pasif = !jsonEvet(s['is_active']);
    final oran = s['attendance_rate'];
    final mevki = '${s['position'] ?? ''}';
    final borclu = ((s['overdue'] as num?) ?? 0) > 0;
    return Opacity(
      opacity: pasif ? 0.6 : 1,
      child: Kart(
        onTap: onTap,
        padding: EdgeInsets.zero,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Expanded(
            child: Stack(fit: StackFit.expand, children: [
              SporcuGorseli(api: api, sporcu: s),
              Positioned(
                left: 10,
                top: 10,
                right: 10,
                child: Row(children: [
                  if (s['jersey_no'] != null && '${s['photo_v'] ?? ''}'.isNotEmpty) _rozet(Text('${s['jersey_no']}', style: TextStyle(color: Renk.ana, fontWeight: FontWeight.w700, fontSize: 12.5)), Colors.white),
                  const Spacer(),
                  if (borclu) _rozet(const Text(M.borclu, style: TextStyle(color: Renk.kirmizi, fontWeight: FontWeight.w600, fontSize: 11)), Colors.white),
                ]),
              ),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 11, 12, 13),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${s['full_name']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Renk.yazi, fontWeight: FontWeight.w600, fontSize: 14, letterSpacing: -0.2, height: 1.25)),
                  const SizedBox(height: 2),
                  Text(pasif ? M.pasif : ['${s['group_name']}', if (mevki.isNotEmpty) mevki].join(' · '), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Renk.gri, fontSize: 12)),
                ]),
              ),
              if (oran != null) ...[
                const SizedBox(width: 6),
                Text('%$oran', style: TextStyle(color: switch (katilimRengi(oran)) { Renk.turuncu => Renk.koyuTuruncu, final r => r }, fontWeight: FontWeight.w600, fontSize: 12.5)),
              ],
            ]),
          ),
        ]),
      ),
    );
  }
}

class SporcuDetaySayfasi extends StatefulWidget {
  const SporcuDetaySayfasi({super.key, required this.api, required this.sporcu, required this.yonetici, required this.fotoYukleyebilir});
  final Api api;
  final Json sporcu;
  final bool yonetici;
  final bool fotoYukleyebilir;
  @override
  State<SporcuDetaySayfasi> createState() => _SporcuDetaySayfasiState();
}

class _SporcuDetaySayfasiState extends State<SporcuDetaySayfasi> {
  late Json _s = Map<String, dynamic>.from(widget.sporcu);
  Json _karne = {};
  bool _mesgul = false;

  @override
  void initState() {
    super.initState();
    _karneYukle();
  }

  Future<void> _karneYukle() async {
    try {
      final k = await widget.api.istek('athlete-card', sorgu: {'id': '${_s['id']}'});
      if (mounted) setState(() => _karne = k);
    } catch (e) {
      if (mounted) bilgiGoster(context, e.toString());
    }
  }

  /// Sporcunun kendi hesabı yoksa telefonuyla açar, varsa yeni kod verir.
  Future<void> _kodVer() async {
    // Yeni sunucuda çocuğun üç kodu ayrı sayfadadır.
    try {
      await widget.api.istek('codes', sorgu: {'athlete_id': '${_s['id']}'});
      if (mounted) await Navigator.push(context, MaterialPageRoute<void>(builder: (_) => SporcuKodlariSayfasi(api: widget.api, sporcuId: '${_s['id']}')));
      return;
    } on ApiHatasi catch (e) {
      if (e.durum != 404) {
        if (mounted) bilgiGoster(context, e.mesaj);
        return;
      }
    }
    if (!mounted) return;
    Json sonuc = {};
    try {
      if (jsonEvet(_s['has_account'])) {
        if (!await onayIste(context, '${_s['full_name']}: ${M.kodVer}? ${M.eskiSifreKapanir}')) return;
        sonuc = await widget.api.istek('athletes/account', method: 'POST', govde: {'id': _s['id']});
      } else {
        final tamam = await formAc(
          context,
          baslik: M.sporcuyaKod,
          aciklama: M.sporcuKodAciklama,
          alanlar: const [Alan('phone', M.sporcuTelefonu, zorunlu: true)],
          ilk: {'id': _s['id']},
          kaydet: (d) async => sonuc = await widget.api.istek('athletes/account', method: 'POST', govde: d),
        );
        if (!tamam) return;
      }
      if (!mounted) return;
      setState(() => _s['has_account'] = 1);
      await kodGoster(context, widget.api, '${_s['full_name']}', '${sonuc['login_code']}');
    } catch (e) {
      if (mounted) bilgiGoster(context, e.toString());
    }
  }

  Future<void> _verileriSil() async {
    final tamam = await formAc(
      context,
      baslik: M.veriSil,
      aciklama: M.veriSilAciklama,
      alanlar: const [Alan('confirm_name', M.adiYazin, zorunlu: true)],
      ilk: {'id': _s['id']},
      kaydet: (d) => widget.api.istek('athletes/erase', method: 'POST', govde: d),
    );
    if (!tamam || !mounted) return;
    bilgiGoster(context, M.silindi);
    Navigator.pop(context);
  }

  Future<void> _ac(Widget sayfa) async {
    await Navigator.push(context, MaterialPageRoute<void>(builder: (_) => sayfa));
    if (mounted) await _karneYukle();
  }

  Future<void> _tazele() async {
    try {
      final rows = jsonSatirlar((await widget.api.istek('athletes'))['rows']);
      final yeni = rows.where((x) => '${x['id']}' == '${_s['id']}').toList();
      if (mounted && yeni.isNotEmpty) setState(() => _s = yeni.first);
    } catch (_) {
      // Liste yenilenemezse eldeki bilgi gösterilmeye devam eder.
    }
  }

  Future<void> _foto() async {
    final kaynak = await fotoKaynagiSec(context);
    if (kaynak == null || !mounted) return;
    setState(() => _mesgul = true);
    try {
      final dosya = await ImagePicker().pickImage(source: kaynak, maxWidth: 1000, maxHeight: 1000, imageQuality: 82);
      if (dosya != null) {
        final bayt = await dosya.readAsBytes();
        final r = await widget.api.istek('athletes/photo', method: 'POST', govde: {'id': _s['id'], 'image_base64': base64Encode(bayt)});
        if (mounted) {
          setState(() => _s['photo_v'] = r['photo_v']);
          bilgiGoster(context, M.fotoYuklendi);
        }
      }
    } catch (e) {
      if (mounted) bilgiGoster(context, e.toString());
    } finally {
      if (mounted) setState(() => _mesgul = false);
    }
  }

  Widget _bilgi(IconData simge, String etiket, String deger) => Padding(
        padding: const EdgeInsets.fromLTRB(14, 11, 16, 11),
        child: Row(children: [
          SimgeRozeti(simge, boyut: 40),
          const SizedBox(width: 13),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(etiket, style: const TextStyle(color: Renk.gri, fontSize: 12.5)),
              const SizedBox(height: 1),
              Text(deger, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5, color: Renk.yazi)),
            ]),
          ),
        ]),
      );

  Widget _sayi(dynamic n, String ad) => Expanded(
        child: Column(children: [
          FittedBox(fit: BoxFit.scaleDown, child: Text('${n ?? '-'}', style: const TextStyle(color: Renk.yazi, fontSize: 25, height: 1.15, letterSpacing: -0.7, fontWeight: FontWeight.w800))),
          const SizedBox(height: 3),
          FittedBox(fit: BoxFit.scaleDown, child: Text(ad, style: const TextStyle(color: Renk.gri, fontSize: 12, fontWeight: FontWeight.w500))),
        ]),
      );

  Widget _cam(String yazi, {bool dolu = false}) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(color: dolu ? Colors.white : const Color(0x33FFFFFF), borderRadius: BorderRadius.circular(999)),
        child: Text(yazi, style: TextStyle(color: dolu ? Renk.ana : Colors.white, fontSize: 12.5, fontWeight: FontWeight.w600)),
      );

  /// Son idmanlar, dört durumun payı ve sayıları.
  Widget _katilimKarti(Json katilim) {
    final son = jsonSatirlar(_karne['recent']);
    final toplam = DurumRozeti.gorunum.keys.fold<int>(0, (a, k) => a + (int.tryParse('${katilim[k]}') ?? 0));
    final seri = int.tryParse('${_karne['streak']}') ?? 0;
    final grup = int.tryParse('${_karne['group_rate']}');
    return Kart(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      onTap: () => _ac(SporcuGecmisSayfasi(api: widget.api, sporcu: _s)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (son.isNotEmpty) ...[
          Text(M.sonIdmanlar(son.length), style: const TextStyle(color: Renk.gri, fontSize: 12.5, fontWeight: FontWeight.w500)),
          const SizedBox(height: 10),
          Row(children: [
            for (final d in son)
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: Column(children: [
                      DurumRozeti(durum: '${d['status']}', boyut: 28),
                      const SizedBox(height: 4),
                      Text('${DateTime.tryParse('${d['training_date']}')?.day ?? ''}', style: const TextStyle(color: Renk.gri, fontSize: 11.5)),
                    ]),
                  ),
                ),
              ),
          ]),
          const SizedBox(height: 16),
        ],
        if (toplam > 0) ...[
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: SizedBox(
              height: 11,
              child: Row(children: [
                for (final e in DurumRozeti.gorunum.entries)
                  if ((int.tryParse('${katilim[e.key]}') ?? 0) > 0) Expanded(flex: int.parse('${katilim[e.key]}'), child: Container(margin: const EdgeInsets.only(right: 2), color: e.value.$2)),
              ]),
            ),
          ),
          const SizedBox(height: 12),
        ],
        Row(children: [
          for (final e in DurumRozeti.gorunum.entries)
            Expanded(
              child: Column(children: [
                Text('${katilim[e.key] ?? '-'}', style: const TextStyle(color: Renk.yazi, fontSize: 18, letterSpacing: -0.3, fontWeight: FontWeight.w700)),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Container(width: 8, height: 8, decoration: BoxDecoration(color: e.value.$2, shape: BoxShape.circle)),
                    const SizedBox(width: 5),
                    Text(M.yoklamaDurumlari[e.key]!, style: const TextStyle(color: Renk.gri, fontSize: 12)),
                  ]),
                ),
              ]),
            ),
        ]),
        if (seri > 1 || grup != null) ...[
          const SizedBox(height: 12),
          const Divider(height: 1),
          const SizedBox(height: 8),
          if (seri > 1) BilgiSatiri(Icons.local_fire_department_rounded, M.seri(seri), renk: Renk.koyuTuruncu),
          if (grup != null) BilgiSatiri(Icons.groups_rounded, M.grupOrtalamasi(grup)),
        ],
      ]),
    );
  }

  Widget _macSatiri(Json m) {
    final sonuc = macSonucu(m);
    final renk = switch (sonuc) { MacSonucu.galibiyet => Renk.yesil, MacSonucu.maglubiyet => Renk.kirmizi, _ => Renk.ana };
    final puan = int.tryParse('${m['points']}') ?? 0;
    final ev = jsonEvet(m['is_home']);
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 16, 12),
      child: Row(children: [
        TakvimYapragi(tarih: '${m['match_date']}', renk: renk),
        const SizedBox(width: 13),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${m['opponent'] ?? ''}'.isEmpty ? '${m['title']}' : '${m['opponent']}', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5, height: 1.25, color: Renk.yazi)),
            const SizedBox(height: 3),
            Text(puan > 0 ? '$puan ${widget.api.bransMetni('player_score_label', M.puan)}' : (ev ? M.evSahibi : M.deplasman), style: TextStyle(color: puan > 0 ? Renk.ana : Renk.gri, fontSize: 12.5, fontWeight: puan > 0 ? FontWeight.w600 : FontWeight.w400)),
          ]),
        ),
        const SizedBox(width: 10),
        if (m['our_score'] != null)
          Text(ev ? '${m['our_score']}-${m['their_score']}' : '${m['their_score']}-${m['our_score']}', style: TextStyle(fontWeight: FontWeight.w800, letterSpacing: -0.5, fontSize: 19, color: renk))
        else
          Flexible(child: Text('${m['result_note'] ?? ''}', textAlign: TextAlign.end, style: const TextStyle(fontWeight: FontWeight.w600, color: Renk.yazi))),
      ]),
    );
  }

  int? _yas() {
    final d = DateTime.tryParse('${_s['birth_date']}');
    if (d == null) return null;
    final b = DateTime.now();
    return b.year - d.year - ((b.month < d.month || (b.month == d.month && b.day < d.day)) ? 1 : 0);
  }

  @override
  Widget build(BuildContext context) {
    final api = widget.api;
    final oran = _s['attendance_rate'];
    final yas = _yas();
    final katilim = jsonHarita(_karne['attendance']);
    final maclar = jsonSatirlar(_karne['matches']);
    final borc = _karne['debt'] as num?;
    final veliTel = '${_s['guardian_phone'] ?? ''}';
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
      body: ListView(padding: EdgeInsets.zero, children: [
        SizedBox(
          height: 372,
          child: Stack(fit: StackFit.expand, children: [
            ClipRRect(borderRadius: const BorderRadius.vertical(bottom: Radius.circular(34)), child: SporcuGorseli(api: api, sporcu: _s, koyu: true)),
            DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: const BorderRadius.vertical(bottom: Radius.circular(34)),
                gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: const [0, 0.22, 0.5, 1], colors: [Renk.perde.withValues(alpha: 0.5), Renk.perde.withValues(alpha: 0), Renk.perde.withValues(alpha: 0.12), Renk.perde.withValues(alpha: 0.92)]),
              ),
            ),
            SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 8, 8, 62),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.arrow_back_rounded, color: Colors.white), tooltip: M.geri),
                    const Spacer(),
                    if (widget.fotoYukleyebilir) IconButton(onPressed: _mesgul ? null : _foto, icon: const Icon(Icons.photo_camera_rounded, color: Colors.white), tooltip: M.fotoDegistir),
                    if (widget.yonetici)
                      IconButton(
                        onPressed: () async {
                          if (await sporcuFormu(context, api, _s)) await _tazele();
                        },
                        icon: const Icon(Icons.edit_rounded, color: Colors.white),
                        tooltip: M.duzenle,
                      ),
                  ]),
                  const Spacer(),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${_s['full_name']}', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 28, letterSpacing: -0.8, fontWeight: FontWeight.w800, height: 1.12)),
                      const SizedBox(height: 10),
                      Wrap(spacing: 7, runSpacing: 7, children: [
                        if (_s['jersey_no'] != null) _cam('#${_s['jersey_no']}', dolu: true),
                        _cam('${_s['group_name']}'),
                        if ('${_s['position'] ?? ''}'.isNotEmpty) _cam('${_s['position']}'),
                        if (yas != null) _cam('$yas ${M.yas}'),
                      ]),
                    ]),
                  ),
                ]),
              ),
            ),
          ]),
        ),
        if (_mesgul) LinearProgressIndicator(minHeight: 3, color: Renk.ana),
        // Sayılar kartı görselin alt kenarına biner.
        Transform.translate(
          offset: const Offset(0, -44),
          child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Kart(
              padding: const EdgeInsets.fromLTRB(8, 15, 8, 15),
              child: Row(children: [
                Expanded(
                  child: Column(children: [
                    MediaQuery.withNoTextScaling(child: Halka(oran: int.tryParse('$oran'), boyut: 62, renk: katilimRengi(oran), zemin: Renk.griZemin, yaziRengi: Renk.yazi)),
                    const SizedBox(height: 6),
                    const Text(M.katilim, style: TextStyle(color: Renk.gri, fontSize: 12, fontWeight: FontWeight.w500)),
                  ]),
                ),
                _sayi(_karne['match_count'], M.oynadigiMac),
                if (jsonEvet(api.brans['team'])) _sayi(_karne['points'], api.bransMetni('player_score_label', M.puan)),
                _sayi(_karne['streak'], M.seriKisa),
              ]),
            ),
            if (borc != null) ...[
              const SizedBox(height: 12),
              Kart(
                renk: borc > 0 ? Renk.kirmiziZemin : Renk.yesilZemin,
                onTap: () => _ac(SporcuAidatSayfasi(api: api, sporcuId: '${_s['id']}', yonetici: widget.yonetici)),
                child: Row(children: [
                  Icon(borc > 0 ? Icons.account_balance_wallet_rounded : Icons.check_circle_rounded, color: borc > 0 ? Renk.kirmizi : Renk.yesil, size: 26),
                  const SizedBox(width: 12),
                  Expanded(child: Text(borc > 0 ? '${M.borc}: ${api.para(borc)}' : M.borcYok, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16, color: borc > 0 ? Renk.kirmizi : Renk.yesil))),
                  Text(M.aidat, style: TextStyle(color: borc > 0 ? Renk.kirmizi : Renk.yesil, fontWeight: FontWeight.w500)),
                  Icon(Icons.chevron_right_rounded, color: borc > 0 ? Renk.kirmizi : Renk.yesil),
                ]),
              ),
            ],
            if (veliTel.isNotEmpty && widget.fotoYukleyebilir) ...[
              const SizedBox(height: 12),
              Row(children: [
                Expanded(child: FilledButton.icon(onPressed: () => telefonAc(context, veliTel), icon: const Icon(Icons.call_rounded), label: const FittedBox(child: Text(M.veliyiAra)))),
                const SizedBox(width: 10),
                Expanded(child: FilledButton.icon(style: FilledButton.styleFrom(backgroundColor: const Color(0xFF128C4B)), onPressed: () => whatsappAc(context, veliTel), icon: const Icon(Icons.chat_rounded), label: const FittedBox(child: Text(M.whatsapp)))),
              ]),
            ],
            const SizedBox(height: 12),
            Kart(
              onTap: () => _ac(GelisimSayfasi(api: api, sporcuId: '${_s['id']}')),
              child: Row(children: [
                const SimgeRozeti(Icons.style_rounded, boyut: 42),
                const SizedBox(width: 13),
                const Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(M.gelisim, style: TextStyle(color: Renk.yazi, fontSize: 15.5, fontWeight: FontWeight.w700)),
                    Text(M.gelisimAlt, style: TextStyle(color: Renk.gri, fontSize: 12.5, height: 1.35)),
                  ]),
                ),
                const Icon(Icons.chevron_right_rounded, color: Renk.gri),
              ]),
            ),
            Baslik(M.katilimOrani, tumu: () => _ac(SporcuGecmisSayfasi(api: api, sporcu: _s))),
            _katilimKarti(katilim),
            if (maclar.isNotEmpty) ...[
              Baslik(api.bransMetni('events_label', M.maclar)),
              ListeKarti(girinti: 77, satirlar: [for (final m in maclar) _macSatiri(m)]),
            ],
            const Baslik(M.bilgiler),
            ListeKarti(girinti: 67, satirlar: [
              for (final (simge, ad, deger) in [
                (Icons.cake_outlined, M.dogumTarihi, tarihGoster(_s['birth_date'])),
                (Icons.groups_outlined, M.grup, '${_s['group_name']}'),
                (bransSimgesi('${api.brans['key']}'), api.bransMetni('position_label', 'Mevki'), '${_s['position'] ?? ''}'),
                (Icons.family_restroom_rounded, M.veliAdi, '${_s['guardian_name'] ?? ''}'),
                (Icons.phone_outlined, M.veliTelefonu, veliTel),
                (Icons.verified_outlined, M.durum, jsonEvet(_s['is_active']) ? M.aktif : M.pasif),
              ])
                if (deger.isNotEmpty) _bilgi(simge, ad, deger),
            ]),
            if (widget.yonetici) ...[
              const SizedBox(height: 16),
              if (_s['has_account'] != null && jsonEvet(_s['is_active'])) OutlinedButton.icon(style: OutlinedButton.styleFrom(minimumSize: const Size(64, 50)), onPressed: _kodVer, icon: const Icon(Icons.vpn_key_outlined, size: 20), label: const Text(M.uyeKodlariAlt)),
              const SizedBox(height: 6),
              TextButton.icon(style: TextButton.styleFrom(foregroundColor: Renk.kirmizi, minimumSize: const Size(64, 48)), onPressed: _verileriSil, icon: const Icon(Icons.delete_forever_rounded), label: const Text(M.veriSil)),
            ],
          ]),
        )),
      ]),
    ));
  }
}
