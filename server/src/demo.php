<?php
declare(strict_types=1);
/** Satış gösterimi için uydurma isimlerle örnek kulüp. Gerçek kişi verisi içermez. */
function seed_demo(string $code = 'ornek', string $adminPhone = '5550000001', string $password = 'ornek1234'): array {
    create_club($code, 'Örnek Gençlik Spor Kulübü', 'Deniz Yönetici', $adminPhone, $password, 'basketball');
    $tok = handle('POST', 'login', [], ['club_code' => $code, 'phone' => $adminPhone, 'password' => $password], null)['auth']['access_token'];
    $post = fn(string $r, array $b) => handle('POST', $r, [], $b, $tok);
    $post('club', ['name' => 'Örnek Gençlik Spor Kulübü', 'currency' => 'TRY', 'dues_amount' => 1500, 'dues_day' => 5]); q('UPDATE clubs SET passive_after_days=60 WHERE code=?', [$code]);
    $venues = []; foreach (['Merkez Salon', 'Açık Saha'] as $v) $venues[] = $post('venues', ['name' => $v])['id'];
    $groups = [];
    foreach ([['U10', 2016, 2017], ['U12', 2014, 2015], ['U14', 2012, 2013]] as [$n, $f, $t]) $groups[$n] = $post('groups', ['name' => $n, 'birth_year_from' => $f, 'birth_year_to' => $t])['id'];
    $post('users', ['role' => 'coach', 'full_name' => 'Ege Hoca', 'phone' => '5550000002', 'password' => $password, 'group_ids' => [$groups['U10'], $groups['U12']]]);
    $post('users', ['role' => 'coach', 'full_name' => 'Derin Hoca', 'phone' => '5550000003', 'password' => $password, 'group_ids' => [$groups['U14']]]);
    $i = 0;
    foreach (['U10' => 0, 'U12' => 1, 'U14' => 0] as $g => $venueIx) {
        foreach ([[2, '17:00'], [4, '17:00'], [6, '10:00']] as [$wd, $st]) $post('schedules', ['group_id' => $groups[$g], 'venue_id' => $venues[$venueIx], 'weekday' => $wd, 'start_time' => $st, 'duration_minutes' => 90]);
    }
    $first = ['Ada', 'Bora', 'Cem', 'Defne', 'Emir', 'Fulya', 'Güneş', 'Hakan', 'Irmak', 'Kaan', 'Lale', 'Mert', 'Nil', 'Ozan', 'Pınar', 'Rüzgar', 'Selin', 'Tuna'];
    $last = ['Örnek', 'Deneme', 'Gösterim', 'Tanıtım', 'Numune', 'Sınama'];
    foreach ($first as $n => $name) {
        $g = ['U10', 'U12', 'U14'][$n % 3]; $year = ['U10' => 2016, 'U12' => 2014, 'U14' => 2012][$g];
        $surname = $last[$n % count($last)];
        $r = $post('athletes', ['full_name' => "$name $surname", 'birth_date' => sprintf('%d-%02d-%02d', $year, $n % 12 + 1, $n % 27 + 1), 'group_id' => $groups[$g],
            'jersey_no' => $n + 4, 'position' => SPORTS['basketball']['positions'][$n % 5],
            'guardian_name' => "Veli $surname", 'guardian_phone' => sprintf('55500001%02d', $n % count($last))]);
        if ($r['parent_initial_password']) handle('POST', 'users/password', [], ['id' => $r['parent_user_id']], $tok); // gösterim velisi; şifre aşağıda sabitlenir
    }
    q('UPDATE users SET password_hash=? WHERE club_id=(SELECT id FROM clubs WHERE code=?) AND role=?', [password_hash($password, PASSWORD_DEFAULT), $code, 'parent']);
    $post('trainings/generate', ['date_from' => date('Y-m-d', strtotime('-14 days')), 'date_to' => date('Y-m-d', strtotime('+14 days'))]);
    // Geçmiş idmanlara örnek yoklama
    $past = handle('GET', 'trainings', ['date_from' => date('Y-m-d', strtotime('-14 days')), 'date_to' => date('Y-m-d', strtotime('-1 day'))], [], $tok)['rows'];
    foreach ($past as $k => $t) {
        $roster = handle('GET', 'attendance', ['training_id' => $t['id']], [], $tok);
        $items = []; foreach ($roster['rows'] as $j => $a) $items[] = ['athlete_id' => $a['athlete_id'], 'status' => ['present', 'present', 'present', 'late', 'absent', 'present', 'excused'][($j + $k) % 7]];
        if (!$items) continue;
        $post('attendance', ['training_id' => $t['id'], 'revision' => $roster['training']['revision'], 'items' => $items]);
        $post('attendance/complete', ['training_id' => $t['id']]);
        if ($k % 2 === 0) $post('attendance/approve', ['training_id' => $t['id']]);
    }
    q('UPDATE clubs SET sibling_discount=20 WHERE code=?', [$code]);
    demo_fill($tok);
    return ['club_code' => $code, 'password' => $password, 'admin' => $adminPhone, 'coach' => '5550000002', 'parent' => '5550000100'];
}

