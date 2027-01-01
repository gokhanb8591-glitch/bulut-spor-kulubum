<?php
declare(strict_types=1);
// Deneme idmanı: hesabı olmayan veli başvurur, kulübe WhatsApp'tan yazar; kulüp günü belirler, beğenen çocuğu kadroya alır.

const TRIAL_STATES = ['new', 'planned', 'came', 'missed', 'joined', 'closed'];
const TRIAL_KEEP_DAYS = 180; const TRIAL_SLOT_DAYS = 14;
const CITIES = ['Adana', 'Adıyaman', 'Afyonkarahisar', 'Ağrı', 'Aksaray', 'Amasya', 'Ankara', 'Antalya', 'Ardahan', 'Artvin', 'Aydın', 'Balıkesir', 'Bartın', 'Batman', 'Bayburt', 'Bilecik', 'Bingöl', 'Bitlis', 'Bolu', 'Burdur', 'Bursa', 'Çanakkale', 'Çankırı', 'Çorum', 'Denizli', 'Diyarbakır', 'Düzce', 'Edirne', 'Elazığ', 'Erzincan', 'Erzurum', 'Eskişehir', 'Gaziantep', 'Giresun', 'Gümüşhane', 'Hakkari', 'Hatay', 'Iğdır', 'Isparta', 'İstanbul', 'İzmir', 'Kahramanmaraş', 'Karabük', 'Karaman', 'Kars', 'Kastamonu', 'Kayseri', 'Kırıkkale', 'Kırklareli', 'Kırşehir', 'Kilis', 'Kocaeli', 'Konya', 'Kütahya', 'Malatya', 'Manisa', 'Mardin', 'Mersin', 'Muğla', 'Muş', 'Nevşehir', 'Niğde', 'Ordu', 'Osmaniye', 'Rize', 'Sakarya', 'Samsun', 'Siirt', 'Sinop', 'Sivas', 'Şanlıurfa', 'Şırnak', 'Tekirdağ', 'Tokat', 'Trabzon', 'Tunceli', 'Uşak', 'Van', 'Yalova', 'Yozgat', 'Zonguldak'];
const WEEKDAYS_TR = [1 => 'Pazartesi', 'Salı', 'Çarşamba', 'Perşembe', 'Cuma', 'Cumartesi', 'Pazar'];

function city_field(array $b): string { $c = trim((string)($b['city'] ?? '')); if ($c !== '' && !in_array($c, CITIES, true)) fail('İl seçin.'); return $c; }
function trial_when(string $date, string $time): string { return tr_date($date) . ' ' . WEEKDAYS_TR[(int)date('N', strtotime($date))] . ' ' . str_replace(':', '.', $time); }

// ---- Herkese açık (oturumsuz) ----------------------------------------------------

