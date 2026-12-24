import 'package:flutter/material.dart';

import 'api.dart';
import 'form.dart';
import 'metinler.dart';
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

  @override
  Widget build(BuildContext context) {
    final duzenlenebilir = _dogrudan || _duzeltme;
    return Scaffold(
      appBar: AppBar(title: Text(_idman.isEmpty ? M.yoklama : '${tarihGoster(_idman['training_date'])} ${_idman['start_time']}')),
      body: ListView(padding: const EdgeInsets.fromLTRB(12, 8, 12, 24), children: [
        if (_mesgul) const LinearProgressIndicator(),
        if (_idman.isNotEmpty) Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Text('${M.durum}: ${M.idmanDurumlari[_durum] ?? _durum}', style: Theme.of(context).textTheme.titleMedium)),
        if (_hata != null) Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Text(_hata!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
        if (!_mesgul && _satirlar.isEmpty && _hata == null) const Padding(padding: EdgeInsets.all(16), child: Text(M.kayitYok)),
        for (final s in _satirlar)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${s['full_name']}', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 8),
                Wrap(spacing: 8, runSpacing: 4, children: [
                  for (final d in M.yoklamaDurumlari.entries)
                    ChoiceChip(
                      label: Text(d.value),
                      selected: _secim['${s['athlete_id']}'] == d.key,
                      onSelected: !duzenlenebilir || _mesgul ? null : (_) => setState(() => _secim['${s['athlete_id']}'] = d.key),
                    ),
                ]),
              ]),
            ),
          ),
        const SizedBox(height: 12),
        if (_dogrudan) FilledButton(onPressed: _mesgul ? null : () => _kaydet(), child: const Text(M.kaydet)),
        if (_durum == 'scheduled') ...[
          const SizedBox(height: 8),
          FilledButton.tonal(onPressed: _mesgul ? null : () => _kaydet(bitir: true), child: const Text(M.idmaniBitir)),
        ],
        if (_duzeltme) FilledButton(onPressed: _mesgul ? null : _duzeltmeIste, child: const Text(M.duzeltmeIste)),
        if (widget.yonetici && _durum == 'completed') ...[
          const SizedBox(height: 8),
          FilledButton.tonal(
            onPressed: _mesgul ? null : () => _calistir(() => widget.api.istek('attendance/approve', method: 'POST', govde: {'training_id': widget.idmanId}), mesaj: M.kaydedildi),
            child: const Text(M.onayla),
          ),
        ],
        if (widget.yonetici && _durum == 'scheduled') ...[
          const SizedBox(height: 8),
          TextButton(
            onPressed: _mesgul
                ? null
                : () async {
                    if (!await onayIste(context, '${M.iptalEt}?')) return;
                    await _calistir(() => widget.api.istek('trainings/cancel', method: 'POST', govde: {'id': widget.idmanId}));
                  },
            child: const Text(M.iptalEt),
          ),
        ],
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
