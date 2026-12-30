import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import 'api.dart';
import 'metinler.dart';
import 'tema.dart';

enum AlanTuru { metin, uzunMetin, sayi, sifre, tarih, saat, secim, cokluSecim, anahtar, renk }

class Alan {
  final String ad;
  final String etiket;
  final AlanTuru tur;
  final Map<String, String> secenekler;
  final bool zorunlu;
  const Alan(this.ad, this.etiket, {this.tur = AlanTuru.metin, this.secenekler = const {}, this.zorunlu = false});
}

String tarihYaz(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
String tarihGoster(dynamic v) {
  final p = '$v'.split('-');
  return p.length == 3 ? '${p[2]}.${p[1]}.${p[0]}' : '$v';
}

void bilgiGoster(BuildContext context, String mesaj) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(mesaj)));
}

/// Fotoğrafın kameradan mı galeriden mi alınacağını sorar.
Future<ImageSource?> fotoKaynagiSec(BuildContext context) {
  return showModalBottomSheet<ImageSource>(
    context: context,
    useRootNavigator: true,
    builder: (c) => SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        ListTile(leading: const Icon(Icons.photo_camera_rounded), title: const Text(M.kameradan), onTap: () => Navigator.pop(c, ImageSource.camera)),
        ListTile(leading: const Icon(Icons.photo_library_rounded), title: const Text(M.galeriden), onTap: () => Navigator.pop(c, ImageSource.gallery)),
      ]),
    ),
  );
}

/// Arama için Türkçe küçük harf (İ→i, I→ı).
String kucukHarf(String s) => s.replaceAll('İ', 'i').replaceAll('I', 'ı').toLowerCase();

Future<bool> onayIste(BuildContext context, String soru, {String evet = M.evet}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      content: Text(soru),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text(M.vazgec)),
        FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(evet)),
      ],
    ),
  );
  return r == true;
}

Future<void> sifreGoster(BuildContext context, String baslik, String sifre) {
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (c) => AlertDialog(
      title: Text(baslik),
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        SelectableText(sifre, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold, letterSpacing: 2)),
        const SizedBox(height: 12),
        const Text(M.sifreyiIlet),
      ]),
      actions: [FilledButton(onPressed: () => Navigator.pop(c), child: const Text(M.tamam))],
    ),
  );
}

/// Alan listesinden form sayfası açar. Kaydedilirse true döner.
Future<bool> formAc(
  BuildContext context, {
  required String baslik,
  required List<Alan> alanlar,
  Json? ilk,
  String? aciklama,
  required Future<void> Function(Json degerler) kaydet,
}) async {
  // Form tam ekran açılır; alt menüye dokunup yazılanları kaybetmek mümkün olmasın.
  final r = await Navigator.of(context, rootNavigator: true).push<bool>(
    MaterialPageRoute(builder: (_) => FormSayfasi(baslik: baslik, alanlar: alanlar, ilk: ilk ?? <String, dynamic>{}, aciklama: aciklama, kaydet: kaydet)),
  );
  return r == true;
}

class FormSayfasi extends StatefulWidget {
  const FormSayfasi({super.key, required this.baslik, required this.alanlar, required this.ilk, required this.kaydet, this.aciklama});
  final String? aciklama;
  final String baslik;
  final List<Alan> alanlar;
  final Json ilk;
  final Future<void> Function(Json) kaydet;
  @override
  State<FormSayfasi> createState() => _FormSayfasiState();
}

/// Dokununca seçici açan, metin alanı görünümünde kutu.
class _SecimKutusu extends StatelessWidget {
  const _SecimKutusu({required this.etiket, required this.deger, required this.simge, required this.onTap});
  final String etiket;
  final String deger;
  final IconData simge;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: InputDecorator(
        isEmpty: deger.isEmpty,
        decoration: InputDecoration(labelText: etiket, suffixIcon: Icon(simge, color: Renk.ana)),
        child: deger.isEmpty ? null : Text(deger, style: const TextStyle(fontSize: 16)),
      ),
    );
  }
}

