import 'package:flutter/material.dart';

import 'api.dart';
import 'form.dart';
import 'metinler.dart';

Future<Map<String, String>> secenekYukle(Api api, String yol) async {
  final d = await api.istek(yol);
  return {for (final r in jsonSatirlar(d['rows'])) if (jsonEvet(r['is_active'] ?? 1)) '${r['id']}': '${r['name']}'};
}

Widget durumEtiketi(BuildContext context, Json s) {
  return jsonEvet(s['is_active']) ? const SizedBox.shrink() : Chip(label: const Text(M.pasif), visualDensity: VisualDensity.compact, backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest);
}

class KulupAyarSayfasi extends StatelessWidget {
  const KulupAyarSayfasi({super.key, required this.api, required this.kulup});
  final Api api;
  final Json kulup;
  @override
  Widget build(BuildContext context) {
    return FormSayfasi(
      baslik: M.kulupAyarlari,
      ilk: kulup,
      alanlar: const [
        Alan('name', M.kulupAdi, zorunlu: true),
        Alan('sport', M.brans),
        Alan('color_primary', M.anaRenk),
        Alan('color_secondary', M.ikinciRenk),
        Alan('currency', M.paraBirimi),
        Alan('dues_amount', M.aidatTutari, tur: AlanTuru.sayi),
        Alan('dues_day', M.odemeGunu, tur: AlanTuru.sayi),
        Alan('passive_after_days', M.pasifGun, tur: AlanTuru.sayi),
      ],
      kaydet: (d) => api.istek('club', method: 'POST', govde: d),
    );
  }
}

class GruplarSayfasi extends StatelessWidget {
  const GruplarSayfasi({super.key, required this.api});
  final Api api;
  static const _alanlar = [
    Alan('name', M.grupAdi, zorunlu: true),
    Alan('birth_year_from', M.dogumYiliIlk, tur: AlanTuru.sayi),
    Alan('birth_year_to', M.dogumYiliSon, tur: AlanTuru.sayi),
    Alan('is_active', M.aktif, tur: AlanTuru.anahtar),
  ];
  Future<bool> _form(BuildContext context, Json? ilk) {
    return formAc(context, baslik: M.gruplar, alanlar: _alanlar, ilk: ilk ?? {'is_active': true}, kaydet: (d) => api.istek('groups', method: 'POST', govde: d));
  }

  @override
  Widget build(BuildContext context) {
    return ListeSayfasi(
      baslik: M.gruplar,
      yukle: () async => jsonSatirlar((await api.istek('groups'))['rows']),
      ekle: (c) => _form(c, null),
      satir: (c, s, yenile) => ListTile(
        title: Text('${s['name']}'),
        subtitle: s['birth_year_from'] == null ? null : Text('${s['birth_year_from']} – ${s['birth_year_to'] ?? ''}'),
        trailing: durumEtiketi(c, s),
        onTap: () async {
          if (await _form(c, s)) await yenile();
        },
      ),
    );
  }
}

