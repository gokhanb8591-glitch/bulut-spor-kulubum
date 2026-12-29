import 'package:flutter/material.dart';

import 'api.dart';
import 'form.dart';
import 'maclar.dart';
import 'metinler.dart';
import 'tema.dart';
import 'yoklama.dart';
import 'yonetim.dart';

/// Tek idman satırı. Yönetici ve hocada yoklama durumu görünür ve dokununca yoklama açılır.
class IdmanKarti extends StatelessWidget {
  const IdmanKarti({super.key, required this.idman, this.onTap, this.tarihli = false});
  final Json idman;
  final VoidCallback? onTap;
  final bool tarihli;

  (String, Color, Color) get _etiket {
    final durum = '${idman['status']}';
    if (durum == 'cancelled') return (M.iptal, const Color(0xFFFBE0E0), const Color(0xFF9B2323));
    if (durum == 'completed' || durum == 'approved') return (M.idmanDurumlari[durum]!, const Color(0xFFDDF5E7), const Color(0xFF176B3F));
    final gunuGeldi = (gunFarki(idman['training_date']) ?? 1) <= 0;
    if (onTap != null && gunuGeldi) return (M.yoklamaAl, const Color(0xFFFFF1D6), const Color(0xFF8A5300));
    return (M.idmanDurumlari['scheduled']!, const Color(0xFFE8EDF5), Renk.gri);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Kart(
        onTap: onTap,
        child: Row(children: [
          Container(
            width: 58,
            height: 58,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: Color.lerp(Renk.ana, Colors.white, 0.88), borderRadius: BorderRadius.circular(16)),
            child: Text('${idman['start_time']}', style: TextStyle(color: Renk.ana, fontWeight: FontWeight.w900, fontSize: 16)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${idman['group_name']} · ${M.idman}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: Renk.lacivert)),
              Text([if (tarihli) gunTarih(idman['training_date']), if (idman['venue_name'] != null) '${idman['venue_name']}', '${idman['duration_minutes']} dk'].join(' · '), style: const TextStyle(color: Renk.gri, fontSize: 13)),
              const SizedBox(height: 6),
              Wrap(spacing: 8, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
                Etiket(_etiket),
                if (onTap != null && '${idman['status']}' == 'scheduled' && (int.tryParse('${idman['reply_yes']}') ?? 0) + (int.tryParse('${idman['reply_no']}') ?? 0) > 0) YanitSayilari(evet: '${idman['reply_yes']}', hayir: '${idman['reply_no']}'),
              ]),
            ]),
          ),
          if (onTap != null) const Icon(Icons.chevron_right, color: Renk.gri),
        ]),
      ),
    );
  }
}

/// Velilerin yanıtları: yeşil katılacak, kırmızı katılamayacak sayısı.
class YanitSayilari extends StatelessWidget {
  const YanitSayilari({super.key, required this.evet, required this.hayir});
  final String evet;
  final String hayir;
  Widget _bir(IconData simge, String sayi, Color renk) => Row(mainAxisSize: MainAxisSize.min, children: [Icon(simge, size: 16, color: renk), const SizedBox(width: 3), Text(sayi, style: TextStyle(color: renk, fontWeight: FontWeight.w800, fontSize: 13))]);
  @override
  Widget build(BuildContext context) => Semantics(
        label: '$evet ${M.katilacak}, $hayir ${M.katilamayacak}',
        excludeSemantics: true,
        child: Row(mainAxisSize: MainAxisSize.min, children: [_bir(Icons.thumb_up, evet, Renk.yesil), const SizedBox(width: 10), _bir(Icons.thumb_down, hayir, Renk.kirmizi)]),
      );
}

/// Haftalık takvim: üstte günler, altta seçilen günün idman ve maçları.
class TakvimSayfasi extends StatefulWidget {
  const TakvimSayfasi({super.key, required this.api, required this.rol});
  final Api api;
  final String rol;
  @override
  State<TakvimSayfasi> createState() => _TakvimSayfasiState();
}

