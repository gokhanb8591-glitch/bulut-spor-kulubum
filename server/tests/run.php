<?php
// Kullanım: php tests/run.php   (bellek içi SQLite üzerinde çalışır; MySQL gerektirmez)
declare(strict_types=1);
require_once __DIR__ . '/../src/routes.php';
require_once __DIR__ . '/../src/migrate.php';
require_once __DIR__ . '/../src/demo.php';
$yuklemeDizini = sys_get_temp_dir() . '/bsk-test-' . bin2hex(random_bytes(4));
App::boot(new PDO('sqlite::memory:'), ['timezone' => 'Europe/Istanbul', 'upload_dir' => $yuklemeDizini]);
migrate(App::$pdo);

$pass = 0; $failures = [];
function check(string $name, bool $ok): void { global $pass, $failures; if ($ok) $pass++; else $failures[] = $name; }
/** İsteği çalıştırır; [durum kodu, veri ya da hata mesajı] döner. */
function call(string $m, string $r, array $q = [], array $b = [], ?string $t = null): array {
    try { return [200, handle($m, $r, $q, $b, $t)]; } catch (ApiError $e) { return [$e->status, $e->getMessage()]; }
}
function login(string $code, string $phone, string $pw = 'ornek1234'): string { return handle('POST', 'login', [], ['club_code' => $code, 'phone' => $phone, 'password' => $pw], null)['auth']['access_token']; }

// İki ayrı kulüp, aynı telefonlarla (telefon çakışması kulüpleri birbirine bağlamamalı)
seed_demo('kulup-a'); seed_demo('kulup-b');
$A = login('kulup-a', '5550000001'); $B = login('kulup-b', '5550000001');
$coachA = login('kulup-a', '5550000002'); $coachA2 = login('kulup-a', '5550000003');
$parentA = login('kulup-a', '5550000100'); $parentA2 = login('kulup-a', '5550000101');

$clubA = (int)handle('GET', 'me', [], [], $A)['club']['id']; $clubB = (int)handle('GET', 'me', [], [], $B)['club']['id'];
check('iki kulüp ayrı', $clubA !== $clubB);

// ---- 1) Giriş ve temel akış ----
check('yanlış şifre 401', call('POST', 'login', [], ['club_code' => 'kulup-a', 'phone' => '5550000001', 'password' => 'yanlis'])[0] === 401);
check('yanlış kulüp koduyla giriş yok', call('POST', 'login', [], ['club_code' => 'kulup-x', 'phone' => '5550000001', 'password' => 'ornek1234'])[0] === 401);
check('oturumsuz istek 401', call('GET', 'groups')[0] === 401);
$gA = handle('GET', 'groups', [], [], $A)['rows']; $gB = handle('GET', 'groups', [], [], $B)['rows'];
check('A üç grup görür', count($gA) === 3);
$athA = handle('GET', 'athletes', [], [], $A)['rows']; $athB = handle('GET', 'athletes', [], [], $B)['rows'];
check('A 18 sporcu görür', count($athA) === 18);

// ---- 2) Kulüpler arası yalıtım: B, A'nın kimlikleriyle hiçbir şeye ulaşamamalı ----
$idsA = fn(array $rows, string $k = 'id') => array_map('intval', array_column($rows, $k));
$trA = handle('GET', 'trainings', ['date_from' => date('Y-m-d', strtotime('-14 days')), 'date_to' => date('Y-m-d', strtotime('+14 days'))], [], $A)['rows'];
$trB = handle('GET', 'trainings', ['date_from' => date('Y-m-d', strtotime('-14 days')), 'date_to' => date('Y-m-d', strtotime('+14 days'))], [], $B)['rows'];
$usersA = handle('GET', 'users', [], [], $A)['rows']; $usersB = handle('GET', 'users', [], [], $B)['rows'];
$venA = handle('GET', 'venues', [], [], $A)['rows']; $schA = handle('GET', 'schedules', [], [], $A)['rows'];
foreach ([['groups', $gA, $gB], ['athletes', $athA, $athB], ['trainings', $trA, $trB], ['users', $usersA, $usersB]] as [$n, $a, $b])
    check("liste kesişmiyor: $n", !array_intersect($idsA($a), $idsA($b)) && count($a) > 0 && count($b) > 0);

