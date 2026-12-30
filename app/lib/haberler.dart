import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import 'api.dart';
import 'form.dart';
import 'metinler.dart';
import 'tema.dart';
import 'yonetim.dart';

/// "2 saat önce"; bir haftadan eskiyse tarih.
String neZaman(dynamic v, [DateTime? simdi]) {
  final d = DateTime.tryParse('$v');
  if (d == null) return '$v';
  final fark = (simdi ?? DateTime.now()).difference(d);
  if (fark.inMinutes < 1) return M.azOnce;
  if (fark.inHours < 1) return '${fark.inMinutes} ${M.dakikaOnce}';
  if (fark.inDays < 1) return '${fark.inHours} ${M.saatOnce}';
  if (fark.inDays < 7) return '${fark.inDays} ${M.gunOnce}';
  return tarihGoster(tarihYaz(d));
}

/// Haberin fotoğrafı; yoksa branşa özel renkli zemin.
class HaberGorseli extends StatelessWidget {
  const HaberGorseli({super.key, required this.api, required this.haber, this.simgeBoyutu = 190});
  final Api api;
  final Json haber;
  final double simgeBoyutu;

  /// Fotoğrafsız haberlerin zemini kulübün renginden türetilir; her haber biraz farklıdır.
  static List<Color> _zemin(int no) {
    final h = HSLColor.fromColor(Renk.ana);
    Color ton(double kayma, double acik) => h.withHue((h.hue + kayma) % 360).withSaturation((h.saturation * 1.1).clamp(0, 1)).withLightness((h.lightness * acik).clamp(0.12, 0.42)).toColor();
    return switch (no % 3) {
      0 => [ton(0, 1.5), ton(0, 0.8)],
      1 => [ton(-22, 1.7), ton(-10, 0.85)],
      _ => [ton(20, 1.6), ton(8, 0.8)],
    };
  }

  @override
  Widget build(BuildContext context) {
    final no = int.tryParse('${haber['id']}') ?? 0;
    final zemin = BransZemini(brans: '${api.brans['key'] ?? ''}', renkler: _zemin(no), simgeBoyutu: simgeBoyutu, child: const SizedBox.expand());
    if (haber['photo_v'] == null) return zemin;
    return Image.network(
      api.haberFotoAdresi(haber['id'], haber['photo_v']),
      headers: api.yetkiBasliklari,
      fit: BoxFit.cover,
      gaplessPlayback: true,
      loadingBuilder: (_, resim, ilerleme) => ilerleme == null ? resim : zemin,
      errorBuilder: (_, __, ___) => zemin,
    );
  }
}

String haberAltYazi(Json h) => '${neZaman(h['created_at'])} · ${h['group_name'] ?? M.butunKulup}';

/// Büyük fotoğraflı haber kartı; başlık görselin üstünde.
class BuyukHaberKarti extends StatelessWidget {
  const BuyukHaberKarti({super.key, required this.api, required this.haber, required this.onTap, this.bosluk = 14});

  /// Altındaki boşluk.
  final double bosluk;
  final Api api;
  final Json haber;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: bosluk),
      child: Material(
        borderRadius: BorderRadius.circular(24),
        clipBehavior: Clip.antiAlias,
        elevation: 4,
        shadowColor: const Color(0x550A2E38),
        child: SizedBox(
          height: 220,
          width: double.infinity,
          child: Stack(fit: StackFit.expand, children: [
            HaberGorseli(api: api, haber: haber),
            DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: const [0.3, 1], colors: [Renk.perde.withValues(alpha: 0), Renk.perde.withValues(alpha: 0.88)]))),
            Align(
              alignment: Alignment.bottomLeft,
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${haber['title']}', maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 20, height: 1.2, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 6),
                  Text(haberAltYazi(haber), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Renk.panelYazi, fontSize: 13, fontWeight: FontWeight.w600)),
                ]),
              ),
            ),
            Material(color: Colors.transparent, child: InkWell(onTap: onTap)),
          ]),
        ),
      ),
    );
  }
}

