<?php
declare(strict_types=1);
require_once __DIR__ . '/sports.php';
require_once __DIR__ . '/license.php';
require_once __DIR__ . '/accounts.php';

final class ApiError extends RuntimeException {
    public function __construct(string $message, public int $status = 400) { parent::__construct($message); }
}

final class App {
    public static PDO $pdo;
    public static array $config = [];
    public static function boot(PDO $pdo, array $config): void {
        self::$pdo = $pdo; self::$config = $config;
        date_default_timezone_set($config['timezone'] ?? 'Europe/Istanbul');
        $pdo->setAttribute(PDO::ATTR_ERRMODE, PDO::ERRMODE_EXCEPTION);
        $pdo->setAttribute(PDO::ATTR_DEFAULT_FETCH_MODE, PDO::FETCH_ASSOC);
        if ($pdo->getAttribute(PDO::ATTR_DRIVER_NAME) === 'sqlite') $pdo->exec('PRAGMA foreign_keys = ON');
    }
}

function q(string $sql, array $args = []): PDOStatement { $s = App::$pdo->prepare($sql); $s->execute($args); return $s; }
function now(): string { return date('Y-m-d H:i:s'); }
function fail(string $message, int $status = 400): never { throw new ApiError($message, $status); }

function str_field(array $d, string $key, int $max, bool $required = true): string {
    $v = trim((string)($d[$key] ?? ''));
    if ($required && $v === '') fail(Msg::REQUIRED[$key] ?? 'Eksik alan: ' . $key);
    if (mb_strlen($v) > $max) fail('Alan çok uzun: ' . $key);
    return $v;
}
function date_field(array $d, string $key): string {
    $v = trim((string)($d[$key] ?? ''));
    $dt = DateTimeImmutable::createFromFormat('!Y-m-d', $v);
    if (!$dt || $dt->format('Y-m-d') !== $v) fail('Geçerli bir tarih girin.');
    return $v;
}
function time_field(array $d, string $key): string {
    $v = trim((string)($d[$key] ?? ''));
    if (!preg_match('/^([01]\d|2[0-3]):[0-5]\d$/', $v)) fail('Geçerli bir saat girin (SS:DD).');
    return $v;
}
function phone_norm(string $raw): string {
    $p = preg_replace('/\D+/', '', $raw) ?? '';
    if (str_starts_with($p, '90') && strlen($p) === 12) $p = substr($p, 2);
    if (str_starts_with($p, '0') && strlen($p) === 11) $p = substr($p, 1);
    if (strlen($p) < 7 || strlen($p) > 15) fail('Geçerli bir telefon numarası girin.');
    return $p;
}
function audit(array $u, string $action, string $entity, ?int $id, array $detail = []): void {
    q('INSERT INTO audit_log(club_id,user_id,action,entity,entity_id,detail_json,created_at) VALUES(?,?,?,?,?,?,?)',
      [$u['club_id'], $u['id'], $action, $entity, $id, json_encode($detail, JSON_UNESCAPED_UNICODE), now()]);
}
/** İç içe çağrılırsa dıştaki işleme katılır; hata olursa hepsi geri alınır. */
function tx(callable $fn): mixed {
    if (App::$pdo->inTransaction()) return $fn();
    App::$pdo->beginTransaction();
    try { $r = $fn(); App::$pdo->commit(); return $r; }
    catch (Throwable $e) { if (App::$pdo->inTransaction()) App::$pdo->rollBack(); throw $e; }
}

/** Sunucu mesajları. Uygulama arayüz metinleri app/lib/metinler.dart dosyasındadır. */
final class Msg {
    const REQUIRED = [
        'name' => 'Ad zorunlu.', 'full_name' => 'Ad soyad zorunlu.', 'phone' => 'Telefon zorunlu.',
        'password' => 'Şifre zorunlu.', 'club_code' => 'Kulüp kodu zorunlu.', 'reason' => 'Gerekçe zorunlu.',
    ];
    const NOT_FOUND = 'Kayıt bulunamadı.';
    const FORBIDDEN = 'Bu işlem için yetkiniz yok.';
}

// ---- Oturum ve yetki -------------------------------------------------------

