<?php
declare(strict_types=1);
// Çocuğa ait üye kodları. Her çocuğun 1. veli, 2. veli ve sporcu kodu vardır. Kod kimin olduğunu söyler:
// ilk kullanan hesabını açar ve o çocuğa bağlanır, ikinci kullanım yalnız aynı hesabı e-posta doğrulamasıyla geri verir.

const MEMBER_KINDS = ['parent1' => '1. veli', 'parent2' => '2. veli', 'athlete' => 'Sporcu'];
const PARENT_COLS = ['parent1' => 'parent_user_id', 'parent2' => 'parent2_user_id', 'athlete' => 'user_id'];
const PIN_MINUTES = 15; const PIN_TRIES = 5; const IMPORT_MAX = 500;

function code_random(): string { $c = ''; for ($i = 0; $i < 8; $i++) $c .= CODE_ALPHABET[random_int(0, strlen(CODE_ALPHABET) - 1)]; return $c; }
function code_show(string $c): string { return substr($c, 0, 4) . '-' . substr($c, 4); }
/** Kısa süreli deneme sayacı. */
function tries(string $key, int $seconds): int { return (int)q('SELECT COUNT(*) FROM login_attempts WHERE login_key=? AND created_at>?', [substr($key, 0, 80), date('Y-m-d H:i:s', time() - $seconds)])->fetchColumn(); }
function add_try(string $key): void { q('INSERT INTO login_attempts(login_key,created_at) VALUES(?,?)', [substr($key, 0, 80), now()]); }
function code_ip(): string { return 'kod:' . (string)($_SERVER['REMOTE_ADDR'] ?? '-'); }

function member_code_new(int $clubId, int $athleteId, string $kind, ?int $userId): void {
    do { $c = code_random(); } while (q('SELECT 1 FROM member_codes WHERE code=?', [$c])->fetchColumn() || q('SELECT 1 FROM login_codes WHERE code_hash=?', [hash('sha256', $c)])->fetchColumn());
    q('INSERT INTO member_codes(club_id,athlete_id,kind,code,user_id,used_at,created_at) VALUES(?,?,?,?,?,?,?)', [$clubId, $athleteId, $kind, $c, $userId, $userId ? now() : null, now()]);
}
/** Branşta kalan sporcu kodu; sınırsızsa null. */
function athlete_codes_left(int $clubId, string $sport): ?int {
    $limit = license_sports($clubId)[$sport]['athlete'] ?? null;
    return $limit === null ? null : max(0, $limit - (license_usage($clubId)[$sport]['athlete'] ?? 0));
}
/**
 * Çocuğun eksik kodlarını üretir. Veli kodu her zaman üretilir, veli hakkı kod kullanılınca düşer.
 * Sporcu kodu lisans hakkından düşer; hak kalmadıysa üretilmez ve false döner.
 */
function issue_member_codes(array $u, array $a, bool $seat): bool {
    $have = q('SELECT kind FROM member_codes WHERE club_id=? AND athlete_id=?', [$u['club_id'], $a['id']])->fetchAll(PDO::FETCH_COLUMN);
    foreach (PARENT_COLS as $kind => $col) {
        if (in_array($kind, $have, true)) continue;
        $user = (int)($a[$col] ?? 0) ?: null;
        if ($kind === 'athlete' && !$user && !$seat) return false;
        member_code_new($u['club_id'], (int)$a['id'], $kind, $user);
    }
    return true;
}

// ---- Yönetici ----------------------------------------------------------------

