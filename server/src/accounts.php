<?php
declare(strict_types=1);
// Kişiye özel giriş kodu. Yönetici kodu verir; kişi uygulamaya yalnız kodu yazar, kendi şifresini belirler ve girer.
// Kod bir kez kullanılır, 30 gün geçerlidir; veritabanında yalnız özeti durur.

const CODE_ALPHABET = '23456789ABCDEFGHJKLMNPQRSTUVWXYZ'; const CODE_DAYS = 30;

function code_norm(string $raw): string { return preg_replace('/[^A-Z0-9]/', '', strtoupper($raw)) ?? ''; }
/** Yeni kod üretir; kişinin önceki kodu geçersiz olur. "K7QM-4TXP" biçiminde döner. */
function issue_login_code(array $u, int $userId): string {
    club_row($u, 'users', $userId);
    $code = ''; for ($i = 0; $i < 8; $i++) $code .= CODE_ALPHABET[random_int(0, strlen(CODE_ALPHABET) - 1)];
    q('DELETE FROM login_codes WHERE club_id=? AND user_id=?', [$u['club_id'], $userId]);
    q('INSERT INTO login_codes(code_hash,club_id,user_id,expires_at,created_at) VALUES(?,?,?,?,?)', [hash('sha256', $code), $u['club_id'], $userId, date('Y-m-d H:i:s', time() + CODE_DAYS * 86400), now()]);
    return substr($code, 0, 4) . '-' . substr($code, 4);
}
/** Kod girişi. Şifre gönderilmezse kodun kime ait olduğunu söyler; gönderilirse hesabı açar ve oturum verir. */
function r_login_code(array $b): array {
    $ip = 'kod:' . (string)($_SERVER['REMOTE_ADDR'] ?? '-'); $since = date('Y-m-d H:i:s', time() - 900);
    if ((int)q('SELECT COUNT(*) FROM login_attempts WHERE login_key=? AND created_at>?', [$ip, $since])->fetchColumn() >= 10) fail('Çok fazla hatalı deneme. 15 dakika sonra tekrar deneyin.', 429);
    $code = code_norm((string)($b['code'] ?? ''));
    $u = strlen($code) !== 8 ? false : q('SELECT u.id,u.club_id,u.role,u.full_name,u.phone,u.username,c.code club_code,c.name club_name FROM login_codes k JOIN users u ON u.id=k.user_id AND u.club_id=k.club_id JOIN clubs c ON c.id=k.club_id
        WHERE k.code_hash=? AND k.expires_at>? AND u.is_active=1 AND c.is_active=1', [hash('sha256', $code), now()])->fetch();
    if (!$u && strlen($code) === 8 && q('SELECT 1 FROM member_codes WHERE code=?', [$code])->fetchColumn()) fail('Bu kod için uygulamanın yeni sürümünü kurun.', 409);
    if (!$u) { q('INSERT INTO login_attempts(login_key,created_at) VALUES(?,?)', [$ip, now()]); fail('Giriş kodu hatalı ya da kullanılmış. Kulübünüzden yeni kod isteyin.', 401); }
    $who = ['full_name' => $u['full_name'], 'role' => $u['role'], 'club_code' => $u['club_code'], 'club_name' => $u['club_name'], 'phone' => str_starts_with($u['phone'], 'x') ? '' : $u['phone'], 'username' => $u['username']];
    $password = (string)($b['password'] ?? ''); if ($password === '') return $who;
    if (mb_strlen($password) < 8) fail('Şifre en az 8 karakter olmalı.');
    tx(function () use ($u, $password, $code) {
        // Kod iki kez kullanılamaz.
        if (!q('DELETE FROM login_codes WHERE code_hash=?', [hash('sha256', $code)])->rowCount()) fail('Giriş kodu kullanılmış.', 401);
        q('UPDATE users SET password_hash=? WHERE club_id=? AND id=?', [password_hash($password, PASSWORD_DEFAULT), $u['club_id'], $u['id']]);
        q('DELETE FROM auth_tokens WHERE club_id=? AND user_id=?', [$u['club_id'], $u['id']]);
        q('DELETE FROM login_attempts WHERE login_key=?', [$u['club_code'] . ':' . $u['phone']]);
    });
    return $who + open_session($u);
}

/** Sporcunun kendi hesabı. Hesabı varsa yeni kod verir; yoksa telefonuyla açar. Aidat ve borç bilgisi sporcuya gösterilmez. */
function r_athlete_account(array $u, array $b): array {
    need_role($u, 'admin'); $a = athlete_row($u, (int)($b['id'] ?? 0));
    if ($a['deleted_at'] || !(int)$a['is_active']) fail('Pasif sporcuya giriş kodu verilmez.');
    return license_guard($u, function () use ($u, $a, $b) {
        $id = (int)$a['user_id'];
        if ($id && !(int)club_row($u, 'users', $id)['is_active']) q('UPDATE users SET is_active=1 WHERE club_id=? AND id=?', [$u['club_id'], $id]);
        if (!$id) {
            $phone = phone_norm(str_field($b, 'phone', 25));
            $id = create_user($u['club_id'], 'athlete', $a['full_name'], $phone, temp_password());
            q('UPDATE athletes SET user_id=? WHERE club_id=? AND id=?', [$id, $u['club_id'], $a['id']]);
            q("UPDATE member_codes SET user_id=? WHERE club_id=? AND athlete_id=? AND kind='athlete' AND user_id IS NULL", [$id, $u['club_id'], $a['id']]);
        }
        audit($u, 'athlete.account', 'athlete', (int)$a['id']);
        return ['user_id' => $id, 'login_code' => issue_login_code($u, $id)];
    });
}
