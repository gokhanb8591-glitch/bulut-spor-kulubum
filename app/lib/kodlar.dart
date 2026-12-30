import 'package:barcode_widget/barcode_widget.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import 'api.dart';
import 'fis.dart';
import 'form.dart';
import 'metinler.dart';
import 'paylas.dart';
import 'tema.dart';

String _mesaj(Api api, Json c, Json k) => M.kodMetni('${api.kulup['name'] ?? ''}', '${c['full_name']}', '${k['label']}', '${k['code']}', api.kodAdresi('${k['code']}'), sporcu: k['kind'] == 'athlete');

/// Kod verirken görünen sorumluluk uyarısı.
class KodUyarisi extends StatelessWidget {
  const KodUyarisi({super.key});
  @override
  Widget build(BuildContext context) => const Kart(
        renk: Color(0xFFFFF6E8),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.info_outline_rounded, color: Renk.koyuTuruncu, size: 21),
          SizedBox(width: 12),
          Expanded(child: Text(M.kodUyari, style: TextStyle(color: Renk.yazi, fontSize: 13, height: 1.45))),
        ]),
      );
}

/// Bütün çocukların kodları: kim kaydoldu, kim bekliyor, kaç hak kaldı.
class KodlarSayfasi extends StatefulWidget {
  const KodlarSayfasi({super.key, required this.api});
  final Api api;
  @override
  State<KodlarSayfasi> createState() => _KodlarSayfasiState();
}

class _KodlarSayfasiState extends State<KodlarSayfasi> with Yukleyici {
  String _ara = '';
  String _grup = '';
  String _durum = '';
  bool _is = false;

  @override
  Future<Json> getir() async {
    try {
      return await widget.api.istek('codes');
    } on ApiHatasi catch (e) {
      if (e.durum == 404) throw M.sunucuEski;
      rethrow;
    }
  }

  Future<void> _yap(Future<void> Function() f) async {
    setState(() => _is = true);
    try {
      await f();
    } catch (e) {
      if (mounted) bilgiGoster(context, e is ApiHatasi ? e.mesaj : M.acilamadi);
    } finally {
      if (mounted) setState(() => _is = false);
    }
  }

  Future<void> _olustur() => _yap(() async {
        final r = await widget.api.istek('codes/fill', method: 'POST');
        if (!mounted) return;
        final yok = int.tryParse('${r['without_seat']}') ?? 0;
        bilgiGoster(context, yok > 0 ? M.kodHakYok(yok) : M.kodOlustu(int.tryParse('${r['created']}') ?? 0));
        await yukle();
      });

  /// Fişi basılabilir: en az bir kodu henüz kullanılmamış.
  bool _basilir(Json c) => jsonSatirlar(c['codes']).any((k) => !jsonEvet(k['used']));

  Future<void> _fis(List<Json> basilacak) => _yap(() async {
        final pdf = await fisPdf(widget.api, basilacak);
        await SharePlus.instance.share(ShareParams(files: [XFile.fromData(pdf, mimeType: 'application/pdf')], fileNameOverrides: ['kod-fisleri.pdf']));
      });

