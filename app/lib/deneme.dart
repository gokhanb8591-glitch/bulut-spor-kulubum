import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'api.dart';
import 'form.dart';
import 'giris.dart';
import 'metinler.dart';
import 'paylas.dart';
import 'tema.dart';

/// Girişsiz deneme başvurusu, birinci adım: başvuruya açık kulüplerden birini seçme.
class DenemeKulupSayfasi extends StatefulWidget {
  const DenemeKulupSayfasi({super.key, required this.api});
  final Api api;
  @override
  State<DenemeKulupSayfasi> createState() => _DenemeKulupSayfasiState();
}

class _DenemeKulupSayfasiState extends State<DenemeKulupSayfasi> with Yukleyici {
  String _ara = '';

  @override
  Future<Json> getir() async {
    try {
      return await widget.api.istek('trial/clubs');
    } on ApiHatasi catch (e) {
      // Eski sunucu bu sayfayı oturum ister sanır.
      if (e.durum == 404 || e.durum == 401) throw M.sunucuEski;
      rethrow;
    }
  }

  @override
  Widget build(BuildContext context) {
    final aranan = kucukHarf(_ara.trim());
    final hepsi = jsonSatirlar(veri['rows']);
    final liste = [for (final k in hepsi) if (kucukHarf('${k['name']} ${k['city']} ${(k['sports'] as List? ?? const []).join(' ')}').contains(aranan)) k];
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: Renk.zemin,
        body: RefreshIndicator(
          onRefresh: yukle,
          child: ListView(padding: EdgeInsets.zero, physics: const AlwaysScrollableScrollPhysics(), children: [
            const GirisUstu(baslik: M.denemeIdmani, alt: M.denemeSec, simge: Icons.emoji_people_rounded),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                if (mesgul) const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator())),
                if (hata != null) Text(hata!, textAlign: TextAlign.center, style: const TextStyle(color: Renk.kirmizi)),
                if (!mesgul && hata == null && hepsi.isEmpty) const BosDurum(simge: Icons.search_off_rounded, metin: M.denemeKulupYok),
                if (hepsi.length > 1) ...[
                  TextField(onChanged: (v) => setState(() => _ara = v), decoration: const InputDecoration(hintText: M.kulupAra, prefixIcon: Icon(Icons.search_rounded))),
                  const SizedBox(height: 16),
                ],
                if (hepsi.isNotEmpty && liste.isEmpty) const BosDurum(simge: Icons.search_off_rounded, metin: M.denemeBulunamadi),
                for (final k in liste)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Kart(
                      onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => DenemeFormSayfasi(api: widget.api, kod: '${k['code']}'))),
                      child: Row(children: [
                        _KulupLogosu(api: widget.api, kulup: k),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text('${k['name']}', style: const TextStyle(color: Renk.yazi, fontSize: 15.5, height: 1.25, fontWeight: FontWeight.w700)),
                            const SizedBox(height: 3),
                            Text([if ('${k['city']}'.isNotEmpty) k['city'], ...(k['sports'] as List? ?? const [])].join(' · '), style: const TextStyle(color: Renk.gri, fontSize: 12.5, height: 1.35)),
                          ]),
                        ),
                        const Icon(Icons.chevron_right_rounded, color: Color(0xFFB4BBC7)),
                      ]),
                    ),
                  ),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

class _KulupLogosu extends StatelessWidget {
  const _KulupLogosu({required this.api, required this.kulup});
  final Api api;
  final Json kulup;
  @override
  Widget build(BuildContext context) {
    final renk = renkCoz('${kulup['color']}');
    final harf = Text(basHarfler('${kulup['name']}'), style: TextStyle(color: renk, fontSize: 17, fontWeight: FontWeight.w700));
    return Container(
      width: 54,
      height: 54,
      alignment: Alignment.center,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(color: renk.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(16)),
      child: kulup['logo_v'] == null ? harf : Image.network(api.denemeLogoAdresi(kulup['code'], kulup['logo_v']), width: 42, height: 42, fit: BoxFit.contain, errorBuilder: (_, __, ___) => harf),
    );
  }
}

Color renkCoz(String s) => RegExp(r'^#[0-9A-Fa-f]{6}$').hasMatch(s) ? Color(0xFF000000 | int.parse(s.substring(1), radix: 16)) : Renk.ana;

/// İkinci adım: çocuk, grup, gün; sonunda kulübün WhatsApp'ı hazır mesajla açılır.
class DenemeFormSayfasi extends StatefulWidget {
  const DenemeFormSayfasi({super.key, required this.api, required this.kod});
  final Api api;
  final String kod;
  @override
  State<DenemeFormSayfasi> createState() => _DenemeFormSayfasiState();
}

