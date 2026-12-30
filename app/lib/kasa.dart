import 'package:flutter/material.dart';

import 'aidat.dart' show buAy;
import 'api.dart';
import 'form.dart';
import 'grafik.dart';
import 'metinler.dart';
import 'paylas.dart';
import 'tema.dart';

/// Aylık gelir ve gider, kasadaki toplam ve hareketler. Aidat ödemeleri kendiliğinden gelir.
class KasaSayfasi extends StatefulWidget {
  const KasaSayfasi({super.key, required this.api});
  final Api api;
  @override
  State<KasaSayfasi> createState() => _KasaSayfasiState();
}

class _KasaSayfasiState extends State<KasaSayfasi> with Yukleyici {
  static const _gelirRengi = Color(0xFF1E8E52);
  static const _giderRengi = Color(0xFFE08A00);
  String _ay = buAy();

  @override
  Future<Json> getir() => widget.api.istek('cash', sorgu: {'period': _ay});

  Future<void> _ekle() async {
    final r = await formAc(
      context,
      baslik: '${M.kasa} · ${M.hareket}',
      alanlar: const [
        Alan('direction', M.gelirGider, tur: AlanTuru.secim, secenekler: {'out': M.gider, 'in': M.gelir}, zorunlu: true),
        Alan('category', M.tur, zorunlu: true),
        Alan('amount', M.tutar, tur: AlanTuru.sayi, zorunlu: true),
        Alan('method', M.yontem, tur: AlanTuru.secim, secenekler: M.yontemler, zorunlu: true),
        Alan('entry_date', M.tarih, tur: AlanTuru.tarih, zorunlu: true),
        Alan('note', M.aciklama),
      ],
      ilk: {'direction': 'out', 'method': 'cash', 'entry_date': tarihYaz(DateTime.now())},
      kaydet: (d) => widget.api.istek('cash', method: 'POST', govde: d),
    );
    if (r && mounted) await yukle();
  }

  Future<void> _iptal(Json h) async {
    if (!await onayIste(context, M.kayitIptal)) return;
    try {
      await widget.api.istek('cash/cancel', method: 'POST', govde: {'id': h['id']});
    } catch (e) {
      if (mounted) bilgiGoster(context, e.toString());
    }
    if (mounted) await yukle();
  }

  Widget _kutu(String ad, dynamic tutar, Color renk, IconData simge) => Expanded(
        child: Kart(
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(simge, color: renk, size: 22),
            const SizedBox(height: 6),
            FittedBox(fit: BoxFit.scaleDown, child: Text(widget.api.para(tutar), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 17, color: Renk.yazi))),
            Text(ad, style: const TextStyle(color: Renk.gri, fontSize: 12)),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final api = widget.api;
    final o = jsonHarita(veri['summary']);
    final b = jsonHarita(veri['balance']);
    final hazir = '${veri['period']}' == _ay;
    final satirlar = jsonSatirlar(veri['rows']);
    return Sayfa(
      api: api,
      baslik: M.kasa,
      mesgul: mesgul,
      hata: hata,
      yenile: yukle,
      dugme: Row(mainAxisSize: MainAxisSize.min, children: [
        if (hazir && satirlar.isNotEmpty)
          IconButton(
            onPressed: () => csvPaylas(context, 'kasa-$_ay', [
              [M.tarih, M.gelirGider, M.tur.split(' ').first, M.aciklama, M.yontem, M.tutar],
              for (final h in satirlar) [tarihGoster(h['entry_date']), h['direction'] == 'in' ? M.gelir : M.gider, h['category'], h['note'], M.yontemler['${h['method']}'], (h['amount'] as num).toDouble()],
            ]),
            icon: Icon(Icons.table_view_rounded, color: Renk.ana),
            tooltip: M.excel,
          ),
        EkleDugmesi(M.hareket, onPressed: _ekle),
      ]),
      ustEk: Column(children: [
        AySecici(
          ay: _ay,
          sec: (a) {
            setState(() => _ay = a);
            yukle();
          },
        ),
        const SizedBox(height: 14),
        const Text(M.kasadaki, style: TextStyle(color: Renk.panelYazi)),
        FittedBox(child: Text(b.isEmpty ? '-' : api.para(b['total']), style: const TextStyle(color: Colors.white, fontSize: 36, fontWeight: FontWeight.w700))),
        if (b.isNotEmpty) Text('${M.yontemler['cash']} ${api.para(b['cash'])} · ${M.yontemler['transfer']} ${api.para(b['transfer'])}', textAlign: TextAlign.center, style: const TextStyle(color: Renk.panelYazi, fontSize: 13)),
      ]),
      cocuklar: !hazir
          ? const []
          : [
              Row(children: [
                _kutu(M.gelir, (o['dues'] as num) + (o['other_in'] as num), _gelirRengi, Icons.south_west_rounded),
                const SizedBox(width: 10),
                _kutu(M.gider, o['out'], _giderRengi, Icons.north_east_rounded),
                const SizedBox(width: 10),
                _kutu(M.net, o['net'], Renk.ana, Icons.account_balance_wallet_rounded),
              ]),
              const Baslik(M.sonAltiAy),
              Kart(
                child: SutunGrafik(
                  renkler: const [_gelirRengi, _giderRengi],
                  adlar: const [M.gelir, M.gider],
                  sutunlar: [
                    for (final t in jsonSatirlar(veri['trend']))
                      Sutun(M.aylarKisa[int.parse('${t['period']}'.split('-')[1]) - 1], [(t['in'] as num).toDouble(), (t['out'] as num).toDouble()], '${M.gelir} ${api.para(t['in'])}, ${M.gider.toLowerCase()} ${api.para(t['out'])}'),
                  ],
                ),
              ),
              const Baslik(M.hareketler),
              if (satirlar.isEmpty) const Kart(child: SizedBox(width: double.infinity, child: Text(M.hareketYok, style: TextStyle(color: Renk.gri)))),
              for (final h in satirlar)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Kart(
                    padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
                    child: Row(children: [
                      Icon(h['direction'] == 'in' ? Icons.south_west_rounded : Icons.north_east_rounded, color: h['direction'] == 'in' ? _gelirRengi : _giderRengi),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('${h['category']}', style: const TextStyle(fontWeight: FontWeight.w600, color: Renk.yazi)),
                          Text([tarihGoster(h['entry_date']), M.yontemler['${h['method']}'], if ('${h['note']}'.isNotEmpty) h['note']].join(' · '), style: const TextStyle(color: Renk.gri, fontSize: 13)),
                        ]),
                      ),
                      const SizedBox(width: 8),
                      Text('${h['direction'] == 'in' ? '+' : '-'}${api.para(h['amount'])}', style: const TextStyle(fontWeight: FontWeight.w700, color: Renk.yazi)),
                      if (h['source'] == 'entry') IconButton(onPressed: () => _iptal(h), icon: const Icon(Icons.delete_outline_rounded, color: Renk.gri), tooltip: M.sil) else const SizedBox(width: 8, height: 48),
                    ]),
                  ),
                ),
            ],
    );
  }
}