/** Bakılan branştaki aktif çocukların kodları ve kalan haklar. Yalnız yönetici görür. */
function r_codes(array $u, array $qy): array {
    need_role($u, 'admin');
    $args = [$u['club_id']]; $sql = 'SELECT a.id,a.full_name,a.group_id,g.name group_name,a.guardian_name,a.guardian_phone FROM athletes a JOIN club_groups g ON g.club_id=a.club_id AND g.id=a.group_id WHERE a.club_id=? AND a.is_active=1 AND a.deleted_at IS NULL' . group_filter_sql($u, 'a.group_id', $args);
    if (!empty($qy['athlete_id'])) { $sql .= ' AND a.id=?'; $args[] = (int)$qy['athlete_id']; }
    $rows = q($sql . ' ORDER BY a.full_name', $args)->fetchAll(); $codes = [];
    foreach (q('SELECT m.athlete_id,m.kind,m.code,m.used_at,x.full_name user_name FROM member_codes m LEFT JOIN users x ON x.club_id=m.club_id AND x.id=m.user_id WHERE m.club_id=?' . (empty($qy['athlete_id']) ? '' : ' AND m.athlete_id=' . (int)$qy['athlete_id']), [$u['club_id']])->fetchAll() as $m)
        $codes[(int)$m['athlete_id']][$m['kind']] = ['kind' => $m['kind'], 'label' => MEMBER_KINDS[$m['kind']], 'code' => code_show($m['code']), 'used' => $m['user_name'] === null ? 0 : 1, 'user_name' => $m['user_name'], 'used_at' => $m['used_at']];
    foreach ($rows as &$r) { $r['codes'] = []; foreach (MEMBER_KINDS as $k => $_) if (isset($codes[(int)$r['id']][$k])) $r['codes'][] = $codes[(int)$r['id']][$k]; }
    unset($r);
    return ['rows' => $rows, 'missing' => count(array_filter($rows, fn($r) => count($r['codes']) < 3)), 'seats' => code_seats($u)];
}
function code_seats(array $u): array {
    $limits = license_sports($u['club_id'])[$u['sport']] ?? []; $n = license_usage($u['club_id'])[$u['sport']] ?? []; $out = [];
    foreach (['athlete', 'parent'] as $rol) { $l = $limits[$rol] ?? null; $out[$rol] = ['limit' => $l, 'used' => $n[$rol] ?? 0, 'left' => $l === null ? null : max(0, $l - ($n[$rol] ?? 0))]; }
    return $out;
}
/** Eskiden kayıtlı, kodu olmayan çocuklara kod üretir. */
function r_codes_fill(array $u): array {
    need_role($u, 'admin');
    return license_guard($u, function () use ($u) {
        $args = [$u['club_id']]; $left = athlete_codes_left($u['club_id'], $u['sport']); $n = 0; $out = 0;
        foreach (q("SELECT a.id,a.parent_user_id,a.parent2_user_id,a.user_id FROM athletes a WHERE a.club_id=? AND a.is_active=1 AND a.deleted_at IS NULL AND (SELECT COUNT(*) FROM member_codes m WHERE m.club_id=a.club_id AND m.athlete_id=a.id)<3" . group_filter_sql($u, 'a.group_id', $args) . ' ORDER BY a.id', $args)->fetchAll() as $a) {
            $ok = issue_member_codes($u, $a, $left === null || $left > 0);
            if (!$ok) $out++; else { $n++; if ($left !== null && !$a['user_id']) $left--; }
        }
        if ($n) audit($u, 'code.fill', 'club', $u['club_id'], ['count' => $n]);
        return ['created' => $n, 'without_seat' => $out];
    });
}
/** Yanlış kişiye verilen ya da kaybedilen kod: bağ kopar, yeni kod üretilir. Kişinin başka çocuğu yoksa hesabı da kapanır. */
function r_code_reset(array $u, array $b): array {
    need_role($u, 'admin'); $a = athlete_row($u, (int)($b['athlete_id'] ?? 0)); $kind = (string)($b['kind'] ?? '');
    if (!isset(MEMBER_KINDS[$kind])) fail('Kod türü geçersiz.');
    if ($a['deleted_at'] || !(int)$a['is_active']) fail('Pasif sporcunun kodu yenilenmez.');
    return license_guard($u, function () use ($u, $a, $kind) {
        $col = PARENT_COLS[$kind]; $c = $u['club_id']; $id = (int)$a['id']; $old = (int)$a[$col];
        $had = q('SELECT id FROM member_codes WHERE club_id=? AND athlete_id=? AND kind=?', [$c, $id, $kind])->fetchColumn();
        if (!$had && $kind === 'athlete' && !$old && athlete_codes_left($c, group_sport($u, (int)$a['group_id'])['key']) === 0) fail('Sporcu lisans kodu hakkınız doldu.', 409);
        if ($had) { q('DELETE FROM email_checks WHERE club_id=? AND code_id=?', [$c, $had]); q('DELETE FROM member_codes WHERE club_id=? AND id=?', [$c, $had]); }
        q("UPDATE athletes SET $col=NULL WHERE club_id=? AND id=?", [$c, $id]);
        if ($old) release_user($c, $old);
        member_code_new($c, $id, $kind, null);
        audit($u, 'code.reset', 'athlete', $id, ['kind' => $kind]);
        return r_codes($u, ['athlete_id' => $id])['rows'][0] ?? [];
    });
}
/** Hiçbir çocuğa bağlı kalmayan veli ya da sporcu hesabını kapatır; telefonu ve kullanıcı adı yeniden kullanılabilir. */
function release_user(int $clubId, int $userId): void {
    if (q('SELECT 1 FROM athletes WHERE club_id=? AND deleted_at IS NULL AND (parent_user_id=? OR parent2_user_id=? OR user_id=?)', [$clubId, $userId, $userId, $userId])->fetchColumn()) return;
    if (!q("UPDATE users SET is_active=0,username=NULL,email=NULL,email_verified_at=NULL,phone=? WHERE club_id=? AND id=? AND role IN ('parent','athlete')", ["x$userId", $clubId, $userId])->rowCount()) return;
    foreach (['auth_tokens', 'login_codes'] as $t) q("DELETE FROM $t WHERE club_id=? AND user_id=?", [$clubId, $userId]);
}

