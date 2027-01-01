# Bulut Spor Kulübüm

Spor kulüpleri için yoklama, maç programı, haber, aidat ve kasa uygulaması. Birden fazla kulüp aynı sunucuyu kullanır; her kulübün verisi birbirinden ayrıdır.

- `app/` Flutter uygulaması (Android). Metinler `app/lib/metinler.dart`, paket adı ve görünen ad `app/kimlik.env` dosyasındadır.
- `server/` PHP ve MySQL sunucusu. Şema `server/schema/`, testler `server/tests/run.php`.
- `.github/workflows/apk.yml` her gönderimde sunucu testlerini çalıştırır ve APK derler.

## Durum

Yazılanlar: kulüp kurulumu, 18 branş şablonu (terimler, mevkiler, saha çizimi, renk; `server/src/sports.php`), yüklenen logodan çıkarılan uygulama renkleri ve orijinal renge dönüş (`server/src/theme.php`, `app/lib/gorunum.dart`), üyeler ve roller, sporcu kaydı ve kişisel verilerin silinmesi, takvim, velinin ana sayfasında çocuğun bütün bilgileri (sıradaki idman ve maç, yoklama, aidat), velinin idmana katılım yanıtı ve mazereti, yoklama, yoklama istatistikleri ve çizelgesi, maç programı (kadro, sonuç, sporcu skorları), haberler, aidat (tahsilat, birkaç ayı birlikte alma, IBAN gösterme, sınırı aşacakları görme, muafiyet, kardeş indirimi, hatırlatma), kasa ve uygulama içi bildirimler.

Henüz yok: makbuz, telefona anlık bildirim, idman sonrası anket.

## Sunucuyu deneme (yerel)

```
cd server
cp config.sample.php config.php      # db_dsn satırını 'sqlite:' . __DIR__ . '/deneme.sqlite' yapın
php bin/migrate.php
php bin/ornek-veri.php               # uydurma isimlerle örnek kulüp
php -S 0.0.0.0:8080 -t public
php tests/run.php                    # yalıtım ve akış testleri (MySQL için BSK_TEST_DSN, BSK_TEST_USER, BSK_TEST_PASS)
```

Yeni kulüp açmak: `php bin/kulup-ekle.php <kod> "<Kulüp Adı>" "<Yönetici Adı>" <telefon>`

## Kulübe özel uygulama

`app/kulupler/ornek` klasörünü kulübün adıyla kopyalayın, `kimlik.env` dosyasını doldurun ve kare `logo.png` koyun. GitHub'da Actions > APK > "Run workflow" bölümünde klasör adını yazınca kulübün kendi adı, logosu ve rengiyle ayrı bir APK `kulup-<klasör>` sürüm sayfasına konur. Ortak uygulama değişmez.
