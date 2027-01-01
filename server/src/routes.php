<?php
declare(strict_types=1);
require_once __DIR__ . '/core.php';
require_once __DIR__ . '/matches.php';
require_once __DIR__ . '/notify.php';
require_once __DIR__ . '/dues.php';
require_once __DIR__ . '/passive.php';
require_once __DIR__ . '/panel.php';
require_once __DIR__ . '/insights.php';
require_once __DIR__ . '/theme.php';
require_once __DIR__ . '/family.php';
require_once __DIR__ . '/preview.php';
require_once __DIR__ . '/demo.php';
require_once __DIR__ . '/mail.php';
require_once __DIR__ . '/codes.php';
require_once __DIR__ . '/trial.php';
require_once __DIR__ . '/live.php';
require_once __DIR__ . '/retention.php';
require_once __DIR__ . '/growth.php';
require_once __DIR__ . '/player.php';
require_once __DIR__ . '/daily.php';

const ATTENDANCE_STATES = ['present', 'absent', 'excused', 'late'];

/** Tek giriş noktası. Dönen dizi JSON "data" alanı olur; hata ApiError olarak fırlatılır. */
function handle(string $method, string $route, array $query, array $body, ?string $token): array {
    if ($route === 'login' && $method === 'POST') return r_login($body);
    if ($route === 'login-code' && $method === 'POST') return r_login_code($body);
    if ($method === 'POST' && $route === 'code/check') return r_code_check($body);
    if ($method === 'POST' && $route === 'code/start') return r_code_start($body);
    if ($method === 'POST' && $route === 'code/confirm') return r_code_confirm($body);
    if ($method === 'GET' && $route === 'trial/clubs') return r_trial_clubs();
    if ($method === 'GET' && $route === 'trial/club') return r_trial_club($query);
    if ($method === 'GET' && $route === 'trial/logo') return r_trial_logo($query);
    if ($method === 'POST' && $route === 'trial/apply') return r_trial_apply($body);
    if ($method === 'GET' && $route === 'media') return r_media($query);
    $u = auth_user($token);
    $key = $method . ' ' . $route;
    if (license_sync($u['club_id'])) $u = auth_user($token);
    if ($key !== 'POST logout' && ($lisans = license_error($u['club_id']))) {
        // Yenilenen lisans beklemeden açılsın.
        if (!license_sync($u['club_id'], true) || ($lisans = license_error($u['club_id']))) fail($lisans, 402);
        $u = auth_user($token);
    }
    // Yönetici başkasının ekranına yalnız bakar; onun adına yanıt veremez, kayıt değiştiremez.
    if ($u['preview'] && $method !== 'GET' && !in_array($key, ['POST logout', 'POST club/sport'], true)) fail('Önizlemedesiniz, burada değişiklik yapılmaz.', 403);
    passive_tick($u['club_id']); remind_tick($u['club_id']); player_tick($u['club_id']); exam_tick($u['club_id']);
    return match ($key) {
        'POST logout' => r_logout($token),
        'GET me' => r_me($u),
        'POST club' => r_club_save($u, $body),
        'GET groups' => r_groups($u, !empty($query['all'])),
        'POST groups' => r_group_save($u, $body),
        'GET venues' => r_venues($u),
        'POST venues' => r_venue_save($u, $body),
        'GET schedules' => r_schedules($u, $query),
        'POST schedules' => r_schedule_save($u, $body),
        'POST schedules/delete' => r_schedule_delete($u, $body),
        'GET users' => r_users($u, $query),
        'POST users' => r_user_save($u, $body),
        'POST users/password' => r_user_password($u, $body),
        'GET athletes' => r_athletes($u, $query),
        'POST athletes' => r_athlete_save($u, $body),
        'GET codes' => r_codes($u, $query),
        'POST codes/fill' => r_codes_fill($u),
        'POST codes/reset' => r_code_reset($u, $body),
        'POST family/add' => r_family_add($u, $body),
        'POST athletes/import' => (function () use ($u, $body) { try { return r_athletes_import($u, $body); } catch (ImportErrors $e) { return ['added' => 0, 'ids' => [], 'skipped' => [], 'without_code' => 0, 'errors' => $e->rows]; } })(),
        'GET trainings' => r_trainings($u, $query),
        'POST trainings' => r_training_save($u, $body),
        'POST trainings/generate' => r_training_generate($u, $body),
        'GET child-trainings' => r_child_trainings($u, $query),
        'POST trainings/reply' => r_training_reply($u, $body),
        'POST trainings/cancel' => r_training_cancel($u, $body),
        'GET attendance' => r_attendance($u, $query),
        'POST attendance' => r_attendance_save($u, $body),
        'POST attendance/complete' => r_attendance_complete($u, $body),
        'POST attendance/approve' => r_attendance_approve($u, $body),
        'GET corrections' => r_corrections($u),
        'POST corrections' => r_correction_request($u, $body),
        'POST corrections/decide' => r_correction_decide($u, $body),
        'GET athlete-attendance' => r_athlete_attendance($u, $query),
        'POST athletes/account' => r_athlete_account($u, $body),
        'POST athletes/photo' => r_athlete_photo_save($u, $body),
        'GET athlete-photo' => r_athlete_photo($u, $query),
        'GET home' => r_home($u),
        'GET matches' => r_matches($u, $query),
        'POST matches' => r_match_save($u, $body),
        'GET match' => r_match($u, $query),
        'POST matches/result' => r_match_result($u, $body),
        'POST matches/squad' => r_match_squad($u, $body),
        'POST matches/cancel' => r_match_cancel($u, $body),
        'POST matches/delete' => r_match_delete($u, $body),
        'GET matches/live' => r_match_live($u, $query),
        'POST matches/live' => r_match_live_save($u, $body),
        'GET trials' => r_trials($u),
        'POST trials' => r_trial_save($u, $body),
        'POST trials/settings' => r_trial_settings($u, $body),
        'POST trials/delete' => r_trial_delete($u, $body),
        'GET earnings' => r_earnings($u, $query),
        'GET reminders' => r_reminders($u),
        'POST reminders/settings' => r_reminders_settings($u, $body),
        'POST reminders/sent' => r_reminder_sent($u, $body),
        'GET invite' => r_invite($u),
        'GET invites' => r_invites($u),
        'POST invites/settings' => r_invites_settings($u, $body),
        'POST invites/reward' => r_invite_reward($u, $body),
        'GET card' => r_card($u, $query),
        'GET cards' => r_cards($u, $query),
        'POST card' => r_card_save($u, $body),
        'GET league' => r_league($u, $query),
        'GET tasks' => r_tasks($u, $query),
        'POST tasks' => r_task_save($u, $body),
        'POST tasks/delete' => r_task_delete($u, $body),
        'POST tasks/upload' => r_task_upload($u, $body),
        'GET tasks/videos' => r_task_videos($u, $query),
        'POST tasks/review' => r_task_review($u, $body),
        'GET tasks/video-link' => r_task_video_link($u, $query),
        'GET letter' => r_letter($u, $query),
        'GET season' => r_season($u, $query),
        'GET handover' => r_handover($u, $query),
        'POST handover' => r_handover_save($u, $body),
        'GET daily/settings' => r_daily_settings($u),
        'POST daily/settings' => r_daily_settings_save($u, $body),
        'GET carpools' => r_carpools($u),
        'POST carpools' => r_carpool_save($u, $body),
        'POST carpools/leave' => r_carpool_leave($u, $body),
        'POST carpools/ride' => r_carpool_ride($u, $body),
        'GET exams' => r_exams($u, $query),
        'POST exams' => r_exam_save($u, $body),
        'POST exams/delete' => r_exam_delete($u, $body),
        'POST exams/plan' => r_exam_plan($u, $body),
        'POST exams/decide' => r_exam_decide($u, $body),
        'POST ask' => r_ask($u, $body),
        'GET answers' => r_answers($u),
        'POST answers' => r_answer_save($u, $body),
        'POST answers/delete' => r_answer_delete($u, $body),
        'GET weather' => r_weather($u),
        'GET risks' => r_risks($u),
        'POST risks/contact' => r_risk_contact($u, $body),
        'GET news' => r_news($u, $query),
        'POST news' => r_news_save($u, $body),
        'POST news/delete' => r_news_delete($u, $body),
        'GET news-photo' => r_news_photo($u, $query),
        'GET matches/summary' => r_match_summary($u),
        'POST matches/points' => r_match_points($u, $body),
        'GET calendar' => r_calendar($u, $query),
        'GET stats' => r_stats($u, $query),
        'GET athlete-card' => r_athlete_card($u, $query),
        'POST athletes/erase' => r_athlete_erase($u, $body),
        'POST club/logo' => r_club_logo_save($u, $body),
        'POST club/theme' => r_club_theme($u, $body),
        'GET sports' => r_sports($u),
        'POST club/sport' => r_club_sport($u, $body, (string)$token),
        'GET preview' => r_preview_people($u),
        'POST preview' => r_preview_start($u, $body),
        'GET club-logo' => r_club_logo($u),
        'GET dues' => r_dues($u, $query),
        'GET dues/athlete' => r_dues_athlete($u, $query),
        'POST dues/generate' => r_dues_generate($u, $body),
        'POST dues/pay' => r_dues_pay($u, $body),
        'POST dues/pay-many' => r_dues_pay_many($u, $body),
        'POST dues/no-passive' => r_dues_no_passive($u, $body),
        'POST dues/pay-cancel' => r_dues_pay_cancel($u, $body),
        'POST dues/charge' => r_dues_charge($u, $body),
        'POST dues/custom' => r_dues_custom($u, $body),
        'POST dues/remind' => r_dues_remind($u, $body),
        'POST dues/passivate' => r_dues_passivate($u, $body),
        'GET passive' => r_passive($u),
        'POST passive/settings' => r_passive_settings($u, $body),
        'POST passive/activate' => r_passive_activate($u, $body),
        'GET panel' => r_panel($u),
        'GET history' => r_history($u, $query),
        'GET teams' => r_teams($u),
        'GET exemptions' => r_exemptions($u),
        'POST exemptions' => r_exemption_save($u, $body),
        'POST exemptions/delete' => r_exemption_delete($u, $body),
        'GET cash' => r_cash($u, $query),
        'POST cash' => r_cash_save($u, $body),
        'POST cash/cancel' => r_cash_cancel($u, $body),
        'GET notifications' => r_notifications($u),
        'POST notifications/read' => r_notifications_read($u, $body),
        'POST demo/fill' => r_demo_fill($u, (string)$token),
        default => fail('Bilinmeyen istek.', 404),
    };
}

