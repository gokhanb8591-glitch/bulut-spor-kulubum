<?php
declare(strict_types=1);
// Takvim, yoklama istatistikleri, sporcu karnesi, kulüp logosu ve kişisel veri silme.

function range_fields(array $qy, int $maxDays): array {
    $from = date_field($qy, 'date_from'); $to = date_field($qy, 'date_to');
    if ($to < $from || (strtotime($to) - strtotime($from)) > $maxDays * 86400) fail('Tarih aralığı geçersiz.');
    return [$from, $to];
}
/** İdman ve maçlar birlikte. Veli yalnız çocuğunun gruplarını görür ve yoklama bilgisi almaz. */
function r_calendar(array $u, array $qy): array {
    [$from, $to] = range_fields($qy, 62);
    $args = [$u['club_id'], $from, $to]; $staff = in_array($u['role'], ['admin', 'coach'], true);
    $tr = q('SELECT t.id,t.group_id,g.name group_name,v.name venue_name,t.training_date,t.start_time,t.duration_minutes,t.status' . ($staff ? ',(SELECT COUNT(*) FROM attendance a WHERE a.club_id=t.club_id AND a.training_id=t.id) marked_count' : '') . '
             FROM trainings t JOIN club_groups g ON g.club_id=t.club_id AND g.id=t.group_id LEFT JOIN venues v ON v.club_id=t.club_id AND v.id=t.venue_id
             WHERE t.club_id=? AND t.training_date BETWEEN ? AND ?' . visible_filter_sql($u, 't.group_id', $args) . ' ORDER BY t.training_date,t.start_time,t.id', $args)->fetchAll();
    return ['trainings' => $tr, 'matches' => match_rows($u, 'm.match_date BETWEEN ? AND ?', [$from, $to], 'm.match_date,m.start_time,m.id', 200)];
}

const DONE_SQL = "t.status IN ('completed','approved')";
/** Yoklama istatistikleri: seçilen aralık ve aynı uzunluktaki önceki aralık. */
function r_stats(array $u, array $qy): array {
    need_role($u, 'admin', 'coach'); [$from, $to] = range_fields($qy, 366);
    $days = (int)round((strtotime($to) - strtotime($from)) / 86400) + 1;
    $prevTo = date('Y-m-d', strtotime("$from -1 day")); $prevFrom = date('Y-m-d', strtotime("$from -$days days"));
    $fetch = function (string $f, string $t) use ($u, $qy): array {
        $args = [$u['club_id'], $f, $t];
        $sql = 'SELECT x.athlete_id,x.status,t.id training_id,t.group_id,g.name group_name,t.training_date,t.start_time,v.name venue_name,a.full_name,a.photo_path,a.is_active FROM attendance x
                JOIN trainings t ON t.club_id=x.club_id AND t.id=x.training_id JOIN club_groups g ON g.club_id=t.club_id AND g.id=t.group_id
                JOIN athletes a ON a.club_id=x.club_id AND a.id=x.athlete_id LEFT JOIN venues v ON v.club_id=t.club_id AND v.id=t.venue_id
                WHERE x.club_id=? AND t.training_date BETWEEN ? AND ? AND a.deleted_at IS NULL AND ' . DONE_SQL . group_filter_sql($u, 't.group_id', $args);
        if (!empty($qy['group_id'])) { $sql .= ' AND t.group_id=?'; $args[] = (int)$qy['group_id']; }
        return q($sql . ' ORDER BY t.training_date', $args)->fetchAll();
    };
    $tally = function (array $rows, callable $key): array {
        $o = [];
        foreach ($rows as $r) { $k = (string)$key($r); $o[$k] ??= ['total' => 0, 'present' => 0, 'absent' => 0, 'excused' => 0, 'late' => 0, 'row' => $r]; $o[$k]['total']++; $o[$k][$r['status']]++; }
        foreach ($o as &$x) $x['rate'] = (int)round(100 * ($x['present'] + $x['late']) / $x['total']);
        return $o;
    };
    $flat = function (array $t) { $o = []; foreach ($t as $k => $x) { unset($x['row']); $o[] = ['label' => (string)$k] + $x; } return $o; };
    $now = $fetch($from, $to); $old = $fetch($prevFrom, $prevTo);
    $cur = $tally($now, fn($r) => $r['athlete_id']); $pre = $tally($old, fn($r) => $r['athlete_id']);
    $athletes = [];
    foreach ($cur as $id => $x) $athletes[] = ['id' => (int)$id, 'full_name' => $x['row']['full_name'], 'group_name' => $x['row']['group_name'], 'photo_v' => photo_version($x['row']['photo_path']),
        'total' => $x['total'], 'present' => $x['present'], 'absent' => $x['absent'], 'excused' => $x['excused'], 'late' => $x['late'], 'rate' => $x['rate'], 'prev_rate' => $pre[$id]['rate'] ?? null];
    usort($athletes, fn($a, $b) => [$b['rate'], $b['total'], $a['full_name']] <=> [$a['rate'], $a['total'], $b['full_name']]);
    $weeks = $tally($now, fn($r) => date('Y-m-d', strtotime($r['training_date'] . ' -' . ((int)date('N', strtotime($r['training_date'])) - 1) . ' days')));
    $slots = $tally($now, fn($r) => date('N', strtotime($r['training_date'])) . ' ' . $r['start_time']); uasort($slots, fn($a, $b) => $b['rate'] <=> $a['rate']);
    $all = fn(array $rows) => $rows ? $flat($tally($rows, fn() => ''))[0] : null;
    return ['date_from' => $from, 'date_to' => $to, 'summary' => $all($now), 'previous' => $all($old), 'training_count' => count(array_unique(array_column($now, 'training_id'))),
        'weeks' => $flat($weeks), 'groups' => $flat($tally($now, fn($r) => $r['group_name'])), 'slots' => $flat($slots), 'venues' => $flat($tally($now, fn($r) => $r['venue_name'] ?? '-')), 'athletes' => $athletes];
}

/** Maç karnesi: kadroya girdiği ve oynanmış maçlar. */
function r_athlete_card(array $u, array $qy): array {
    $a = athlete_for($u, (int)($qy['id'] ?? 0));
    $m = q("SELECT m.id,m.title,m.opponent,m.is_home,m.match_date,m.start_time,m.status,m.our_score,m.their_score,m.result_note,g.name group_name,s.points FROM match_squad s
            JOIN club_matches m ON m.club_id=s.club_id AND m.id=s.match_id JOIN club_groups g ON g.club_id=m.club_id AND g.id=m.group_id
            WHERE s.club_id=? AND s.athlete_id=? AND m.status='played' ORDER BY m.match_date DESC,m.id DESC", [$u['club_id'], $a['id']])->fetchAll();
    $att = q('SELECT x.status,COUNT(*) n FROM attendance x JOIN trainings t ON t.club_id=x.club_id AND t.id=x.training_id WHERE x.club_id=? AND x.athlete_id=? AND ' . DONE_SQL . ' GROUP BY x.status', [$u['club_id'], $a['id']])->fetchAll(PDO::FETCH_KEY_PAIR);
    $out = ['matches' => array_slice($m, 0, 20), 'match_count' => count($m), 'points' => array_sum(array_map('intval', array_column($m, 'points'))), 'attendance' => array_map('intval', $att + ['present' => 0, 'late' => 0, 'absent' => 0, 'excused' => 0])];
    if ($u['role'] !== 'coach') $out['debt'] = r_dues_athlete($u, ['athlete_id' => $a['id']])['debt'];
    return $out;
}

/** Takımın galibiyet dökümü ve en çok sayı ya da gol atanlar. Veliye başka çocukların adı verilmez. */
function r_match_summary(array $u): array {
    $args = [$u['club_id']];
    $rows = q("SELECT m.our_score,m.their_score FROM club_matches m WHERE m.club_id=? AND m.status='played' AND m.our_score IS NOT NULL" . visible_filter_sql($u, 'm.group_id', $args), $args)->fetchAll();
    $o = ['played' => count($rows), 'won' => 0, 'lost' => 0, 'drawn' => 0, 'for' => 0, 'against' => 0, 'scorers' => []];
    foreach ($rows as $r) { $d = (int)$r['our_score'] <=> (int)$r['their_score']; $o[$d > 0 ? 'won' : ($d < 0 ? 'lost' : 'drawn')]++; $o['for'] += (int)$r['our_score']; $o['against'] += (int)$r['their_score']; }
    if (in_array($u['role'], ['admin', 'coach'], true)) {
        $args = [$u['club_id']];
        $o['scorers'] = q("SELECT a.id,a.full_name,a.photo_path,a.jersey_no,g.name group_name,SUM(s.points) points,COUNT(*) matches FROM match_squad s JOIN club_matches m ON m.club_id=s.club_id AND m.id=s.match_id
            JOIN athletes a ON a.club_id=s.club_id AND a.id=s.athlete_id JOIN club_groups g ON g.club_id=a.club_id AND g.id=a.group_id WHERE s.club_id=? AND m.status='played' AND a.deleted_at IS NULL" . visible_filter_sql($u, 'm.group_id', $args) . '
            GROUP BY a.id,a.full_name,a.photo_path,a.jersey_no,g.name HAVING SUM(s.points)>0 ORDER BY points DESC,a.full_name LIMIT 10', $args)->fetchAll();
        foreach ($o['scorers'] as &$s) { $s['photo_v'] = photo_version($s['photo_path']); unset($s['photo_path']); }
    }
    return $o;
}
/** Kadrodaki sporcuların attığı sayı ya da gol. */
function r_match_points(array $u, array $b): array {
    $m = match_for($u, (int)($b['id'] ?? 0));
    if ($m['status'] !== 'played') fail('Önce maç sonucunu girin.');
    if (!club_sport($u)['team']) fail('Bu branşta sporcu skoru tutulmaz.');
    $clean = []; $squad = array_map('intval', q('SELECT athlete_id FROM match_squad WHERE club_id=? AND match_id=?', [$u['club_id'], $m['id']])->fetchAll(PDO::FETCH_COLUMN));
    foreach ((array)($b['points'] ?? []) as $aid => $v) {
        if (!in_array((int)$aid, $squad, true)) fail('Sporcu bu maçın kadrosunda değil.');
        $clean[(int)$aid] = score_field(['v' => $v], 'v');
    }
    // Voleybolda takım skoru set olduğu için sayı toplamıyla karşılaştırılmaz.
    if (club_sport($u)['key'] !== 'volleyball' && array_sum($clean) > (int)$m['our_score']) fail('Sporcuların toplamı takım skorundan fazla olamaz.');
    tx(function () use ($u, $m, $clean) {
        q('UPDATE match_squad SET points=NULL WHERE club_id=? AND match_id=?', [$u['club_id'], $m['id']]);
        foreach ($clean as $aid => $v) q('UPDATE match_squad SET points=? WHERE club_id=? AND match_id=? AND athlete_id=?', [$v, $u['club_id'], $m['id'], $aid]);
    });
    audit($u, 'match.points', 'match', (int)$m['id']);
    return ['ok' => true];
}

// ---- Kulüp logosu ------------------------------------------------------------------

function r_club_logo_save(array $u, array $b): array {
    need_role($u, 'admin');
    $old = (string)q('SELECT logo_path FROM clubs WHERE id=?', [$u['club_id']])->fetchColumn();
    $rel = empty($b['remove']) ? store_photo($u['club_id'], (string)($b['image_base64'] ?? ''), 512) : null;
    q('UPDATE clubs SET logo_path=? WHERE id=?', [$rel, $u['club_id']]); delete_photo($old);
    audit($u, 'club.logo', 'club', $u['club_id']);
    return ['logo_v' => photo_version($rel)];
}
function r_club_logo(array $u): array { return photo_response($u, (string)q('SELECT logo_path FROM clubs WHERE id=?', [$u['club_id']])->fetchColumn()); }

// ---- Kişisel veri silme (KVKK) -----------------------------------------------------

/**
 * Sporcunun kişisel bilgilerini geri dönüşsüz siler: ad, doğum tarihi, veli bilgisi, fotoğraf, yoklama notları.
 * Yoklama sayıları ve kasa hareketleri kimliksiz kalır. Başka çocuğu olmayan velinin hesabı da kapatılıp kimliksizleştirilir.
 */
function r_athlete_erase(array $u, array $b): array {
    need_role($u, 'admin'); $a = club_row($u, 'athletes', (int)($b['id'] ?? 0));
    if ($a['deleted_at']) fail(Msg::NOT_FOUND, 404);
    if (trim((string)($b['confirm_name'] ?? '')) !== $a['full_name']) fail('Onay için sporcunun adını aynen yazın.');
    tx(function () use ($u, $a) {
        $c = $u['club_id']; $id = (int)$a['id'];
        q("UPDATE athletes SET full_name='Silinen sporcu',birth_date='1900-01-01',guardian_name='',guardian_phone='',parent_user_id=NULL,photo_path=NULL,jersey_no=NULL,position='',is_active=0,deleted_at=? WHERE club_id=? AND id=?", [now(), $c, $id]);
        q("UPDATE attendance SET note='' WHERE club_id=? AND athlete_id=?", [$c, $id]);
        q("UPDATE dues_charges SET note='' WHERE club_id=? AND athlete_id=?", [$c, $id]);
        q("UPDATE dues_payments SET note='' WHERE club_id=? AND charge_id IN (SELECT id FROM dues_charges WHERE club_id=? AND athlete_id=?)", [$c, $c, $id]);
        q('DELETE FROM dues_exemptions WHERE club_id=? AND athlete_id=?', [$c, $id]);
        $p = (int)$a['parent_user_id'];
        if ($p) {
            // Bildirim metinlerinde çocuğun adı geçer.
            q("DELETE FROM notifications WHERE club_id=? AND user_id=? AND kind IN ('payment','remind','attendance') AND ref_id=?", [$c, $p, $id]);
            $left = q('SELECT 1 FROM athletes WHERE club_id=? AND parent_user_id=?', [$c, $p])->fetchColumn();
            $pu = club_row($u, 'users', $p);
            if (!$left && $pu['role'] === 'parent') {
                q('DELETE FROM auth_tokens WHERE club_id=? AND user_id=?', [$c, $p]); q('DELETE FROM notifications WHERE club_id=? AND user_id=?', [$c, $p]);
                q("UPDATE users SET full_name='Silinen veli',phone=?,password_hash='',is_active=0 WHERE club_id=? AND id=?", ["silindi-$p", $c, $p]);
            }
        }
        audit($u, 'athlete.erase', 'athlete', $id);
    });
    delete_photo($a['photo_path']);
    return ['ok' => true];
}
