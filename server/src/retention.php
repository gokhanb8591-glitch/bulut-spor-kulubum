<?php
declare(strict_types=1);
// Ayrılabilecek sporcular: devamı bozulan çocuğu, bırakmadan önce yönetime gösterir. Kural açıktır, her çocuk nedeniyle yazılır.

const RISK_DAYS = 120; const RISK_MIN = 4; const RISK_REST_DAYS = 14;

function r_risks(array $u): array {
    need_role($u, 'admin'); $args = [$u['club_id'], date('Y-m-d', strtotime('-' . RISK_DAYS . ' days'))]; $by = [];
    foreach (q('SELECT x.athlete_id,x.status,t.training_date,(SELECT r.reply FROM training_replies r WHERE r.club_id=x.club_id AND r.training_id=x.training_id AND r.athlete_id=x.athlete_id) reply
                FROM attendance x JOIN trainings t ON t.club_id=x.club_id AND t.id=x.training_id WHERE x.club_id=? AND t.training_date>=? AND ' . DONE_SQL . group_filter_sql($u, 't.group_id', $args) . ' ORDER BY t.training_date,t.start_time,t.id', $args)->fetchAll() as $r) $by[(int)$r['athlete_id']][] = $r;
    $late = []; foreach (overdue_athletes($u) as $o) $late[(int)($o['id'] ?? $o['athlete_id'])] = true;
    $args = [$u['club_id']]; $out = []; $rest = [];
    foreach (q('SELECT a.id,a.full_name,a.photo_path,a.guardian_name,a.guardian_phone,g.name group_name,p.full_name parent_name,' . str_replace('phone', 'p.phone', PHONE_SQL) . ' parent_phone,k.contacted_at,k.note contact_note,w.full_name contacted_by
                FROM athletes a JOIN club_groups g ON g.club_id=a.club_id AND g.id=a.group_id LEFT JOIN users p ON p.club_id=a.club_id AND p.id=COALESCE(a.parent_user_id,a.parent2_user_id)
                LEFT JOIN retention_contacts k ON k.club_id=a.club_id AND k.athlete_id=a.id LEFT JOIN users w ON w.club_id=k.club_id AND w.id=k.contacted_by
                WHERE a.club_id=? AND a.is_active=1 AND a.deleted_at IS NULL' . group_filter_sql($u, 'a.group_id', $args) . ' ORDER BY a.full_name', $args)->fetchAll() as $a) {
        $m = $by[(int)$a['id']] ?? []; if (count($m) < RISK_MIN) continue;
        $score = 0; $why = []; $streak = 0; $silent = 0;
        foreach (array_reverse($m) as $x) { if (came($x['status'])) break; $streak++; if ($x['status'] === 'absent' && $x['reply'] !== 'no') $silent++; }
        // Haber vererek gelmeyen çocuk, habersiz kesilen kadar riskli değildir.
        if ($streak >= 3) { $score += $silent >= 2 ? 3 : 2; $why[] = "Üst üste $streak idmana gelmedi" . ($silent >= 2 ? ", $silent tanesi habersiz" : ''); }
        $oran = fn(array $x) => (int)round(100 * count(array_filter($x, fn($r) => came($r['status']))) / count($x));
        $son = array_slice($m, -TREND_LAST); $once = array_slice($m, -2 * TREND_LAST, -TREND_LAST);
        if (count($once) >= TREND_MIN_BEFORE && $oran($once) - $oran($son) >= TREND_DROP) { $score += 2; $why[] = 'Katılımı düştü: önce %' . $oran($once) . ', şimdi %' . $oran($son); }
        elseif ($streak < 3 && $oran($son) < 50) { $score += 2; $why[] = 'Son ' . count($son) . ' idmanın yarısından azına geldi'; }
        if (!$score) continue;
        if (isset($late[(int)$a['id']])) { $score++; $why[] = 'Gecikmiş aidatı var'; }
        $gun = array_values(array_filter($m, fn($x) => came($x['status']))); $sonGelis = $gun ? end($gun)['training_date'] : null;
        $row = ['id' => (int)$a['id'], 'full_name' => $a['full_name'], 'group_name' => $a['group_name'], 'photo_v' => photo_version($a['photo_path']), 'parent_name' => $a['parent_name'] ?: $a['guardian_name'], 'phone' => $a['parent_phone'] ?: $a['guardian_phone'],
            'level' => $score >= 4 ? 'high' : 'mid', 'score' => $score, 'reasons' => $why, 'last_seen' => $sonGelis, 'rate' => $oran($m), 'contacted_at' => $a['contacted_at'], 'contacted_by' => $a['contacted_by'], 'contact_note' => $a['contact_note'] ?? ''];
        if ($a['contacted_at'] && $a['contacted_at'] > date('Y-m-d H:i:s', strtotime('-' . RISK_REST_DAYS . ' days'))) $rest[] = $row; else $out[] = $row;
    }
    usort($out, fn($a, $b) => [$b['score'], $a['last_seen'] ?? '', $a['full_name']] <=> [$a['score'], $b['last_seen'] ?? '', $b['full_name']]);
    return ['rows' => $out, 'contacted' => $rest, 'rest_days' => RISK_REST_DAYS];
}
/** Veliyle görüşüldü; not isteğe bağlıdır. {undo:1} işareti kaldırır. */
function r_risk_contact(array $u, array $b): array {
    need_role($u, 'admin'); $a = club_row($u, 'athletes', (int)($b['athlete_id'] ?? 0)); need_group($u, (int)$a['group_id']);
    $note = str_field($b, 'note', 300, false);
    tx(function () use ($u, $a, $b, $note) {
        q('DELETE FROM retention_contacts WHERE club_id=? AND athlete_id=?', [$u['club_id'], $a['id']]);
        if (empty($b['undo'])) q('INSERT INTO retention_contacts(club_id,athlete_id,contacted_by,contacted_at,note) VALUES(?,?,?,?,?)', [$u['club_id'], $a['id'], $u['id'], now(), $note]);
    });
    audit($u, 'risk.contact', 'athlete', (int)$a['id']);
    return r_risks($u);
}
