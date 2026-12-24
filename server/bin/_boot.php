<?php
declare(strict_types=1);
if (PHP_SAPI !== 'cli') exit(1);
require_once __DIR__ . '/../src/routes.php';
require_once __DIR__ . '/../src/migrate.php';
$config = require __DIR__ . '/../config.php';
App::boot(new PDO($config['db_dsn'], $config['db_user'] ?? null, $config['db_pass'] ?? null), $config);