$gidA = (int)$gA[0]['id']; $aidA = (int)$athA[0]['id']; $uidA = (int)$usersA[1]['id']; $vidA = (int)$venA[0]['id'];
$schedA = (int)$schA[0]['id'];
$futureA = array_values(array_filter($trA, fn($t) => $t['status'] === 'scheduled'))[0];
$doneA = array_values(array_filter($trA, fn($t) => $t['status'] === 'completed'))[0];
$tidA = (int)$futureA['id'];
$denied = fn(array $r) => in_array($r[0], [403, 404], true);
$cross = [
    'grup düzenleme' => ['POST', 'groups', [], ['id' => $gidA, 'name' => 'ele geçirildi']],
    'saha düzenleme' => ['POST', 'venues', [], ['id' => $vidA, 'name' => 'ele geçirildi']],
    'idman saati ekleme' => ['POST', 'schedules', [], ['group_id' => $gidA, 'weekday' => 1, 'start_time' => '10:00']],
    'idman saati silme' => ['POST', 'schedules/delete', [], ['id' => $schedA]],
    'üye düzenleme' => ['POST', 'users', [], ['id' => $uidA, 'full_name' => 'x', 'phone' => '5559999999', 'role' => 'admin']],
    'şifre sıfırlama' => ['POST', 'users/password', [], ['id' => $uidA]],
    'hocaya A grubu yetkisi' => ['POST', 'users', [], ['full_name' => 'x', 'phone' => '5558888888', 'role' => 'coach', 'group_ids' => [$gidA]]],
    'sporcu düzenleme' => ['POST', 'athletes', [], ['id' => $aidA, 'full_name' => 'x', 'birth_date' => '2015-01-01', 'group_id' => (int)$gB[0]['id']]],
    'A grubuna sporcu ekleme' => ['POST', 'athletes', [], ['full_name' => 'x', 'birth_date' => '2015-01-01', 'group_id' => $gidA]],
    'A grubuna idman açma' => ['POST', 'trainings', [], ['group_id' => $gidA, 'training_date' => date('Y-m-d'), 'start_time' => '09:00']],
    'idman iptali' => ['POST', 'trainings/cancel', [], ['id' => $tidA]],
    'yoklama okuma' => ['GET', 'attendance', ['training_id' => $tidA], []],
    'yoklama yazma' => ['POST', 'attendance', [], ['training_id' => $tidA, 'revision' => $futureA['revision'], 'items' => [['athlete_id' => $aidA, 'status' => 'present']]]],
    'yoklama bitirme' => ['POST', 'attendance/complete', [], ['training_id' => $tidA]],
    'yoklama onayı' => ['POST', 'attendance/approve', [], ['training_id' => (int)$doneA['id']]],
    'düzeltme isteği' => ['POST', 'corrections', [], ['training_id' => (int)$doneA['id'], 'reason' => 'x', 'items' => [['athlete_id' => $aidA, 'status' => 'present']]]],
    'sporcu yoklama geçmişi' => ['GET', 'athlete-attendance', ['athlete_id' => $aidA], []],
];
foreach ($cross as $name => [$m, $r, $qy, $b]) check("B yöneticisi engellendi: $name", $denied(call($m, $r, $qy, $b, $B)));
// B kendi idmanına A'nın sporcusunu yoklamaya yazamamalı
$futureB = array_values(array_filter($trB, fn($t) => $t['status'] === 'scheduled'))[0];
check('B idmanına A sporcusu yazılamaz', $denied(call('POST', 'attendance', [], ['training_id' => (int)$futureB['id'], 'revision' => $futureB['revision'], 'items' => [['athlete_id' => $aidA, 'status' => 'present']]], $B)));
check('süzgeçle A grubu sorulunca boş döner', count(handle('GET', 'athletes', ['group_id' => $gidA], [], $B)['rows']) === 0);
check('süzgeçle A grubunun idmanları boş döner', count(handle('GET', 'trainings', ['group_id' => $gidA, 'date_from' => date('Y-m-d', strtotime('-14 days')), 'date_to' => date('Y-m-d', strtotime('+14 days'))], [], $B)['rows']) === 0);
// Saldırı denemelerinden sonra A'nın verisi değişmemiş olmalı
check('A verisi bozulmadı', handle('GET', 'groups', [], [], $A)['rows'] == $gA && handle('GET', 'athletes', [], [], $A)['rows'] == $athA && count(handle('GET', 'users', [], [], $A)['rows']) === count($usersA));
// Veritabanı düzeyi: kod atlansa bile çapraz kulüp bağlantısı kurulamaz
$fkBlocked = function (string $sql, array $args): bool { try { q($sql, $args); return false; } catch (PDOException) { return true; } };
check('VT: B sporcusu A grubuna bağlanamaz', $fkBlocked('INSERT INTO athletes(club_id,group_id,full_name,birth_date,created_at) VALUES(?,?,?,?,?)', [$clubB, $gidA, 'x', '2015-01-01', now()]));
check('VT: B yoklaması A sporcusuna bağlanamaz', $fkBlocked('INSERT INTO attendance(club_id,training_id,athlete_id,status,marked_by,updated_at) VALUES(?,?,?,?,?,?)', [$clubB, (int)$futureB['id'], $aidA, 'present', (int)$usersB[0]['id'], now()]));
check('VT: B hocası A grubuna yetkilendirilemez', $fkBlocked('INSERT INTO coach_groups(club_id,user_id,group_id) VALUES(?,?,?)', [$clubB, (int)$usersB[0]['id'], $gidA]));
check('VT: B idmanı A grubuna açılamaz', $fkBlocked('INSERT INTO trainings(club_id,group_id,training_date,start_time,created_by) VALUES(?,?,?,?,?)', [$clubB, $gidA, '2030-01-01', '10:00', (int)$usersB[0]['id']]));