/** Telefonunu yazmadan kaydolan sporcuda ve kapatılan hesapta telefon yerine "x..." durur; hiçbir yerde gösterilmez. */
const PHONE_SQL = "CASE WHEN phone LIKE 'x%' THEN '' ELSE phone END";
function auth_user(?string $token): array {
    if (!$token || !preg_match('/^[a-f0-9]{64}$/', $token)) fail('Oturum açmanız gerekiyor.', 401);
    $u = q('SELECT u.id,u.club_id,u.role,u.full_name,' . PHONE_SQL . ' phone,u.username,u.email,t.viewed_by,t.sport FROM auth_tokens t
            JOIN users u ON u.id=t.user_id AND u.club_id=t.club_id
            JOIN clubs c ON c.id=u.club_id
            WHERE t.token_hash=? AND t.expires_at>? AND u.is_active=1 AND c.is_active=1
              AND (t.viewed_by IS NULL OR EXISTS (SELECT 1 FROM users y WHERE y.id=t.viewed_by AND y.club_id=t.club_id AND y.role=? AND y.is_active=1))',
           [hash('sha256', $token), now(), 'admin'])->fetch();
    if (!$u) fail('Oturum süresi doldu. Yeniden giriş yapın.', 401);
    $u['id'] = (int)$u['id']; $u['club_id'] = (int)$u['club_id'];
    $u['preview'] = $u['viewed_by'] !== null; unset($u['viewed_by']);
    $u['sport'] = active_sport($u, $u['sport']);
    return $u;
}
function need_role(array $u, string ...$roles): void { if (!in_array($u['role'], $roles, true)) fail(Msg::FORBIDDEN, 403); }

/**
 * Kullanıcının ulaşabildiği gruplar: yönetici için lisanstaki branşların bütün grupları, hoca için bunlardan kendi grupları, diğerleri için boş.
 * $sport verilirse yalnız o branşın grupları döner.
 */
function allowed_groups(array $u, ?string $sport = null): array {
    $list = user_sports($u); if ($sport !== null) $list = array_values(array_intersect($list, [$sport]));
    if (!$list || !in_array($u['role'], ['admin', 'coach'], true)) return [];
    $sql = 'SELECT g.id FROM club_groups g WHERE g.club_id=? AND g.sport IN (' . implode(',', array_fill(0, count($list), '?')) . ')'; $args = [$u['club_id'], ...$list];
    if ($u['role'] === 'coach') { $sql .= ' AND EXISTS (SELECT 1 FROM coach_groups c WHERE c.club_id=g.club_id AND c.group_id=g.id AND c.user_id=?)'; $args[] = $u['id']; }
    return array_map('intval', q($sql, $args)->fetchAll(PDO::FETCH_COLUMN));
}
function need_group(array $u, int $groupId): void { if (!in_array($groupId, allowed_groups($u), true)) fail('Bu grup için yetkiniz yok.', 403); }
/** Kulübe ait tek satır; başka kulübün kimliği verilirse "bulunamadı" döner. */
function club_row(array $u, string $table, int $id): array {
    static $tables = ['users', 'club_groups', 'venues', 'schedules', 'athletes', 'trainings', 'attendance_corrections', 'club_matches', 'news', 'dues_payments', 'dues_exemptions', 'cash_entries', 'trial_requests', 'home_tasks', 'task_videos', 'carpools', 'exams', 'club_answers'];
    if (!in_array($table, $tables, true)) throw new LogicException('tablo');
    $r = q("SELECT * FROM $table WHERE club_id=? AND id=?", [$u['club_id'], $id])->fetch();
    if (!$r) fail(Msg::NOT_FOUND, 404);
    return $r;
}
/** Listeler bakılan branşla sınırlıdır; $all ise ulaşılabilen bütün branşlar. */
function group_filter_sql(array $u, string $column, array &$args, bool $all = false): string {
    $g = allowed_groups($u, $all ? null : $u['sport']);
    if (!$g) return ' AND 1=0';
    $args = array_merge($args, $g);
    return " AND $column IN (" . implode(',', array_fill(0, count($g), '?')) . ')';
}
function create_user(int $clubId, string $role, string $name, string $phone, string $password): int {
    if (mb_strlen($password) < 8) fail('Şifre en az 8 karakter olmalı.');
    if (q('SELECT 1 FROM users WHERE club_id=? AND phone=?', [$clubId, $phone])->fetchColumn()) fail('Bu telefonla kayıtlı bir üye var.', 409);
    q('INSERT INTO users(club_id,role,full_name,phone,password_hash,created_at) VALUES(?,?,?,?,?,?)',
      [$clubId, $role, $name, $phone, password_hash($password, PASSWORD_DEFAULT), now()]);
    return (int)App::$pdo->lastInsertId();
}
function create_club(string $code, string $name, string $adminName, string $adminPhone, string $adminPassword, string $sport = 'individual'): array {
    if (!isset(SPORTS[$sport])) fail('Branş seçin.');
    $code = strtolower(trim($code));
    if (!preg_match('/^[a-z0-9-]{3,40}$/', $code)) fail('Kulüp kodu 3-40 karakter; küçük harf, rakam ve tire olabilir.');
    if (q('SELECT 1 FROM clubs WHERE code=?', [$code])->fetchColumn()) fail('Bu kulüp kodu kullanılıyor.', 409);
    return tx(function () use ($code, $name, $adminName, $adminPhone, $adminPassword, $sport) {
        q('INSERT INTO clubs(code,name,sport,created_at) VALUES(?,?,?,?)', [$code, $name, $sport, now()]);
        $clubId = (int)App::$pdo->lastInsertId();
        q('INSERT INTO club_sports(club_id,sport) VALUES(?,?)', [$clubId, $sport]);
        $userId = create_user($clubId, 'admin', $adminName, phone_norm($adminPhone), $adminPassword);
        return ['club_id' => $clubId, 'admin_user_id' => $userId];
    });
}
function temp_password(): string { return substr(strtr(base64_encode(random_bytes(9)), '+/', 'xy'), 0, 10); }

