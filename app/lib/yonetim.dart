import 'package:flutter/material.dart';

import 'api.dart';
import 'form.dart';
import 'kod.dart';
import 'kodlar.dart';
import 'metinler.dart';
import 'tema.dart';

/// [butunBranslar] yalnız gruplar içindir: bakılan branşla sınırlamaz, adın yanına branşı yazar.
Future<Map<String, String>> secenekYukle(Api api, String yol, {bool butunBranslar = false}) async {
  final d = await api.istek(yol, sorgu: butunBranslar ? {'all': '1'} : null);
  final bransli = butunBranslar && api.branslar.length > 1;
  return {for (final r in jsonSatirlar(d['rows'])) if (jsonEvet(r['is_active'] ?? 1)) '${r['id']}': bransli && !'${r['name']}'.contains('${r['sport_label']}') ? '${r['name']} · ${r['sport_label']}' : '${r['name']}'};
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
      ilk: {...kulup, 'dues_amount': paraYaz(kulup['dues_amount']).replaceAll('.', '')},
      alanlar: const [
        Alan('name', M.kulupAdi, zorunlu: true),
        Alan('currency', M.paraBirimi),
        Alan('dues_amount', M.aidatTutari, tur: AlanTuru.sayi),
        Alan('dues_day', M.odemeGunu, tur: AlanTuru.sayi),
        Alan('sibling_discount', M.kardesYuzde, tur: AlanTuru.sayi),
        Alan('dues_auto', M.otomatikAidat, tur: AlanTuru.anahtar),
        Alan('iban', M.ibanAlan),
        Alan('iban_name', M.ibanAdi),
        Alan('pay_note', M.odemeNotu),
        Alan('contact_phone', M.iletisim),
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
    final alanlar = [..._alanlar, if (api.branslar.length > 1) Alan('sport', M.brans, tur: AlanTuru.secim, secenekler: {for (final b in api.branslar) '${b['key']}': '${b['label']}'}, zorunlu: true)];
    return formAc(context, baslik: M.gruplar, alanlar: alanlar, ilk: ilk ?? {'is_active': true, 'sport': api.brans['key']}, kaydet: (d) => api.istek('groups', method: 'POST', govde: d));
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
      alanlar: const [Alan('name', M.sahaAdi, zorunlu: true), Alan('address', M.sahaAdresi), Alan('outdoor', M.acikAlan, tur: AlanTuru.secim, secenekler: M.acikAlanSecenek), Alan('is_active', M.aktif, tur: AlanTuru.anahtar)],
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
        subtitle: '${s['address'] ?? ''}'.isEmpty ? null : Text('${s['address']}', maxLines: 1, overflow: TextOverflow.ellipsis),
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
            Alan('venue_id', api.bransMetni('venue_label', M.saha), tur: AlanTuru.secim, secenekler: sahalar),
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
          icon: const Icon(Icons.delete_outline_rounded),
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
    final gruplar = await secenekYukle(api, 'groups', butunBranslar: true);
    if (!context.mounted) return false;
    Json sonuc = {};
    var ad = '';
    final tamam = await formAc(
      context,
      baslik: M.uyeler,
      alanlar: [
        const Alan('full_name', M.adSoyad, zorunlu: true),
        Alan('phone', M.telefon, zorunlu: '${ilk?['username'] ?? ''}'.isEmpty),
        const Alan('role', M.rol, tur: AlanTuru.secim, secenekler: M.roller, zorunlu: true),
        Alan('group_ids', M.yetkiliGruplar, tur: AlanTuru.cokluSecim, secenekler: gruplar),
        if (ilk == null) const Alan('password', M.ilkSifre) else const Alan('is_active', M.aktif, tur: AlanTuru.anahtar),
      ],
      ilk: ilk ?? {'role': 'coach'},
      kaydet: (d) async {
        ad = '${d['full_name']}';
        sonuc = await api.istek('users', method: 'POST', govde: d);
      },
    );
    if (tamam && ilk == null && sonuc['login_code'] != null && context.mounted) {
      await kodGoster(context, api, ad, '${sonuc['login_code']}');
    } else if (tamam && ilk == null && sonuc['initial_password'] != null && context.mounted) {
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
        subtitle: Text([M.roller['${s['role']}'] ?? '${s['role']}', if ('${s['username'] ?? ''}'.isNotEmpty) '${s['username']}', if ('${s['phone']}'.isNotEmpty) '${s['phone']}', if (!jsonEvet(s['is_active'])) M.pasif].join(' · ')),
        leading: Avatar(api: api, id: 0, ad: '${s['full_name']}', boyut: 40),
        trailing: IconButton(
          icon: const Icon(Icons.key_rounded),
          tooltip: M.kodVer,
          onPressed: () async {
            if (!await onayIste(c, '${s['full_name']}: ${M.kodVer}? ${M.eskiSifreKapanir}')) return;
            try {
              final r = await api.istek('users/password', method: 'POST', govde: {'id': s['id']});
              if (!c.mounted) return;
              if (r['login_code'] != null) return await kodGoster(c, api, '${s['full_name']}', '${r['login_code']}');
              if (r['initial_password'] != null) await sifreGoster(c, M.geciciSifre, '${r['initial_password']}');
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

/// Sporcu ekleme ve düzenleme formu. Mevki ve forma alanları kulübün branş şablonundan gelir.
Future<bool> sporcuFormu(BuildContext context, Api api, Json? ilk) async {
  final gruplar = await secenekYukle(api, 'groups');
  if (!context.mounted) return false;
  if (gruplar.isEmpty) {
    bilgiGoster(context, M.grupYok);
    return false;
  }
  final mevkiler = api.mevkiler;
  Json sonuc = {};
  var veli = '';
  final tamam = await formAc(
    context,
    baslik: api.bransMetni('roster_label', M.sporcular),
    alanlar: [
      const Alan('full_name', M.adSoyad, zorunlu: true),
      const Alan('birth_date', M.dogumTarihi, tur: AlanTuru.tarih, zorunlu: true),
      Alan('group_id', M.grup, tur: AlanTuru.secim, secenekler: gruplar, zorunlu: true),
      if (jsonEvet(api.brans['jersey'])) const Alan('jersey_no', M.formaNo, tur: AlanTuru.sayi),
      if (mevkiler.isNotEmpty) Alan('position', api.bransMetni('position_label', 'Mevki'), tur: AlanTuru.secim, secenekler: {for (final m in mevkiler) m: m}),
      const Alan('guardian_name', M.veliAdi),
      const Alan('guardian_phone', M.veliTelefonu),
      const Alan('is_active', M.aktif, tur: AlanTuru.anahtar),
    ],
    ilk: ilk ?? {'is_active': true},
    kaydet: (d) async {
      veli = '${d['guardian_name'] ?? ''}'.trim();
      sonuc = await api.istek('athletes', method: 'POST', govde: {...d, 'codes': 1});
    },
  );
  if (tamam && sonuc.containsKey('athlete_code_missing')) {
    // Yeni eklenen çocuğun kodları hemen verilebilsin.
    if (ilk?['id'] == null && context.mounted) await Navigator.push(context, MaterialPageRoute<void>(builder: (_) => SporcuKodlariSayfasi(api: api, sporcuId: '${sonuc['id']}')));
    return tamam;
  }
  if (tamam && jsonEvet(sonuc['parent_quota_full']) && context.mounted) bilgiGoster(context, M.veliHakkiDolu);
  if (tamam && sonuc['parent_login_code'] != null && context.mounted) {
    await kodGoster(context, api, veli.isEmpty ? M.roller['parent']! : veli, '${sonuc['parent_login_code']}');
  } else if (tamam && sonuc['parent_initial_password'] != null && context.mounted) {
    await sifreGoster(context, M.veliHesabiAcildi, '${sonuc['parent_initial_password']}');
  }
  return tamam;
}
