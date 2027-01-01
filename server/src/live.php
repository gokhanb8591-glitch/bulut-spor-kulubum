<?php
declare(strict_types=1);
// Canlı maç: hoca ya da yönetici skoru girer, grubun velileri izler. Golü atan çocuğun adı yazılmaz.

const LIVE_STEPS = ['basketball' => [1, 2, 3]];

function live_open(array $m): bool { return (int)$m['live_status'] > 0 && $m['status'] === 'scheduled' && $m['match_date'] >= date('Y-m-d', strtotime('-1 day')); }
function live_minute(array $m): int { return intdiv((int)$m['live_seconds'] + ($m['live_since'] ? max(0, time() - strtotime($m['live_since'])) : 0), 60) + 1; }
function live_event(array $m, string $kind, string $side = '', int $points = 0, int $our = 0, int $their = 0, string $note = ''): void {
    q('INSERT INTO match_events(club_id,match_id,kind,side,points,minute,our,their,note,created_at) VALUES(?,?,?,?,?,?,?,?,?,?)', [$m['club_id'], $m['id'], $kind, $side, $points, live_minute($m), $our, $their, $note, now()]);
}
/** İzleyene giden durum. İç ve dış saha sırasını uygulama belirler. */
function r_match_live(array $u, array $qy): array {
    $u['all_sports'] = true; $id = (int)($qy['id'] ?? 0); if (!match_rows($u, 'm.id=?', [$id], 'm.id', 1)) fail(Msg::NOT_FOUND, 404);
    $m = club_row($u, 'club_matches', $id); $sport = group_sport($u, (int)$m['group_id']);
    return ['live' => live_open($m) ? (int)$m['live_status'] : 0, 'status' => $m['status'], 'our' => (int)($m['status'] === 'played' ? $m['our_score'] : $m['live_our']), 'their' => (int)($m['status'] === 'played' ? $m['their_score'] : $m['live_their']),
        'minute' => live_minute($m), 'steps' => LIVE_STEPS[$sport['key']] ?? [1], 'score_label' => $sport['score_label'] ?? '',
        'events' => q('SELECT id,kind,side,points,minute,our,their,note,created_at FROM match_events WHERE club_id=? AND match_id=? ORDER BY id DESC LIMIT 200', [$u['club_id'], $id])->fetchAll()];
}
function r_match_live_save(array $u, array $b): array {
    $id = (int)($b['id'] ?? 0); $do = (string)($b['action'] ?? '');
    match_for($u, $id);
    tx(function () use ($u, $b, $id, $do) {
        $c = $u['club_id'];
        // Aynı anda iki kişinin girdiği gol kaybolmasın.
        if (App::$pdo->getAttribute(PDO::ATTR_DRIVER_NAME) === 'mysql') q('SELECT id FROM club_matches WHERE club_id=? AND id=? FOR UPDATE', [$c, $id]);
        $m = club_row($u, 'club_matches', $id); $sport = group_sport($u, (int)$m['group_id']);
        if (!$sport['team']) fail('Canlı skor yalnız takım branşlarında kullanılır.');
        if ($do === 'start') {
            if (live_open($m)) return;
            if ($m['status'] !== 'scheduled' || $m['match_date'] !== date('Y-m-d')) fail('Canlı skor yalnız maç günü başlatılır.');
            q('DELETE FROM match_events WHERE club_id=? AND match_id=?', [$c, $id]);
            q('UPDATE club_matches SET live_status=1,live_our=0,live_their=0,live_seconds=0,live_since=? WHERE club_id=? AND id=?', [now(), $c, $id]);
            live_event(['live_seconds' => 0, 'live_since' => null] + $m, 'start');
            notify($u, group_audience($u, (int)$m['group_id']), 'match', 'Maç başladı: ' . $m['opponent'], 'Skoru canlı izleyebilirsiniz.', $id);
            audit($u, 'match.live', 'match', $id); return;
        }
        if (!live_open($m)) fail('Canlı maç kapalı.', 409);
        if ($do === 'score') {
            $side = (string)($b['side'] ?? ''); $p = (int)($b['points'] ?? 1);
            if (!in_array($side, ['us', 'them'], true) || !in_array($p, LIVE_STEPS[$sport['key']] ?? [1], true)) fail('Skor geçersiz.');
            $our = (int)$m['live_our'] + ($side === 'us' ? $p : 0); $their = (int)$m['live_their'] + ($side === 'them' ? $p : 0);
            if (max($our, $their) > ($sport['key'] === 'volleyball' ? 3 : 999)) fail('Skor bu sayıyı geçemez.');
            q('UPDATE club_matches SET live_our=?,live_their=? WHERE club_id=? AND id=?', [$our, $their, $c, $id]); live_event($m, 'score', $side, $p, $our, $their);
        } elseif ($do === 'undo') {
            $e = q("SELECT * FROM match_events WHERE club_id=? AND match_id=? AND kind='score' ORDER BY id DESC LIMIT 1", [$c, $id])->fetch(); if (!$e) fail('Geri alınacak skor yok.');
            $k = $e['side'] === 'us' ? 'live_our' : 'live_their';
            q("UPDATE club_matches SET $k=$k-? WHERE club_id=? AND id=?", [(int)$e['points'], $c, $id]); q('DELETE FROM match_events WHERE club_id=? AND id=?', [$c, $e['id']]);
        } elseif ($do === 'break' && (int)$m['live_status'] === 1) {
            live_event($m, 'break', our: (int)$m['live_our'], their: (int)$m['live_their']);
            q('UPDATE club_matches SET live_status=2,live_seconds=live_seconds+?,live_since=NULL WHERE club_id=? AND id=?', [max(0, time() - strtotime((string)$m['live_since'])), $c, $id]);
        } elseif ($do === 'resume' && (int)$m['live_status'] === 2) {
            live_event($m, 'resume', our: (int)$m['live_our'], their: (int)$m['live_their']);
            q('UPDATE club_matches SET live_status=1,live_since=? WHERE club_id=? AND id=?', [now(), $c, $id]);
        } elseif ($do === 'note') {
            $n = str_field($b, 'note', 160, false); if ($n === '') fail('Bir not yazın.');
            live_event($m, 'note', our: (int)$m['live_our'], their: (int)$m['live_their'], note: $n);
        } elseif ($do === 'end') {
            // Maç gece yarısını geçtiyse de sonuç yazılır.
            r_match_result($u, ['id' => $id, 'our_score' => (int)$m['live_our'], 'their_score' => (int)$m['live_their'], 'score_detail' => $m['score_detail'], 'result_note' => $m['result_note']]);
        } elseif ($do === 'abandon') {
            q('DELETE FROM match_events WHERE club_id=? AND match_id=?', [$c, $id]); q('UPDATE club_matches SET live_status=0,live_our=0,live_their=0,live_seconds=0,live_since=NULL WHERE club_id=? AND id=?', [$c, $id]);
        } elseif (!in_array($do, ['break', 'resume'], true)) fail('İşlem geçersiz.');
    });
    return r_match_live($u, ['id' => $id]);
}