/** Başvuruya açık ve lisansı geçerli kulüp. Kapalı kulüp ile olmayan kulüp aynı yanıtı verir. */
function trial_club(string $code): array {
    $c = q("SELECT id,code,name,city,contact_phone,trial_note,color_primary,color_secondary,logo_path FROM clubs WHERE code=? AND is_active=1 AND trial_open=1 AND contact_phone<>''", [strtolower(trim($code))])->fetch();
    if (!$c || license_error((int)$c['id'])) fail('Bu kulüp şu an deneme başvurusu almıyor.', 404);
    $c['id'] = (int)$c['id'];
    return $c;
}
/** Başvuruya açık kulüpler; yalnız kulübün kendisinin açtığı bilgiler. */
function r_trial_clubs(): array {
    $rows = [];
    foreach (q("SELECT id,code,name,city,color_primary,logo_path FROM clubs WHERE is_active=1 AND trial_open=1 AND contact_phone<>'' ORDER BY name LIMIT 500")->fetchAll() as $c) {
        if (license_error((int)$c['id'])) continue;
        $rows[] = ['code' => $c['code'], 'name' => $c['name'], 'city' => $c['city'], 'color' => $c['color_primary'], 'logo_v' => photo_version($c['logo_path']), 'sports' => array_map(fn($k) => SPORTS[$k]['label'], array_keys(license_sports((int)$c['id'])))];
    }
    return ['rows' => $rows];
}
/** Grubun önündeki iki haftanın idman saatleri; iptal edilen idman gösterilmez. */
function trial_slots(int $club, int $group): array {
    $out = []; $plan = q('SELECT s.weekday,s.start_time,v.name venue_name FROM schedules s LEFT JOIN venues v ON v.club_id=s.club_id AND v.id=s.venue_id WHERE s.club_id=? AND s.group_id=? ORDER BY s.start_time', [$club, $group])->fetchAll();
    $iptal = []; foreach (q("SELECT training_date,start_time FROM trainings WHERE club_id=? AND group_id=? AND status='cancelled' AND training_date>=?", [$club, $group, date('Y-m-d')])->fetchAll() as $t) $iptal["{$t['training_date']} {$t['start_time']}"] = true;
    for ($i = 0; $i <= TRIAL_SLOT_DAYS; $i++) {
        $d = date('Y-m-d', strtotime("+$i days"));
        foreach ($plan as $s) {
            if ((int)$s['weekday'] !== (int)date('N', strtotime($d)) || "$d {$s['start_time']}" <= date('Y-m-d H:i') || isset($iptal["$d {$s['start_time']}"])) continue;
            $out[] = ['date' => $d, 'time' => $s['start_time'], 'venue' => $s['venue_name'] ?? '', 'label' => trial_when($d, $s['start_time'])];
        }
    }
    return array_slice($out, 0, 8);
}
function r_trial_club(array $qy): array {
    $c = trial_club((string)($qy['code'] ?? '')); $sports = array_keys(license_sports($c['id'])); $groups = [];
    foreach (q('SELECT id,name,sport,birth_year_from,birth_year_to FROM club_groups WHERE club_id=? AND is_active=1 ORDER BY name', [$c['id']])->fetchAll() as $g) {
        if (!in_array($g['sport'], $sports, true)) continue;
        $groups[] = ['id' => (int)$g['id'], 'name' => $g['name'], 'sport' => $g['sport'], 'sport_label' => SPORTS[$g['sport']]['label'], 'from' => $g['birth_year_from'] === null ? null : (int)$g['birth_year_from'], 'to' => $g['birth_year_to'] === null ? null : (int)$g['birth_year_to'], 'slots' => trial_slots($c['id'], (int)$g['id'])];
    }
    return ['club' => ['code' => $c['code'], 'name' => $c['name'], 'city' => $c['city'], 'note' => $c['trial_note'], 'phone' => $c['contact_phone'], 'color' => $c['color_primary'], 'color2' => $c['color_secondary'], 'logo_v' => photo_version($c['logo_path'])], 'groups' => $groups, 'keep_days' => TRIAL_KEEP_DAYS];
}
function r_trial_logo(array $qy): array { $c = trial_club((string)($qy['code'] ?? '')); return photo_response(['club_id' => $c['id']], (string)$c['logo_path']); }

