<?php
declare(strict_types=1);
// Yönetim paneli, işlem geçmişi ve velinin takım sayfası.

/** Paneldeki sayılar ve bekleyen işler. Sporcu, idman ve aidat sayıları bakılan branşın; kişi, kasa ve pasif sayısı bütün kulübündür. */
function r_panel(array $u): array {
    need_role($u, 'admin'); dues_auto($u); $club = $u['club_id'];
    $say = function (string $sql, array $args, ?string $col = null, bool $all = false) use ($u): int { return (int)q($sql . ($col ? group_filter_sql($u, $col, $args, $all) : ''), $args)->fetchColumn(); };
    $roller = q('SELECT role,COUNT(*) FROM users WHERE club_id=? AND is_active=1 GROUP BY role', [$club])->fetchAll(PDO::FETCH_KEY_PAIR);
    $d = r_dues($u, []); $bugun = date('Y-m-d');
    return [
        'counts' => [
            'athletes' => $say('SELECT COUNT(*) FROM athletes a WHERE a.club_id=? AND a.is_active=1 AND a.deleted_at IS NULL', [$club], 'a.group_id'),
            'passive' => $say('SELECT COUNT(*) FROM athletes a WHERE a.club_id=? AND a.is_active=0 AND a.deleted_at IS NULL', [$club], 'a.group_id', true),
            'admins' => (int)($roller['admin'] ?? 0), 'coaches' => (int)($roller['coach'] ?? 0), 'parents' => (int)($roller['parent'] ?? 0), 'users' => array_sum($roller),
            'groups' => $say('SELECT COUNT(*) FROM club_groups g WHERE g.club_id=? AND g.is_active=1', [$club], 'g.id'),
            'venues' => $say('SELECT COUNT(*) FROM venues WHERE club_id=? AND is_active=1', [$club]),
            'schedules' => $say('SELECT COUNT(*) FROM schedules s WHERE s.club_id=?', [$club], 's.group_id'),
            'exemptions' => count(array_filter(r_exemptions($u)['rows'], fn($r) => (int)$r['is_active'] === 1)),
            'today' => $say("SELECT COUNT(*) FROM trainings t WHERE t.club_id=? AND t.training_date=? AND t.status<>'cancelled'", [$club, $bugun], 't.group_id'),
            'matches' => count(match_rows($u, "m.status='scheduled' AND m.match_date>=?", [$bugun], 'm.id', 200)),
        ],
        'todo' => [
            'corrections' => count(r_corrections($u)['rows']),
            'attendance' => $say("SELECT COUNT(*) FROM trainings t WHERE t.club_id=? AND t.status='scheduled' AND t.training_date>=? AND t.training_date<?", [$club, date('Y-m-d', strtotime('-14 days')), $bugun], 't.group_id'),
            'trials' => $say("SELECT COUNT(*) FROM trial_requests r WHERE r.club_id=? AND r.status='new'", [$club]), 'risks' => count(r_risks($u)['rows']),
            'reminders' => array_sum(array_column(r_reminders($u)['rows'], 'waiting')), 'rewards' => $say("SELECT COUNT(*) FROM trial_requests r WHERE r.club_id=? AND r.status='joined' AND r.invited_by IS NOT NULL AND r.rewarded_at IS NULL", [$club]),
            'exams' => $say("SELECT COUNT(*) FROM exams e JOIN athletes a ON a.club_id=e.club_id AND a.id=e.athlete_id WHERE e.club_id=? AND e.status='waiting' AND e.exam_date>=? AND a.is_active=1", [$club, $bugun], 'a.group_id'),
            'videos' => $say("SELECT COUNT(*) FROM task_videos v JOIN home_tasks h ON h.club_id=v.club_id AND h.id=v.task_id WHERE v.club_id=? AND v.status='sent' AND h.deleted_at IS NULL", [$club], 'h.group_id'),
            'questions' => $say("SELECT COUNT(*) FROM club_answers WHERE club_id=? AND answer=''", [$club]),
            'dues_missing' => $d['missing'], 'over_limit' => count($d['over_limit']),
            'no_parent' => $say('SELECT COUNT(*) FROM athletes a WHERE a.club_id=? AND a.is_active=1 AND a.deleted_at IS NULL AND a.parent_user_id IS NULL AND a.parent2_user_id IS NULL AND a.user_id IS NULL', [$club], 'a.group_id'),
        ],
        'dues' => $d['summary'], 'debtors' => count(overdue_athletes($u)), 'license_warnings' => license_warnings($club),
        'earnings' => r_earnings($u, [])['month'],
        'balance' => r_cash($u, [])['balance']['total'],
    ];
}