// ---- 3) Roller: hoca yalnız yetkili gruplarını görür ----
$cg = handle('GET', 'groups', [], [], $coachA)['rows'];
check('hoca iki grubunu görür', array_column($cg, 'name') === ['U10', 'U12']);
$u14 = (int)array_values(array_filter($gA, fn($g) => $g['name'] === 'U14'))[0]['id'];
check('hoca yetkisiz grubun sporcusunu görmez', !in_array($u14, $idsA(handle('GET', 'athletes', [], [], $coachA)['rows'], 'group_id'), true));
check('hoca yetkisiz grubun idmanını görmez', !in_array($u14, $idsA(handle('GET', 'trainings', ['date_from' => date('Y-m-d', strtotime('-14 days')), 'date_to' => date('Y-m-d', strtotime('+14 days'))], [], $coachA)['rows'], 'group_id'), true));
$u14tr = array_values(array_filter($trA, fn($t) => (int)$t['group_id'] === $u14 && $t['status'] === 'scheduled'))[0];
check('hoca yetkisiz idmanın yoklamasını açamaz', call('GET', 'attendance', ['training_id' => $u14tr['id']], [], $coachA)[0] === 403);
check('hoca yetkisiz gruba idman açamaz', call('POST', 'trainings', [], ['group_id' => $u14, 'training_date' => date('Y-m-d'), 'start_time' => '08:00'], $coachA)[0] === 403);
foreach (['groups' => ['name' => 'x'], 'users' => ['full_name' => 'x', 'phone' => '5557777777', 'role' => 'admin'], 'athletes' => ['full_name' => 'x', 'birth_date' => '2015-01-01', 'group_id' => $gidA], 'club' => ['name' => 'x']] as $r => $b)
    check("hoca yönetici işlemi yapamaz: $r", call('POST', $r, [], $b, $coachA)[0] === 403);
check('hoca üye listesini göremez', call('GET', 'users', [], [], $coachA)[0] === 403);

