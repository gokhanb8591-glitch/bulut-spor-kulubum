<?php
declare(strict_types=1);
// Kulübe para ve sporcu kazandıran işler: aidat hatırlatması, veli daveti ve ikisinin sonucunu gösteren kazanç paneli.

// ---- Aidat hatırlatması -------------------------------------------------------------

/** Son ödeme gününe göre hatırlatma günleri; 30 günden sonra ayda bir. */
const REMIND_STEPS = [30, 15, 7, 1]; const REMIND_BEFORE = 2; const REMIND_WA_REST = 7; const REMIND_EFFECT = 30;

function remind_step(int $days): ?int {
    if ($days > 30) return intdiv($days, 30) * 30;
    foreach (REMIND_STEPS as $s) if ($days >= $s) return $s;
    return $days <= 0 && $days >= -REMIND_BEFORE ? -REMIND_BEFORE : null;
}
/** Günü gelen ya da geçen borcu olan aktif sporcular, en eski borcuyla. */
function remind_list(array $u, bool $all): array {
    $args = [$u['club_id'], date('Y-m-d', strtotime('+' . REMIND_BEFORE . ' days'))]; $view = group_filter_sql($u, 'a.group_id', $args, $all);
    $rows = q('SELECT a.id,a.full_name,a.photo_path,g.name group_name,a.parent_user_id,a.parent2_user_id,a.guardian_name,a.guardian_phone,MIN(c.due_date) due_date,COUNT(*) months,SUM(c.amount_kurus-' . PAID_SQL . ') k
               FROM dues_charges c JOIN athletes a ON a.club_id=c.club_id AND a.id=c.athlete_id JOIN club_groups g ON g.club_id=a.club_id AND g.id=a.group_id
               WHERE c.club_id=? AND a.is_active=1 AND a.deleted_at IS NULL AND c.due_date<=? AND c.amount_kurus>' . PAID_SQL . $view . '
               GROUP BY a.id,a.full_name,a.photo_path,g.name,a.parent_user_id,a.parent2_user_id,a.guardian_name,a.guardian_phone ORDER BY due_date,a.full_name', $args)->fetchAll();
    foreach ($rows as &$r) { $r['days'] = (int)round((strtotime(date('Y-m-d')) - strtotime($r['due_date'])) / 86400); $r['step'] = remind_step($r['days']); }
    return $rows;
}
function remind_log(array $u, array $r, string $channel): void {
    q('INSERT INTO dues_reminders(club_id,athlete_id,channel,step,due_date,debt_kurus,created_by,created_at) VALUES(?,?,?,?,?,?,?,?)', [$u['club_id'], $r['id'], $channel, $r['step'] ?? $r['days'] ?? 0, $r['due_date'], $r['k'], $u['id'], now()]);
}
/** Günde bir kez: sırası gelen veliye uygulama bildirimi yazar. Aynı borcun aynı adımı ikinci kez gitmez. */
function remind_tick(int $clubId): int {
    $today = date('Y-m-d');
    if (!q('UPDATE clubs SET remind_checked_on=? WHERE id=? AND remind_auto=1 AND (remind_checked_on IS NULL OR remind_checked_on<>?)', [$today, $clubId, $today])->rowCount()) return 0;
    $sys = ['club_id' => $clubId, 'id' => null, 'role' => 'admin', 'sport' => null];
    return tx(function () use ($sys, $clubId) {
        $n = 0;
        foreach (remind_list($sys, true) as $r) {
            if ($r['step'] === null || !($r['parent_user_id'] || $r['parent2_user_id'])) continue;
            if (q("SELECT 1 FROM dues_reminders WHERE club_id=? AND athlete_id=? AND channel='app' AND due_date=? AND step>=?", [$clubId, $r['id'], $r['due_date'], $r['step']])->fetchColumn()) continue;
            $kalan = number_format($r['k'] / 100, 2, ',', '.');
            notify($sys, [$r['parent_user_id'], $r['parent2_user_id']], 'remind', $r['days'] <= 0 ? 'Aidatın son günü yaklaşıyor' : 'Aidat hatırlatması', "{$r['full_name']} · son ödeme günü " . tr_date($r['due_date']) . " · kalan $kalan", (int)$r['id']);
            remind_log($sys, $r, 'app'); $n++;
        }
        return $n;
    });
}
/** Veliye WhatsApp'tan gidecek kibar mesaj; gecikme uzadıkça açıklaması artar. */
function remind_text(array $club, array $r): string {
    $kalan = number_format($r['k'] / 100, 2, ',', '.') . ($club['currency'] === 'TRY' ? ' TL' : ' ' . $club['currency']); $ad = $r['full_name'];
    $ilk = $r['days'] <= 0 ? "Merhaba, $ad için aidatın son ödeme günü " . tr_date($r['due_date']) . '.'
        : ($r['days'] < 15 ? "Merhaba, $ad için " . tr_date($r['due_date']) . ' tarihli aidat henüz görünmüyor. Gözden kaçmış olabilir diye hatırlatmak istedik.'
            : "Merhaba, $ad için " . ((int)$r['months'] > 1 ? (int)$r['months'] . ' aylık' : tr_date($r['due_date']) . ' tarihli') . ' aidat bekliyor. Size uygun bir ödeme günü konuşabiliriz.');
    $s = "$ilk\nTutar: $kalan";
    if ($club['iban'] !== '') $s .= "\nIBAN: " . trim(chunk_split($club['iban'], 4, ' ')) . ($club['iban_name'] === '' ? '' : "\nAlıcı: {$club['iban_name']}");
    if ($club['pay_note'] !== '') $s .= "\n{$club['pay_note']}";
    return $s . "\n\nÖdediyseniz bu mesajı dikkate almayın. Teşekkür ederiz.\n{$club['name']}";
}
function r_reminders(array $u): array {
    need_role($u, 'admin'); remind_tick($u['club_id']);
    $club = q('SELECT name,currency,iban,iban_name,pay_note,remind_auto FROM clubs WHERE id=?', [$u['club_id']])->fetch(); $rest = date('Y-m-d H:i:s', strtotime('-' . REMIND_WA_REST . ' days')); $rows = [];
    $son = []; foreach (q('SELECT athlete_id,channel,MAX(created_at) at FROM dues_reminders WHERE club_id=? GROUP BY athlete_id,channel', [$u['club_id']])->fetchAll() as $x) $son[(int)$x['athlete_id']][$x['channel']] = $x['at'];
    foreach (remind_list($u, false) as $r) {
        $id = (int)$r['id']; $tel = (string)$r['guardian_phone']; $veli = (string)$r['guardian_name'];
        foreach (array_filter([$r['parent_user_id'], $r['parent2_user_id']]) as $p) { if ($tel !== '' && $veli !== '') break; $v = q('SELECT full_name,' . PHONE_SQL . ' phone FROM users WHERE club_id=? AND id=?', [$u['club_id'], $p])->fetch(); $tel = $tel ?: (string)$v['phone']; $veli = $veli ?: $v['full_name']; }
        $wa = $son[$id]['whatsapp'] ?? null;
        $rows[] = ['id' => $id, 'full_name' => $r['full_name'], 'group_name' => $r['group_name'], 'photo_v' => photo_version($r['photo_path']), 'parent_name' => $veli, 'phone' => $tel, 'debt' => lira($r['k']), 'months' => (int)$r['months'], 'days' => $r['days'], 'due_date' => $r['due_date'],
            'text' => remind_text($club, $r), 'app_at' => $son[$id]['app'] ?? null, 'whatsapp_at' => $wa, 'waiting' => $tel !== '' && $r['days'] > 0 && ($wa === null || $wa < $rest) ? 1 : 0];
    }
    return ['auto' => (int)$club['remind_auto'], 'rows' => $rows, 'steps' => [-REMIND_BEFORE, ...array_reverse(REMIND_STEPS)], 'rest_days' => REMIND_WA_REST, 'month' => late_collected($u['club_id'], date('Y-m'))
        + ['sent' => (int)q('SELECT COUNT(*) FROM dues_reminders WHERE club_id=? AND created_at>=?', [$u['club_id'], date('Y-m-01 00:00:00')])->fetchColumn()]];
}
function r_reminders_settings(array $u, array $b): array {
    need_role($u, 'admin'); $auto = empty($b['auto']) ? 0 : 1;
    q('UPDATE clubs SET remind_auto=?,remind_checked_on=NULL WHERE id=?', [$auto, $u['club_id']]); audit($u, 'reminder.settings', 'club', $u['club_id'], ['auto' => $auto]);
    return r_reminders($u);
}
/** Yönetici WhatsApp mesajını açtı; aynı veli bir hafta sıraya girmez. */
function r_reminder_sent(array $u, array $b): array {
    need_role($u, 'admin'); $id = (int)($b['athlete_id'] ?? 0); $r = array_values(array_filter(remind_list($u, false), fn($x) => (int)$x['id'] === $id))[0] ?? null;
    if (!$r) fail(Msg::NOT_FOUND, 404);
    if (!q("SELECT 1 FROM dues_reminders WHERE club_id=? AND athlete_id=? AND channel='whatsapp' AND created_at>=?", [$u['club_id'], $id, date('Y-m-d 00:00:00')])->fetchColumn()) { remind_log($u, $r, 'whatsapp'); audit($u, 'reminder.sent', 'athlete', $id); }
    return ['ok' => true];
}

// ---- Veli daveti --------------------------------------------------------------------

/** Velinin davet bağlantısı ve davetlerinin sayısı. Davet edilen çocuğun adı veliye verilmez. */
function r_invite(array $u): array {
    need_role($u, 'parent'); $c = q("SELECT code,name,trial_open,contact_phone,invite_open,invite_text FROM clubs WHERE id=?", [$u['club_id']])->fetch();
    $open = (int)$c['invite_open'] && (int)$c['trial_open'] && $c['contact_phone'] !== ''; if (!$open) return ['open' => 0];
    $t = q('SELECT token FROM parent_invites WHERE club_id=? AND user_id=?', [$u['club_id'], $u['id']])->fetchColumn();
    if (!$t && !$u['preview']) { $t = bin2hex(random_bytes(6)); q('INSERT INTO parent_invites(club_id,user_id,token,created_at) VALUES(?,?,?,?)', [$u['club_id'], $u['id'], $t, now()]); }
    $n = ['applied' => 0, 'came' => 0, 'joined' => 0, 'rewarded' => 0];
    foreach (q('SELECT status,rewarded_at FROM trial_requests WHERE club_id=? AND invited_by=?', [$u['club_id'], $u['id']])->fetchAll() as $r) { $n['applied']++; if (in_array($r['status'], ['came', 'joined'], true)) $n['came']++; if ($r['status'] === 'joined') $n['joined']++; if ($r['rewarded_at']) $n['rewarded']++; }
    return ['open' => 1, 'code' => $c['code'], 'club' => $c['name'], 'token' => $t ?: '', 'reward' => $c['invite_text'], 'counts' => $n];
}
function invite_owner(int $club, string $token): ?int {
    if (!preg_match('/^[a-f0-9]{12}$/', $token)) return null;
    $id = q('SELECT p.user_id FROM parent_invites p JOIN users x ON x.club_id=p.club_id AND x.id=p.user_id WHERE p.club_id=? AND p.token=? AND x.is_active=1', [$club, $token])->fetchColumn();
    return $id ? (int)$id : null;
}
function r_invites(array $u): array {
    need_role($u, 'admin'); $c = q('SELECT trial_open,invite_open,invite_text,invite_kurus FROM clubs WHERE id=?', [$u['club_id']])->fetch();
    $rows = q('SELECT r.id,r.child_name,r.status,r.created_at,r.rewarded_at,r.reward_note,r.invited_by,x.full_name inviter FROM trial_requests r JOIN users x ON x.club_id=r.club_id AND x.id=r.invited_by WHERE r.club_id=? ORDER BY r.id DESC LIMIT 300', [$u['club_id']])->fetchAll();
    $top = []; foreach ($rows as $r) { $top[$r['invited_by']] ??= ['name' => $r['inviter'], 'applied' => 0, 'joined' => 0]; $top[$r['invited_by']]['applied']++; if ($r['status'] === 'joined') $top[$r['invited_by']]['joined']++; }
    usort($top, fn($a, $b) => [$b['joined'], $b['applied']] <=> [$a['joined'], $a['applied']]);
    return ['settings' => ['open' => (int)$c['invite_open'], 'text' => $c['invite_text'], 'amount' => lira($c['invite_kurus'])], 'trial_open' => (int)$c['trial_open'], 'rows' => $rows, 'top' => array_slice($top, 0, 10)];
}
function r_invites_settings(array $u, array $b): array {
    need_role($u, 'admin'); $open = empty($b['open']) ? 0 : 1; $text = str_field($b, 'text', 150, false); $k = trim((string)($b['amount'] ?? '')) === '' ? 0 : kurus($b['amount'], 'Geçerli bir tutar girin.', true);
    if ($open && !(int)q('SELECT trial_open FROM clubs WHERE id=?', [$u['club_id']])->fetchColumn()) fail('Önce deneme başvurularını açın; davet edilen çocuk oradan başvurur.');
    q('UPDATE clubs SET invite_open=?,invite_text=?,invite_kurus=? WHERE id=?', [$open, $text, $k, $u['club_id']]); audit($u, 'invite.settings', 'club', $u['club_id'], ['open' => $open]);
    return r_invites($u);
}
/** Ödül: {discount:1} ise davet eden velinin en eski ödenmemiş aidatından düşer, değilse yalnız verildi diye işaretlenir. */
function r_invite_reward(array $u, array $b): array {
    need_role($u, 'admin');
    return tx(function () use ($u, $b) {
        $t = club_row($u, 'trial_requests', (int)($b['id'] ?? 0)); if (!$t['invited_by'] || $t['status'] !== 'joined') fail('Ödül, davet edilen çocuk kadroya alınınca verilir.');
        $note = 'Ödül verildi'; $veli = (int)$t['invited_by'];
        // Koşul güncellemede; iki yönetici aynı anda basarsa indirim bir kez yapılır.
        if (!q('UPDATE trial_requests SET rewarded_at=? WHERE club_id=? AND id=? AND rewarded_at IS NULL', [now(), $u['club_id'], $t['id']])->rowCount()) fail('Bu davetin ödülü verilmiş.', 409);
        if (!empty($b['discount'])) {
            $k = (int)q('SELECT invite_kurus FROM clubs WHERE id=?', [$u['club_id']])->fetchColumn(); if ($k <= 0) fail('Davet ayarlarına indirim tutarı yazın.');
            $c = q('SELECT c.id FROM dues_charges c JOIN athletes a ON a.club_id=c.club_id AND a.id=c.athlete_id WHERE c.club_id=? AND a.deleted_at IS NULL AND (a.parent_user_id=? OR a.parent2_user_id=?) AND c.amount_kurus>' . PAID_SQL . ' ORDER BY c.due_date,c.id LIMIT 1', [$u['club_id'], $veli, $veli])->fetchColumn();
            if (!$c) fail('Bu velinin ödenmemiş aidatı yok. Yeni aidat yazılınca indirebilir ya da ödülü elden verebilirsiniz.', 409);
            $x = charge_lock(['sport' => null, 'all_sports' => true] + $u, (int)$c); $az = min($k, (int)$x['amount_kurus'] - (int)$x['paid']);
            q('UPDATE dues_charges SET amount_kurus=amount_kurus-?,discount_kurus=discount_kurus+? WHERE club_id=? AND id=?', [$az, $az, $u['club_id'], $c]);
            audit($u, 'dues.charge', 'charge', (int)$c, ['old' => (int)$x['amount_kurus'], 'new' => (int)$x['amount_kurus'] - $az, 'invite' => (int)$t['id']]);
            $note = tr_period($x['period']) . ' aidatından ' . number_format($az / 100, 2, ',', '.') . ' indirildi';
        }
        q('UPDATE trial_requests SET reward_note=? WHERE club_id=? AND id=?', [$note, $u['club_id'], $t['id']]);
        notify($u, [$veli], 'invite', 'Davet ödülünüz verildi', $note); audit($u, 'invite.reward', 'user', $veli);
        return r_invites($u);
    });
}

// ---- Kazanç paneli ------------------------------------------------------------------

/** Günü geçmiş aidatlardan, hatırlatmadan sonraki 30 gün içinde ödenenler. Kendiliğinden zamanında ödenen sayılmaz. */
function late_collected(int $club, string $period): array {
    $from = "$period-01"; $to = date('Y-m-t', strtotime($from)); $when = [];
    foreach (q('SELECT athlete_id,created_at FROM dues_reminders WHERE club_id=? AND created_at>=? AND created_at<=?', [$club, date('Y-m-d 00:00:00', strtotime("$from -" . REMIND_EFFECT . ' days')), "$to 23:59:59"])->fetchAll() as $r) $when[(int)$r['athlete_id']][] = substr($r['created_at'], 0, 10);
    $k = 0; $kim = [];
    if ($when) foreach (q('SELECT p.amount_kurus,p.paid_on,c.athlete_id,c.due_date FROM dues_payments p JOIN dues_charges c ON c.club_id=p.club_id AND c.id=p.charge_id WHERE p.club_id=? AND p.cancelled_at IS NULL AND p.paid_on BETWEEN ? AND ? AND p.paid_on>c.due_date', [$club, $from, $to])->fetchAll() as $p)
        foreach ($when[(int)$p['athlete_id']] ?? [] as $d) if ($d <= $p['paid_on'] && $d >= date('Y-m-d', strtotime($p['paid_on'] . ' -' . REMIND_EFFECT . ' days'))) { $k += (int)$p['amount_kurus']; $kim[(int)$p['athlete_id']] = true; break; }
    return ['amount' => lira($k), 'count' => count($kim)];
}
/** Deneme başvurusundan kadroya giren çocuklar ve o ay ödedikleri. */
function joined_by_app(int $club, string $period): array {
    $from = "$period-01"; $to = date('Y-m-t', strtotime($from));
    $rows = q("SELECT a.id,r.invited_by FROM trial_requests r JOIN athletes a ON a.club_id=r.club_id AND a.id=r.athlete_id WHERE r.club_id=? AND r.status='joined' AND a.created_at BETWEEN ? AND ?", [$club, "$from 00:00:00", "$to 23:59:59"])->fetchAll();
    $pay = (int)q("SELECT COALESCE(SUM(p.amount_kurus),0) FROM dues_payments p JOIN dues_charges c ON c.club_id=p.club_id AND c.id=p.charge_id WHERE p.club_id=? AND p.cancelled_at IS NULL AND p.paid_on BETWEEN ? AND ? AND p.paid_on<=c.due_date
                   AND EXISTS(SELECT 1 FROM trial_requests r WHERE r.club_id=c.club_id AND r.athlete_id=c.athlete_id AND r.status='joined')", [$club, $from, $to])->fetchColumn();
    return ['count' => count($rows), 'invited' => count(array_filter($rows, fn($r) => $r['invited_by'])), 'paid' => lira($pay)];
}
/** Uygulamanın kulübe getirdiği: yeni sporcular, hatırlatmayla gelen ödemeler ve geri dönenler. Bütün kulüp içindir. */
function r_earnings(array $u, array $qy): array {
    need_role($u, 'admin'); $club = $u['club_id']; $p = period_field($qy, 'period', date('Y-m')); if ($p > date('Y-m')) fail('Gelecek ay seçilemez.');
    $ay = function (string $p) use ($club) { $l = late_collected($club, $p); $j = joined_by_app($club, $p); return ['period' => $p, 'athletes' => $j['count'], 'invited' => $j['invited'], 'late' => $l['amount'], 'late_count' => $l['count'], 'new_paid' => $j['paid'], 'total' => round($l['amount'] + $j['paid'], 2)]; };
    $from = "$p-01"; $to = date('Y-m-t', strtotime($from));
    $back = q('SELECT COUNT(*) FROM retention_contacts k WHERE k.club_id=? AND k.contacted_at BETWEEN ? AND ? AND EXISTS(SELECT 1 FROM attendance x JOIN trainings t ON t.club_id=x.club_id AND t.id=x.training_id WHERE x.club_id=k.club_id AND x.athlete_id=k.athlete_id AND x.status IN (\'present\',\'late\') AND t.training_date>SUBSTR(k.contacted_at,1,10) AND ' . DONE_SQL . ')', [$club, "$from 00:00:00", "$to 23:59:59"])->fetchColumn();
    $trend = []; for ($i = 5; $i >= 0; $i--) $trend[] = $ay(date('Y-m', strtotime("$from -$i months")));
    $c = q('SELECT trial_open,remind_auto,invite_open FROM clubs WHERE id=?', [$club])->fetch();
    return ['month' => end($trend), 'trend' => $trend, 'won_back' => (int)$back, 'applied' => (int)q('SELECT COUNT(*) FROM trial_requests WHERE club_id=? AND created_at BETWEEN ? AND ?', [$club, "$from 00:00:00", "$to 23:59:59"])->fetchColumn(),
        'setup' => ['trial' => (int)$c['trial_open'], 'remind' => (int)$c['remind_auto'], 'invite' => (int)$c['invite_open']], 'effect_days' => REMIND_EFFECT];
}