/** Örnek kulüpte boş duran bölümleri (maç, haber, aidat, kasa) uydurma veriyle doldurur; dolu bölüme dokunmaz. */
function demo_fill(string $tok): void {
    $u = auth_user($tok); $c = $u['club_id'];
    $post = fn(string $r, array $b) => handle('POST', $r, [], $b, $tok);
    $gun = fn(int $n) => date('Y-m-d', strtotime(($n >= 0 ? '+' : '') . $n . ' days'));
    $bos = fn(string $t) => !q("SELECT 1 FROM $t WHERE club_id=?", [$c])->fetchColumn();
    $groups = []; foreach (r_groups($u)['rows'] as $g) $groups[$g['name']] = (int)$g['id'];
    $team = q('SELECT id,jersey_no,position FROM athletes WHERE club_id=? AND deleted_at IS NULL ORDER BY id', [$c])->fetchAll();
    $pos = club_sport($u)['positions'];
    foreach ($team as $n => $a) {
        if ($a['jersey_no'] === null) q('UPDATE athletes SET jersey_no=? WHERE club_id=? AND id=?', [$n + 4, $c, $a['id']]);
        if ($a['position'] === '' && $pos) q('UPDATE athletes SET position=? WHERE club_id=? AND id=?', [$pos[$n % count($pos)], $c, $a['id']]);
    }
    if ($bos('club_matches')) foreach ([
        ['U12', 'Lig maçı', 'Mavi Yıldız SK', 1, 'Merkez Salon', 3, '14:00', null],
        ['U14', 'Hazırlık maçı', 'Kuzey Gençlik', 0, 'Kuzey Spor Salonu', 6, '16:30', null],
        ['U10', 'Şenlik', 'Güneş Spor', 1, 'Açık Saha', 10, '11:00', null],
        ['U14', 'Lig maçı', 'Çınar SK', 1, 'Merkez Salon', -4, '15:00', [58, 51, '14-12, 16-10, 13-15, 15-14']],
        ['U12', 'Lig maçı', 'Deniz Yıldızı', 0, 'Sahil Salonu', -9, '13:00', [40, 44, '']],
    ] as [$g, $title, $opp, $home, $place, $n, $time, $score]) {
        if (!isset($groups[$g])) continue;
        $mid = $post('matches', ['group_id' => $groups[$g], 'title' => $title, 'opponent' => $opp, 'is_home' => $home, 'place' => $place, 'match_date' => $gun($n), 'start_time' => $time])['id'];
        $kadro = array_slice(array_column(handle('GET', 'match', ['id' => $mid], [], $tok)['roster'], 'id'), 0, 5);
        if ($n < 5) $post('matches/squad', ['id' => $mid, 'athlete_ids' => $kadro]);
        if ($score) {
            $post('matches/result', ['id' => $mid, 'our_score' => $score[0], 'their_score' => $score[1], 'score_detail' => $score[2]]);
            $pay = []; foreach ($kadro as $i => $aid) $pay[$aid] = [16, 11, 8, 3, 2][$i];
            $post('matches/points', ['id' => $mid, 'points' => $pay]);
        }
    }
    if ($bos('news')) {
        $post('news', ['title' => 'Kış kampı kayıtları başladı', 'body' => "Yarıyıl tatilinde bir haftalık kış kampımız var.\n\nKatılmak isteyen sporcularımızın velileri kulüp yönetimine bilgi versin."]);
        if (isset($groups['U12'])) $post('news', ['title' => 'U12 idman saati değişti', 'body' => 'Cumartesi idmanı bu hafta saat 11:00\'de başlayacak.', 'group_id' => $groups['U12']]);
        $post('news', ['title' => 'U14 takımımız haftayı galibiyetle kapattı', 'body' => 'Çınar SK karşısında 58-51 kazanan takımımızı kutluyoruz. Emeği geçen sporcularımıza ve hocalarımıza teşekkürler.']);
    }
    if ($bos('dues_charges')) {
        if (count($team) > 7 && $bos('dues_exemptions')) $post('exemptions', ['athlete_id' => $team[7]['id'], 'from_period' => date('Y-m', strtotime(date('Y-m-01') . ' -2 months')), 'reason' => 'Burslu']);
        for ($i = 2; $i >= 0; $i--) {
            $ay = date('Y-m', strtotime(date('Y-m-01') . " -$i months")); $post('dues/generate', ['period' => $ay]);
            foreach (r_dues($u, ['period' => $ay])['rows'] as $k => $r) {
                if ($i === 0 ? $k % 3 === 0 : ($i === 1 && $k % 8 === 3)) continue;
                $post('dues/pay', ['charge_id' => $r['id'], 'amount' => $k % 5 === 1 && $i === 0 ? $r['amount'] / 2 : $r['amount'], 'method' => $k % 2 ? 'transfer' : 'cash', 'paid_on' => min(date('Y-m-d'), sprintf('%s-%02d', $ay, 2 + $k % 12))]);
            }
        }
    }
    if ($bos('training_replies')) demo_attendance($u, $gun);
    if ($bos('cash_entries')) foreach ([[2, 'out', 'Salon kirası', 6000], [1, 'out', 'Salon kirası', 6000], [0, 'out', 'Salon kirası', 6000], [1, 'out', 'Malzeme', 2350.5], [0, 'in', 'Sponsor', 5000], [0, 'out', 'Ulaşım', 1200]] as [$i, $d, $t, $a])
        $post('cash', ['direction' => $d, 'category' => $t, 'amount' => $a, 'method' => 'transfer', 'entry_date' => min(date('Y-m-d'), date('Y-m', strtotime(date('Y-m-01') . " -$i months")) . '-10')]);
}
/** Yoklama geçmişi, veli yanıtları, saha adresi ve ödeme bilgisi. Alınmış yoklamaya dokunmaz. */
function demo_attendance(array $u, callable $gun): void {
    $c = $u['club_id'];
    r_training_generate($u, ['date_from' => $gun(-60), 'date_to' => $gun(28)]);
    q("UPDATE venues SET address='Gençlik Parkı, Ankara' WHERE club_id=? AND address=''", [$c]);
    // Banka kodu 00000 olan, var olmayan bir hesap: yalnız ekranı göstermek içindir.
    q("UPDATE clubs SET iban=?,iban_name='Örnek hesap (ödeme yapmayın)',pay_note='Açıklamaya sporcunun adını yazın.',contact_phone='5550000001' WHERE id=? AND iban=''", [demo_iban(), $c]);
    $teams = []; foreach (q('SELECT id,group_id,parent_user_id FROM athletes WHERE club_id=? AND is_active=1 AND deleted_at IS NULL ORDER BY id', [$c])->fetchAll() as $a) $teams[$a['group_id']][] = $a;
    tx(function () use ($u, $c, $gun, $teams) {
        $kacinci = [];
        foreach (q("SELECT * FROM trainings WHERE club_id=? AND status='scheduled' ORDER BY training_date,start_time,id", [$c])->fetchAll() as $t) {
            $team = $teams[$t['group_id']] ?? []; if (!$team) continue; $n = $kacinci[$t['group_id']] = ($kacinci[$t['group_id']] ?? 0) + 1;
            if ($t['training_date'] >= date('Y-m-d')) {
                // Gelecek hafta: çoğu katılacak, bir ikisi katılamayacak, kalanı yanıtsız.
                if ($t['training_date'] > $gun(7)) continue;
                foreach ($team as $j => $a) {
                    if (!$a['parent_user_id'] || ($j + $n) % 6 > 3) continue;
                    $no = ($j + $n) % 6 === 3;
                    q('INSERT INTO training_replies(club_id,training_id,athlete_id,reply,reason,replied_by,updated_at) VALUES(?,?,?,?,?,?,?)', [$c, $t['id'], $a['id'], $no ? 'no' : 'yes', $no ? ['Hasta', 'Okul / sınav', 'Şehir dışında'][$n % 3] : '', $a['parent_user_id'], now()]);
                }
                continue;
            }
            $items = [];
            foreach ($team as $j => $a) {
                // Takımda biri son haftalarda seyrekleşir, biri sık geç kalır; diğerleri düzenlidir.
                $st = match (true) {
                    $j === 1 && $t['training_date'] >= $gun(-24) => $n % 2 ? 'absent' : 'present',
                    $j === 2 && $n % 3 === 0 => 'late',
                    $j === 4 && $n % 4 !== 0 => 'absent',
                    ($j * 5 + $n) % 11 === 0 => 'excused',
                    default => 'present',
                };
                $items[] = ['athlete_id' => $a['id'], 'status' => $st, 'late_minutes' => $st === 'late' ? 5 + 5 * ($n % 3) : null, 'note' => ''];
            }
            if ($t['training_date'] === $gun(-1)) continue; // Dünün yoklaması alınmamış görünsün.
            if (!q('SELECT 1 FROM attendance WHERE club_id=? AND training_id=?', [$c, $t['id']])->fetchColumn()) attendance_write($u, $t, $items, $u['id']);
            q("UPDATE trainings SET status='approved',completed_by=?,completed_at=?,approved_by=?,approved_at=? WHERE club_id=? AND id=?", [$u['id'], now(), $u['id'], now(), $c, $t['id']]);
        }
    });
}
function demo_iban(): string { $mod = 0; foreach (str_split(str_repeat('0', 22) . '27' . '2927' . '00') as $d) $mod = ($mod * 10 + (int)$d) % 97; return 'TR' . str_pad((string)(98 - $mod), 2, '0', STR_PAD_LEFT) . str_repeat('0', 22) . '27'; }
function r_demo_fill(array $u, string $token): array {
    need_role($u, 'admin');
    if (q('SELECT code FROM clubs WHERE id=?', [$u['club_id']])->fetchColumn() !== 'ornek') fail('Örnek veri yalnız örnek kulübe yüklenir.', 403);
    $c = $u['club_id']; $ana = demo_groups($c);
    if (!$ana) { demo_branch($u); return ['ok' => true]; }
    $brans = $ana[0]['sport']; $gorunum = q('SELECT sport FROM auth_tokens WHERE token_hash=?', [hash('sha256', $token)])->fetchColumn(); $bos = !q('SELECT 1 FROM club_matches WHERE club_id=?', [$c])->fetchColumn();
    // Uydurma kayıtlar basketbola göre yazılır, sonra ilk grupların branşına uyarlanır.
    $gecici = $bos ? 'basketball' : $brans; $ekle = !isset(license_sports($c)[$gecici]);
    $yaz = function (string $k) use ($c, $ana) { foreach ($ana as $g) q('UPDATE club_groups SET sport=? WHERE club_id=? AND id=?', [$k, $c, $g['id']]); };
    try {
        if ($ekle) q('INSERT INTO club_sports(club_id,sport) VALUES(?,?)', [$c, $gecici]);
        $yaz($gecici); q('UPDATE auth_tokens SET sport=? WHERE token_hash=?', [$gecici, hash('sha256', $token)]);
        demo_fill($token);
    } finally {
        $yaz($brans); q('UPDATE auth_tokens SET sport=? WHERE token_hash=?', [$gorunum ?: null, hash('sha256', $token)]);
        if ($ekle) q('DELETE FROM club_sports WHERE club_id=? AND sport=?', [$c, $gecici]);
    }
    if ($brans !== $gecici) tx(fn() => demo_sport($u, $brans));
    return ['ok' => true];
}
/** Örnek kulüple gelen ilk gruplar. */
function demo_groups(int $c): array { return q("SELECT id,sport FROM club_groups WHERE club_id=? AND name IN ('U10','U12','U14') ORDER BY id", [$c])->fetchAll(); }