// ---- 4) Yoklama akışı ----
$u10 = (int)array_values(array_filter($gA, fn($g) => $g['name'] === 'U10'))[0]['id'];
$t = array_values(array_filter($trA, fn($x) => (int)$x['group_id'] === $u10 && $x['status'] === 'scheduled'))[0];
$roster = handle('GET', 'attendance', ['training_id' => $t['id']], [], $coachA);
check('hoca kendi idmanının listesini görür', count($roster['rows']) === 6);
$items = []; foreach ($roster['rows'] as $j => $a) $items[] = ['athlete_id' => $a['athlete_id'], 'status' => ATTENDANCE_STATES[$j % 4]];
check('eksik işaretle bitirilemez', call('POST', 'attendance/complete', [], ['training_id' => $t['id']], $coachA)[0] === 400);
check('yoklama kaydedilir', call('POST', 'attendance', [], ['training_id' => $t['id'], 'revision' => $roster['training']['revision'], 'items' => $items], $coachA)[0] === 200);
check('eski sürümle kayıt reddedilir', call('POST', 'attendance', [], ['training_id' => $t['id'], 'revision' => $roster['training']['revision'], 'items' => $items], $coachA)[0] === 409);
check('geçersiz durum reddedilir', call('POST', 'attendance', [], ['training_id' => $t['id'], 'revision' => $roster['training']['revision'] + 1, 'items' => [['athlete_id' => $items[0]['athlete_id'], 'status' => 'uçtu']]], $coachA)[0] === 400);
$other = (int)array_values(array_filter($athA, fn($a) => (int)$a['group_id'] === $u14))[0]['id'];
check('başka grubun sporcusu yoklamaya yazılamaz', call('POST', 'attendance', [], ['training_id' => $t['id'], 'revision' => $roster['training']['revision'] + 1, 'items' => [['athlete_id' => $other, 'status' => 'present']]], $coachA)[0] === 400);
check('idman bitirilir', call('POST', 'attendance/complete', [], ['training_id' => $t['id']], $coachA)[0] === 200);
check('bitince hoca doğrudan değiştiremez', call('POST', 'attendance', [], ['training_id' => $t['id'], 'revision' => $roster['training']['revision'] + 2, 'items' => $items], $coachA)[0] === 409);
check('hoca onaylayamaz', call('POST', 'attendance/approve', [], ['training_id' => $t['id']], $coachA)[0] === 403);
$fix = [['athlete_id' => $items[1]['athlete_id'], 'status' => 'present']];
$cr = call('POST', 'corrections', [], ['training_id' => $t['id'], 'reason' => 'Yanlış işaretledim', 'items' => $fix], $coachA);
check('düzeltme isteği gönderilir', $cr[0] === 200);
check('gerekçesiz düzeltme reddedilir', call('POST', 'corrections', [], ['training_id' => $t['id'], 'items' => $fix], $coachA)[0] === 400);
check('hoca düzeltmeyi kendi onaylayamaz', call('POST', 'corrections/decide', [], ['id' => $cr[1]['id'], 'approve' => true], $coachA)[0] === 403);
check('B yöneticisi A düzeltmesini onaylayamaz', $denied(call('POST', 'corrections/decide', [], ['id' => $cr[1]['id'], 'approve' => true], $B)));
check('yönetici bekleyen isteği görür', count(handle('GET', 'corrections', [], [], $A)['rows']) === 1 && count(handle('GET', 'corrections', [], [], $B)['rows']) === 0);
check('yönetici düzeltmeyi onaylar', call('POST', 'corrections/decide', [], ['id' => $cr[1]['id'], 'approve' => true], $A)[0] === 200);
$after = array_column(handle('GET', 'attendance', ['training_id' => $t['id']], [], $A)['rows'], 'status', 'athlete_id');
check('düzeltme uygulandı', $after[$items[1]['athlete_id']] === 'present' && $after[$items[2]['athlete_id']] === $items[2]['status']);
check('ikinci kez karar verilemez', call('POST', 'corrections/decide', [], ['id' => $cr[1]['id'], 'approve' => false], $A)[0] === 400);
check('yönetici idmanı onaylar', call('POST', 'attendance/approve', [], ['training_id' => $t['id']], $A)[0] === 200);
check('aynı saatte ikinci idman açılamaz', call('POST', 'trainings', [], ['group_id' => $u10, 'training_date' => $t['training_date'], 'start_time' => $t['start_time']], $A)[0] === 409);

