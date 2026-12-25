<?php
// Yeni kulüp açar. Kullanım:
//   php bin/kulup-ekle.php <kulup-kodu> "<Kulüp Adı>" "<Yönetici Adı>" <yönetici-telefonu>
require __DIR__ . '/_boot.php';
[$_, $code, $name, $admin, $phone] = $argv + [null, null, null, null, null];
if (!$phone) { fwrite(STDERR, "Kullanım: php bin/kulup-ekle.php <kod> \"<Kulüp Adı>\" \"<Yönetici Adı>\" <telefon>\n"); exit(1); }
$password = temp_password();
try { $r = create_club($code, $name, $admin, $phone, $password, $argv[5] ?? 'individual'); }
catch (ApiError $e) { fwrite(STDERR, $e->getMessage() . "\n"); exit(1); }
echo "Kulüp açıldı.\nKulüp kodu: $code\nYönetici telefonu: " . phone_norm($phone) . "\nGeçici şifre: $password\n(Şifreyi yöneticiye iletin; ilk girişte değiştirsin.)\n";
