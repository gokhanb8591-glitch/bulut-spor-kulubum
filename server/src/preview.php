<?php
declare(strict_types=1);
// Yöneticinin uygulamayı kendi kulübündeki bir velinin ya da hocanın gözüyle görmesi. Oturum kısa sürer ve hiçbir şeyi değiştiremez.

const PREVIEW_HOURS = 2;

/** Önizlenebilecek üyeler: çocuğu olan veliler ve hocalar. */
function r_preview_people(array $u): array {
    need_role($u, 'admin');
    $kids = [];
    foreach (q('SELECT parent_user_id,full_name FROM athletes WHERE club_id=? AND deleted_at IS NULL AND is_active=1 AND parent_user_id IS NOT NULL ORDER BY full_name', [$u['club_id']])->fetchAll() as $a) $kids[(int)$a['parent_user_id']][] = $a['full_name'];
    $groups = [];
    foreach (q('SELECT cg.user_id,g.name FROM coach_groups cg JOIN club_groups g ON g.club_id=cg.club_id AND g.id=cg.group_id WHERE cg.club_id=? ORDER BY g.name', [$u['club_id']])->fetchAll() as $g) $groups[(int)$g['user_id']][] = $g['name'];
    $rows = [];
    foreach (q("SELECT id,role,full_name FROM users WHERE club_id=? AND is_active=1 AND role IN ('parent','coach') ORDER BY full_name", [$u['club_id']])->fetchAll() as $p) {
        $detail = $p['role'] === 'parent' ? ($kids[(int)$p['id']] ?? []) : ($groups[(int)$p['id']] ?? []);
        if ($p['role'] === 'parent' && !$detail) continue;
        $rows[] = $p + ['detail' => implode(', ', $detail)];
    }
    return ['rows' => $rows];
}

function r_preview_start(array $u, array $b): array {
    need_role($u, 'admin');
    $p = club_row($u, 'users', (int)($b['user_id'] ?? 0));
    if (!in_array($p['role'], ['parent', 'coach'], true) || !$p['is_active']) fail('Yalnız aktif veli ve hocaların ekranı açılabilir.');
    $token = bin2hex(random_bytes(32));
    q('DELETE FROM auth_tokens WHERE club_id=? AND viewed_by=?', [$u['club_id'], $u['id']]);
    q('INSERT INTO auth_tokens(token_hash,club_id,user_id,expires_at,created_at,viewed_by) VALUES(?,?,?,?,?,?)',
      [hash('sha256', $token), $u['club_id'], $p['id'], date('Y-m-d H:i:s', time() + PREVIEW_HOURS * 3600), now(), $u['id']]);
    audit($u, 'preview.start', 'user', $p['id']);
    return ['auth' => ['token_type' => 'Bearer', 'access_token' => $token]];
}