  Widget _hak(Json h) {
    final a = jsonHarita(h['athlete']), v = jsonHarita(h['parent']);
    int? n(dynamic x) => int.tryParse('$x');
    final kalan = n(a['left']), sinir = n(a['limit']), kalanV = n(v['left']);
    const yazi = TextStyle(color: Renk.panelYazi, fontSize: 13, height: 1.4);
    return RenkliKart(
      brans: '${widget.api.brans['key'] ?? ''}',
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(kalan == null ? M.sinirsizKod : M.kalanKod(kalan), style: const TextStyle(color: Colors.white, fontSize: 19, letterSpacing: -0.4, height: 1.25, fontWeight: FontWeight.w700)),
        if (sinir != null) ...[
          const SizedBox(height: 12),
          ClipRRect(borderRadius: BorderRadius.circular(6), child: LinearProgressIndicator(value: sinir == 0 ? 1 : ((n(a['used']) ?? 0) / sinir).clamp(0, 1).toDouble(), minHeight: 9, color: Renk.vurgu, backgroundColor: const Color(0x33FFFFFF))),
          const SizedBox(height: 8),
          Text(M.kullanimda(n(a['used']) ?? 0, sinir), style: yazi),
        ],
        if (kalanV != null) Text(M.kalanVeli(kalanV), style: yazi),
      ]),
    );
  }

  Widget _isaret(Json k) {
    final dolu = jsonEvet(k['used']);
    return Padding(
      padding: const EdgeInsets.only(right: 12, top: 4),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(dolu ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded, size: 15, color: dolu ? Renk.yesil : const Color(0xFFB4BBC7)),
        const SizedBox(width: 4),
        Text('${k['label']}', style: TextStyle(color: dolu ? Renk.yesil : Renk.gri, fontSize: 12.5, fontWeight: FontWeight.w500)),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final api = widget.api;
    final hepsi = jsonSatirlar(veri['rows']);
    final gruplar = {for (final c in hepsi) '${c['group_id']}': '${c['group_name']}'};
    final aranan = kucukHarf(_ara.trim());
    bool kayitli(Json c) => jsonSatirlar(c['codes']).any((k) => k['kind'] != 'athlete' && jsonEvet(k['used']));
    final liste = [
      for (final c in hepsi)
        if ((_grup.isEmpty || '${c['group_id']}' == _grup) && kucukHarf('${c['full_name']}').contains(aranan) && (_durum.isEmpty || kayitli(c) == (_durum == 'var'))) c,
    ];
    final basilacak = liste.where(_basilir).toList();
    final eksik = int.tryParse('${veri['missing']}') ?? 0;
    return Material(
      color: Renk.zemin,
      child: Column(children: [
        UstBolum(
          brans: '${api.brans['key'] ?? ''}',
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const SayfaBasligi(M.uyeKodlari),
            const SizedBox(height: 12),
            TextField(onChanged: (v) => setState(() => _ara = v), decoration: const InputDecoration(hintText: M.ara, prefixIcon: Icon(Icons.search_rounded), isDense: true)),
          ]),
        ),
        SizedBox(height: 3, child: mesgul || _is ? LinearProgressIndicator(minHeight: 3, color: Renk.ana) : null),
        Expanded(
          child: RefreshIndicator(
            onRefresh: yukle,
            // Yüzlerce çocukta akıcı kalsın diye satırlar göründükçe kurulur.
            child: ListView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
              itemCount: liste.length + 1,
              itemBuilder: (_, i) {
                if (i > 0) {
                  final c = liste[i - 1];
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Kart(
                      padding: const EdgeInsets.fromLTRB(16, 13, 10, 13),
                      onTap: () => git(SporcuKodlariSayfasi(api: api, sporcuId: '${c['id']}')),
                      child: Row(children: [
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text('${c['full_name']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Renk.yazi, fontSize: 15, fontWeight: FontWeight.w600)),
                            Text('${c['group_name']}', style: const TextStyle(color: Renk.gri, fontSize: 12.5)),
                            Wrap(children: [for (final k in jsonSatirlar(c['codes'])) _isaret(k)]),
                          ]),
                        ),
                        const Icon(Icons.chevron_right_rounded, color: Color(0xFFB4BBC7), size: 22),
                      ]),
                    ),
                  );
                }
                return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  if (hata != null) Padding(padding: const EdgeInsets.all(8), child: Text(hata!, style: const TextStyle(color: Renk.kirmizi))),
                  if (veri.isNotEmpty) ...[
                    _hak(jsonHarita(veri['seats'])),
                    const SizedBox(height: 14),
                    if (eksik > 0) ...[
                      Kart(
                        child: Row(children: [
                          Expanded(child: Text(M.kodsuz(eksik), style: const TextStyle(color: Renk.yazi, fontWeight: FontWeight.w600, height: 1.35))),
                          const SizedBox(width: 10),
                          FilledButton(style: FilledButton.styleFrom(minimumSize: const Size(48, 44)), onPressed: _is ? null : _olustur, child: const Text(M.kodOlustur)),
                        ]),
                      ),
                      const SizedBox(height: 14),
                    ],
                    const KodUyarisi(),
                    const SizedBox(height: 14),
                    if (gruplar.length > 1) ...[Secenekler(secenekler: {'': M.hepsi, ...gruplar}, secili: _grup, koyuZemin: false, sec: (g) => setState(() => _grup = g)), const SizedBox(height: 10)],
                    Secenekler(secenekler: const {'': M.hepsi, 'yok': M.kodBekleyenler, 'var': M.kodKullananlar}, secili: _durum, koyuZemin: false, sec: (d) => setState(() => _durum = d)),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(minimumSize: const Size(64, 50)),
                      onPressed: _is || basilacak.isEmpty ? null : () => _fis(basilacak),
                      icon: const Icon(Icons.print_outlined, size: 21),
                      label: Text('${M.topluFis} · ${M.fisAdet(basilacak.length)}'),
                    ),
                    const SizedBox(height: 14),
                    if (liste.isEmpty) const BosDurum(simge: Icons.vpn_key_outlined, metin: M.kayitYok),
                  ],
                ]);
              },
            ),
          ),
        ),
      ]),
    );
  }
}

