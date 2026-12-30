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
    if (durum == 'cancelled') return (M.iptal, Renk.kirmiziZemin, Renk.kirmizi);
    if (durum == 'completed' || durum == 'approved') return (M.idmanDurumlari[durum]!, Renk.yesilZemin, Renk.yesil);
    final gunuGeldi = (gunFarki(idman['training_date']) ?? 1) <= 0;
    if (onTap != null && gunuGeldi) return (M.yoklamaAl, Renk.turuncuZemin, Renk.koyuTuruncu);
    return (M.idmanDurumlari['scheduled']!, Renk.griZemin, Renk.gri);
  }

  @override
  Widget build(BuildContext context) {
    final beklenen = _etiket.$1 == M.yoklamaAl;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Kart(
        onTap: onTap,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            TakvimYapragi(tarih: '${idman['training_date']}'),
            const SizedBox(width: 13),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${idman['group_name']} · ${M.idman}', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15, letterSpacing: -0.2, height: 1.3, color: Renk.yazi)),
                BilgiSatiri(Icons.schedule_rounded, [if (tarihli) gunTarih(idman['training_date']).split(' ').last, '${idman['start_time']}', '${idman['duration_minutes']} dk'].join(' · ')),
                if (idman['venue_name'] != null) BilgiSatiri(Icons.place_rounded, '${idman['venue_name']}'),
              ]),
            ),
            if (onTap != null && !beklenen) Icon(Icons.chevron_right_rounded, color: Renk.ana),
          ]),
          const SizedBox(height: 10),
          Padding(padding: const EdgeInsets.only(left: 63), child: Wrap(spacing: 10, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
            Etiket(beklenen ? (M.yoklamaBekliyor, _etiket.$2, _etiket.$3) : _etiket),
            if (onTap != null && '${idman['status']}' == 'scheduled' && (int.tryParse('${idman['reply_yes']}') ?? 0) + (int.tryParse('${idman['reply_no']}') ?? 0) > 0) YanitSayilari(evet: '${idman['reply_yes']}', hayir: '${idman['reply_no']}'),
          ])),
          if (beklenen) ...[
            const SizedBox(height: 12),
            FilledButton.icon(onPressed: onTap, icon: const Icon(Icons.how_to_reg_rounded), label: const Text(M.yoklamaAl)),
          ],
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
  Widget _bir(IconData simge, String sayi, Color renk) => Row(mainAxisSize: MainAxisSize.min, children: [Icon(simge, size: 16, color: renk), const SizedBox(width: 3), Text(sayi, style: TextStyle(color: renk, fontWeight: FontWeight.w600, fontSize: 13))]);
  @override
  Widget build(BuildContext context) => Semantics(
        label: '$evet ${M.katilacak}, $hayir ${M.katilamayacak}',
        excludeSemantics: true,
        child: Row(mainAxisSize: MainAxisSize.min, children: [_bir(Icons.thumb_up_rounded, evet, Renk.yesil), const SizedBox(width: 10), _bir(Icons.thumb_down_rounded, hayir, Renk.kirmizi)]),
      );
}

/// Haftalık takvim: üstte günler, altta seçilen günün idman ve maçları.
class TakvimSayfasi extends StatefulWidget {
  const TakvimSayfasi({super.key, required this.api, required this.rol, this.gun});
  final Api api;
  final String rol;

  /// Açılışta seçili gün; verilmezse bugün.
  final DateTime? gun;
  @override
  State<TakvimSayfasi> createState() => _TakvimSayfasiState();
}

class _TakvimSayfasiState extends State<TakvimSayfasi> with Yukleyici {
  static DateTime _yalin(DateTime d) => DateTime(d.year, d.month, d.day);
  late DateTime _gun = _yalin(widget.gun ?? DateTime.now());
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
          Alan('venue_id', widget.api.bransMetni('venue_label', M.saha), tur: AlanTuru.secim, secenekler: sahalar),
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
      useRootNavigator: true,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(leading: const Icon(Icons.event_available_rounded), title: const Text(M.idmanEkle), onTap: () => Navigator.pop(c, 'idman')),
          ListTile(leading: Icon(bransSimgesi('${widget.api.brans['key']}')), title: Text('${widget.api.bransMetni('event_label', M.mac)} ${M.ekle}'), onTap: () => Navigator.pop(c, 'mac')),
          if (widget.rol == 'admin') ListTile(leading: const Icon(Icons.auto_awesome_motion_rounded), title: const Text(M.saatlerdenUret), onTap: () => Navigator.pop(c, 'uret')),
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
          color: secili ? Renk.ana : Colors.transparent,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: bugun && !secili ? BorderSide(color: Renk.ana, width: 1.4) : BorderSide.none),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => _sec(d),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(children: [
                Text(M.kisaGunler[d.weekday - 1], style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: secili ? Colors.white : Renk.gri)),
                Text('${d.day}', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: secili ? Colors.white : Renk.yazi)),
                const SizedBox(height: 4),
                Container(width: macli ? 16 : 6, height: 6, decoration: BoxDecoration(color: macli ? (secili ? Renk.vurgu : Renk.turuncu) : (dolu ? (secili ? Colors.white : Renk.ana) : Colors.transparent), borderRadius: BorderRadius.circular(3))),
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
      ustDuz: true,
      ustEk: Column(children: [
        Row(children: [
          IconButton(onPressed: () => _sec(DateTime(_gun.year, _gun.month, _gun.day - 7)), icon: Icon(Icons.chevron_left_rounded, color: Renk.ana), tooltip: M.oncekiHafta),
          Expanded(child: Text(ayAdi(gun.substring(0, 7)), textAlign: TextAlign.center, style: const TextStyle(color: Renk.yazi, fontWeight: FontWeight.w700, fontSize: 17))),
          IconButton(onPressed: () => _sec(DateTime(_gun.year, _gun.month, _gun.day + 7)), icon: Icon(Icons.chevron_right_rounded, color: Renk.ana), tooltip: M.sonrakiHafta),
        ]),
        Row(children: [
          for (final d in gunler) _gunKutusu(d, idmanlar.any((t) => '${t['training_date']}' == tarihYaz(d) && '${t['status']}' != 'cancelled'), maclar.any((m) => '${m['match_date']}' == tarihYaz(d) && '${m['status']}' != 'cancelled')),
        ]),
      ]),
      cocuklar: [
        Row(children: [
          Expanded(child: Text(gunTarih(gun), style: const TextStyle(fontSize: 16.5, letterSpacing: -0.3, fontWeight: FontWeight.w700, color: Renk.yazi))),
          if (_gun != _yalin(DateTime.now())) TextButton(onPressed: () => _sec(DateTime.now()), child: const Text(M.bugunkuGun)),
        ]),
        const SizedBox(height: 10),
        for (final m in gMac) mac(m),
        for (final t in gIdman) idman(t),
        if (!mesgul && hata == null && gMac.isEmpty && gIdman.isEmpty) ...[
          Kart(child: Row(children: [Icon(Icons.event_available_rounded, color: Renk.ana, size: 32), const SizedBox(width: 12), const Expanded(child: Text(M.gunBos, style: TextStyle(color: Renk.gri)))])),
          if (maclar.isNotEmpty || idmanlar.isNotEmpty) const Baslik(M.haftaninKalani),
          for (final m in maclar) mac(m),
          for (final t in idmanlar) idman(t, tarihli: true),
        ],
      ],
    );
  }
}