class _TakvimSayfasiState extends State<TakvimSayfasi> with Yukleyici {
  static DateTime _yalin(DateTime d) => DateTime(d.year, d.month, d.day);
  DateTime _gun = _yalin(DateTime.now());
  DateTime get _pazartesi => DateTime(_gun.year, _gun.month, _gun.day - (_gun.weekday - 1));
  bool get _saha => widget.rol == 'admin' || widget.rol == 'coach';

  @override
  Future<Json> getir() {
    final p = _pazartesi;
    return widget.api.istek('calendar', sorgu: {'date_from': tarihYaz(p), 'date_to': tarihYaz(DateTime(p.year, p.month, p.day + 6))});
  }

  void _sec(DateTime d) {
    final eski = _pazartesi;
    setState(() => _gun = _yalin(d));
    if (_pazartesi != eski) {
      veri = {};
      yukle();
    }
  }

  Future<void> _idmanEkle() async {
    try {
      final gruplar = await secenekYukle(widget.api, 'groups');
      final sahalar = await secenekYukle(widget.api, 'venues');
      if (!mounted) return;
      final r = await formAc(
        context,
        baslik: M.idmanEkle,
        alanlar: [
          Alan('group_id', M.grup, tur: AlanTuru.secim, secenekler: gruplar, zorunlu: true),
          Alan('venue_id', M.saha, tur: AlanTuru.secim, secenekler: sahalar),
          const Alan('training_date', M.tarih, tur: AlanTuru.tarih, zorunlu: true),
          const Alan('start_time', M.baslangic, tur: AlanTuru.saat, zorunlu: true),
          const Alan('duration_minutes', M.sure, tur: AlanTuru.sayi),
        ],
        ilk: {'training_date': tarihYaz(_gun), 'duration_minutes': 60},
        kaydet: (d) => widget.api.istek('trainings', method: 'POST', govde: d),
      );
      if (r && mounted) await yukle();
    } catch (e) {
      if (mounted) bilgiGoster(context, e.toString());
    }
  }

  Future<void> _uret() async {
    final b = DateTime.now();
    try {
      final r = await widget.api.istek('trainings/generate', method: 'POST', govde: {'date_from': tarihYaz(b), 'date_to': tarihYaz(DateTime(b.year, b.month, b.day + 28))});
      if (mounted) bilgiGoster(context, '${r['created']} ${M.uretildi}');
    } catch (e) {
      if (mounted) bilgiGoster(context, e.toString());
    }
    if (mounted) await yukle();
  }