/// Bir çocuğun üç kodu: gönder, QR göster, yenile.
class SporcuKodlariSayfasi extends StatefulWidget {
  const SporcuKodlariSayfasi({super.key, required this.api, required this.sporcuId});
  final Api api;
  final String sporcuId;
  @override
  State<SporcuKodlariSayfasi> createState() => _SporcuKodlariSayfasiState();
}

class _SporcuKodlariSayfasiState extends State<SporcuKodlariSayfasi> with Yukleyici {
  @override
  Future<Json> getir() async {
    try {
      final rows = jsonSatirlar((await widget.api.istek('codes', sorgu: {'athlete_id': widget.sporcuId}))['rows']);
      return rows.isEmpty ? {} : rows.first;
    } on ApiHatasi catch (e) {
      if (e.durum == 404) throw M.sunucuEski;
      rethrow;
    }
  }

  Future<void> _istek(Future<void> Function() f) async {
    try {
      await f();
      if (mounted) await yukle();
    } catch (e) {
      if (mounted) bilgiGoster(context, e.toString());
    }
  }

  Future<void> _yenile(Json k) async {
    final ad = '${veri['full_name']}', tur = M.kucukTur('${k['label']}');
    if (!await onayIste(context, jsonEvet(k['used']) ? M.kodYenileDolu(ad, tur, '${k['user_name']}') : M.kodYenileBos(ad, tur), evet: M.kodYenile)) return;
    await _istek(() => widget.api.istek('codes/reset', method: 'POST', govde: {'athlete_id': widget.sporcuId, 'kind': k['kind']}));
  }

