# Lisans bağlantısı: WebFabrik paneli ↔ Bulut Spor Kulübüm sunucusu

Kulübün hangi branşlara yetkisi olduğunu, her branşta en çok kaç veli, sporcu ve hocanın giriş yapabileceğini ve lisansın bitiş gününü WebFabrik paneli belirler. Fiyatı panel hesaplar; bu uygulama fiyat bilmez ve göstermez. Telefon panele bağlanmaz, yalnız kulüp sunucusu bağlanır.

## İstek (sunucudan panele)

`POST https://webfabrik.com.tr/api/v1/apps/bulut-spor-kulubum/clubs/sync`

Başlıklar: `Content-Type: application/json`, `X-WF-Key: <sunucu anahtarı>` (panel üretir, en az 32 karakter; panel yalnız özetini saklar).

```json
{
  "club": { "code": "ornek", "name": "Örnek Gençlik Spor Kulübü" },
  "catalog": [ { "key": "football", "label": "Futbol" }, { "key": "tennis", "label": "Tenis" } ],
  "usage": [
    { "sport": "football", "parent": 87, "athlete": 41, "coach": 12, "members": 96 },
    { "sport": "tennis", "parent": 11, "athlete": 0, "coach": 1, "members": 14 }
  ]
}
```

- `catalog`: uygulamanın tanıdığı bütün branşlar. Panel branş listesini buradan doldurur, elle yazmaz.
- `usage[].parent`, `coach`: o branşta giriş hakkı kullanan aktif veli ve hoca hesabı sayısı. `athlete`: sporcu kodu üretilmiş (ya da hesabı olan) aktif çocuk sayısı; kod kullanılmasa da sayılır. Kulüpten ayrılan ya da pasife düşen çocuğun hakkı geri döner. Sınırla karşılaştırılan ve ücretlendirilen sayılar bunlardır. İki branşta yeri olan kişi iki branşta da sayılır. Yönetici sayılmaz.
- `usage[].members`: kayıtlı aktif sporcu sayısı. Hesap açılmasa da sayılır, yalnız bilgi içindir.
- Kişi adı, telefon ya da başka kişisel veri gönderilmez.

## Yanıt (200)

```json
{
  "ok": true,
  "known": true,
  "active": true,
  "until": 1830290399000,
  "sports": [
    { "key": "football", "limits": { "parent": 100, "athlete": 50, "coach": 20 } },
    { "key": "tennis", "limits": { "parent": 40, "athlete": 0, "coach": null } }
  ]
}
```

- `known`: panelde bu kulüp koduna lisans tanımlı mı. Kulüp ilk kez görülüyorsa panel onu "lisans bekliyor" olarak kaydeder ve `{"ok":true,"known":false}` döner. Bu durumda sunucu elindeki yetkiyi değiştirmez.
- `active`: `false` ise kulüp uygulamayı kullanamaz. Kayıtlar silinmez.
- `until`: bitiş anı, milisaniye. `null` ise süresiz. Geçmişse kulüp kapanır, uzatılınca kendiliğinden açılır.
- `sports`: yetkili branşların tamamı. Listede olmayan branşa kulüpte kimse ulaşamaz; o branşın kayıtları silinmez, yetki geri verilince aynen görünür.
- `limits`: o branşta en çok kaç veli, sporcu ve hoca hesabı açılabileceği. Üç alan da yazılmalıdır. `null` sınırsız, `0` hiç demektir. Eksik ya da bozuk yanıtta sunucu elindeki yetkiyi değiştirmez. Sınır düşürülürse var olan hesaplar çalışır, yenisi açılamaz.

Hatalar panelin var olan biçimindedir: `{"ok":false,"hata":{"kod":"...","mesaj":"..."}}`. Yanlış anahtar 401, hız sınırı 429.

## Ne zaman

Kulüpte uygulama kullanıldıkça en çok 15 dakikada bir; yönetici Branş sayfasını aşağı çekip yenilerse hemen (dakikada en çok bir). Panele ulaşılamazsa son bilinen yetki geçerli kalır ve 5 dakika sonra yeniden denenir.

## Panelde ücret

Branş başına ücret + o branşta satın alınan giriş hakları, branşlar toplanır:
`toplam = Σ (branş ücreti + veli hakkı × veli ücreti + sporcu hakkı × sporcu ücreti + hoca hakkı × hoca ücreti)`.
Ücreti kulüp öder. Rol ücretleri panelde ayrı ayrı ya da tek kişi ücreti olarak tutulabilir.

## Giriş kodları

Kodları panel üretmez. Kulüp yöneticisi uygulamada çocuğu eklediğinde (elle, Excel ya da PDF ile) üç kod çıkar: 1. veli, 2. veli, sporcu. Sporcu kodu, sporcu hakkı kadar çocuğa üretilir. Veli hakkı, veli koduyla kaydolunca düşer; iki çocuğu olan veli o branşta bir hak kullanır. Her çocuğun iki velisi de kaydolabilsin diye veli hakkı genellikle sporcu hakkının iki katı verilir. Panel yalnız sayıları (ör. 100 veli, 50 sporcu, 20 hoca) belirler.

## Panel bağlanana kadar

Yetki `kur.php` sayfasındaki "Kulüp lisansı" bölümünden elle verilir. Bağlantı `kur.php` ya da `config.php` içindeki `license_key` ile açılır; açıkken panelin yanıtı elle verilen yetkinin yerine geçer.
