# Lisans bağlantısı: WebFabrik paneli ↔ Bulut Spor Kulübüm sunucusu

Kulübün hangi branşlara yetkisi olduğunu, her branşta en çok kaç sporcu olabileceğini ve lisansın bitiş gününü WebFabrik paneli belirler. Fiyatı panel hesaplar; bu uygulama fiyat bilmez ve göstermez. Telefon panele bağlanmaz, yalnız kulüp sunucusu bağlanır.

## İstek (sunucudan panele)

`POST https://webfabrik.com.tr/api/v1/apps/bulut-spor-kulubum/clubs/sync`

Başlıklar: `Content-Type: application/json`, `X-WF-Key: <sunucu anahtarı>` (panel üretir, en az 32 karakter; panel yalnız özetini saklar).

```json
{
  "club": { "code": "ornek", "name": "Örnek Gençlik Spor Kulübü" },
  "catalog": [ { "key": "football", "label": "Futbol" }, { "key": "tennis", "label": "Tenis" } ],
  "usage": [
    { "sport": "football", "users": 42, "athletes": 42, "coaches": 3, "parents": 37 },
    { "sport": "tennis", "users": 12, "athletes": 12, "coaches": 1, "parents": 11 }
  ]
}
```

- `catalog`: uygulamanın tanıdığı bütün branşlar. Panel branş listesini buradan doldurur, elle yazmaz.
- `usage[].users`: sınırla karşılaştırılan ve ücretlendirilen sayı. Şu an o branşın gruplarındaki aktif sporcu sayısıdır. `coaches` ve `parents` yalnız bilgi içindir; aynı kişi iki branşta birden sayılabilir.
- Kişi adı, telefon ya da başka kişisel veri gönderilmez.

## Yanıt (200)

```json
{
  "ok": true,
  "known": true,
  "active": true,
  "until": 1830290399000,
  "sports": [
    { "key": "football", "userLimit": 50 },
    { "key": "tennis", "userLimit": null }
  ]
}
```

- `known`: panelde bu kulüp koduna lisans tanımlı mı. Kulüp ilk kez görülüyorsa panel onu "lisans bekliyor" olarak kaydeder ve `{"ok":true,"known":false}` döner. Bu durumda sunucu elindeki yetkiyi değiştirmez.
- `active`: `false` ise kulüp uygulamayı kullanamaz. Kayıtlar silinmez.
- `until`: bitiş anı, milisaniye. `null` ise süresiz. Geçmişse kulüp kapanır, uzatılınca kendiliğinden açılır.
- `sports`: yetkili branşların tamamı. Listede olmayan branşa kulüpte kimse ulaşamaz; o branşın kayıtları silinmez, yetki geri verilince aynen görünür.
- `userLimit`: o branşta en çok aktif sporcu. `null` ise sınırsız. Sınır düşürülürse var olan sporcular kalır, yenisi eklenemez.

Hatalar panelin var olan biçimindedir: `{"ok":false,"hata":{"kod":"...","mesaj":"..."}}`. Yanlış anahtar 401, hız sınırı 429.

## Ne zaman

Kulüpte uygulama kullanıldıkça en çok 15 dakikada bir; yönetici Branş sayfasını aşağı çekip yenilerse hemen (dakikada en çok bir). Panele ulaşılamazsa son bilinen yetki geçerli kalır ve 5 dakika sonra yeniden denenir.

## Panelde ücret

Branş başına ücret + o branştaki kullanıcı ücreti, branşlar toplanır:
`toplam = Σ (branş ücreti + kullanıcı sayısı × kullanıcı ücreti)`.
Kullanıcı sayısı için satın alınan sınır (`userLimit`) ya da gerçekleşen `users` kullanılabilir; bu panelin kararıdır.

## Panel bağlanana kadar

Yetki `kur.php` sayfasındaki "Kulüp lisansı" bölümünden elle verilir. Bağlantı `kur.php` ya da `config.php` içindeki `license_key` ile açılır; açıkken panelin yanıtı elle verilen yetkinin yerine geçer.