/** Örnek kulüpte ilk kez açılan branşa uydurma grup, sporcu, idman, yoklama ve maç ekler. Grubu olan branşa dokunmaz. */
function demo_branch(array $u): void {
    $c = $u['club_id']; $key = $u['sport']; $s = SPORTS[$key]; $gun = fn(int $n) => date('Y-m-d', strtotime(($n >= 0 ? '+' : '') . $n . ' days'));
    if (q('SELECT 1 FROM club_groups WHERE club_id=? AND sport=?', [$c, $key])->fetchColumn()) return;
    $yer = 'Merkez ' . $s['venue_label'];
    $vid = (int)(q('SELECT id FROM venues WHERE club_id=? AND name=?', [$c, $yer])->fetchColumn() ?: r_venue_save($u, ['name' => $yer, 'address' => 'Gençlik Parkı, Ankara'])['id']);
    $ad = ['Aras', 'Beren', 'Can', 'Duru', 'Efe', 'Gökçe', 'İpek', 'Kuzey', 'Mina', 'Poyraz', 'Su', 'Yaman']; $soyad = ['Örnek', 'Deneme', 'Gösterim', 'Tanıtım', 'Numune', 'Sınama']; $sira = (int)array_search($key, array_keys(SPORTS), true);
    $hoca = (int)q("SELECT id FROM users WHERE club_id=? AND role='coach' AND is_active=1 ORDER BY id LIMIT 1", [$c])->fetchColumn();
    $gruplar = [];
    foreach ([['U11', 2015, 2016], ['U13', 2013, 2014]] as $gi => [$n, $f, $t]) {
        $g = r_group_save($u, ['name' => "$n {$s['label']}", 'birth_year_from' => $f, 'birth_year_to' => $t, 'sport' => $key])['id']; $gruplar[] = $g;
        if ($hoca && license_has_seat($u, $key, 'coach')) q('INSERT INTO coach_groups(club_id,user_id,group_id) VALUES(?,?,?)', [$c, $hoca, $g]);
        foreach ([[3, '18:00'], [7, '11:00']] as [$wd, $st]) r_schedule_save($u, ['group_id' => $g, 'venue_id' => $vid, 'weekday' => $wd, 'start_time' => $st, 'duration_minutes' => 75]);
        for ($i = $gi; $i < 12; $i += 2) {
            // İlk çocuk, örnek velinin çocuğudur: veli iki branşı birlikte görür.
            $tel = $i === 0 ? '5550000100' : sprintf('55511%02d%03d', $sira, $i);
            r_athlete_save($u, ['full_name' => $ad[$i] . ' ' . $soyad[$i % 6], 'birth_date' => sprintf('%d-%02d-%02d', $f, $i + 1, $i * 2 + 3), 'group_id' => $g, 'jersey_no' => $s['jersey'] ? $i + 2 : '',
                'position' => $s['positions'] ? $s['positions'][$i % count($s['positions'])] : '', 'guardian_name' => 'Veli ' . $soyad[$i % 6], 'guardian_phone' => $tel]);
        }
    }
    r_training_generate($u, ['date_from' => $gun(-35), 'date_to' => $gun(21)]);
    foreach ($gruplar as $g) {
        $takim = q('SELECT id FROM athletes WHERE club_id=? AND group_id=? ORDER BY id', [$c, $g])->fetchAll(PDO::FETCH_COLUMN);
        foreach (q('SELECT * FROM trainings WHERE club_id=? AND group_id=? AND training_date<? ORDER BY training_date', [$c, $g, $gun(0)])->fetchAll() as $n => $t) {
            $items = []; foreach ($takim as $j => $a) $items[] = ['athlete_id' => $a, 'status' => ['present', 'present', 'present', 'late', 'present', 'absent', 'present', 'excused'][($j * 3 + $n) % 8], 'late_minutes' => ($j * 3 + $n) % 8 === 3 ? 10 : null, 'note' => ''];
            attendance_write($u, $t, $items, $u['id']);
            q("UPDATE trainings SET status='approved',completed_by=?,completed_at=?,approved_by=?,approved_at=? WHERE club_id=? AND id=?", [$u['id'], now(), $u['id'], now(), $c, $t['id']]);
        }
    }
    [$bizim, $rakip] = match ($key) { 'football' => [4, 2], 'volleyball' => [3, 0], 'handball' => [26, 21], default => [47, 39] };
    foreach ([[$gruplar[1], 'Ege Yıldızları', $s['event_label'] === 'Yarış' ? 'Bahar Yarışı' : 'Bahar Müsabakası', 4], [$gruplar[0], 'Bozkır Gençlik', 'Dostluk Günü', 9], [$gruplar[1], 'Yamaç SK', 'Açılış Kupası', -6]] as [$g, $opp, $title, $n]) {
        $m = r_match_save($u, ['group_id' => $g, 'title' => $s['team'] ? 'Lig maçı' : $title, 'opponent' => $opp, 'is_home' => 1, 'place' => $yer, 'match_date' => $gun($n), 'start_time' => '14:00'])['id'];
        r_match_squad($u, ['id' => $m, 'athlete_ids' => array_slice(q('SELECT id FROM athletes WHERE club_id=? AND group_id=? ORDER BY id', [$c, $g])->fetchAll(PDO::FETCH_COLUMN), 0, 5)]);
        if ($n < 0) r_match_result($u, ['id' => $m] + ($s['team'] ? ['our_score' => $bizim, 'their_score' => $rakip] : ['result_note' => '1 altın, 2 bronz']));
    }
    r_news_save($u, ['title' => "{$s['label']} branşımız açıldı", 'body' => 'Yeni dönem idmanları başladı. Kayıt için kulüp yönetimine ulaşın.', 'group_id' => $gruplar[1]]);
    $ay = date('Y-m'); if (dues_plan($u, $ay)) { dues_generate($u, $ay); foreach (r_dues($u, ['period' => $ay])['rows'] as $k => $x) if ($k % 3) r_dues_pay($u, ['charge_id' => $x['id'], 'amount' => $x['amount'], 'method' => 'transfer']); }
}