/** Başvuruyu yazar ve kulübe gidecek WhatsApp mesajını döner. Aynı çocuk için açık başvuru varsa o güncellenir. */
function r_trial_apply(array $b): array {
    $c = trial_club((string)($b['code'] ?? '')); $ip = 'deneme:' . ($_SERVER['REMOTE_ADDR'] ?? '-');
    if (tries($ip, 3600) >= 8 || tries('deneme-kulup:' . $c['id'], 86400) >= 200) fail('Çok fazla başvuru yapıldı. Biraz sonra yeniden deneyin ya da kulübe doğrudan yazın.', 429);
    // İnsanların görmediği alan; yalnız otomatik doldurucular yazar.
    if (trim((string)($b['website'] ?? '')) !== '') fail('Başvuru alınamadı.');
    if (empty($b['consent'])) fail('Devam etmek için bilgilerin kulübe iletilmesini onaylayın.');
    $child = preg_replace('/\s+/u', ' ', str_field($b, 'child_name', 150, false)) ?? ''; if (mb_strlen($child) < 3) fail('Çocuğun adını ve soyadını yazın.');
    $parent = preg_replace('/\s+/u', ' ', str_field($b, 'parent_name', 150, false)) ?? ''; if (mb_strlen($parent) < 3) fail('Velinin adını ve soyadını yazın.');
    $year = (int)($b['birth_year'] ?? 0); $now = (int)date('Y'); if ($year < $now - 80 || $year > $now - 2) fail('Doğum yılını dört haneli yazın.');
    $phone = phone_norm(str_field($b, 'phone', 25)); if (strlen($phone) < 10) fail('Telefonu 0555 123 45 67 gibi yazın.');
    $note = str_field($b, 'note', 300, false);
    $group = (int)($b['group_id'] ?? 0) ?: null; $g = null; $date = null; $time = null; $venue = '';
    if ($group) {
        $g = q('SELECT id,name,sport FROM club_groups WHERE club_id=? AND id=? AND is_active=1', [$c['id'], $group])->fetch();
        if (!$g || !isset(license_sports($c['id'])[$g['sport']])) fail('Grup seçin.');
        if (!empty($b['date'])) {
            foreach (trial_slots($c['id'], $group) as $s) if ($s['date'] === (string)$b['date'] && $s['time'] === (string)($b['time'] ?? '')) { $date = $s['date']; $time = $s['time']; $venue = $s['venue']; }
            if (!$date) fail('Bu idman saati artık uygun değil. Başka bir gün seçin.', 409);
        }
    }
    $davet = invite_owner($c['id'], (string)($b['invite'] ?? ''));
    add_try($ip); add_try('deneme-kulup:' . $c['id']); trial_purge($c['id']);
    $var = q("SELECT id FROM trial_requests WHERE club_id=? AND phone=? AND child_name=? AND status IN ('new','planned') ORDER BY id DESC LIMIT 1", [$c['id'], $phone, $child])->fetchColumn();
    if ($var) q("UPDATE trial_requests SET group_id=?,birth_year=?,parent_name=?,trial_date=?,start_time=?,note=?,status='new',invited_by=COALESCE(invited_by,?),updated_at=? WHERE club_id=? AND id=?", [$group, $year, $parent, $date, $time, $note, $davet, now(), $c['id'], $var]);
    else q('INSERT INTO trial_requests(club_id,group_id,child_name,birth_year,parent_name,phone,trial_date,start_time,note,invited_by,created_at,updated_at) VALUES(?,?,?,?,?,?,?,?,?,?,?,?)', [$c['id'], $group, $child, $year, $parent, $phone, $date, $time, $note, $davet, now(), now()]);
    $id = (int)($var ?: App::$pdo->lastInsertId()); $sys = ['club_id' => $c['id'], 'id' => null];
    notify($sys, club_admins($sys), 'trial', ($var ? 'Deneme başvurusu değişti: ' : 'Deneme başvurusu: ') . $child, implode(' · ', array_filter([(string)$year, $g['name'] ?? '', $date ? trial_when($date, $time) : ''])), $id);
    if ($davet && !$var) notify($sys, [$davet], 'invite', 'Davetiniz işe yaradı', 'Davet ettiğiniz bir arkadaşınız deneme idmanına başvurdu.');
    $text = "Merhaba, $child ($year doğumlu) için deneme idmanına katılmak istiyoruz.";
    if ($g) $text .= "\nGrup: " . $g['name'] . ' · ' . SPORTS[$g['sport']]['label'];
    if ($date) $text .= "\nİstediğimiz gün: " . trial_when($date, $time) . ($venue === '' ? '' : ", $venue");
    $text .= "\nVeli: $parent"; if ($note !== '') $text .= "\nNot: $note";
    return ['ok' => true, 'phone' => $c['contact_phone'], 'text' => $text];
}
/** Kadroya alınmayan başvurular altı ay sonra kendiliğinden silinir. */
function trial_purge(int $club): void { q("DELETE FROM trial_requests WHERE club_id=? AND status<>'joined' AND updated_at<?", [$club, date('Y-m-d H:i:s', strtotime('-' . TRIAL_KEEP_DAYS . ' days'))]); }

