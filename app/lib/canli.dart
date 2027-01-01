import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'api.dart';
import 'form.dart';
import 'maclar.dart';
import 'metinler.dart';
import 'tema.dart';

/// Canlı skor: hoca ya da yönetici girer, veliler izler.
class CanliSayfasi extends StatefulWidget {
  const CanliSayfasi({super.key, required this.api, required this.mac, required this.kulupAdi, required this.yazar});
  final Api api;
  final Json mac;
  final String kulupAdi;
  final bool yazar;
  @override
  State<CanliSayfasi> createState() => _CanliSayfasiState();
}

class _CanliSayfasiState extends State<CanliSayfasi> {
  Json _d = {};
  String? _hata;
  bool _is = false;
  int _sira = 0;
  Timer? _saat;

  String get _id => '${widget.mac['id']}';
  int get _canli => int.tryParse('${_d['live']}') ?? 0;

  @override
  void initState() {
    super.initState();
    _cek();
    _saat = Timer.periodic(const Duration(seconds: 15), (_) {
      // Uygulama arka plandayken ve skor girilirken sorulmaz.
      if (!_is && WidgetsBinding.instance.lifecycleState != AppLifecycleState.paused) _cek();
    });
  }

  @override
  void dispose() {
    _saat?.cancel();
    super.dispose();
  }

  Future<void> _cek() async {
    final sira = ++_sira;
    try {
      final d = await widget.api.istek('matches/live', sorgu: {'id': _id});
      if (!mounted || sira != _sira) return;
      setState(() {
        _d = d;
        _hata = null;
      });
      if ('${d['status']}' == 'played') _saat?.cancel();
    } catch (e) {
      if (mounted && sira == _sira) setState(() => _hata = e is ApiHatasi && e.durum == 404 ? M.sunucuEski : e.toString());
    }
  }

  Future<void> _yap(String islem, [Json ek = const {}]) async {
    if (_is) return;
    setState(() => _is = true);
    _sira++;
    try {
      final d = await widget.api.istek('matches/live', method: 'POST', govde: {'id': _id, 'action': islem, ...ek});
      if (!mounted) return;
      setState(() => _d = d);
      if (islem == 'score') HapticFeedback.mediumImpact();
      if (islem == 'abandon') Navigator.pop(context);
    } catch (e) {
      if (mounted) bilgiGoster(context, e.toString());
    } finally {
      if (mounted) setState(() => _is = false);
    }
  }

  Future<void> _not() => formAc(context, baslik: M.anNotu, alanlar: const [Alan('note', M.anNotuIpucu, zorunlu: true)], ilk: const {}, kaydet: (d) => _yap('note', {'note': d['note']}));

  bool get _ev => jsonEvet(widget.mac['is_home']);

  /// Skor her yerde ev sahibi önce yazılır.
  String _skor(Json x) => _ev ? '${x['our']} - ${x['their']}' : '${x['their']} - ${x['our']}';