/** Örnek kulübün ilk gruplarındaki uydurma maç, mevki ve haberleri o grupların branşına uyarlar. Yöneticinin kendi eklediği kayda dokunmaz. */
function demo_sport(array $u, string $key): void {
    $c = $u['club_id']; $s = SPORTS[$key]; $yer = 'Merkez ' . $s['venue_label'];
    $ana = array_column(demo_groups($c), 'id'); $soru = implode(',', array_fill(0, count($ana), '?'));
    if (!q('SELECT 1 FROM venues WHERE club_id=? AND name=?', [$c, $yer])->fetchColumn()) q("UPDATE venues SET name=? WHERE club_id=? AND name='Merkez Salon'", [$yer, $c]);
    q("UPDATE club_matches SET place=? WHERE club_id=? AND place='Merkez Salon' AND group_id IN ($soru)", [$yer, $c, ...$ana]);
    if ($s['positions']) foreach (q("SELECT id FROM athletes WHERE club_id=? AND deleted_at IS NULL AND group_id IN ($soru) ORDER BY id", [$c, ...$ana])->fetchAll(PDO::FETCH_COLUMN) as $n => $id)
        q('UPDATE athletes SET position=? WHERE club_id=? AND id=?', [$s['positions'][$n % count($s['positions'])], $c, $id]);
    // Galibiyet, mağlubiyet ve kadrodaki beş sporcunun sayıları.
    [$g, $m, $sayi] = match ($key) {
        'football' => [[3, 1, ''], [1, 2, ''], [2, 1, 0, 0, 0]],
        'volleyball' => [[3, 1, '25-20, 22-25, 25-18, 25-21'], [1, 3, ''], [16, 11, 8, 3, 2]],
        'handball' => [[28, 24, '14-12'], [22, 25, ''], [9, 7, 5, 4, 3]],
        default => [[58, 51, '14-12, 16-10, 13-15, 15-14'], [40, 44, ''], [16, 11, 8, 3, 2]],
    };
    $adlar = $s['team'] ? ['Mavi Yıldız SK' => 'Lig maçı', 'Kuzey Gençlik' => 'Hazırlık maçı', 'Güneş Spor' => 'Şenlik', 'Çınar SK' => 'Lig maçı', 'Deniz Yıldızı' => 'Lig maçı']
        : ['Mavi Yıldız SK' => 'İl Şampiyonası', 'Kuzey Gençlik' => 'Hazırlık ' . mb_strtolower($s['event_label'] === 'Yarış' ? 'Yarışı' : 'Müsabakası'), 'Güneş Spor' => 'Yıldızlar Şenliği', 'Çınar SK' => 'Kış Kupası', 'Deniz Yıldızı' => 'Bölge Seçmeleri'];
    foreach ($adlar as $rakip => $ad) q('UPDATE club_matches SET title=? WHERE club_id=? AND opponent=?', [$ad, $c, $rakip]);
    foreach (['Çınar SK' => [$g, '2 altın, 1 gümüş'], 'Deniz Yıldızı' => [$m, '1 bronz']] as $rakip => [$skor, $derece]) {
        q("UPDATE club_matches SET our_score=?,their_score=?,score_detail=?,result_note=? WHERE club_id=? AND opponent=? AND status='played'",
          [...($s['team'] ? $skor : [null, null, '']), $s['team'] ? '' : $derece, $c, $rakip]);
        foreach (q("SELECT s.match_id,s.athlete_id FROM match_squad s JOIN club_matches x ON x.club_id=s.club_id AND x.id=s.match_id WHERE s.club_id=? AND x.opponent=? AND x.status='played' ORDER BY s.athlete_id", [$c, $rakip])->fetchAll() as $i => $k)
            q('UPDATE match_squad SET points=? WHERE club_id=? AND match_id=? AND athlete_id=?', [$s['team'] && $rakip === 'Çınar SK' ? ($sayi[$i] ?? 0) : null, $c, $k['match_id'], $k['athlete_id']]);
    }
    $haber = $s['team'] ? ['U14 takımımız haftayı galibiyetle kapattı', "Çınar SK karşısında $g[0]-$g[1] kazanan takımımızı kutluyoruz. Emeği geçen sporcularımıza ve hocalarımıza teşekkürler."]
        : ['U14 sporcularımız üç madalyayla döndü', 'Kış Kupası\'nda iki altın ve bir gümüş madalya kazanan sporcularımızı kutluyoruz. Emeği geçen hocalarımıza teşekkürler.'];
    q("UPDATE news SET title=?,body=? WHERE club_id=? AND title IN ('U14 takımımız haftayı galibiyetle kapattı','U14 sporcularımız üç madalyayla döndü')", [...$haber, $c]);
}
