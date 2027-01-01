<?php
declare(strict_types=1);
// Çocuğun gelişimi: oyuncu kartı, aylık gelişim mektubu, kulüp ligi, evde görevler ve sezon filmi.
// Başka çocukların adı ve fotoğrafı veliye ve sporcuya hiçbir yerde verilmez.

const SCORE_MIN = 40; const SCORE_MAX = 99;
const SCORE_SETS = ['football' => ['Hız', 'Teknik', 'Pas', 'Şut', 'Savunma', 'Disiplin'], 'basketball' => ['Hız', 'Top sürme', 'Şut', 'Pas', 'Savunma', 'Disiplin'], 'volleyball' => ['Servis', 'Pas', 'Smaç', 'Blok', 'Çeviklik', 'Disiplin'], 'handball' => ['Hız', 'Teknik', 'Pas', 'Şut', 'Savunma', 'Disiplin'],
    'swimming' => ['Hız', 'Dayanıklılık', 'Stil', 'Çıkış', 'Dönüş', 'Disiplin'], 'tennis' => ['Servis', 'Forehand', 'Backhand', 'File oyunu', 'Çeviklik', 'Disiplin'], 'gymnastics' => ['Esneklik', 'Kuvvet', 'Denge', 'Teknik', 'Koordinasyon', 'Disiplin'], 'archery' => ['İsabet', 'Duruş', 'Nefes', 'Kuvvet', 'Odaklanma', 'Disiplin']];
function score_set(string $sport): array { return SCORE_SETS[$sport] ?? ['Hız', 'Kuvvet', 'Dayanıklılık', 'Teknik', 'Çeviklik', 'Disiplin']; }
function overall(array $s): ?int { return $s ? (int)round(array_sum($s) / count($s)) : null; }
/** Spor sezonu eylülde başlar. */
function season_start(?string $day = null): string { $t = strtotime($day ?? date('Y-m-d')); return ((int)date('n', $t) >= 9 ? date('Y', $t) : (int)date('Y', $t) - 1) . '-09-01'; }

// ---- Oyuncu kartı ---------------------------------------------------------------------

function card_data(array $u, array $a): array {
    $sport = group_sport($u, (int)$a['group_id']); $set = score_set($sport['key']);
    $rows = q('SELECT period,scores,note,updated_at FROM player_scores WHERE club_id=? AND athlete_id=? ORDER BY period', [$u['club_id'], $a['id']])->fetchAll(); $hist = [];
    foreach ($rows as $r) { $s = array_map('intval', array_intersect_key(json_decode($r['scores'], true) ?: [], array_flip($set))); if ($s) $hist[] = ['period' => $r['period'], 'overall' => overall($s), 'scores' => $s]; }
    $now = end($hist) ?: null; $old = count($hist) > 1 ? $hist[count($hist) - 2] : null;
    return ['athlete' => ['id' => (int)$a['id'], 'full_name' => $a['full_name'], 'jersey_no' => $a['jersey_no'], 'position' => sport_position($sport['positions'], $a['position']), 'photo_v' => photo_version($a['photo_path']), 'birth_year' => (int)substr($a['birth_date'], 0, 4)],
        'group_name' => club_row($u, 'club_groups', (int)$a['group_id'])['name'], 'sport' => $sport['key'], 'set' => $set, 'min' => SCORE_MIN, 'max' => SCORE_MAX, 'period' => $now['period'] ?? null, 'overall' => $now['overall'] ?? null, 'overall_before' => $old['overall'] ?? null,
        'scores' => array_map(fn($k) => ['name' => $k, 'value' => $now['scores'][$k] ?? null, 'before' => $old['scores'][$k] ?? null], $set), 'history' => array_map(fn($h) => ['period' => $h['period'], 'overall' => $h['overall']], array_slice($hist, -12))];
}
function r_card(array $u, array $qy): array {
    $a = athlete_for($u, (int)($qy['athlete_id'] ?? 0)); $p = date('Y-m'); $out = card_data($u, $a) + ['badges' => badges($u, $a), 'points' => league_points($u, [(int)$a['id']], season_start(), date('Y-m-d'))[(int)$a['id']]];
    if (!is_family($u)) { $r = q('SELECT scores,note FROM player_scores WHERE club_id=? AND athlete_id=? AND period=?', [$u['club_id'], $a['id'], $p])->fetch(); $out['this_month'] = ['period' => $p, 'note' => $r['note'] ?? '', 'done' => $r ? 1 : 0]; }
    return $out;
}
/** Hocanın grubundaki çocuklar; bu ay puanı verilenler işaretli. */
function r_cards(array $u, array $qy): array {
    need_role($u, 'admin', 'coach'); $args = [$u['club_id']]; $sql = group_filter_sql($u, 'a.group_id', $args); if (!empty($qy['group_id'])) { $sql .= ' AND a.group_id=?'; $args[] = (int)$qy['group_id']; }
    $rows = []; foreach (q("SELECT a.* FROM athletes a WHERE a.club_id=? AND a.is_active=1 AND a.deleted_at IS NULL$sql ORDER BY a.full_name", $args)->fetchAll() as $a) { $c = card_data($u, $a); $rows[] = $c['athlete'] + ['group_id' => (int)$a['group_id'], 'group_name' => $c['group_name'], 'overall' => $c['overall'], 'done' => $c['period'] === date('Y-m') ? 1 : 0]; }
    return ['rows' => $rows, 'period' => date('Y-m')];
}
function r_card_save(array $u, array $b): array {
    need_role($u, 'admin', 'coach'); $a = athlete_for($u, (int)($b['athlete_id'] ?? 0)); $set = score_set(group_sport($u, (int)$a['group_id'])['key']); $s = [];
    foreach ($set as $k) { $v = $b['scores'][$k] ?? null; if ($v === null || $v === '') fail("$k puanını verin."); $v = (int)$v; if ($v < SCORE_MIN || $v > SCORE_MAX) fail('Puanlar ' . SCORE_MIN . ' ile ' . SCORE_MAX . ' arasında olmalı.'); $s[$k] = $v; }
    $note = str_field($b, 'note', 500, false); $p = date('Y-m');
    $ilk = tx(function () use ($u, $a, $s, $note, $p) {
        $ilk = !q('DELETE FROM player_scores WHERE club_id=? AND athlete_id=? AND period=?', [$u['club_id'], $a['id'], $p])->rowCount();
        q('INSERT INTO player_scores(club_id,athlete_id,period,scores,note,created_by,updated_at) VALUES(?,?,?,?,?,?,?)', [$u['club_id'], $a['id'], $p, json_encode($s, JSON_UNESCAPED_UNICODE), $note, $u['id'], now()]);
        return $ilk;
    });
    if ($ilk) notify($u, [$a['parent_user_id'], $a['parent2_user_id'], $a['user_id']], 'card', 'Oyuncu kartı yenilendi', "{$a['full_name']} · genel puan " . overall($s), (int)$a['id']);
    audit($u, 'card.save', 'athlete', (int)$a['id']);
    return r_card($u, ['athlete_id' => $a['id']]);
}