// ---- Giriş -----------------------------------------------------------------

/** Kişiye yeni oturum anahtarı verir. */
function open_session(array $u): array {
    $token = bin2hex(random_bytes(32)); $days = (int)(App::$config['token_days'] ?? 30);
    q('INSERT INTO auth_tokens(token_hash,club_id,user_id,expires_at,created_at) VALUES(?,?,?,?,?)', [hash('sha256', $token), $u['club_id'], $u['id'], date('Y-m-d H:i:s', time() + $days * 86400), now()]);
    return ['auth' => ['token_type' => 'Bearer', 'access_token' => $token]];
}
/** Kullanıcı adı (ya da telefon) ve şifreyle; kulüp kodu gönderilirse kulüp kodu, telefon ve şifreyle giriş. */
function r_login(array $b): array {
    $password = (string)($b['password'] ?? ''); $since = date('Y-m-d H:i:s', time() - 900);
    if (isset($b['username']) && trim((string)($b['club_code'] ?? '')) === '') {
        $name = username_norm(str_field($b, 'username', 60)); $isPhone = (bool)preg_match('/^[+\d][\d\s()-]{6,}$/', $name); if ($isPhone) $name = phone_norm($name);
        $key = 'ad:' . $name; $wrong = 'Kullanıcı adı ya da şifre hatalı.';
        // Aynı telefon birkaç kulüpte olabilir; şifresi tutan tek hesap açılır.
        $list = q('SELECT u.* FROM users u JOIN clubs c ON c.id=u.club_id WHERE c.is_active=1 AND u.is_active=1 AND ' . ($isPhone ? 'u.phone' : 'u.username') . '=? LIMIT 6', [$name])->fetchAll();
    } else {
        $code = strtolower(str_field($b, 'club_code', 40)); $phone = phone_norm(str_field($b, 'phone', 25));
        $key = $code . ':' . $phone; $wrong = 'Kulüp kodu, telefon ya da şifre hatalı.';
        $list = q('SELECT u.* FROM users u JOIN clubs c ON c.id=u.club_id WHERE c.code=? AND c.is_active=1 AND u.phone=? AND u.is_active=1', [$code, $phone])->fetchAll();
    }
    if ((int)q('SELECT COUNT(*) FROM login_attempts WHERE login_key=? AND created_at>?', [$key, $since])->fetchColumn() >= 8)
        fail('Çok fazla hatalı deneme. 15 dakika sonra tekrar deneyin.', 429);
    $ok = array_values(array_filter($list, fn($x) => password_verify($password, $x['password_hash'])));
    if (!$ok) { q('INSERT INTO login_attempts(login_key,created_at) VALUES(?,?)', [$key, now()]); fail($wrong, 401); }
    if (count($ok) > 1) fail('Bu telefon birden çok kulüpte kayıtlı. Kulüp Yönetim Hesabı bölümünden kulüp koduyla girin.', 409);
    return open_session($ok[0]);
}
function r_logout(?string $token): array { q('DELETE FROM auth_tokens WHERE token_hash=?', [hash('sha256', (string)$token)]); return ['ok' => true]; }

function r_me(array $u): array {
    $club = q('SELECT id,code,name,sport,sport_confirmed,logo_path,logo_colors,color_primary,color_secondary,currency,dues_amount,dues_day,passive_after_days,sibling_discount,dues_auto,iban,iban_name,pay_note,contact_phone FROM clubs WHERE id=?', [$u['club_id']])->fetch();
    $club['logo_v'] = photo_version($club['logo_path']); unset($club['logo_path']);
    $list = array_map('sport_template', user_sports($u));
    // Tek branşlı kulüpte seçilecek bir şey yoktur.
    if (count($list) === 1) $club['sport_confirmed'] = 1;
    // Branşının rengini kullanan kulüp, hangi branşa bakılıyorsa onun rengini alır.
    $renk = [strtoupper($club['color_primary']), strtoupper($club['color_secondary'])];
    if (in_array($renk, array_column(array_intersect_key(SPORTS, license_sports($u['club_id'])), 'colors'), true)) [$club['color_primary'], $club['color_secondary']] = SPORTS[$u['sport']]['colors'];
    return ['user' => $u, 'club' => $club, 'sport' => sport_template($u['sport']), 'sports' => $list, 'groups' => r_groups($u)['rows']];
}

// ---- Kulüp kurulumu ----------------------------------------------------------

