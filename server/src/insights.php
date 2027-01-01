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
    $tr = q('SELECT t.id,t.group_id,g.name group_name,v.name venue_name,t.training_date,t.start_time,t.duration_minutes,t.status' . ($staff ? ',(SELECT COUNT(*) FROM attendance a WHERE a.club_id=t.club_id AND a.training_id=t.id) marked_count,' . REPLY_COUNT_SQL : '') . '
             FROM trainings t JOIN club_groups g ON g.club_id=t.club_id AND g.id=t.group_id LEFT JOIN venues v ON v.club_id=t.club_id AND v.id=t.venue_id
             WHERE t.club_id=? AND t.training_date BETWEEN ? AND ?' . visible_filter_sql($u, 't.group_id', $args) . ' ORDER BY t.training_date,t.start_time,t.id', $args)->fetchAll();
    return ['trainings' => $tr, 'matches' => match_rows($u, 'm.match_date BETWEEN ? AND ?', [$from, $to], 'm.match_date,m.start_time,m.id', 200)];
}

const DONE_SQL = "t.status IN ('completed','approved')";
/** Yoklama istatistikleri: seçilen aralık ve aynı uzunluktaki önceki aralık. */
function r_stats(array $u, array $qy): array {
    need_role($u, 'admin', 'coach'); [$from, $to] = range_fields($qy, 366);
    $days = (int)round((strtotime($to) - strtotime($from)) / 86400) + 1;
    // Sezon seçiliyse geçen sezonun aynı günleriyle, değilse aynı uzunluktaki önceki dönemle kıyaslanır.
    $year = ($qy['compare'] ?? '') === 'year';
    $prevTo = date('Y-m-d', strtotime($year ? "$to -1 year" : "$from -1 day")); $prevFrom = date('Y-m-d', strtotime($year ? "$from -1 year" : "$from -$days days"));
    $fetch = function (string $f, string $t) use ($u, $qy): array {
        $args = [$u['club_id'], $f, $t];
        $sql = 'SELECT x.athlete_id,x.status,x.late_minutes,(SELECT r.reply FROM training_replies r WHERE r.club_id=x.club_id AND r.training_id=x.training_id AND r.athlete_id=x.athlete_id) reply,t.id training_id,t.group_id,g.name group_name,t.training_date,t.start_time,v.name venue_name,a.full_name,a.photo_path,a.is_active FROM attendance x
                JOIN trainings t ON t.club_id=x.club_id AND t.id=x.training_id JOIN club_groups g ON g.club_id=t.club_id AND g.id=t.group_id
                JOIN athletes a ON a.club_id=x.club_id AND a.id=x.athlete_id LEFT JOIN venues v ON v.club_id=t.club_id AND v.id=t.venue_id
                WHERE x.club_id=? AND t.training_date BETWEEN ? AND ? AND a.deleted_at IS NULL AND ' . DONE_SQL . group_filter_sql($u, 't.group_id', $args);
        if (!empty($qy['group_id'])) { $sql .= ' AND t.group_id=?'; $args[] = (int)$qy['group_id']; }
        return q($sql . ' ORDER BY t.training_date,t.start_time,t.id', $args)->fetchAll();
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
    $extra = stats_details($now, $fetch(date('Y-m-d', strtotime("$to -119 days")), $to), $athletes, !empty($qy['group_id']) || count(array_unique(array_column($now, 'group_id'))) === 1);
    $args = [$u['club_id'], $from, min($to, date('Y-m-d', strtotime('-1 day')))];
    $sql = "SELECT COUNT(*) FROM trainings t WHERE t.club_id=? AND t.training_date BETWEEN ? AND ? AND t.status='scheduled'" . group_filter_sql($u, 't.group_id', $args);
    if (!empty($qy['group_id'])) { $sql .= ' AND t.group_id=?'; $args[] = (int)$qy['group_id']; }
    $extra['missing_attendance'] = (int)q($sql, $args)->fetchColumn();
    $weeks = $tally($now, fn($r) => date('Y-m-d', strtotime($r['training_date'] . ' -' . ((int)date('N', strtotime($r['training_date'])) - 1) . ' days')));
    $slots = $tally($now, fn($r) => date('N', strtotime($r['training_date'])) . ' ' . $r['start_time']); uasort($slots, fn($a, $b) => $b['rate'] <=> $a['rate']);
    $all = fn(array $rows) => $rows ? $flat($tally($rows, fn() => ''))[0] : null;
    return ['date_from' => $from, 'date_to' => $to, 'summary' => $all($now), 'previous' => $all($old), 'training_count' => count(array_unique(array_column($now, 'training_id'))),
        'weeks' => $flat($weeks), 'groups' => $flat($tally($now, fn($r) => $r['group_name'])), 'slots' => $flat($slots), 'venues' => $flat($tally($now, fn($r) => $r['venue_name'] ?? '-')), 'athletes' => $athletes] + $extra;
}
const TREND_LAST = 8; const TREND_MIN_BEFORE = 5; const TREND_DROP = 25; const GRID_MAX = 40;
function came(string $s): bool { return $s === 'present' || $s === 'late'; }
/**
 * İstatistiğin ayrıntıları. Dikkat gerektirenler: üst üste 3 ve fazla gelmeyen ya da (en az 4 idmanda) katılımı %60'ın altında olanlar.
 * Düşüşe geçenler: son 8 yoklaması, önceki en çok 8 yoklamasına göre en az 25 puan düşenler ($long son 120 gündür).
 */
function stats_details(array $now, array $long, array &$athletes, bool $singleGroup): array {
    $by = []; $longBy = []; $active = []; $sessions = []; $cells = [];
    foreach ($now as $r) {
        $by[$r['athlete_id']][] = $r; $active[$r['athlete_id']] = (int)$r['is_active'] === 1;
        $sessions[$r['training_id']] = ['id' => (int)$r['training_id'], 'date' => $r['training_date'], 'time' => $r['start_time']]; $cells[$r['athlete_id']][$r['training_id']] = $r['status'];
    }
    foreach ($long as $r) $longBy[$r['athlete_id']][] = $r['status'];
    $attention = []; $perfect = []; $declining = []; $sumUn = 0; $sumMin = 0; $sumTimed = 0;
    foreach ($athletes as &$a) {
        $marks = $by[$a['id']]; $streak = 0;
        foreach (array_reverse($marks) as $m) { if (came($m['status'])) break; $streak++; }
        $mins = array_filter(array_map('intval', array_column(array_filter($marks, fn($m) => $m['status'] === 'late'), 'late_minutes')));
        $a['late_avg'] = $mins ? (int)round(array_sum($mins) / count($mins)) : null;
        $a['unnotified'] = count(array_filter($marks, fn($m) => $m['status'] === 'absent' && $m['reply'] !== 'no'));
        $a['streak_missed'] = $streak; $a['recent'] = array_column(array_slice($marks, -5), 'status');
        $sumUn += $a['unnotified']; $sumMin += array_sum($mins); $sumTimed += count($mins);
        if (!$active[$a['id']]) continue;
        if ($streak >= 3 || ($a['total'] >= 4 && $a['rate'] < 60)) $attention[] = $a['id'];
        elseif ($a['total'] >= 3 && $a['present'] + $a['late'] === $a['total']) $perfect[] = $a['id'];
        if (in_array($a['id'], $attention, true)) continue;
        $all = $longBy[$a['id']] ?? []; $last = array_slice($all, -TREND_LAST); $before = array_slice($all, -2 * TREND_LAST, -TREND_LAST);
        if (count($last) < TREND_LAST || count($before) < TREND_MIN_BEFORE) continue;
        $rate = fn(array $x) => (int)round(100 * count(array_filter($x, 'came')) / count($x));
        if ($rate($before) - $rate($last) >= TREND_DROP) $declining[] = ['id' => $a['id'], 'before' => $rate($before), 'now' => $rate($last)];
    }
    unset($a);
    usort($declining, fn($a, $b) => $b['before'] - $b['now'] <=> $a['before'] - $a['now']);
    $grid = null;
    // Çizelge farklı grupları yan yana koyunca okunmaz; tek grup seçiliyken verilir.
    if ($singleGroup && $sessions) {
        $sessions = array_slice(array_values($sessions), -GRID_MAX); $rows = [];
        foreach ($athletes as $a) $rows[] = ['id' => $a['id'], 'full_name' => $a['full_name'], 'cells' => array_map(fn($s) => $cells[$a['id']][$s['id']] ?? null, $sessions)];
        usort($rows, fn($a, $b) => strcmp($a['full_name'], $b['full_name']));
        $grid = ['sessions' => $sessions, 'rows' => $rows];
    }
    return ['attention' => $attention, 'perfect' => $perfect, 'declining' => $declining, 'unnotified' => $sumUn, 'late_avg' => $sumTimed ? (int)round($sumMin / $sumTimed) : null, 'grid' => $grid];
}

/** Maç karnesi: kadroya girdiği ve oynanmış maçlar. */
function r_athlete_card(array $u, array $qy): array {
    $a = athlete_for($u, (int)($qy['id'] ?? 0));
    $m = q("SELECT m.id,m.title,m.opponent,m.is_home,m.match_date,m.start_time,m.status,m.our_score,m.their_score,m.result_note,g.name group_name,g.sport,s.points FROM match_squad s
            JOIN club_matches m ON m.club_id=s.club_id AND m.id=s.match_id JOIN club_groups g ON g.club_id=m.club_id AND g.id=m.group_id
            WHERE s.club_id=? AND s.athlete_id=? AND m.status='played' ORDER BY m.match_date DESC,m.id DESC", [$u['club_id'], $a['id']])->fetchAll();
    $att = q('SELECT x.status,COUNT(*) n FROM attendance x JOIN trainings t ON t.club_id=x.club_id AND t.id=x.training_id WHERE x.club_id=? AND x.athlete_id=? AND ' . DONE_SQL . ' GROUP BY x.status', [$u['club_id'], $a['id']])->fetchAll(PDO::FETCH_KEY_PAIR);
    $m = individual_titles($m);
    $out = ['matches' => array_slice($m, 0, 20), 'match_count' => count($m), 'points' => array_sum(array_map('intval', array_column($m, 'points'))), 'attendance' => array_map('intval', $att + ['present' => 0, 'late' => 0, 'absent' => 0, 'excused' => 0])];
    // Son altı ayın katılımı ve son on idman
    $rows = q('SELECT t.training_date,t.start_time,x.status,x.late_minutes FROM attendance x JOIN trainings t ON t.club_id=x.club_id AND t.id=x.training_id WHERE x.club_id=? AND x.athlete_id=? AND t.training_date>=? AND ' . DONE_SQL . ' ORDER BY t.training_date,t.start_time,t.id',
        [$u['club_id'], $a['id'], date('Y-m-01', strtotime(date('Y-m-01') . ' -5 months'))])->fetchAll();
    $months = [];
    foreach ($rows as $r) { $k = substr($r['training_date'], 0, 7); $months[$k] ??= ['period' => $k, 'total' => 0, 'came' => 0]; $months[$k]['total']++; if (came($r['status'])) $months[$k]['came']++; }
    $out['months'] = array_values($months); $out['recent'] = array_slice($rows, -10); $streak = 0;
    foreach (array_reverse($rows) as $r) { if (!came($r['status'])) break; $streak++; }
    $out['streak'] = $streak; $mins = array_filter(array_map('intval', array_column($rows, 'late_minutes'))); $out['late_avg'] = $mins ? (int)round(array_sum($mins) / count($mins)) : null;
    // Çocuğun yoklamada olduğu idmanlarda bütün takımın katılım oranı; başka çocukların adı ya da kaydı verilmez.
    $g = q("SELECT COUNT(*) n,COUNT(DISTINCT y.athlete_id) kisi,SUM(CASE WHEN y.status IN ('present','late') THEN 1 ELSE 0 END) came FROM attendance x JOIN trainings t ON t.club_id=x.club_id AND t.id=x.training_id
            JOIN attendance y ON y.club_id=x.club_id AND y.training_id=x.training_id WHERE x.club_id=? AND x.athlete_id=? AND " . DONE_SQL, [$u['club_id'], $a['id']])->fetch();
    // Çok küçük grupta ortalama, diğer çocuğun kaydını ele verir.
    $out['group_rate'] = (int)$g['kisi'] >= 4 ? (int)round(100 * (int)$g['came'] / (int)$g['n']) : null;
    if (in_array($u['role'], ['admin', 'parent'], true)) $out['debt'] = r_dues_athlete($u, ['athlete_id' => $a['id']])['debt'];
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
    $sport = group_sport($u, (int)$m['group_id']); if (!$sport['team']) fail('Bu branşta sporcu skoru tutulmaz.');
    $clean = []; $squad = array_map('intval', q('SELECT athlete_id FROM match_squad WHERE club_id=? AND match_id=?', [$u['club_id'], $m['id']])->fetchAll(PDO::FETCH_COLUMN));
    foreach ((array)($b['points'] ?? []) as $aid => $v) {
        if (!in_array((int)$aid, $squad, true)) fail('Sporcu bu maçın kadrosunda değil.');
        $clean[(int)$aid] = score_field(['v' => $v], 'v');
    }
    // Voleybolda takım skoru set olduğu için sayı toplamıyla karşılaştırılmaz.
    if ($sport['key'] !== 'volleyball' && array_sum($clean) > (int)$m['our_score']) fail('Sporcuların toplamı takım skorundan fazla olamaz.');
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
    // Uygulama logonun rengine döner; renk çıkmazsa eldeki renkler kalır, logo kaldırılırsa orijinale dönülür.
    $colors = $rel ? logo_colors((string)@file_get_contents(upload_dir() . '/' . $rel)) : [];
    q('UPDATE clubs SET logo_colors=? WHERE id=?', [implode(',', $colors), $u['club_id']]);
    if ($colors) set_logo_theme($u['club_id'], $colors);
    if (!$rel) set_logo_theme($u['club_id'], ORIGINAL_COLORS);
    audit($u, 'club.logo', 'club', $u['club_id']);
    return ['logo_v' => photo_version($rel), 'colors' => $colors];
}
function r_club_logo(array $u): array { return photo_response($u, (string)q('SELECT logo_path FROM clubs WHERE id=?', [$u['club_id']])->fetchColumn()); }

// ---- Kişisel veri silme (KVKK) -----------------------------------------------------

/** Hesabı kapatır ve kimliksizleştirir. */
function erase_user(int $club, int $id, string $name): void {
    foreach (['login_codes', 'auth_tokens', 'notifications', 'parent_invites'] as $t) q("DELETE FROM $t WHERE club_id=? AND user_id=?", [$club, $id]);
    foreach (q('SELECT carpool_id FROM carpool_members WHERE club_id=? AND user_id=?', [$club, $id])->fetchAll(PDO::FETCH_COLUMN) as $p) carpool_drop($club, (int)$p, $id);
    q('UPDATE trial_requests SET invited_by=NULL WHERE club_id=? AND invited_by=?', [$club, $id]);
    q("UPDATE users SET full_name=?,phone=?,username=NULL,email=NULL,email_verified_at=NULL,password_hash='',is_active=0 WHERE club_id=? AND id=?", [$name, "x$id", $club, $id]);
}
/**
 * Sporcunun kişisel bilgilerini geri dönüşsüz siler: ad, doğum tarihi, veli bilgisi, fotoğraf, yoklama notları.
 * Yoklama sayıları ve kasa hareketleri kimliksiz kalır. Başka çocuğu olmayan velinin hesabı da kapatılıp kimliksizleştirilir.
 */
function r_athlete_erase(array $u, array $b): array {
    need_role($u, 'admin'); $a = club_row($u, 'athletes', (int)($b['id'] ?? 0));
    if ($a['deleted_at']) fail(Msg::NOT_FOUND, 404);
    if (trim((string)($b['confirm_name'] ?? '')) !== $a['full_name']) fail('Onay için sporcunun adını aynen yazın.');
    $videolar = q('SELECT * FROM task_videos WHERE club_id=? AND athlete_id=? AND file_path IS NOT NULL', [$u['club_id'], $a['id']])->fetchAll();
    tx(function () use ($u, $a) {
        $c = $u['club_id']; $id = (int)$a['id'];
        q('DELETE FROM media_links WHERE club_id=? AND video_id IN (SELECT id FROM task_videos WHERE club_id=? AND athlete_id=?)', [$c, $c, $id]);
        q("UPDATE athletes SET full_name='Silinen sporcu',birth_date='1900-01-01',guardian_name='',guardian_phone='',parent_user_id=NULL,parent2_user_id=NULL,user_id=NULL,photo_path=NULL,jersey_no=NULL,position='',is_active=0,deleted_at=? WHERE club_id=? AND id=?", [now(), $c, $id]);
        q("UPDATE attendance SET note='' WHERE club_id=? AND athlete_id=?", [$c, $id]);
        q("UPDATE dues_charges SET note='' WHERE club_id=? AND athlete_id=?", [$c, $id]);
        q("UPDATE dues_payments SET note='' WHERE club_id=? AND charge_id IN (SELECT id FROM dues_charges WHERE club_id=? AND athlete_id=?)", [$c, $c, $id]);
        q('DELETE FROM dues_exemptions WHERE club_id=? AND athlete_id=?', [$c, $id]);
        q('DELETE FROM training_replies WHERE club_id=? AND athlete_id=?', [$c, $id]);
        q('DELETE FROM email_checks WHERE club_id=? AND code_id IN (SELECT id FROM member_codes WHERE club_id=? AND athlete_id=?)', [$c, $c, $id]);
        foreach (['member_codes', 'trial_requests', 'retention_contacts', 'dues_reminders', 'player_scores', 'task_videos', 'arrivals', 'carpool_members', 'carpool_out'] as $t) q("DELETE FROM $t WHERE club_id=? AND athlete_id=?", [$c, $id]);
        q('DELETE FROM exam_items WHERE club_id=? AND exam_id IN (SELECT id FROM exams WHERE club_id=? AND athlete_id=?)', [$c, $c, $id]); q('DELETE FROM exams WHERE club_id=? AND athlete_id=?', [$c, $id]);
        q("DELETE FROM notifications WHERE club_id=? AND kind='exam' AND ref_id=?", [$c, $id]);
        q("DELETE FROM notifications WHERE club_id=? AND kind='reply' AND ref_id=?", [$c, $id]);
        if ($a['user_id']) erase_user($c, (int)$a['user_id'], 'Silinen sporcu');
        foreach (array_filter([(int)$a['parent_user_id'], (int)$a['parent2_user_id']]) as $p) {
            // Bildirim metinlerinde çocuğun adı geçer.
            q("DELETE FROM notifications WHERE club_id=? AND user_id=? AND kind IN ('payment','remind','attendance','card','letter','arrival') AND ref_id=?", [$c, $p, $id]);
            $left = q('SELECT 1 FROM athletes WHERE club_id=? AND (parent_user_id=? OR parent2_user_id=?)', [$c, $p, $p])->fetchColumn();
            $pu = club_row($u, 'users', $p);
            if (!$left && $pu['role'] === 'parent') erase_user($c, $p, 'Silinen veli');
        }
        audit($u, 'athlete.erase', 'athlete', $id);
    });
    delete_photo($a['photo_path']); foreach ($videolar as $v) @unlink(video_file($v['file_path']));
    return ['ok' => true];
}
