import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import 'api.dart';
import 'form.dart';
import 'metinler.dart';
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

class _KadroSayfasiState extends State<KadroSayfasi> {
  List<Json> _gruplar = [];
  List<Json> _sporcular = [];
  String? _grup;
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
      final g = jsonSatirlar((await widget.api.istek('groups'))['rows']);
      final s = jsonSatirlar((await widget.api.istek('athletes'))['rows']);
      if (!mounted) return;
      setState(() {
        _gruplar = g;
        _sporcular = s;
        if (_grup == null || !g.any((x) => '${x['id']}' == _grup)) _grup = g.isEmpty ? null : '${g.first['id']}';
      });
    } catch (e) {
      if (mounted) setState(() => _hata = e.toString());
    } finally {
      if (mounted) setState(() => _mesgul = false);
    }
  }

  Future<void> _ekle() async {
    if (await sporcuFormu(context, widget.api, {'is_active': true, if (_grup != null) 'group_id': _grup})) await _yukle();
  }

  Widget _kart(Json s) {
    final pasif = !jsonEvet(s['is_active']);
    final oran = s['attendance_rate'];
    final alt = [if ('${s['position'] ?? ''}'.isNotEmpty) '${s['position']}', if (oran != null) '%$oran'].join(' · ');
    return Opacity(
      opacity: pasif ? 0.55 : 1,
      child: Kart(
        padding: const EdgeInsets.fromLTRB(10, 12, 10, 12),
        onTap: () async {
          await Navigator.push(context, MaterialPageRoute<void>(builder: (_) => SporcuDetaySayfasi(api: widget.api, sporcu: s, yonetici: widget.yonetici, fotoYukleyebilir: true)));
          if (mounted) await _yukle();
        },
        child: Stack(children: [
          if (s['jersey_no'] != null) Positioned(left: 2, top: 0, child: Text('${s['jersey_no']}', style: const TextStyle(color: Renk.mavi, fontWeight: FontWeight.w800, fontSize: 20))),
          Positioned(right: 2, top: 4, child: Container(width: 10, height: 10, decoration: BoxDecoration(color: katilimRengi(oran), shape: BoxShape.circle))),
          SizedBox(
            width: double.infinity,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Container(
                padding: const EdgeInsets.all(3),
                decoration: const BoxDecoration(color: Color(0xFFD5E4F3), shape: BoxShape.circle),
                child: Avatar(api: widget.api, id: s['id'], ad: '${s['full_name']}', surum: s['photo_v'], boyut: 84),
              ),
              const SizedBox(height: 8),
              Text('${s['full_name']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: Renk.lacivert)),
              const SizedBox(height: 2),
              Text(pasif ? M.pasif : (alt.isEmpty ? tarihGoster(s['birth_date']) : alt), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Renk.gri, fontSize: 12)),
            ]),
          ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final api = widget.api;
    final liste = _sporcular.where((s) => _grup == null || '${s['group_id']}' == _grup).toList();
    return Column(children: [
      UstBolum(
        brans: '${api.brans['key'] ?? ''}',
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(api.bransMetni('roster_label', M.kadro), style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w800))),
            if (widget.yonetici)
              FilledButton.icon(
                onPressed: _ekle,
                style: FilledButton.styleFrom(backgroundColor: Renk.turuncu, foregroundColor: Renk.lacivert, minimumSize: const Size(48, 46)),
                icon: const Icon(Icons.add),
                label: const Text(M.sporcuEkle),
              ),
          ]),
          const SizedBox(height: 14),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(children: [
              for (final g in _gruplar)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Material(
                    color: '${g['id']}' == _grup ? Colors.white : Renk.panel,
                    borderRadius: BorderRadius.circular(999),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () => setState(() => _grup = '${g['id']}'),
                      child: Container(
                        constraints: const BoxConstraints(minHeight: 44, minWidth: 64),
                        alignment: Alignment.center,
                        padding: const EdgeInsets.symmetric(horizontal: 18),
                        child: Text('${g['name']}', style: TextStyle(fontWeight: FontWeight.w700, color: '${g['id']}' == _grup ? Renk.lacivert : Renk.acikMavi)),
                      ),
                    ),
                  ),
                ),
            ]),
          ),
        ]),
      ),
      if (_mesgul) const LinearProgressIndicator(minHeight: 3),
      Expanded(
        child: RefreshIndicator(
          onRefresh: _yukle,
          child: CustomScrollView(slivers: [
            if (_hata != null) SliverToBoxAdapter(child: Padding(padding: const EdgeInsets.all(16), child: Text(_hata!, style: TextStyle(color: Theme.of(context).colorScheme.error)))),
            if (!_mesgul && _hata == null && liste.isEmpty) const SliverToBoxAdapter(child: Padding(padding: EdgeInsets.all(24), child: Text(M.kayitYok, style: TextStyle(color: Renk.gri)))),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
              sliver: SliverGrid(
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, mainAxisSpacing: 12, crossAxisSpacing: 12, mainAxisExtent: 168),
                delegate: SliverChildBuilderDelegate((c, i) => _kart(liste[i]), childCount: liste.length),
              ),
            ),
          ]),
        ),
      ),
    ]);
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
  bool _mesgul = false;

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
    final kaynak = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(leading: const Icon(Icons.photo_camera), title: const Text(M.kameradan), onTap: () => Navigator.pop(c, ImageSource.camera)),
          ListTile(leading: const Icon(Icons.photo_library), title: const Text(M.galeriden), onTap: () => Navigator.pop(c, ImageSource.gallery)),
        ]),
      ),
    );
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
      child: Row(children: [
        Expanded(child: Text(etiket, style: const TextStyle(color: Renk.gri))),
        Text(deger, style: const TextStyle(fontWeight: FontWeight.w700, color: Renk.lacivert)),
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
    return Scaffold(
      body: Column(children: [
        UstBolum(
          brans: '${api.brans['key'] ?? ''}',
          child: Column(children: [
            Row(children: [
              IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.arrow_back, color: Colors.white), tooltip: M.vazgec),
              const Spacer(),
              if (widget.yonetici)
                TextButton.icon(
                  onPressed: () async {
                    if (await sporcuFormu(context, api, _s)) await _tazele();
                  },
                  icon: const Icon(Icons.edit, color: Colors.white),
                  label: const Text(M.duzenle, style: TextStyle(color: Colors.white)),
                ),
            ]),
            Container(
              padding: const EdgeInsets.all(4),
              decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
              child: Avatar(api: api, id: _s['id'], ad: '${_s['full_name']}', surum: _s['photo_v'], boyut: 132),
            ),
            const SizedBox(height: 12),
            Text('${_s['full_name']}', textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            Text(
              [if (_s['jersey_no'] != null) '#${_s['jersey_no']}', '${_s['group_name']}', if ('${_s['position'] ?? ''}'.isNotEmpty) '${_s['position']}'].join(' · '),
              style: const TextStyle(color: Renk.acikMavi, fontSize: 14),
            ),
          ]),
        ),
        if (_mesgul) const LinearProgressIndicator(minHeight: 3),
        Expanded(
          child: ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 24), children: [
            Kart(
              child: Row(children: [
                Container(width: 14, height: 14, decoration: BoxDecoration(color: katilimRengi(oran), shape: BoxShape.circle)),
                const SizedBox(width: 10),
                Expanded(child: Text(oran == null ? '-' : '%$oran ${M.katilim}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: Renk.lacivert))),
                TextButton(
                  onPressed: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => SporcuGecmisSayfasi(api: api, sporcu: _s))),
                  child: const Text(M.yoklamaGecmisi),
                ),
              ]),
            ),
            const Baslik(M.bilgiler),
            Kart(
              child: Column(children: [
                _bilgi(M.dogumTarihi, '${tarihGoster(_s['birth_date'])}${yas == null ? '' : ' ($yas ${M.yas})'}'),
                _bilgi(M.grup, '${_s['group_name']}'),
                _bilgi(api.bransMetni('position_label', 'Mevki'), '${_s['position'] ?? ''}'),
                _bilgi(M.veliAdi, '${_s['guardian_name'] ?? ''}'),
                _bilgi(M.veliTelefonu, '${_s['guardian_phone'] ?? ''}'),
                _bilgi(M.durum, jsonEvet(_s['is_active']) ? M.aktif : M.pasif),
              ]),
            ),
            const SizedBox(height: 16),
            if (widget.fotoYukleyebilir) FilledButton.icon(onPressed: _mesgul ? null : _foto, icon: const Icon(Icons.photo_camera), label: const Text(M.fotoDegistir)),
          ]),
        ),
      ]),
    );
  }
}
