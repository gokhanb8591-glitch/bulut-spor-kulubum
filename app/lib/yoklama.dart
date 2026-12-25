import 'package:flutter/material.dart';

import 'api.dart';
import 'form.dart';
import 'metinler.dart';
import 'tema.dart';
import 'yonetim.dart';

class IdmanlarSayfasi extends StatefulWidget {
  const IdmanlarSayfasi({super.key, required this.api, required this.yonetici});
  final Api api;
  final bool yonetici;
  @override
  State<IdmanlarSayfasi> createState() => _IdmanlarSayfasiState();
}

class _IdmanlarSayfasiState extends State<IdmanlarSayfasi> {
  final _liste = GlobalKey<ListeSayfasiState>();
  DateTime _ilk = DateTime.now().subtract(const Duration(days: 7));
  DateTime _son = DateTime.now().add(const Duration(days: 7));

  Future<void> _aralik() async {
    final r = await showDateRangePicker(context: context, firstDate: DateTime(2020), lastDate: DateTime(DateTime.now().year + 2), initialDateRange: DateTimeRange(start: _ilk, end: _son));
    if (r == null || !mounted) return;
    setState(() {
      _ilk = r.start;
      _son = r.end;
    });
    await _liste.currentState?.yenile();
  }

  Future<void> _uret() async {
    final bugun = DateTime.now();
    try {
      final r = await widget.api.istek('trainings/generate', method: 'POST', govde: {'date_from': tarihYaz(bugun), 'date_to': tarihYaz(bugun.add(const Duration(days: 28)))});
      if (mounted) bilgiGoster(context, '${r['created']} ${M.uretildi}');
    } catch (e) {
      if (mounted) bilgiGoster(context, e.toString());
    }
    await _liste.currentState?.yenile();
  }

