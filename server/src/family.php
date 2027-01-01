<?php
declare(strict_types=1);
// Velinin çocuğunu takip etmesi: sıradaki idmanlar, katılım yanıtı ve ana sayfadaki çocuk özeti.

const REPLY_DAYS = 60;

/** Yanıt, idman başlayana kadar verilebilir ve değiştirilebilir. */
function reply_open(array $t): bool { return $t['status'] === 'scheduled' && $t['training_date'] . ' ' . $t['start_time'] > date('Y-m-d H:i'); }

/** Sporcunun grubunun bitmemiş idmanları; saha adresi ve verilmiş yanıtla birlikte. */
function child_trainings(array $u, array $a, int $limit): array {
    if (!(int)$a['is_active']) return [];
    $rows = q("SELECT t.id,t.training_date,t.start_time,t.duration_minutes,t.status,v.name venue_name,v.address venue_address,r.reply,r.reason
               FROM trainings t LEFT JOIN venues v ON v.club_id=t.club_id AND v.id=t.venue_id
               LEFT JOIN training_replies r ON r.club_id=t.club_id AND r.training_id=t.id AND r.athlete_id=?
               WHERE t.club_id=? AND t.group_id=? AND t.training_date BETWEEN ? AND ? AND t.status IN ('scheduled','cancelled') ORDER BY t.training_date,t.start_time,t.id LIMIT " . ($limit + 20),
              [$a['id'], $u['club_id'], $a['group_id'], date('Y-m-d'), date('Y-m-d', strtotime('+' . REPLY_DAYS . ' days'))])->fetchAll();
    $out = [];
    foreach ($rows as $t) {
        if (strtotime($t['training_date'] . ' ' . $t['start_time']) + (int)$t['duration_minutes'] * 60 < time()) continue;
        $t['can_reply'] = reply_open($t) ? 1 : 0; $out[] = $t;
    }
    return array_slice($out, 0, $limit);
}
function group_coach_names(array $u, int $group): array {
    return q('SELECT x.full_name FROM coach_groups c JOIN users x ON x.club_id=c.club_id AND x.id=c.user_id WHERE c.club_id=? AND c.group_id=? AND x.is_active=1 ORDER BY x.full_name', [$u['club_id'], $group])->fetchAll(PDO::FETCH_COLUMN);
}
/** Ana sayfadaki çocuk kartının içeriği. $c, r_athletes satırıdır. */
function child_summary(array $u, array $c): array {
    $active = (int)$c['is_active'] === 1;
    // İptal edilen idman kartta "sıradaki" sayılmaz; listede iptal olarak görünür.
    $plan = child_trainings($u, $c, 40); $next = array_values(array_filter($plan, fn($t) => $t['status'] === 'scheduled'))[0] ?? null;
    $upcoming = array_slice(array_values(array_filter($plan, fn($t) => $t['id'] !== ($next['id'] ?? null))), 0, 3);
    $m = q("SELECT COUNT(*) total,SUM(CASE WHEN x.status IN ('present','late') THEN 1 ELSE 0 END) came FROM attendance x JOIN trainings t ON t.club_id=x.club_id AND t.id=x.training_id
            WHERE x.club_id=? AND x.athlete_id=? AND t.training_date>=? AND " . DONE_SQL, [$u['club_id'], $c['id'], date('Y-m-01')])->fetch();
    $recent = q('SELECT x.status FROM attendance x JOIN trainings t ON t.club_id=x.club_id AND t.id=x.training_id WHERE x.club_id=? AND x.athlete_id=? AND ' . DONE_SQL . '
                 ORDER BY t.training_date DESC,t.start_time DESC,t.id DESC LIMIT 5', [$u['club_id'], $c['id']])->fetchAll(PDO::FETCH_COLUMN);
    // Sporcuya kendi hesabında borç bilgisi verilmez.
    $dues = $u['role'] === 'athlete' ? ['charges' => [], 'debt' => 0] : r_dues_athlete($u, ['athlete_id' => $c['id']]);
    $late = array_filter($dues['charges'], fn($x) => $x['status'] === 'overdue');
    $k = card_data($u, club_row($u, 'athletes', (int)$c['id']));
    return $c + ['arrival' => arrival_today($u, (int)$c['id']), 'overall' => $k['overall'], 'overall_before' => $k['overall_before'],
        'open_tasks' => $active ? (int)q("SELECT COUNT(*) FROM home_tasks t WHERE t.club_id=? AND t.group_id=? AND t.deleted_at IS NULL AND t.due_date>=? AND NOT EXISTS(SELECT 1 FROM task_videos v WHERE v.club_id=t.club_id AND v.task_id=t.id AND v.athlete_id=? AND v.status IN ('sent','ok'))", [$u['club_id'], $c['group_id'], date('Y-m-d'), $c['id']])->fetchColumn() : 0,
        'next_training' => $next, 'upcoming' => $upcoming, 'coaches' => group_coach_names($u, (int)$c['group_id']),
        'next_match' => $active ? (match_rows($u, "m.status='scheduled' AND m.match_date>=? AND m.group_id=?", [date('Y-m-d'), $c['group_id']], 'm.match_date,m.start_time,m.id', 1)[0] ?? null) : null,
        'month' => ['total' => (int)$m['total'], 'came' => (int)$m['came']], 'recent' => array_reverse($recent),
        'debt' => $dues['debt'], 'overdue' => round(array_sum(array_column($late, 'remaining')), 2), 'has_dues' => $dues['charges'] ? 1 : 0];
}
/** Bir çocuğun önündeki idmanlar ve yanıtları. */
function r_child_trainings(array $u, array $qy): array {
    need_role($u, 'admin', 'parent', 'athlete'); $a = athlete_for($u, (int)($qy['athlete_id'] ?? 0));
    return ['athlete' => ['id' => (int)$a['id'], 'full_name' => $a['full_name']], 'coaches' => group_coach_names($u, (int)$a['group_id']), 'rows' => child_trainings($u, $a, 60)];
}
/**
 * Velinin katılım yanıtı: tek idman (training_id) ya da tarih aralığı (date_from, date_to).
 * Yalnız planlama içindir; gerçek yoklamayı hoca alır.
 */
function r_training_reply(array $u, array $b): array {
    need_role($u, 'parent', 'athlete'); $a = athlete_for($u, (int)($b['athlete_id'] ?? 0));
    if (!(int)$a['is_active']) fail('Pasif sporcu için yanıt verilemez.');
    $reply = (string)($b['reply'] ?? ''); if (!in_array($reply, ['yes', 'no'], true)) fail('Yanıt seçin.');
    $reason = $reply === 'no' ? str_field($b, 'reason', 300, false) : '';
    if ($reply === 'no' && $reason === '') fail('Mazeret yazın ya da seçin.');
    if (!empty($b['training_id'])) {
        $t = club_row($u, 'trainings', (int)$b['training_id']);
        if ((int)$t['group_id'] !== (int)$a['group_id']) fail(Msg::NOT_FOUND, 404);
        if (!reply_open($t)) fail('Bu idman için yanıt süresi kapandı.', 409);
        $list = [$t];
    } else {
        [$from, $to] = range_fields($b, REPLY_DAYS);
        $list = array_values(array_filter(q('SELECT * FROM trainings WHERE club_id=? AND group_id=? AND training_date BETWEEN ? AND ? ORDER BY training_date,start_time', [$u['club_id'], $a['group_id'], $from, $to])->fetchAll(), 'reply_open'));
        if (!$list) fail('Bu tarihlerde yanıt verilecek idman yok.');
    }
    $changed = tx(function () use ($u, $a, $list, $reply, $reason) {
        $changed = [];
        foreach ($list as $t) {
            $old = q('SELECT reply,reason FROM training_replies WHERE club_id=? AND training_id=? AND athlete_id=?', [$u['club_id'], $t['id'], $a['id']])->fetch();
            if ($old && $old['reply'] === $reply && $old['reason'] === $reason) continue;
            q('DELETE FROM training_replies WHERE club_id=? AND training_id=? AND athlete_id=?', [$u['club_id'], $t['id'], $a['id']]);
            q('INSERT INTO training_replies(club_id,training_id,athlete_id,reply,reason,replied_by,updated_at) VALUES(?,?,?,?,?,?,?)', [$u['club_id'], $t['id'], $a['id'], $reply, $reason, $u['id'], now()]);
            // İlk "katılacak" yanıtı için hocaya bildirim gitmez; gelmeyecek ya da vazgeçen haber verilir.
            if ($reply === 'no' || ($old && $old['reply'] === 'no')) $changed[] = $t;
        }
        return $changed;
    });
    if ($changed) {
        $n = count($changed); $when = tr_date($changed[0]['training_date']) . ($n > 1 ? ' - ' . tr_date($changed[$n - 1]['training_date']) . " · $n idman" : ' · ' . $changed[0]['start_time']);
        notify($u, group_coaches($u, (int)$a['group_id']), 'reply', $a['full_name'] . ($reply === 'no' ? ' idmana katılamayacak' : ' idmana katılacak'), $when . ($reason === '' ? '' : ' · ' . $reason), (int)$a['id']);
    }
    return ['count' => count($list)];
}
