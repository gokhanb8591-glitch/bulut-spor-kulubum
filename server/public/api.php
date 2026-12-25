<?php
// İstek biçimi: /api.php?r=trainings  ·  Yanıt: {"success":true,"data":{...}} ya da {"success":false,"message":"..."}
declare(strict_types=1);
// Sunucu klasörü başka yerdeyse (ör. public_html dışında) yanındaki sunucu-yolu.php dosyası yolunu verir.
$kok = is_file(__DIR__ . '/sunucu-yolu.php') ? require __DIR__ . '/sunucu-yolu.php' : dirname(__DIR__);
require_once $kok . '/src/routes.php';
require_once $kok . '/src/migrate.php';
header('Content-Type: application/json; charset=utf-8');
header('Cache-Control: no-store');
header('X-Content-Type-Options: nosniff');
try {
    $configFile = $kok . '/config.php';
    if (!is_file($configFile)) throw new ApiError('Sunucu ayarı eksik (config.php).', 500);
    $config = require $configFile;
    App::boot(new PDO($config['db_dsn'], $config['db_user'] ?? null, $config['db_pass'] ?? null), $config);
    migrate_if_needed(App::$pdo, $kok);
    $method = $_SERVER['REQUEST_METHOD'] ?? 'GET';
    $route = trim((string)($_GET['r'] ?? ''), '/');
    $query = $_GET; unset($query['r']);
    $body = [];
    if ($method === 'POST') { $body = json_decode(file_get_contents('php://input') ?: '[]', true); if (!is_array($body)) throw new ApiError('Geçersiz istek gövdesi.'); }
    $h = $_SERVER['HTTP_AUTHORIZATION'] ?? $_SERVER['REDIRECT_HTTP_AUTHORIZATION'] ?? $_SERVER['HTTP_X_AUTH_TOKEN'] ?? '';
    $token = preg_match('/^(?:Bearer\s+)?([a-f0-9]{64})$/i', trim($h), $m) ? strtolower($m[1]) : null;
    $data = handle($method, $route, $query, $body, $token);
    if (isset($data['__file'])) {
        header('Content-Type: ' . $data['__type']);
        header('Content-Length: ' . filesize($data['__file']));
        header('Cache-Control: private, max-age=86400');
        readfile($data['__file']);
        exit;
    }
    echo json_encode(['success' => true, 'data' => $data], JSON_UNESCAPED_UNICODE);
} catch (ApiError $e) {
    http_response_code($e->status);
    echo json_encode(['success' => false, 'message' => $e->getMessage()], JSON_UNESCAPED_UNICODE);
} catch (Throwable $e) {
    error_log('[bulut-spor] ' . $e->getMessage());
    http_response_code(500);
    echo json_encode(['success' => false, 'message' => 'Sunucu hatası. Daha sonra tekrar deneyin.'], JSON_UNESCAPED_UNICODE);
}