class SahalarSayfasi extends StatelessWidget {
  const SahalarSayfasi({super.key, required this.api});
  final Api api;
  Future<bool> _form(BuildContext context, Json? ilk) {
    return formAc(
      context,
      baslik: M.sahalar,
      alanlar: const [Alan('name', M.sahaAdi, zorunlu: true), Alan('is_active', M.aktif, tur: AlanTuru.anahtar)],
      ilk: ilk ?? {'is_active': true},
      kaydet: (d) => api.istek('venues', method: 'POST', govde: d),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListeSayfasi(
      baslik: M.sahalar,
      yukle: () async => jsonSatirlar((await api.istek('venues'))['rows']),
      ekle: (c) => _form(c, null),
      satir: (c, s, yenile) => ListTile(
        title: Text('${s['name']}'),
        trailing: durumEtiketi(c, s),
        onTap: () async {
          if (await _form(c, s)) await yenile();
        },
      ),
    );
  }
}

class SaatlerSayfasi extends StatelessWidget {
  const SaatlerSayfasi({super.key, required this.api});
  final Api api;
  @override
  Widget build(BuildContext context) {
    return ListeSayfasi(
      baslik: M.idmanSaatleri,
      yukle: () async => jsonSatirlar((await api.istek('schedules'))['rows']),
      ekle: (c) async {
        final gruplar = await secenekYukle(api, 'groups');
        final sahalar = await secenekYukle(api, 'venues');
        if (!c.mounted) return false;
        return formAc(
          c,
          baslik: M.idmanSaatleri,
          alanlar: [
            Alan('group_id', M.grup, tur: AlanTuru.secim, secenekler: gruplar, zorunlu: true),
            Alan('venue_id', M.saha, tur: AlanTuru.secim, secenekler: sahalar),
            const Alan('weekday', M.gun, tur: AlanTuru.secim, secenekler: M.gunler, zorunlu: true),
            const Alan('start_time', M.baslangic, tur: AlanTuru.saat, zorunlu: true),
            const Alan('duration_minutes', M.sure, tur: AlanTuru.sayi),
          ],
          ilk: {'duration_minutes': 60},
          kaydet: (d) => api.istek('schedules', method: 'POST', govde: d),
        );
      },
      satir: (c, s, yenile) => ListTile(
        title: Text('${s['group_name']} · ${M.gunler['${s['weekday']}'] ?? ''} ${s['start_time']}'),
        subtitle: Text('${s['venue_name'] ?? '-'} · ${s['duration_minutes']} dk'),
        trailing: IconButton(
          icon: const Icon(Icons.delete_outline),
          tooltip: M.sil,
          onPressed: () async {
            if (!await onayIste(c, M.silinsinMi, evet: M.sil)) return;
            try {
              await api.istek('schedules/delete', method: 'POST', govde: {'id': s['id']});
            } catch (e) {
              if (c.mounted) bilgiGoster(c, e.toString());
            }
            await yenile();
          },
        ),
      ),
    );
  }
}

class UyelerSayfasi extends StatelessWidget {
  const UyelerSayfasi({super.key, required this.api});
  final Api api;

  Future<bool> _form(BuildContext context, Json? ilk) async {
    final gruplar = await secenekYukle(api, 'groups');
    if (!context.mounted) return false;
    Json sonuc = {};
    final tamam = await formAc(
      context,
      baslik: M.uyeler,
      alanlar: [
        const Alan('full_name', M.adSoyad, zorunlu: true),
        const Alan('phone', M.telefon, zorunlu: true),
        const Alan('role', M.rol, tur: AlanTuru.secim, secenekler: M.roller, zorunlu: true),
        Alan('group_ids', M.yetkiliGruplar, tur: AlanTuru.cokluSecim, secenekler: gruplar),
        if (ilk == null) const Alan('password', M.ilkSifre) else const Alan('is_active', M.aktif, tur: AlanTuru.anahtar),
      ],
      ilk: ilk ?? {'role': 'coach'},
      kaydet: (d) async => sonuc = await api.istek('users', method: 'POST', govde: d),
    );
    if (tamam && ilk == null && sonuc['initial_password'] != null && context.mounted) {
      await sifreGoster(context, M.geciciSifre, '${sonuc['initial_password']}');
    }
    return tamam;
  }

  @override
  Widget build(BuildContext context) {
    return ListeSayfasi(
      baslik: M.uyeler,
      yukle: () async => jsonSatirlar((await api.istek('users'))['rows']),
      ekle: (c) => _form(c, null),
      satir: (c, s, yenile) => ListTile(
        title: Text('${s['full_name']}'),
        subtitle: Text('${M.roller['${s['role']}'] ?? s['role']} · ${s['phone']}'),
        leading: durumEtiketi(c, s),
        trailing: IconButton(
          icon: const Icon(Icons.key),
          tooltip: M.sifreSifirla,
          onPressed: () async {
            if (!await onayIste(c, '${s['full_name']}: ${M.sifreSifirla}?')) return;
            try {
              final r = await api.istek('users/password', method: 'POST', govde: {'id': s['id']});
              if (c.mounted && r['initial_password'] != null) await sifreGoster(c, M.geciciSifre, '${r['initial_password']}');
            } catch (e) {
              if (c.mounted) bilgiGoster(c, e.toString());
            }
          },
        ),
        onTap: () async {
          if (await _form(c, s)) await yenile();
        },
      ),
    );
  }
}

class SporcularSayfasi extends StatelessWidget {
  const SporcularSayfasi({super.key, required this.api, required this.yonetici, this.veli = false});
  final Api api;
  final bool yonetici;
  final bool veli;