function r_club_save(array $u, array $b): array {
    need_role($u, 'admin');
    $name = str_field($b, 'name', 150);
    // Görünüm ayrı sayfadan değişir; bu formdan renk gelmezse kayıtlı renk kalır.
    $theme = q('SELECT color_primary,color_secondary FROM clubs WHERE id=?', [$u['club_id']])->fetch();
    $c1 = str_field($b, 'color_primary', 9, false) ?: $theme['color_primary'];
    $c2 = str_field($b, 'color_secondary', 9, false) ?: $theme['color_secondary'];
    foreach ([$c1, $c2] as $c) if (!preg_match('/^#[0-9A-Fa-f]{6}$/', $c)) fail('Renk #RRGGBB biçiminde olmalı.');
    $currency = strtoupper(str_field($b, 'currency', 3, false) ?: 'TRY');
    if (!preg_match('/^[A-Z]{3}$/', $currency)) fail('Para birimi üç harfli kod olmalı (ör. TRY).');
    $amount = (float)($b['dues_amount'] ?? 0); $day = (int)($b['dues_day'] ?? 1);
    if ($amount < 0 || $amount > 100000000) fail('Aidat tutarı geçersiz.');
    if ($day < 1 || $day > 28) fail('Ödeme günü 1 ile 28 arasında olmalı.');
    // Eski uygulama bu alanları göndermez; o durumda kayıtlı değer korunur.
    $old = q('SELECT passive_after_days,sibling_discount,dues_auto,iban,iban_name,pay_note,contact_phone FROM clubs WHERE id=?', [$u['club_id']])->fetch();
    if ((int)($b['passive_after_days'] ?? $old['passive_after_days']) !== (int)$old['passive_after_days']) fail('Pasife düşme ayarı artık Yönetim bölümündeki Pasif sporcular sayfasından değiştirilir.');
    $sibling = (int)($b['sibling_discount'] ?? $old['sibling_discount']); $auto = array_key_exists('dues_auto', $b) ? (empty($b['dues_auto']) ? 0 : 1) : (int)$old['dues_auto'];
    if ($sibling < 0 || $sibling > 100) fail('Kardeş indirimi yüzde 0 ile 100 arasında olmalı.');
    $b += $old;
    $iban = iban_field((string)$b['iban']); $ibanName = str_field($b, 'iban_name', 150, false); $payNote = str_field($b, 'pay_note', 255, false);
    $contact = trim((string)$b['contact_phone']) === '' ? '' : phone_norm((string)$b['contact_phone']);
    q('UPDATE clubs SET name=?,color_primary=?,color_secondary=?,currency=?,dues_amount=?,dues_day=?,sibling_discount=?,dues_auto=?,iban=?,iban_name=?,pay_note=?,contact_phone=? WHERE id=?',
      [$name, $c1, $c2, $currency, $amount, $day, $sibling, $auto, $iban, $ibanName, $payNote, $contact, $u['club_id']]);
    audit($u, 'club.save', 'club', $u['club_id']);
    return r_me($u);
}

/** Bakılan branşın grupları; $all ise ulaşılabilen bütün branşların grupları. */
function r_groups(array $u, bool $all = false): array {
    $args = [$u['club_id']];
    $rows = q('SELECT id,name,sport,birth_year_from,birth_year_to,is_active FROM club_groups g WHERE club_id=?' . group_filter_sql($u, 'g.id', $args, $all) . ' ORDER BY name', $args)->fetchAll();
    foreach ($rows as &$r) $r['sport_label'] = sport_template($r['sport'])['label'];
    return ['rows' => $rows];
}
function r_group_save(array $u, array $b): array {
    need_role($u, 'admin');
    $name = str_field($b, 'name', 100);
    $from = ($b['birth_year_from'] ?? '') === '' ? null : (int)$b['birth_year_from'];
    $to = ($b['birth_year_to'] ?? '') === '' ? null : (int)$b['birth_year_to'];
    $active = empty($b['is_active']) && array_key_exists('is_active', $b) ? 0 : 1;
    $id = (int)($b['id'] ?? 0); $old = $id ? club_row($u, 'club_groups', $id) : null; if ($old) need_group($u, $id);
    // Branş gönderilmezse var olan grubun branşı, yeni grupta bakılan branş geçerlidir.
    $sport = (string)($b['sport'] ?? '') ?: ($old['sport'] ?? $u['sport']);
    if (!in_array($sport, user_sports($u), true)) fail('Bu branş için lisansınız yok.', 403);
    $dupe = q('SELECT sport FROM club_groups WHERE club_id=? AND name=? AND id<>?', [$u['club_id'], $name, $id])->fetchColumn();
    if ($dupe !== false) fail($dupe === $sport ? 'Bu adla bir grup var.' : 'Bu ad başka bir branşın grubunda kullanılıyor. Branşı ekleyin, ör. ' . $name . ' ' . SPORTS[$sport]['label'] . '.', 409);
    if ($old && $old['sport'] !== $sport) license_guard($u, fn() => q('UPDATE club_groups SET sport=? WHERE club_id=? AND id=?', [$sport, $u['club_id'], $id]));
    if ($id) { q('UPDATE club_groups SET sport=?,name=?,birth_year_from=?,birth_year_to=?,is_active=? WHERE club_id=? AND id=?', [$sport, $name, $from, $to, $active, $u['club_id'], $id]); }
    else { q('INSERT INTO club_groups(club_id,sport,name,birth_year_from,birth_year_to,is_active) VALUES(?,?,?,?,?,?)', [$u['club_id'], $sport, $name, $from, $to, $active]); $id = (int)App::$pdo->lastInsertId(); }
    audit($u, 'group.save', 'group', $id);
    return ['id' => $id];
}

function r_venues(array $u): array {
    need_role($u, 'admin', 'coach');
    return ['rows' => q('SELECT id,name,address,is_active,outdoor FROM venues WHERE club_id=? ORDER BY name', [$u['club_id']])->fetchAll()];
}
function r_venue_save(array $u, array $b): array {
    need_role($u, 'admin');
    $name = str_field($b, 'name', 150); $id = (int)($b['id'] ?? 0);
    $active = empty($b['is_active']) && array_key_exists('is_active', $b) ? 0 : 1;
    if (q('SELECT id FROM venues WHERE club_id=? AND name=? AND id<>?', [$u['club_id'], $name, $id])->fetchColumn()) fail('Bu adla bir saha var.', 409);
    // Adres, "enlem,boylam" ya da haritadan kopyalanan https bağlantısı olabilir.
    $address = str_field($b, 'address', 300, false);
    if (preg_match('#^\s*[a-z][a-z0-9+.-]*:#i', $address) && !preg_match('#^https://[^\s]+$#i', $address)) fail('Harita bağlantısı https:// ile başlamalı.');
    if ($id) { $old = club_row($u, 'venues', $id); if (!array_key_exists('address', $b)) $address = $old['address']; q('UPDATE venues SET name=?,address=?,is_active=? WHERE club_id=? AND id=?', [$name, $address, $active, $u['club_id'], $id]); }
    else { q('INSERT INTO venues(club_id,name,address,is_active) VALUES(?,?,?,?)', [$u['club_id'], $name, $address, $active]); $id = (int)App::$pdo->lastInsertId(); }
    if (array_key_exists('outdoor', $b)) q('UPDATE venues SET outdoor=? WHERE club_id=? AND id=?', [$b['outdoor'] === null || $b['outdoor'] === '' ? null : ((int)$b['outdoor'] ? 1 : 0), $u['club_id'], $id]);
    return ['id' => $id];
}

function r_schedules(array $u, array $qy): array {
    need_role($u, 'admin', 'coach');
    $args = [$u['club_id']];
    $sql = 'SELECT s.id,s.group_id,g.name group_name,s.venue_id,v.name venue_name,s.weekday,s.start_time,s.duration_minutes
            FROM schedules s JOIN club_groups g ON g.club_id=s.club_id AND g.id=s.group_id
            LEFT JOIN venues v ON v.club_id=s.club_id AND v.id=s.venue_id WHERE s.club_id=?' . group_filter_sql($u, 's.group_id', $args);
    if (!empty($qy['group_id'])) { $sql .= ' AND s.group_id=?'; $args[] = (int)$qy['group_id']; }
    return ['rows' => q($sql . ' ORDER BY s.weekday,s.start_time', $args)->fetchAll()];
}
function r_schedule_save(array $u, array $b): array {
    need_role($u, 'admin');
    $group = (int)($b['group_id'] ?? 0); club_row($u, 'club_groups', $group); need_group($u, $group);
    $venue = empty($b['venue_id']) ? null : (int)$b['venue_id']; if ($venue) club_row($u, 'venues', $venue);
    $weekday = (int)($b['weekday'] ?? 0); if ($weekday < 1 || $weekday > 7) fail('Gün seçin.');
    $start = time_field($b, 'start_time'); $dur = duration_field($b);
    q('INSERT INTO schedules(club_id,group_id,venue_id,weekday,start_time,duration_minutes) VALUES(?,?,?,?,?,?)', [$u['club_id'], $group, $venue, $weekday, $start, $dur]);
    return ['id' => (int)App::$pdo->lastInsertId()];
}
function r_schedule_delete(array $u, array $b): array {
    need_role($u, 'admin'); $id = (int)($b['id'] ?? 0); need_group($u, (int)club_row($u, 'schedules', $id)['group_id']);
    q('DELETE FROM schedules WHERE club_id=? AND id=?', [$u['club_id'], $id]);
    return ['ok' => true];
}
function duration_field(array $b): int {
    $d = (int)($b['duration_minutes'] ?? 60);
    if ($d < 15 || $d > 480) fail('Süre 15 ile 480 dakika arasında olmalı.');
    return $d;
}