// ---- Puan, rozet, lig -----------------------------------------------------------------

const POINT_PRESENT = 10; const POINT_LATE = 7; const POINT_MATCH = 15;
/** Çocukların aralıktaki lig puanı: idman, kadroda olunan maç ve onaylanan evde görev. */
function league_points(array $u, array $ids, string $from, string $to): array {
    $out = array_fill_keys($ids, 0); if (!$ids) return []; $in = implode(',', array_fill(0, count($ids), '?')); $c = $u['club_id'];
    foreach (q("SELECT x.athlete_id id,SUM(CASE x.status WHEN 'present' THEN " . POINT_PRESENT . " WHEN 'late' THEN " . POINT_LATE . " ELSE 0 END) p FROM attendance x JOIN trainings t ON t.club_id=x.club_id AND t.id=x.training_id WHERE x.club_id=? AND t.training_date BETWEEN ? AND ? AND " . DONE_SQL . " AND x.athlete_id IN ($in) GROUP BY x.athlete_id", [$c, $from, $to, ...$ids])->fetchAll() as $r) $out[(int)$r['id']] += (int)$r['p'];
    foreach (q("SELECT s.athlete_id id,COUNT(*) n FROM match_squad s JOIN club_matches m ON m.club_id=s.club_id AND m.id=s.match_id WHERE s.club_id=? AND m.status='played' AND m.match_date BETWEEN ? AND ? AND s.athlete_id IN ($in) GROUP BY s.athlete_id", [$c, $from, $to, ...$ids])->fetchAll() as $r) $out[(int)$r['id']] += POINT_MATCH * (int)$r['n'];
    foreach (q("SELECT v.athlete_id id,SUM(v.points) p FROM task_videos v WHERE v.club_id=? AND v.status='ok' AND v.created_at BETWEEN ? AND ? AND v.athlete_id IN ($in) GROUP BY v.athlete_id", [$c, "$from 00:00:00", "$to 23:59:59", ...$ids])->fetchAll() as $r) $out[(int)$r['id']] += (int)$r['p'];
    return $out;
}
function athlete_tally(array $u, array $a, string $from, string $to): array {
    $c = $u['club_id']; $id = $a['id'];
    $rows = q('SELECT t.training_date d,t.duration_minutes dk,x.status s FROM attendance x JOIN trainings t ON t.club_id=x.club_id AND t.id=x.training_id WHERE x.club_id=? AND x.athlete_id=? AND t.training_date BETWEEN ? AND ? AND ' . DONE_SQL . ' ORDER BY t.training_date,t.start_time,t.id', [$c, $id, $from, $to])->fetchAll();
    $o = ['total' => count($rows), 'came' => 0, 'minutes' => 0, 'best_streak' => 0, 'months' => [], 'full_month' => null]; $seri = 0;
    foreach ($rows as $r) { $ay = substr($r['d'], 0, 7); $o['months'][$ay] ??= [0, 0]; $o['months'][$ay][0]++; if (came($r['s'])) { $o['came']++; $o['minutes'] += (int)$r['dk']; $o['months'][$ay][1]++; $o['best_streak'] = max($o['best_streak'], ++$seri); } else $seri = 0; }
    foreach ($o['months'] as $ay => [$n, $g]) if ($n >= 4 && $n === $g && $ay < date('Y-m')) $o['full_month'] = $ay;
    $m = q("SELECT COUNT(*) n,COALESCE(SUM(s.points),0) p FROM match_squad s JOIN club_matches m ON m.club_id=s.club_id AND m.id=s.match_id WHERE s.club_id=? AND s.athlete_id=? AND m.status='played' AND m.match_date BETWEEN ? AND ?", [$c, $id, $from, $to])->fetch();
    $o['matches'] = (int)$m['n']; $o['goals'] = (int)$m['p']; $o['tasks'] = (int)q("SELECT COUNT(*) FROM task_videos WHERE club_id=? AND athlete_id=? AND status='ok' AND created_at BETWEEN ? AND ?", [$c, $id, "$from 00:00:00", "$to 23:59:59"])->fetchColumn();
    return $o;
}
/** Kazanılan ve sıradaki rozetler; bütün geçmişe bakar. */
function badges(array $u, array $a): array {
    $t = athlete_tally($u, $a, '2000-01-01', date('Y-m-d')); $out = [];
    $ekle = function (string $key, string $name, int $now, array $steps, string $unit) use (&$out) { foreach ($steps as $s) { $out[] = ['key' => $key, 'name' => str_replace('#', (string)$s, $name), 'now' => min($now, $s), 'goal' => $s, 'unit' => $unit, 'won' => $now >= $s ? 1 : 0]; if ($now < $s) break; } };
    $ekle('training', '# idman', $t['came'], [10, 25, 50, 100, 200], 'idman'); $ekle('streak', 'Üst üste # idman', $t['best_streak'], [5, 10, 20, 40], 'idman'); $ekle('match', '# maç', $t['matches'], [1, 10, 25, 50], 'maç'); $ekle('task', '# evde görev', $t['tasks'], [1, 5, 15, 30], 'görev');
    $out[] = ['key' => 'full', 'name' => 'Hiç kaçırmadığı ay', 'now' => $t['full_month'] ? 1 : 0, 'goal' => 1, 'unit' => 'ay', 'won' => $t['full_month'] ? 1 : 0];
    return $out;
}
/** Grup sıralaması. Hoca ve yönetici adları görür; veli ve sporcu yalnız kendi çocuğunun yerini, diğerlerinin adsız puanını. */
function r_league(array $u, array $qy): array {
    $p = period_field($qy, 'period', date('Y-m')); $season = !empty($qy['season']); $from = $season ? season_start() : "$p-01"; $to = $season ? date('Y-m-d') : date('Y-m-t', strtotime("$p-01")); $mine = null;
    if (is_family($u)) { $a = athlete_for($u, (int)($qy['athlete_id'] ?? 0)); $group = (int)$a['group_id']; $mine = (int)$a['id']; } else { need_role($u, 'admin', 'coach'); $group = (int)($qy['group_id'] ?? 0); club_row($u, 'club_groups', $group); need_group($u, $group); }
    $rows = q('SELECT id,full_name,photo_path FROM athletes WHERE club_id=? AND group_id=? AND is_active=1 AND deleted_at IS NULL', [$u['club_id'], $group])->fetchAll(); $pts = league_points($u, array_map('intval', array_column($rows, 'id')), $from, $to);
    usort($rows, fn($x, $y) => [$pts[(int)$y['id']], $x['full_name']] <=> [$pts[(int)$x['id']], $y['full_name']]); $out = []; $rank = 0; $last = null;
    foreach ($rows as $i => $r) {
        $id = (int)$r['id']; if ($pts[$id] !== $last) { $rank = $i + 1; $last = $pts[$id]; }
        $row = ['rank' => $rank, 'points' => $pts[$id], 'mine' => $id === $mine ? 1 : 0];
        if ($mine === null || $id === $mine) $row += ['id' => $id, 'full_name' => $r['full_name'], 'photo_v' => photo_version($r['photo_path'])];
        $out[] = $row;
    }
    // Eşit puanda adı okunan sıra, adsız satırların yerinden çocuğu ele vermesin: kendi çocuğu önce yazılır.
    if ($mine !== null) usort($out, fn($x, $y) => [$x['rank'], $y['mine']] <=> [$y['rank'], $x['mine']]);
    return ['period' => $p, 'season' => $season ? 1 : 0, 'group_id' => $group, 'group_name' => club_row($u, 'club_groups', $group)['name'], 'rows' => $out, 'rules' => ['present' => POINT_PRESENT, 'late' => POINT_LATE, 'match' => POINT_MATCH]];
}

