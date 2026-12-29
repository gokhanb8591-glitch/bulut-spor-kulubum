import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import 'aidat.dart';
import 'api.dart';
import 'form.dart';
import 'metinler.dart';
import 'paylas.dart';
import 'sporcu_yoklama.dart';
import 'tema.dart';
import 'yonetim.dart';

/// Kadro: grup sekmeleri ve fotoğraflı sporcu kartları.
class KadroSayfasi extends StatefulWidget {
  const KadroSayfasi({super.key, required this.api, required this.yonetici});
  final Api api;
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
    final liste = jsonSatirlar(veri['athletes']).where((s) => (_grup.isEmpty || '${s['group_id']}' == _grup) && kucukHarf('${s['full_name']} ${s['jersey_no'] ?? ''}').contains(aranan)).toList()
      ..sort((a, b) => (jsonEvet(a['is_active']) ? 0 : 1).compareTo(jsonEvet(b['is_active']) ? 0 : 1));
    return Material(
      color: Renk.zemin,
      child: Column(children: [
        UstBolum(
          brans: '${api.brans['key'] ?? ''}',
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SayfaBasligi(api.bransMetni('roster_label', M.kadro), dugme: widget.yonetici ? EkleDugmesi(M.sporcuEkle, onPressed: _ekle) : null),
            const SizedBox(height: 12),
            TextField(
              onChanged: (v) => setState(() => _ara = v),
              decoration: const InputDecoration(hintText: M.ara, prefixIcon: Icon(Icons.search), isDense: true),
            ),
            if (gruplar.length > 1) ...[
              const SizedBox(height: 10),
              Secenekler(secenekler: {'': M.hepsi, for (final g in gruplar) '${g['id']}': '${g['name']}'}, secili: _grup, sec: (g) => setState(() => _grup = g)),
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
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                sliver: SliverGrid(
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 240, mainAxisSpacing: 12, crossAxisSpacing: 12, mainAxisExtent: 226),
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

/// Sporcunun kart boyunda fotoğrafı; yoksa kulüp renginde formalı figür.
class SporcuGorseli extends StatelessWidget {
  const SporcuGorseli({super.key, required this.api, required this.sporcu});
  final Api api;
  final Json sporcu;
  @override
  Widget build(BuildContext context) {
    final figur = CustomPaint(size: Size.infinite, painter: FormaFiguru(forma: '', ana: Renk.ana, ust: Renk.ust));
    if ('${sporcu['photo_v'] ?? ''}'.isEmpty) return figur;
    return Image.network(
      api.fotoAdresi(sporcu['id'], sporcu['photo_v']),
      headers: api.yetkiBasliklari,
      width: double.infinity,
      height: double.infinity,
      fit: BoxFit.cover,
      alignment: const Alignment(0, -0.4),
      gaplessPlayback: true,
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
      opacity: pasif ? 0.55 : 1,
      child: Material(
        borderRadius: BorderRadius.circular(22),
        clipBehavior: Clip.antiAlias,
        color: Colors.white,
        child: Stack(fit: StackFit.expand, children: [
          SporcuGorseli(api: api, sporcu: s),
          const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: [0.45, 0.72, 1], colors: [Color(0x00000000), Color(0x99060D1F), Color(0xF2060D1F)]))),
          Positioned(
            left: 10,
            top: 10,
            right: 10,
            child: Row(children: [
              if (s['jersey_no'] != null) _rozet(Text('${s['jersey_no']}', style: const TextStyle(color: Renk.lacivert, fontWeight: FontWeight.w900, fontSize: 16)), Renk.turuncu),
              const Spacer(),
              if (oran != null)
                _rozet(
                  Row(mainAxisSize: MainAxisSize.min, children: [
                    Container(width: 8, height: 8, decoration: BoxDecoration(color: katilimRengi(oran), shape: BoxShape.circle)),
                    const SizedBox(width: 5),
                    Text('%$oran', style: const TextStyle(color: Renk.lacivert, fontWeight: FontWeight.w800, fontSize: 12)),
                  ]),
                  Colors.white,
                ),
            ]),
          ),
          Positioned(
            left: 12,
            right: 12,
            bottom: 12,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (borclu) Padding(padding: const EdgeInsets.only(bottom: 5), child: _rozet(const Text(M.borclu, style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 11)), Renk.kirmizi)),
              Text('${s['full_name']}', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 16, height: 1.15)),
              const SizedBox(height: 2),
              Text(pasif ? M.pasif : [if (mevki.isNotEmpty) mevki, '${s['group_name']}'].join(' · '), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Color(0xFFDCE9F7), fontSize: 12, fontWeight: FontWeight.w600)),
            ]),
          ),
          Material(type: MaterialType.transparency, child: InkWell(onTap: onTap)),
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
        Expanded(child: Text(deger, textAlign: TextAlign.end, style: const TextStyle(fontWeight: FontWeight.w700, color: Renk.lacivert))),
      ]),
    );
  }

  Widget _sayi(dynamic n, String ad) => Expanded(
        child: Column(children: [
          Text('${n ?? '-'}', style: const TextStyle(color: Renk.lacivert, fontSize: 24, fontWeight: FontWeight.w900)),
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
    return Scaffold(
      body: ListView(padding: EdgeInsets.zero, children: [
        SizedBox(
          height: 380,
          child: Stack(fit: StackFit.expand, children: [
            ClipRRect(borderRadius: const BorderRadius.vertical(bottom: Radius.circular(28)), child: SporcuGorseli(api: api, sporcu: _s)),
            const DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
                gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: [0, 0.22, 0.55, 1], colors: [Color(0x99060D1F), Color(0x00060D1F), Color(0x22060D1F), Color(0xF2060D1F)]),
              ),
            ),
            SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 8, 8, 20),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.arrow_back, color: Colors.white), tooltip: M.geri),
                    const Spacer(),
                    if (widget.fotoYukleyebilir) IconButton(onPressed: _mesgul ? null : _foto, icon: const Icon(Icons.photo_camera, color: Colors.white), tooltip: M.fotoDegistir),
                    if (widget.yonetici)
                      IconButton(
                        onPressed: () async {
                          if (await sporcuFormu(context, api, _s)) await _tazele();
                        },
                        icon: const Icon(Icons.edit, color: Colors.white),
                        tooltip: M.duzenle,
                      ),
                  ]),
                  const Spacer(),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      if (_s['jersey_no'] != null) Text('#${_s['jersey_no']}', style: const TextStyle(color: Renk.turuncu, fontSize: 24, fontWeight: FontWeight.w900)),
                      Text('${_s['full_name']}', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.w900, height: 1.1)),
                      const SizedBox(height: 4),
                      Text(['${_s['group_name']}', if ('${_s['position'] ?? ''}'.isNotEmpty) '${_s['position']}', if (yas != null) '$yas ${M.yas}'].join(' · '), style: const TextStyle(color: Color(0xFFDCE9F7), fontSize: 15, fontWeight: FontWeight.w600)),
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
                  Icon(borc > 0 ? Icons.error : Icons.check_circle, color: borc > 0 ? Renk.kirmizi : Renk.yesil, size: 30),
                  const SizedBox(width: 12),
                  Expanded(child: Text(borc > 0 ? '${M.borc}: ${api.para(borc)}' : M.borcYok, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17, color: Renk.lacivert))),
                  const Text(M.aidat, style: TextStyle(color: Renk.gri)),
                  const Icon(Icons.chevron_right, color: Renk.gri),
                ]),
              ),
            ],
            if (veliTel.isNotEmpty && widget.fotoYukleyebilir) ...[
              const SizedBox(height: 10),
              Row(children: [
                Expanded(child: FilledButton.icon(onPressed: () => telefonAc(context, veliTel), icon: const Icon(Icons.call), label: const FittedBox(child: Text(M.veliyiAra)))),
                const SizedBox(width: 10),
                Expanded(child: FilledButton.icon(style: FilledButton.styleFrom(backgroundColor: const Color(0xFF128C4B)), onPressed: () => whatsappAc(context, veliTel), icon: const Icon(Icons.chat), label: const FittedBox(child: Text(M.whatsapp)))),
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
                          Text('${m['opponent'] ?? ''}'.isEmpty ? '${m['title']}' : '${m['opponent']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, color: Renk.lacivert)),
                          Text([tarihGoster(m['match_date']), if ((int.tryParse('${m['points']}') ?? 0) > 0) '${m['points']} ${api.bransMetni('player_score_label', M.puan)}'].join(' · '), style: const TextStyle(color: Renk.gri, fontSize: 13)),
                        ]),
                      ),
                      const SizedBox(width: 10),
                      if (m['our_score'] != null)
                        Text('${m['our_score']}-${m['their_score']}', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18, color: Renk.lacivert))
                      else
                        Flexible(child: Text('${m['result_note'] ?? ''}', textAlign: TextAlign.end, style: const TextStyle(fontWeight: FontWeight.w700, color: Renk.lacivert))),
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
              TextButton.icon(style: TextButton.styleFrom(foregroundColor: Renk.kirmizi, minimumSize: const Size(64, 48)), onPressed: _verileriSil, icon: const Icon(Icons.delete_forever), label: const Text(M.veriSil)),
            ],
          ]),
        ),
      ]),
    );
  }
}
