<?php
declare(strict_types=1);
// İdman gününün çevresi: ulaştı ve teslim alındı haberi, birlikte gidelim, sınav dönemi, asistan ve hava.

function clock(string $dt): string { return substr($dt, 11, 5); }
function first_name(string $n): string { return explode(' ', trim($n))[0]; }
function parents_of(array $a): array { return array_filter([$a['parent_user_id'], $a['parent2_user_id']]); }

// ---- Ulaştı ve teslim alındı ------------------------------------------------------------

/** Yoklama o günün idmanında, idman saatlerinde alınıyorsa gelen çocuğun velisine bir kez yazar. Sonradan girilen yoklama haber göndermez. */
function arrivals_mark(array $u, array $t, array $items): void {
    if ($t['training_date'] !== date('Y-m-d') || !(int)q('SELECT arrival_notice FROM clubs WHERE id=?', [$u['club_id']])->fetchColumn()) return;
    $bas = strtotime($t['training_date'] . ' ' . $t['start_time']); if (time() < $bas - 3600 || time() > $bas + (int)$t['duration_minutes'] * 60) return;
    $yer = $t['venue_id'] ? ' · ' . club_row($u, 'venues', (int)$t['venue_id'])['name'] : '';
    foreach ($items as $it) {
        $k = [$u['club_id'], $t['id'], $it['athlete_id']]; $var = q('SELECT arrived_at FROM arrivals WHERE club_id=? AND training_id=? AND athlete_id=?', $k)->fetchColumn();
        if (came($it['status']) === (bool)$var) continue; $a = club_row($u, 'athletes', (int)$it['athlete_id']);
        if (!$var) { q('INSERT INTO arrivals(club_id,training_id,athlete_id,arrived_at) VALUES(?,?,?,?)', [...$k, now()]); notify($u, parents_of($a), 'arrival', "{$a['full_name']} idmana ulaştı", date('H:i') . $yer, (int)$a['id']); }
        else { q('DELETE FROM arrivals WHERE club_id=? AND training_id=? AND athlete_id=?', $k); notify($u, parents_of($a), 'arrival', "Düzeltme: {$a['full_name']} idmana gelmedi", 'Az önceki "ulaştı" haberi yanlış işaretlenmişti.', (int)$a['id']); }
    }
}
/** O idmanda gelenler, velileri ve teslim durumu. Birlikte gidelim'de getirecek veli belliyse o da yazar. */
function r_handover(array $u, array $qy): array {
    need_role($u, 'admin', 'coach'); $t = training_for($u, (int)($qy['training_id'] ?? 0)); $c = $u['club_id'];
    $rows = q("SELECT a.id,a.full_name,a.photo_path,a.guardian_name,a.guardian_phone,a.parent_user_id,a.parent2_user_id,r.arrived_at,r.left_at,r.left_with FROM attendance x JOIN athletes a ON a.club_id=x.club_id AND a.id=x.athlete_id LEFT JOIN arrivals r ON r.club_id=x.club_id AND r.training_id=x.training_id AND r.athlete_id=x.athlete_id
               WHERE x.club_id=? AND x.training_id=? AND x.status IN ('present','late') ORDER BY CASE WHEN r.left_at IS NULL THEN 0 ELSE 1 END,a.full_name", [$c, $t['id']])->fetchAll(); $alan = carpool_pickups($u, (int)$t['id']);
    foreach ($rows as &$r) {
        $r['people'] = array_values(array_unique([...q('SELECT full_name FROM users WHERE club_id=? AND id IN (?,?) AND is_active=1', [$c, (int)$r['parent_user_id'], (int)$r['parent2_user_id']])->fetchAll(PDO::FETCH_COLUMN), ...($r['guardian_name'] !== '' ? [$r['guardian_name']] : [])])); $r['pickup'] = $alan[(int)$r['id']] ?? null;
        foreach (['arrived_at', 'left_at'] as $k) $r[$k] = $r[$k] ? clock($r[$k]) : null; $r['photo_v'] = photo_version($r['photo_path']); unset($r['photo_path'], $r['parent_user_id'], $r['parent2_user_id']);
    }
    return ['rows' => $rows, 'today' => $t['training_date'] === date('Y-m-d') ? 1 : 0, 'training' => ['id' => (int)$t['id'], 'start_time' => $t['start_time'], 'training_date' => $t['training_date'], 'group_name' => club_row($u, 'club_groups', (int)$t['group_id'])['name']]];
}
function r_handover_save(array $u, array $b): array {
    need_role($u, 'admin', 'coach'); $t = training_for($u, (int)($b['training_id'] ?? 0)); $c = $u['club_id']; if ($t['training_date'] !== date('Y-m-d')) fail('Teslim yalnız idman günü işaretlenir.'); $ids = array_unique(array_map('intval', (array)($b['athlete_ids'] ?? []))); if (!$ids || count($ids) > 200) fail('Sporcu seçin.');
    $with = str_field($b, 'with', 100, false); $undo = !empty($b['undo']); $haber = (int)q('SELECT arrival_notice FROM clubs WHERE id=?', [$c])->fetchColumn();
    foreach ($ids as $id) {
        if (!q("SELECT 1 FROM attendance WHERE club_id=? AND training_id=? AND athlete_id=? AND status IN ('present','late')", [$c, $t['id'], $id])->fetchColumn()) fail('Yalnız idmana gelen sporcu teslim edilir.'); $a = club_row($u, 'athletes', $id); $k = [$c, $t['id'], $id];
        $r = q('SELECT left_at FROM arrivals WHERE club_id=? AND training_id=? AND athlete_id=?', $k)->fetch(); if (!$r) q('INSERT INTO arrivals(club_id,training_id,athlete_id,arrived_at) VALUES(?,?,?,?)', [...$k, now()]);
        if ($undo) { if (empty($r['left_at'])) continue; q("UPDATE arrivals SET left_at=NULL,left_with='',left_by=NULL WHERE club_id=? AND training_id=? AND athlete_id=?", $k); if ($haber) notify($u, parents_of($a), 'arrival', "Düzeltme: {$a['full_name']} henüz teslim edilmedi", 'Çocuğunuz idman alanında.', $id); continue; }
        if (!empty($r['left_at'])) continue; q('UPDATE arrivals SET left_at=?,left_with=?,left_by=? WHERE club_id=? AND training_id=? AND athlete_id=?', [now(), $with, $u['id'], ...$k]);
        if ($haber) notify($u, parents_of($a), 'arrival', "{$a['full_name']} teslim edildi", date('H:i') . ($with === '' ? '' : " · Teslim alan: $with"), $id);
    }
    audit($u, 'handover.save', 'training', (int)$t['id']); return r_handover($u, ['training_id' => $t['id']]);
}
/** Velinin kartında bugünkü durum. */
function arrival_today(array $u, int $athlete): ?array {
    $r = q('SELECT r.arrived_at,r.left_at,r.left_with FROM arrivals r JOIN trainings t ON t.club_id=r.club_id AND t.id=r.training_id WHERE r.club_id=? AND r.athlete_id=? AND t.training_date=? ORDER BY r.arrived_at DESC LIMIT 1', [$u['club_id'], $athlete, date('Y-m-d')])->fetch();
    return $r ? ['arrived' => clock($r['arrived_at']), 'left' => $r['left_at'] ? clock($r['left_at']) : null, 'with' => $r['left_with']] : null;
}
function r_daily_settings(array $u): array { need_role($u, 'admin'); return q('SELECT arrival_notice,carpool_open FROM clubs WHERE id=?', [$u['club_id']])->fetch(); }
function r_daily_settings_save(array $u, array $b): array {
    need_role($u, 'admin'); foreach (['arrival_notice', 'carpool_open'] as $k) if (array_key_exists($k, $b)) q("UPDATE clubs SET $k=? WHERE id=?", [empty($b[$k]) ? 0 : 1, $u['club_id']]);
    audit($u, 'daily.settings', 'club', $u['club_id']); return r_daily_settings($u);
}

// ---- Birlikte gidelim ---------------------------------------------------------------------

function carpool_on(array $u): bool { return (bool)(int)q('SELECT carpool_open FROM clubs WHERE id=?', [$u['club_id']])->fetchColumn(); }
function need_carpool(array $u): void { need_role($u, 'parent'); if (!carpool_on($u)) fail('Kulübünüz bu özelliği açmamış.', 403); }
/** Gruptaki çocuklar. Gruptan ayrılan, pasif olan ya da velisi değişen çocuk kendiliğinden düşer. */
function carpool_kids(array $u, array $p): array {
    return q('SELECT m.athlete_id,m.user_id,a.full_name,w.full_name parent,w.phone FROM carpool_members m JOIN athletes a ON a.club_id=m.club_id AND a.id=m.athlete_id JOIN users w ON w.club_id=m.club_id AND w.id=m.user_id
              WHERE m.club_id=? AND m.carpool_id=? AND a.group_id=? AND a.is_active=1 AND a.deleted_at IS NULL AND w.is_active=1 AND (a.parent_user_id=m.user_id OR a.parent2_user_id=m.user_id) ORDER BY m.joined_at,a.full_name', [$u['club_id'], $p['id'], $p['group_id']])->fetchAll();
}
/** Kullanıcının üyesi olduğu yol grubu; değilse bulunamadı. */
function carpool_mine(array $u, int $id): array { $p = club_row($u, 'carpools', $id); foreach (carpool_kids($u, $p) as $k) if ((int)$k['user_id'] === $u['id']) return $p; fail(Msg::NOT_FOUND, 404); }
function carpool_view(array $u, array $p): array {
    $c = $u['club_id']; $kids = carpool_kids($u, $p); $ad = []; foreach ($kids as $k) $ad[(int)$k['user_id']] = $k['parent'];
    $tr = q("SELECT t.id,t.training_date,t.start_time,t.duration_minutes,v.name venue_name FROM trainings t LEFT JOIN venues v ON v.club_id=t.club_id AND v.id=t.venue_id WHERE t.club_id=? AND t.group_id=? AND t.status='scheduled' AND t.training_date BETWEEN ? AND ? ORDER BY t.training_date,t.start_time LIMIT 12", [$c, $p['group_id'], date('Y-m-d'), date('Y-m-d', strtotime('+21 days'))])->fetchAll();
    foreach ($tr as &$t) {
        $ride = q('SELECT direction,driver_user_id FROM carpool_rides WHERE club_id=? AND carpool_id=? AND training_id=?', [$c, $p['id'], $t['id']])->fetchAll(PDO::FETCH_KEY_PAIR); $gelmez = q("SELECT athlete_id FROM training_replies WHERE club_id=? AND training_id=? AND reply='no'", [$c, $t['id']])->fetchAll(PDO::FETCH_COLUMN);
        foreach (['go', 'back'] as $y) {
            $out = q('SELECT athlete_id FROM carpool_out WHERE club_id=? AND carpool_id=? AND training_id=? AND direction=?', [$c, $p['id'], $t['id'], $y])->fetchAll(PDO::FETCH_COLUMN); $s = (int)($ride[$y] ?? 0); if (!isset($ad[$s])) $s = 0;
            $binen = array_filter($kids, fn($k) => !in_array((int)$k['athlete_id'], array_map('intval', [...$out, ...$gelmez]), true));
            $t[$y] = ['driver' => $s ? $ad[$s] : null, 'mine' => $s === $u['id'] ? 1 : 0, 'kids' => array_values(array_map(fn($k) => first_name($k['full_name']), $binen)), 'my_kids' => array_values(array_map(fn($k) => ['id' => (int)$k['athlete_id'], 'name' => first_name($k['full_name']), 'in' => in_array($k, $binen, true) ? 1 : 0], array_filter($kids, fn($k) => (int)$k['user_id'] === $u['id'])))];
        }
    }
    $say = q('SELECT r.driver_user_id,COUNT(*) FROM carpool_rides r JOIN trainings t ON t.club_id=r.club_id AND t.id=r.training_id WHERE r.club_id=? AND r.carpool_id=? AND t.training_date BETWEEN ? AND ? GROUP BY r.driver_user_id', [$c, $p['id'], date('Y-m-d', strtotime('-60 days')), date('Y-m-d')])->fetchAll(PDO::FETCH_KEY_PAIR); $uye = [];
    foreach ($kids as $k) { $i = (int)$k['user_id']; $uye[$i] ??= ['name' => $k['parent'], 'phone' => $k['phone'], 'me' => $i === $u['id'] ? 1 : 0, 'kids' => [], 'rides' => (int)($say[$i] ?? 0), 'key' => $i]; $uye[$i]['kids'][] = first_name($k['full_name']); }
    return ['id' => (int)$p['id'], 'name' => $p['name'], 'code' => $p['code'], 'owner' => (int)$p['created_by'] === $u['id'] ? 1 : 0, 'group_name' => club_row($u, 'club_groups', (int)$p['group_id'])['name'], 'members' => array_values($uye), 'trainings' => $tr];
}
function r_carpools(array $u): array {
    need_role($u, 'parent'); if (!carpool_on($u)) return ['open' => 0, 'rows' => []];
    $ids = q('SELECT DISTINCT carpool_id FROM carpool_members WHERE club_id=? AND user_id=? ORDER BY carpool_id', [$u['club_id'], $u['id']])->fetchAll(PDO::FETCH_COLUMN); $rows = [];
    foreach ($ids as $i) { $p = club_row($u, 'carpools', (int)$i); foreach (carpool_kids($u, $p) as $k) if ((int)$k['user_id'] === $u['id']) { $rows[] = carpool_view($u, $p); break; } }
    return ['open' => 1, 'rows' => $rows];
}
function r_carpool_save(array $u, array $b): array {
    need_carpool($u); if (empty($b['consent'])) fail('Kuralları okuyup onaylayın.'); $a = athlete_for($u, (int)($b['athlete_id'] ?? 0)); if (!(int)$a['is_active']) fail('Pasif sporcu için yol grubu kurulmaz.'); $c = $u['club_id'];
    if (array_key_exists('code', $b)) {
        if (tries($key = 'carpool:' . $u['club_id'] . ':' . $u['id'], 900) >= 8) fail('Çok fazla hatalı deneme. 15 dakika sonra tekrar deneyin.', 429); $p = q('SELECT * FROM carpools WHERE club_id=? AND code=?', [$c, strtoupper(trim((string)$b['code']))])->fetch(); if (!$p) { add_try($key); fail('Davet kodu bulunamadı.', 404); }
        if ((int)$p['group_id'] !== (int)$a['group_id']) fail('Bu yol grubu başka bir takımın.'); $once = carpool_kids($u, $p); if (count($once) >= 12) fail('Yol grubu dolu.');
        if (!q('SELECT 1 FROM carpool_members WHERE club_id=? AND carpool_id=? AND athlete_id=?', [$c, $p['id'], $a['id']])->fetchColumn()) { q('INSERT INTO carpool_members(club_id,carpool_id,athlete_id,user_id,joined_at) VALUES(?,?,?,?,?)', [$c, $p['id'], $a['id'], $u['id'], now()]); notify($u, array_column($once, 'user_id'), 'carpool', "{$p['name']} grubuna katılım", q('SELECT full_name FROM users WHERE id=?', [$u['id']])->fetchColumn() . ' yol grubunuza katıldı. Tanımıyorsanız hocanıza haber verin.', (int)$p['id']); }
    } else {
        $name = str_field($b, 'name', 80); if ((int)q('SELECT COUNT(*) FROM carpools WHERE club_id=? AND created_by=?', [$c, $u['id']])->fetchColumn() >= 5) fail('En fazla 5 yol grubu kurabilirsiniz.');
        q('INSERT INTO carpools(club_id,group_id,name,code,created_by,created_at) VALUES(?,?,?,?,?,?)', [$c, $a['group_id'], $name, carpool_code(), $u['id'], now()]); q('INSERT INTO carpool_members(club_id,carpool_id,athlete_id,user_id,joined_at) VALUES(?,?,?,?,?)', [$c, App::$pdo->lastInsertId(), $a['id'], $u['id'], now()]);
    }
    return r_carpools($u);
}
function carpool_code(): string { $h = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789'; $k = ''; for ($i = 0; $i < 8; $i++) $k .= $h[random_int(0, 31)]; return $k; }
/** Ayrılma; grubu kuran ayrıca bir veliyi çıkarabilir, kod o anda yenilenir. */
function r_carpool_leave(array $u, array $b): array {
    need_carpool($u); $p = carpool_mine($u, (int)($b['id'] ?? 0)); $kim = (int)($b['member'] ?? $u['id']); $c = $u['club_id']; if ($kim !== $u['id'] && (int)$p['created_by'] !== $u['id']) fail(Msg::FORBIDDEN, 403);
    tx(function () use ($c, $p, $kim, $u) { carpool_drop($c, (int)$p['id'], $kim); if ($kim !== $u['id']) q('UPDATE carpools SET code=? WHERE club_id=? AND id=?', [carpool_code(), $c, $p['id']]); });
    if ($kim !== $u['id']) notify($u, [$kim], 'carpool', "{$p['name']} grubundan çıkarıldınız", '', (int)$p['id']);
    return r_carpools($u);
}
function carpool_drop(int $c, int $pool, int $user): void {
    q('DELETE FROM carpool_rides WHERE club_id=? AND carpool_id=? AND driver_user_id=? AND training_id IN (SELECT id FROM trainings WHERE club_id=? AND training_date>=?)', [$c, $pool, $user, $c, date('Y-m-d')]); q('DELETE FROM carpool_members WHERE club_id=? AND carpool_id=? AND user_id=?', [$c, $pool, $user]);
    $yeni = q('SELECT user_id FROM carpool_members WHERE club_id=? AND carpool_id=? ORDER BY joined_at LIMIT 1', [$c, $pool])->fetchColumn();
    if ($yeni) q('UPDATE carpools SET created_by=? WHERE club_id=? AND id=? AND created_by=?', [$yeni, $c, $pool, $user]); else foreach (['carpool_rides', 'carpool_out'] as $t) q("DELETE FROM $t WHERE club_id=? AND carpool_id=?", [$c, $pool]);
    if (!$yeni) q('DELETE FROM carpools WHERE club_id=? AND id=?', [$c, $pool]);
}
function r_carpool_ride(array $u, array $b): array {
    need_carpool($u); $p = carpool_mine($u, (int)($b['id'] ?? 0)); $t = club_row($u, 'trainings', (int)($b['training_id'] ?? 0)); $y = (string)($b['direction'] ?? ''); if (!in_array($y, ['go', 'back'], true)) fail('Yön seçin.'); $c = $u['club_id'];
    if ((int)$t['group_id'] !== (int)$p['group_id']) fail(Msg::NOT_FOUND, 404); if ($t['status'] !== 'scheduled' || $t['training_date'] < date('Y-m-d')) fail('Bu idman için değişiklik yapılamaz.', 409); $k = [$c, $p['id'], $t['id'], $y];
    $gun = tr_date($t['training_date']) . ' ' . $t['start_time'] . ($y === 'go' ? ' · gidiş' : ' · dönüş'); $uye = array_column(carpool_kids($u, $p), 'user_id'); $ben = q('SELECT full_name FROM users WHERE id=?', [$u['id']])->fetchColumn();
    if (!empty($b['athlete_id'])) {
        $a = athlete_for($u, (int)$b['athlete_id']); q('DELETE FROM carpool_out WHERE club_id=? AND carpool_id=? AND training_id=? AND direction=? AND athlete_id=?', [...$k, $a['id']]);
        if (empty($b['in'])) q('INSERT INTO carpool_out(club_id,carpool_id,training_id,direction,athlete_id) VALUES(?,?,?,?,?)', [...$k, $a['id']]);
        $s = q('SELECT driver_user_id FROM carpool_rides WHERE club_id=? AND carpool_id=? AND training_id=? AND direction=?', $k)->fetchColumn(); if ($s) notify($u, [$s], 'carpool', first_name($a['full_name']) . (empty($b['in']) ? ' bu kez sizinle gelmiyor' : ' sizinle geliyor'), $gun, (int)$p['id']);
        return r_carpools($u);
    }
    $s = (int)q('SELECT driver_user_id FROM carpool_rides WHERE club_id=? AND carpool_id=? AND training_id=? AND direction=?', $k)->fetchColumn();
    if (!empty($b['take'])) { if ($s && $s !== $u['id'] && in_array($s, array_map('intval', $uye), true)) fail('Bu yolculuğu başka bir veli üstlenmiş.', 409); if ($s === $u['id']) return r_carpools($u); q('DELETE FROM carpool_rides WHERE club_id=? AND carpool_id=? AND training_id=? AND direction=?', $k); q('INSERT INTO carpool_rides(club_id,carpool_id,training_id,direction,driver_user_id,created_at) VALUES(?,?,?,?,?,?)', [...$k, $u['id'], now()]); notify($u, $uye, 'carpool', "$ben arabayı üstlendi", $gun, (int)$p['id']); }
    else { if ($s !== $u['id']) fail('Bu yolculuk sizin üzerinizde değil.', 409); q('DELETE FROM carpool_rides WHERE club_id=? AND carpool_id=? AND training_id=? AND direction=?', $k); notify($u, $uye, 'carpool', "Araba gerekiyor: $ben götüremiyor", $gun, (int)$p['id']); }
    return r_carpools($u);
}
/** Dönüşte çocuğu alacak veli: çocuk id => ad ve telefon. Çocuk kendi velisiyle dönecekse yazılmaz. */
function carpool_pickups(array $u, int $training): array {
    if (!carpool_on($u)) return []; $out = [];
    foreach (q("SELECT p.*,r.driver_user_id FROM carpool_rides r JOIN carpools p ON p.club_id=r.club_id AND p.id=r.carpool_id WHERE r.club_id=? AND r.training_id=? AND r.direction='back'", [$u['club_id'], $training])->fetchAll() as $p) {
        $kids = carpool_kids($u, $p); $s = array_values(array_filter($kids, fn($k) => (int)$k['user_id'] === (int)$p['driver_user_id']))[0] ?? null; if (!$s) continue; $haric = array_map('intval', q("SELECT athlete_id FROM carpool_out WHERE club_id=? AND carpool_id=? AND training_id=? AND direction='back'", [$u['club_id'], $p['id'], $training])->fetchAll(PDO::FETCH_COLUMN));
        foreach ($kids as $k) if (!in_array((int)$k['athlete_id'], $haric, true)) $out[(int)$k['athlete_id']] = ['name' => $s['parent'], 'phone' => $s['phone']];
    }
    return $out;
}

// ---- Sınav dönemi ---------------------------------------------------------------------------

const EXAM_WINDOW = 7;
function exam_view(array $u, array $e): array {
    $a = club_row($u, 'athletes', (int)$e['athlete_id']); $sec = q('SELECT training_id,choice FROM exam_items WHERE club_id=? AND exam_id=?', [$u['club_id'], $e['id']])->fetchAll(PDO::FETCH_KEY_PAIR);
    $tr = q("SELECT t.id,t.training_date,t.start_time,t.duration_minutes FROM trainings t WHERE t.club_id=? AND t.group_id=? AND t.status<>'cancelled' AND t.training_date BETWEEN ? AND ? ORDER BY t.training_date,t.start_time", [$u['club_id'], $a['group_id'], date('Y-m-d', strtotime($e['exam_date'] . ' -' . EXAM_WINDOW . ' days')), $e['exam_date']])->fetchAll(); $out = [];
    foreach ($tr as $t) { $gun = (int)round((strtotime($e['exam_date']) - strtotime($t['training_date'])) / 86400); $acik = $t['training_date'] . ' ' . $t['start_time'] > date('Y-m-d H:i'); if (!$acik && !isset($sec[$t['id']])) continue; $out[] = $t + ['days_before' => $gun, 'advice' => $gun <= 1 ? 'skip' : ($gun <= 3 ? 'light' : 'come'), 'choice' => $sec[$t['id']] ?? null, 'open' => $acik ? 1 : 0]; }
    $don = q("SELECT training_date,start_time FROM trainings WHERE club_id=? AND group_id=? AND status='scheduled' AND training_date>? ORDER BY training_date,start_time LIMIT 1", [$u['club_id'], $a['group_id'], $e['exam_date']])->fetch() ?: null;
    return ['id' => (int)$e['id'], 'athlete_id' => (int)$a['id'], 'full_name' => $a['full_name'], 'photo_v' => photo_version($a['photo_path']), 'group_name' => club_row($u, 'club_groups', (int)$a['group_id'])['name'], 'title' => $e['title'], 'exam_date' => $e['exam_date'], 'status' => $e['status'], 'reply' => $e['reply'], 'trainings' => $out, 'return' => $don];
}
function r_exams(array $u, array $qy): array {
    if (is_family($u) || !empty($qy['athlete_id'])) { $a = athlete_for($u, (int)($qy['athlete_id'] ?? 0)); $rows = q('SELECT * FROM exams WHERE club_id=? AND athlete_id=? AND exam_date>=? ORDER BY exam_date,id', [$u['club_id'], $a['id'], date('Y-m-d', strtotime('-14 days'))])->fetchAll(); }
    else { need_role($u, 'admin', 'coach'); $args = [$u['club_id'], date('Y-m-d')]; $v = group_filter_sql($u, 'a.group_id', $args); $rows = q("SELECT e.* FROM exams e JOIN athletes a ON a.club_id=e.club_id AND a.id=e.athlete_id WHERE e.club_id=? AND e.exam_date>=? AND e.status IN ('waiting','ok') AND a.is_active=1$v ORDER BY CASE e.status WHEN 'waiting' THEN 0 ELSE 1 END,e.exam_date,e.id", $args)->fetchAll(); }
    return ['rows' => array_map(fn($e) => exam_view($u, $e), $rows)];
}
function r_exam_save(array $u, array $b): array {
    need_role($u, 'parent', 'athlete'); $a = athlete_for($u, (int)($b['athlete_id'] ?? 0)); if (!(int)$a['is_active']) fail('Pasif sporcu için sınav eklenmez.'); $d = date_field($b, 'exam_date'); if ($d < date('Y-m-d') || $d > date('Y-m-d', strtotime('+1 year'))) fail('Sınav tarihi bugünden sonra olmalı.');
    if ((int)q('SELECT COUNT(*) FROM exams WHERE club_id=? AND athlete_id=? AND exam_date>=?', [$u['club_id'], $a['id'], date('Y-m-d')])->fetchColumn() >= 30) fail('En fazla 30 sınav eklenebilir.');
    q('INSERT INTO exams(club_id,athlete_id,title,exam_date,created_by,created_at) VALUES(?,?,?,?,?,?)', [$u['club_id'], $a['id'], str_field($b, 'title', 80), $d, $u['id'], now()]); return r_exams($u, ['athlete_id' => $a['id']]);
}
function exam_mine(array $u, int $id): array { need_role($u, 'parent', 'athlete'); $e = club_row($u, 'exams', $id); athlete_for($u, (int)$e['athlete_id']); return $e; }
/** Sınav silinince bu sınav için yazılmış mazeretler de kalkar. */
function exam_clear(array $u, array $e): void { q("DELETE FROM training_replies WHERE club_id=? AND athlete_id=? AND reason=? AND training_id IN (SELECT x.training_id FROM exam_items x JOIN trainings t ON t.club_id=x.club_id AND t.id=x.training_id WHERE x.club_id=? AND x.exam_id=? AND t.status='scheduled')", [$u['club_id'], $e['athlete_id'], exam_reason($e), $u['club_id'], $e['id']]); }
function exam_reason(array $e): string { return 'Sınav: ' . $e['title']; }
function r_exam_delete(array $u, array $b): array {
    $e = exam_mine($u, (int)($b['id'] ?? 0)); tx(function () use ($u, $e) { exam_clear($u, $e); q('DELETE FROM exam_items WHERE club_id=? AND exam_id=?', [$u['club_id'], $e['id']]); q('DELETE FROM exams WHERE club_id=? AND id=?', [$u['club_id'], $e['id']]); }); return r_exams($u, ['athlete_id' => $e['athlete_id']]);
}
function r_exam_plan(array $u, array $b): array {
    $e = exam_mine($u, (int)($b['id'] ?? 0)); $v = exam_view($u, $e); $acik = array_column(array_filter($v['trainings'], fn($t) => $t['open']), null, 'id'); $sec = []; if (!is_array($b['items'] ?? null) || !$acik) fail('Bu sınavın öncesinde idman yok.');
    foreach ($b['items'] as $it) { $c = (string)($it['choice'] ?? ''); $i = (int)($it['training_id'] ?? 0); if (!isset($acik[$i]) || !in_array($c, ['skip', 'light', 'come'], true)) fail('Plan geçersiz. Yenileyin.'); $sec[$i] = $c; }
    tx(function () use ($u, $e, $sec) { exam_clear($u, $e); q('DELETE FROM exam_items WHERE club_id=? AND exam_id=?', [$u['club_id'], $e['id']]); foreach ($sec as $i => $c) q('INSERT INTO exam_items(club_id,exam_id,training_id,choice) VALUES(?,?,?,?)', [$u['club_id'], $e['id'], $i, $c]); q("UPDATE exams SET status='waiting',reply='' WHERE club_id=? AND id=?", [$u['club_id'], $e['id']]); });
    $a = club_row($u, 'athletes', (int)$e['athlete_id']); notify($u, group_coaches($u, (int)$a['group_id']) ?: club_admins($u), 'exam', "Sınav programı onayınızı bekliyor", "{$a['full_name']} · {$e['title']} · " . tr_date($e['exam_date']), (int)$a['id']); return r_exams($u, ['athlete_id' => $a['id']]);
}
function r_exam_decide(array $u, array $b): array {
    need_role($u, 'admin', 'coach'); $e = club_row($u, 'exams', (int)($b['id'] ?? 0)); $a = athlete_for($u, (int)$e['athlete_id']); if ($e['status'] !== 'waiting') fail('Bu program daha önce yanıtlanmış.', 409); $ok = !empty($b['ok']); $reply = str_field($b, 'reply', 300, false); if (!$ok && $reply === '') fail('Veliye kısa bir açıklama yazın.');
    tx(function () use ($u, $e, $a, $ok, $reply) {
        q('UPDATE exams SET status=?,reply=? WHERE club_id=? AND id=?', [$ok ? 'ok' : 'no', $reply, $u['club_id'], $e['id']]); if (!$ok) return;
        foreach (q("SELECT x.training_id FROM exam_items x JOIN trainings t ON t.club_id=x.club_id AND t.id=x.training_id WHERE x.club_id=? AND x.exam_id=? AND x.choice='skip' AND t.status='scheduled'", [$u['club_id'], $e['id']])->fetchAll(PDO::FETCH_COLUMN) as $i) { q('DELETE FROM training_replies WHERE club_id=? AND training_id=? AND athlete_id=?', [$u['club_id'], $i, $a['id']]); q("INSERT INTO training_replies(club_id,training_id,athlete_id,reply,reason,replied_by,updated_at) VALUES(?,?,?,'no',?,?,?)", [$u['club_id'], $i, $a['id'], exam_reason($e), $e['created_by'], now()]); }
    });
    notify($u, [...parents_of($a), $a['user_id']], 'exam', $ok ? 'Sınav programı onaylandı' : 'Sınav programı için hocanızın önerisi var', trim("{$a['full_name']} · {$e['title']}" . ($reply === '' ? '' : " · $reply")), (int)$a['id']); audit($u, 'exam.decide', 'athlete', (int)$a['id']); return r_exams($u, []);
}
/** O idmanda sınav nedeniyle hafif çalışacaklar: çocuk id => sınavın adı. */
function exam_light(array $u, int $training): array { return q("SELECT e.athlete_id,e.title FROM exam_items x JOIN exams e ON e.club_id=x.club_id AND e.id=x.exam_id WHERE x.club_id=? AND x.training_id=? AND x.choice='light' AND e.status='ok'", [$u['club_id'], $training])->fetchAll(PDO::FETCH_KEY_PAIR); }
/** Sınav bitince, çocuğun geleceği ilk idmandan bir gün önce dönüş hatırlatması. */
function exam_tick(int $clubId): void {
    $sys = ['club_id' => $clubId, 'id' => null];
    foreach (q("SELECT e.*,a.full_name,a.group_id,a.parent_user_id,a.parent2_user_id,a.user_id FROM exams e JOIN athletes a ON a.club_id=e.club_id AND a.id=e.athlete_id WHERE e.club_id=? AND e.status='ok' AND e.return_told=0 AND e.exam_date<? AND a.is_active=1", [$clubId, date('Y-m-d')])->fetchAll() as $e) {
        $t = q("SELECT t.id,t.training_date,t.start_time FROM trainings t WHERE t.club_id=? AND t.group_id=? AND t.status='scheduled' AND (t.training_date>? OR (t.training_date=? AND t.start_time>?)) AND NOT EXISTS(SELECT 1 FROM training_replies r WHERE r.club_id=t.club_id AND r.training_id=t.id AND r.athlete_id=? AND r.reply='no') ORDER BY t.training_date,t.start_time LIMIT 1", [$clubId, $e['group_id'], date('Y-m-d'), date('Y-m-d'), date('H:i'), $e['athlete_id']])->fetch(); if (!$t || $t['training_date'] > date('Y-m-d', strtotime('+1 day'))) continue;
        if (!q('UPDATE exams SET return_told=1 WHERE club_id=? AND id=? AND return_told=0', [$clubId, $e['id']])->rowCount()) continue;
        notify($sys, [...parents_of($e), $e['user_id']], 'exam', 'Sınav bitti, idmana dönüş zamanı', "{$e['full_name']} · " . tr_date($t['training_date']) . ' ' . $t['start_time'], (int)$e['athlete_id']);
    }
}

// ---- Kulüp asistanı ---------------------------------------------------------------------------

function plain(string $s): string { $s = mb_strtolower(strtr($s, ['İ' => 'i', 'I' => 'ı'])); $s = strtr($s, ['ı' => 'i', 'ş' => 's', 'ğ' => 'g', 'ü' => 'u', 'ö' => 'o', 'ç' => 'c', 'â' => 'a', 'î' => 'i', 'û' => 'u']); return trim((string)preg_replace('/[^a-z0-9]+/', ' ', $s)); }
/** Kelimelerden biri sorunun bir kelimesinin başında geçiyor mu? */
function asks(string $s, string ...$w): bool { foreach ($w as $x) if (preg_match('/(^| )' . $x . '/', $s)) return true; return false; }
function r_ask(array $u, array $b): array {
    if (!is_family($u)) fail(Msg::FORBIDDEN, 403); $soru = str_field($b, 'text', 200); $s = plain($soru); $c = $u['club_id']; $kids = array_values(array_filter(r_athletes($u, [])['rows'], fn($k) => (int)$k['is_active']));
    $adli = array_values(array_filter($kids, fn($k) => asks($s, preg_quote(plain(first_name($k['full_name'])), '/')))); if ($adli) $kids = $adli; $cok = count($kids) > 1; $say = fn($k) => $cok ? first_name($k['full_name']) . ': ' : '';
    $ver = fn(array $satir, string $go = '', array $ek = []) => ['found' => 1, 'answer' => implode("\n", $satir), 'go' => $go, 'athlete_id' => count($kids) === 1 ? (int)$kids[0]['id'] : null] + $ek; $kulup = q('SELECT * FROM clubs WHERE id=?', [$c])->fetch(); $tl = fn($x) => number_format((float)$x, 2, ',', '.') . ' ' . ($kulup['currency'] === 'TRY' ? 'TL' : $kulup['currency']);
    $gun = fn($d) => $d === date('Y-m-d') ? 'bugün' : ($d === date('Y-m-d', strtotime('+1 day')) ? 'yarın' : tr_date($d));
    // Kulübün kendi cevabı önce gelir: sorunun anlamlı kelimelerinin çoğu geçmeli.
    $en = null; $puan = 0; $soz = array_filter(explode(' ', $s), fn($w) => strlen($w) > 2);
    foreach (q("SELECT * FROM club_answers WHERE club_id=? AND answer<>''", [$c])->fetchAll() as $r) { $w = array_filter(explode(' ', plain($r['question'])), fn($x) => strlen($x) > 2); if (!$w) continue; $n = count(array_filter($w, fn($x) => (bool)array_filter($soz, fn($y) => substr($x, 0, 5) === substr($y, 0, 5)))) / count($w); if ($n > $puan) { $puan = $n; $en = $r; } }
    if ($en && $puan >= 0.6) return $ver([$en['answer']]);
    if (!$kids) return ['found' => 0, 'answer' => 'Hesabınıza bağlı aktif bir sporcu yok. Kulübünüzle görüşün.', 'go' => 'contact'];
    $sahip = fn($k) => child_summary($u, $k);
    if (asks($s, 'borc', 'aidat', 'odeme', 'odemem', 'iban', 'ucret', 'havale')) {
        if ($u['role'] === 'athlete') return $ver(['Aidat bilgisi velinizin hesabında görünür.']); $l = []; foreach ($kids as $k) { $x = $sahip($k); $l[] = $say($k) . ($x['debt'] > 0 ? 'Kalan borç ' . $tl($x['debt']) . ($x['overdue'] > 0 ? ', bunun ' . $tl($x['overdue']) . ' kadarının günü geçti.' : ', günü geçen ödeme yok.') : 'Borç görünmüyor.'); }
        if ($kulup['iban'] !== '' && (asks($s, 'iban', 'havale', 'nasil', 'nereye') || array_filter($kids, fn($k) => $sahip($k)['debt'] > 0))) $l[] = "IBAN: {$kulup['iban']}" . ($kulup['iban_name'] !== '' ? " ({$kulup['iban_name']})" : ''); return $ver($l, 'dues', ['copy' => $kulup['iban'] ?: null]);
    }
    if (asks($s, 'sinav', 'yazili', 'lgs', 'yks', 'imtihan')) { $l = []; foreach ($kids as $k) foreach (r_exams($u, ['athlete_id' => $k['id']])['rows'] as $e) if ($e['exam_date'] >= date('Y-m-d')) $l[] = $say($k) . "{$e['title']}, " . $gun($e['exam_date']) . '.'; return $ver($l ?: ['Kayıtlı sınav yok. Sınav tarihini girin, çakışan idmanları birlikte planlayalım.'], 'exams'); }
    if (asks($s, 'kac', 'devam', 'katilim', 'yoklama', 'geldi', 'gitti', 'gelmedi') && asks($s, 'idman', 'antrenman', 'devam', 'katil', 'yoklama', 'kez', 'kere', 'geldi', 'gitti', 'gelmedi') && !asks($s, 'kacta', 'saat')) { $l = []; foreach ($kids as $k) { $x = $sahip($k)['month']; $l[] = $say($k) . ($x['total'] ? "Bu ay {$x['total']} idmanın {$x['came']} tanesine geldi." : 'Bu ay henüz yoklaması alınan idman yok.'); } return $ver($l, 'attendance'); }
    if (asks($s, 'mac', 'turnuva', 'musabaka', 'fikstur', 'skor', 'sonuc', 'yaris')) { $l = []; foreach ($kids as $k) { $m = $sahip($k)['next_match']; $l[] = $say($k) . ($m ? 'Sıradaki maç ' . $gun($m['match_date']) . " saat {$m['start_time']}" . ($m['opponent'] !== '' ? ", rakip {$m['opponent']}" : '') . ($m['place'] !== '' ? ", yer {$m['place']}" : '') . '.' : 'Programda maç yok.'); } return $ver($l, 'matches'); }
    if (asks($s, 'hoca', 'antrenor', 'kocu', 'ogretmen')) { $l = []; foreach ($kids as $k) { $h = group_coach_names($u, (int)$k['group_id']); $l[] = $say($k) . ($h ? 'Hocası ' . implode(', ', $h) . '.' : 'Grubun hocası henüz yazılmamış.'); } return $ver($l, 'contact'); }
    if (asks($s, 'telefon', 'numara', 'iletisim', 'ulas', 'ara( |$)', 'aray', 'whatsapp', 'yetkili')) return $ver([$kulup['contact_phone'] !== '' ? 'Kulübün telefonu: ' . $kulup['contact_phone'] : 'Kulüp telefonunu henüz yazmamış. Hocanıza sorun.'], 'contact');
    if (asks($s, 'kart', 'puan', 'gelisim', 'rozet')) { $l = []; foreach ($kids as $k) { $x = r_card($u, ['athlete_id' => $k['id']]); $l[] = $say($k) . ($x['overall'] ? "Oyuncu kartında genel puanı {$x['overall']}, bu sezon {$x['points']} lig puanı topladı." : "Hocası henüz kart puanı vermedi. Bu sezon {$x['points']} lig puanı topladı."); } return $ver($l, 'card'); }
    if (asks($s, 'hava', 'yagmur')) { $l = []; foreach ($kids as $k) { $t = $sahip($k)['next_training']; if (!$t) continue; $h = weather_for($u, [(int)$t['id']])[(int)$t['id']] ?? null; $l[] = $say($k) . 'Sıradaki idman ' . $gun($t['training_date']) . " {$t['start_time']}" . ($h ? ", hava {$h['temp']} derece, {$h['text']}." . ($h['warn'] ? ' ' . $h['warn'] : '') : '. Bu idman için hava bilgisi yok.'); } return $ver($l ?: ['Programda idman yok.'], 'trainings'); }
    if (asks($s, 'idman', 'antrenman', 'antreman', 'ders', 'kacta', 'saat', 'nerede( |$)', 'nerde( |$)', 'saha', 'salon', 'konum', 'adres', 'program', 'bugun', 'yarin', 'hafta', 'iptal')) {
        $l = []; $iste = asks($s, 'bugun') ? date('Y-m-d') : (asks($s, 'yarin') ? date('Y-m-d', strtotime('+1 day')) : null);
        foreach ($kids as $k) {
            $p = child_trainings($u, $k, 40); if ($iste) { $p = array_values(array_filter($p, fn($t) => $t['training_date'] === $iste)); if (!$p) { $l[] = $say($k) . ucfirst($gun($iste)) . ' idman yok.'; continue; } } else $p = array_slice($p, 0, asks($s, 'hafta', 'program') ? 4 : 1); if (!$p) { $l[] = $say($k) . 'Programda idman yok.'; continue; }
            foreach ($p as $t) $l[] = $say($k) . ($t['status'] === 'cancelled' ? tr_date($t['training_date']) . " {$t['start_time']} idmanı iptal edildi." : 'İdman ' . $gun($t['training_date']) . ' saat ' . $t['start_time'] . ($t['venue_name'] ? ", {$t['venue_name']}" : '') . '.');
        }
        return $ver($l, 'trainings');
    }
    if (!$u['preview']) { $var = null; foreach (q("SELECT id,question FROM club_answers WHERE club_id=? AND answer=''", [$c])->fetchAll() as $r) if (plain($r['question']) === $s) $var = $r['id'];
        if ($var) q('UPDATE club_answers SET asked=asked+1,updated_at=? WHERE club_id=? AND id=?', [now(), $c, $var]); elseif ($s !== '' && (int)q("SELECT COUNT(*) FROM club_answers WHERE club_id=? AND answer=''", [$c])->fetchColumn() < 100) q('INSERT INTO club_answers(club_id,question,asked,updated_at) VALUES(?,?,1,?)', [$c, $soru, now()]); }
    return ['found' => 0, 'answer' => 'Bunun cevabını bilmiyorum. Sorunuzu kulübe ilettim, cevap yazılınca ben de öğreneceğim.' . ($kulup['contact_phone'] !== '' ? ' Acilse kulübü arayabilirsiniz.' : ''), 'go' => 'contact'];
}
function r_answers(array $u): array { need_role($u, 'admin'); return ['rows' => q("SELECT id,question,answer,asked,updated_at FROM club_answers WHERE club_id=? ORDER BY CASE answer WHEN '' THEN 0 ELSE 1 END,asked DESC,id DESC LIMIT 300", [$u['club_id']])->fetchAll()]; }
function r_answer_save(array $u, array $b): array {
    need_role($u, 'admin'); $q = str_field($b, 'question', 200); $a = str_field($b, 'answer', 600); $id = (int)($b['id'] ?? 0); if (!array_filter(explode(' ', plain($q)), fn($w) => strlen($w) > 2)) fail('Soruyu biraz daha açık yazın.');
    if ($id) { club_row($u, 'club_answers', $id); q('UPDATE club_answers SET question=?,answer=?,updated_at=? WHERE club_id=? AND id=?', [$q, $a, now(), $u['club_id'], $id]); } else q('INSERT INTO club_answers(club_id,question,answer,updated_at) VALUES(?,?,?,?)', [$u['club_id'], $q, $a, now()]); audit($u, 'answer.save', 'club', $u['club_id']); return r_answers($u);
}
function r_answer_delete(array $u, array $b): array { need_role($u, 'admin'); $r = club_row($u, 'club_answers', (int)($b['id'] ?? 0)); q('DELETE FROM club_answers WHERE club_id=? AND id=?', [$u['club_id'], $r['id']]); return r_answers($u); }

// ---- Hava uyarısı --------------------------------------------------------------------------------
// Kaynak: MET Norway (api.met.no), anahtar istemez, atıf ister. Yalnız il merkezinin konumu gönderilir.

const CITY_POS = ['Adana' => [37.0, 35.32], 'Adıyaman' => [37.76, 38.28], 'Afyonkarahisar' => [38.76, 30.54], 'Ağrı' => [39.72, 43.05], 'Aksaray' => [38.37, 34.03], 'Amasya' => [40.65, 35.83], 'Ankara' => [39.93, 32.86], 'Antalya' => [36.9, 30.7], 'Ardahan' => [41.11, 42.7], 'Artvin' => [41.18, 41.82], 'Aydın' => [37.85, 27.84], 'Balıkesir' => [39.65, 27.88], 'Bartın' => [41.64, 32.34], 'Batman' => [37.88, 41.13], 'Bayburt' => [40.26, 40.22],
    'Bilecik' => [40.15, 29.98], 'Bingöl' => [38.88, 40.5], 'Bitlis' => [38.4, 42.11], 'Bolu' => [40.74, 31.61], 'Burdur' => [37.72, 30.29], 'Bursa' => [40.19, 29.06], 'Çanakkale' => [40.15, 26.41], 'Çankırı' => [40.6, 33.62], 'Çorum' => [40.55, 34.95], 'Denizli' => [37.78, 29.09], 'Diyarbakır' => [37.91, 40.24], 'Düzce' => [40.84, 31.16], 'Edirne' => [41.68, 26.56], 'Elazığ' => [38.68, 39.22], 'Erzincan' => [39.75, 39.5], 'Erzurum' => [39.9, 41.27], 'Eskişehir' => [39.78, 30.52],
    'Gaziantep' => [37.07, 37.38], 'Giresun' => [40.91, 38.39], 'Gümüşhane' => [40.46, 39.48], 'Hakkari' => [37.58, 43.74], 'Hatay' => [36.2, 36.16], 'Iğdır' => [39.92, 44.05], 'Isparta' => [37.76, 30.56], 'İstanbul' => [41.01, 28.98], 'İzmir' => [38.42, 27.14], 'Kahramanmaraş' => [37.58, 36.93], 'Karabük' => [41.2, 32.63], 'Karaman' => [37.18, 33.22], 'Kars' => [40.6, 43.1], 'Kastamonu' => [41.39, 33.78], 'Kayseri' => [38.72, 35.49], 'Kırıkkale' => [39.85, 33.52], 'Kırklareli' => [41.74, 27.22], 'Kırşehir' => [39.15, 34.16],
    'Kilis' => [36.72, 37.12], 'Kocaeli' => [40.77, 29.92], 'Konya' => [37.87, 32.48], 'Kütahya' => [39.42, 29.98], 'Malatya' => [38.35, 38.31], 'Manisa' => [38.61, 27.43], 'Mardin' => [37.31, 40.74], 'Mersin' => [36.81, 34.64], 'Muğla' => [37.22, 28.36], 'Muş' => [38.73, 41.49], 'Nevşehir' => [38.62, 34.71], 'Niğde' => [37.97, 34.68], 'Ordu' => [40.98, 37.88], 'Osmaniye' => [37.07, 36.25], 'Rize' => [41.02, 40.52], 'Sakarya' => [40.76, 30.4], 'Samsun' => [41.29, 36.33], 'Siirt' => [37.93, 41.94], 'Sinop' => [42.03, 35.15],
    'Sivas' => [39.75, 37.02], 'Şanlıurfa' => [37.16, 38.8], 'Şırnak' => [37.52, 42.46], 'Tekirdağ' => [40.98, 27.51], 'Tokat' => [40.31, 36.55], 'Trabzon' => [41.0, 39.72], 'Tunceli' => [39.11, 39.55], 'Uşak' => [38.68, 29.41], 'Van' => [38.49, 43.38], 'Yalova' => [40.65, 29.27], 'Yozgat' => [39.82, 34.81], 'Zonguldak' => [41.45, 31.79]];
const OUTDOOR_SPORTS = ['football', 'tennis', 'athletics', 'archery', 'cycling', 'sailing', 'rugby', 'skiing'];
/** İlin saatlik tahmini: 'Y-m-d H' => [sıcaklık, yağış mm, rüzgâr m/s, simge]. İki saat saklanır; kaynak yanıt vermezse eldeki en çok bir gün kullanılır. */
function forecast(string $city): array {
    if (!isset(CITY_POS[$city])) return []; $r = q('SELECT fetched_at,data FROM weather_cache WHERE city=?', [$city])->fetch(); $yas = $r ? time() - strtotime($r['fetched_at']) : PHP_INT_MAX; $eski = $r && $yas < 86400 ? (json_decode($r['data'], true) ?: []) : []; if ($yas < 7200) return $eski;
    [$la, $lo] = CITY_POS[$city]; $raw = isset(App::$config['weather_test']) ? (App::$config['weather_test'])($city) : http_get("https://api.met.no/weatherapi/locationforecast/2.0/compact?lat=$la&lon=$lo"); $j = json_decode((string)$raw, true); $out = [];
    foreach ($j['properties']['timeseries'] ?? [] as $t) { $z = strtotime($t['time']); if ($z > time() + 3 * 86400) break; $d = $t['data']['instant']['details'] ?? []; $n = $t['data']['next_1_hours'] ?? $t['data']['next_6_hours'] ?? null; $saat = isset($t['data']['next_1_hours']) ? 1 : 6; for ($i = 0; $i < $saat; $i++) $out[date('Y-m-d H', $z + $i * 3600)] ??= [round((float)($d['air_temperature'] ?? 0)), round((float)($n['details']['precipitation_amount'] ?? 0) / $saat, 1), round((float)($d['wind_speed'] ?? 0)), (string)($n['summary']['symbol_code'] ?? '')]; }
    // Yanıt yoksa yarım saat yeniden sorulmaz.
    q('DELETE FROM weather_cache WHERE city=?', [$city]); q('INSERT INTO weather_cache(city,fetched_at,data) VALUES(?,?,?)', [$city, $out ? now() : date('Y-m-d H:i:s', time() - 5400), json_encode($out ?: $eski)]); return $out ?: $eski;
}
function http_get(string $url): ?string {
    $h = ['User-Agent: spor-kulubu-uygulamasi/1.0', 'Accept: application/json'];
    if (function_exists('curl_init')) { $c = curl_init($url); curl_setopt_array($c, [CURLOPT_RETURNTRANSFER => true, CURLOPT_TIMEOUT => 5, CURLOPT_CONNECTTIMEOUT => 3, CURLOPT_HTTPHEADER => $h, CURLOPT_ENCODING => '']); $r = curl_exec($c); $ok = curl_getinfo($c, CURLINFO_RESPONSE_CODE) === 200; return $ok && is_string($r) ? $r : null; }
    $r = @file_get_contents($url, false, stream_context_create(['http' => ['timeout' => 5, 'header' => implode("\r\n", $h)]])); return is_string($r) ? $r : null;
}
function weather_text(string $s): string { foreach (['thunder' => 'gök gürültülü', 'sleet' => 'karla karışık yağmurlu', 'snow' => 'karlı', 'heavyrain' => 'kuvvetli yağmurlu', 'lightrain' => 'hafif yağmurlu', 'rain' => 'yağmurlu', 'fog' => 'sisli', 'partlycloudy' => 'parçalı bulutlu', 'cloudy' => 'bulutlu', 'fair' => 'az bulutlu', 'clearsky' => 'açık'] as $k => $v) if (str_contains($s, $k)) return $v; return 'bilinmiyor'; }
/** Açık alandaki idmanların hava durumu: idman id => sıcaklık, yazı ve gerekiyorsa uyarı. */
function weather_for(array $u, array $ids): array {
    $city = (string)q('SELECT city FROM clubs WHERE id=?', [$u['club_id']])->fetchColumn(); if ($city === '' || !$ids) return []; $f = null; $out = [];
    foreach (q('SELECT t.id,t.training_date,t.start_time,t.duration_minutes,g.sport,v.outdoor FROM trainings t JOIN club_groups g ON g.club_id=t.club_id AND g.id=t.group_id LEFT JOIN venues v ON v.club_id=t.club_id AND v.id=t.venue_id WHERE t.club_id=? AND t.id IN (' . implode(',', array_fill(0, count($ids), '?')) . ')', [$u['club_id'], ...$ids])->fetchAll() as $t) {
        if (!($t['outdoor'] === null ? in_array($t['sport'], OUTDOOR_SPORTS, true) : (int)$t['outdoor'])) continue; $f ??= forecast($city); $bas = strtotime("{$t['training_date']} {$t['start_time']}"); $x = $f[date('Y-m-d H', $bas)] ?? null; if (!$x) continue; $mm = $x[1]; $ruz = $x[2]; $gok = str_contains($x[3], 'thunder');
        for ($z = $bas + 3600; $z < $bas + (int)$t['duration_minutes'] * 60; $z += 3600) if ($y = $f[date('Y-m-d H', $z)] ?? null) { $mm = max($mm, $y[1]); $ruz = max($ruz, $y[2]); $gok = $gok || str_contains($y[3], 'thunder'); }
        $w = $gok ? 'Gök gürültüsü bekleniyor, açık alanda idman yapmayın.' : ($mm >= 4 ? 'Kuvvetli yağış bekleniyor.' : ($mm >= 1 ? 'Yağış bekleniyor, yedek kıyafet gerekir.' : ($ruz >= 14 ? 'Kuvvetli rüzgâr bekleniyor.' : ($x[0] >= 35 ? 'Çok sıcak, bol su gerekir.' : ($x[0] <= 0 ? 'Don var, zemin kayabilir.' : '')))));
        $out[(int)$t['id']] = ['temp' => (int)$x[0], 'text' => weather_text($x[3]), 'rain' => $mm, 'wind' => (int)$ruz, 'warn' => $w, 'severe' => $gok || $mm >= 4 || $ruz >= 14 ? 1 : 0];
    }
    return $out;
}
/** Kullanıcının önümüzdeki iki günlük idmanlarının havası. */
function r_weather(array $u): array {
    $son = date('Y-m-d', strtotime('+2 days')); $args = [$u['club_id'], date('Y-m-d'), $son];
    if (is_family($u)) $sql = ' AND t.group_id IN (SELECT a.group_id FROM athletes a WHERE a.club_id=t.club_id AND a.is_active=1 AND a.deleted_at IS NULL AND ' . own_sql($u) . ')'; else { need_role($u, 'admin', 'coach'); $sql = group_filter_sql($u, 't.group_id', $args); }
    $rows = q("SELECT t.id,t.training_date,t.start_time,g.name group_name FROM trainings t JOIN club_groups g ON g.club_id=t.club_id AND g.id=t.group_id WHERE t.club_id=? AND t.status='scheduled' AND t.training_date BETWEEN ? AND ?$sql ORDER BY t.training_date,t.start_time LIMIT 40", $args)->fetchAll(); $w = weather_for($u, array_map('intval', array_column($rows, 'id')));
    return ['rows' => array_values(array_map(fn($r) => $r + $w[(int)$r['id']], array_filter($rows, fn($r) => isset($w[(int)$r['id']])))), 'source' => 'MET Norway'];
}