  Future<void> _ekle() async {
    final s = await showModalBottomSheet<String>(
      context: context,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(leading: const Icon(Icons.fitness_center), title: const Text(M.idmanEkle), onTap: () => Navigator.pop(c, 'idman')),
          ListTile(leading: Icon(bransSimgesi('${widget.api.brans['key']}')), title: Text('${widget.api.bransMetni('event_label', M.mac)} ${M.ekle}'), onTap: () => Navigator.pop(c, 'mac')),
          if (widget.rol == 'admin') ListTile(leading: const Icon(Icons.auto_awesome_motion), title: const Text(M.saatlerdenUret), onTap: () => Navigator.pop(c, 'uret')),
        ]),
      ),
    );
    if (!mounted) return;
    if (s == 'idman') await _idmanEkle();
    if (s == 'uret') await _uret();
    if (s == 'mac' && mounted) {
      if (await macFormu(context, widget.api, null, tarih: tarihYaz(_gun)) && mounted) await yukle();
    }
  }

  Widget _gunKutusu(DateTime d, bool dolu, bool macli) {
    final secili = d == _gun;
    final bugun = d == _yalin(DateTime.now());
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2),
        child: Material(
          color: secili ? Colors.white : (bugun ? const Color(0x33FFFFFF) : Colors.transparent),
          borderRadius: BorderRadius.circular(16),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => _sec(d),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(children: [
                Text(M.kisaGunler[d.weekday - 1], style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: secili ? Renk.gri : const Color(0xFFDCE9F7))),
                Text('${d.day}', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: secili ? Renk.lacivert : Colors.white)),
                const SizedBox(height: 4),
                Container(width: macli ? 16 : 6, height: 6, decoration: BoxDecoration(color: macli ? Renk.turuncu : (dolu ? (secili ? Renk.ana : const Color(0xFF9CCBF0)) : Colors.transparent), borderRadius: BorderRadius.circular(3))),
              ]),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final idmanlar = jsonSatirlar(veri['trainings']);
    final maclar = jsonSatirlar(veri['matches']);
    final gun = tarihYaz(_gun);
    final p = _pazartesi;
    final gunler = [for (var i = 0; i < 7; i++) DateTime(p.year, p.month, p.day + i)];
    final gIdman = idmanlar.where((t) => '${t['training_date']}' == gun).toList();
    final gMac = maclar.where((m) => '${m['match_date']}' == gun).toList();
    Widget mac(Json m) => MacSatiri(api: widget.api, mac: m, onTap: () => git(MacDetaySayfasi(api: widget.api, macId: '${m['id']}', rol: widget.rol, kulupAdi: '${widget.api.kulup['name']}')));
    Widget idman(Json t, {bool tarihli = false}) => IdmanKarti(idman: t, tarihli: tarihli, onTap: _saha ? () => git(YoklamaSayfasi(api: widget.api, idmanId: '${t['id']}', yonetici: widget.rol == 'admin')) : null);
    return Sayfa(
      api: widget.api,
      baslik: M.takvim,
      dugme: _saha ? EkleDugmesi(M.ekle, onPressed: _ekle) : null,
      mesgul: mesgul,
      hata: hata,
      yenile: yukle,
      ustEk: Column(children: [
        Row(children: [
          IconButton(onPressed: () => _sec(DateTime(_gun.year, _gun.month, _gun.day - 7)), icon: const Icon(Icons.chevron_left, color: Colors.white), tooltip: M.oncekiHafta),
          Expanded(child: Text(ayAdi(gun.substring(0, 7)), textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16))),
          IconButton(onPressed: () => _sec(DateTime(_gun.year, _gun.month, _gun.day + 7)), icon: const Icon(Icons.chevron_right, color: Colors.white), tooltip: M.sonrakiHafta),
        ]),
        Row(children: [
          for (final d in gunler) _gunKutusu(d, idmanlar.any((t) => '${t['training_date']}' == tarihYaz(d) && '${t['status']}' != 'cancelled'), maclar.any((m) => '${m['match_date']}' == tarihYaz(d) && '${m['status']}' != 'cancelled')),
        ]),
      ]),
      cocuklar: [
        Row(children: [
          Expanded(child: Text(gunTarih(gun), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Renk.lacivert))),
          if (_gun != _yalin(DateTime.now())) TextButton(onPressed: () => _sec(DateTime.now()), child: const Text(M.bugunkuGun)),
        ]),
        const SizedBox(height: 10),
        for (final m in gMac) mac(m),
        for (final t in gIdman) idman(t),
        if (!mesgul && hata == null && gMac.isEmpty && gIdman.isEmpty) ...[
          const Kart(child: Row(children: [Icon(Icons.event_available, color: Color(0xFFB9CDE3), size: 36), SizedBox(width: 12), Expanded(child: Text(M.gunBos, style: TextStyle(color: Renk.gri)))])),
          if (maclar.isNotEmpty || idmanlar.isNotEmpty) const Baslik(M.haftaninKalani),
          for (final m in maclar) mac(m),
          for (final t in idmanlar) idman(t, tarihli: true),
        ],
      ],
    );
  }
}
