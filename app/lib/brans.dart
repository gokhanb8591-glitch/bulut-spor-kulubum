import 'package:flutter/material.dart';

import 'api.dart';
import 'form.dart';
import 'main.dart' show renkCoz;
import 'metinler.dart';
import 'tema.dart';

/// Yöneticinin kulübün branşını seçtiği sayfa. Kulüp ilk açıldığında kendiliğinden gelir, sonra Daha sayfasından açılır.
class BransSecSayfasi extends StatefulWidget {
  const BransSecSayfasi({super.key, required this.api, required this.yenile, this.ilk = false});
  final Api api;

  /// Kulüp bilgisini yeniden yükler; terimler, saha çizimi ve renkler bütün uygulamada değişir.
  final Future<void> Function() yenile;
  final bool ilk;
  @override
  State<BransSecSayfasi> createState() => _BransSecSayfasiState();
}

class _BransSecSayfasiState extends State<BransSecSayfasi> with Yukleyici {
  late String _secili = widget.ilk ? '' : '${widget.api.brans['key'] ?? ''}';
  bool _kaydediyor = false;

  @override
  Future<Json> getir() => widget.api.istek('sports');

  Future<void> _kaydet(String ad) async {
    setState(() => _kaydediyor = true);
    try {
      await widget.api.istek('club/sport', method: 'POST', govde: {'sport': _secili});
      if (!mounted) return;
      if (widget.ilk) {
        await widget.yenile();
        return;
      }
      Navigator.pop(context);
      bilgiGoster(context, M.bransSecildi(ad));
    } catch (e) {
      if (!mounted) return;
      setState(() => _kaydediyor = false);
      bilgiGoster(context, e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final branslar = jsonSatirlar(veri['rows']);
    final sec = branslar.where((b) => b['key'] == _secili).toList();
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(padding: EdgeInsets.fromLTRB(widget.ilk ? 20 : 8, 14, 16, 0), child: const SayfaBasligi(M.bransSec)),
          const Padding(padding: EdgeInsets.fromLTRB(20, 6, 20, 12), child: Text(M.bransAciklama, style: TextStyle(color: Renk.gri, height: 1.45))),
          if (mesgul) const LinearProgressIndicator(minHeight: 2),
          if (hata != null) Padding(padding: const EdgeInsets.all(20), child: Column(children: [Text(hata!, style: const TextStyle(color: Renk.kirmizi)), TextButton(onPressed: yukle, child: const Text(M.yenile))])),
          Expanded(
            child: GridView.builder(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 220, mainAxisExtent: 124, mainAxisSpacing: 12, crossAxisSpacing: 12),
              itemCount: branslar.length,
              itemBuilder: (_, i) => _BransKarti(brans: branslar[i], secili: branslar[i]['key'] == _secili, sec: _kaydediyor ? null : () => setState(() => _secili = '${branslar[i]['key']}')),
            ),
          ),
          Container(
            decoration: BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: Renk.cizgi))),
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton(onPressed: sec.isEmpty || _kaydediyor ? null : () => _kaydet('${sec.first['label']}'), child: Text(sec.isEmpty ? M.bransSec : M.bransKullan('${sec.first['label']}'))),
                ),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

class _BransKarti extends StatelessWidget {
  const _BransKarti({required this.brans, required this.secili, required this.sec});
  final Json brans;
  final bool secili;
  final VoidCallback? sec;
  @override
  Widget build(BuildContext context) {
    final renkler = brans['colors'] is List ? brans['colors'] as List : const [];
    final ana = renkCoz(renkler.isEmpty ? '' : renkler.first, 0xFF167BB2);
    return Semantics(
      button: true,
      selected: secili,
      child: Container(
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(20), boxShadow: [BoxShadow(color: ana.withValues(alpha: secili ? 0.35 : 0.16), blurRadius: 16, offset: const Offset(0, 6))]),
        child: Material(
          borderRadius: BorderRadius.circular(20),
          clipBehavior: Clip.antiAlias,
          child: Ink(
            decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [ana, Color.lerp(ana, Colors.black, 0.22)!])),
            child: InkWell(
              onTap: sec,
              child: CustomPaint(
                painter: BransDeseni('${brans['key']}'),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Icon(bransSimgesi('${brans['key']}'), color: Colors.white, size: 28),
                      const Spacer(),
                      if (secili) Icon(Icons.check_circle_rounded, color: Colors.white, size: 24),
                    ]),
                    const Spacer(),
                    Text('${brans['label']}', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 15.5, height: 1.2, fontWeight: FontWeight.w600)),
                    Text('${brans['events_label']}', style: const TextStyle(color: Renk.panelYazi, fontSize: 12)),
                  ]),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Yönetici bir veli ya da hoca seçer; uygulama onun gözüyle açılır. O ekranda hiçbir şey değiştirilemez.
Future<void> onizlemeAc(BuildContext context, Api api, String rol) async {
  final List<Json> kisiler;
  try {
    kisiler = jsonSatirlar((await api.istek('preview'))['rows']).where((k) => k['role'] == rol).toList();
  } on ApiHatasi catch (e) {
    if (context.mounted) bilgiGoster(context, e.durum == 404 ? M.sunucuEski : e.mesaj);
    return;
  }
  if (!context.mounted) return;
  if (kisiler.isEmpty) return bilgiGoster(context, rol == 'parent' ? M.veliYok : M.hocaYok);
  final secim = kisiler.length == 1
      ? '${kisiler.first['id']}'
      : await showModalBottomSheet<String>(
          context: context,
          showDragHandle: true,
          isScrollControlled: true,
          builder: (c) => SafeArea(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(c).height * 0.7),
              child: ListView(shrinkWrap: true, padding: const EdgeInsets.only(bottom: 12), children: [
                Padding(padding: const EdgeInsets.fromLTRB(20, 0, 20, 4), child: Text(rol == 'parent' ? M.hangiVeli : M.hangiHoca, style: const TextStyle(color: Renk.yazi, fontSize: 18, letterSpacing: -0.3, fontWeight: FontWeight.w700))),
                const Padding(padding: EdgeInsets.fromLTRB(20, 0, 20, 10), child: Text(M.onizlemeAciklama, style: TextStyle(color: Renk.gri, fontSize: 13, height: 1.4))),
                for (final k in kisiler)
                  ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 2),
                    leading: Avatar(api: api, id: 0, ad: '${k['full_name']}', boyut: 42),
                    title: Text('${k['full_name']}', style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: '${k['detail']}'.isEmpty ? null : Text('${k['detail']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Renk.gri, fontSize: 12.5)),
                    trailing: const Icon(Icons.chevron_right_rounded, color: Renk.gri),
                    onTap: () => Navigator.pop(c, '${k['id']}'),
                  ),
              ]),
            ),
          ),
        );
  if (secim == null) return;
  try {
    await api.onizlemeBaslat(secim);
  } catch (e) {
    if (context.mounted) bilgiGoster(context, e.toString());
  }
}