// ---- 5) Veli: yalnız kendi çocuğu ----
$kids = handle('GET', 'athletes', [], [], $parentA)['rows']; $kids2 = handle('GET', 'athletes', [], [], $parentA2)['rows'];
check('veli yalnız kendi çocuklarını görür', count($kids) === 3 && !array_intersect($idsA($kids), $idsA($kids2)));
check('veli çocuğunun yoklamasını görür', call('GET', 'athlete-attendance', ['athlete_id' => $kids[0]['id']], [], $parentA)[0] === 200);
check('veli başka çocuğun yoklamasını göremez', $denied(call('GET', 'athlete-attendance', ['athlete_id' => $kids2[0]['id']], [], $parentA)));
foreach (['GET trainings', 'GET users', 'GET venues', 'GET corrections'] as $k) { [$m, $r] = explode(' ', $k); check("veli göremez: $r", call($m, $r, [], [], $parentA)[0] === 403); }
check('veli yoklama alamaz', call('POST', 'attendance', [], ['training_id' => $tidA, 'revision' => 1, 'items' => $items], $parentA)[0] === 403);
check('veli grup listesi boş', count(handle('GET', 'groups', [], [], $parentA)['rows']) === 0);

// ---- 6) Oturum ----
check('pasif üye giremez', (function () use ($A, $usersA) { $c = array_values(array_filter($usersA, fn($u) => $u['phone'] === '5550000003'))[0];
    handle('POST', 'users', [], ['id' => $c['id'], 'full_name' => $c['full_name'], 'phone' => $c['phone'], 'role' => 'coach', 'is_active' => 0], $A);
    return call('POST', 'login', [], ['club_code' => 'kulup-a', 'phone' => '5550000003', 'password' => 'ornek1234'])[0] === 401; })());
check('pasif üyenin açık oturumu düşer', call('GET', 'me', [], [], $coachA2)[0] === 401);
handle('POST', 'logout', [], [], $parentA2);
check('çıkıştan sonra oturum geçersiz', call('GET', 'me', [], [], $parentA2)[0] === 401);
for ($i = 0; $i < 8; $i++) call('POST', 'login', [], ['club_code' => 'kulup-a', 'phone' => '5550000002', 'password' => 'yanlis']);
check('8 hatalı denemeden sonra kilit', call('POST', 'login', [], ['club_code' => 'kulup-a', 'phone' => '5550000002', 'password' => 'ornek1234'])[0] === 429);
check('kilit diğer kulübü etkilemez', call('POST', 'login', [], ['club_code' => 'kulup-b', 'phone' => '5550000002', 'password' => 'ornek1234'])[0] === 200);

// ---- 7) Branş şablonu, forma, mevki ----
$A = login('kulup-a', '5550000001');
$me = handle('GET', 'me', [], [], $A);
check('branş şablonu gelir', $me['sport']['key'] === 'basketball' && in_array('Pivot', $me['sport']['positions'], true) && $me['sport']['roster_label'] === 'Kadro');
check('geçersiz branşla kulüp açılamaz', (function () { try { create_club('kulup-z', 'Z', 'Z Y', '5551112233', 'sifre12345', 'kriket'); return false; } catch (ApiError) { return true; } })());
create_club('kulup-y', 'Yüzme Kulübü', 'Y Yönetici', '5551112244', 'sifre12345', 'swimming');
$Y = login('kulup-y', '5551112244', 'sifre12345');
check('yüzme şablonu: stil ve sporcular', (fn($t) => $t['position_label'] === 'Stil' && $t['team'] === false && $t['roster_label'] === 'Sporcular')(handle('GET', 'me', [], [], $Y)['sport']));
$a0 = handle('GET', 'athletes', [], [], $A)['rows'][0];
check('sporcu listesinde forma, mevki ve katılım var', array_key_exists('jersey_no', $a0) && $a0['position'] !== '' && array_key_exists('attendance_rate', $a0) && !array_key_exists('photo_path', $a0));
$kayit = ['id' => $a0['id'], 'full_name' => $a0['full_name'], 'birth_date' => $a0['birth_date'], 'group_id' => $a0['group_id'], 'guardian_name' => $a0['guardian_name'], 'guardian_phone' => $a0['guardian_phone']];
check('başka branşın mevkisi reddedilir', call('POST', 'athletes', [], $kayit + ['position' => 'Kaleci'], $A)[0] === 400);
check('geçerli mevki ve forma kaydedilir', call('POST', 'athletes', [], $kayit + ['position' => 'Pivot', 'jersey_no' => 23], $A)[0] === 200);
check('forma numarası sınırı', call('POST', 'athletes', [], $kayit + ['jersey_no' => 5000], $A)[0] === 400);
check('hoca veli telefonunu görmez', (fn($r) => $r && $r[0]['guardian_phone'] === '')(handle('GET', 'athletes', [], [], login('kulup-b', '5550000002'))['rows']));

