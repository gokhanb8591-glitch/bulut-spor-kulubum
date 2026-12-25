<?php
declare(strict_types=1);
/** schema/ klasöründeki dosyaları sırayla uygular; uygulanmış olanı atlar. */
function migrate(PDO $pdo): array {
    $driver = $pdo->getAttribute(PDO::ATTR_DRIVER_NAME);
    $map = $driver === 'sqlite'
        ? ['{PK}' => 'INTEGER PRIMARY KEY AUTOINCREMENT', '{REF}' => 'INTEGER', '{ENGINE}' => '']
        : ['{PK}' => 'BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY', '{REF}' => 'BIGINT UNSIGNED', '{ENGINE}' => 'ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci'];
    $done = [];
    try { $done = $pdo->query('SELECT name FROM schema_migrations')->fetchAll(PDO::FETCH_COLUMN); } catch (Throwable) {}
    $applied = [];
    foreach (glob(__DIR__ . '/../schema/*.sql') as $file) {
        $name = basename($file);
        if (in_array($name, $done, true)) continue;
        $sql = preg_replace('/^\s*--.*$/m', '', strtr(file_get_contents($file), $map));
        foreach (array_filter(array_map('trim', explode(';', $sql))) as $stmt) {
            try { $pdo->exec($stmt); }
            catch (PDOException $e) {
                // Yarım kalmış bir kurulum yeniden çalıştırıldığında var olan dizin hata sayılmaz.
                if (!(str_starts_with($stmt, 'CREATE INDEX') && preg_match('/Duplicate|already exists/i', $e->getMessage()))) throw $e;
            }
        }
        $pdo->prepare('INSERT INTO schema_migrations(name,applied_at) VALUES(?,?)')->execute([$name, date('Y-m-d H:i:s')]);
        $applied[] = $name;
    }
    return $applied;
}