const HISTORY_LABELS = [
    'athlete.account' => 'Sporcuya giriş kodu verdi', 'athlete.activate' => 'Sporcuyu yeniden aktif etti', 'athlete.erase' => 'Sporcunun verilerini sildi', 'athlete.passive_debt' => 'Aidat borcu nedeniyle pasife aldı',
    'athlete.photo' => 'Sporcu fotoğrafı yükledi', 'athlete.save' => 'Sporcuyu kaydetti', 'attendance.approve' => 'Yoklamayı onayladı', 'attendance.complete' => 'İdmanı bitirdi', 'attendance.save' => 'Yoklama kaydetti',
    'athlete.import' => 'Listeden sporcu yükledi', 'code.fill' => 'Sporculara kod oluşturdu', 'code.recover' => 'Kodla hesabını geri aldı', 'code.reset' => 'Kodu yeniledi', 'code.use' => 'Kodla kaydoldu',
    'cash.cancel' => 'Kasa kaydını iptal etti', 'cash.save' => 'Kasaya kayıt girdi', 'club.logo' => 'Kulüp logosunu değiştirdi', 'club.passive' => 'Pasife düşme ayarını değiştirdi', 'club.save' => 'Kulüp ayarlarını kaydetti',
    'club.sport' => 'Branş değiştirdi', 'club.theme' => 'Görünümü değiştirdi', 'correction.approve' => 'Yoklama düzeltmesini onayladı', 'correction.reject' => 'Yoklama düzeltmesini reddetti', 'correction.request' => 'Yoklama düzeltmesi istedi',
    'dues.charge' => 'Aidat tutarını değiştirdi', 'dues.custom' => 'Sporcuya özel aidat belirledi', 'dues.generate' => 'Aylık aidatları oluşturdu', 'dues.no_passive' => 'Pasife düşmesin işaretini değiştirdi',
    'dues.pay' => 'Aidat aldı', 'dues.pay_cancel' => 'Aidat tahsilatını iptal etti', 'exemption.delete' => 'Muafiyeti kaldırdı', 'exemption.save' => 'Muafiyet ekledi', 'group.save' => 'Grubu kaydetti',
    'match.cancel' => 'Maçı iptal etti', 'match.restore' => 'İptal edilen maçı geri aldı', 'match.delete' => 'Maç kaydını sildi', 'match.points' => 'Oyuncu puanlarını girdi', 'match.result' => 'Maç sonucunu girdi', 'match.save' => 'Maç programını kaydetti', 'match.squad' => 'Maç kadrosunu belirledi',
    'news.delete' => 'Haberi sildi', 'news.save' => 'Haber yayınladı', 'preview.start' => 'Başka bir üyenin ekranına baktı', 'training.cancel' => 'İdmanı iptal etti', 'training.generate' => 'İdmanları oluşturdu', 'training.save' => 'İdman ekledi',
    'match.live' => 'Canlı maçı başlattı', 'risk.contact' => 'Ayrılabilecek sporcunun velisiyle görüştü', 'trial.delete' => 'Deneme başvurusunu sildi', 'trial.save' => 'Deneme başvurusunu güncelledi', 'trial.settings' => 'Deneme idmanı ayarını değiştirdi',
    'handover.save' => 'Sporcu teslimini işaretledi', 'daily.settings' => 'Geliş haberi ve yol grubu ayarını değiştirdi', 'exam.decide' => 'Sınav programını yanıtladı', 'answer.save' => 'Asistana cevap yazdı',
    'card.save' => 'Oyuncu kartına puan verdi', 'task.save' => 'Evde görev verdi', 'task.delete' => 'Evde görevi sildi', 'task.review' => 'Evde görev videosunu değerlendirdi',
    'reminder.settings' => 'Aidat takibi ayarını değiştirdi', 'reminder.sent' => 'WhatsApp aidat hatırlatması gönderdi', 'invite.settings' => 'Davet ayarını değiştirdi', 'invite.reward' => 'Davet ödülü verdi',
    'user.password' => 'Giriş kodu verdi ya da şifre değiştirdi', 'user.save' => 'Üyeyi kaydetti',
];
/** Kim, ne zaman, ne yaptı. En yeni kayıt başta, elli kayıtlık sayfalar. */
function r_history(array $u, array $qy): array {
    need_role($u, 'admin'); $args = [$u['club_id']]; $before = '';
    if (!empty($qy['before'])) { $before = ' AND l.id<?'; $args[] = (int)$qy['before']; }
    $rows = q("SELECT l.id,l.action,l.detail_json,l.created_at,x.full_name who,
                 CASE l.entity WHEN 'athlete' THEN (SELECT a.full_name FROM athletes a WHERE a.club_id=l.club_id AND a.id=l.entity_id)
                   WHEN 'user' THEN (SELECT y.full_name FROM users y WHERE y.club_id=l.club_id AND y.id=l.entity_id)
                   WHEN 'payment' THEN (SELECT a.full_name FROM dues_payments p JOIN dues_charges c ON c.club_id=p.club_id AND c.id=p.charge_id JOIN athletes a ON a.club_id=c.club_id AND a.id=c.athlete_id WHERE p.club_id=l.club_id AND p.id=l.entity_id)
                 END target
               FROM audit_log l LEFT JOIN users x ON x.club_id=l.club_id AND x.id=l.user_id WHERE l.club_id=?" . $before . ' ORDER BY l.id DESC LIMIT 51', $args)->fetchAll();
    $more = count($rows) > 50; $out = [];
    foreach (array_slice($rows, 0, 50) as $r) {
        $d = json_decode((string)$r['detail_json'], true) ?: [];
        $out[] = ['id' => (int)$r['id'], 'action' => $r['action'], 'text' => HISTORY_LABELS[$r['action']] ?? 'Kayıt değiştirdi', 'who' => $r['who'] ?? 'Kendiliğinden', 'target' => $r['target'] ?? '',
            'amount' => $r['action'] === 'dues.pay' && isset($d['amount']) ? lira($d['amount']) : null, 'created_at' => $r['created_at']];
    }
    return ['rows' => $out, 'more' => $more ? 1 : 0];
}

/** Velinin ve sporcunun takımları: hocalar, haftalık program, sıradaki ve son maçlar. Başka çocukların adı ve fotoğrafı verilmez. */
function r_teams(array $u): array {
    need_role($u, 'parent', 'athlete'); $u['all_sports'] = true; $rows = []; $bugun = date('Y-m-d');
    foreach (visible_groups($u) as $gid) {
        $g = club_row($u, 'club_groups', $gid); $s = sport_template($g['sport']);
        $kids = q('SELECT a.id,a.full_name,a.jersey_no,a.position,a.photo_path FROM athletes a WHERE a.club_id=? AND a.group_id=? AND a.is_active=1 AND a.deleted_at IS NULL AND ' . own_sql($u) . ' ORDER BY a.full_name', [$u['club_id'], $gid])->fetchAll();
        foreach ($kids as &$k) { $k['position'] = sport_position($s['positions'], $k['position']); $k['photo_v'] = photo_version($k['photo_path']); unset($k['photo_path']); }
        unset($k);
        $w = q("SELECT COUNT(*) played,SUM(CASE WHEN our_score>their_score THEN 1 ELSE 0 END) won,SUM(CASE WHEN our_score=their_score THEN 1 ELSE 0 END) drawn,SUM(CASE WHEN our_score<their_score THEN 1 ELSE 0 END) lost
                FROM club_matches WHERE club_id=? AND group_id=? AND status='played' AND our_score IS NOT NULL AND their_score IS NOT NULL", [$u['club_id'], $gid])->fetch();
        $rows[] = ['id' => $gid, 'name' => $g['name'], 'sport' => $g['sport'], 'sport_label' => $s['label'], 'event_label' => $s['event_label'], 'events_label' => $s['events_label'], 'colors' => $s['colors'], 'children' => $kids, 'coaches' => group_coach_names($u, $gid),
            'athlete_count' => (int)q('SELECT COUNT(*) FROM athletes WHERE club_id=? AND group_id=? AND is_active=1 AND deleted_at IS NULL', [$u['club_id'], $gid])->fetchColumn(),
            'schedule' => q('SELECT s.weekday,s.start_time,s.duration_minutes,v.name venue_name,v.address venue_address FROM schedules s LEFT JOIN venues v ON v.club_id=s.club_id AND v.id=s.venue_id WHERE s.club_id=? AND s.group_id=? ORDER BY s.weekday,s.start_time', [$u['club_id'], $gid])->fetchAll(),
            'record' => array_map('intval', $w), 'team' => $s['team'] ? 1 : 0,
            'next' => match_rows($u, "m.status='scheduled' AND m.match_date>=? AND m.group_id=?", [$bugun, $gid], 'm.match_date,m.start_time,m.id', 2),
            'last' => match_rows($u, "m.status='played' AND m.group_id=?", [$gid], 'm.match_date DESC,m.start_time DESC,m.id DESC', 3)];
    }
    return ['rows' => $rows];
}