// ---- 8) Fotoğraf ----
$img = imagecreatetruecolor(1200, 800); imagefill($img, 0, 0, imagecolorallocate($img, 20, 120, 180));
ob_start(); imagepng($img); $png = base64_encode((string)ob_get_clean());
$parentOf = fn(string $tok) => handle('GET', 'athletes', [], [], $tok)['rows'];
$pA = login('kulup-a', '5550000100'); $kid = $parentOf($pA)[0]; $pA2 = login('kulup-a', '5550000101'); $otherKid = $parentOf($pA2)[0];
check('fotoğrafsız sporcuda 404', call('GET', 'athlete-photo', ['id' => $kid['id']], [], $A)[0] === 404);
check('bozuk veri reddedilir', call('POST', 'athletes/photo', [], ['id' => $kid['id'], 'image_base64' => base64_encode(str_repeat('x', 500))], $A)[0] === 400);
check('PHP dosyası fotoğraf diye yüklenemez', call('POST', 'athletes/photo', [], ['id' => $kid['id'], 'image_base64' => base64_encode('<?php echo 1; ?>' . str_repeat(' ', 200))], $A)[0] === 400);
check('veli fotoğraf yükleyemez', call('POST', 'athletes/photo', [], ['id' => $kid['id'], 'image_base64' => $png], $pA)[0] === 403);
$up = call('POST', 'athletes/photo', [], ['id' => $kid['id'], 'image_base64' => $png], $A);
check('yönetici fotoğraf yükler', $up[0] === 200 && strlen($up[1]['photo_v']) === 8);
$f = call('GET', 'athlete-photo', ['id' => $kid['id']], [], $A);
$boyut = $f[0] === 200 ? getimagesize($f[1]['__file']) : [0, 0, 0];
check('fotoğraf küçültülüp JPEG yapılır', $boyut[2] === IMAGETYPE_JPEG && $boyut[0] === 640 && str_starts_with($f[1]['__file'], $yuklemeDizini . '/' . $clubA . '/'));
check('veli kendi çocuğunun fotoğrafını görür', call('GET', 'athlete-photo', ['id' => $kid['id']], [], $pA)[0] === 200);
check('başka veli göremez', $denied(call('GET', 'athlete-photo', ['id' => $kid['id']], [], $pA2)));
check('B kulübü fotoğrafı göremez', $denied(call('GET', 'athlete-photo', ['id' => $kid['id']], [], $B)));
check('B kulübü A sporcusuna fotoğraf yükleyemez', $denied(call('POST', 'athletes/photo', [], ['id' => $kid['id'], 'image_base64' => $png], $B)));
check('oturumsuz fotoğraf yok', call('GET', 'athlete-photo', ['id' => $kid['id']])[0] === 401);
$eski = $f[1]['__file']; handle('POST', 'athletes/photo', [], ['id' => $kid['id'], 'image_base64' => $png], $A);
check('yeni fotoğraf eskisini siler', !is_file($eski) && count(glob($yuklemeDizini . '/' . $clubA . '/*.jpg')) === 1);

// ---- 9) Ana sayfa özeti ----
$h = handle('GET', 'home', [], [], $A);
check('yönetici özeti', $h['stats']['athletes'] === 18 && is_int($h['stats']['month_rate']) && is_array($h['today']));
$hb = handle('GET', 'home', [], [], login('kulup-b', '5550000002'));
check('hoca özeti yalnız kendi grupları', $hb['stats']['athletes'] === 12 && $hb['stats']['pending_corrections'] === 0);
$hp = handle('GET', 'home', [], [], $pA);
check('veli özeti yalnız çocukları', count($hp['children']) === 3 && $hp['stats'] === null && $hp['today'] === []);
array_map('unlink', glob($yuklemeDizini . '/*/*.jpg')); array_map('rmdir', glob($yuklemeDizini . '/*')); @rmdir($yuklemeDizini);

echo "Geçen: $pass\n";
if ($failures) { echo "KALAN (" . count($failures) . "):\n - " . implode("\n - ", $failures) . "\n"; exit(1); }
echo "Tüm testler geçti.\n";