// ---- Fotoğraf ----------------------------------------------------------------

function upload_dir(): string { return rtrim((string)(App::$config['upload_dir'] ?? (dirname(__DIR__) . '/uploads')), '/'); }
/** base64 görseli doğrular, küçültür, EXIF bilgisini atar ve kulübün klasörüne JPEG olarak yazar. Göreli yolu döner. */
function store_photo(int $clubId, string $base64, int $maxSide = 640): string {
    $raw = base64_decode(preg_replace('/^data:image\/\w+;base64,/', '', $base64) ?? '', true);
    if ($raw === false || strlen($raw) < 100) fail('Fotoğraf okunamadı.');
    if (strlen($raw) > 4 * 1024 * 1024) fail('Fotoğraf en fazla 4 MB olabilir.');
    $info = @getimagesizefromstring($raw);
    if (!$info || !in_array($info[2], [IMAGETYPE_JPEG, IMAGETYPE_PNG, IMAGETYPE_WEBP], true)) fail('Yalnız JPEG, PNG ya da WebP fotoğraf yüklenebilir.');
    if ($info[0] > 6000 || $info[1] > 6000) fail('Fotoğraf çok büyük.');
    if (function_exists('imagecreatefromstring')) {
        $src = @imagecreatefromstring($raw);
        if (!$src) fail('Fotoğraf okunamadı.');
        $w = imagesx($src); $h = imagesy($src); $k = min(1, $maxSide / max($w, $h));
        $nw = max(1, (int)round($w * $k)); $nh = max(1, (int)round($h * $k));
        $dst = imagecreatetruecolor($nw, $nh);
        imagefill($dst, 0, 0, imagecolorallocate($dst, 255, 255, 255));
        imagecopyresampled($dst, $src, 0, 0, 0, 0, $nw, $nh, $w, $h);
        ob_start(); imagejpeg($dst, null, 84); $raw = (string)ob_get_clean();
    } elseif ($info[2] !== IMAGETYPE_JPEG || strlen($raw) > 1024 * 1024) {
        fail('Sunucuda görsel işleme (GD) kapalı; en fazla 1 MB JPEG yükleyin.');
    }
    $dir = upload_dir() . '/' . $clubId;
    if (!is_dir($dir) && !@mkdir($dir, 0750, true)) fail('Fotoğraf klasörü oluşturulamadı.', 500);
    $rel = $clubId . '/' . bin2hex(random_bytes(16)) . '.jpg';
    if (@file_put_contents(upload_dir() . '/' . $rel, $raw, LOCK_EX) === false) fail('Fotoğraf kaydedilemedi.', 500);
    return $rel;
}
/** Fotoğraf değişince değişen kısa işaret; uygulama önbelleği bununla yenilenir. */
function photo_version(?string $rel): ?string { return $rel ? substr(md5($rel), 0, 8) : null; }
function photo_response(array $u, string $rel): array {
    if ($rel === '' || !str_starts_with($rel, $u['club_id'] . '/') || !is_file(upload_dir() . '/' . $rel)) fail(Msg::NOT_FOUND, 404);
    return ['__file' => upload_dir() . '/' . $rel, '__type' => 'image/jpeg'];
}
function delete_photo(?string $rel): void {
    if ($rel && preg_match('#^\d+/[a-f0-9]{32}\.jpg$#', $rel)) @unlink(upload_dir() . '/' . $rel);
}