/**
 * Listeden toplu sporcu ekler. Hatalı satır varsa hiçbir şey yazılmaz ve satır satır hata döner.
 * Aynı ad ve doğum tarihiyle kayıtlı çocuk atlanır. create_groups içindeki adlar bakılan branşta yeni grup olarak açılır.
 */
function r_athletes_import(array $u, array $b): array {
    need_role($u, 'admin'); $rows = array_values(array_filter((array)($b['rows'] ?? []), 'is_array'));
    if (!$rows) fail('Listede sporcu yok.');
    if (count($rows) > IMPORT_MAX) fail('Bir seferde en fazla ' . IMPORT_MAX . ' sporcu yüklenebilir.');
    return license_guard($u, function () use ($u, $b, $rows) {
        $key = fn(string $s) => preg_replace('/[\s\-_.]+/u', '', mb_strtolower(strtr($s, ['I' => 'ı', 'İ' => 'i']))) ?? '';
        $groups = []; foreach (r_groups($u)['rows'] as $g) $groups[$key($g['name'])] = (int)$g['id'];
        foreach (array_unique(array_map('strval', array_filter((array)($b['create_groups'] ?? []), 'is_scalar'))) as $name)
            if (trim($name) !== '' && !isset($groups[$key($name)])) $groups[$key($name)] = (int)r_group_save($u, ['name' => $name])['id'];
        $have = []; foreach (q('SELECT full_name,birth_date FROM athletes WHERE club_id=? AND deleted_at IS NULL', [$u['club_id']])->fetchAll() as $a) $have[$key($a['full_name']) . $a['birth_date']] = true;
        $errors = []; $ready = []; $skipped = [];
        foreach ($rows as $i => $r) {
            try {
                if (empty($r['group_id'])) { $gid = $groups[$key((string)($r['group_name'] ?? ''))] ?? 0; if (!$gid) fail('Grup seçin.'); $r['group_id'] = $gid; }
                $f = athlete_fields($u, ['is_active' => 1] + $r); $k = $key($f['name']) . $f['birth'];
                if (isset($have[$k])) { $skipped[] = ['row' => $i, 'full_name' => $f['name']]; continue; }
                $have[$k] = true; $ready[] = $f;
            } catch (ApiError $e) { $errors[] = ['row' => $i, 'message' => $e->getMessage()]; }
        }
        // Yeni açılan gruplar da geri alınsın.
        if ($errors) throw new ImportErrors($errors);
        $left = []; $ids = []; $out = 0;
        foreach ($ready as $f) {
            $s = $f['sport']; if (!array_key_exists($s, $left)) $left[$s] = athlete_codes_left($u['club_id'], $s);
            $id = athlete_insert($u, $f, null); $ids[] = $id;
            $ok = issue_member_codes($u, ['id' => $id], $left[$s] === null || $left[$s] > 0);
            if (!$ok) $out++; elseif ($left[$s] !== null) $left[$s]--;
        }
        if ($ids) audit($u, 'athlete.import', 'club', $u['club_id'], ['count' => count($ids)]);
        return ['added' => count($ids), 'ids' => $ids, 'skipped' => $skipped, 'without_code' => $out, 'errors' => []];
    });
}
final class ImportErrors extends RuntimeException { public function __construct(public array $rows) { parent::__construct('import'); } }

