<?php
// Uydurma isimlerle gösterim kulübü yükler. Kullanım: php bin/ornek-veri.php
require __DIR__ . '/_boot.php';
require __DIR__ . '/../src/demo.php';
try { $r = seed_demo(); } catch (ApiError $e) { fwrite(STDERR, $e->getMessage() . "\n"); exit(1); }
echo "Örnek kulüp yüklendi.\nKulüp kodu: {$r['club_code']}\nŞifre (hepsi): {$r['password']}\nYönetici: {$r['admin']}\nHoca: {$r['coach']}\nVeli: {$r['parent']}\n";