// ---- Üyeler ve roller -------------------------------------------------------

function r_users(array $u, array $qy): array {
    need_role($u, 'admin');
    $args = [$u['club_id']]; $sql = 'SELECT id,role,full_name,' . PHONE_SQL . ' phone,username,is_active FROM users WHERE club_id=?';
    if (!empty($qy['role'])) { $sql .= ' AND role=?'; $args[] = (string)$qy['role']; }
    $rows = q($sql . ' ORDER BY full_name', $args)->fetchAll();
    foreach ($rows as &$r) if ($r['role'] === 'coach')
        $r['group_ids'] = array_map('intval', q('SELECT group_id FROM coach_groups WHERE club_id=? AND user_id=?', [$u['club_id'], $r['id']])->fetchAll(PDO::FETCH_COLUMN));
    return ['rows' => $rows];
}
/** Kendi telefonunu yazmadan kaydolan sporcunun yer tutucusu korunur. */
function user_phone_field(array $u, array $b): string {
    if (trim((string)($b['phone'] ?? '')) === '' && !empty($b['id']) && str_starts_with($p = (string)club_row($u, 'users', (int)$b['id'])['phone'], 'x')) return $p;
    return phone_norm(str_field($b, 'phone', 25));
}
function r_user_save(array $u, array $b): array {
    need_role($u, 'admin');
    $name = str_field($b, 'full_name', 150); $phone = user_phone_field($u, $b);
    $role = (string)($b['role'] ?? ''); if (!in_array($role, ['admin', 'coach', 'parent', 'athlete'], true)) fail('Rol seçin.');
    $id = (int)($b['id'] ?? 0);
    return license_guard($u, function () use ($u, $b, $name, $phone, $role, $id) {
        $initial = null;
        if ($id) {
            $old = club_row($u, 'users', $id);
            $active = empty($b['is_active']) && array_key_exists('is_active', $b) ? 0 : 1;
            if ($id === $u['id'] && (!$active || $role !== 'admin')) fail('Kendi yönetici hesabınızı kapatamaz ya da rolünü değiştiremezsiniz.');
            if (q('SELECT 1 FROM users WHERE club_id=? AND phone=? AND id<>?', [$u['club_id'], $phone, $id])->fetchColumn()) fail('Bu telefonla kayıtlı bir üye var.', 409);
            q('UPDATE users SET full_name=?,phone=?,role=?,is_active=? WHERE club_id=? AND id=?', [$name, $phone, $role, $active, $u['club_id'], $id]);
            // Sporcu hesabı bir sporcu kaydına bağlıdır; rolü değişirse başka çocukların bilgisine ulaşabilir ya da bağ kopar.
            if ($old['role'] !== $role && in_array('athlete', [$old['role'], $role], true) && q('SELECT 1 FROM athletes WHERE club_id=? AND (parent_user_id=? OR parent2_user_id=? OR user_id=?)', [$u['club_id'], $id, $id, $id])->fetchColumn()) fail('Bu hesap bir sporcuya bağlı, rolü değiştirilemez.');
            if (!$active || $old['role'] !== $role) q('DELETE FROM auth_tokens WHERE club_id=? AND user_id=?', [$u['club_id'], $id]);
        } else {
            $initial = trim((string)($b['password'] ?? '')) ?: temp_password();
            $id = create_user($u['club_id'], $role, $name, $phone, $initial);
        }
        // Formda görünmeyen (yetkisi kalkmış branştaki) grupların kaydı korunur.
        $args = [$u['club_id'], $id]; $acik = $role === 'coach' ? group_filter_sql($u, 'group_id', $args, true) : '';
        q('DELETE FROM coach_groups WHERE club_id=? AND user_id=?' . $acik, $args);
        if ($role === 'coach') foreach (array_unique(array_map('intval', (array)($b['group_ids'] ?? []))) as $gid) {
            club_row($u, 'club_groups', $gid); if (q('SELECT 1 FROM coach_groups WHERE club_id=? AND user_id=? AND group_id=?', [$u['club_id'], $id, $gid])->fetchColumn()) continue;
            need_group($u, $gid);
            q('INSERT INTO coach_groups(club_id,user_id,group_id) VALUES(?,?,?)', [$u['club_id'], $id, $gid]);
        }
        audit($u, 'user.save', 'user', $id, ['role' => $role]);
        return ['id' => $id, 'initial_password' => $initial, 'login_code' => $initial === null || trim((string)($b['password'] ?? '')) !== '' ? null : issue_login_code($u, $id)];
    });
}
function r_user_password(array $u, array $b): array {
    $id = (int)($b['id'] ?? $u['id']);
    if ($id !== $u['id']) { need_role($u, 'admin'); club_row($u, 'users', $id); $new = temp_password(); }
    else {
        $cur = q('SELECT password_hash FROM users WHERE club_id=? AND id=?', [$u['club_id'], $id])->fetchColumn();
        if (!password_verify((string)($b['current_password'] ?? ''), (string)$cur)) fail('Mevcut şifre hatalı.');
        $new = (string)($b['new_password'] ?? ''); if (mb_strlen($new) < 8) fail('Şifre en az 8 karakter olmalı.');
    }
    q('UPDATE users SET password_hash=? WHERE club_id=? AND id=?', [password_hash($new, PASSWORD_DEFAULT), $u['club_id'], $id]);
    if ($id !== $u['id']) q('DELETE FROM auth_tokens WHERE club_id=? AND user_id=?', [$u['club_id'], $id]);
    audit($u, 'user.password', 'user', $id);
    return $id !== $u['id'] ? ['initial_password' => $new, 'login_code' => issue_login_code($u, $id)] : ['ok' => true];
}

// ---- Sporcular ---------------------------------------------------------------