// ---- Kulüp -------------------------------------------------------------------------

/** Yönetici bütün başvuruları, hoca yalnız kendi gruplarında günü belli olanları telefonsuz görür. */
function trial_rows(array $u, string $where = '1=1', array $extra = []): array {
    $args = [$u['club_id'], ...$extra]; $admin = $u['role'] === 'admin';
    $sql = "SELECT r.id,r.group_id,g.name group_name,g.sport,r.child_name,r.birth_year,r.parent_name,r.phone,r.trial_date,r.start_time,r.note,r.status,r.athlete_id,r.created_at,(SELECT x.full_name FROM users x WHERE x.club_id=r.club_id AND x.id=r.invited_by) inviter,
            (SELECT v.name FROM schedules s JOIN venues v ON v.club_id=s.club_id AND v.id=s.venue_id WHERE s.club_id=r.club_id AND s.group_id=r.group_id AND s.start_time=r.start_time ORDER BY s.id LIMIT 1) venue_name
            FROM trial_requests r LEFT JOIN club_groups g ON g.club_id=r.club_id AND g.id=r.group_id WHERE r.club_id=? AND $where";
    if (!$admin) $sql .= " AND r.status IN ('planned','came','missed')" . group_filter_sql($u, 'r.group_id', $args, true);
    $rows = q($sql . " ORDER BY CASE r.status WHEN 'new' THEN 0 WHEN 'planned' THEN 1 WHEN 'came' THEN 2 ELSE 3 END,r.trial_date IS NULL,r.trial_date,r.start_time,r.id DESC LIMIT 500", $args)->fetchAll();
    foreach ($rows as &$r) { $r['when'] = $r['trial_date'] ? trial_when($r['trial_date'], $r['start_time']) : ''; if (!$admin) { $r['phone'] = ''; $r['parent_name'] = ''; unset($r['inviter']); } }
    return $rows;
}
function r_trials(array $u): array {
    need_role($u, 'admin', 'coach');
    if ($u['role'] !== 'admin') return ['rows' => trial_rows($u, 'r.trial_date>=?', [date('Y-m-d', strtotime('-14 days'))])];
    trial_purge($u['club_id']);
    $c = q('SELECT code,trial_open,trial_note,contact_phone,city FROM clubs WHERE id=?', [$u['club_id']])->fetch();
    $n = array_map('intval', q('SELECT status,COUNT(*) FROM trial_requests WHERE club_id=? GROUP BY status', [$u['club_id']])->fetchAll(PDO::FETCH_KEY_PAIR)) + array_fill_keys(TRIAL_STATES, 0);
    return ['rows' => trial_rows($u), 'counts' => $n + ['total' => array_sum($n)], 'cities' => CITIES, 'settings' => ['open' => (int)$c['trial_open'], 'note' => $c['trial_note'], 'contact_phone' => $c['contact_phone'], 'city' => $c['city']], 'code' => $c['code']];
}
function r_trial_settings(array $u, array $b): array {
    need_role($u, 'admin'); $open = empty($b['open']) ? 0 : 1;
    $phone = trim((string)($b['contact_phone'] ?? '')) === '' ? '' : phone_norm((string)$b['contact_phone']);
    if ($open && strlen($phone) < 10) fail('Başvuruları açmak için kulübün WhatsApp numarasını yazın.');
    q('UPDATE clubs SET trial_open=?,trial_note=?,contact_phone=?,city=? WHERE id=?', [$open, str_field($b, 'note', 300, false), $phone, city_field($b), $u['club_id']]);
    audit($u, 'trial.settings', 'club', $u['club_id'], ['open' => $open]);
    return r_trials($u);
}
/** Gün belirleme ve durum değiştirme. Hoca yalnız kendi grubundaki günü belli denemeyi geldi ya da gelmedi yapar. */
function r_trial_save(array $u, array $b): array {
    need_role($u, 'admin', 'coach'); $t = club_row($u, 'trial_requests', (int)($b['id'] ?? 0)); $to = (string)($b['status'] ?? $t['status']);
    if ($u['role'] === 'coach') {
        if (!$t['group_id'] || !in_array($t['status'], ['planned', 'came', 'missed'], true)) fail(Msg::NOT_FOUND, 404);
        need_group($u, (int)$t['group_id']); if (!in_array($to, ['came', 'missed'], true)) fail(Msg::FORBIDDEN, 403);
    }
    if (!in_array($to, TRIAL_STATES, true) || $to === 'joined') fail('Durum geçersiz.');
    if ($t['status'] === 'joined') fail('Bu çocuk kadroya alınmış.', 409);
    $group = $t['group_id']; $date = $t['trial_date']; $time = $t['start_time'];
    if ($u['role'] === 'admin' && array_key_exists('group_id', $b)) { $group = (int)$b['group_id']; club_row($u, 'club_groups', $group); need_group($u, $group); }
    if ($u['role'] === 'admin' && array_key_exists('trial_date', $b)) { $date = date_field($b, 'trial_date'); $time = time_field($b, 'start_time'); }
    if ($to === 'planned' && (!$group || !$date)) fail('Grup, gün ve saat seçin.');
    if (in_array($to, ['came', 'missed'], true) && (!$date || $date > date('Y-m-d'))) fail('Deneme günü gelmeden işaretlenemez.');
    q('UPDATE trial_requests SET status=?,group_id=?,trial_date=?,start_time=?,updated_at=? WHERE club_id=? AND id=?', [$to, $group, $date, $time, now(), $u['club_id'], $t['id']]);
    if ($to === 'planned' && ($t['status'] !== 'planned' || $date !== $t['trial_date'] || $time !== $t['start_time'] || (int)$group !== (int)$t['group_id'])) notify($u, group_coaches($u, (int)$group), 'trial', 'Denemeye gelecek: ' . $t['child_name'], trial_when($date, $time), (int)$t['id']);
    if ($u['role'] === 'coach') notify($u, club_admins($u), 'trial', $t['child_name'] . ($to === 'came' ? ' denemeye geldi' : ' denemeye gelmedi'), trial_when($date, $time), (int)$t['id']);
    audit($u, 'trial.save', 'trial', (int)$t['id'], ['status' => $to]);
    return ['row' => trial_rows($u, 'r.id=?', [(int)$t['id']])[0] ?? null];
}
function r_trial_delete(array $u, array $b): array {
    need_role($u, 'admin'); $t = club_row($u, 'trial_requests', (int)($b['id'] ?? 0));
    q("DELETE FROM notifications WHERE club_id=? AND kind='trial' AND ref_id=?", [$u['club_id'], $t['id']]); q('DELETE FROM trial_requests WHERE club_id=? AND id=?', [$u['club_id'], $t['id']]);
    audit($u, 'trial.delete', 'trial', (int)$t['id']);
    return ['ok' => true];
}
/** Kadroya alınan çocuğun başvurusunu kapatır. */
function trial_join(array $u, int $trialId, int $athleteId): void {
    $t = club_row($u, 'trial_requests', $trialId); if ($t['status'] === 'joined') fail('Bu çocuk kadroya alınmış.', 409);
    q("UPDATE trial_requests SET status='joined',athlete_id=?,updated_at=? WHERE club_id=? AND id=?", [$athleteId, now(), $u['club_id'], $trialId]);
    if ($t['invited_by']) { $odul = (string)q('SELECT invite_text FROM clubs WHERE id=?', [$u['club_id']])->fetchColumn(); notify($u, [$t['invited_by']], 'invite', 'Davet ettiğiniz arkadaşınız kulübe katıldı', $odul === '' ? 'Teşekkür ederiz.' : "Ödülünüz: $odul"); }
}
