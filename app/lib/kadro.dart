import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import 'aidat.dart';
import 'api.dart';
import 'form.dart';
import 'kod.dart';
import 'metinler.dart';
import 'paylas.dart';
import 'sporcu_yoklama.dart';
import 'tema.dart';
import 'yonetim.dart';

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
      if (await sporcuFormu(context, widget.api, {'is_active': true, if (_grup.isNotEmpty) 'group_id': _grup}) && mounted) await yukle();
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

  Widget _bilgi(String etiket, String deger) {
    if (deger.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(etiket, style: const TextStyle(color: Renk.gri)),
        const SizedBox(width: 16),
        Expanded(child: Text(deger, textAlign: TextAlign.end, style: const TextStyle(fontWeight: FontWeight.w600, color: Renk.yazi))),
      ]),
    );
  }

  Widget _sayi(dynamic n, String ad) => Expanded(
        child: Column(children: [
          Text('${n ?? '-'}', style: const TextStyle(color: Renk.yazi, fontSize: 20, letterSpacing: -0.4, fontWeight: FontWeight.w700)),
          Text(ad, textAlign: TextAlign.center, style: const TextStyle(color: Renk.gri, fontSize: 12)),
        ]),
      );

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
          height: 330,
          child: Stack(fit: StackFit.expand, children: [
            ClipRRect(borderRadius: const BorderRadius.vertical(bottom: Radius.circular(28)), child: SporcuGorseli(api: api, sporcu: _s, koyu: true)),
            const DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
                gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: [0, 0.22, 0.55, 1], colors: [Color(0x99062028), Color(0x00062028), Color(0x22062028), Color(0xF2062028)]),
              ),
            ),
            SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 8, 8, 20),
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
                      if (_s['jersey_no'] != null) Text('#${_s['jersey_no']}', style: TextStyle(color: Renk.vurgu, fontSize: 18, fontWeight: FontWeight.w700)),
                      Text('${_s['full_name']}', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 26, letterSpacing: -0.6, fontWeight: FontWeight.w700, height: 1.15)),
                      const SizedBox(height: 4),
                      Text(['${_s['group_name']}', if ('${_s['position'] ?? ''}'.isNotEmpty) '${_s['position']}', if (yas != null) '$yas ${M.yas}'].join(' · '), style: const TextStyle(color: Renk.panelYazi, fontSize: 15, fontWeight: FontWeight.w600)),
                    ]),
                  ),
                ]),
              ),
            ),
          ]),
        ),
        if (_mesgul) LinearProgressIndicator(minHeight: 3, color: Renk.ana),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Kart(
              child: Row(children: [
                _sayi(oran == null ? '-' : '%$oran', M.katilim),
                _sayi(_karne['match_count'], M.oynadigiMac),
                if (jsonEvet(api.brans['team'])) _sayi(_karne['points'], api.bransMetni('player_score_label', M.puan)),
              ]),
            ),
            if (borc != null) ...[
              const SizedBox(height: 10),
              Kart(
                onTap: () => _ac(SporcuAidatSayfasi(api: api, sporcuId: '${_s['id']}', yonetici: widget.yonetici)),
                child: Row(children: [
                  Icon(borc > 0 ? Icons.error_rounded : Icons.check_circle_rounded, color: borc > 0 ? Renk.kirmizi : Renk.yesil, size: 30),
                  const SizedBox(width: 12),
                  Expanded(child: Text(borc > 0 ? '${M.borc}: ${api.para(borc)}' : M.borcYok, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 17, color: Renk.yazi))),
                  const Text(M.aidat, style: TextStyle(color: Renk.gri)),
                  const Icon(Icons.chevron_right_rounded, color: Renk.gri),
                ]),
              ),
            ],
            if (veliTel.isNotEmpty && widget.fotoYukleyebilir) ...[
              const SizedBox(height: 10),
              Row(children: [
                Expanded(child: FilledButton.icon(onPressed: () => telefonAc(context, veliTel), icon: const Icon(Icons.call_rounded), label: const FittedBox(child: Text(M.veliyiAra)))),
                const SizedBox(width: 10),
                Expanded(child: FilledButton.icon(style: FilledButton.styleFrom(backgroundColor: const Color(0xFF128C4B)), onPressed: () => whatsappAc(context, veliTel), icon: const Icon(Icons.chat_rounded), label: const FittedBox(child: Text(M.whatsapp)))),
              ]),
            ],
            Baslik(M.katilimOrani, tumu: () => _ac(SporcuGecmisSayfasi(api: api, sporcu: _s))),
            Kart(child: Row(children: [for (final d in M.yoklamaDurumlari.entries) _sayi(katilim[d.key], d.value)])),
            if (maclar.isNotEmpty) ...[
              Baslik(api.bransMetni('events_label', M.maclar)),
              for (final m in maclar)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Kart(
                    child: Row(children: [
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('${m['opponent'] ?? ''}'.isEmpty ? '${m['title']}' : '${m['opponent']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600, color: Renk.yazi)),
                          Text([tarihGoster(m['match_date']), if ((int.tryParse('${m['points']}') ?? 0) > 0) '${m['points']} ${api.bransMetni('player_score_label', M.puan)}'].join(' · '), style: const TextStyle(color: Renk.gri, fontSize: 13)),
                        ]),
                      ),
                      const SizedBox(width: 10),
                      if (m['our_score'] != null)
                        Text('${m['our_score']}-${m['their_score']}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 18, color: Renk.yazi))
                      else
                        Flexible(child: Text('${m['result_note'] ?? ''}', textAlign: TextAlign.end, style: const TextStyle(fontWeight: FontWeight.w600, color: Renk.yazi))),
                    ]),
                  ),
                ),
            ],
            const Baslik(M.bilgiler),
            Kart(
              child: Column(children: [
                _bilgi(M.dogumTarihi, tarihGoster(_s['birth_date'])),
                _bilgi(M.grup, '${_s['group_name']}'),
                _bilgi(api.bransMetni('position_label', 'Mevki'), '${_s['position'] ?? ''}'),
                _bilgi(M.veliAdi, '${_s['guardian_name'] ?? ''}'),
                _bilgi(M.veliTelefonu, veliTel),
                _bilgi(M.durum, jsonEvet(_s['is_active']) ? M.aktif : M.pasif),
              ]),
            ),
            if (widget.yonetici) ...[
              const SizedBox(height: 16),
              if (_s['has_account'] != null && jsonEvet(_s['is_active'])) OutlinedButton.icon(style: OutlinedButton.styleFrom(minimumSize: const Size(64, 50)), onPressed: _kodVer, icon: const Icon(Icons.vpn_key_outlined, size: 20), label: const Text(M.sporcuyaKod)),
              const SizedBox(height: 6),
              TextButton.icon(style: TextButton.styleFrom(foregroundColor: Renk.kirmizi, minimumSize: const Size(64, 48)), onPressed: _verileriSil, icon: const Icon(Icons.delete_forever_rounded), label: const Text(M.veriSil)),
            ],
          ]),
        ),
      ]),
    ));
  }
}