function r_athletes(array $u, array $qy): array {
    $args = [$u['club_id']];
    $done = "FROM attendance x JOIN trainings t ON t.club_id=x.club_id AND t.id=x.training_id WHERE x.club_id=a.club_id AND x.athlete_id=a.id AND t.status IN ('completed','approved')";
    $sql = "SELECT a.id,a.full_name,a.birth_date,a.group_id,g.name group_name,g.sport,a.guardian_name,a.guardian_phone,a.photo_path,a.is_active,a.jersey_no,a.position,a.no_passive,CASE WHEN a.user_id IS NULL THEN 0 ELSE 1 END has_account,CASE WHEN COALESCE(a.parent_user_id,a.parent2_user_id) IS NULL THEN 0 ELSE 1 END has_parent,
            (SELECT COUNT(*) $done) att_total, (SELECT COUNT(*) $done AND x.status IN ('present','late')) att_came
            FROM athletes a JOIN club_groups g ON g.club_id=a.club_id AND g.id=a.group_id WHERE a.club_id=? AND a.deleted_at IS NULL";
    if (is_family($u)) {
        // Çocukları ayrı branşlarda olan veli hepsini birlikte görür.
        $list = user_sports($u) ?: ['']; $sql .= ' AND ' . own_sql($u) . ' AND g.sport IN (' . implode(',', array_fill(0, count($list), '?')) . ')'; array_push($args, ...$list);
    }
    else $sql .= group_filter_sql($u, 'a.group_id', $args);
    if (!empty($qy['group_id'])) { $sql .= ' AND a.group_id=?'; $args[] = (int)$qy['group_id']; }
    if (($qy['active'] ?? '') !== '') { $sql .= ' AND a.is_active=?'; $args[] = (int)$qy['active']; }
    $rows = q($sql . ' ORDER BY a.full_name', $args)->fetchAll();
    $debts = $u['role'] === 'admin' ? q('SELECT c.athlete_id,SUM(c.amount_kurus-' . PAID_SQL . ') FROM dues_charges c WHERE c.club_id=? AND c.due_date<? GROUP BY c.athlete_id', [$u['club_id'], date('Y-m-d')])->fetchAll(PDO::FETCH_KEY_PAIR) : [];
    foreach ($rows as &$r) {
        $r['position'] = sport_position(sport_template($r['sport'])['positions'], $r['position']);
        $r['photo_v'] = photo_version($r['photo_path']); unset($r['photo_path']);
        $r['attendance_rate'] = (int)$r['att_total'] > 0 ? (int)round(100 * (int)$r['att_came'] / (int)$r['att_total']) : null;
        unset($r['att_total'], $r['att_came']);
        if ($u['role'] === 'coach') { $r['guardian_phone'] = ''; }
        if ($u['role'] === 'admin') $r['overdue'] = lira($debts[$r['id']] ?? 0); else unset($r['no_passive'], $r['has_account'], $r['has_parent']);
    }
    return ['rows' => $rows];
}
/** Sporcu bilgisini denetler. */
function athlete_fields(array $u, array $b): array {
    $name = str_field($b, 'full_name', 150); $birth = date_field($b, 'birth_date');
    if ($birth > date('Y-m-d')) fail('Doğum tarihi gelecekte olamaz.');
    $group = (int)($b['group_id'] ?? 0); $g = club_row($u, 'club_groups', $group); need_group($u, $group);
    $gName = str_field($b, 'guardian_name', 150, false);
    $gPhone = trim((string)($b['guardian_phone'] ?? '')) === '' ? '' : phone_norm((string)$b['guardian_phone']);
    $active = empty($b['is_active']) && array_key_exists('is_active', $b) ? 0 : 1;
    $tpl = sport_template($g['sport']);
    $jersey = ($b['jersey_no'] ?? '') === '' || $b['jersey_no'] === null ? null : (int)$b['jersey_no'];
    if ($jersey !== null && ($jersey < 0 || $jersey > 999)) fail('Forma numarası 0 ile 999 arasında olmalı.');
    $position = str_field($b, 'position', 40, false);
    if ($position !== '' && $tpl['positions'] && !in_array($position, $tpl['positions'], true)) fail('Geçersiz ' . mb_strtolower($tpl['position_label']) . '.');
    return ['name' => $name, 'birth' => $birth, 'group' => $group, 'sport' => $g['sport'], 'gName' => $gName, 'gPhone' => $gPhone, 'active' => $active, 'jersey' => $jersey, 'position' => $position];
}
function athlete_insert(array $u, array $f, ?int $parentId): int {
    q('INSERT INTO athletes(club_id,group_id,full_name,birth_date,guardian_name,guardian_phone,parent_user_id,is_active,jersey_no,position,created_at) VALUES(?,?,?,?,?,?,?,?,?,?,?)',
      [$u['club_id'], $f['group'], $f['name'], $f['birth'], $f['gName'], $f['gPhone'], $parentId, $f['active'], $f['jersey'], $f['position'], now()]);
    return (int)App::$pdo->lastInsertId();
}
/**
 * Yeni uygulama "codes" gönderir: veli telefonu yalnız iletişim bilgisidir, çocuk veliye kodla bağlanır.
 * Göndermeyen eski uygulamada veli hesabı eskisi gibi telefonla açılır.
 */
function r_athlete_save(array $u, array $b): array {
    need_role($u, 'admin'); $f = athlete_fields($u, $b); $id = (int)($b['id'] ?? 0); $byCode = !empty($b['codes']); $trial = $id ? 0 : (int)($b['trial_id'] ?? 0);
    return license_guard($u, function () use ($u, $f, $id, $byCode, $trial) {
        ['name' => $name, 'gName' => $gName, 'gPhone' => $gPhone, 'active' => $active] = $f;
        $old = $id ? athlete_row($u, $id) : null; if ($old && $old['deleted_at']) fail(Msg::NOT_FOUND, 404);
        // Veli hakkı doluysa sporcu yine kaydedilir, yalnız yeni veli hesabı açılmaz.
        $full = false; $code = null; $initial = null; $parentId = $old && $old['parent_user_id'] !== null ? (int)$old['parent_user_id'] : null;
        // Kodla kurulmuş bağ, telefon değişince kopmaz.
        if (!$byCode && !($id && q("SELECT 1 FROM member_codes WHERE club_id=? AND athlete_id=? AND kind='parent1'", [$u['club_id'], $id])->fetchColumn())) {
            $parentId = null;
            if ($gPhone !== '') {
                $p = q('SELECT id,role FROM users WHERE club_id=? AND phone=?', [$u['club_id'], $gPhone])->fetch();
                if ($p) $parentId = (int)$p['id'];
                elseif ($active && !license_has_seat($u, $f['sport'], 'parent')) $full = true;
                else { $initial = temp_password(); $parentId = create_user($u['club_id'], 'parent', $gName ?: 'Veli', $gPhone, $initial); $code = issue_login_code($u, $parentId); }
            }
        }
        if ($old && $old['user_id']) q('UPDATE users SET full_name=? WHERE club_id=? AND id=?', [$name, $u['club_id'], $old['user_id']]);
        if ($id) {
            athlete_set_active($u['club_id'], $id, (bool)$active);
            q('UPDATE athletes SET full_name=?,birth_date=?,group_id=?,guardian_name=?,guardian_phone=?,parent_user_id=?,jersey_no=?,position=? WHERE club_id=? AND id=?',
              [$name, $f['birth'], $f['group'], $gName, $gPhone, $parentId, $f['jersey'], $f['position'], $u['club_id'], $id]);
        } else $id = athlete_insert($u, $f, $parentId);
        if ($trial) trial_join($u, $trial, $id);
        $codes = [];
        if ($byCode && $active) {
            $left = athlete_codes_left($u['club_id'], $f['sport']); $a = club_row($u, 'athletes', $id);
            $codes = ['athlete_code_missing' => issue_member_codes($u, $a, $left === null || $left > 0) ? 0 : 1];
        }
        audit($u, 'athlete.save', 'athlete', $id);
        return ['id' => $id, 'parent_user_id' => $parentId, 'parent_initial_password' => $initial, 'parent_login_code' => $code, 'parent_quota_full' => $full ? 1 : 0] + $codes;
    });
}

// ---- İdman ve yoklama --------------------------------------------------------

function training_for(array $u, int $id): array {
    $t = club_row($u, 'trainings', $id);
    need_role($u, 'admin', 'coach'); need_group($u, (int)$t['group_id']);
    return $t;
}
/** Aktif sporcuların verdiği katılacak ve katılamayacak yanıtlarının sayısı. */
const REPLY_COUNT_SQL = "(SELECT COUNT(*) FROM training_replies r JOIN athletes ra ON ra.club_id=r.club_id AND ra.id=r.athlete_id WHERE r.club_id=t.club_id AND r.training_id=t.id AND ra.is_active=1 AND ra.group_id=t.group_id AND r.reply='yes') reply_yes,
            (SELECT COUNT(*) FROM training_replies r JOIN athletes ra ON ra.club_id=r.club_id AND ra.id=r.athlete_id WHERE r.club_id=t.club_id AND r.training_id=t.id AND ra.is_active=1 AND ra.group_id=t.group_id AND r.reply='no') reply_no,
            (SELECT COUNT(*) FROM athletes ra WHERE ra.club_id=t.club_id AND ra.group_id=t.group_id AND ra.is_active=1) athlete_count";