class _DenemeFormSayfasiState extends State<DenemeFormSayfasi> with Yukleyici {
  final _k = {for (final a in const ['cocuk', 'yil', 'veli', 'telefon', 'not']) a: TextEditingController()};
  String _grup = '';
  Json _gun = {};
  bool _onay = false;
  bool _is = false;
  String? _uyari;
  Json _sonuc = {};

  @override
  Future<Json> getir() => widget.api.istek('trial/club', sorgu: {'code': widget.kod});

  @override
  void dispose() {
    for (final c in _k.values) {
      c.dispose();
    }
    super.dispose();
  }

  Json get _kulup => jsonHarita(veri['club']);
  int? get _yil => _k['yil']!.text.trim().length == 4 ? int.tryParse(_k['yil']!.text.trim()) : null;

  /// Yaş aralığı yazılı gruplardan doğum yılına uyanlar; uyan yoksa ya da yıl yazılmadıysa hepsi.
  (List<Json>, bool) _gruplar() {
    final hepsi = jsonSatirlar(veri['groups']);
    final y = _yil;
    if (y == null) return (hepsi, false);
    bool uyar(Json g) => (g['from'] != null || g['to'] != null) && y >= (int.tryParse('${g['from']}') ?? 0) && y <= (int.tryParse('${g['to']}') ?? 9999);
    final uyan = hepsi.where(uyar).toList();
    return uyan.isEmpty ? (hepsi, false) : (uyan, true);
  }

  Future<void> _gonder() async {
    String? eksik;
    if (_k['cocuk']!.text.trim().length < 3) {
      eksik = M.cocugunAdi;
    } else if (_yil == null) {
      eksik = M.dogumYili;
    } else if (_k['veli']!.text.trim().length < 3) {
      eksik = M.adinizSoyadiniz;
    } else if (_k['telefon']!.text.trim().isEmpty) {
      eksik = M.telefonunuz;
    }
    if (eksik != null) return setState(() => _uyari = '$eksik: ${M.zorunlu}');
    setState(() {
      _is = true;
      _uyari = null;
    });
    try {
      final r = await widget.api.istek('trial/apply', method: 'POST', govde: {
        'code': widget.kod,
        'child_name': _k['cocuk']!.text,
        'birth_year': _yil,
        'parent_name': _k['veli']!.text,
        'phone': _k['telefon']!.text,
        'note': _k['not']!.text,
        if (_grup.isNotEmpty) 'group_id': _grup,
        if (_gun.isNotEmpty) ...{'date': _gun['date'], 'time': _gun['time']},
        'consent': _onay ? 1 : 0,
      });
      if (!mounted) return;
      setState(() => _sonuc = r);
      await whatsappAc(context, '${r['phone']}', metin: '${r['text']}');
    } catch (e) {
      if (mounted) setState(() => _uyari = e.toString());
    } finally {
      if (mounted) setState(() => _is = false);
    }
  }

