import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import 'api.dart';
import 'form.dart';
import 'main.dart' show renkCoz;
import 'metinler.dart';
import 'tema.dart';

/// Kulübün logosu ve uygulamanın rengi. Logo yüklenince uygulama logonun rengine döner.
class GorunumSayfasi extends StatefulWidget {
  const GorunumSayfasi({super.key, required this.api, required this.yenile});
  final Api api;

  /// Kulüp bilgisini yeniden yükler; renkler bütün uygulamada değişir.
  final Future<void> Function() yenile;
  @override
  State<GorunumSayfasi> createState() => _GorunumSayfasiState();
}

class _GorunumSayfasiState extends State<GorunumSayfasi> {
  bool _mesgul = false;
  Json get _kulup => widget.api.kulup;

  Future<void> _calistir(Future<String> Function() is_) async {
    setState(() => _mesgul = true);
    String mesaj;
    try {
      mesaj = await is_();
      await widget.yenile();
    } catch (e) {
      mesaj = e.toString();
    }
    if (!mounted) return;
    setState(() => _mesgul = false);
    bilgiGoster(context, mesaj);
  }

  Future<void> _logoSec() async {
    final dosya = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 800, maxHeight: 800);
    if (dosya == null || !mounted) return;
    await _calistir(() async {
      final r = await widget.api.istek('club/logo', method: 'POST', govde: {'image_base64': base64Encode(await dosya.readAsBytes())});
      if (!r.containsKey('colors')) return M.sunucuEski;
      return (r['colors'] as List).isEmpty ? M.logoRengiYok : M.logoRengiAlindi;
    });
  }

  Future<void> _logoKaldir() async {
    if (!await onayIste(context, '${M.logoKaldir}?')) return;
    await _calistir(() async {
      await widget.api.istek('club/logo', method: 'POST', govde: {'remove': true});
      return M.kaydedildi;
    });
  }

  Future<void> _tema(String mod) => _calistir(() async {
        await widget.api.istek('club/theme', method: 'POST', govde: {'mode': mod});
        return M.kaydedildi;
      });

  Future<void> _kendim() async {
    final r = await formAc(
      context,
      baslik: M.renkSecimi,
      alanlar: const [Alan('color_primary', M.anaRenk, tur: AlanTuru.renk), Alan('color_secondary', M.ikinciRenk, tur: AlanTuru.renk)],
      ilk: {'color_primary': _kulup['color_primary'], 'color_secondary': _kulup['color_secondary'], 'mode': 'custom'},
      kaydet: (d) => widget.api.istek('club/theme', method: 'POST', govde: d),
    );
    if (!r || !mounted) return;
    await widget.yenile();
    if (mounted) setState(() {});
  }

  bool _ayni(List<String> renkler) => renkler.isNotEmpty && '${_kulup['color_primary']}'.toUpperCase() == renkler.first.toUpperCase() && (renkler.length < 2 || '${_kulup['color_secondary']}'.toUpperCase() == renkler[1].toUpperCase());

  Widget _secenek(String ad, String alt, List<String> renkler, bool secili, VoidCallback? sec, {IconData simge = Icons.palette_rounded}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Kart(
        kenar: secili ? Renk.ana : null,
        renk: secili ? Renk.soluk : Colors.white,
        onTap: _mesgul ? null : sec,
        child: Row(children: [
          if (renkler.isEmpty)
            SimgeRozeti(simge, renk: sec == null ? Renk.gri : null)
          else
            SizedBox(
              width: 44,
              height: 44,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(13),
                child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Expanded(flex: 2, child: ColoredBox(color: renkCoz(renkler.first, 0))),
                  if (renkler.length > 1) Expanded(child: ColoredBox(color: renkCoz(renkler[1], 0))),
                ]),
              ),
            ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(ad, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Renk.yazi)),
              Text(alt, style: const TextStyle(color: Renk.gri, fontSize: 13, fontWeight: FontWeight.w600)),
            ]),
          ),
          Icon(secili ? Icons.check_circle_rounded : Icons.chevron_right_rounded, color: Renk.ana),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final api = widget.api;
    final logolu = _kulup['logo_v'] != null;
    final logo = '${_kulup['logo_colors'] ?? ''}'.split(',').where((x) => x.isNotEmpty).toList();
    final brans = [for (final x in (api.brans['colors'] is List ? api.brans['colors'] as List : const [])) '$x'];
    const orijinal = ['#167BB2', '#121F3C'];
    final logoda = logolu && _ayni(logo);
    final orijinalde = !logoda && _ayni(orijinal);
    final bransta = !logoda && !orijinalde && _ayni(brans);
    return Scaffold(
      body: Sayfa(
        api: api,
        baslik: M.gorunum,
        mesgul: _mesgul,
        cocuklar: [
          Kart(
            padding: const EdgeInsets.all(18),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Center(child: KulupArmasi(api: api, boyut: 112)),
              const SizedBox(height: 14),
              const Text(M.logoAciklama, textAlign: TextAlign.center, style: TextStyle(color: Renk.gri, height: 1.4, fontWeight: FontWeight.w600)),
              const SizedBox(height: 14),
              FilledButton.icon(onPressed: _mesgul ? null : _logoSec, icon: const Icon(Icons.add_photo_alternate_rounded), label: Text(logolu ? M.logoDegistir : M.logoYukle)),
              if (logolu) TextButton(onPressed: _mesgul ? null : _logoKaldir, child: const Text(M.logoKaldir)),
            ]),
          ),
          const Baslik(M.renkSecimi),
          _secenek(M.logoRengi, logolu ? M.logoRengiAlt : M.logoRengiOnce, logo, logoda, logolu ? () => _tema('logo') : _logoSec, simge: Icons.shield_rounded),
          _secenek(M.orijinalRenk, M.orijinalAlt, const ['#167BB2'], orijinalde, () => _tema('original')),
          if (brans.length > 1) _secenek(M.bransRengi, api.bransMetni('label', ''), brans, bransta, () => _tema('sport')),
          _secenek(M.kendimSecerim, M.kendimAlt, const [], !logoda && !orijinalde && !bransta, _kendim),
          const Baslik(M.onizleme),
          RenkliKart(
            brans: '${api.brans['key'] ?? ''}',
            child: Row(children: [
              KulupArmasi(api: api, boyut: 60),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${_kulup['name'] ?? ''}', style: const TextStyle(color: Colors.white, fontSize: 19, height: 1.15, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  Text(api.bransMetni('label', ''), style: TextStyle(color: Renk.vurgu, fontWeight: FontWeight.w600)),
                ]),
              ),
            ]),
          ),
        ],
      ),
    );
  }
}