function r_trainings(array $u, array $qy): array {
    need_role($u, 'admin', 'coach');
    $from = date_field($qy + ['date_from' => date('Y-m-d')], 'date_from');
    $to = date_field($qy + ['date_to' => date('Y-m-d', strtotime('+14 days'))], 'date_to');
    $args = [$u['club_id'], $from, $to];
    $sql = 'SELECT t.id,t.group_id,g.name group_name,t.venue_id,v.name venue_name,t.training_date,t.start_time,t.duration_minutes,t.status,t.revision,
            (SELECT COUNT(*) FROM attendance a WHERE a.club_id=t.club_id AND a.training_id=t.id) marked_count,
            (SELECT COUNT(*) FROM attendance a WHERE a.club_id=t.club_id AND a.training_id=t.id AND a.status IN (\'present\',\'late\')) came_count,
            ' . REPLY_COUNT_SQL . ',
            (SELECT COUNT(*) FROM attendance_corrections c WHERE c.club_id=t.club_id AND c.training_id=t.id AND c.status=\'pending\') pending_corrections
            FROM trainings t JOIN club_groups g ON g.club_id=t.club_id AND g.id=t.group_id
            LEFT JOIN venues v ON v.club_id=t.club_id AND v.id=t.venue_id
            WHERE t.club_id=? AND t.training_date BETWEEN ? AND ?' . group_filter_sql($u, 't.group_id', $args);
    if (!empty($qy['group_id'])) { $sql .= ' AND t.group_id=?'; $args[] = (int)$qy['group_id']; }
    return ['rows' => q($sql . ' ORDER BY t.training_date,t.start_time,t.id', $args)->fetchAll()];
}
function r_training_save(array $u, array $b): array {
    need_role($u, 'admin', 'coach');
    $group = (int)($b['group_id'] ?? 0); $g = club_row($u, 'club_groups', $group); need_group($u, $group);
    if (!(int)$g['is_active']) fail('Aktif bir grup seçin.');
    $venue = empty($b['venue_id']) ? null : (int)$b['venue_id']; if ($venue) club_row($u, 'venues', $venue);
    $date = date_field($b, 'training_date'); $start = time_field($b, 'start_time'); $dur = duration_field($b);
    $id = (int)($b['id'] ?? 0);
    if (q('SELECT 1 FROM trainings WHERE club_id=? AND group_id=? AND training_date=? AND start_time=? AND id<>?', [$u['club_id'], $group, $date, $start, $id])->fetchColumn())
        fail('Aynı grup, tarih ve saatte bir idman var.', 409);
    if ($id) {
        $t = training_for($u, $id);
        if ($t['status'] !== 'scheduled') fail('Yalnız planlanmış idman düzenlenebilir.');
        if ((int)($b['revision'] ?? 0) !== (int)$t['revision']) fail('İdman başka biri tarafından değiştirildi. Yenileyin.', 409);
        if ($group !== (int)$t['group_id'] && q('SELECT 1 FROM attendance WHERE club_id=? AND training_id=?', [$u['club_id'], $id])->fetchColumn()) fail('Yoklaması başlamış idmanın grubu değiştirilemez.');
        // Günü, saati ya da grubu değişen idmana verilmiş yanıtlar geçersizdir; velilere yeni saat bildirilir.
        if ($group !== (int)$t['group_id'] || $date !== $t['training_date'] || $start !== $t['start_time']) {
            q('DELETE FROM training_replies WHERE club_id=? AND training_id=?', [$u['club_id'], $id]);
            if ($date >= date('Y-m-d')) notify($u, array_merge(group_parents($u, $group), group_coaches($u, $group)), 'training', 'İdman zamanı değişti', $g['name'] . ' · ' . tr_date($date) . ' · ' . $start, $id);
        }
        q('UPDATE trainings SET group_id=?,venue_id=?,training_date=?,start_time=?,duration_minutes=?,revision=revision+1 WHERE club_id=? AND id=?', [$group, $venue, $date, $start, $dur, $u['club_id'], $id]);
    } else {
        q('INSERT INTO trainings(club_id,group_id,venue_id,training_date,start_time,duration_minutes,created_by) VALUES(?,?,?,?,?,?,?)', [$u['club_id'], $group, $venue, $date, $start, $dur, $u['id']]);
        $id = (int)App::$pdo->lastInsertId();
    }
    audit($u, 'training.save', 'training', $id);
    return ['id' => $id];
}
/** İdman saatlerinden, verilen tarih aralığı için idmanları üretir (var olanı yinelemez). */
function r_training_generate(array $u, array $b): array {
    need_role($u, 'admin');
    $from = date_field($b, 'date_from'); $to = date_field($b, 'date_to');
    if ($to < $from || (strtotime($to) - strtotime($from)) > 92 * 86400) fail('Tarih aralığı en fazla 3 ay olabilir.');
    $args = [$u['club_id']];
    $rows = q('SELECT s.* FROM schedules s JOIN club_groups g ON g.club_id=s.club_id AND g.id=s.group_id AND g.is_active=1 WHERE s.club_id=?' . group_filter_sql($u, 's.group_id', $args), $args)->fetchAll();
    $made = 0;
    tx(function () use ($u, $rows, $from, $to, &$made) {
        for ($d = new DateTimeImmutable($from); $d->format('Y-m-d') <= $to; $d = $d->modify('+1 day')) foreach ($rows as $s) {
            if ((int)$d->format('N') !== (int)$s['weekday']) continue;
            $date = $d->format('Y-m-d');
            if (q('SELECT 1 FROM trainings WHERE club_id=? AND group_id=? AND training_date=? AND start_time=?', [$u['club_id'], $s['group_id'], $date, $s['start_time']])->fetchColumn()) continue;
            q('INSERT INTO trainings(club_id,group_id,venue_id,training_date,start_time,duration_minutes,created_by) VALUES(?,?,?,?,?,?,?)',
              [$u['club_id'], $s['group_id'], $s['venue_id'], $date, $s['start_time'], $s['duration_minutes'], $u['id']]);
            $made++;
        }
    });
    audit($u, 'training.generate', 'training', null, ['from' => $from, 'to' => $to, 'count' => $made]);
    return ['created' => $made];
}
function r_training_cancel(array $u, array $b): array {
    need_role($u, 'admin'); $t = training_for($u, (int)($b['id'] ?? 0));
    if ($t['status'] !== 'scheduled') fail('Yalnız planlanmış idman iptal edilebilir.');
    q("UPDATE trainings SET status='cancelled',revision=revision+1 WHERE club_id=? AND id=?", [$u['club_id'], $t['id']]);
    audit($u, 'training.cancel', 'training', (int)$t['id']);
    notify($u, group_audience($u, (int)$t['group_id']), 'training', 'İdman iptal edildi', tr_date($t['training_date']) . ' · ' . $t['start_time'], (int)$t['id']);
    return ['ok' => true];
}

function r_attendance(array $u, array $qy): array {
    $t = training_for($u, (int)($qy['training_id'] ?? 0));
    $rows = q('SELECT a.id athlete_id,a.full_name,a.is_active,a.jersey_no,a.photo_path,at.status,at.note,at.late_minutes,r.reply,r.reason FROM athletes a
               LEFT JOIN training_replies r ON r.club_id=a.club_id AND r.athlete_id=a.id AND r.training_id=?
               LEFT JOIN attendance at ON at.club_id=a.club_id AND at.athlete_id=a.id AND at.training_id=?
               WHERE a.club_id=? AND ((a.group_id=? AND a.is_active=1) OR at.status IS NOT NULL) ORDER BY a.full_name',
              [$t['id'], $t['id'], $u['club_id'], $t['group_id']])->fetchAll();
    $hafif = exam_light($u, (int)$t['id']);
    foreach ($rows as &$r) { $r['photo_v'] = photo_version($r['photo_path']); $r['light'] = $hafif[(int)$r['athlete_id']] ?? null; unset($r['photo_path']); }
    $t['group_name'] = (string)q('SELECT name FROM club_groups WHERE club_id=? AND id=?', [$u['club_id'], $t['group_id']])->fetchColumn();
    $t['venue_name'] = $t['venue_id'] ? (string)q('SELECT name FROM venues WHERE club_id=? AND id=?', [$u['club_id'], $t['venue_id']])->fetchColumn() : null;
    return ['training' => $t, 'rows' => $rows];
}
function attendance_items(array $u, array $t, array $b): array {
    $items = $b['items'] ?? null;
    if (!is_array($items) || !$items || count($items) > 500) fail('Yoklama listesi boş.');
    $clean = [];
    foreach ($items as $it) {
        $aid = (int)($it['athlete_id'] ?? 0); $st = (string)($it['status'] ?? '');
        if (!in_array($st, ATTENDANCE_STATES, true)) fail('Geçersiz yoklama durumu.');
        $a = club_row($u, 'athletes', $aid);
        if ((int)$a['group_id'] !== (int)$t['group_id'] && !q('SELECT 1 FROM attendance WHERE club_id=? AND training_id=? AND athlete_id=?', [$u['club_id'], $t['id'], $aid])->fetchColumn())
            fail('Sporcu bu idmanın grubunda değil.');
        $min = $st === 'late' && trim((string)($it['late_minutes'] ?? '')) !== '' ? (int)$it['late_minutes'] : null;
        if ($min !== null && ($min < 1 || $min > 240)) fail('Geç kalma süresi 1 ile 240 dakika arasında olmalı.');
        $clean[$aid] = ['athlete_id' => $aid, 'status' => $st, 'late_minutes' => $min, 'note' => mb_substr(trim((string)($it['note'] ?? '')), 0, 255)];
    }
    return array_values($clean);
}
function attendance_write(array $u, array $t, array $items, int $markedBy): void {
    foreach ($items as $it) {
        q('DELETE FROM attendance WHERE club_id=? AND training_id=? AND athlete_id=?', [$u['club_id'], $t['id'], $it['athlete_id']]);
        q('INSERT INTO attendance(club_id,training_id,athlete_id,status,late_minutes,note,marked_by,updated_at) VALUES(?,?,?,?,?,?,?,?)',
          [$u['club_id'], $t['id'], $it['athlete_id'], $it['status'], $it['late_minutes'] ?? null, $it['note'], $markedBy, now()]);
    }
    q('UPDATE trainings SET revision=revision+1 WHERE club_id=? AND id=?', [$u['club_id'], $t['id']]);
}
function r_attendance_save(array $u, array $b): array {
    $t = training_for($u, (int)($b['training_id'] ?? 0));
    if ($t['status'] === 'cancelled') fail('İptal edilmiş idmanda yoklama alınamaz.');
    if ($t['status'] !== 'scheduled' && $u['role'] !== 'admin') fail('Tamamlanmış idmanda değişiklik için düzeltme isteği gönderin.', 409);
    if ($t['status'] === 'approved') fail('Onaylanmış idman kilitlidir. Düzeltme isteği üzerinden değiştirin.', 409);
    if ((int)($b['revision'] ?? 0) !== (int)$t['revision']) fail('Yoklama başka biri tarafından değiştirildi. Yenileyin.', 409);
    $items = attendance_items($u, $t, $b);
    tx(function () use ($u, $t, $items) { attendance_write($u, $t, $items, $u['id']); arrivals_mark($u, $t, $items); });
    audit($u, 'attendance.save', 'training', (int)$t['id'], ['count' => count($items)]);
    return ['revision' => (int)$t['revision'] + 1];
}
function r_attendance_complete(array $u, array $b): array {
    $t = training_for($u, (int)($b['training_id'] ?? 0));
    if ($t['status'] !== 'scheduled') fail('Bu idman zaten tamamlanmış ya da iptal edilmiş.');
    $missing = (int)q('SELECT COUNT(*) FROM athletes a WHERE a.club_id=? AND a.group_id=? AND a.is_active=1
                       AND NOT EXISTS(SELECT 1 FROM attendance at WHERE at.club_id=a.club_id AND at.training_id=? AND at.athlete_id=a.id)',
                      [$u['club_id'], $t['group_id'], $t['id']])->fetchColumn();
    if ($missing) fail("İşaretlenmemiş $missing sporcu var.");
    q("UPDATE trainings SET status='completed',completed_by=?,completed_at=?,revision=revision+1 WHERE club_id=? AND id=?", [$u['id'], now(), $u['club_id'], $t['id']]);
    audit($u, 'attendance.complete', 'training', (int)$t['id']);
    foreach (q("SELECT a.id,a.full_name,a.parent_user_id,a.parent2_user_id,x.status FROM attendance x JOIN athletes a ON a.club_id=x.club_id AND a.id=x.athlete_id
                WHERE x.club_id=? AND x.training_id=? AND x.status IN ('absent','late')", [$u['club_id'], $t['id']])->fetchAll() as $r)
        notify($u, [$r['parent_user_id'], $r['parent2_user_id']], 'attendance', $r['full_name'] . ($r['status'] === 'absent' ? ' idmana gelmedi' : ' idmana geç kaldı'), tr_date($t['training_date']) . ' · ' . $t['start_time'], (int)$r['id']);
    return ['ok' => true];
}
function r_attendance_approve(array $u, array $b): array {
    need_role($u, 'admin'); $t = training_for($u, (int)($b['training_id'] ?? 0));
    if ($t['status'] !== 'completed') fail('Yalnız tamamlanmış idman onaylanabilir.');
    q("UPDATE trainings SET status='approved',approved_by=?,approved_at=?,revision=revision+1 WHERE club_id=? AND id=?", [$u['id'], now(), $u['club_id'], $t['id']]);
    audit($u, 'attendance.approve', 'training', (int)$t['id']);
    return ['ok' => true];
}

function r_corrections(array $u): array {
    need_role($u, 'admin'); $args = [$u['club_id']]; $view = group_filter_sql($u, 't.group_id', $args);
    $rows = q("SELECT c.id,c.training_id,c.items_json,c.reason,c.status,c.created_at,us.full_name requested_by_name,t.training_date,t.start_time,g.name group_name
               FROM attendance_corrections c JOIN trainings t ON t.club_id=c.club_id AND t.id=c.training_id
               JOIN club_groups g ON g.club_id=t.club_id AND g.id=t.group_id JOIN users us ON us.club_id=c.club_id AND us.id=c.requested_by
               WHERE c.club_id=? AND c.status='pending' $view ORDER BY c.created_at", $args)->fetchAll();
    foreach ($rows as &$r) {
        $r['items'] = json_decode($r['items_json'], true) ?: []; unset($r['items_json']);
        foreach ($r['items'] as &$it) $it['full_name'] = (string)q('SELECT full_name FROM athletes WHERE club_id=? AND id=?', [$u['club_id'], $it['athlete_id']])->fetchColumn();
    }
    return ['rows' => $rows];
}
function r_correction_request(array $u, array $b): array {
    $t = training_for($u, (int)($b['training_id'] ?? 0));
    if (!in_array($t['status'], ['completed', 'approved'], true)) fail('Düzeltme isteği yalnız tamamlanmış idman için gönderilir.');
    $reason = str_field($b, 'reason', 500); $items = attendance_items($u, $t, $b);
    q('INSERT INTO attendance_corrections(club_id,training_id,requested_by,items_json,reason,created_at) VALUES(?,?,?,?,?,?)',
      [$u['club_id'], $t['id'], $u['id'], json_encode($items, JSON_UNESCAPED_UNICODE), $reason, now()]);
    $id = (int)App::$pdo->lastInsertId();
    audit($u, 'correction.request', 'training', (int)$t['id']);
    notify($u, club_admins($u), 'correction', 'Yoklama düzeltme isteği', $u['full_name'] . ' · ' . tr_date($t['training_date']), $id);
    return ['id' => $id];
}
function r_correction_decide(array $u, array $b): array {
    need_role($u, 'admin');
    $c = club_row($u, 'attendance_corrections', (int)($b['id'] ?? 0)); training_for($u, (int)$c['training_id']);
    if ($c['status'] !== 'pending') fail('Bu istek zaten karara bağlanmış.');
    $approve = !empty($b['approve']);
    tx(function () use ($u, $c, $approve) {
        if ($approve) {
            $t = club_row($u, 'trainings', (int)$c['training_id']);
            attendance_write($u, $t, json_decode($c['items_json'], true) ?: [], (int)$c['requested_by']);
        }
        q('UPDATE attendance_corrections SET status=?,decided_by=?,decided_at=? WHERE club_id=? AND id=?', [$approve ? 'approved' : 'rejected', $u['id'], now(), $u['club_id'], $c['id']]);
    });
    notify($u, [$c['requested_by']], 'correction', $approve ? 'Düzeltme isteğiniz onaylandı' : 'Düzeltme isteğiniz reddedildi', '', (int)$c['id']);
    audit($u, 'correction.' . ($approve ? 'approve' : 'reject'), 'correction', (int)$c['id']);
    return ['ok' => true];
}

/** Bir sporcunun yoklama geçmişi: yönetici, grubun hocası ya da sporcunun velisi görebilir. */
function r_athlete_attendance(array $u, array $qy): array {
    $a = club_row($u, 'athletes', (int)($qy['athlete_id'] ?? 0));
    if (is_family($u)) { if (!is_own($u, $a) || !in_array(group_sport($u, (int)$a['group_id'])['key'], user_sports($u), true)) fail(Msg::NOT_FOUND, 404); }
    else { need_role($u, 'admin', 'coach'); need_group($u, (int)$a['group_id']); }
    $rows = q("SELECT t.training_date,t.start_time,at.status,at.late_minutes,at.note FROM attendance at JOIN trainings t ON t.club_id=at.club_id AND t.id=at.training_id
               WHERE at.club_id=? AND at.athlete_id=? AND t.status IN ('completed','approved') ORDER BY t.training_date DESC,t.start_time DESC LIMIT 200", [$u['club_id'], $a['id']])->fetchAll();
    return ['athlete' => ['id' => $a['id'], 'full_name' => $a['full_name']], 'rows' => $rows];
}

// ---- Fotoğraf ve ana sayfa ----------------------------------------------------

/** Sporcuyu görme yetkisi: yönetici, grubun hocası ya da sporcunun velisi. */
function athlete_for(array $u, int $id): array {
    $a = club_row($u, 'athletes', $id);
    if (is_family($u)) { if (!is_own($u, $a) || !in_array(group_sport($u, (int)$a['group_id'])['key'], user_sports($u), true)) fail(Msg::NOT_FOUND, 404); }
    else { need_role($u, 'admin', 'coach'); need_group($u, (int)$a['group_id']); }
    return $a;
}
function r_athlete_photo_save(array $u, array $b): array {
    need_role($u, 'admin', 'coach');
    $a = athlete_for($u, (int)($b['id'] ?? 0));
    $rel = store_photo($u['club_id'], (string)($b['image_base64'] ?? ''));
    q('UPDATE athletes SET photo_path=? WHERE club_id=? AND id=?', [$rel, $u['club_id'], $a['id']]);
    delete_photo($a['photo_path']);
    audit($u, 'athlete.photo', 'athlete', (int)$a['id']);
    return ['photo_v' => photo_version($rel)];
}
/** Fotoğraf dosyası yalnız oturum açmış ve yetkili kullanıcıya verilir; herkese açık adresi yoktur. */
function r_athlete_photo(array $u, array $qy): array {
    $a = athlete_for($u, (int)($qy['id'] ?? 0));
    return photo_response($u, (string)$a['photo_path']);
}
function r_home(array $u): array {
    $today = date('Y-m-d');
    $out = ['today' => [], 'stats' => null, 'children' => [],
        'next_match' => match_rows($u, "m.status='scheduled' AND m.match_date>=?", [$today], 'm.match_date,m.start_time,m.id', 1)[0] ?? null,
        'last_match' => match_rows($u, "m.status='played'", [], 'm.match_date DESC,m.start_time DESC,m.id DESC', 1)[0] ?? null,
        'news' => news_rows($u, '1=1', [], 3), 'unread' => unread_count($u), 'week' => r_calendar($u, ['date_from' => $today, 'date_to' => date('Y-m-d', strtotime('+6 days'))])['trainings']];
    if ($u['role'] === 'admin') {
        dues_auto($u); $d = r_dues($u, []);
        $out['dues'] = $d['summary'] + ['missing' => $d['missing']]; $out['license_warnings'] = license_warnings($u['club_id']);
        $out['is_demo'] = q('SELECT code FROM clubs WHERE id=?', [$u['club_id']])->fetchColumn() === 'ornek' && (!q('SELECT 1 FROM dues_charges WHERE club_id=?', [$u['club_id']])->fetchColumn() || !q('SELECT 1 FROM training_replies WHERE club_id=?', [$u['club_id']])->fetchColumn());
    }
    if (is_family($u)) {
        $out['children'] = r_athletes($u, [])['rows']; $out['children'] = array_map(fn($c) => child_summary($u, $c), $out['children']); $out['club_matches'] = club_fixtures($u, 5);
        if ($u['role'] === 'parent') { $out['invite_open'] = r_invite($u)['open']; $out['carpool_open'] = (int)carpool_on($u); }
        return $out;
    }
    if (!in_array($u['role'], ['admin', 'coach'], true)) return $out;
    $out['today'] = r_trainings($u, ['date_from' => $today, 'date_to' => $today])['rows'];
    $out['trials_today'] = trial_rows($u, "r.status IN ('planned','came','missed') AND r.trial_date=?", [$today]);
    $xa = [$u['club_id'], $today]; $xv = group_filter_sql($u, 'a.group_id', $xa); $out['exams_waiting'] = (int)q("SELECT COUNT(*) FROM exams e JOIN athletes a ON a.club_id=e.club_id AND a.id=e.athlete_id WHERE e.club_id=? AND e.exam_date>=? AND e.status='waiting' AND a.is_active=1$xv", $xa)->fetchColumn();
    $va = [$u['club_id']]; $vv = group_filter_sql($u, 't.group_id', $va); $out['videos_waiting'] = (int)q("SELECT COUNT(*) FROM task_videos v JOIN home_tasks t ON t.club_id=v.club_id AND t.id=v.task_id WHERE v.club_id=? AND v.status='sent' AND t.deleted_at IS NULL$vv", $va)->fetchColumn();
    if ($u['role'] === 'admin') $out['trials_new'] = (int)q("SELECT COUNT(*) FROM trial_requests WHERE club_id=? AND status='new'", [$u['club_id']])->fetchColumn();
    $args = [$u['club_id'], date('Y-m-01'), $today];
    $rate = q("SELECT COUNT(*) total, SUM(CASE WHEN x.status IN ('present','late') THEN 1 ELSE 0 END) came FROM attendance x
               JOIN trainings t ON t.club_id=x.club_id AND t.id=x.training_id
               WHERE x.club_id=? AND t.training_date BETWEEN ? AND ? AND t.status IN ('completed','approved')" . group_filter_sql($u, 't.group_id', $args), $args)->fetch();
    $args = [$u['club_id']];
    $athletes = (int)q('SELECT COUNT(*) FROM athletes a WHERE a.club_id=? AND a.is_active=1' . group_filter_sql($u, 'a.group_id', $args), $args)->fetchColumn();
    $out['stats'] = [
        'athletes' => $athletes,
        'month_rate' => (int)$rate['total'] > 0 ? (int)round(100 * (int)$rate['came'] / (int)$rate['total']) : null,
        'pending_corrections' => $u['role'] === 'admin' ? count(r_corrections($u)['rows']) : 0,
    ];
    return $out;
}
