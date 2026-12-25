# Bulut Spor Kulübüm

Spor kulüpleri için yoklama, maç programı, haber ve aidat uygulaması. Birden fazla kulüp aynı sunucuyu kullanır; her kulübün verisi birbirinden ayrıdır.

- `app/` Flutter uygulaması (Android). Metinler `app/lib/metinler.dart`, paket adı ve görünen ad `app/kimlik.env` dosyasındadır.
- `server/` PHP ve MySQL sunucusu. Şema `server/schema/`, testler `server/tests/run.php`.
- `.github/workflows/apk.yml` her gönderimde sunucu testlerini çalıştırır ve APK derler.

## Durum

Kulüp kurulumu, üyeler ve roller, sporcu kaydı, yoklama, maç programı (maç kadrosu ve sonuçlarla) ve haberler yazıldı. Aidat ve kasa sırada.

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