// ---- Evde görevler ----------------------------------------------------------------------

const VIDEO_MAX = 60 * 1024 * 1024; const VIDEO_CHUNK = 1024 * 1024; const VIDEO_DAYS = 14; const VIDEO_CLUB_MAX = 1536 * 1024 * 1024;
function r_tasks(array $u, array $qy): array {
    $c = $u['club_id'];
    if (is_family($u)) {
        $a = athlete_for($u, (int)($qy['athlete_id'] ?? 0));
        $rows = q("SELECT t.id,t.title,t.detail,t.link,t.points,t.due_date,v.id video_id,v.status,v.reply,CASE WHEN v.file_path IS NULL THEN 0 ELSE 1 END has_video FROM home_tasks t LEFT JOIN task_videos v ON v.club_id=t.club_id AND v.task_id=t.id AND v.athlete_id=? AND v.status<>'loading'
                   WHERE t.club_id=? AND t.group_id=? AND t.deleted_at IS NULL AND t.due_date>=? ORDER BY t.due_date DESC,t.id DESC LIMIT 60", [$a['id'], $c, $a['group_id'], date('Y-m-d', strtotime('-60 days'))])->fetchAll();
        foreach ($rows as &$r) $r['open'] = $r['due_date'] >= date('Y-m-d') && $r['status'] !== 'ok' ? 1 : 0;
        return ['rows' => $rows, 'max_mb' => VIDEO_MAX / 1048576, 'days' => VIDEO_DAYS, 'chunk' => VIDEO_CHUNK];
    }
    need_role($u, 'admin', 'coach'); $args = [$c]; $view = group_filter_sql($u, 't.group_id', $args);
    return ['rows' => q("SELECT t.id,t.group_id,g.name group_name,t.title,t.detail,t.link,t.points,t.due_date,(SELECT COUNT(*) FROM task_videos v WHERE v.club_id=t.club_id AND v.task_id=t.id AND v.status='sent') waiting,(SELECT COUNT(*) FROM task_videos v WHERE v.club_id=t.club_id AND v.task_id=t.id AND v.status='ok') done,
        (SELECT COUNT(*) FROM athletes a WHERE a.club_id=t.club_id AND a.group_id=t.group_id AND a.is_active=1 AND a.deleted_at IS NULL) athletes FROM home_tasks t JOIN club_groups g ON g.club_id=t.club_id AND g.id=t.group_id WHERE t.club_id=? AND t.deleted_at IS NULL$view ORDER BY t.due_date DESC,t.id DESC LIMIT 100", $args)->fetchAll(), 'days' => VIDEO_DAYS];
}
function r_task_save(array $u, array $b): array {
    need_role($u, 'admin', 'coach'); $g = (int)($b['group_id'] ?? 0); club_row($u, 'club_groups', $g); need_group($u, $g); $title = str_field($b, 'title', 120); $detail = str_field($b, 'detail', 600, false); $link = str_field($b, 'link', 300, false);
    if ($link !== '' && !preg_match('#^https://[^\s"<>]+$#', $link)) fail('Video bağlantısı https:// ile başlamalı.');
    $pts = (int)($b['points'] ?? 20); if ($pts < 5 || $pts > 50) fail('Görev puanı 5 ile 50 arasında olmalı.'); $due = date_field($b, 'due_date'); $id = (int)($b['id'] ?? 0);
    if ($id) { $t = club_row($u, 'home_tasks', $id); need_group($u, (int)$t['group_id']); if ((int)$t['group_id'] !== $g) fail('Görevin grubu değiştirilemez.'); q('UPDATE home_tasks SET title=?,detail=?,link=?,points=?,due_date=? WHERE club_id=? AND id=?', [$title, $detail, $link, $pts, $due, $u['club_id'], $id]); }
    else {
        if ($due < date('Y-m-d')) fail('Son gün bugünden önce olamaz.');
        q('INSERT INTO home_tasks(club_id,group_id,title,detail,link,points,due_date,created_by,created_at) VALUES(?,?,?,?,?,?,?,?,?)', [$u['club_id'], $g, $title, $detail, $link, $pts, $due, $u['id'], now()]); $id = (int)App::$pdo->lastInsertId();
        notify($u, group_parents($u, $g), 'task', 'Yeni evde görev: ' . $title, 'Son gün: ' . tr_date($due) . " · $pts puan", $id);
    }
    audit($u, 'task.save', 'task', $id); return ['id' => $id];
}
function r_task_delete(array $u, array $b): array {
    need_role($u, 'admin', 'coach'); $t = club_row($u, 'home_tasks', (int)($b['id'] ?? 0)); need_group($u, (int)$t['group_id']);
    q('UPDATE home_tasks SET deleted_at=? WHERE club_id=? AND id=?', [now(), $u['club_id'], $t['id']]);
    foreach (q('SELECT * FROM task_videos WHERE club_id=? AND task_id=? AND file_path IS NOT NULL', [$u['club_id'], $t['id']])->fetchAll() as $v) video_drop($v);
    audit($u, 'task.delete', 'task', (int)$t['id']); return ['ok' => true];
}
function video_file(string $rel): string { if (!preg_match('#^\d+/[a-f0-9]{32}\.mp4$#', $rel)) throw new LogicException('video'); return upload_dir() . '/' . $rel; }
function video_drop(array $v): void { if ($v['file_path']) @unlink(video_file($v['file_path'])); q('UPDATE task_videos SET file_path=NULL WHERE club_id=? AND id=?', [$v['club_id'], $v['id']]); }
/** Yükleme 1 MB'lık parçalarla gider; paylaşımlı sunucunun dosya sınırına takılmaz ve kopunca kaldığı yerden sürer. */
function r_task_upload(array $u, array $b): array {
    if (!is_family($u)) fail(Msg::FORBIDDEN, 403); $a = athlete_for($u, (int)($b['athlete_id'] ?? 0)); $t = club_row($u, 'home_tasks', (int)($b['task_id'] ?? 0)); $c = $u['club_id'];
    if ((int)$t['group_id'] !== (int)$a['group_id'] || $t['deleted_at']) fail(Msg::NOT_FOUND, 404); if ($t['due_date'] < date('Y-m-d')) fail('Bu görevin süresi doldu.');
    $v = q('SELECT * FROM task_videos WHERE club_id=? AND task_id=? AND athlete_id=?', [$c, $t['id'], $a['id']])->fetch(); $size = (int)($b['size'] ?? 0); $at = (int)($b['offset'] ?? 0);
    if ($v && $v['status'] === 'ok') fail('Bu görev onaylanmış.', 409); if ($size < 1000 || $size > VIDEO_MAX) fail('Video en fazla ' . VIDEO_MAX / 1048576 . ' MB olabilir. Daha kısa çekin.');
    if ($at === 0) {
        if (!(int)($b['consent'] ?? 0)) fail('Videonun hocaya gönderilmesini onaylayın.');
        if ((int)q('SELECT COALESCE(SUM(size_bytes),0) FROM task_videos WHERE club_id=? AND file_path IS NOT NULL', [$c])->fetchColumn() + $size > VIDEO_CLUB_MAX) fail('Kulübün video alanı dolu. Hocanız görevleri değerlendirince yer açılır.', 409);
        if ($v) { video_drop($v); q('DELETE FROM task_videos WHERE club_id=? AND id=?', [$c, $v['id']]); }
        $dir = upload_dir() . "/$c"; if (!is_dir($dir) && !@mkdir($dir, 0750, true)) fail('Video kaydedilemedi.', 500);
        q("INSERT INTO task_videos(club_id,task_id,athlete_id,file_path,size_bytes,status,sent_by,created_at) VALUES(?,?,?,?,?,'loading',?,?)", [$c, $t['id'], $a['id'], "$c/" . bin2hex(random_bytes(16)) . '.mp4', $size, $u['id'], now()]);
        $v = club_row($u, 'task_videos', (int)App::$pdo->lastInsertId());
    }
    if (!$v || $v['status'] !== 'loading' || (int)$v['size_bytes'] !== $size) fail('Yükleme baştan başlamalı.', 409);
    $raw = base64_decode((string)($b['data'] ?? ''), true); if ($raw === false || $raw === '' || strlen($raw) > VIDEO_CHUNK) fail('Video okunamadı.');
    // Telefon kameralarının MP4 ve MOV dosyaları bu imzayla başlar.
    if ($at === 0 && substr($raw, 4, 4) !== 'ftyp') { video_drop($v); q('DELETE FROM task_videos WHERE club_id=? AND id=?', [$c, $v['id']]); fail('Yalnız telefon kamerasıyla çekilmiş video yüklenebilir.'); }
    $f = video_file($v['file_path']); clearstatcache(true, $f); $have = is_file($f) ? filesize($f) : 0;
    if ($at > $have || $at + strlen($raw) > $size) fail('Yükleme baştan başlamalı.', 409);
    if ($at + strlen($raw) > $have) { $h = @fopen($f, 'c'); if (!$h) fail('Video kaydedilemedi.', 500); flock($h, LOCK_EX); fseek($h, $at); $yazilan = fwrite($h, $raw); fclose($h); if ($yazilan !== strlen($raw)) fail('Video kaydedilemedi.', 500); $have = $at + strlen($raw); }
    if ($have < $size) return ['next' => $have, 'done' => 0];
    q("UPDATE task_videos SET status='sent',created_at=? WHERE club_id=? AND id=?", [now(), $c, $v['id']]);
    notify($u, group_coaches($u, (int)$t['group_id']) ?: club_admins($u), 'taskvideo', 'Evde görev videosu geldi', "{$a['full_name']} · {$t['title']}", (int)$t['id']);
    return ['next' => $size, 'done' => 1];
}
function r_task_videos(array $u, array $qy): array {
    need_role($u, 'admin', 'coach'); $t = club_row($u, 'home_tasks', (int)($qy['task_id'] ?? 0)); need_group($u, (int)$t['group_id']);
    $rows = q("SELECT a.id athlete_id,a.full_name,a.photo_path,v.id,v.status,v.reply,v.created_at,CASE WHEN v.file_path IS NULL THEN 0 ELSE 1 END has_video FROM athletes a LEFT JOIN task_videos v ON v.club_id=a.club_id AND v.athlete_id=a.id AND v.task_id=? AND v.status<>'loading'
               WHERE a.club_id=? AND a.deleted_at IS NULL AND ((a.group_id=? AND a.is_active=1) OR v.id IS NOT NULL) ORDER BY CASE v.status WHEN 'sent' THEN 0 WHEN 'redo' THEN 1 WHEN 'ok' THEN 2 ELSE 3 END,a.full_name", [$t['id'], $u['club_id'], $t['group_id']])->fetchAll();
    foreach ($rows as &$r) { $r['photo_v'] = photo_version($r['photo_path']); unset($r['photo_path']); }
    return ['task' => array_intersect_key($t, array_flip(['id', 'group_id', 'title', 'detail', 'link', 'points', 'due_date'])), 'rows' => $rows];
}
function r_task_review(array $u, array $b): array {
    need_role($u, 'admin', 'coach'); $v = club_row($u, 'task_videos', (int)($b['id'] ?? 0)); $t = club_row($u, 'home_tasks', (int)$v['task_id']); need_group($u, (int)$t['group_id']); if (!in_array($v['status'], ['sent', 'ok', 'redo'], true)) fail(Msg::NOT_FOUND, 404);
    $ok = !empty($b['ok']); $reply = str_field($b, 'reply', 300, false);
    q('UPDATE task_videos SET status=?,reply=?,points=?,reviewed_at=? WHERE club_id=? AND id=?', [$ok ? 'ok' : 'redo', $reply, $ok ? $t['points'] : 0, now(), $u['club_id'], $v['id']]); $a = club_row($u, 'athletes', (int)$v['athlete_id']);
    notify($u, [$a['parent_user_id'], $a['parent2_user_id'], $a['user_id']], 'task', $ok ? "Görev onaylandı, {$t['points']} puan" : 'Görev için yeniden video isteniyor', trim("{$a['full_name']} · {$t['title']}" . ($reply === '' ? '' : " · $reply")), (int)$t['id']);
    audit($u, 'task.review', 'athlete', (int)$a['id']); return r_task_videos($u, ['task_id' => $t['id']]);
}
/** Videoyu izleme bağlantısı: on dakika geçerli, yalnız yetkili kişiye verilir. */
function r_task_video_link(array $u, array $qy): array {
    $v = club_row($u, 'task_videos', (int)($qy['id'] ?? 0)); if (is_family($u)) athlete_for($u, (int)$v['athlete_id']); else { need_role($u, 'admin', 'coach'); need_group($u, (int)club_row($u, 'home_tasks', (int)$v['task_id'])['group_id']); }
    if (!$v['file_path'] || $v['status'] === 'loading') fail('Videonun saklama süresi dolmuş.', 404);
    $t = bin2hex(random_bytes(24)); q('DELETE FROM media_links WHERE expires_at<?', [now()]); q('INSERT INTO media_links(token_hash,club_id,video_id,expires_at) VALUES(?,?,?,?)', [hash('sha256', $t), $u['club_id'], $v['id'], date('Y-m-d H:i:s', time() + 600)]);
    return ['token' => $t];
}
function r_media(array $qy): array {
    $v = q('SELECT v.file_path FROM media_links l JOIN task_videos v ON v.club_id=l.club_id AND v.id=l.video_id WHERE l.token_hash=? AND l.expires_at>?', [hash('sha256', (string)($qy['t'] ?? '')), now()])->fetchColumn();
    if (!$v || !is_file(video_file($v))) fail('Bağlantının süresi doldu. Uygulamadan yeniden açın.', 404);
    return ['__file' => video_file($v), '__type' => 'video/mp4'];
}

// ---- Gelişim mektubu ve sezon filmi -------------------------------------------------------

/** Bir ayın mektubu: yoklama, maç, kart, görev ve hocanın notundan yazılır. Veri yoksa boş döner. */
function r_letter(array $u, array $qy): array {
    $a = athlete_for($u, (int)($qy['athlete_id'] ?? 0)); $p = period_field($qy, 'period', date('Y-m', strtotime('first day of last month'))); if ($p > date('Y-m')) fail('Gelecek ay seçilemez.');
    $from = "$p-01"; $to = date('Y-m-t', strtotime($from)); $once = date('Y-m', strtotime("$from -1 month")); $t = athlete_tally($u, $a, $from, $to); $e = athlete_tally($u, $a, "$once-01", date('Y-m-t', strtotime("$once-01"))); $ad = explode(' ', $a['full_name'])[0]; $s = []; $sport = group_sport($u, (int)$a['group_id']);
    $oran = fn(array $x) => $x['total'] ? (int)round(100 * $x['came'] / $x['total']) : null; $o = $oran($t); $oe = $oran($e);
    if ($t['total']) {
        $s[] = $t['came'] === $t['total'] && $t['total'] > 1 ? "$ad bu ay {$t['total']} idmanın hepsindeydi, hiçbirini kaçırmadı." : "$ad bu ay {$t['total']} idmanın {$t['came']} tanesine geldi, katılımı %$o oldu.";
        if ($oe !== null && $o - $oe >= 10) $s[] = "Geçen ay bu oran %$oe idi, belirgin bir artış var."; elseif ($oe !== null && $oe - $o >= 10) $s[] = "Geçen ay bu oran %$oe idi. Düzenli geldiği dönemlerde ilerlemesi hızlanıyor.";
        if ($t['minutes'] >= 60) $s[] = 'Toplam ' . intdiv($t['minutes'], 60) . ' saat ' . ($t['minutes'] % 60 ? $t['minutes'] % 60 . ' dakika ' : '') . 'çalıştı.';
    }
    if ($t['matches']) $s[] = ($sport['team'] ? "{$t['matches']} maçta kadrodaydı" . ($t['goals'] ? " ve {$t['goals']} {$sport['player_score_label']} attı" : '') : "{$t['matches']} " . mb_strtolower($sport['event_label']) . ' etkinliğine katıldı') . '.';
    $set = score_set($sport['key']); $k = fn($r) => $r ? array_intersect_key(json_decode($r['scores'], true) ?: [], array_flip($set)) : []; $row = q('SELECT scores,note FROM player_scores WHERE club_id=? AND athlete_id=? AND period=?', [$u['club_id'], $a['id'], $p])->fetch(); $prev = $k(q('SELECT scores FROM player_scores WHERE club_id=? AND athlete_id=? AND period<? ORDER BY period DESC LIMIT 1', [$u['club_id'], $a['id'], $p])->fetch()); $now = $k($row); $art = [];
    foreach ($now as $n => $v) if (isset($prev[$n]) && $v > $prev[$n]) $art[$n] = $v - $prev[$n]; arsort($art);
    if ($art) $s[] = 'Oyuncu kartında en çok ' . implode(' ve ', array_map(fn($n) => mb_strtolower(strtr($n, ['İ' => 'i', 'I' => 'ı'])) . " ({$prev[$n]} iken {$now[$n]})", array_slice(array_keys($art), 0, 2))) . ' gelişti.'; elseif ($now) { arsort($now); $s[] = 'En güçlü yönü ' . mb_strtolower(strtr((string)array_key_first($now), ['İ' => 'i', 'I' => 'ı'])) . ' olarak öne çıkıyor.'; }
    if ($t['tasks']) $s[] = "Evde {$t['tasks']} görevi tamamladı.";
    return ['athlete' => ['id' => (int)$a['id'], 'full_name' => $a['full_name'], 'photo_v' => photo_version($a['photo_path'])], 'group_name' => club_row($u, 'club_groups', (int)$a['group_id'])['name'], 'period' => $p, 'title' => tr_period($p), 'sentences' => $s, 'note' => $row['note'] ?? '', 'coaches' => group_coach_names($u, (int)$a['group_id']),
        'stats' => ['came' => $t['came'], 'total' => $t['total'], 'rate' => $o, 'matches' => $t['matches'], 'tasks' => $t['tasks'], 'points' => league_points($u, [(int)$a['id']], $from, $to)[(int)$a['id']], 'overall' => overall($now)]];
}
/** Ay değişince bir kez: geçen ay en az bir idmana gelen çocukların velilerine mektubun hazır olduğu yazılır. Aynı gün eski videolar silinir. */
function player_tick(int $clubId): void {
    video_purge($clubId);
    $gecen = date('Y-m', strtotime('first day of last month')); $ilk = q('SELECT letter_period FROM clubs WHERE id=?', [$clubId])->fetchColumn();
    if ($ilk === $gecen) return;
    if (!q('UPDATE clubs SET letter_period=? WHERE id=? AND (letter_period IS NULL OR letter_period<>?)', [$gecen, $clubId, $gecen])->rowCount() || $ilk === null) return;
    $sys = ['club_id' => $clubId, 'id' => null];
    foreach (q("SELECT DISTINCT a.id,a.full_name,a.parent_user_id,a.parent2_user_id FROM athletes a JOIN attendance x ON x.club_id=a.club_id AND x.athlete_id=a.id JOIN trainings t ON t.club_id=x.club_id AND t.id=x.training_id WHERE a.club_id=? AND a.is_active=1 AND a.deleted_at IS NULL AND x.status IN ('present','late') AND t.training_date BETWEEN ? AND ? AND " . DONE_SQL, [$clubId, "$gecen-01", date('Y-m-t', strtotime("$gecen-01"))])->fetchAll() as $a)
        notify($sys, [$a['parent_user_id'], $a['parent2_user_id']], 'letter', 'Gelişim mektubu hazır', $a['full_name'] . ' · ' . tr_period($gecen), (int)$a['id']);
}
function video_purge(int $clubId): void { foreach (q("SELECT * FROM task_videos WHERE club_id=? AND file_path IS NOT NULL AND created_at<?", [$clubId, date('Y-m-d H:i:s', strtotime('-' . VIDEO_DAYS . ' days'))])->fetchAll() as $v) video_drop($v); }
/** Sezonun özeti; uygulama bunu sahne sahne oynatır. */
function r_season(array $u, array $qy): array {
    $a = athlete_for($u, (int)($qy['athlete_id'] ?? 0)); $from = season_start(); $to = date('Y-m-d'); $t = athlete_tally($u, $a, $from, $to); $c = card_data($u, $a); $best = null;
    foreach ($t['months'] as $ay => [$n, $g]) if (!$best || $g > $best['came']) $best = ['period' => $ay, 'title' => tr_period($ay), 'came' => $g];
    $ilk = q("SELECT MIN(t.training_date) FROM attendance x JOIN trainings t ON t.club_id=x.club_id AND t.id=x.training_id WHERE x.club_id=? AND x.athlete_id=? AND x.status IN ('present','late') AND t.training_date>=? AND " . DONE_SQL, [$u['club_id'], $a['id'], $from])->fetchColumn(); $sport = group_sport($u, (int)$a['group_id']);
    $ev = array_values(array_filter($c['history'], fn($h) => $h['period'] >= substr($from, 0, 7)));
    return ['athlete' => $c['athlete'], 'group_name' => $c['group_name'], 'sport' => $sport['key'], 'team' => $sport['team'] ? 1 : 0, 'goal_label' => $sport['player_score_label'] ?? '', 'event_label' => mb_strtolower($sport['event_label']), 'season' => substr($from, 0, 4) . '-' . ((int)substr($from, 0, 4) + 1), 'first' => $ilk ? tr_date($ilk) : null, 'total' => $t['total'], 'came' => $t['came'], 'hours' => (int)round($t['minutes'] / 60), 'best' => $best, 'streak' => $t['best_streak'],
        'matches' => $t['matches'], 'goals' => $t['goals'], 'tasks' => $t['tasks'], 'points' => league_points($u, [(int)$a['id']], $from, $to)[(int)$a['id']], 'overall' => $c['overall'], 'overall_first' => $ev ? $ev[0]['overall'] : null, 'badges' => array_values(array_filter(badges($u, $a), fn($b) => $b['won']))];
}