class _FormSayfasiState extends State<FormSayfasi> {
  static const _renkler = ['#167BB2', '#0A7F8B', '#0B1F6B', '#C62828', '#7B1E2B', '#1B7A43', '#0F3D2E', '#E06C00', '#6A3AA8', '#2A2150', '#00798C', '#222222', '#B0197E'];
  late final Json _d = Map<String, dynamic>.from(widget.ilk);
  bool _mesgul = false;
  String? _hata;

  Future<void> _kaydet() async {
    for (final a in widget.alanlar) {
      final v = _d[a.ad];
      if (a.zorunlu && (v == null || '$v'.trim().isEmpty)) {
        setState(() => _hata = '${a.etiket}: ${M.zorunlu}');
        return;
      }
    }
    setState(() {
      _mesgul = true;
      _hata = null;
    });
    try {
      await widget.kaydet(_d);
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

  Widget _alan(Alan a) {
    switch (a.tur) {
      case AlanTuru.metin:
      case AlanTuru.uzunMetin:
      case AlanTuru.sayi:
      case AlanTuru.sifre:
        return TextFormField(
          initialValue: _d[a.ad] == null ? '' : '${_d[a.ad]}',
          obscureText: a.tur == AlanTuru.sifre,
          keyboardType: switch (a.tur) {
            AlanTuru.sayi => const TextInputType.numberWithOptions(decimal: true),
            AlanTuru.uzunMetin => TextInputType.multiline,
            _ => TextInputType.text,
          },
          minLines: a.tur == AlanTuru.uzunMetin ? 3 : 1,
          maxLines: a.tur == AlanTuru.uzunMetin ? 8 : 1,
          decoration: InputDecoration(labelText: a.etiket, alignLabelWithHint: true),
          onChanged: (v) => _d[a.ad] = v.trim(),
        );
      case AlanTuru.tarih:
        final v = _d[a.ad];
        return _SecimKutusu(
          etiket: a.etiket,
          deger: v == null || '$v'.isEmpty ? '' : tarihGoster(v),
          simge: Icons.calendar_today_rounded,
          onTap: () async {
            final simdi = DateTime.now();
            final secilen = await showDatePicker(
              context: context,
              initialDate: DateTime.tryParse('${v ?? ''}') ?? simdi,
              firstDate: DateTime(1940),
              lastDate: DateTime(simdi.year + 2),
            );
            if (secilen != null && mounted) setState(() => _d[a.ad] = tarihYaz(secilen));
          },
        );
      case AlanTuru.saat:
        final v = '${_d[a.ad] ?? ''}';
        return _SecimKutusu(
          etiket: a.etiket,
          deger: v,
          simge: Icons.schedule_rounded,
          onTap: () async {
            final p = v.split(':');
            final ilk = p.length == 2 ? TimeOfDay(hour: int.tryParse(p[0]) ?? 17, minute: int.tryParse(p[1]) ?? 0) : const TimeOfDay(hour: 17, minute: 0);
            final secilen = await showTimePicker(context: context, initialTime: ilk);
            if (secilen != null && mounted) {
              setState(() => _d[a.ad] = '${secilen.hour.toString().padLeft(2, '0')}:${secilen.minute.toString().padLeft(2, '0')}');
            }
          },
        );
      case AlanTuru.secim:
        final mevcut = _d[a.ad] == null ? null : '${_d[a.ad]}';
        return InputDecorator(
          decoration: InputDecoration(labelText: a.etiket),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: a.secenekler.containsKey(mevcut) ? mevcut : null,
              isExpanded: true,
              isDense: true,
              hint: const Text(M.sec),
              items: [for (final e in a.secenekler.entries) DropdownMenuItem<String>(value: e.key, child: Text(e.value))],
              onChanged: (v) => setState(() => _d[a.ad] = v),
            ),
          ),
        );
      case AlanTuru.cokluSecim:
        final secili = <String>{for (final x in (_d[a.ad] is List ? _d[a.ad] as List : const [])) '$x'};
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(padding: const EdgeInsets.only(top: 12), child: Text(a.etiket, style: Theme.of(context).textTheme.labelLarge)),
          for (final e in a.secenekler.entries)
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              value: secili.contains(e.key),
              title: Text(e.value),
              onChanged: (v) => setState(() {
                if (v == true) {
                  secili.add(e.key);
                } else {
                  secili.remove(e.key);
                }
                _d[a.ad] = secili.toList();
              }),
            ),
        ]);
      case AlanTuru.renk:
        final secili = '${_d[a.ad] ?? ''}'.toUpperCase();
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Text(a.etiket, style: const TextStyle(fontWeight: FontWeight.w600, color: Renk.yazi))),
          Wrap(spacing: 10, runSpacing: 10, children: [
            for (final r in {if (RegExp(r'^#[0-9A-F]{6}$').hasMatch(secili)) secili, ..._renkler})
              Semantics(
                button: true,
                selected: r == secili,
                label: r,
                child: InkWell(
                  onTap: () => setState(() => _d[a.ad] = r),
                  borderRadius: BorderRadius.circular(24),
                  child: Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(color: Color(0xFF000000 | int.parse(r.substring(1), radix: 16)), shape: BoxShape.circle, border: Border.all(color: r == secili ? Renk.yazi : const Color(0x22000000), width: r == secili ? 4 : 1)),
                    child: r == secili ? const Icon(Icons.check_rounded, color: Colors.white) : null,
                  ),
                ),
              ),
          ]),
        ]);
      case AlanTuru.anahtar:
        return SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(a.etiket),
          value: jsonEvet(_d[a.ad]),
          onChanged: (v) => setState(() => _d[a.ad] = v),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.baslik)),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        if (widget.aciklama != null) Padding(padding: const EdgeInsets.only(bottom: 16), child: Text(widget.aciklama!, style: const TextStyle(color: Renk.gri, height: 1.4))),
        for (final a in widget.alanlar) Padding(padding: const EdgeInsets.only(bottom: 14), child: _alan(a)),
        if (_hata != null) Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Text(_hata!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
        const SizedBox(height: 8),
        FilledButton(onPressed: _mesgul ? null : _kaydet, child: Text(_mesgul ? '…' : M.kaydet)),
      ]),
    );
  }
}