  Widget _skorGir(String ad, String taraf, Color renk) {
    final adimlar = [for (final x in (_d['steps'] as List? ?? const [1])) '$x'];
    return Expanded(
      child: Column(children: [
        Text(ad, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Renk.yazi, fontSize: 13, fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        for (final a in adimlar)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: FilledButton(
              style: FilledButton.styleFrom(backgroundColor: renk, minimumSize: Size(double.infinity, adimlar.length == 1 ? 84 : 54)),
              onPressed: _is ? null : () => _yap('score', {'side': taraf, 'points': int.parse(a)}),
              child: Text('+$a', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700)),
            ),
          ),
      ]),
    );
  }

  Widget _yonet() {
    if (_canli == 0) {
      if ('${_d['status']}' != 'scheduled' || gunFarki(widget.mac['match_date']) != 0) return const Kart(child: Text(M.canliKapali, style: TextStyle(color: Renk.gri)));
      return Kart(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text(M.canliBaslatAlt, style: TextStyle(color: Renk.gri, height: 1.45)),
          const SizedBox(height: 14),
          FilledButton.icon(onPressed: _is ? null : () => _yap('start'), icon: const Icon(Icons.play_arrow_rounded), label: const Text(M.canliBaslat)),
        ]),
      );
    }
    final biz = _skorGir(widget.kulupAdi, 'us', Renk.ana);
    final onlar = _skorGir('${widget.mac['opponent']}', 'them', const Color(0xFF4A5364));
    Widget dugme(IconData s, String ad, VoidCallback f) => OutlinedButton.icon(style: OutlinedButton.styleFrom(minimumSize: const Size(48, 46), padding: const EdgeInsets.symmetric(horizontal: 12)), onPressed: _is ? null : f, icon: Icon(s, size: 19), label: Text(ad));
    return Kart(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [_ev ? biz : onlar, const SizedBox(width: 12), _ev ? onlar : biz]),
        const SizedBox(height: 4),
        Wrap(spacing: 8, runSpacing: 8, children: [
          dugme(Icons.undo_rounded, M.geriAlSon, () => _yap('undo')),
          _canli == 1 ? dugme(Icons.pause_rounded, M.araVer, () => _yap('break')) : dugme(Icons.play_arrow_rounded, M.devamEt, () => _yap('resume')),
          dugme(Icons.edit_note_rounded, M.anNotu, _not),
        ]),
        const SizedBox(height: 14),
        FilledButton.icon(
          style: FilledButton.styleFrom(backgroundColor: Renk.kirmizi),
          onPressed: _is
              ? null
              : () async {
                  if (await onayIste(context, M.maciBitirSoru(_skor(_d)), evet: M.maciBitir)) await _yap('end');
                },
          icon: const Icon(Icons.sports_score_rounded),
          label: const Text(M.maciBitir),
        ),
        TextButton(
          onPressed: _is
              ? null
              : () async {
                  if (await onayIste(context, M.canliVazgecSoru, evet: M.canliVazgec)) await _yap('abandon');
                },
          child: const Text(M.canliVazgec),
        ),
      ]),
    );
  }

  Widget _olay(Json e) {
    final tur = '${e['kind']}';
    final biz = '${e['side']}' == 'us';
    final (simge, renk, metin) = switch (tur) {
      'start' => (Icons.play_arrow_rounded, Renk.ana, M.macBasladi),
      'break' => (Icons.pause_rounded, Renk.koyuTuruncu, M.araVer),
      'resume' => (Icons.play_arrow_rounded, Renk.ana, M.devamEt),
      'score' => (Icons.add_rounded, biz ? Renk.yesil : Renk.gri, '${biz ? widget.kulupAdi : widget.mac['opponent']} +${e['points']}'),
      _ => (Icons.chat_bubble_outline_rounded, Renk.ana, '${e['note']}'),
    };
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(children: [
        SizedBox(width: 38, child: Text("${e['minute']}'", style: const TextStyle(color: Renk.gri, fontWeight: FontWeight.w600, fontSize: 13))),
        SimgeRozeti(simge, boyut: 32, renk: renk),
        const SizedBox(width: 12),
        Expanded(child: Text(metin, style: const TextStyle(color: Renk.yazi, fontSize: 14, height: 1.35, fontWeight: FontWeight.w600))),
        if (tur == 'score') const SizedBox(width: 10),
        if (tur == 'score') Text(_skor(e), style: const TextStyle(color: Renk.yazi, fontWeight: FontWeight.w700, fontSize: 15)),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final olaylar = jsonSatirlar(_d['events']);
    final bitti = '${_d['status']}' == 'played';
    return Sayfa(
      api: widget.api,
      baslik: M.canliSkor,
      mesgul: _is || (_d.isEmpty && _hata == null),
      hata: _hata,
      yenile: _cek,
      ustEk: Column(children: [
        MacTablosu(
          api: widget.api,
          mac: {...widget.mac, 'live': _canli, 'live_our': _d['our'], 'live_their': _d['their'], if (_d.isNotEmpty) 'status': _d['status'], if (bitti) ...{'our_score': _d['our'], 'their_score': _d['their']}},
          kulupAdi: widget.kulupAdi,
          arma: 72,
        ),
        if (_canli > 0) ...[const SizedBox(height: 12), CanliEtiketi(ara: _canli == 2, ek: "${_d['minute']}'")],
        if (bitti) const Padding(padding: EdgeInsets.only(top: 10), child: Text(M.macBitti, style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600))),
      ]),
      cocuklar: [
        if (widget.yazar && _d.isNotEmpty && !bitti) _yonet(),
        if (!widget.yazar && _d.isNotEmpty) Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: Text(_canli > 0 ? M.kendiYenilenir : (bitti ? '' : M.canliKapali), textAlign: TextAlign.center, style: const TextStyle(color: Renk.gri, fontSize: 13))),
        if (olaylar.isNotEmpty) ...[
          const Baslik(M.olanlar),
          Kart(child: Column(children: [for (final e in olaylar) _olay(e)])),
        ],
      ],
    );
  }
}
