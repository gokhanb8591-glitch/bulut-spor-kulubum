<?php
declare(strict_types=1);
// Aidat borcu nedeniyle pasife düşme ve yeniden aktif etme.
// Pasif, yalnız athletes.is_active işaretidir: grup, veli ve sporcu hesabı bağı, yoklama, yanıt ve aidat kayıtları yerinde kalır.

const PASSIVE_LOCK_DAYS = 30;

/** Geçerli gün sınırı; pasife düşme kapalıysa 0. Ayarını yeni sayfadan hiç değiştirmemiş kulüpte eski sınır yalnız öneri olarak kalır. */
function passive_days(int $clubId): int {
    $c = q('SELECT passive_after_days,passive_auto,passive_changed_at FROM clubs WHERE id=?', [$clubId])->fetch();
    return (int)$c['passive_auto'] || $c['passive_changed_at'] === null ? (int)$c['passive_after_days'] : 0;
}
/** Sporcuyu aktif ya da pasif yapar; başka hiçbir bağa dokunmaz. */
function athlete_set_active(int $clubId, int $id, bool $active, string $reason = 'manual'): void {
    if ($active) q('UPDATE athletes SET is_active=1,passive_since=NULL,passive_reason=NULL,passive_grace=? WHERE club_id=? AND id=? AND is_active=0 AND deleted_at IS NULL', [date('Y-m-d'), $clubId, $id]);
    else q('UPDATE athletes SET is_active=0,passive_since=?,passive_reason=? WHERE club_id=? AND id=? AND is_active=1', [date('Y-m-d'), $reason, $clubId, $id]);
}
/** Sınırı geçen sporcuları pasife alır ve yöneticiye haber verir. */
function passive_run(int $clubId): int {
    // Bütün yetkili branşlara bakan, kimseye bağlı olmayan işlem.
    $sys = ['club_id' => $clubId, 'id' => null, 'role' => 'admin', 'sport' => null]; $names = [];
    foreach (dues_over_limit($sys, true) as $r) {
        athlete_set_active($clubId, (int)$r['id'], false, 'debt'); $names[] = $r['full_name'];
        audit($sys, 'athlete.passive_debt', 'athlete', (int)$r['id'], ['auto' => 1]);
    }
    if ($names) notify($sys, club_admins($sys), 'passive', count($names) . ' sporcu pasife düştü', 'Aidat borcu: ' . implode(', ', $names));
    return count($names);
}
/** Günde bir kez, o gün uygulamaya giren ilk kişiyle çalışır; ayrı bir zamanlanmış görev gerekmez. */
function passive_tick(int $clubId): void {
    $today = date('Y-m-d');
    if (!q('UPDATE clubs SET passive_checked_on=? WHERE id=? AND passive_auto=1 AND (passive_checked_on IS NULL OR passive_checked_on<>?)', [$today, $clubId, $today])->rowCount()) return;
    tx(fn() => passive_run($clubId));
}
/** Ayarın yeniden değiştirilebileceği gün; şimdi değiştirilebiliyorsa null. */
function passive_locked_until(?string $changedAt): ?string {
    if ($changedAt === null) return null;
    $d = date('Y-m-d', strtotime(substr($changedAt, 0, 10) . ' +' . PASSIVE_LOCK_DAYS . ' days'));
    return $d > date('Y-m-d') ? $d : null;
}
/** Ayar, pasif sporcular ve sınıra yaklaşanlar; yetkili bütün branşlar birlikte. */
function r_passive(array $u): array {
    need_role($u, 'admin');
    $c = q('SELECT passive_auto,passive_after_days,passive_changed_at FROM clubs WHERE id=?', [$u['club_id']])->fetch();
    $args = [$u['club_id'], $u['club_id']]; $view = group_filter_sql($u, 'a.group_id', $args, true);
    $rows = q('SELECT a.id,a.full_name,a.photo_path,a.jersey_no,a.guardian_name,a.guardian_phone,COALESCE(a.parent_user_id,a.parent2_user_id) parent_user_id,a.passive_since,a.passive_reason,g.name group_name,g.sport,COALESCE(d.months,0) months,COALESCE(d.debt,0) debt
               FROM athletes a JOIN club_groups g ON g.club_id=a.club_id AND g.id=a.group_id
               LEFT JOIN (SELECT x.athlete_id,COUNT(*) months,SUM(x.k) debt FROM (SELECT c.athlete_id,c.amount_kurus-' . PAID_SQL . ' k FROM dues_charges c WHERE c.club_id=?) x WHERE x.k>0 GROUP BY x.athlete_id) d ON d.athlete_id=a.id
               WHERE a.club_id=? AND a.is_active=0 AND a.deleted_at IS NULL' . $view . ' ORDER BY a.passive_since IS NULL,a.passive_since DESC,a.full_name', $args)->fetchAll();
    foreach ($rows as &$r) {
        $r['photo_v'] = photo_version($r['photo_path']); $r['debt'] = lira($r['debt']); $r['months'] = (int)$r['months'];
        $r['has_parent'] = $r['parent_user_id'] ? 1 : 0; $r['sport_label'] = SPORTS[$r['sport']]['label'] ?? ''; unset($r['photo_path'], $r['parent_user_id']);
    }
    $lock = passive_locked_until($c['passive_changed_at']);
    // Seçilen gün sayısına göre kaç kişinin düşeceğini uygulama bu tarihlerden sayar.
    return ['auto' => (int)$c['passive_auto'], 'days' => (int)$c['passive_after_days'], 'locked_until' => $lock, 'lock_days' => PASSIVE_LOCK_DAYS, 'rows' => $rows,
        'overdue' => array_map(fn($r) => array_intersect_key($r, array_flip(['id', 'full_name', 'group_name', 'photo_v', 'debt', 'months', 'no_passive', 'overdue_days'])), overdue_athletes($u, true)), 'today' => date('Y-m-d')];
}
function r_passive_settings(array $u, array $b): array {
    need_role($u, 'admin');
    $auto = empty($b['auto']) ? 0 : 1; $c = q('SELECT passive_auto,passive_after_days,passive_changed_at FROM clubs WHERE id=?', [$u['club_id']])->fetch();
    $raw = trim((string)($b['days'] ?? $c['passive_after_days']));
    if (!ctype_digit($raw) || (int)$raw > 365 || ($auto && (int)$raw < 1)) fail('Gün sayısı 1 ile 365 arasında olmalı.');
    $days = (int)$raw;
    if ($auto === (int)$c['passive_auto'] && $days === (int)$c['passive_after_days']) return ['passivated' => 0] + r_passive($u);
    $n = tx(function () use ($u, $auto, $days) {
        $limit = date('Y-m-d 23:59:59', strtotime('-' . PASSIVE_LOCK_DAYS . ' days'));
        // Koşul güncellemenin içinde; iki yönetici aynı anda kaydederse yalnız biri geçer.
        if (!q('UPDATE clubs SET passive_auto=?,passive_after_days=?,passive_changed_at=?,passive_checked_on=? WHERE id=? AND (passive_changed_at IS NULL OR passive_changed_at<=?)', [$auto, $days, now(), date('Y-m-d'), $u['club_id'], $limit])->rowCount())
            fail('Bu ayar ayda bir kez değiştirilebilir. Yeniden değiştirebileceğiniz gün: ' . tr_date((string)passive_locked_until(q('SELECT passive_changed_at FROM clubs WHERE id=?', [$u['club_id']])->fetchColumn())) . '.', 409);
        audit($u, 'club.passive', 'club', $u['club_id'], ['auto' => $auto, 'days' => $days]);
        return $auto ? passive_run($u['club_id']) : 0;
    });
    return ['passivated' => $n] + r_passive($u);
}
/** Seçilen ayların aidatını alır ve sporcuyu aynı işlemde aktif eder. Biri olmazsa hiçbiri yazılmaz. */
function r_passive_activate(array $u, array $b): array {
    need_role($u, 'admin'); $a = athlete_row($u, (int)($b['athlete_id'] ?? 0)); $id = (int)$a['id'];
    if ($a['deleted_at']) fail(Msg::NOT_FOUND, 404);
    if ((int)$a['is_active']) fail('Bu sporcu zaten aktif.', 409);
    $ids = array_values(array_unique(array_map('intval', (array)($b['charge_ids'] ?? []))));
    return license_guard($u, function () use ($u, $b, $id, $ids) {
        $open = array_map('intval', q('SELECT c.id FROM dues_charges c WHERE c.club_id=? AND c.athlete_id=? AND c.amount_kurus>' . PAID_SQL, [$u['club_id'], $id])->fetchAll(PDO::FETCH_COLUMN));
        if ($open && !$ids) fail('Aktif etmek için en az bir ayın aidatını alın.');
        if (array_diff($ids, $open)) fail('Seçilen aylardan biri ödenmiş ya da bu sporcuya ait değil.', 409);
        $paid = $ids ? r_dues_pay_many($u, ['charge_ids' => $ids] + $b) : ['count' => 0, 'amount' => 0.0];
        athlete_set_active($u['club_id'], $id, true);
        audit($u, 'athlete.activate', 'athlete', $id, ['paid_months' => $paid['count']]);
        return $paid + ['id' => $id];
    });
}
