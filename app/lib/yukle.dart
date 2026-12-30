import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:share_plus/share_plus.dart';

import 'api.dart';
import 'form.dart';
import 'kodlar.dart';
import 'liste.dart';
import 'metinler.dart';
import 'tema.dart';
import 'yonetim.dart';

/// Sporcu ekleme: önce kategori, sonra Excel, PDF ya da elle. Liste kaydedilmeden önce ekranda düzeltilir.
class SporcuEkleSayfasi extends StatefulWidget {
  const SporcuEkleSayfasi({super.key, required this.api, this.grup = '', this.ilkListe});
  final Api api;

  /// Kadroda seçili grup; boşsa çocuklar listede yazan gruba eklenir.
  final String grup;
  final List<ListeSatiri>? ilkListe;
  @override
  State<SporcuEkleSayfasi> createState() => _SporcuEkleSayfasiState();
}

class _SporcuEkleSayfasiState extends State<SporcuEkleSayfasi> with Yukleyici {
  static const _yeni = 'yeni';
  late String _kategori = widget.grup;
  late List<ListeSatiri> _liste = widget.ilkListe ?? [];

  /// Kulüpte olmayan grup adı: açılacaksa "yeni", yoksa eşlenen grubun kimliği.
  final Map<String, String> _esle = {};
  bool _is = false;

  @override
  Future<Json> getir() async {
    final r = await Future.wait([widget.api.istek('groups'), widget.api.istek('athletes'), widget.api.istek('codes').onError<ApiHatasi>((e, _) => e.durum == 404 ? throw M.sunucuEski : throw e)]);
    return {'groups': r[0]['rows'], 'athletes': r[1]['rows'], 'seats': r[2]['seats']};
  }

  Map<String, String> get _gruplar => {for (final g in jsonSatirlar(veri['groups'])) if (jsonEvet(g['is_active'] ?? 1)) '${g['id']}': '${g['name']}'};

  /// Satırın ekleneceği grubun kimliği; yeni açılacaksa "yeni", belli değilse boş.
  String _grupId(ListeSatiri s) {
    if (_kategori.isNotEmpty) return _kategori;
    final k = grupAnahtari(s.grup);
    if (k.isEmpty) return '';
    for (final g in _gruplar.entries) {
      if (grupAnahtari(g.value) == k) return g.key;
    }
    return _esle[k] ?? _yeni;
  }

  String _anahtar(String ad, String dogum) => '${grupAnahtari(ad)}|$dogum';

  String? _eksik(ListeSatiri s) => s.ad.trim().isEmpty ? M.adYok : (s.dogum.isEmpty ? M.dogumYok : (_grupId(s).isEmpty ? M.grupSecin : null));

  Future<void> _yap(Future<void> Function() f) async {
    setState(() => _is = true);
    try {
      await f();
    } catch (e) {
      if (mounted) bilgiGoster(context, e is ListeHatasi || e is ApiHatasi ? e.toString() : M.acilamadi);
    } finally {
      if (mounted) setState(() => _is = false);
    }
  }

  Future<void> _dosya(XTypeGroup tur) => _yap(() async {
        final f = await openFile(acceptedTypeGroups: [tur]);
        if (f == null || !mounted) return;
        if (await f.length() > 15 * 1024 * 1024) throw const ListeHatasi('Dosya en fazla 15 MB olabilir.');
        final satirlar = await listeOku(f.name, await f.readAsBytes(), gruplar: _gruplar.values.toList());
        if (satirlar.length > 500) throw const ListeHatasi('Bir seferde en fazla 500 sporcu yüklenebilir. Listeyi bölün.');
        if (mounted) {
          setState(() {
            _liste = satirlar;
            _esle.clear();
          });
        }
      });