  Future<bool> _form(BuildContext context, Json? ilk) async {
    final gruplar = await secenekYukle(api, 'groups');
    if (!context.mounted) return false;
    Json sonuc = {};
    final tamam = await formAc(
      context,
      baslik: M.sporcular,
      alanlar: [
        const Alan('full_name', M.adSoyad, zorunlu: true),
        const Alan('birth_date', M.dogumTarihi, tur: AlanTuru.tarih, zorunlu: true),
        Alan('group_id', M.grup, tur: AlanTuru.secim, secenekler: gruplar, zorunlu: true),
        const Alan('guardian_name', M.veliAdi),
        const Alan('guardian_phone', M.veliTelefonu),
        const Alan('is_active', M.aktif, tur: AlanTuru.anahtar),
      ],
      ilk: ilk ?? {'is_active': true},
      kaydet: (d) async => sonuc = await api.istek('athletes', method: 'POST', govde: d),
    );
    if (tamam && sonuc['parent_initial_password'] != null && context.mounted) {
      await sifreGoster(context, M.veliHesabiAcildi, '${sonuc['parent_initial_password']}');
    }
    return tamam;
  }

  @override
  Widget build(BuildContext context) {
    return ListeSayfasi(
      baslik: veli ? M.cocuklarim : M.sporcular,
      yukle: () async => jsonSatirlar((await api.istek('athletes'))['rows']),
      ekle: yonetici ? (c) => _form(c, null) : null,
      satir: (c, s, yenile) => ListTile(
        title: Text('${s['full_name']}'),
        subtitle: Text('${s['group_name']} · ${tarihGoster(s['birth_date'])}'),
        leading: durumEtiketi(c, s),
        trailing: IconButton(
          icon: const Icon(Icons.history),
          tooltip: M.yoklamaGecmisi,
          onPressed: () => Navigator.push(c, MaterialPageRoute<void>(builder: (_) => SporcuGecmisSayfasi(api: api, sporcu: s))),
        ),
        onTap: !yonetici
            ? () => Navigator.push(c, MaterialPageRoute<void>(builder: (_) => SporcuGecmisSayfasi(api: api, sporcu: s)))
            : () async {
                if (await _form(c, s)) await yenile();
              },
      ),
    );
  }
}

class SporcuGecmisSayfasi extends StatelessWidget {
  const SporcuGecmisSayfasi({super.key, required this.api, required this.sporcu});
  final Api api;
  final Json sporcu;
  @override
  Widget build(BuildContext context) {
    return ListeSayfasi(
      baslik: '${sporcu['full_name']} · ${M.yoklamaGecmisi}',
      yukle: () async => jsonSatirlar((await api.istek('athlete-attendance', sorgu: {'athlete_id': '${sporcu['id']}'}))['rows']),
      satir: (c, s, yenile) => ListTile(
        leading: Icon(s['status'] == 'present' ? Icons.check_circle : (s['status'] == 'absent' ? Icons.cancel : Icons.info), color: s['status'] == 'present' ? Colors.green.shade700 : (s['status'] == 'absent' ? Colors.red.shade700 : Colors.orange.shade800)),
        title: Text('${tarihGoster(s['training_date'])} · ${s['start_time']}'),
        subtitle: Text('${M.yoklamaDurumlari['${s['status']}'] ?? s['status']}${'${s['note'] ?? ''}'.isEmpty ? '' : ' · ${s['note']}'}'),
      ),
    );
  }
}