// ---- Kodu alan kişi (oturumsuz) ------------------------------------------------

function username_norm(string $raw): string { return strtr(mb_strtolower(strtr(trim($raw), ['I' => 'i', 'İ' => 'i'])), ['ı' => 'i', 'ş' => 's', 'ğ' => 'g', 'ü' => 'u', 'ö' => 'o', 'ç' => 'c']); }
function username_field(array $b, int $selfId = 0): string {
    $n = username_norm((string)($b['username'] ?? ''));
    if (!preg_match('/^[a-z][a-z0-9._-]{2,29}$/', $n)) fail('Kullanıcı adı harfle başlamalı, 3-30 karakter olmalı; harf, rakam, nokta, tire ve alt çizgi kullanılabilir.');
    if (q('SELECT 1 FROM users WHERE username=? AND id<>?', [$n, $selfId])->fetchColumn()) fail('Bu kullanıcı adı alınmış. Başka bir ad deneyin.', 409);
    return $n;
}
function email_field(array $b): string {
    $e = mb_strtolower(trim((string)($b['email'] ?? '')));
    if (strlen($e) > 190 || !filter_var($e, FILTER_VALIDATE_EMAIL)) fail('Geçerli bir e-posta adresi yazın.');
    return $e;
}
function password_field(array $b): string { $p = (string)($b['password'] ?? ''); if (mb_strlen($p) < 8) fail('Şifre en az 8 karakter olmalı.'); return $p; }
/** "ayse@ornek.com" yerine "ay***@ornek.com". */
function email_hint(string $e): string { [$a, $d] = explode('@', $e, 2); return mb_substr($a, 0, mb_strlen($a) > 3 ? 2 : 1) . '***@' . $d; }
/** Kod doğrulansın diye çocuğun adı: "Ali Y." */
function child_hint(string $name): string { $p = preg_split('/\s+/u', trim($name)) ?: ['']; $son = count($p) > 1 ? ' ' . mb_substr((string)end($p), 0, 1) . '.' : ''; return $p[0] . $son; }