/// Küçük görselli haber satırı.
class HaberSatiri extends StatelessWidget {
  const HaberSatiri({super.key, required this.api, required this.haber, required this.onTap});
  final Api api;
  final Json haber;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Kart(
        onTap: onTap,
        padding: const EdgeInsets.all(10),
        child: Row(children: [
          ClipRRect(borderRadius: BorderRadius.circular(14), child: SizedBox(width: 104, height: 84, child: HaberGorseli(api: api, haber: haber, simgeBoyutu: 84))),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${haber['title']}', maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15, height: 1.25, color: Renk.yazi)),
              const SizedBox(height: 4),
              Text(haberAltYazi(haber), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Renk.gri, fontSize: 12)),
            ]),
          ),
        ]),
      ),
    );
  }
}

class HaberlerSayfasi extends StatefulWidget {
  const HaberlerSayfasi({super.key, required this.api, required this.rol});
  final Api api;
  final String rol;
  @override
  State<HaberlerSayfasi> createState() => _HaberlerSayfasiState();
}

class _HaberlerSayfasiState extends State<HaberlerSayfasi> {
  static const _sayfaBoyu = 30;
  List<Json> _satirlar = [];
  bool _dahaVar = false;
  bool _mesgul = true;
  String? _hata;

  @override
  void initState() {
    super.initState();
    _yukle();
  }

  Future<void> _yukle({bool devam = false}) async {
    setState(() {
      _mesgul = true;
      _hata = null;
    });
    try {
      final r = jsonSatirlar((await widget.api.istek('news', sorgu: {if (devam) 'before_id': '${_satirlar.last['id']}'}))['rows']);
      if (mounted) {
        setState(() {
          _satirlar = devam ? [..._satirlar, ...r] : r;
          _dahaVar = r.length == _sayfaBoyu;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _hata = e.toString());
    } finally {
      if (mounted) setState(() => _mesgul = false);
    }
  }

  Future<void> _ac(Json h) async {
    final degisti = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => HaberDetaySayfasi(api: widget.api, haber: h, rol: widget.rol)));
    if (degisti == true && mounted) await _yukle();
  }

  @override
  Widget build(BuildContext context) {
    final yazar = widget.rol == 'admin' || widget.rol == 'coach';
    return Material(
      color: Renk.zemin,
      child: Column(children: [
        UstBolum(
          brans: '${widget.api.brans['key'] ?? ''}',
          child: SayfaBasligi(
            M.haberler,
            dugme: !yazar
                ? null
                : FilledButton.icon(
                    onPressed: () async {
                      if (await haberFormu(context, widget.api, widget.rol, null) && mounted) await _yukle();
                    },
                    style: FilledButton.styleFrom(minimumSize: const Size(48, 46)),
                    icon: const Icon(Icons.add_rounded),
                    label: const Text(M.haber),
                  ),
          ),
        ),
        if (_mesgul) const LinearProgressIndicator(minHeight: 3),
        Expanded(
          child: RefreshIndicator(
            onRefresh: _yukle,
            child: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.fromLTRB(16, 16, 16, 24), children: [
              if (_hata != null) Padding(padding: const EdgeInsets.all(8), child: Text(_hata!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
              if (!_mesgul && _hata == null && _satirlar.isEmpty) const BosDurum(simge: Icons.newspaper_rounded, metin: M.haberYok),
              for (final (i, h) in _satirlar.indexed)
                if (i == 0 || h['photo_v'] != null) BuyukHaberKarti(api: widget.api, haber: h, onTap: () => _ac(h)) else HaberSatiri(api: widget.api, haber: h, onTap: () => _ac(h)),
              if (_dahaVar) TextButton(onPressed: _mesgul ? null : () => _yukle(devam: true), child: const Text(M.dahaEski)),
            ]),
          ),
        ),
      ]),
    );
  }
}

/// Haber ayrıntısı. Haber değişir ya da silinirse true ile kapanır.
class HaberDetaySayfasi extends StatelessWidget {
  const HaberDetaySayfasi({super.key, required this.api, required this.haber, required this.rol});
  final Api api;
  final Json haber;
  final String rol;

