<?php
declare(strict_types=1);
// Maç programı ve haberler. Yönetici her grupta, hoca yalnız yetkili gruplarında kayıt açar;
// veli yalnız çocuğunun gruplarının maçlarını ve kulüp geneli ile o grupların haberlerini görür.

/** Okuma için görünür gruplar: yönetici ve hoca için bakılan branştaki gruplar, veli için çocuklarının yetkili branşlardaki grupları. */
function visible_groups(array $u): array {
    if (!is_family($u)) return allowed_groups($u, !empty($u['all_sports']) ? null : $u['sport']);
    $rows = q('SELECT DISTINCT a.group_id,g.sport FROM athletes a JOIN club_groups g ON g.club_id=a.club_id AND g.id=a.group_id WHERE a.club_id=? AND ' . own_sql($u) . ' AND a.is_active=1', [$u['club_id']])->fetchAll(PDO::FETCH_KEY_PAIR);
    return array_map('intval', array_keys(array_intersect($rows, user_sports($u))));
}
function visible_filter_sql(array $u, string $column, array &$args, bool $includeNull = false): string {
    $g = visible_groups($u);
    $parts = $includeNull ? ["$column IS NULL"] : [];
    if ($g) { $parts[] = "$column IN (" . implode(',', array_fill(0, count($g), '?')) . ')'; $args = array_merge($args, $g); }
    return $parts ? ' AND (' . implode(' OR ', $parts) . ')' : ' AND 1=0';
}
/** Bakılan branşın şablonu. */
function club_sport(array $u): array { return sport_template($u['sport']); }

// ---- Maç programı --------------------------------------------------------------