/// Sunucudan liste çeken, yenilenebilen basit sayfa.
class ListeSayfasi extends StatefulWidget {
  const ListeSayfasi({super.key, required this.baslik, required this.yukle, required this.satir, this.ekle});
  final String baslik;
  final Future<List<Json>> Function() yukle;
  final Widget Function(BuildContext context, Json satir, Future<void> Function() yenile) satir;
  final Future<bool> Function(BuildContext context)? ekle;
  @override
  State<ListeSayfasi> createState() => ListeSayfasiState();
}

class ListeSayfasiState extends State<ListeSayfasi> {
  List<Json> _satirlar = [];
  bool _mesgul = true;
  String? _hata;

  @override
  void initState() {
    super.initState();
    yenile();
  }

  Future<void> yenile() async {
    setState(() {
      _mesgul = true;
      _hata = null;
    });
    try {
      final r = await widget.yukle();
      if (mounted) setState(() => _satirlar = r);
    } catch (e) {
      if (mounted) setState(() => _hata = e.toString());
    } finally {
      if (mounted) setState(() => _mesgul = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(children: [
        UstBolum(
          child: SayfaBasligi(
            widget.baslik,
            dugme: widget.ekle == null
                ? null
                : EkleDugmesi(M.ekle, onPressed: () async {
                    try {
                      if (await widget.ekle!(context)) await yenile();
                    } catch (e) {
                      if (context.mounted) bilgiGoster(context, e.toString());
                    }
                  }),
          ),
        ),
        SizedBox(height: 3, child: _mesgul ? const LinearProgressIndicator(minHeight: 3) : null),
        Expanded(
          child: RefreshIndicator(
            onRefresh: yenile,
            child: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.fromLTRB(16, 16, 16, 28), children: [
              if (_hata != null) Text(_hata!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
              if (!_mesgul && _hata == null && _satirlar.isEmpty) const BosDurum(simge: Icons.inbox_outlined, metin: M.kayitYok),
              if (_satirlar.isNotEmpty) ListeKarti(girinti: 16, satirlar: [for (final s in _satirlar) widget.satir(context, s, yenile)]),
            ]),
          ),
        ),
      ]),
    );
  }
}