  Future<bool> _ekle(BuildContext c) async {
    final gruplar = await secenekYukle(widget.api, 'groups');
    final sahalar = await secenekYukle(widget.api, 'venues');
    if (!c.mounted) return false;
    return formAc(
      c,
      baslik: M.idmanEkle,
      alanlar: [
        Alan('group_id', M.grup, tur: AlanTuru.secim, secenekler: gruplar, zorunlu: true),
        Alan('venue_id', M.saha, tur: AlanTuru.secim, secenekler: sahalar),
        const Alan('training_date', M.tarih, tur: AlanTuru.tarih, zorunlu: true),
        const Alan('start_time', M.baslangic, tur: AlanTuru.saat, zorunlu: true),
        const Alan('duration_minutes', M.sure, tur: AlanTuru.sayi),
      ],
      ilk: {'training_date': tarihYaz(DateTime.now()), 'duration_minutes': 60},
      kaydet: (d) => widget.api.istek('trainings', method: 'POST', govde: d),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListeSayfasi(
      key: _liste,
      baslik: M.yoklama,
      eylemler: [
        IconButton(onPressed: _aralik, icon: const Icon(Icons.date_range), tooltip: M.tarih),
        if (widget.yonetici) IconButton(onPressed: _uret, icon: const Icon(Icons.auto_awesome_motion), tooltip: M.saatlerdenUret),
      ],
      yukle: () async => jsonSatirlar((await widget.api.istek('trainings', sorgu: {'date_from': tarihYaz(_ilk), 'date_to': tarihYaz(_son)}))['rows']),
      ekle: _ekle,
      satir: (c, s, yenile) {
        final bekleyen = int.tryParse('${s['pending_corrections']}') ?? 0;
        return Card(
          margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: ListTile(
            title: Text('${s['group_name']} · ${tarihGoster(s['training_date'])} ${s['start_time']}'),
            subtitle: Text('${s['venue_name'] ?? '-'} · ${M.idmanDurumlari['${s['status']}'] ?? s['status']} · ${s['marked_count']} ${M.isaretlendi}${bekleyen > 0 ? ' · $bekleyen ${M.bekleyenDuzeltme}' : ''}'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () async {
              await Navigator.push(c, MaterialPageRoute<void>(builder: (_) => YoklamaSayfasi(api: widget.api, idmanId: '${s['id']}', yonetici: widget.yonetici)));
              await yenile();
            },
          ),
        );
      },
    );
  }
}

class YoklamaSayfasi extends StatefulWidget {
  const YoklamaSayfasi({super.key, required this.api, required this.idmanId, required this.yonetici});
  final Api api;
  final String idmanId;
  final bool yonetici;
  @override
  State<YoklamaSayfasi> createState() => _YoklamaSayfasiState();
}

class _YoklamaSayfasiState extends State<YoklamaSayfasi> {
  Json _idman = {};
  List<Json> _satirlar = [];
  final Map<String, String> _secim = {};
  final Map<String, String> _ilkSecim = {};
  bool _mesgul = true;
  String? _hata;

  String get _durum => '${_idman['status'] ?? ''}';
  bool get _dogrudan => _durum == 'scheduled' || (widget.yonetici && _durum == 'completed');
  bool get _duzeltme => !_dogrudan && (_durum == 'completed' || _durum == 'approved');

  @override
  void initState() {
    super.initState();
    _yukle();
  }

  Future<void> _yukle() async {
    setState(() {
      _mesgul = true;
      _hata = null;
    });
    try {
      final d = await widget.api.istek('attendance', sorgu: {'training_id': widget.idmanId});
      if (!mounted) return;
      setState(() {
        _idman = jsonHarita(d['training']);
        _satirlar = jsonSatirlar(d['rows']);
        _secim.clear();
        _ilkSecim.clear();
        for (final s in _satirlar) {
          if (s['status'] != null) {
            _secim['${s['athlete_id']}'] = '${s['status']}';
            _ilkSecim['${s['athlete_id']}'] = '${s['status']}';
          }
        }
      });
    } catch (e) {
      if (mounted) setState(() => _hata = e.toString());
    } finally {
      if (mounted) setState(() => _mesgul = false);
    }
  }

  List<Json> _kalemler({required bool yalnizDegisen}) {
    return [
      for (final e in _secim.entries)
        if (!yalnizDegisen || _ilkSecim[e.key] != e.value) {'athlete_id': int.parse(e.key), 'status': e.value},
    ];
  }

  Future<void> _calistir(Future<void> Function() is_, {String? mesaj}) async {
    setState(() {
      _mesgul = true;
      _hata = null;
    });
    try {
      await is_();
      if (mounted && mesaj != null) bilgiGoster(context, mesaj);
      await _yukle();
    } catch (e) {
      if (mounted) {
        setState(() {
          _mesgul = false;
          _hata = e.toString();
        });
      }
    }
  }

  Future<void> _kaydet({bool bitir = false}) {
    return _calistir(() async {
      final kalemler = _kalemler(yalnizDegisen: false);
      if (kalemler.isNotEmpty) {
        await widget.api.istek('attendance', method: 'POST', govde: {'training_id': widget.idmanId, 'revision': _idman['revision'], 'items': kalemler});
      }
      if (bitir) await widget.api.istek('attendance/complete', method: 'POST', govde: {'training_id': widget.idmanId});
    }, mesaj: M.kaydedildi);
  }

  Future<void> _duzeltmeIste() async {
    final kalemler = _kalemler(yalnizDegisen: true);
    if (kalemler.isEmpty) {
      bilgiGoster(context, M.degisiklikYok);
      return;
    }
    final tamam = await formAc(
      context,
      baslik: M.duzeltmeIste,
      alanlar: const [Alan('reason', M.gerekce, zorunlu: true)],
      kaydet: (d) => widget.api.istek('corrections', method: 'POST', govde: {'training_id': widget.idmanId, 'reason': d['reason'], 'items': kalemler}),
    );
    if (tamam && mounted) {
      bilgiGoster(context, M.duzeltmeGonderildi);
      await _yukle();
    }
  }

  static const _renkler = {'present': Renk.yesil, 'absent': Renk.kirmizi, 'excused': Renk.mavi, 'late': Renk.turuncu};
  static const _kisa = {'present': 'Geldi', 'absent': 'Gelmedi', 'excused': 'İzinli', 'late': 'Geç'};

  int _say(String durum) => _secim.values.where((v) => v == durum).length;

  Widget _sayac(String durum, Color renk) {
    return Expanded(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 3),
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(color: Renk.panel, borderRadius: BorderRadius.circular(14)),
        child: Column(children: [
          Text('${_say(durum)}', style: TextStyle(color: renk, fontSize: 20, fontWeight: FontWeight.w800)),
          Text(M.yoklamaDurumlari[durum] ?? durum, style: const TextStyle(color: Renk.acikMavi, fontSize: 11)),
        ]),
      ),
    );
  }

