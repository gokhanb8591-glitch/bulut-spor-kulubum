<?php
// Bu dosyayı config.php adıyla kopyalayın ve kendi sunucunuzun bilgilerini yazın.
// config.php depoya eklenmez (.gitignore).
return [
    'db_dsn'   => 'mysql:host=localhost;dbname=VERITABANI_ADI;charset=utf8mb4',
    'db_user'  => 'KULLANICI',
    'db_pass'  => 'SIFRE',
    'timezone' => 'Europe/Istanbul',
    'token_days' => 30,
    // Kurulum sayfası (kur.php) yalnız burada en az 16 karakterlik bir anahtar yazılıyken çalışır.
    // Kurulum bitince bu satırı yeniden boş bırakın: 'setup_key' => '',
    'setup_key' => '',
    // Doğrulama e-postalarını gönderen adres. Boşsa hostun kendi gönderimi kullanılır. kur.php sayfasından da yazılır.
    // 'mail' => ['from' => 'bilgi@ALANADINIZ', 'host' => 'mail.ALANADINIZ', 'port' => 465, 'user' => 'bilgi@ALANADINIZ', 'pass' => 'SIFRE'],
    'mail' => [],
    // WebFabrik lisans panelinin bu sunucuya verdiği anahtar. Boşsa yetkiler kur.php sayfasından verilir (LISANS-API.md).
    'license_key' => '',
];