  Future<void> _sablon() => _yap(() async {
        final b = await rootBundle.load('assets/sporcu-listesi-sablonu.xlsx');
        await SharePlus.instance.share(ShareParams(
          files: [XFile.fromData(b.buffer.asUint8List(b.offsetInBytes, b.lengthInBytes), mimeType: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet')],
          fileNameOverrides: ['sporcu-listesi-sablonu.xlsx'],
        ));
      });

  Future<void> _elle() async {
    try {
      if (await sporcuFormu(context, widget.api, {'is_active': true, if (_kategori.isNotEmpty) 'group_id': _kategori}) && mounted) await yukle();
    } catch (e) {
      if (mounted) bilgiGoster(context, e.toString());
    }
  }

  Future<void> _grupAc() async {
    Json r = {};
    if (!await formAc(context, baslik: M.yeniGrup, alanlar: const [Alan('name', M.grupAdi, zorunlu: true)], kaydet: (d) async => r = await widget.api.istek('groups', method: 'POST', govde: d))) return;
    await yukle();
    if (mounted) setState(() => _kategori = '${r['id'] ?? ''}');
  }

  Future<void> _duzelt(ListeSatiri s) async {
    final gruplar = _gruplar;
    await formAc(
      context,
      baslik: s.ad.isEmpty ? M.duzenle : s.ad,
      alanlar: [
        const Alan('ad', M.adSoyad, zorunlu: true),
        const Alan('dogum', M.dogumTarihi, tur: AlanTuru.tarih, zorunlu: true),
        if (_kategori.isEmpty) Alan('grup', M.grup, tur: AlanTuru.secim, secenekler: {for (final g in gruplar.values) g: g, if (s.grup.isNotEmpty && !gruplar.values.contains(s.grup)) s.grup: s.grup}, zorunlu: true),
        const Alan('veli', M.veliAdi),
        const Alan('telefon', M.veliTelefonu),
      ],
      ilk: {'ad': s.ad, 'dogum': s.dogum, 'grup': s.grup, 'veli': s.veli, 'telefon': s.telefon},
      kaydet: (d) async {
        final tel = '${d['telefon'] ?? ''}';
        if (tel.isNotEmpty && telefonCoz(tel).isEmpty) throw const ListeHatasi('Telefonu 0555 123 45 67 gibi yazın.');
        if (s.dogum != '${d['dogum']}') s.yalnizYil = false;
        s
          ..ad = '${d['ad']}'.trim()
          ..dogum = '${d['dogum']}'
          ..grup = '${d['grup'] ?? s.grup}'
          ..veli = '${d['veli'] ?? ''}'
          ..telefon = telefonCoz(tel);
      },
    );
    if (mounted) setState(() {});
  }

  Future<void> _kaydet() => _yap(() async {
        final yeniler = <String>{};
        final mevkiler = widget.api.mevkiler;
        final satirlar = [
          for (final s in _liste)
            () {
              final g = _grupId(s);
              if (g == _yeni) yeniler.add(s.grup);
              return {
                'full_name': s.ad,
                'birth_date': s.dogum,
                if (g == _yeni) 'group_name': s.grup else 'group_id': g,
                'jersey_no': (int.tryParse(s.forma) ?? 1000) > 999 ? '' : s.forma,
                'position': mevkiler.where((m) => kucukHarf(m) == kucukHarf(s.mevki)).firstOrNull ?? '',
                'guardian_name': s.veli,
                'guardian_phone': s.telefon,
              };
            }(),
        ];
        final r = await widget.api.istek('athletes/import', method: 'POST', govde: {'rows': satirlar, 'create_groups': yeniler.toList()});
        if (!mounted) return;
        final hatalar = jsonSatirlar(r['errors']);
        if (hatalar.isNotEmpty) {
          final h = hatalar.first;
          return bilgiGoster(context, '${_liste[int.parse('${h['row']}')].ad}: ${h['message']}');
        }
        final yok = int.tryParse('${r['without_code']}') ?? 0;
        bilgiGoster(context, yok > 0 ? M.kodHakYok(yok) : M.eklendiN(int.tryParse('${r['added']}') ?? 0));
        await Navigator.pushReplacement(context, MaterialPageRoute<void>(builder: (_) => KodlarSayfasi(api: widget.api)));
      });

  Widget _yol(IconData simge, String ad, String alt, VoidCallback f) => InkWell(
        onTap: _is || veri.isEmpty ? null : f,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
          child: Row(children: [
            SimgeRozeti(simge, boyut: 44),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(ad, style: const TextStyle(color: Renk.yazi, fontSize: 15, fontWeight: FontWeight.w600)),
                const SizedBox(height: 2),
                Text(alt, style: const TextStyle(color: Renk.gri, fontSize: 12.5)),
              ]),
            ),
            const Icon(Icons.chevron_right_rounded, color: Color(0xFFB4BBC7), size: 22),
          ]),
        ),
      );

  List<Widget> _secim() => [
        const Baslik(M.hangiKategori),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final g in {'': M.listedenAl, ..._gruplar}.entries)
            ChoiceChip(
              label: Text(g.value),
              selected: g.key == _kategori,
              showCheckmark: false,
              selectedColor: Renk.ana,
              backgroundColor: Colors.white,
              side: BorderSide(color: g.key == _kategori ? Renk.ana : Renk.cizgi),
              labelStyle: TextStyle(fontFamily: 'Jakarta', color: g.key == _kategori ? Colors.white : Renk.yazi, fontWeight: FontWeight.w600),
              onSelected: (_) => setState(() => _kategori = g.key),
            ),
          ActionChip(avatar: Icon(Icons.add_rounded, size: 18, color: Renk.ana), label: const Text(M.yeniGrup), backgroundColor: Colors.white, side: BorderSide(color: Renk.cizgi), onPressed: veri.isEmpty ? null : _grupAc),
        ]),
        Padding(padding: const EdgeInsets.fromLTRB(4, 10, 4, 18), child: Text(_kategori.isEmpty ? M.kategoriListe : M.kategoriTek(_gruplar[_kategori] ?? ''), style: const TextStyle(color: Renk.gri, fontSize: 13, height: 1.4))),
        ListeKarti(girinti: 74, satirlar: [
          _yol(Icons.table_view_rounded, M.excelYukle, M.excelYukleAlt, () => _dosya(const XTypeGroup(label: 'Excel', extensions: ['xlsx', 'csv'], mimeTypes: ['application/vnd.openxmlformats-officedocument.spreadsheetml.sheet', 'text/csv', 'text/comma-separated-values', 'application/vnd.ms-excel']))),
          _yol(Icons.picture_as_pdf_rounded, M.pdfYukle, M.pdfYukleAlt, () => _dosya(const XTypeGroup(label: 'PDF', extensions: ['pdf'], mimeTypes: ['application/pdf']))),
          _yol(Icons.edit_note_rounded, M.elleEkle, M.elleEkleAlt, _elle),
        ]),
        const SizedBox(height: 14),
        ListeKarti(satirlar: [_yol(Icons.download_rounded, M.sablonIndir, M.sablonAlt, _sablon)]),
      ];

  List<Widget> _onay() {
    final kayitli = {for (final a in jsonSatirlar(veri['athletes'])) _anahtar('${a['full_name']}', '${a['birth_date']}')};
    final gorulen = <String>{};
    final gruplar = _gruplar;
    final bilinmeyen = <String, String>{for (final s in _liste) if (_kategori.isEmpty && s.grup.isNotEmpty && !gruplar.values.any((g) => grupAnahtari(g) == grupAnahtari(s.grup))) grupAnahtari(s.grup): s.grup};
    final eksik = _liste.where((s) => _eksik(s) != null).length;
    var eklenecek = 0;
    final satirlar = <Widget>[];
    // Eksik satırlar en üstte; düzeltilmesi gereken hemen görünür.
    for (final s in [..._liste.where((s) => _eksik(s) != null), ..._liste.where((s) => _eksik(s) == null)]) {
      final e = _eksik(s);
      final k = _anahtar(s.ad, s.dogum);
      final atla = e == null ? (kayitli.contains(k) ? M.kayitliAtla : (!gorulen.add(k) ? M.listedeIki : null)) : null;
      if (e == null && atla == null) eklenecek++;
      final g = _grupId(s);
      final not = e ?? atla ?? (s.yalnizYil ? M.yalnizYilNot : null);
      satirlar.add(InkWell(
        onTap: _is ? null : () => _duzelt(s),
        child: Opacity(
          opacity: atla == null ? 1 : 0.55,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 11, 4, 11),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(s.ad.isEmpty ? '?' : s.ad, style: const TextStyle(color: Renk.yazi, fontSize: 14.5, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 2),
                  Text([if (s.dogum.isNotEmpty) tarihGoster(s.dogum), if (g.isNotEmpty) g == _yeni ? s.grup : gruplar[g] ?? '', if (s.telefon.isNotEmpty) s.telefon].join(' · '), style: const TextStyle(color: Renk.gri, fontSize: 12.5)),
                  if (not != null) Text(not, style: TextStyle(color: e != null ? Renk.kirmizi : Renk.koyuTuruncu, fontSize: 12.5, height: 1.4, fontWeight: FontWeight.w600)),
                ]),
              ),
              IconButton(onPressed: _is ? null : () => setState(() => _liste.remove(s)), icon: const Icon(Icons.close_rounded, size: 20, color: Renk.gri), tooltip: M.listedenCikar),
            ]),
          ),
        ),
      ));
    }
    final kalan = int.tryParse('${jsonHarita(jsonHarita(veri['seats'])['athlete'])['left']}');
    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(4, 8, 4, 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(M.bulundu(_liste.length), style: const TextStyle(color: Renk.yazi, fontSize: 19, letterSpacing: -0.4, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          const Text(M.onayAciklama, style: TextStyle(color: Renk.gri, height: 1.45)),
        ]),
      ),
      for (final b in bilinmeyen.entries)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Kart(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(M.kulupteYok(b.value), style: const TextStyle(color: Renk.yazi, fontWeight: FontWeight.w600)),
              const SizedBox(height: 12),
              InputDecorator(
                decoration: const InputDecoration(labelText: M.grup),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: _esle[b.key] ?? _yeni,
                    isExpanded: true,
                    isDense: true,
                    items: [const DropdownMenuItem(value: _yeni, child: Text(M.yeniAc)), for (final g in gruplar.entries) DropdownMenuItem(value: g.key, child: Text(g.value))],
                    onChanged: _is ? null : (v) => setState(() => _esle[b.key] = v ?? _yeni),
                  ),
                ),
              ),
            ]),
          ),
        ),
      if (eksik > 0)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Kart(
            renk: Renk.kirmiziZemin,
            padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
            child: Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, children: [
              Text(M.eksikVar(eksik), style: const TextStyle(color: Renk.kirmizi, fontWeight: FontWeight.w600)),
              TextButton(onPressed: _is ? null : () => setState(() => _liste.removeWhere((s) => _eksik(s) != null)), child: const Text(M.eksikleriCikar)),
            ]),
          ),
        ),
      if (kalan != null && eklenecek > kalan) Padding(padding: const EdgeInsets.only(bottom: 12), child: Kart(renk: const Color(0xFFFFF6E8), child: Text(M.kodHakkiYetmez(eklenecek - kalan), style: const TextStyle(color: Renk.yazi, height: 1.4)))),
      ListeKarti(girinti: 16, satirlar: satirlar),
      const SizedBox(height: 18),
      FilledButton(style: FilledButton.styleFrom(minimumSize: const Size(64, 54)), onPressed: _is || eksik > 0 || eklenecek == 0 || veri.isEmpty ? null : _kaydet, child: Text(_is ? '…' : M.ekleN(eklenecek))),
    ];
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: _liste.isEmpty,
        onPopInvokedWithResult: (cikti, _) {
          if (!cikti && !_is) setState(() => _liste = []);
        },
        child: Sayfa(
          api: widget.api,
          baslik: _liste.isEmpty ? M.sporcuEkleBaslik : M.onayBaslik,
          mesgul: mesgul || _is,
          hata: hata,
          cocuklar: _liste.isEmpty ? _secim() : _onay(),
        ),
      );
}
