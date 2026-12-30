import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import 'api.dart';
import 'form.dart';
import 'metinler.dart';
import 'tema.dart';

/// Yazılan ya da yapıştırılan mesajın içinden giriş kodunu bulur: "K7QM-4TXP". Bulamazsa yazılanı döner.
String kodBul(String metin) {
  final m = RegExp(r'(?<![A-Za-z0-9])[2-9A-HJ-NP-Za-hj-np-z]{4}-[2-9A-HJ-NP-Za-hj-np-z]{4}(?![A-Za-z0-9])').firstMatch(metin);
  return (m?.group(0) ?? metin).toUpperCase().trim();
}

/// Yeni verilen giriş kodunu gösterir ve paylaştırır. Kod bir kez görünür; gerekirse yenisi verilir.
Future<void> kodGoster(BuildContext context, Api api, String ad, String kod) {
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (c) => AlertDialog(
      title: Text(M.girisKoduOf(ad)),
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Container(
          padding: const EdgeInsets.symmetric(vertical: 16),
          decoration: BoxDecoration(color: Renk.soluk, borderRadius: BorderRadius.circular(16)),
          child: SelectableText(kod, textAlign: TextAlign.center, style: TextStyle(color: Renk.ana, fontSize: 28, letterSpacing: 2, fontWeight: FontWeight.w700)),
        ),
        const SizedBox(height: 14),
        const Text(M.kodAciklama, style: TextStyle(color: Renk.gri, height: 1.45)),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c), child: const Text(M.tamam)),
        FilledButton.icon(
          onPressed: () async {
            try {
              await SharePlus.instance.share(ShareParams(text: M.kodMesaji('${api.kulup['name'] ?? ''}', kod)));
            } catch (_) {
              if (c.mounted) bilgiGoster(c, M.acilamadi);
            }
          },
          icon: const Icon(Icons.share_rounded, size: 19),
          label: const Text(M.paylas),
        ),
      ],
    ),
  );
}

/// Kulüpten alınan kodla ilk giriş: önce kod, sonra kişinin kendi belirlediği şifre.
class KodlaGirSayfasi extends StatefulWidget {
  const KodlaGirSayfasi({super.key, required this.api, this.kod = ''});
  final Api api;
  final String kod;
  @override
  State<KodlaGirSayfasi> createState() => _KodlaGirSayfasiState();
}

class _KodlaGirSayfasiState extends State<KodlaGirSayfasi> {
  late final _kod = TextEditingController(text: widget.kod);
  final _sifre = TextEditingController();
  final _tekrar = TextEditingController();
  Json _kim = {};
  bool _mesgul = false;
  String? _hata;

  @override
  void initState() {
    super.initState();
    if (widget.kod.isNotEmpty) _ilerle();
  }

  @override
  void dispose() {
    _kod.dispose();
    _sifre.dispose();
    _tekrar.dispose();
    super.dispose();
  }

  Future<void> _ilerle() async {
    final kod = kodBul(_kod.text);
    if (_kim.isNotEmpty) {
      final uyari = _sifre.text.length < 8 ? M.sifreKisa : (_sifre.text != _tekrar.text ? M.sifreFarkli : null);
      if (uyari != null) return setState(() => _hata = uyari);
    }
    setState(() {
      _mesgul = true;
      _hata = null;
    });
    try {
      if (_kim.isEmpty) {
        final k = await widget.api.kodSor(kod);
        if (mounted) setState(() => _kim = k);
      } else {
        await widget.api.kodlaGir(kod, _sifre.text);
      }
    } on ApiHatasi catch (e) {
      if (mounted) setState(() => _hata = e.durum == 404 ? M.sunucuEski : e.mesaj);
    } catch (e) {
      if (mounted) setState(() => _hata = e.toString());
    } finally {
      if (mounted) setState(() => _mesgul = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.fromLTRB(20, 14, 20, 24), children: [
          const SayfaBasligi(M.kodlaGir),
          const SizedBox(height: 18),
          if (_kim.isEmpty) ...[
            const Text(M.kodNedir, style: TextStyle(color: Renk.gri, height: 1.45)),
            const SizedBox(height: 18),
            TextField(
              controller: _kod,
              autofocus: true,
              autocorrect: false,
              textCapitalization: TextCapitalization.characters,
              onSubmitted: (_) => _ilerle(),
              style: const TextStyle(fontSize: 20, letterSpacing: 2, fontWeight: FontWeight.w600),
              decoration: const InputDecoration(labelText: M.girisKodu, hintText: 'K7QM-4TXP', prefixIcon: Icon(Icons.vpn_key_outlined, size: 21)),
            ),
          ] else ...[
            Kart(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${_kim['full_name']}', style: const TextStyle(color: Renk.yazi, fontSize: 18, letterSpacing: -0.3, fontWeight: FontWeight.w700)),
                const SizedBox(height: 2),
                Text('${M.roller[_kim['role']] ?? ''} · ${_kim['club_name']}', style: const TextStyle(color: Renk.gri, height: 1.4)),
                const SizedBox(height: 10),
                if ('${_kim['phone']}'.isNotEmpty) Text(M.sonrakiGiris('${_kim['club_code']}', '${_kim['phone']}'), style: const TextStyle(color: Renk.yazi, height: 1.45)),
              ]),
            ),
            const SizedBox(height: 18),
            TextField(controller: _sifre, autofocus: true, obscureText: true, decoration: const InputDecoration(labelText: M.sifreBelirle, prefixIcon: Icon(Icons.lock_outline_rounded, size: 21))),
            const SizedBox(height: 12),
            TextField(controller: _tekrar, obscureText: true, onSubmitted: (_) => _ilerle(), decoration: const InputDecoration(labelText: M.sifreTekrar, prefixIcon: Icon(Icons.lock_outline_rounded, size: 21))),
          ],
          if (_hata != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(_hata!, style: const TextStyle(color: Renk.kirmizi, fontWeight: FontWeight.w500))),
          const SizedBox(height: 20),
          FilledButton(style: FilledButton.styleFrom(minimumSize: const Size(64, 54)), onPressed: _mesgul ? null : _ilerle, child: Text(_mesgul ? '…' : (_kim.isEmpty ? M.devam : M.girisYap))),
        ]),
      ),
    );
  }
}