  Widget _satir(Json s, bool duzenlenebilir) {
    final id = '${s['athlete_id']}';
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Kart(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        child: Column(children: [
          Row(children: [
            Avatar(api: widget.api, id: s['athlete_id'], ad: '${s['full_name']}', surum: s['photo_v'], boyut: 44),
            const SizedBox(width: 10),
            Expanded(child: Text('${s['full_name']}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16, color: Renk.lacivert))),
            if (s['jersey_no'] != null) Text('#${s['jersey_no']}', style: const TextStyle(color: Renk.mavi, fontWeight: FontWeight.w800)),
          ]),
          const SizedBox(height: 8),
          Row(children: [
            for (final d in _kisa.entries)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: Material(
                    color: _secim[id] == d.key ? _renkler[d.key] : Renk.soluk,
                    borderRadius: BorderRadius.circular(12),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: !duzenlenebilir || _mesgul ? null : () => setState(() => _secim[id] = d.key),
                      child: Container(
                        height: 46,
                        alignment: Alignment.center,
                        child: Text(
                          d.value,
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: _secim[id] == d.key ? (d.key == 'late' ? Renk.lacivert : Colors.white) : Renk.gri),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ]),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final duzenlenebilir = _dogrudan || _duzeltme;
    return Scaffold(
      body: Column(children: [
        UstBolum(
          brans: '${widget.api.brans['key'] ?? ''}',
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.arrow_back, color: Colors.white), tooltip: M.vazgec),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(_idman.isEmpty ? '' : '${tarihGoster(_idman['training_date'])} · ${_idman['start_time']} · ${M.idmanDurumlari[_durum] ?? _durum}', style: const TextStyle(color: Renk.acikMavi, fontSize: 13)),
                  Text(_idman.isEmpty ? M.yoklamaKisa : '${_idman['group_name'] ?? ''} ${M.yoklamaKisa.toLowerCase()}', style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800)),
                ]),
              ),
            ]),
            const SizedBox(height: 12),
            Row(children: [
              _sayac('present', const Color(0xFF6EE0A0)),
              _sayac('absent', const Color(0xFFFF9A9A)),
              _sayac('excused', const Color(0xFF9CCBF0)),
              _sayac('late', Renk.turuncu),
            ]),
          ]),
        ),
        if (_mesgul) const LinearProgressIndicator(minHeight: 3),
        Expanded(
          child: ListView(padding: const EdgeInsets.fromLTRB(16, 14, 16, 16), children: [
            if (_hata != null) Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(_hata!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
            if (!_mesgul && _satirlar.isEmpty && _hata == null) const Padding(padding: EdgeInsets.all(16), child: Text(M.kayitYok)),
            for (final s in _satirlar) _satir(s, duzenlenebilir),
            if (widget.yonetici && _durum == 'scheduled')
              TextButton(
                onPressed: _mesgul
                    ? null
                    : () async {
                        if (!await onayIste(context, '${M.iptalEt}?')) return;
                        await _calistir(() => widget.api.istek('trainings/cancel', method: 'POST', govde: {'id': widget.idmanId}));
                      },
                child: const Text(M.iptalEt),
              ),
          ]),
        ),
        if (duzenlenebilir || (widget.yonetici && _durum == 'completed'))
          Container(
            color: Colors.white,
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                child: Row(children: [
                  if (_dogrudan) Expanded(child: OutlinedButton(style: OutlinedButton.styleFrom(minimumSize: const Size(64, 50), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))), onPressed: _mesgul ? null : () => _kaydet(), child: const Text(M.kaydet))),
                  if (_durum == 'scheduled') ...[
                    const SizedBox(width: 10),
                    Expanded(flex: 2, child: FilledButton(onPressed: _mesgul ? null : () => _kaydet(bitir: true), child: const Text(M.idmaniBitir))),
                  ],
                  if (_duzeltme) Expanded(child: FilledButton(onPressed: _mesgul ? null : _duzeltmeIste, child: const Text(M.duzeltmeIste))),
                  if (widget.yonetici && _durum == 'completed') ...[
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 2,
                      child: FilledButton(
                        onPressed: _mesgul ? null : () => _calistir(() => widget.api.istek('attendance/approve', method: 'POST', govde: {'training_id': widget.idmanId}), mesaj: M.kaydedildi),
                        child: const Text(M.onayla),
                      ),
                    ),
                  ],
                ]),
              ),
            ),
          ),
      ]),
    );
  }
}

class DuzeltmelerSayfasi extends StatelessWidget {
  const DuzeltmelerSayfasi({super.key, required this.api});
  final Api api;

  Future<void> _karar(BuildContext c, Json s, bool onay, Future<void> Function() yenile) async {
    try {
      await api.istek('corrections/decide', method: 'POST', govde: {'id': s['id'], 'approve': onay});
    } catch (e) {
      if (c.mounted) bilgiGoster(c, e.toString());
    }
    await yenile();
  }

  @override
  Widget build(BuildContext context) {
    return ListeSayfasi(
      baslik: M.duzeltmeler,
      yukle: () async => jsonSatirlar((await api.istek('corrections'))['rows']),
      satir: (c, s, yenile) => Card(
        margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${s['group_name']} · ${tarihGoster(s['training_date'])} ${s['start_time']}', style: Theme.of(c).textTheme.titleMedium),
            Text('${M.isteyen}: ${s['requested_by_name']}'),
            Text('${M.gerekce}: ${s['reason']}'),
            const SizedBox(height: 6),
            for (final k in jsonSatirlar(s['items'])) Text('• ${k['full_name']}: ${M.yoklamaDurumlari['${k['status']}'] ?? k['status']}'),
            const SizedBox(height: 8),
            Row(mainAxisAlignment: MainAxisAlignment.end, children: [
              TextButton(onPressed: () => _karar(c, s, false, yenile), child: const Text(M.reddet)),
              const SizedBox(width: 8),
              FilledButton(onPressed: () => _karar(c, s, true, yenile), child: const Text(M.onayla)),
            ]),
          ]),
        ),
      ),
    );
  }
}