  Future<void> _sil(BuildContext context) async {
    if (!await onayIste(context, M.kaliciSil, evet: M.sil)) return;
    try {
      await api.istek('news/delete', method: 'POST', govde: {'id': haber['id']});
      if (context.mounted) Navigator.pop(context, true);
    } catch (e) {
      if (context.mounted) bilgiGoster(context, e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: CustomScrollView(slivers: [
        SliverAppBar(
          pinned: true,
          expandedHeight: 300,
          backgroundColor: Renk.ust,
          foregroundColor: Colors.white,
          iconTheme: const IconThemeData(color: Colors.white),
          systemOverlayStyle: SystemUiOverlayStyle.light,
          actions: [
            if (jsonEvet(haber['can_edit']))
              PopupMenuButton<String>(
                onSelected: (v) async {
                  if (v == 'sil') return _sil(context);
                  if (await haberFormu(context, api, rol, haber) && context.mounted) Navigator.pop(context, true);
                },
                itemBuilder: (_) => const [PopupMenuItem(value: 'duzenle', child: Text(M.duzenle)), PopupMenuItem(value: 'sil', child: Text(M.sil))],
              ),
          ],
          flexibleSpace: FlexibleSpaceBar(
            background: Stack(fit: StackFit.expand, children: [
              HaberGorseli(api: api, haber: haber, simgeBoyutu: 280),
              const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.center, colors: [Color(0x990A2E38), Color(0x000A2E38)]))),
            ]),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 40),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${haber['title']}', style: const TextStyle(fontSize: 26, height: 1.2, fontWeight: FontWeight.w700, color: Renk.yazi)),
              const SizedBox(height: 10),
              Text('${haberAltYazi(haber)} · ${haber['author_name']}', style: const TextStyle(color: Renk.gri, fontSize: 13, fontWeight: FontWeight.w600)),
              const SizedBox(height: 18),
              SelectableText('${haber['body']}', style: const TextStyle(fontSize: 16, height: 1.55, color: Renk.yazi)),
            ]),
          ),
        ),
      ]),
    );
  }
}

Future<bool> haberFormu(BuildContext context, Api api, String rol, Json? ilk) async {
  Map<String, String> gruplar;
  try {
    gruplar = await secenekYukle(api, 'groups');
  } catch (e) {
    if (context.mounted) bilgiGoster(context, e.toString());
    return false;
  }
  if (!context.mounted) return false;
  if (ilk?['group_id'] != null) gruplar.putIfAbsent('${ilk!['group_id']}', () => '${ilk['group_name']}');
  if (rol != 'admin' && gruplar.isEmpty) {
    bilgiGoster(context, M.grupYok);
    return false;
  }
  // Kulüp geneli haberi yalnız yönetici yazar.
  final hedefler = {if (rol == 'admin') '': M.butunKulup, ...gruplar};
  final r = await Navigator.of(context, rootNavigator: true).push<bool>(MaterialPageRoute(builder: (_) => HaberFormSayfasi(api: api, ilk: ilk, hedefler: hedefler)));
  return r == true;
}

class HaberFormSayfasi extends StatefulWidget {
  const HaberFormSayfasi({super.key, required this.api, required this.ilk, required this.hedefler});
  final Api api;
  final Json? ilk;
  final Map<String, String> hedefler;
  @override
  State<HaberFormSayfasi> createState() => _HaberFormSayfasiState();
}

class _HaberFormSayfasiState extends State<HaberFormSayfasi> {
  late final _baslik = TextEditingController(text: '${widget.ilk?['title'] ?? ''}');
  late final _metin = TextEditingController(text: '${widget.ilk?['body'] ?? ''}');
  late String _hedef = widget.ilk == null ? widget.hedefler.keys.first : '${widget.ilk!['group_id'] ?? ''}';
  late bool _eskiFoto = widget.ilk?['photo_v'] != null;
  Uint8List? _yeniFoto;
  bool _mesgul = false;
  String? _hata;