/** Bireysel branşta rakip gösterilmez; takım branşından kalan adsız kayıtta rakibin adı başlık olur. */
function individual_titles(array $rows): array {
    foreach ($rows as &$r) if (!sport_template($r['sport'])['team']) { $r['title'] = $r['title'] !== '' ? $r['title'] : $r['opponent']; $r['opponent'] = ''; }
    return $rows;
}
/** Canlı maçta 1 (oynanıyor) ya da 2 (ara); unutulup kapatılmamış maç ertesi günden sonra canlı sayılmaz. */
function live_sql(): string { $d = date('Y-m-d', strtotime('-1 day')); return "CASE WHEN m.status='scheduled' AND m.live_status>0 AND m.match_date>='$d' THEN m.live_status ELSE 0 END live,m.live_our,m.live_their"; }
function match_rows(array $u, string $where, array $whereArgs, string $order, int $limit): array {
    $args = array_merge([$u['club_id']], $whereArgs);
    $sql = "SELECT m.id,m.group_id,g.name group_name,g.sport,m.title,m.opponent,m.is_home,m.place,m.match_date,m.start_time,m.note,m.status,
            m.our_score,m.their_score,m.score_detail,m.result_note," . live_sql() . ",
            (SELECT COUNT(*) FROM match_squad s WHERE s.club_id=m.club_id AND s.match_id=m.id) squad_count
            FROM club_matches m JOIN club_groups g ON g.club_id=m.club_id AND g.id=m.group_id
            WHERE m.club_id=? AND $where" . visible_filter_sql($u, 'm.group_id', $args) . " ORDER BY $order LIMIT $limit";
    $rows = individual_titles(q($sql, $args)->fetchAll());
    // Veli kadroda yalnız kendi çocuğunun adını görür, diğer çocukların adını görmez.
    if (is_family($u)) foreach ($rows as &$r)
        $r['my_children'] = q('SELECT a.full_name FROM match_squad s JOIN athletes a ON a.club_id=s.club_id AND a.id=s.athlete_id
                               WHERE s.club_id=? AND s.match_id=? AND ' . own_sql($u) . ' ORDER BY a.full_name', [$u['club_id'], $r['id']])->fetchAll(PDO::FETCH_COLUMN);
    return $rows;
}
/**
 * Veli ana sayfası: kulübün bütün lisanslı branşlarındaki sıradaki maçlar. Yalnız program bilgisi verilir; not ve kadro verilmez.
 * own=1 ise maç velinin çocuğunun grubunundur ve ayrıntısı açılabilir.
 */
function club_fixtures(array $u, int $limit): array {
    $sports = array_keys(license_sports($u['club_id'])); if (!$sports) return [];
    $rows = individual_titles(q("SELECT m.id,m.group_id,g.name group_name,g.sport,m.title,m.opponent,m.is_home,m.place,m.match_date,m.start_time,m.status," . live_sql() . "
        FROM club_matches m JOIN club_groups g ON g.club_id=m.club_id AND g.id=m.group_id
        WHERE m.club_id=? AND m.status='scheduled' AND m.match_date>=? AND g.is_active=1 AND g.sport IN (" . implode(',', array_fill(0, count($sports), '?')) . ") ORDER BY m.match_date,m.start_time,m.id LIMIT $limit",
        [$u['club_id'], date('Y-m-d'), ...$sports])->fetchAll());
    $own = visible_groups($u);
    foreach ($rows as &$r) {
        $r['team'] = sport_template($r['sport'])['team'] ? 1 : 0; $r['own'] = in_array((int)$r['group_id'], $own, true) ? 1 : 0;
        $r['my_children'] = $r['own'] ? q('SELECT a.full_name FROM match_squad s JOIN athletes a ON a.club_id=s.club_id AND a.id=s.athlete_id WHERE s.club_id=? AND s.match_id=? AND ' . own_sql($u) . ' ORDER BY a.full_name', [$u['club_id'], $r['id']])->fetchAll(PDO::FETCH_COLUMN) : [];
    }
    return $rows;
}
function r_matches(array $u, array $qy): array {
    $today = date('Y-m-d');
    if (($qy['scope'] ?? 'upcoming') === 'past')
        return ['rows' => match_rows($u, "(m.status='played' OR m.match_date<?)", [$today], 'm.match_date DESC,m.start_time DESC,m.id DESC', 100)];
    return ['rows' => match_rows($u, "m.status<>'played' AND m.match_date>=?", [$today], 'm.match_date,m.start_time,m.id', 100)];
}
/** Yazma yetkisi olan maç kaydı. */
function match_for(array $u, int $id): array {
    need_role($u, 'admin', 'coach');
    $m = club_row($u, 'club_matches', $id);
    need_group($u, (int)$m['group_id']);
    return $m;
}
function r_match(array $u, array $qy): array {
    $u['all_sports'] = true; // Bildirimden gelinen maç başka bir branşta olabilir.
    $rows = match_rows($u, 'm.id=?', [(int)($qy['id'] ?? 0)], 'm.id', 1);
    if (!$rows) fail(Msg::NOT_FOUND, 404);
    $out = ['match' => $rows[0], 'roster' => []];
    if (!in_array($u['role'], ['admin', 'coach'], true)) return $out;
    // Kadro seçimi için grubun sporcuları; sonradan grubu değişen ya da pasifleşen kadrodaki sporcu da görünür.
    $roster = q('SELECT a.id,a.full_name,a.jersey_no,a.position,a.photo_path,s.points,CASE WHEN s.athlete_id IS NULL THEN 0 ELSE 1 END in_squad
                 FROM athletes a LEFT JOIN match_squad s ON s.club_id=a.club_id AND s.athlete_id=a.id AND s.match_id=?
                 WHERE a.club_id=? AND ((a.group_id=? AND a.is_active=1) OR s.athlete_id IS NOT NULL) ORDER BY a.full_name',
                [$rows[0]['id'], $u['club_id'], $rows[0]['group_id']])->fetchAll();
    $positions = sport_template($rows[0]['sport'])['positions'];
    foreach ($roster as &$r) { $r['position'] = sport_position($positions, $r['position']); $r['photo_v'] = photo_version($r['photo_path']); unset($r['photo_path']); }
    $out['roster'] = $roster;
    return $out;
}
function r_match_save(array $u, array $b): array {
    need_role($u, 'admin', 'coach');
    $group = (int)($b['group_id'] ?? 0); $g = club_row($u, 'club_groups', $group); need_group($u, $group);
    $team = sport_template($g['sport'])['team'];
    $title = str_field($b, 'title', 120, false);
    $opponent = $team ? str_field($b, 'opponent', 120, false) : '';
    if ($team && $opponent === '') fail('Rakip adı zorunlu.');
    if (!$team && $title === '') fail('Yarış ya da müsabaka adı zorunlu.');
    $home = empty($b['is_home']) && array_key_exists('is_home', $b) ? 0 : 1;
    $place = str_field($b, 'place', 150, false); $note = str_field($b, 'note', 500, false);
    $date = date_field($b, 'match_date'); $start = time_field($b, 'start_time');
    $id = (int)($b['id'] ?? 0);
    if ($id) {
        $m = match_for($u, $id);
        if ($group !== (int)$m['group_id'] && q('SELECT 1 FROM match_squad WHERE club_id=? AND match_id=?', [$u['club_id'], $id])->fetchColumn())
            fail('Kadrosu seçilmiş kaydın grubu değiştirilemez. Önce kadroyu boşaltın.');
        q('UPDATE club_matches SET group_id=?,title=?,opponent=?,is_home=?,place=?,match_date=?,start_time=?,note=? WHERE club_id=? AND id=?',
          [$group, $title, $opponent, $home, $place, $date, $start, $note, $u['club_id'], $id]);
    } else {
        if (!(int)$g['is_active']) fail('Aktif bir grup seçin.');
        q('INSERT INTO club_matches(club_id,group_id,title,opponent,is_home,place,match_date,start_time,note,created_by,created_at) VALUES(?,?,?,?,?,?,?,?,?,?,?)',
          [$u['club_id'], $group, $title, $opponent, $home, $place, $date, $start, $note, $u['id'], now()]);
        $id = (int)App::$pdo->lastInsertId();
    }
    audit($u, 'match.save', 'match', $id);
    if (!(int)($b['id'] ?? 0)) notify($u, group_audience($u, $group), 'match', 'Yeni ' . mb_strtolower(sport_template($g['sport'])['event_label']) . ': ' . ($opponent ?: $title), $g['name'] . ' · ' . tr_date($date) . ' · ' . $start, $id);
    return ['id' => $id];
}
function score_field(array $b, string $key): ?int {
    $v = trim((string)($b[$key] ?? ''));
    if ($v === '') return null;
    if (!preg_match('/^\d{1,3}$/', $v)) fail('Skor 0 ile 999 arasında bir sayı olmalı.');
    return (int)$v;
}
/** Sonucu yazar. Alanların hepsi boşsa sonuç silinir ve kayıt yeniden "planlandı" olur. */
function r_match_result(array $u, array $b): array {
    $m = match_for($u, (int)($b['id'] ?? 0));
    if ($m['status'] === 'cancelled') fail('İptal edilmiş kayda sonuç girilemez.');
    if ($m['match_date'] > date('Y-m-d')) fail('Tarihi gelmemiş kayda sonuç girilemez.');
    $sport = group_sport($u, (int)$m['group_id']);
    $our = $sport['team'] ? score_field($b, 'our_score') : null; $their = $sport['team'] ? score_field($b, 'their_score') : null;
    $detail = $sport['team'] ? str_field($b, 'score_detail', 120, false) : ''; $note = str_field($b, 'result_note', 500, false);
    if (($our === null) !== ($their === null)) fail('İki takımın skorunu da girin.');
    if ($sport['team'] && $our === null && ($detail !== '' || $note !== '')) fail('İki takımın skorunu da girin.');
    if ($sport['key'] === 'volleyball' && $our !== null && (max($our, $their) > 3 || $our === $their)) fail('Voleybolda set skoru girin (ör. 3-1).');
    $played = $our !== null || $note !== '';
    q('UPDATE club_matches SET live_status=0,live_since=NULL,status=?,our_score=?,their_score=?,score_detail=?,result_note=? WHERE club_id=? AND id=?',
      [$played ? 'played' : 'scheduled', $our, $their, $detail, $note, $u['club_id'], $m['id']]);
    if ($played && $m['status'] !== 'played') notify($u, group_audience($u, (int)$m['group_id']), 'match', 'Sonuç: ' . ($m['opponent'] ?: $m['title']), $our === null ? $note : ((int)$m['is_home'] ? "$our-$their" : "$their-$our"), (int)$m['id']);
    if (!$played) q('UPDATE match_squad SET points=NULL WHERE club_id=? AND match_id=?', [$u['club_id'], $m['id']]);
    audit($u, 'match.result', 'match', (int)$m['id'], ['our' => $our, 'their' => $their]);
    return ['ok' => true];
}
function r_match_squad(array $u, array $b): array {
    $m = match_for($u, (int)($b['id'] ?? 0));
    if ($m['status'] === 'cancelled') fail('İptal edilmiş kayda kadro seçilemez.');
    if (!is_array($b['athlete_ids'] ?? null) || count($b['athlete_ids']) > 200) fail('Kadro listesi geçersiz.');
    $old = array_map('intval', q('SELECT athlete_id FROM match_squad WHERE club_id=? AND match_id=?', [$u['club_id'], $m['id']])->fetchAll(PDO::FETCH_COLUMN));
    $ids = array_values(array_unique(array_map('intval', $b['athlete_ids'])));
    foreach ($ids as $aid) {
        $a = club_row($u, 'athletes', $aid);
        if (!in_array($aid, $old, true) && ((int)$a['group_id'] !== (int)$m['group_id'] || !(int)$a['is_active'])) fail('Kadroya yalnız bu grubun aktif sporcuları seçilebilir.');
    }
    tx(function () use ($u, $m, $ids, $old) {
        foreach (array_diff($old, $ids) as $aid) q('DELETE FROM match_squad WHERE club_id=? AND match_id=? AND athlete_id=?', [$u['club_id'], $m['id'], $aid]);
        foreach (array_diff($ids, $old) as $aid) q('INSERT INTO match_squad(club_id,match_id,athlete_id) VALUES(?,?,?)', [$u['club_id'], $m['id'], $aid]);
    });
    foreach (array_diff($ids, $old) as $aid) if ($m['status'] === 'scheduled') { $a = club_row($u, 'athletes', $aid); notify($u, [$a['parent_user_id'], $a['parent2_user_id'], $a['user_id']], 'match', $a['full_name'] . ' kadroda', ($m['opponent'] ?: $m['title']) . ' · ' . tr_date($m['match_date']) . ' · ' . $m['start_time'], (int)$m['id']); }
    audit($u, 'match.squad', 'match', (int)$m['id'], ['count' => count($ids)]);
    return ['squad_count' => count($ids)];
}
/** İptal eder ya da {cancelled: false} ile iptali geri alır. */
function r_match_cancel(array $u, array $b): array {
    $m = match_for($u, (int)($b['id'] ?? 0));
    if ($m['status'] === 'played') fail('Sonucu girilmiş kayıt iptal edilemez.');
    $cancel = !array_key_exists('cancelled', $b) || !empty($b['cancelled']);
    q('UPDATE club_matches SET live_status=0,live_since=NULL,status=? WHERE club_id=? AND id=?', [$cancel ? 'cancelled' : 'scheduled', $u['club_id'], $m['id']]);
    notify($u, group_audience($u, (int)$m['group_id']), 'match', ($m['opponent'] ?: $m['title']) . ($cancel ? ' iptal edildi' : ' yeniden programda'), tr_date($m['match_date']) . ' · ' . $m['start_time'], (int)$m['id']);
    audit($u, $cancel ? 'match.cancel' : 'match.restore', 'match', (int)$m['id']);
    return ['ok' => true];
}
function r_match_delete(array $u, array $b): array {
    need_role($u, 'admin'); $m = match_for($u, (int)($b['id'] ?? 0));
    tx(function () use ($u, $m) {
        foreach (['match_events', 'match_squad'] as $t) q("DELETE FROM $t WHERE club_id=? AND match_id=?", [$u['club_id'], $m['id']]);
        q('DELETE FROM club_matches WHERE club_id=? AND id=?', [$u['club_id'], $m['id']]);
    });
    audit($u, 'match.delete', 'match', (int)$m['id'], ['date' => $m['match_date'], 'opponent' => $m['opponent'], 'title' => $m['title']]);
    return ['ok' => true];
}

// ---- Haberler ------------------------------------------------------------------

function news_rows(array $u, string $where, array $whereArgs, int $limit): array {
    $args = array_merge([$u['club_id']], $whereArgs);
    $sql = "SELECT n.id,n.group_id,g.name group_name,n.title,n.body,n.photo_path,n.created_by,us.full_name author_name,n.created_at
            FROM news n JOIN users us ON us.club_id=n.club_id AND us.id=n.created_by
            LEFT JOIN club_groups g ON g.club_id=n.club_id AND g.id=n.group_id
            WHERE n.club_id=? AND $where" . visible_filter_sql($u, 'n.group_id', $args, true) . " ORDER BY n.created_at DESC,n.id DESC LIMIT $limit";
    $rows = q($sql, $args)->fetchAll();
    foreach ($rows as &$r) {
        $r['photo_v'] = photo_version($r['photo_path']);
        $r['can_edit'] = $u['role'] === 'admin' || ($u['role'] === 'coach' && (int)$r['created_by'] === $u['id']);
        unset($r['photo_path'], $r['created_by']);
    }
    return $rows;
}
function r_news(array $u, array $qy): array {
    $before = (int)($qy['before_id'] ?? 0);
    if (!$before) return ['rows' => news_rows($u, '1=1', [], 30)];
    $c = q('SELECT created_at FROM news WHERE club_id=? AND id=?', [$u['club_id'], $before])->fetchColumn();
    if ($c === false) return ['rows' => []];
    return ['rows' => news_rows($u, '(n.created_at<? OR (n.created_at=? AND n.id<?))', [$c, $c, $before], 30)];
}
/** Hoca yalnız kendi yazdığı haberi değiştirebilir. */
function news_for(array $u, int $id): array {
    need_role($u, 'admin', 'coach');
    $n = club_row($u, 'news', $id); if ($n['group_id']) need_group($u, (int)$n['group_id']);
    if ($u['role'] === 'coach' && (int)$n['created_by'] !== $u['id']) fail(Msg::FORBIDDEN, 403);
    return $n;
}
function r_news_save(array $u, array $b): array {
    need_role($u, 'admin', 'coach');
    $title = str_field($b, 'title', 150, false); if ($title === '') fail('Haber başlığı zorunlu.');
    $body = str_field($b, 'body', 5000, false);
    $group = empty($b['group_id']) ? null : (int)$b['group_id'];
    if ($group) { club_row($u, 'club_groups', $group); need_group($u, $group); }
    elseif ($u['role'] !== 'admin') fail('Kulüp geneli haberi yalnız yönetici ekleyebilir. Bir grup seçin.', 403);
    $id = (int)($b['id'] ?? 0);
    $old = $id ? news_for($u, $id) : null;
    $photo = $old['photo_path'] ?? null;
    if (!empty($b['image_base64'])) $photo = store_photo($u['club_id'], (string)$b['image_base64'], 1280);
    elseif (!empty($b['remove_photo'])) $photo = null;
    if ($old) q('UPDATE news SET group_id=?,title=?,body=?,photo_path=?,updated_at=? WHERE club_id=? AND id=?', [$group, $title, $body, $photo, now(), $u['club_id'], $id]);
    else {
        q('INSERT INTO news(club_id,group_id,title,body,photo_path,created_by,created_at,updated_at) VALUES(?,?,?,?,?,?,?,?)', [$u['club_id'], $group, $title, $body, $photo, $u['id'], now(), now()]);
        $id = (int)App::$pdo->lastInsertId();
    }
    if ($old && $old['photo_path'] !== $photo) delete_photo($old['photo_path']);
    audit($u, 'news.save', 'news', $id);
    if (!$old) notify($u, $group ? group_audience($u, $group) : club_audience($u), 'news', $title, 'Yeni haber', $id);
    return ['id' => $id];
}
function r_news_delete(array $u, array $b): array {
    $n = news_for($u, (int)($b['id'] ?? 0));
    q('DELETE FROM news WHERE club_id=? AND id=?', [$u['club_id'], $n['id']]);
    delete_photo($n['photo_path']);
    audit($u, 'news.delete', 'news', (int)$n['id'], ['title' => $n['title']]);
    return ['ok' => true];
}
function r_news_photo(array $u, array $qy): array {
    $id = (int)($qy['id'] ?? 0); $u['all_sports'] = true;
    if (!news_rows($u, 'n.id=?', [$id], 1)) fail(Msg::NOT_FOUND, 404);
    return photo_response($u, (string)club_row($u, 'news', $id)['photo_path']);
}
