<?php
// Kullanım: php bin/migrate.php
require __DIR__ . '/_boot.php';
$applied = migrate(App::$pdo);
echo $applied ? "Uygulandı: " . implode(', ', $applied) . "\n" : "Veritabanı güncel.\n";