  Widget _alan(String ad, String etiket, IconData simge, {TextInputType? tur, int? uzunluk, int satir = 1}) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextField(
          controller: _k[ad],
          keyboardType: tur,
          maxLength: uzunluk,
          maxLines: satir,
          textCapitalization: tur == null ? TextCapitalization.words : TextCapitalization.none,
          onChanged: ad != 'yil'
              ? null
              : (_) => setState(() {
                    // Yıl değişince artık listede olmayan seçim taşınmasın.
                    if (!_gruplar().$1.any((g) => '${g['id']}' == _grup)) {
                      _grup = '';
                      _gun = {};
                    }
                  }),
          decoration: InputDecoration(labelText: etiket, counterText: '', prefixIcon: Icon(simge, size: 21)),
        ),
      );

  Widget _hap(String ad, bool secili, VoidCallback f, {String alt = ''}) => Material(
        color: secili ? Renk.ana : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: secili ? Renk.ana : Renk.cizgi)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: f,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(ad, style: TextStyle(color: secili ? Colors.white : Renk.yazi, fontSize: 14, fontWeight: FontWeight.w600)),
              if (alt.isNotEmpty) Text(alt, style: TextStyle(color: secili ? Renk.panelYazi : Renk.gri, fontSize: 12)),
            ]),
          ),
        ),
      );

  List<Widget> _form() {
    final (gruplar, uygun) = _gruplar();
    final secili = gruplar.where((g) => '${g['id']}' == _grup).firstOrNull;
    final gunler = jsonSatirlar(secili?['slots']);
    return [
      if ('${_kulup['note']}'.isNotEmpty) ...[
        Kart(child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Icon(Icons.info_outline_rounded, color: Renk.ana, size: 21), const SizedBox(width: 12), Expanded(child: Text('${_kulup['note']}', style: const TextStyle(color: Renk.yazi, height: 1.45)))])),
        const SizedBox(height: 16),
      ],
      _alan('cocuk', M.cocugunAdi, Icons.directions_run_rounded),
      _alan('yil', M.dogumYili, Icons.cake_outlined, tur: TextInputType.number, uzunluk: 4),
      if (gruplar.isNotEmpty) ...[
        Baslik(uygun ? '${M.hangiGrup} · ${M.yasinaUygun}' : M.hangiGrup),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final g in gruplar)
            _hap('${g['name']}', '${g['id']}' == _grup, () => setState(() {
                  _grup = '${g['id']}';
                  _gun = {};
                }), alt: '${g['sport_label']}'),
          _hap(M.grupKulup, _grup.isEmpty, () => setState(() {
                _grup = '';
                _gun = {};
              })),
        ]),
        const SizedBox(height: 16),
      ],
      if (secili != null) ...[
        const Baslik(M.hangiGun),
        if (gunler.isEmpty)
          const Padding(padding: EdgeInsets.fromLTRB(4, 0, 4, 16), child: Text(M.gunYok, style: TextStyle(color: Renk.gri)))
        else ...[
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final s in gunler) _hap('${s['label']}', s['date'] == _gun['date'] && s['time'] == _gun['time'], () => setState(() => _gun = s), alt: '${s['venue']}'),
            _hap(M.gunKulup, _gun.isEmpty, () => setState(() => _gun = {})),
          ]),
          const SizedBox(height: 16),
        ],
      ],
      _alan('veli', M.adinizSoyadiniz, Icons.person_outline_rounded),
      _alan('telefon', M.telefonunuz, Icons.phone_outlined, tur: TextInputType.phone),
      _alan('not', M.notIsterseniz, Icons.edit_note_rounded, tur: TextInputType.multiline, uzunluk: 300, satir: 2),
      CheckboxListTile(
        value: _onay,
        onChanged: (v) => setState(() => _onay = v ?? false),
        controlAffinity: ListTileControlAffinity.leading,
        contentPadding: EdgeInsets.zero,
        title: Text(M.denemeOnay(int.tryParse('${veri['keep_days']}') ?? 180), style: const TextStyle(color: Renk.yazi, fontSize: 13, height: 1.4)),
      ),
      const SizedBox(height: 10),
      if (_uyari != null) Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(_uyari!, textAlign: TextAlign.center, style: const TextStyle(color: Renk.kirmizi, fontWeight: FontWeight.w500, height: 1.4))),
      FilledButton.icon(
        style: FilledButton.styleFrom(backgroundColor: const Color(0xFF128C4B), minimumSize: const Size(64, 54)),
        onPressed: _is || !_onay ? null : _gonder,
        icon: const Icon(Icons.chat_rounded),
        label: Text(_is ? '…' : M.denemeGonder),
      ),
      const SizedBox(height: 6),
      TextButton(onPressed: () => whatsappAc(context, '${_kulup['phone']}', metin: M.soruMetni('${_kulup['name']}')), child: const Text(M.dogrudanYaz)),
    ];
  }

  List<Widget> _tamam() => [
        const SizedBox(height: 10),
        const Icon(Icons.check_circle_rounded, color: Renk.yesil, size: 72),
        const SizedBox(height: 14),
        const Text(M.basvuruAlindi, textAlign: TextAlign.center, style: TextStyle(color: Renk.yazi, fontSize: 21, letterSpacing: -0.5, fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        const Text(M.basvuruAlindiAlt, textAlign: TextAlign.center, style: TextStyle(color: Renk.gri, height: 1.45)),
        const SizedBox(height: 22),
        FilledButton.icon(style: FilledButton.styleFrom(backgroundColor: const Color(0xFF128C4B), minimumSize: const Size(64, 54)), onPressed: () => whatsappAc(context, '${_sonuc['phone']}', metin: '${_sonuc['text']}'), icon: const Icon(Icons.chat_rounded), label: const Text(M.whatsappAcTekrar)),
        const SizedBox(height: 6),
        TextButton(onPressed: () => Navigator.popUntil(context, (r) => r.isFirst), child: const Text(M.bitti)),
      ];

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Renk.zemin,
        appBar: AppBar(title: Text(_kulup.isEmpty ? M.denemeIdmani : '${_kulup['name']}', maxLines: 1, overflow: TextOverflow.ellipsis)),
        body: ListView(padding: const EdgeInsets.fromLTRB(20, 16, 20, 36), children: [
          if (mesgul) const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator())),
          if (hata != null) Text(hata!, textAlign: TextAlign.center, style: const TextStyle(color: Renk.kirmizi)),
          if (veri.isNotEmpty) ...(_sonuc.isEmpty ? _form() : _tamam()),
        ]),
      );
}
