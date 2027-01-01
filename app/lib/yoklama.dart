import 'package:flutter/material.dart';

import 'api.dart';
import 'form.dart';
import 'gunluk.dart';
import 'maclar.dart' show Etiket;
import 'metinler.dart';
import 'tema.dart';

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
  final Map<String, int> _dakika = {};
  final Map<String, int> _ilkDakika = {};
  String _ara = '';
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
        _dakika.clear();
        _ilkDakika.clear();
        for (final s in _satirlar) {
          if (s['status'] != null) {
            _secim['${s['athlete_id']}'] = '${s['status']}';
            _ilkSecim['${s['athlete_id']}'] = '${s['status']}';
            final dk = int.tryParse('${s['late_minutes']}');
            if (dk != null) _dakika['${s['athlete_id']}'] = _ilkDakika['${s['athlete_id']}'] = dk;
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
        if (!yalnizDegisen || _degisti(e.key)) {'athlete_id': int.parse(e.key), 'status': e.value, if (e.value == 'late' && _dakika[e.key] != null) 'late_minutes': _dakika[e.key]},
    ];
  }

  bool _degisti(String id) => _ilkSecim[id] != _secim[id] || (_secim[id] == 'late' && _ilkDakika[id] != _dakika[id]);
  bool get _kaydedilmemis => _secim.keys.any(_degisti);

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

  /// İşaretlenmemiş sporcuları "Geldi" yapar; velisi katılamayacak diyenleri hocaya bırakır.
  void _kalanlariGeldi() => setState(() {
        for (final s in _satirlar) {
          if (s['reply'] != 'no') _secim.putIfAbsent('${s['athlete_id']}', () => 'present');
        }
      });

  static const _renkler = {'present': Renk.yesil, 'absent': Renk.kirmizi, 'excused': Color(0xFF3E7FB0), 'late': Renk.turuncu};
  static const _kisa = {'present': 'Geldi', 'absent': 'Gelmedi', 'excused': 'İzinli', 'late': 'Geç'};

  int _say(String durum) => _secim.values.where((v) => v == durum).length;

  Widget _sayac(String durum, Color renk) {
    return Expanded(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 3),
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), boxShadow: Kart.golge),
        child: Column(children: [
          Text('${_say(durum)}', style: TextStyle(color: renk, fontSize: 24, height: 1.1, fontWeight: FontWeight.w700)),
          Text(M.yoklamaDurumlari[durum] ?? durum, style: const TextStyle(color: Renk.gri, fontSize: 12, fontWeight: FontWeight.w600)),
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
            Avatar(api: widget.api, id: s['athlete_id'], ad: '${s['full_name']}', surum: s['photo_v'], boyut: 60),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${s['full_name']}', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16, color: Renk.yazi)),
                if ('${s['light'] ?? ''}'.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 5), child: Etiket((M.hafifCalisacak('${s['light']}'), Renk.turuncuZemin, Renk.koyuTuruncu))),
                if (s['reply'] != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Icon(s['reply'] == 'yes' ? Icons.thumb_up_rounded : Icons.thumb_down_rounded, size: 15, color: s['reply'] == 'yes' ? Renk.yesil : Renk.kirmizi),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Text(
                          s['reply'] == 'yes' ? M.katilacak : '${M.katilamayacak}${'${s['reason'] ?? ''}'.isEmpty ? '' : ': ${s['reason']}'}',
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: s['reply'] == 'yes' ? Renk.yesil : Renk.kirmizi),
                        ),
                      ),
                    ]),
                  ),
              ]),
            ),
            if (s['jersey_no'] != null) Text('#${s['jersey_no']}', style: TextStyle(color: Renk.ana, fontWeight: FontWeight.w600)),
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
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: _secim[id] == d.key ? (d.key == 'late' ? Renk.yazi : Colors.white) : Renk.gri),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ]),
          if (_secim[id] == 'late') ...[
            const SizedBox(height: 10),
            Row(children: [
              const Expanded(child: Text(M.kacDakika, style: TextStyle(color: Renk.gri, fontWeight: FontWeight.w600, fontSize: 13))),
              if (_dakika[id] != null) Text('${_dakika[id]} dk', style: const TextStyle(color: Renk.yazi, fontWeight: FontWeight.w700)),
            ]),
            const SizedBox(height: 6),
            Row(children: [
              for (final dk in const [5, 10, 15, 20, 30, 45])
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: Material(
                      color: _dakika[id] == dk ? Renk.turuncu : Renk.turuncuZemin,
                      borderRadius: BorderRadius.circular(10),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: !duzenlenebilir || _mesgul ? null : () => setState(() => _dakika[id] = dk),
                        child: SizedBox(height: 40, child: Center(child: Text('$dk', style: const TextStyle(fontWeight: FontWeight.w600, color: Renk.yazi)))),
                      ),
                    ),
                  ),
                ),
            ]),
          ],
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final duzenlenebilir = _dogrudan || _duzeltme;
    final liste = _satirlar.where((s) => kucukHarf('${s['full_name']}').contains(kucukHarf(_ara))).toList();
    final evet = _satirlar.where((s) => s['reply'] == 'yes').length;
    final hayir = _satirlar.where((s) => s['reply'] == 'no').length;
    return PopScope(
      canPop: !_kaydedilmemis,
      onPopInvokedWithResult: (cikti, _) async {
        if (cikti || !await onayIste(context, M.kaydedilmedi) || !context.mounted) return;
        Navigator.pop(context);
      },
      child: Scaffold(
      body: Column(children: [
        UstBolum(
          brans: '${widget.api.brans['key'] ?? ''}',
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              IconButton(onPressed: () => Navigator.maybePop(context), icon: Icon(Icons.arrow_back_rounded, color: Renk.ana), tooltip: M.geri),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(_idman.isEmpty ? '' : '${tarihGoster(_idman['training_date'])} · ${_idman['start_time']} · ${M.idmanDurumlari[_durum] ?? _durum}', style: TextStyle(color: Renk.ana, fontSize: 13, fontWeight: FontWeight.w600)),
                  Text(_idman.isEmpty ? M.yoklamaKisa : '${_idman['group_name'] ?? ''} ${M.yoklamaKisa.toLowerCase()}', style: const TextStyle(color: Renk.yazi, fontSize: 24, fontWeight: FontWeight.w700)),
                ]),
              ),
            ]),
            if (_ilkSecim.values.any((d) => d == 'present' || d == 'late') && _idman['training_date'] == tarihYaz(DateTime.now()))
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(onPressed: _mesgul ? null : () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => TeslimSayfasi(api: widget.api, idmanId: widget.idmanId))), icon: const Icon(Icons.how_to_reg_rounded, size: 20), label: const Text(M.teslim, style: TextStyle(fontWeight: FontWeight.w700))),
              ),
            if (evet + hayir > 0) Padding(padding: const EdgeInsets.only(left: 12, top: 6), child: Text(M.yanitOzeti(evet, hayir, _satirlar.length - evet - hayir), style: const TextStyle(color: Renk.koyuTuruncu, fontWeight: FontWeight.w600, fontSize: 13))),
            const SizedBox(height: 12),
            Row(children: [
              _sayac('present', Renk.yesil),
              _sayac('absent', Renk.kirmizi),
              _sayac('excused', const Color(0xFF3E7FB0)),
              _sayac('late', Renk.koyuTuruncu),
            ]),
          ]),
        ),
        if (_mesgul) const LinearProgressIndicator(minHeight: 3),
        Expanded(
          child: ListView(padding: const EdgeInsets.fromLTRB(16, 14, 16, 16), children: [
            if (_hata != null) Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(_hata!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
            if (!_mesgul && _satirlar.isEmpty && _hata == null) const Padding(padding: EdgeInsets.all(16), child: Text(M.kayitYok)),
            if (_satirlar.length > 5) ...[
              TextField(onChanged: (v) => setState(() => _ara = v), decoration: const InputDecoration(hintText: M.ara, prefixIcon: Icon(Icons.search_rounded), isDense: true)),
              const SizedBox(height: 10),
            ],
            if (_dogrudan && _satirlar.any((s) => s['reply'] != 'no' && !_secim.containsKey('${s['athlete_id']}')))
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(foregroundColor: Renk.yesil, side: const BorderSide(color: Renk.yesil), minimumSize: const Size(64, 48), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
                  onPressed: _mesgul ? null : _kalanlariGeldi,
                  icon: const Icon(Icons.done_all_rounded),
                  label: const Text(M.kalanlariGeldi, style: TextStyle(fontWeight: FontWeight.w600)),
                ),
              ),
            for (final s in liste) _satir(s, duzenlenebilir),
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
            decoration: BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: Renk.cizgi))),
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                child: Row(children: [
                  if (_dogrudan) Expanded(child: OutlinedButton(style: OutlinedButton.styleFrom(minimumSize: const Size(64, 50), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))), onPressed: _mesgul ? null : () => _kaydet(), child: const FittedBox(child: Text(M.kaydet)))),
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
      ),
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
      satir: (c, s, yenile) => Padding(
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
    );
  }
}