  @override
  void dispose() {
    _baslik.dispose();
    _metin.dispose();
    super.dispose();
  }

  Future<void> _fotoSec() async {
    final kaynak = await fotoKaynagiSec(context);
    if (kaynak == null || !mounted) return;
    try {
      final dosya = await ImagePicker().pickImage(source: kaynak, maxWidth: 1600, maxHeight: 1600, imageQuality: 82);
      final bayt = await dosya?.readAsBytes();
      if (bayt != null && mounted) setState(() => _yeniFoto = bayt);
    } catch (e) {
      if (mounted) bilgiGoster(context, e.toString());
    }
  }

  Future<void> _kaydet() async {
    if (_baslik.text.trim().isEmpty) {
      setState(() => _hata = '${M.haberBasligi}: ${M.zorunlu}');
      return;
    }
    setState(() {
      _mesgul = true;
      _hata = null;
    });
    try {
      await widget.api.istek('news', method: 'POST', govde: {
        if (widget.ilk != null) 'id': widget.ilk!['id'],
        'title': _baslik.text.trim(),
        'body': _metin.text.trim(),
        'group_id': _hedef,
        if (_yeniFoto != null) 'image_base64': base64Encode(_yeniFoto!),
        if (_yeniFoto == null && !_eskiFoto) 'remove_photo': true,
      });
      if (mounted) Navigator.pop(context, true);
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
    final fotolu = _yeniFoto != null || _eskiFoto;
    return Scaffold(
      appBar: AppBar(title: Text(widget.ilk == null ? M.haberEkle : M.haberDuzenle)),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Material(
          color: Renk.soluk,
          borderRadius: BorderRadius.circular(20),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: _mesgul ? null : _fotoSec,
            child: SizedBox(
              height: 200,
              child: _yeniFoto != null
                  ? Image.memory(_yeniFoto!, fit: BoxFit.cover, width: double.infinity)
                  : _eskiFoto
                      ? SizedBox(width: double.infinity, child: HaberGorseli(api: widget.api, haber: widget.ilk!))
                      : Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                          Icon(Icons.add_a_photo_rounded, size: 44, color: Renk.ana),
                          const SizedBox(height: 8),
                          Text(M.fotoEkle, style: TextStyle(color: Renk.ana, fontWeight: FontWeight.w600, fontSize: 16)),
                        ]),
            ),
          ),
        ),
        if (fotolu)
          Row(mainAxisAlignment: MainAxisAlignment.end, children: [
            TextButton(onPressed: _mesgul ? null : _fotoSec, child: const Text(M.fotoDegis)),
            TextButton(
              onPressed: _mesgul
                  ? null
                  : () => setState(() {
                        _yeniFoto = null;
                        _eskiFoto = false;
                      }),
              child: const Text(M.fotoKaldir),
            ),
          ]),
        const SizedBox(height: 16),
        TextField(controller: _baslik, maxLength: 150, textCapitalization: TextCapitalization.sentences, decoration: const InputDecoration(labelText: M.haberBasligi)),
        const SizedBox(height: 8),
        TextField(controller: _metin, maxLength: 5000, minLines: 6, maxLines: 14, textCapitalization: TextCapitalization.sentences, decoration: const InputDecoration(labelText: M.haberMetni, alignLabelWithHint: true)),
        const SizedBox(height: 8),
        InputDecorator(
          decoration: const InputDecoration(labelText: M.kimeGorunsun),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: widget.hedefler.containsKey(_hedef) ? _hedef : null,
              isExpanded: true,
              isDense: true,
              items: [for (final e in widget.hedefler.entries) DropdownMenuItem(value: e.key, child: Text(e.value))],
              onChanged: _mesgul ? null : (v) => setState(() => _hedef = v ?? _hedef),
            ),
          ),
        ),
        if (_hata != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(_hata!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
        const SizedBox(height: 20),
        FilledButton(onPressed: _mesgul ? null : _kaydet, child: Text(_mesgul ? '…' : (widget.ilk == null ? M.yayinla : M.kaydet))),
      ]),
    );
  }
}
