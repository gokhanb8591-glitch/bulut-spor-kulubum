<?php
declare(strict_types=1);
// Uygulama içi bildirimler. Her alıcı için ayrı satır yazılır; işlemi yapan kişiye bildirim gitmez.

function notify(array $u, array $userIds, string $kind, string $title, string $body = '', ?int $refId = null): void {
    foreach (array_unique(array_map('intval', $userIds)) as $id) {
        if (!$id || $id === $u['id']) continue;
        q('INSERT INTO notifications(club_id,user_id,kind,title,body,ref_id,created_at) VALUES(?,?,?,?,?,?,?)',
          [$u['club_id'], $id, $kind, mb_substr($title, 0, 150), mb_substr($body, 0, 300), $refId, now()]);
    }
}
function club_admins(array $u): array { return q("SELECT id FROM users WHERE club_id=? AND role='admin' AND is_active=1", [$u['club_id']])->fetchAll(PDO::FETCH_COLUMN); }
function group_coaches(array $u, int $group): array {
    return q('SELECT c.user_id FROM coach_groups c JOIN users x ON x.club_id=c.club_id AND x.id=c.user_id WHERE c.club_id=? AND c.group_id=? AND x.is_active=1', [$u['club_id'], $group])->fetchAll(PDO::FETCH_COLUMN);
}
/** Grubun velileri ve kendi hesabı olan sporcuları. */
function group_parents(array $u, int $group): array {
    $rows = q('SELECT parent_user_id,parent2_user_id,user_id FROM athletes WHERE club_id=? AND group_id=? AND is_active=1', [$u['club_id'], $group])->fetchAll();
    return array_values(array_unique(array_filter([...array_column($rows, 'parent_user_id'), ...array_column($rows, 'parent2_user_id'), ...array_column($rows, 'user_id')])));
}
/** Grubun velileri, hocaları ve yöneticiler. */
function group_audience(array $u, int $group): array { return array_merge(group_parents($u, $group), group_coaches($u, $group), club_admins($u)); }
function club_audience(array $u): array { return q('SELECT id FROM users WHERE club_id=? AND is_active=1', [$u['club_id']])->fetchAll(PDO::FETCH_COLUMN); }

const TR_MONTHS = ['Ocak', 'Şubat', 'Mart', 'Nisan', 'Mayıs', 'Haziran', 'Temmuz', 'Ağustos', 'Eylül', 'Ekim', 'Kasım', 'Aralık'];
function tr_date(string $d): string { [$y, $m, $g] = explode('-', $d); return (int)$g . ' ' . TR_MONTHS[(int)$m - 1]; }
function tr_period(string $p): string { [$y, $m] = explode('-', $p); return TR_MONTHS[(int)$m - 1] . ' ' . $y; }

function unread_count(array $u): int { return (int)q('SELECT COUNT(*) FROM notifications WHERE club_id=? AND user_id=? AND read_at IS NULL', [$u['club_id'], $u['id']])->fetchColumn(); }
function r_notifications(array $u): array {
    q('DELETE FROM notifications WHERE club_id=? AND user_id=? AND created_at<?', [$u['club_id'], $u['id'], date('Y-m-d H:i:s', strtotime('-90 days'))]);
    return ['rows' => q('SELECT id,kind,title,body,ref_id,created_at,CASE WHEN read_at IS NULL THEN 0 ELSE 1 END is_read FROM notifications
                         WHERE club_id=? AND user_id=? ORDER BY created_at DESC,id DESC LIMIT 100', [$u['club_id'], $u['id']])->fetchAll(), 'unread' => unread_count($u)];
}
/** {id} verilirse tek bildirimi, verilmezse hepsini okundu yapar. */
function r_notifications_read(array $u, array $b): array {
    $args = [now(), $u['club_id'], $u['id']]; $sql = 'UPDATE notifications SET read_at=? WHERE club_id=? AND user_id=? AND read_at IS NULL';
    if (!empty($b['id'])) { $sql .= ' AND id=?'; $args[] = (int)$b['id']; }
    q($sql, $args);
    return ['unread' => unread_count($u)];
}