  void _qr(Json k) {
    final kod = '${k['code']}', adres = widget.api.kodAdresi('${k['code']}');
    showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('${veri['full_name']} · ${k['label']}', style: const TextStyle(fontSize: 18)),
        content: SizedBox(
          width: 260,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            BarcodeWidget(barcode: Barcode.qrCode(), data: adres.isEmpty ? kod : adres, width: 220, height: 220),
            const SizedBox(height: 14),
            Text(kod, style: const TextStyle(fontSize: 24, letterSpacing: 2, fontWeight: FontWeight.w700)),
          ]),
        ),
        actions: [FilledButton(onPressed: () => Navigator.pop(c), child: const Text(M.tamam))],
      ),
    );
  }

  Future<void> _paylas(Json k) async {
    try {
      await SharePlus.instance.share(ShareParams(text: _mesaj(widget.api, veri, k)));
    } catch (_) {
      if (mounted) bilgiGoster(context, M.acilamadi);
    }
  }

  Widget _kod(Json k) {
    final dolu = jsonEvet(k['used']), sporcu = k['kind'] == 'athlete';
    // Kulüpte yazılı telefon ilk velinindir; diğer kodlarda kişi WhatsApp'ta seçilir.
    final tel = k['kind'] == 'parent1' ? '${veri['guardian_phone'] ?? ''}' : '';
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Kart(
        padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            SimgeRozeti(sporcu ? Icons.directions_run_rounded : Icons.family_restroom_rounded, boyut: 40),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${k['label']}', style: const TextStyle(color: Renk.yazi, fontSize: 15, fontWeight: FontWeight.w700)),
                Text(dolu ? '${M.kaydoldu}: ${k['user_name']}' : M.bekliyorKod, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: dolu ? Renk.yesil : Renk.gri, fontSize: 12.5, fontWeight: dolu ? FontWeight.w600 : FontWeight.w400)),
              ]),
            ),
            IconButton(onPressed: () => _yenile(k), icon: const Icon(Icons.autorenew_rounded, color: Renk.gri), tooltip: M.kodYenile),
          ]),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Material(
                color: Renk.soluk,
                borderRadius: BorderRadius.circular(14),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () async {
                    await Clipboard.setData(ClipboardData(text: '${k['code']}'));
                    if (mounted) bilgiGoster(context, M.kopyalandi);
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 14),
                    child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      Flexible(child: FittedBox(child: Text('${k['code']}', style: TextStyle(color: Renk.ana, fontSize: 25, letterSpacing: 2, fontWeight: FontWeight.w700)))),
                      const SizedBox(width: 12),
                      Icon(Icons.copy_rounded, size: 18, color: Renk.ana),
                    ]),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(child: FilledButton.icon(style: FilledButton.styleFrom(backgroundColor: const Color(0xFF128C4B), minimumSize: const Size(48, 46), padding: const EdgeInsets.symmetric(horizontal: 10)), onPressed: () => whatsappAc(context, tel, metin: _mesaj(widget.api, veri, k)), icon: const Icon(Icons.chat_rounded, size: 19), label: const FittedBox(child: Text(M.whatsapp)))),
                const SizedBox(width: 8),
                IconButton.filledTonal(style: IconButton.styleFrom(backgroundColor: Renk.soluk, foregroundColor: Renk.ana, minimumSize: const Size(48, 46)), onPressed: () => _qr(k), icon: const Icon(Icons.qr_code_2_rounded), tooltip: M.qrGoster),
                const SizedBox(width: 8),
                IconButton.filledTonal(style: IconButton.styleFrom(backgroundColor: Renk.soluk, foregroundColor: Renk.ana, minimumSize: const Size(48, 46)), onPressed: () => _paylas(k), icon: const Icon(Icons.share_rounded, size: 21), tooltip: M.paylas),
              ]),
            ]),
          ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final kodlar = jsonSatirlar(veri['codes']);
    return Sayfa(
      api: widget.api,
      baslik: M.uyeKodlari,
      mesgul: mesgul,
      hata: hata,
      yenile: yukle,
      cocuklar: [
        if (veri.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 4, 4, 14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${veri['full_name']}', style: const TextStyle(color: Renk.yazi, fontSize: 21, letterSpacing: -0.5, fontWeight: FontWeight.w700)),
              Text('${veri['group_name']}', style: const TextStyle(color: Renk.gri, height: 1.4)),
            ]),
          ),
          for (final k in kodlar) _kod(k),
          if (kodlar.isEmpty)
            Padding(padding: const EdgeInsets.only(bottom: 14), child: FilledButton(onPressed: () => _istek(() => widget.api.istek('codes/fill', method: 'POST')), child: const Text(M.kodOlustur)))
          else if (!kodlar.any((k) => k['kind'] == 'athlete'))
            const Padding(padding: EdgeInsets.only(bottom: 14), child: Kart(child: Text(M.sporcuKoduYok, style: TextStyle(color: Renk.yazi, height: 1.45)))),
          const KodUyarisi(),
        ] else if (!mesgul && hata == null)
          const BosDurum(simge: Icons.vpn_key_outlined, metin: M.kayitYok),
      ],
    );
  }
}