/** Kodun kaydı; yanlışsa deneme sayılır. */
function member_code_find(string $raw): array {
    if (tries(code_ip(), 900) >= 10) fail('Çok fazla hatalı deneme. 15 dakika sonra tekrar deneyin.', 429);
    $code = code_norm($raw);
    $m = strlen($code) !== 8 ? false : q('SELECT m.*,a.full_name child,a.is_active child_active,a.guardian_phone,a.guardian_name,a.parent_user_id,a.parent2_user_id,a.user_id athlete_user,g.name group_name,g.sport,c.code club_code,c.name club_name
        FROM member_codes m JOIN athletes a ON a.club_id=m.club_id AND a.id=m.athlete_id JOIN club_groups g ON g.club_id=a.club_id AND g.id=a.group_id JOIN clubs c ON c.id=m.club_id
        WHERE m.code=? AND a.deleted_at IS NULL AND c.is_active=1', [$code])->fetch();
    if (!$m) { add_try(code_ip()); fail('Kod hatalı ya da yenilenmiş. Kulübünüzden aldığınız kodu kontrol edin.', 401); }
    foreach (['id', 'club_id', 'athlete_id', 'user_id'] as $k) $m[$k] = (int)$m[$k];
    if ($e = license_error($m['club_id'])) fail($e, 402);
    if (!isset(license_sports($m['club_id'])[$m['sport']])) fail('Kod hatalı ya da yenilenmiş. Kulübünüzden aldığınız kodu kontrol edin.', 401);
    if (!(int)$m['child_active']) fail('Bu çocuğun kaydı pasif. Kulübünüzle görüşün.', 409);
    $m['role'] = $m['kind'] === 'athlete' ? 'athlete' : 'parent';
    $m['owner'] = $m['user_id'] ? (q('SELECT id,full_name,phone,username,email,email_verified_at,is_active FROM users WHERE club_id=? AND id=?', [$m['club_id'], $m['user_id']])->fetch() ?: null) : null;
    if ($m['owner'] && !(int)$m['owner']['is_active']) fail('Bu hesap kapatılmış. Kulübünüzle görüşün.', 409);
    // Telefonla açılmış eski hesap ilk kod girişinde kullanıcı adını alır, aynı hesap olarak kalır.
    $m['taken'] = $m['owner'] && $m['owner']['username'] !== null;
    return $m;
}
/** Kodun kime ait olduğunu söyler. Yöneticinin kişiye verdiği tek kullanımlık kodları da tanır. */
function r_code_check(array $b): array {
    $code = code_norm((string)($b['code'] ?? ''));
    if (strlen($code) === 8 && tries(code_ip(), 900) < 10 && q('SELECT 1 FROM login_codes WHERE code_hash=? AND expires_at>?', [hash('sha256', $code), now()])->fetchColumn()) return ['kind' => 'login'] + r_login_code(['code' => $code]);
    $m = member_code_find($code);
    return ['kind' => $m['role'], 'label' => MEMBER_KINDS[$m['kind']], 'child' => child_hint($m['child']), 'group_name' => $m['group_name'], 'club_name' => $m['club_name'], 'club_code' => $m['club_code'],
        'used' => $m['taken'] ? 1 : 0, 'email_hint' => $m['taken'] && $m['role'] === 'parent' && $m['owner']['email_verified_at'] ? email_hint($m['owner']['email']) : null];
}
/** Sporcunun yazdığı telefon, çocuğun bağlı velisinin ya da kulüpteki veli telefonunun aynısı olmalı. Eşleşen velinin kimliği (yoksa 0) döner. */
function check_parent_phone(array $m, array $b): int {
    $known = $m['guardian_phone'] !== '' ? [$m['guardian_phone'] => 0] : [];
    foreach (q('SELECT id,phone FROM users WHERE club_id=? AND is_active=1 AND id IN (?,?)', [$m['club_id'], (int)$m['parent_user_id'], (int)$m['parent2_user_id']])->fetchAll() as $p) $known[$p['phone']] = (int)$p['id'];
    if (!$known) fail('Veli telefonunuz kulüpte kayıtlı değil. Önce veliniz kendi koduyla kaydolsun ya da kulübünüz telefonunu yazsın.', 409);
    $key = 'veli:' . $m['id']; if (tries($key, 3600) >= 5) fail('Çok fazla hatalı deneme. Bir saat sonra tekrar deneyin.', 429);
    $phone = phone_norm((string)($b['parent_phone'] ?? ''));
    if (!array_key_exists($phone, $known)) { add_try($key); add_try(code_ip()); fail('Bu telefon, kodun ait olduğu çocuğun velisiyle eşleşmiyor. Kodu ve telefonu kontrol edin.', 403); }
    return $known[$phone];
}
/** Kulüpte telefon başkasında mı; kendi eski hesabı sayılmaz. */
function phone_free(array $m, string $phone, int $selfId): void {
    $x = q('SELECT id,role FROM users WHERE club_id=? AND phone=?', [$m['club_id'], $phone])->fetch(); if (!$x || (int)$x['id'] === $selfId) return;
    fail($x['role'] === 'parent' && $m['role'] === 'parent' ? 'Bu telefonla kulüpte zaten hesabınız var. O hesapla giriş yapıp Profil sayfasındaki "Çocuk ekle" ile bu kodu yazın.' : 'Bu telefon kulüpte başka bir hesapta kayıtlı. Başka bir telefon yazın.', 409);
}
/**
 * Kayıt ya da hesabı geri alma. Velide bilgiler denetlenir ve e-postaya altı haneli kod gider. Sporcuda önce veli telefonu
 * sorulur (yalnız parent_phone gelirse "doğrulandı" döner), sonra kullanıcı adı ve şifreyle hesap hemen açılır.
 */
function r_code_start(array $b): array {
    $m = member_code_find((string)($b['code'] ?? ''));
    if ($m['role'] === 'athlete') {
        $veli = check_parent_phone($m, $b);
        if ($m['taken']) {
            $to = $veli ? q('SELECT email FROM users WHERE club_id=? AND id=? AND email_verified_at IS NOT NULL', [$m['club_id'], $veli])->fetchColumn() : false;
            if (!$to) fail('Bu kodla daha önce hesap açılmış. Kulübünüzden sporcu kodunuzu yenilemesini isteyin.', 409);
            return ['used' => 1] + send_pin($m, 'recover', (string)$to, []);
        }
        if (!isset($b['username'])) return ['verified' => 1];
        $self = $m['user_id']; $phone = trim((string)($b['phone'] ?? '')) === '' ? null : phone_norm((string)$b['phone']);
        if ($phone) phone_free($m, $phone, $self);
        return claim_code($m, ['full_name' => $m['child'], 'phone' => $phone, 'username' => username_field($b, $self), 'password_hash' => password_hash(password_field($b), PASSWORD_DEFAULT)]);
    }
    if ($m['taken']) {
        if (!$m['owner']['email_verified_at']) fail('Bu hesabın doğrulanmış e-postası yok. Kulübünüzden kodunuzu yenilemesini isteyin.', 409);
        return ['used' => 1] + send_pin($m, 'recover', $m['owner']['email'], []);
    }
    $self = $m['user_id'];
    $d = ['full_name' => str_field($b, 'full_name', 150), 'phone' => phone_norm(str_field($b, 'phone', 25)), 'email' => email_field($b), 'username' => username_field($b, $self), 'password_hash' => password_hash(password_field($b), PASSWORD_DEFAULT)];
    phone_free($m, $d['phone'], $self);
    if (!$self && !license_has_seat(['club_id' => $m['club_id']], $m['sport'], 'parent')) fail('Kulübünüzün veli hakkı dolu. Kulüp yönetimine haber verin.', 409);
    return ['used' => 0] + send_pin($m, 'register', $d['email'], $d);
}
function send_pin(array $m, string $purpose, string $email, array $data): array {
    $key = 'posta:' . $m['id']; $ipKey = 'posta:' . code_ip();
    if (tries($key, 3600) >= 5 || tries($ipKey, 3600) >= 30) fail('Çok fazla doğrulama istendi. Bir saat sonra tekrar deneyin.', 429);
    add_try($key); add_try($ipKey);
    $pin = str_pad((string)random_int(0, 999999), 6, '0', STR_PAD_LEFT); $token = bin2hex(random_bytes(32));
    q('DELETE FROM email_checks WHERE expires_at<? OR (club_id=? AND code_id=?)', [now(), $m['club_id'], $m['id']]);
    $text = "Merhaba,\n\n{$m['club_name']} uygulamasındaki doğrulama kodunuz: $pin\n\nKod " . PIN_MINUTES . " dakika geçerlidir. " . ($purpose === 'recover' ? 'Hesabınıza yeniden girmek için istendi. ' : '') . "Bu isteği siz yapmadıysanız kodu kimseyle paylaşmayın ve kulübünüze haber verin.\n";
    if (!send_mail($email, "Doğrulama kodunuz: $pin", $text)) fail('Doğrulama e-postası gönderilemedi. Adresi kontrol edin; sorun sürerse kulübünüze haber verin.', 503);
    q('INSERT INTO email_checks(token_hash,club_id,code_id,purpose,pin_hash,data_json,expires_at,created_at) VALUES(?,?,?,?,?,?,?,?)',
      [hash('sha256', $token), $m['club_id'], $m['id'], $purpose, password_hash($pin, PASSWORD_DEFAULT), json_encode($data, JSON_UNESCAPED_UNICODE), date('Y-m-d H:i:s', time() + PIN_MINUTES * 60), now()]);
    return ['token' => $token, 'email_hint' => $purpose === 'register' ? $email : email_hint($email)];
}
/** E-postadaki kodu doğrular; kayıtta hesabı açar, geri almada yeni şifreyi yazar ve oturum verir. */
function r_code_confirm(array $b): array {
    $hash = hash('sha256', (string)($b['token'] ?? ''));
    $k = q('SELECT e.*,m.code FROM email_checks e JOIN member_codes m ON m.club_id=e.club_id AND m.id=e.code_id WHERE e.token_hash=? AND e.expires_at>?', [$hash, now()])->fetch();
    if (!$k) fail('Doğrulamanın süresi doldu. Baştan başlayın.', 410);
    $new = $k['purpose'] === 'recover' ? password_hash(password_field($b), PASSWORD_DEFAULT) : null;
    // Deneme önce sayılır; aynı anda gelen istekler sınırı aşamaz.
    if (!q('UPDATE email_checks SET tries=tries+1 WHERE token_hash=? AND tries<?', [$hash, PIN_TRIES])->rowCount()) fail('Çok fazla hatalı deneme. Baştan başlayın.', 429);
    if (!password_verify(preg_replace('/\D+/', '', (string)($b['pin'] ?? '')) ?? '', $k['pin_hash'])) fail('Doğrulama kodu hatalı.', 400);
    $m = member_code_find($k['code']);
    if ($new === null) {
        if ($m['taken']) fail('Bu kodla başka bir hesap açılmış. Kulübünüze haber verin.', 409);
        $r = claim_code($m, json_decode($k['data_json'], true) + ['verified' => true]);
        q('DELETE FROM email_checks WHERE token_hash=?', [$hash]); return $r;
    }
    if (!$m['taken']) fail('Kod yenilenmiş. Baştan başlayın.', 409);
    return tx(function () use ($m, $new, $hash) {
        q('DELETE FROM email_checks WHERE token_hash=?', [$hash]);
        q('UPDATE users SET password_hash=? WHERE club_id=? AND id=?', [$new, $m['club_id'], $m['user_id']]);
        q('DELETE FROM auth_tokens WHERE club_id=? AND user_id=?', [$m['club_id'], $m['user_id']]);
        audit(['club_id' => $m['club_id'], 'id' => $m['user_id']], 'code.recover', 'athlete', $m['athlete_id'], ['kind' => $m['kind']]);
        return open_session(['id' => $m['user_id'], 'club_id' => $m['club_id']]) + ['username' => $m['owner']['username']];
    });
}
/** Hesabı açar (ya da telefonla açılmış eski hesabı kullanıcı adına geçirir), çocuğa bağlar ve oturum verir. */
function claim_code(array $m, array $d): array {
    $club = ['club_id' => $m['club_id'], 'id' => 0];
    try {
        return license_guard($club, function () use ($m, $d) {
            $c = $m['club_id']; $id = $m['user_id']; username_field($d, $id); if ($d['phone']) phone_free($m, $d['phone'], $id);
            $mail = !empty($d['verified']) ? [$d['email'], now()] : [null, null];
            if ($id) {
                q('UPDATE users SET full_name=?,phone=COALESCE(?,phone),username=?,password_hash=?,email=?,email_verified_at=? WHERE club_id=? AND id=?', [$d['full_name'], $d['phone'], $d['username'], $d['password_hash'], ...$mail, $c, $id]);
                foreach (['auth_tokens', 'login_codes'] as $t) q("DELETE FROM $t WHERE club_id=? AND user_id=?", [$c, $id]);
                q('UPDATE member_codes SET used_at=? WHERE club_id=? AND id=?', [now(), $c, $m['id']]);
            } else {
                q('INSERT INTO users(club_id,role,full_name,phone,username,password_hash,email,email_verified_at,created_at) VALUES(?,?,?,?,?,?,?,?,?)', [$c, $m['role'], $d['full_name'], $d['phone'] ?? 'x' . bin2hex(random_bytes(6)), $d['username'], $d['password_hash'], ...$mail, now()]);
                $id = (int)App::$pdo->lastInsertId();
                link_code($m, $id, $d['full_name'], $d['phone']);
            }
            code_audit($m, $id, $d['full_name']);
            return open_session(['id' => $id, 'club_id' => $c]) + ['username' => $d['username']];
        });
    } catch (PDOException $e) {
        // Aynı anda alınan kullanıcı adı ya da telefon.
        if (str_starts_with((string)$e->getCode(), '23')) fail('Bu kullanıcı adı ya da telefon az önce alındı. Baştan deneyin.', 409);
        throw $e;
    }
}
/** Kodu ve çocuğu hesaba bağlar. Kodu aynı anda iki kişi kullanırsa yalnız ilki geçer. */
function link_code(array $m, int $userId, string $name, ?string $phone): void {
    $col = PARENT_COLS[$m['kind']];
    if (!q('UPDATE member_codes SET user_id=?,used_at=? WHERE club_id=? AND id=? AND user_id IS NULL', [$userId, now(), $m['club_id'], $m['id']])->rowCount()
        || !q("UPDATE athletes SET $col=? WHERE club_id=? AND id=? AND $col IS NULL", [$userId, $m['club_id'], $m['athlete_id']])->rowCount()) fail('Bu kod az önce kullanıldı. Kulübünüze haber verin.', 409);
    // Kulüpte veli bilgisi yoksa kaydolan velininki yazılır; kulübün yazdığı değişmez.
    if ($m['role'] === 'parent' && $m['guardian_phone'] === '' && $phone) q("UPDATE athletes SET guardian_phone=?,guardian_name=CASE WHEN guardian_name='' THEN ? ELSE guardian_name END WHERE club_id=? AND id=?", [$phone, $name, $m['club_id'], $m['athlete_id']]);
}
/** Yanlış eşleşme hemen görülsün diye yöneticilere haber verilir. */
function code_audit(array $m, int $userId, string $name): void {
    $me = ['club_id' => $m['club_id'], 'id' => $userId];
    audit($me, 'code.use', 'athlete', $m['athlete_id'], ['kind' => $m['kind']]);
    if ($m['role'] === 'parent') notify($me, club_admins($me), 'member', $m['child'] . ' velisine bağlandı', "$name · " . MEMBER_KINDS[$m['kind']] . ' · ' . $m['group_name'], $m['athlete_id']);
}
/** Girişli veli kardeşin kodunu kendi hesabına ekler. confirm gelmezse yalnız çocuğun kim olduğunu söyler. */
function r_family_add(array $u, array $b): array {
    need_role($u, 'parent'); $wrong = 'Kod hatalı ya da yenilenmiş. Kulübünüzden aldığınız kodu kontrol edin.';
    // 401 uygulamada oturumun bittiği anlamına gelir; yanlış kod oturumu kapatmasın.
    try { $m = member_code_find((string)($b['code'] ?? '')); } catch (ApiError $e) { fail($e->getMessage(), $e->status === 401 ? 422 : $e->status); }
    if ($m['club_id'] !== $u['club_id']) { add_try(code_ip()); fail($wrong, 422); }
    if ($m['role'] !== 'parent') fail('Bu bir sporcu kodu. Çocuğunuzun veli kodunu yazın.', 409);
    if (in_array($u['id'], [(int)$m['parent_user_id'], (int)$m['parent2_user_id']], true)) fail('Bu çocuk zaten hesabınızda.', 409);
    if ($m['user_id']) fail('Bu kod başka bir veli tarafından kullanılmış. Kulübünüze haber verin.', 409);
    $who = ['child' => child_hint($m['child']), 'group_name' => $m['group_name'], 'label' => MEMBER_KINDS[$m['kind']]];
    if (empty($b['confirm'])) return $who + ['added' => 0];
    return license_guard($u, function () use ($u, $m, $who) { link_code($m, $u['id'], $u['full_name'], $u['phone']); code_audit($m, $u['id'], $u['full_name']); return $who + ['added' => 1]; });
}
