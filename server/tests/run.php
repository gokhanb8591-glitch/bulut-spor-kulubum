<?php
// Kullanım: php tests/run.php   (bellek içi SQLite üzerinde çalışır; MySQL gerektirmez)
declare(strict_types=1);
require_once __DIR__ . '/../src/routes.php';
require_once __DIR__ . '/../src/migrate.php';
require_once __DIR__ . '/../src/demo.php';
$yuklemeDizini = sys_get_temp_dir() . '/bsk-test-' . bin2hex(random_bytes(4));
// Gerçek MySQL ya da MariaDB üzerinde denemek için boş bir veritabanıyla: BSK_TEST_DSN, BSK_TEST_USER, BSK_TEST_PASS
App::boot(new PDO(getenv('BSK_TEST_DSN') ?: 'sqlite::memory:', getenv('BSK_TEST_USER') ?: null, getenv('BSK_TEST_PASS') ?: null), ['timezone' => 'Europe/Istanbul', 'upload_dir' => $yuklemeDizini]);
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
check('yönetici özeti', $h['stats']['athletes'] === 18 && (is_int($h['stats']['month_rate']) || date('j') === '1') && is_array($h['today']));
$hb = handle('GET', 'home', [], [], login('kulup-b', '5550000002'));
check('hoca özeti yalnız kendi grupları', $hb['stats']['athletes'] === 12 && $hb['stats']['pending_corrections'] === 0);
$hp = handle('GET', 'home', [], [], $pA);
check('veli özeti yalnız çocukları', count($hp['children']) === 3 && $hp['stats'] === null && $hp['today'] === []);
// ---- 10) Maç programı ----
$cB = login('kulup-b', '5550000002'); $pB = login('kulup-b', '5550000100');
$gunler = fn(int $n) => date('Y-m-d', strtotime("$n days"));
$gB10 = (int)$gB[0]['id']; $gB12 = (int)$gB[1]['id']; $gB14 = (int)$gB[2]['id'];
$mac = fn(int $g, array $ek = []) => $ek + ['group_id' => $g, 'title' => 'Lig maçı', 'opponent' => 'Rakip SK', 'is_home' => 0, 'place' => 'Salon', 'match_date' => $gunler(0), 'start_time' => '12:00'];
$yak = handle('GET', 'matches', [], [], $B)['rows']; $gec = handle('GET', 'matches', ['scope' => 'past'], [], $B)['rows'];
check('yaklaşan ve geçmiş maçlar ayrılır', count($yak) === 3 && count($gec) === 2 && $yak[0]['match_date'] < $yak[1]['match_date'] && $gec[0]['match_date'] > $gec[1]['match_date']);
check('hoca yalnız kendi gruplarının maçını görür', array_unique(array_column(handle('GET', 'matches', [], [], $cB)['rows'], 'group_name')) == ['U12', 'U10']);
check('hoca yetkisiz gruba maç açamaz', call('POST', 'matches', [], $mac($gB14), $cB)[0] === 403);
$m1 = call('POST', 'matches', [], $mac($gB10), $cB);
check('hoca kendi grubuna maç açar', $m1[0] === 200); $mid = $m1[1]['id'];
check('rakipsiz maç reddedilir', call('POST', 'matches', [], $mac($gB10, ['opponent' => ' ']), $B)[0] === 400);
check('geçersiz tarih ve saat reddedilir', call('POST', 'matches', [], $mac($gB10, ['match_date' => '2026-02-31']), $B)[0] === 400 && call('POST', 'matches', [], $mac($gB10, ['start_time' => '25:00']), $B)[0] === 400);
$det = handle('GET', 'match', ['id' => $mid], [], $cB); $kadroIds = array_column($det['roster'], 'id');
check('maç ayrıntısında grubun sporcuları gelir', count($kadroIds) === 6 && !array_key_exists('photo_path', $det['roster'][0]) && (int)$det['match']['is_home'] === 0);
check('kadro kaydedilir', handle('POST', 'matches/squad', [], ['id' => $mid, 'athlete_ids' => array_slice($kadroIds, 0, 4)], $cB)['squad_count'] === 4);
check('kadro yeniden kaydedilince yinelenmez', handle('POST', 'matches/squad', [], ['id' => $mid, 'athlete_ids' => array_slice($kadroIds, 0, 3)], $cB)['squad_count'] === 3 && (int)handle('GET', 'match', ['id' => $mid], [], $cB)['match']['squad_count'] === 3);
$b14 = (int)handle('GET', 'athletes', ['group_id' => $gB14], [], $B)['rows'][0]['id'];
check('başka grubun sporcusu kadroya giremez', call('POST', 'matches/squad', [], ['id' => $mid, 'athlete_ids' => [$b14]], $B)[0] === 400);
check('kadrolu maçın grubu değişmez', call('POST', 'matches', [], $mac($gB12, ['id' => $mid]), $B)[0] === 400);
check('tek taraflı skor reddedilir', call('POST', 'matches/result', [], ['id' => $mid, 'our_score' => 5, 'their_score' => ''], $cB)[0] === 400);
check('sayı olmayan skor reddedilir', call('POST', 'matches/result', [], ['id' => $mid, 'our_score' => '-1', 'their_score' => '3'], $cB)[0] === 400);
check('tarihi gelmemiş maça skor girilmez', call('POST', 'matches/result', [], ['id' => $yak[0]['id'], 'our_score' => 1, 'their_score' => 0], $B)[0] === 400);
check('skor kaydedilir (sıfır dahil)', call('POST', 'matches/result', [], ['id' => $mid, 'our_score' => '20', 'their_score' => '0'], $cB)[0] === 200
    && (fn($m) => $m['status'] === 'played' && (int)$m['our_score'] === 20 && $m['their_score'] !== null && (int)$m['their_score'] === 0)(handle('GET', 'match', ['id' => $mid], [], $cB)['match']));
check('oynanmış maç iptal edilemez', call('POST', 'matches/cancel', [], ['id' => $mid], $B)[0] === 400);
check('boş sonuç maçı planlandıya döndürür', call('POST', 'matches/result', [], ['id' => $mid], $cB)[0] === 200 && handle('GET', 'match', ['id' => $mid], [], $cB)['match']['status'] === 'scheduled');
check('iptal ve geri alma', call('POST', 'matches/cancel', [], ['id' => $mid], $cB)[0] === 200 && call('POST', 'matches/result', [], ['id' => $mid, 'our_score' => 2, 'their_score' => 1], $cB)[0] === 400
    && call('POST', 'matches/cancel', [], ['id' => $mid, 'cancelled' => false], $cB)[0] === 200 && handle('GET', 'match', ['id' => $mid], [], $cB)['match']['status'] === 'scheduled');
check('hoca maç silemez', call('POST', 'matches/delete', [], ['id' => $mid], $cB)[0] === 403);
// Veli: yalnız çocuğunun grubu, kadroda yalnız kendi çocuğunun adı
$velininGruplari = array_unique(array_map('intval', array_column(handle('GET', 'athletes', [], [], $pB)['rows'], 'group_id')));
$veliMac = array_merge(handle('GET', 'matches', [], [], $pB)['rows'], handle('GET', 'matches', ['scope' => 'past'], [], $pB)['rows']);
check('veli yalnız çocuğunun grubunun maçını görür', $veliMac && !array_diff(array_map('intval', array_column($veliMac, 'group_id')), $velininGruplari));
$disGrup = array_values(array_diff([$gB10, $gB12, $gB14], $velininGruplari))[0];
$disMac = handle('POST', 'matches', [], $mac($disGrup, ['match_date' => $gunler(2)]), $B)['id'];
check('veli başka grubun maçını açamaz', call('GET', 'match', ['id' => $disMac], [], $pB)[0] === 404);
$km = handle('GET', 'home', [], [], $pB)['club_matches']; $dis = array_values(array_filter($km, fn($m) => (int)$m['id'] === (int)$disMac));
check('veli ana sayfasında kulübün sıradaki en çok beş maçı, tarih sırasıyla', count($km) >= 1 && count($km) <= 5 && array_column($km, 'match_date') === (function ($x) { sort($x); return $x; })(array_column($km, 'match_date')) && min(array_column($km, 'match_date')) >= date('Y-m-d'));
check('başka grubun maçında yalnız program bilgisi var', count($dis) === 1 && $dis[0]['own'] === 0 && $dis[0]['my_children'] === [] && !array_key_exists('note', $dis[0]) && !array_key_exists('squad_count', $dis[0]));
check('sıradaki maçlar kendi kulübünden', !array_diff(array_column($km, 'id'), q('SELECT m.id FROM club_matches m JOIN users u ON u.club_id=m.club_id WHERE u.id=?', [handle('GET', 'me', [], [], $pB)['user']['id']])->fetchAll(PDO::FETCH_COLUMN)));
check('yönetici ana sayfasında veli maç listesi yok', !array_key_exists('club_matches', handle('GET', 'home', [], [], $B)));
$veliDet = handle('GET', 'match', ['id' => $veliMac[0]['id']], [], $pB);
check('veli kadro adlarını almaz', $veliDet['roster'] === [] && array_key_exists('my_children', $veliDet['match']));
foreach (['matches' => $mac($velininGruplari[0]), 'matches/squad' => ['id' => $mid, 'athlete_ids' => []], 'matches/result' => ['id' => $mid], 'matches/cancel' => ['id' => $mid], 'matches/delete' => ['id' => $mid], 'news' => ['title' => 'x', 'group_id' => $velininGruplari[0]]] as $r => $b)
    check("veli yazamaz: $r", call('POST', $r, [], $b, $pB)[0] === 403);
// Kulüpler arası yalıtım
foreach (['GET match' => ['id' => $mid], 'POST matches' => $mac($gidA), 'POST matches/result' => ['id' => $mid, 'our_score' => 1, 'their_score' => 0], 'POST matches/squad' => ['id' => $mid, 'athlete_ids' => []], 'POST matches/cancel' => ['id' => $mid], 'POST matches/delete' => ['id' => $mid]] as $k => $b) {
    [$m, $r] = explode(' ', $k); if ($r === 'matches') $b = $mac($gB10);
    check("A yöneticisi B maçına ulaşamaz: $k", $denied(call($m, $r, $m === 'GET' ? $b : [], $m === 'POST' ? $b : [], $A)));
}
check('B maçına A sporcusu yazılamaz', $denied(call('POST', 'matches/squad', [], ['id' => $mid, 'athlete_ids' => [$aidA]], $B)));
check('VT: B maçı A grubuna açılamaz', $fkBlocked('INSERT INTO club_matches(club_id,group_id,match_date,start_time,created_by,created_at) VALUES(?,?,?,?,?,?)', [$clubB, $gidA, '2030-01-01', '10:00', (int)$usersB[0]['id'], now()]));
check('VT: B kadrosuna A sporcusu bağlanamaz', $fkBlocked('INSERT INTO match_squad(club_id,match_id,athlete_id) VALUES(?,?,?)', [$clubB, $mid, $aidA]));
check('yönetici kadrolu maçı siler', call('POST', 'matches/delete', [], ['id' => $mid], $B)[0] === 200 && call('GET', 'match', ['id' => $mid], [], $B)[0] === 404);
// Branşa göre: bireysel branşta ad zorunlu, skor yerine sonuç metni; voleybolda set skoru
$gY = handle('POST', 'groups', [], ['name' => 'Performans'], $Y)['id'];
check('yüzmede yarış adı zorunlu', call('POST', 'matches', [], ['group_id' => $gY, 'match_date' => $gunler(0), 'start_time' => '09:00'], $Y)[0] === 400);
$yaris = handle('POST', 'matches', [], ['group_id' => $gY, 'title' => 'İl Şampiyonası', 'match_date' => $gunler(0), 'start_time' => '09:00'], $Y)['id'];
check('yüzmede sonuç metni yeter', call('POST', 'matches/result', [], ['id' => $yaris, 'result_note' => '2 altın, 1 gümüş'], $Y)[0] === 200 && handle('GET', 'home', [], [], $Y)['last_match']['result_note'] === '2 altın, 1 gümüş');
create_club('kulup-v', 'Voleybol Kulübü', 'V Yönetici', '5551112255', 'sifre12345', 'volleyball'); $V = login('kulup-v', '5551112255', 'sifre12345');
$gV = handle('POST', 'groups', [], ['name' => 'Yıldızlar'], $V)['id']; $mV = handle('POST', 'matches', [], $mac($gV), $V)['id'];
check('voleybolda set skoru denetlenir', call('POST', 'matches/result', [], ['id' => $mV, 'our_score' => 25, 'their_score' => 20], $V)[0] === 400 && call('POST', 'matches/result', [], ['id' => $mV, 'our_score' => 3, 'their_score' => 1, 'score_detail' => '25-20, 22-25, 25-18, 25-19'], $V)[0] === 200);

// ---- 11) Haberler ----
check('yönetici bütün haberleri yeniden eskiye görür', array_column(handle('GET', 'news', [], [], $B)['rows'], 'title')[0] === 'U14 takımımız haftayı galibiyetle kapattı' && count(handle('GET', 'news', [], [], $B)['rows']) === 3);
check('hoca kulüp geneli haber ekleyemez', call('POST', 'news', [], ['title' => 'x'], $cB)[0] === 403);
check('hoca yetkisiz gruba haber ekleyemez', call('POST', 'news', [], ['title' => 'x', 'group_id' => $gB14], $cB)[0] === 403);
check('başlıksız haber reddedilir', call('POST', 'news', [], ['body' => 'x'], $B)[0] === 400);
$h1 = handle('POST', 'news', [], ['title' => 'Dış grup', 'group_id' => $disGrup, 'image_base64' => $png], $B)['id'];
$h2 = handle('POST', 'news', [], ['title' => 'Herkese', 'image_base64' => $png], $B)['id'];
$veliHaber = array_column(handle('GET', 'news', [], [], $pB)['rows'], 'id');
check('veli genel haberi görür, başka grubunkini görmez', in_array($h2, $veliHaber) && !in_array($h1, $veliHaber));
check('veli haber fotoğrafı yetkisi', call('GET', 'news-photo', ['id' => $h2], [], $pB)[0] === 200 && call('GET', 'news-photo', ['id' => $h1], [], $pB)[0] === 404);
$hf = handle('GET', 'news-photo', ['id' => $h2], [], $B)['__file'];
check('haber fotoğrafı büyük boyda saklanır', getimagesize($hf)[0] === 1200);
check('hoca başkasının haberini değiştiremez', call('POST', 'news', [], ['id' => $h2, 'title' => 'y', 'group_id' => $gB10], $cB)[0] === 403 && call('POST', 'news/delete', [], ['id' => $h2], $cB)[0] === 403);
$h3 = handle('POST', 'news', [], ['title' => 'Hocadan', 'group_id' => $gB10], $cB)['id'];
check('hoca kendi haberini düzenler ve siler', call('POST', 'news', [], ['id' => $h3, 'title' => 'Yeni', 'group_id' => $gB10], $cB)[0] === 200 && call('POST', 'news/delete', [], ['id' => $h3], $cB)[0] === 200);
check('A kulübü B haberine ulaşamaz', $denied(call('GET', 'news-photo', ['id' => $h2], [], $A)) && $denied(call('POST', 'news', [], ['id' => $h2, 'title' => 'x'], $A)) && $denied(call('POST', 'news/delete', [], ['id' => $h2], $A)) && !in_array($h2, array_column(handle('GET', 'news', [], [], $A)['rows'], 'id')));
check('B haberi A grubuna yazılamaz', $denied(call('POST', 'news', [], ['title' => 'x', 'group_id' => $gidA], $B)));
check('VT: B haberi A grubuna bağlanamaz', $fkBlocked('INSERT INTO news(club_id,group_id,title,body,created_by,created_at,updated_at) VALUES(?,?,?,?,?,?,?)', [$clubB, $gidA, 'x', '', (int)$usersB[0]['id'], now(), now()]));
check('düzenlemede fotoğraf korunur', call('POST', 'news', [], ['id' => $h2, 'title' => 'Herkese 2'], $B)[0] === 200 && is_file($hf));
check('fotoğraf kaldırılınca dosya silinir', call('POST', 'news', [], ['id' => $h2, 'title' => 'Herkese 2', 'remove_photo' => true], $B)[0] === 200 && !is_file($hf));
check('haber silinince fotoğrafı da silinir', (function () use ($h1, $B) { $f = handle('GET', 'news-photo', ['id' => $h1], [], $B)['__file']; handle('POST', 'news/delete', [], ['id' => $h1], $B); return !is_file($f); })());
$son = array_column(handle('GET', 'news', [], [], $B)['rows'], 'id');
check('eski haberler sayfalanır', array_column(handle('GET', 'news', ['before_id' => $son[0]], [], $B)['rows'], 'id') === array_slice($son, 1));
$ev = handle('GET', 'home', [], [], $B);
check('ana sayfada sıradaki maç, son sonuç ve haberler', $ev['next_match']['status'] === 'scheduled' && (int)$ev['last_match']['our_score'] === 58 && count($ev['news']) === 3);
check('veli ana sayfası yalnız kendi gruplarından', in_array((int)handle('GET', 'home', [], [], $pB)['next_match']['group_id'], $velininGruplari, true));

// ---- 12) Aidat ----
create_club('kulup-d', 'Aidat Kulübü', 'D Yönetici', '5551113300', 'sifre12345', 'football'); $D = login('kulup-d', '5551113300', 'sifre12345');
$gun0 = date('Y-m'); $ayOnce = fn(int $n) => date('Y-m', strtotime(date('Y-m-01') . " -$n months"));
$kulupD = ['name' => 'Aidat Kulübü', 'dues_amount' => 1000.10, 'dues_day' => 1, 'sibling_discount' => 25];
$gD = handle('POST', 'groups', [], ['name' => 'U10'], $D)['id'];
check('tutar yokken aidat oluşmaz', call('POST', 'dues/generate', [], ['period' => $gun0], $D)[0] === 400);
handle('POST', 'club', [], $kulupD, $D);
$spr = fn(string $ad, string $dogum, string $tel) => handle('POST', 'athletes', [], ['full_name' => $ad, 'birth_date' => $dogum, 'group_id' => $gD, 'guardian_name' => 'Veli', 'guardian_phone' => $tel], $D);
$s1r = $spr('Abi', '2012-01-01', '5557000001'); $s1 = $s1r['id']; $s2 = $spr('Kardeş', '2015-01-01', '5557000001')['id']; $s3 = $spr('Tek', '2014-01-01', '5557000002')['id']; $s4 = $spr('Burslu', '2014-01-01', '5557000003')['id'];
$pD = login('kulup-d', '5557000001', $s1r['parent_initial_password']);
handle('POST', 'exemptions', [], ['athlete_id' => $s4, 'from_period' => $ayOnce(1), 'to_period' => $gun0], $D);
check('aidat üç sporcuya yazılır, muaf atlanır', handle('POST', 'dues/generate', [], ['period' => $gun0], $D)['created'] === 3);
check('ikinci kez üretince yinelenmez', handle('POST', 'dues/generate', [], ['period' => $gun0], $D)['created'] === 0);
$dl = handle('GET', 'dues', ['period' => $gun0], [], $D); $ch = array_column($dl['rows'], null, 'athlete_id');
check('kardeş indirimi yalnız küçüğe, kuruşu kuruşuna', $ch[$s1]['amount'] === 1000.10 && $ch[$s2]['amount'] === 750.07 && $ch[$s2]['discount'] === 250.03 && $ch[$s3]['amount'] === 1000.10 && $dl['summary']['total'] === 2750.27);
check('çok ileri ay reddedilir', call('POST', 'dues/generate', [], ['period' => date('Y-m', strtotime(date('Y-m-01') . ' +2 months'))], $D)[0] === 400);
check('fazla tahsilat reddedilir', call('POST', 'dues/pay', [], ['charge_id' => $ch[$s1]['id'], 'amount' => '1000.11'], $D)[0] === 400);
check('sıfır, eksi ve bozuk tutar reddedilir', !array_filter(['0', '-5', 'abc', '1.234', ''], fn($x) => call('POST', 'dues/pay', [], ['charge_id' => $ch[$s1]['id'], 'amount' => $x], $D)[0] !== 400));
check('gelecek tarihli tahsilat reddedilir', call('POST', 'dues/pay', [], ['charge_id' => $ch[$s1]['id'], 'amount' => 1, 'paid_on' => $gunler(1)], $D)[0] === 400);
$od1 = handle('POST', 'dues/pay', [], ['charge_id' => $ch[$s1]['id'], 'amount' => '400,05', 'method' => 'transfer'], $D);
check('kısmi ödeme ve virgüllü tutar', $od1['remaining'] === 600.05);
$od2 = handle('POST', 'dues/pay', [], ['charge_id' => $ch[$s1]['id'], 'amount' => 600.05], $D);
check('ödenmiş aidata ikinci tahsilat yok', $od2['remaining'] === 0.0 && call('POST', 'dues/pay', [], ['charge_id' => $ch[$s1]['id'], 'amount' => 1], $D)[0] === 409);
$oz = handle('GET', 'dues', ['period' => $gun0], [], $D)['summary'];
check('özet: ödenen ve kalan', $oz['paid'] === 1000.10 && $oz['remaining'] === 1750.17 && $oz['paid_count'] === 1);
check('tahsilat iptali borcu geri açar, iki kez iptal olmaz', call('POST', 'dues/pay-cancel', [], ['id' => $od2['id']], $D)[0] === 200 && call('POST', 'dues/pay-cancel', [], ['id' => $od2['id']], $D)[0] === 400
    && handle('GET', 'dues/athlete', ['athlete_id' => $s1], [], $D)['debt'] === 600.05);
check('tutar ödenenin altına inemez, sıfırlanabilir', call('POST', 'dues/charge', [], ['id' => $ch[$s1]['id'], 'amount' => 100], $D)[0] === 400 && call('POST', 'dues/charge', [], ['id' => $ch[$s3]['id'], 'amount' => 0], $D)[0] === 200
    && array_column(handle('GET', 'dues', ['period' => $gun0], [], $D)['rows'], 'status', 'athlete_id')[$s3] === 'paid');
handle('POST', 'dues/custom', [], ['athlete_id' => $s3, 'amount' => 300], $D); handle('POST', 'dues/generate', [], ['period' => $ayOnce(1)], $D);
$ch1 = array_column(handle('GET', 'dues', ['period' => $ayOnce(1)], [], $D)['rows'], null, 'athlete_id');
check('özel tutar sonraki tahakkukta geçerli', $ch1[$s3]['amount'] === 300.0 && !isset($ch1[$s4]));
$muaf = handle('POST', 'exemptions', [], ['athlete_id' => $s1, 'from_period' => $ayOnce(1)], $D);
check('muafiyet ödemesiz ayı kaldırır, ödemeliye dokunmaz', $muaf['removed'] === 1 && count(handle('GET', 'dues/athlete', ['athlete_id' => $s1], [], $D)['charges']) === 1);
check('ters muafiyet aralığı reddedilir', call('POST', 'exemptions', [], ['athlete_id' => $s3, 'from_period' => $gun0, 'to_period' => $ayOnce(1)], $D)[0] === 400);
check('sınır kapalıyken pasife alma önerisi yok', handle('GET', 'dues', [], [], $D)['over_limit'] === []);
check('gün sınırı kulüp ayarlarından değişmez', call('POST', 'club', [], ['passive_after_days' => 5] + $kulupD, $D)[0] === 400 && call('POST', 'club', [], ['passive_after_days' => 0] + $kulupD, $D)[0] === 200);
q("UPDATE clubs SET passive_after_days=5 WHERE code='kulup-d'"); // Ayarını yeni sayfadan hiç değiştirmemiş eski kulüp
$asan = array_map('intval', array_column(handle('GET', 'dues', [], [], $D)['over_limit'], 'id'));
check('gün sınırını aşan borçlular listelenir', in_array($s2, $asan, true) && in_array($s3, $asan, true));
check('yalnız listedeki sporcu pasife alınır', handle('POST', 'dues/passivate', [], ['athlete_ids' => [$s3, $s4]], $D)['count'] === 1 && (int)array_column(handle('GET', 'athletes', [], [], $D)['rows'], 'is_active', 'id')[$s4] === 1);
handle('POST', 'club', [], ['name' => 'Aidat Kulübü', 'dues_amount' => 1000], $D);
check('eski uygulama kardeş indirimini silmez', (int)handle('GET', 'me', [], [], $D)['club']['sibling_discount'] === 25);
// Yetki
$pdet = handle('GET', 'dues/athlete', ['athlete_id' => $s1], [], $pD);
check('veli kendi çocuğunun aidatını görür, notu görmez', count($pdet['charges']) === 1 && !array_key_exists('note', $pdet['charges'][0]) && !array_key_exists('note', $pdet['payments'][0]));
check('veli başka çocuğun aidatını göremez', $denied(call('GET', 'dues/athlete', ['athlete_id' => $s3], [], $pD)));
$pcA = login('kulup-a', '5550000100'); $coachB = login('kulup-b', '5550000002');
foreach (['GET dues', 'GET cash', 'GET exemptions', 'POST dues/generate', 'POST dues/pay', 'POST dues/pay-cancel', 'POST dues/charge', 'POST dues/custom', 'POST dues/remind', 'POST dues/passivate', 'POST exemptions', 'POST exemptions/delete', 'POST cash', 'POST cash/cancel', 'POST athletes/erase', 'POST club/logo', 'POST demo/fill'] as $k) {
    [$m, $r] = explode(' ', $k); $bd = ['period' => $gun0, 'charge_id' => 1, 'amount' => 1, 'id' => 1, 'athlete_id' => 1, 'direction' => 'in', 'category' => 'x'];
    check("hoca ve veli yapamaz: $k", call($m, $r, [], $bd, $coachB)[0] === 403 && call($m, $r, [], $bd, $pcA)[0] === 403);
}
check('hoca aidat dökümünü göremez', call('GET', 'dues/athlete', ['athlete_id' => $athB[0]['id']], [], $coachB)[0] === 403);
check('hoca sporcu kartında borç görmez', !array_key_exists('debt', handle('GET', 'athlete-card', ['id' => handle('GET', 'athletes', [], [], $coachB)['rows'][0]['id']], [], $coachB)));
// ---- 13) Kasa ----
$once = handle('GET', 'cash', [], [], $D);
check('kasada yalnız iptal edilmemiş aidat var', $once['summary']['dues'] === 400.05 && count($once['rows']) === 1);
$g1 = handle('POST', 'cash', [], ['direction' => 'out', 'category' => 'Kira', 'amount' => '500.05', 'method' => 'cash'], $D); handle('POST', 'cash', [], ['direction' => 'in', 'category' => 'Sponsor', 'amount' => 1000], $D);
$k = handle('GET', 'cash', [], [], $D);
check('kasa toplamları', $k['summary'] === ['dues' => 400.05, 'other_in' => 1000.0, 'out' => 500.05, 'net' => 900.0] && $k['balance'] === ['cash' => 499.95, 'transfer' => 400.05, 'total' => 900.0] && $k['trend'][5]['in'] === 1400.05 && count($k['trend']) === 6);
check('kasa kaydı iptal edilir', call('POST', 'cash/cancel', [], ['id' => $g1['id']], $D)[0] === 200 && handle('GET', 'cash', [], [], $D)['summary']['out'] === 0.0);
check('kasa: tür ve yön zorunlu', call('POST', 'cash', [], ['direction' => 'x', 'category' => 'a', 'amount' => 1], $D)[0] === 400 && call('POST', 'cash', [], ['direction' => 'in', 'amount' => 1], $D)[0] === 400);
// Kulüpler arası
foreach (['dues/pay' => ['charge_id' => $ch[$s2]['id'], 'amount' => 1], 'dues/pay-cancel' => ['id' => $od1['id']], 'dues/charge' => ['id' => $ch[$s2]['id'], 'amount' => 1], 'dues/custom' => ['athlete_id' => $s1, 'amount' => 1], 'exemptions' => ['athlete_id' => $s1], 'exemptions/delete' => ['id' => $muaf['id']], 'cash/cancel' => ['id' => $g1['id']], 'athletes/erase' => ['id' => $s1, 'confirm_name' => 'Abi']] as $r => $b)
    check("A yöneticisi D kaydına ulaşamaz: $r", $denied(call('POST', $r, [], $b, $A)));
check('A yöneticisi D aidat dökümünü ve kartını göremez', $denied(call('GET', 'dues/athlete', ['athlete_id' => $s1], [], $A)) && $denied(call('GET', 'athlete-card', ['id' => $s1], [], $A)));
check('VT: aidat başka kulübün sporcusuna yazılamaz', $fkBlocked('INSERT INTO dues_charges(club_id,athlete_id,period,amount_kurus,due_date,created_at) VALUES(?,?,?,?,?,?)', [$clubA, $s1, '2030-01', 1, '2030-01-01', now()]));
check('VT: tahsilat başka kulübün aidatına yazılamaz', $fkBlocked('INSERT INTO dues_payments(club_id,charge_id,amount_kurus,method,paid_on,created_by,created_at) VALUES(?,?,?,?,?,?,?)', [$clubA, $ch[$s1]['id'], 1, 'cash', '2030-01-01', (int)$usersA[0]['id'], now()]));

// ---- 14) Bildirimler ----
$bd = handle('GET', 'notifications', [], [], $pD);
check('veliye ödeme ve aidat bildirimi gelir', in_array('payment', array_column($bd['rows'], 'kind'), true) && in_array('dues', array_column($bd['rows'], 'kind'), true) && $bd['unread'] > 0);
check('işlemi yapana bildirim gitmez', !in_array('payment', array_column(handle('GET', 'notifications', [], [], $D)['rows'], 'kind'), true));
$h1 = handle('POST', 'dues/remind', [], ['period' => $gun0], $D)['count']; check('hatırlatma aynı gün yinelenmez', $h1 > 0 && handle('POST', 'dues/remind', [], ['period' => $gun0], $D)['count'] === 0);
check('başkasının bildirimi okundu yapılamaz', (function () use ($pD, $D, $bd) { $n = handle('GET', 'notifications', [], [], $pD)['unread']; handle('POST', 'notifications/read', [], ['id' => $bd['rows'][0]['id']], $D); return handle('GET', 'notifications', [], [], $pD)['unread'] === $n; })());
check('hepsi okundu yapılır', handle('POST', 'notifications/read', [], [], $pD)['unread'] === 0 && handle('GET', 'home', [], [], $pD)['unread'] === 0);

// ---- 15) Takvim ve istatistik ----
$ar = ['date_from' => $gunler(-14), 'date_to' => $gunler(14)];
$tv = handle('GET', 'calendar', $ar, [], $pB);
check('veli takvimde yalnız kendi gruplarını görür, yoklama sayısı almaz', $tv['trainings'] && !array_diff(array_map('intval', array_column($tv['trainings'], 'group_id')), $velininGruplari) && !array_key_exists('marked_count', $tv['trainings'][0]));
check('takvim aralığı sınırlı', call('GET', 'calendar', ['date_from' => '2020-01-01', 'date_to' => '2026-01-01'], [], $pB)[0] === 400);
$st = handle('GET', 'stats', ['date_from' => $gunler(-7), 'date_to' => $gunler(-1)], [], $B);
$elle = q("SELECT COUNT(*) t,SUM(CASE WHEN x.status IN ('present','late') THEN 1 ELSE 0 END) g FROM attendance x JOIN trainings t ON t.id=x.training_id WHERE x.club_id=? AND t.training_date BETWEEN ? AND ? AND t.status IN ('completed','approved')", [$clubB, $gunler(-7), $gunler(-1)])->fetch();
check('istatistik elle sayımla aynı', $st['summary']['total'] === (int)$elle['t'] && $st['summary']['rate'] === (int)round(100 * $elle['g'] / $elle['t']) && $st['previous'] !== null && array_sum(array_column($st['groups'], 'total')) === $st['summary']['total']);
check('hoca istatistiği yalnız kendi grupları', !in_array('U14', array_column(handle('GET', 'stats', ['date_from' => $gunler(-14), 'date_to' => $gunler(0)], [], $coachB)['groups'], 'label'), true));
check('veli istatistik göremez', call('GET', 'stats', $ar, [], $pB)[0] === 403);
check('veri yokken istatistik boş döner', handle('GET', 'stats', $ar, [], $D)['summary'] === null);

// ---- 16) Maç karnesi ----
$oz = handle('GET', 'matches/summary', [], [], $B);
check('galibiyet dökümü ve skorerler', $oz['played'] === 2 && $oz['won'] === 1 && $oz['lost'] === 1 && (int)$oz['scorers'][0]['points'] === 16);
check('veli skorer adlarını almaz', handle('GET', 'matches/summary', [], [], $pB)['scorers'] === []);
$oyn = array_values(array_filter(handle('GET', 'matches', ['scope' => 'past'], [], $B)['rows'], fn($m) => (int)$m['our_score'] === 58))[0]; $kd = array_values(array_filter(handle('GET', 'match', ['id' => $oyn['id']], [], $B)['roster'], fn($r) => (int)$r['in_squad'] === 1));
check('sporcu toplamı takım skorunu aşamaz', call('POST', 'matches/points', [], ['id' => $oyn['id'], 'points' => [$kd[0]['id'] => 59]], $B)[0] === 400);
check('kadroda olmayana sayı yazılamaz', call('POST', 'matches/points', [], ['id' => $oyn['id'], 'points' => [$aidA => 1]], $B)[0] === 400);
handle('POST', 'matches/squad', [], ['id' => $oyn['id'], 'athlete_ids' => array_column(array_slice($kd, 0, 4), 'id')], $B);
check('kadro değişince kalanların sayısı korunur', array_sum(array_map('intval', array_column(handle('GET', 'match', ['id' => $oyn['id']], [], $B)['roster'], 'points'))) === 38);
check('sporcu kartında maç ve sayı', (fn($c) => $c['match_count'] === 1 && $c['points'] === 16)(handle('GET', 'athlete-card', ['id' => $kd[0]['id']], [], $B)));

// ---- 17) Logo ve kişisel veri silme ----
$lv = handle('POST', 'club/logo', [], ['image_base64' => $png], $D)['logo_v'];
check('logo kulüp üyelerine görünür', handle('GET', 'me', [], [], $pD)['club']['logo_v'] === $lv && is_file(handle('GET', 'club-logo', [], [], $pD)['__file']) && !array_key_exists('logo_path', handle('GET', 'me', [], [], $pD)['club']));
$logoYap = function (array $renkler, bool $saydam = false): string {
    $im = imagecreatetruecolor(300, 300); imagealphablending($im, false); imagesavealpha($im, true);
    imagefill($im, 0, 0, $saydam ? imagecolorallocatealpha($im, 0, 0, 0, 127) : imagecolorallocate($im, 255, 255, 255));
    $c = array_map(fn($h) => imagecolorallocate($im, ...sscanf($h, '#%02x%02x%02x')), $renkler);
    imagefilledellipse($im, 150, 150, 260, 260, $c[0]); if (isset($c[1])) imagefilledrectangle($im, 90, 100, 210, 200, $c[1]);
    ob_start(); imagepng($im); return base64_encode((string)ob_get_clean());
};
$renk = fn($t) => (fn($c) => [$c['color_primary'], $c['color_secondary']])(handle('GET', 'me', [], [], $t)['club']);
$yakin = fn(string $a, string $b) => max(array_map(fn($x, $y) => abs($x - $y), sscanf($a, '#%02x%02x%02x'), sscanf($b, '#%02x%02x%02x'))) <= 14;
$oncekiRenkB = $renk($B);
handle('POST', 'club/logo', [], ['image_base64' => $logoYap(['#C8102E', '#FFD100'])], $D); $rr = $renk($D);
check('logo yüklenince renkler logodan gelir', $yakin($rr[0], '#C8102E') && $yakin($rr[1], '#FFD100'));
check('logo rengi yalnız o kulübü değiştirir', $renk($B) === $oncekiRenkB);
check('orijinal renge dönülür', call('POST', 'club/theme', [], ['mode' => 'original'], $D)[0] === 200 && $renk($D) === ['#167BB2', '#121F3C']);
handle('POST', 'club/theme', [], ['mode' => 'sport'], $D); check('branş renkleri seçilebilir', $renk($D) === handle('GET', 'me', [], [], $D)['sport']['colors']);
check('her branşın terimi, sahası ve rengi var', !array_filter(SPORTS, fn($s) => !$s['event_label'] || !$s['venue_label'] || !$s['position_label'] || count($s['colors']) !== 2));
handle('POST', 'club/theme', [], ['mode' => 'logo'], $D); check('yeniden logonun rengine dönülür', $renk($D) === $rr);
check('veli ve hoca görünümü değiştiremez', call('POST', 'club/theme', [], ['mode' => 'original'], $pD)[0] === 403);
check('geçersiz görünüm reddedilir', call('POST', 'club/theme', [], ['mode' => 'x'], $D)[0] === 400 && call('POST', 'club/theme', [], ['mode' => 'custom', 'color_primary' => 'red', 'color_secondary' => '#FFFFFF'], $D)[0] === 400);
$ks = handle('GET', 'me', [], [], $D)['club']; unset($ks['color_primary'], $ks['color_secondary']); handle('POST', 'club', [], $ks, $D);
check('kulüp ayarı kaydedilince renk korunur', $renk($D) === $rr);
handle('POST', 'club/logo', [], ['image_base64' => $logoYap(['#FFD100', '#0B1F6B'])], $D); check('sarı lacivert logoda ana renk lacivert', $yakin($renk($D)[0], '#0B1F6B') && $yakin($renk($D)[1], '#FFD100'));
handle('POST', 'club/logo', [], ['image_base64' => $logoYap(['#0E7A3B'], true)], $D); check('saydam zeminli tek renkli logo', $yakin($renk($D)[0], '#0E7A3B') && $renk($D)[1] === '#FFFFFF');
handle('POST', 'club/logo', [], ['image_base64' => $logoYap(['#0A0A0A'])], $D); check('siyah beyaz logoda ana renk siyah', $renk($D)[0] === '#222222');
handle('POST', 'club/logo', [], ['remove' => true], $D); check('logo kaldırılınca orijinal renk', $renk($D) === ['#167BB2', '#121F3C']); check('logosuz logo rengi seçilemez', call('POST', 'club/theme', [], ['mode' => 'logo'], $D)[0] === 400); check('logo kaldırılır', call('GET', 'club-logo', [], [], $D)[0] === 404);
handle('POST', 'athletes/photo', [], ['id' => $s1, 'image_base64' => $png], $D); $ff = handle('GET', 'athlete-photo', ['id' => $s1], [], $D)['__file'];
check('ad yanlışsa silinmez', call('POST', 'athletes/erase', [], ['id' => $s1, 'confirm_name' => 'x'], $D)[0] === 400);
check('sporcu silinince fotoğrafı ve listeden adı gider', call('POST', 'athletes/erase', [], ['id' => $s1, 'confirm_name' => 'Abi'], $D)[0] === 200 && !is_file($ff) && !in_array($s1, $idsA(handle('GET', 'athletes', [], [], $D)['rows'])));
check('kardeşi olan veli hesabı kalır', call('GET', 'me', [], [], $pD)[0] === 200);
check('kasa tutarı silmeden etkilenmez', handle('GET', 'cash', [], [], $D)['summary']['dues'] === 400.05);
handle('POST', 'athletes/erase', [], ['id' => $s2, 'confirm_name' => 'Kardeş'], $D);
check('son çocuk silinince veli hesabı kapanır ve ad kalmaz', call('GET', 'me', [], [], $pD)[0] === 401 && !q("SELECT 1 FROM users WHERE phone='5557000001'")->fetchColumn() && !q("SELECT 1 FROM notifications WHERE title LIKE '%Kardeş%' OR body LIKE '%Kardeş%' OR title LIKE '%Abi%' OR body LIKE '%Abi%'")->fetchColumn());
check('silinen sporcu düzenlenemez', call('POST', 'athletes', [], ['id' => $s1, 'full_name' => 'x', 'birth_date' => '2012-01-01', 'group_id' => $gD], $D)[0] === 404);
check('örnek veri gerçek kulübe yüklenemez', call('POST', 'demo/fill', [], [], $D)[0] === 403);
handle('POST', 'club', [], ['dues_auto' => 1] + $kulupD, $D); $yeni = $spr('Yeni', '2013-01-01', '5557000009')['id']; handle('GET', 'home', [], [], $D);
check('otomatik tahakkuk açıksa bu ay yazılır', count(handle('GET', 'dues/athlete', ['athlete_id' => $yeni], [], $D)['charges']) === 1);

// ---- 18) Velinin idman yanıtı ve çocuk özeti ----
$evB = handle('GET', 'home', [], [], $pB)['children']; $cc = $evB[0];
check('veli ana sayfasında çocuğun özeti var', $cc['next_training'] && $cc['coaches'] && $cc['month']['total'] >= $cc['month']['came'] && count($cc['recent']) === 5 && array_key_exists('debt', $cc) && $cc['next_training']['venue_address'] !== '');
$elle = q("SELECT COUNT(*) t,SUM(CASE WHEN x.status IN ('present','late') THEN 1 ELSE 0 END) g FROM attendance x JOIN trainings t ON t.id=x.training_id WHERE x.athlete_id=? AND t.training_date>=? AND t.status IN ('completed','approved')", [$cc['id'], date('Y-m-01')])->fetch();
check('bu ayın devamı elle sayımla aynı', $cc['month'] === ['total' => (int)$elle['t'], 'came' => (int)$elle['g']]);
$il = handle('GET', 'child-trainings', ['athlete_id' => $cc['id']], [], $pB)['rows']; $t0 = $il[count($il) - 1]; $t1 = $il[count($il) - 2];
$yn = fn(array $b, string $t) => call('POST', 'trainings/reply', [], $b, $t);
check('mazeretsiz katılamayacak yanıtı olmaz', $yn(['athlete_id' => $cc['id'], 'training_id' => $t0['id'], 'reply' => 'no'], $pB)[0] === 400);
check('veli yanıt verir', $yn(['athlete_id' => $cc['id'], 'training_id' => $t0['id'], 'reply' => 'no', 'reason' => 'Hasta'], $pB)[0] === 200);
$ys = handle('GET', 'attendance', ['training_id' => $t0['id']], [], $B)['rows']; $yb = array_values(array_filter($ys, fn($r) => (int)$r['athlete_id'] === (int)$cc['id']))[0];
check('yanıt ve mazeret yoklamada görünür', $yb['reply'] === 'no' && $yb['reason'] === 'Hasta' && $yb['status'] === null);
$gk = q('SELECT group_id FROM athletes WHERE id=?', [$cc['id']])->fetchColumn(); $hocaTok = null; foreach (['5550000002', '5550000003'] as $tel) if (in_array((int)$gk, array_map('intval', array_column(handle('GET', 'groups', [], [], login('kulup-b', $tel))['rows'], 'id')), true)) $hocaTok ??= login('kulup-b', $tel);
check('hocaya katılamayacak bildirimi gider', str_contains((string)(handle('GET', 'notifications', [], [], $hocaTok)['rows'][0]['title'] ?? ''), 'katılamayacak'));
check('idman listesinde yanıt sayısı', (int)array_values(array_filter(handle('GET', 'trainings', ['date_from' => $t0['training_date'], 'date_to' => $t0['training_date']], [], $B)['rows'], fn($r) => (int)$r['id'] === (int)$t0['id']))[0]['reply_no'] === 1);
$yn(['athlete_id' => $cc['id'], 'training_id' => $t0['id'], 'reply' => 'yes'], $pB);
check('yanıt değişince mazeret silinir, satır yinelenmez', q('SELECT reply,reason FROM training_replies WHERE training_id=? AND athlete_id=?', [$t0['id'], $cc['id']])->fetchAll() === [['reply' => 'yes', 'reason' => '']]);
check('tarih aralığına toplu yanıt', $yn(['athlete_id' => $cc['id'], 'date_from' => $t1['training_date'], 'date_to' => $t0['training_date'], 'reply' => 'no', 'reason' => 'Tatil'], $pB)[1]['count'] === 2);
check('geçmiş idmana yanıt verilemez', $yn(['athlete_id' => $cc['id'], 'training_id' => q("SELECT id FROM trainings WHERE group_id=? AND training_date<? LIMIT 1", [$gk, date('Y-m-d')])->fetchColumn(), 'reply' => 'yes'], $pB)[0] === 409);
$baskaCocuk = (int)q('SELECT id FROM athletes WHERE club_id=? AND parent_user_id<>(SELECT parent_user_id FROM athletes WHERE id=?) AND group_id=? LIMIT 1', [$clubB, $cc['id'], $gk])->fetchColumn();
check('veli başkasının çocuğu adına yanıt veremez', $baskaCocuk > 0 && $yn(['athlete_id' => $baskaCocuk, 'training_id' => $t0['id'], 'reply' => 'yes'], $pB)[0] === 404 && call('GET', 'child-trainings', ['athlete_id' => $baskaCocuk], [], $pB)[0] === 404);
$digerGrup = (int)q("SELECT id FROM trainings WHERE club_id=? AND group_id<>? AND status='scheduled' AND training_date>? LIMIT 1", [$clubB, $gk, date('Y-m-d')])->fetchColumn();
check('başka grubun idmanına yanıt yok', $yn(['athlete_id' => $cc['id'], 'training_id' => $digerGrup, 'reply' => 'yes'], $pB)[0] === 404);
check('başka kulübün idmanına ve sporcusuna yanıt yok', $yn(['athlete_id' => $cc['id'], 'training_id' => $tidA, 'reply' => 'yes'], $pB)[0] === 404 && $yn(['athlete_id' => $aidA, 'training_id' => $tidA, 'reply' => 'yes'], $pB)[0] === 404 && call('GET', 'child-trainings', ['athlete_id' => $aidA], [], $B)[0] === 404);
check('yönetici ve hoca veli yerine yanıtlayamaz', $yn(['athlete_id' => $cc['id'], 'training_id' => $t0['id'], 'reply' => 'yes'], $B)[0] === 403 && $yn(['athlete_id' => $cc['id'], 'training_id' => $t0['id'], 'reply' => 'yes'], $hocaTok)[0] === 403);
$tm = array_values(array_filter(handle('GET', 'trainings', ['date_from' => $t0['training_date'], 'date_to' => $t0['training_date']], [], $B)['rows'], fn($r) => (int)$r['id'] === (int)$t0['id']))[0];
handle('POST', 'trainings', [], ['id' => $t0['id'], 'revision' => $tm['revision'], 'group_id' => $gk, 'training_date' => $t0['training_date'], 'start_time' => '21:15', 'duration_minutes' => 60], $B);
check('idman saati değişince yanıt düşer ve veliye haber gider', !q('SELECT 1 FROM training_replies WHERE training_id=?', [$t0['id']])->fetchColumn() && str_contains(handle('GET', 'notifications', [], [], $pB)['rows'][0]['title'], 'zamanı değişti'));

// ---- 19) Geç kalma dakikası ve ayrıntılı istatistik ----
$gy = array_values(array_filter(handle('GET', 'trainings', ['date_from' => $gunler(-1), 'date_to' => $gunler(7)], [], $B)['rows'], fn($r) => $r['status'] === 'scheduled'))[0]; $kd = handle('GET', 'attendance', ['training_id' => $gy['id']], [], $B)['rows'];
$yz = fn(array $it) => call('POST', 'attendance', [], ['training_id' => $gy['id'], 'revision' => q('SELECT revision FROM trainings WHERE id=?', [$gy['id']])->fetchColumn(), 'items' => [$it]], $B);
check('geç kalma dakikası sınırlı', $yz(['athlete_id' => $kd[0]['athlete_id'], 'status' => 'late', 'late_minutes' => 500])[0] === 400);
$yz(['athlete_id' => $kd[0]['athlete_id'], 'status' => 'late', 'late_minutes' => 12]); $yz(['athlete_id' => $kd[1]['athlete_id'], 'status' => 'present', 'late_minutes' => 12]);
$lm = q('SELECT athlete_id,late_minutes FROM attendance WHERE training_id=?', [$gy['id']])->fetchAll(PDO::FETCH_KEY_PAIR);
check('dakika yalnız geç kalana yazılır', (int)$lm[$kd[0]['athlete_id']] === 12 && $lm[$kd[1]['athlete_id']] === null);
$ist = handle('GET', 'stats', ['date_from' => $gunler(-59), 'date_to' => $gunler(0), 'group_id' => $gk], [], $B);
check('istatistikte çizelge, dikkat ve düşüş listesi', $ist['grid'] && count($ist['grid']['rows'][0]['cells']) === count($ist['grid']['sessions']) && $ist['attention'] && $ist['declining'] && $ist['declining'][0]['before'] - $ist['declining'][0]['now'] >= 25 && !array_intersect($ist['attention'], array_column($ist['declining'], 'id')) && $ist['late_avg'] > 0);
check('birden çok grupta çizelge verilmez', handle('GET', 'stats', ['date_from' => $gunler(-30), 'date_to' => $gunler(0)], [], $B)['grid'] === null);
check('sezon kıyası geçen yılla yapılır', handle('GET', 'stats', ['date_from' => $gunler(-30), 'date_to' => $gunler(0), 'compare' => 'year'], [], $B)['previous'] === null);
$krt = handle('GET', 'athlete-card', ['id' => $cc['id']], [], $pB); check('veli çocuğunun aylık katılımını görür', $krt['months'] && end($krt['months'])['period'] <= date('Y-m') && count($krt['recent']) === 10);

// ---- 20) Toplu tahsilat, pasife düşmesin, IBAN ----
$borcB = null; foreach (handle('GET', 'athletes', [], [], $B)['rows'] as $s) { $x = handle('GET', 'dues/athlete', ['athlete_id' => $s['id']], [], $B); $ac = array_values(array_filter($x['charges'], fn($c) => $c['remaining'] > 0)); if ($ac) { $borcB[] = [$s, $ac, $x]; } }
usort($borcB, fn($a, $b) => count($b[1]) <=> count($a[1])); [$bs, $ba] = $borcB[0]; $kasa0 = handle('GET', 'cash', [], [], $B)['balance']['total'];
check('farklı sporcuların ayları birlikte tahsil edilmez ve hiçbiri yazılmaz', call('POST', 'dues/pay-many', [], ['charge_ids' => [$ba[0]['id'], $borcB[1][1][0]['id']], 'method' => 'cash'], $B)[0] === 400 && handle('GET', 'cash', [], [], $B)['balance']['total'] === $kasa0);
$tp = handle('POST', 'dues/pay-many', [], ['charge_ids' => array_column($ba, 'id'), 'method' => 'cash'], $B);
check('birkaç ay birlikte tahsil edilir', count($ba) > 1 && $tp['count'] === count($ba) && $tp['amount'] === round(array_sum(array_column($ba, 'remaining')), 2) && handle('GET', 'dues/athlete', ['athlete_id' => $bs['id']], [], $B)['debt'] === 0.0 && handle('GET', 'cash', [], [], $B)['balance']['total'] === round($kasa0 + $tp['amount'], 2));
check('ödenmiş ay yeniden tahsil edilmez', call('POST', 'dues/pay-many', [], ['charge_ids' => array_column($ba, 'id'), 'method' => 'cash'], $B)[0] === 409);
$rs = $borcB[1][0]; q("UPDATE dues_charges SET due_date='2020-01-01' WHERE id=?", [$borcB[1][1][0]['id']]);
check('sınırı aşan listede', in_array((int)$rs['id'], array_map('intval', array_column(handle('GET', 'dues', [], [], $B)['over_limit'], 'id')), true));
handle('POST', 'dues/no-passive', [], ['athlete_id' => $rs['id'], 'value' => 1], $B); $dl = handle('GET', 'dues', [], [], $B);
check('pasife düşmesin işareti korur', !in_array((int)$rs['id'], array_map('intval', array_column($dl['over_limit'], 'id')), true) && in_array((int)$rs['id'], array_map('intval', array_column($dl['protected'], 'id')), true) && call('POST', 'dues/passivate', [], ['athlete_ids' => [$rs['id']]], $B)[0] === 400);
check('hoca ve veli toplu tahsilat ve işaret yapamaz', call('POST', 'dues/pay-many', [], ['charge_ids' => [1]], $pB)[0] === 403 && call('POST', 'dues/no-passive', [], ['athlete_id' => $rs['id']], $coachB)[0] === 403);
$chA = (int)q('SELECT id FROM dues_charges WHERE club_id=? LIMIT 1', [$clubA])->fetchColumn();
check('başka kulübün aidatı ve sporcusu kapalı', call('POST', 'dues/pay-many', [], ['charge_ids' => [$chA], 'method' => 'cash'], $B)[0] === 404 && call('POST', 'dues/no-passive', [], ['athlete_id' => $aidA, 'value' => 1], $B)[0] === 404);
$kb = handle('GET', 'me', [], [], $B)['club'];
check('hatalı IBAN kabul edilmez', call('POST', 'club', [], ['iban' => 'TR33 0006 1005 1978 6457 8413 27'] + $kb, $B)[0] === 400);
$kb2 = handle('POST', 'club', [], ['iban' => 'tr33 0006 1005 1978 6457 8413 26'] + $kb, $B)['club']; unset($kb['iban'], $kb['iban_name']);
check('doğru IBAN yazılır, eski uygulama silmez', $kb2['iban'] === 'TR330006100519786457841326' && handle('POST', 'club', [], $kb, $B)['club']['iban'] === 'TR330006100519786457841326');
check('IBAN başka kulübe karışmaz', handle('GET', 'me', [], [], $A)['club']['iban'] !== 'TR330006100519786457841326');
check('saha adresi https dışında bağlantı kabul etmez, eski uygulama adresi silmez', (function () use ($B) { $v = handle('GET', 'venues', [], [], $B)['rows'][0]; return call('POST', 'venues', [], ['id' => $v['id'], 'name' => $v['name'], 'address' => 'javascript:alert(1)'], $B)[0] === 400 && call('POST', 'venues', [], ['id' => $v['id'], 'name' => $v['name']], $B)[0] === 200 && handle('GET', 'venues', [], [], $B)['rows'][0]['address'] === $v['address']; })());
$cn = (string)$cc['full_name']; handle('POST', 'athletes/erase', [], ['id' => $cc['id'], 'confirm_name' => $cn], $B);
check('silinen sporcunun yanıtı ve hocadaki bildirimi de gider', !q('SELECT 1 FROM training_replies WHERE athlete_id=?', [$cc['id']])->fetchColumn() && !q("SELECT 1 FROM notifications WHERE club_id=? AND kind='reply' AND title LIKE ?", [$clubB, "%$cn%"])->fetchColumn());

// ---- 20) Branş seçimi ve lisans ----
$me = fn(string $t) => handle('GET', 'me', [], [], $t); $ac = fn(int $kulup, array $s, bool $aktif = true, ?string $son = null) => license_apply($kulup, $s, $aktif, $son);
$sinirsiz = ['parent' => null, 'athlete' => null, 'coach' => null]; $B2 = login('kulup-b', '5550000001');
check('kulüp yalnız lisansındaki branşı görür', array_column(handle('GET', 'sports', [], [], $B)['rows'], 'key') === ['basketball'] && array_column($me($B)['sports'], 'key') === ['basketball'] && call('GET', 'sports', [], [], $pB)[0] === 403);
check('tek branşlı kulübe branş sorulmaz', (int)$me($B)['club']['sport_confirmed'] === 1);
check('lisansta olmayan branş seçilemez', call('POST', 'club/sport', [], ['sport' => 'football'], $B)[0] === 403 && $me($B)['sport']['key'] === 'basketball');
check('lisansta olmayan branşa grup açılamaz', call('POST', 'groups', [], ['name' => 'Kaçak', 'sport' => 'football'], $B)[0] === 403);
$ac($clubB, ['basketball' => $sinirsiz, 'football' => $sinirsiz]);
check('ikinci branş lisansa eklenince görünür', array_column(handle('GET', 'sports', [], [], $B)['rows'], 'key') === ['football', 'basketball'] && (int)$me($B)['club']['sport_confirmed'] === 0);
check('A kulübünün lisansı değişmez', array_column(handle('GET', 'sports', [], [], $A)['rows'], 'key') === ['basketball']);
check('veli branş değiştiremez, hoca grubu olmayan branşa geçemez', call('POST', 'club/sport', [], ['sport' => 'football'], $pB)[0] === 403 && call('POST', 'club/sport', [], ['sport' => 'football'], $coachB)[0] === 403);
check('geçersiz branş reddedilir', call('POST', 'club/sport', [], ['sport' => 'x'], $B)[0] === 400);
handle('POST', 'club/theme', [], ['mode' => 'original'], $B); $basket = array_column(handle('GET', 'athletes', [], [], $B)['rows'], 'position', 'id');
$r = handle('POST', 'club/sport', [], ['sport' => 'football'], $B);
check('branş değişir, seçim yapılmış sayılır ve rengi gelir', $r['sport']['key'] === 'football' && (int)$r['club']['sport_confirmed'] === 1 && $renk($B) === SPORTS['football']['colors']);
check('yeni branş boş başlar, eski branşın kaydı karışmaz', !handle('GET', 'groups', [], [], $B)['rows'] && !handle('GET', 'athletes', [], [], $B)['rows'] && !handle('GET', 'matches', ['scope' => 'past'], [], $B)['rows'] && !handle('GET', 'dues', [], [], $B)['rows'] && handle('GET', 'home', [], [], $B)['stats']['athletes'] === 0);
check('diğer oturumun baktığı branş değişmez', handle('GET', 'athletes', [], [], $B2)['rows'] || $me($B2)['sport']['key'] === 'football');
$fg = handle('POST', 'groups', [], ['name' => 'U12 Futbol'], $B)['id'];
check('yeni grup bakılan branşa açılır', handle('GET', 'groups', [], [], $B)['rows'][0]['sport'] === 'football' && count(handle('GET', 'groups', ['all' => 1], [], $B)['rows']) > 1);
check('mevki sporcunun branşına göre denetlenir', call('POST', 'athletes', [], ['full_name' => 'Fut Bolcu', 'birth_date' => '2015-01-01', 'group_id' => $fg, 'position' => 'Pivot'], $B)[0] === 400);
$fs = handle('POST', 'athletes', [], ['full_name' => 'Fut Bolcu', 'birth_date' => '2015-01-01', 'group_id' => $fg, 'position' => 'Kaleci', 'guardian_name' => 'Fut Veli', 'guardian_phone' => '5557770001'], $B);
check('yeni veliye giriş kodu verilir', (bool)preg_match('/^[2-9A-Z]{4}-[2-9A-Z]{4}$/', (string)$fs['parent_login_code']));
$fm = handle('POST', 'matches', [], ['group_id' => $fg, 'opponent' => 'Rakip FK', 'match_date' => date('Y-m-d', strtotime('+3 days')), 'start_time' => '12:00'], $B)['id'];
handle('POST', 'club/sport', [], ['sport' => 'basketball'], $B);
check('branşa dönülünce kayıtlar aynen durur', array_column(handle('GET', 'athletes', [], [], $B)['rows'], 'position', 'id') === $basket && $renk($B) === SPORTS['basketball']['colors']);
check('bildirimden diğer yetkili branşın maçı açılır', handle('GET', 'match', ['id' => $fm], [], $B)['match']['sport'] === 'football' && !in_array($fm, $idsA(handle('GET', 'matches', [], [], $B)['rows']), true));
handle('POST', 'club/theme', [], ['mode' => 'custom', 'color_primary' => '#123456', 'color_secondary' => '#FFFFFF'], $B); handle('POST', 'club/sport', [], ['sport' => 'football'], $B);
check('elle seçilen renk branş değişince korunur', $renk($B) === ['#123456', '#FFFFFF']); handle('POST', 'club/sport', [], ['sport' => 'basketball'], $B);
// Kod ile giriş
$kod = $fs['parent_login_code']; $kim = handle('POST', 'login-code', [], ['code' => strtolower($kod)], null);
check('kod kime ait olduğunu söyler, oturum vermez', $kim['full_name'] === 'Fut Veli' && $kim['club_code'] === 'kulup-b' && !isset($kim['auth']));
check('kısa şifre kodu harcamaz', call('POST', 'login-code', [], ['code' => $kod, 'password' => 'kisa'])[0] === 400);
$pF = handle('POST', 'login-code', [], ['code' => $kod, 'password' => 'yenisifre1'], null)['auth']['access_token'];
check('kodla giren veli kendi çocuğunu görür', array_column(handle('GET', 'athletes', [], [], $pF)['rows'], 'full_name') === ['Fut Bolcu'] && $me($pF)['sport']['key'] === 'football' && login('kulup-b', '5557770001', 'yenisifre1') !== '');
check('kod ikinci kez kullanılamaz', call('POST', 'login-code', [], ['code' => $kod, 'password' => 'baskasifre'])[0] === 401);
$pFid = $me($pF)['user']['id']; $k1 = handle('POST', 'users/password', [], ['id' => $pFid], $B)['login_code']; $k2 = handle('POST', 'users/password', [], ['id' => array_values(array_filter(handle('GET', 'users', ['role' => 'parent'], [], $B)['rows'], fn($x) => !in_array((int)$x['id'], [$me($pB)['user']['id'], $pFid], true)))[0]['id']], $B)['login_code'];
check('şifre sıfırlama da kod verir ve eski oturumu kapatır', $k1 !== $k2 && call('GET', 'me', [], [], $pF)[0] === 401); $pF = handle('POST', 'login-code', [], ['code' => $k1, 'password' => 'yenisifre1'], null)['auth']['access_token'];
q('UPDATE login_codes SET expires_at=?', ['2020-01-01 00:00:00']); check('süresi geçen kod çalışmaz', call('POST', 'login-code', [], ['code' => $k2])[0] === 401);
for ($i = 0; $i < 10; $i++) $son = call('POST', 'login-code', [], ['code' => 'AAAA-AAA' . ($i % 8 + 2)])[0]; check('kod denemesi sınırlıdır', $son === 429); q("DELETE FROM login_attempts WHERE login_key LIKE 'kod:%'");
check('kod düz metin saklanmaz', !q('SELECT 1 FROM login_codes WHERE code_hash=?', [code_norm($k2)])->fetchColumn());
// Sporcunun kendi hesabı
check('sporcu hesabı telefon ister ve yalnız yönetici açar', call('POST', 'athletes/account', [], ['id' => $fs['id']], $B)[0] === 400 && call('POST', 'athletes/account', [], ['id' => $fs['id'], 'phone' => '5557770002'], $coachB)[0] === 403 && call('POST', 'athletes/account', [], ['id' => $fs['id'], 'phone' => '5557770002'], $A)[0] === 404);
$sk = handle('POST', 'athletes/account', [], ['id' => $fs['id'], 'phone' => '5557770002'], $B); $sp = handle('POST', 'login-code', [], ['code' => $sk['login_code'], 'password' => 'sporcu123'], null)['auth']['access_token'];
$ev = handle('GET', 'home', [], [], $sp);
check('sporcu yalnız kendini görür', count($ev['children']) === 1 && (int)$ev['children'][0]['id'] === (int)$fs['id'] && count(handle('GET', 'athletes', [], [], $sp)['rows']) === 1 && in_array($fm, $idsA(handle('GET', 'matches', [], [], $sp)['rows']), true));
$bs0 = (int)array_key_first($basket);
check('sporcu borç, kasa ve başka sporcu göremez', (float)$ev['children'][0]['debt'] === 0.0 && !isset(handle('GET', 'athlete-card', ['id' => $fs['id']], [], $sp)['debt']) && call('GET', 'dues/athlete', ['athlete_id' => $fs['id']], [], $sp)[0] === 403 && call('GET', 'cash', [], [], $sp)[0] === 403 && call('GET', 'athlete-card', ['id' => $bs0], [], $sp)[0] === 404 && call('GET', 'users', [], [], $sp)[0] === 403);
check('sporcuya bağlı hesabın rolü değişmez', call('POST', 'users', [], ['id' => $sk['user_id'], 'full_name' => 'x', 'phone' => '5557770002', 'role' => 'admin'], $B)[0] === 400);
// Rol başına giriş hakkı
check('kullanım branş ve role göre sayılır', array_intersect_key(license_usage($clubB)['football'], $sinirsiz) === ['parent' => 1, 'athlete' => 1, 'coach' => 0]);
$ac($clubB, ['basketball' => $sinirsiz, 'football' => ['parent' => 1, 'athlete' => 1, 'coach' => 0]]);
$yeni = handle('POST', 'athletes', [], ['full_name' => 'Fazla Çocuk', 'birth_date' => '2015-01-01', 'group_id' => $fg, 'guardian_name' => 'Fazla Veli', 'guardian_phone' => '5557770003'], $B);
check('veli hakkı doluysa sporcu kaydedilir, veli hesabı açılmaz', $yeni['id'] > 0 && $yeni['parent_quota_full'] === 1 && $yeni['parent_user_id'] === null && license_usage($clubB)['football']['parent'] === 1);
check('kardeş aynı veliyle hak harcamaz', handle('POST', 'athletes', [], ['full_name' => 'Fut Kardeş', 'birth_date' => '2016-01-01', 'group_id' => $fg, 'guardian_phone' => '5557770001'], $B)['parent_quota_full'] === 0);
check('sporcu hakkı doluysa hesap açılmaz ve kayıt kalmaz', call('POST', 'athletes/account', [], ['id' => $yeni['id'], 'phone' => '5557770004'], $B)[0] === 409 && !q("SELECT 1 FROM users WHERE phone='5557770004'")->fetchColumn());
check('hoca hakkı doluysa o branşa hoca bağlanmaz', call('POST', 'users', [], ['full_name' => 'H', 'phone' => '5557770005', 'role' => 'coach', 'group_ids' => [$fg]], $B)[0] === 409 && !q("SELECT 1 FROM users WHERE phone='5557770005'")->fetchColumn());
check('diğer branşın hakkı etkilenmez', call('POST', 'users', [], ['full_name' => 'H', 'phone' => '5557770005', 'role' => 'coach', 'group_ids' => [(int)handle('GET', 'groups', [], [], $B)['rows'][0]['id']]], $B)[0] === 200);
check('grubun branşı değiştirilerek sınır aşılamaz', call('POST', 'groups', [], ['id' => (int)handle('GET', 'groups', [], [], $B)['rows'][0]['id'], 'name' => 'Taşınan', 'sport' => 'football'], $B)[0] === 409);
$ac($clubB, ['basketball' => $sinirsiz, 'football' => ['parent' => 0, 'athlete' => 0, 'coach' => 0]]);
check('sınır düşünce var olan hesap çalışır ve düzenlenir', call('GET', 'home', [], [], $pF)[0] === 200 && call('POST', 'athletes', [], ['id' => $fs['id'], 'full_name' => 'Fut Bolcu', 'birth_date' => '2015-01-01', 'group_id' => $fg, 'guardian_phone' => '5557770001'], $B)[0] === 200);
check('yönetici kullanımı ve sınırı görür', (fn($x) => $x['usage']['parent'] === 1 && $x['limits']['parent'] === 0)(handle('GET', 'sports', [], [], $B)['rows'][0]));
// Yetkisi kalkan branş
$fid = (int)$fs['id']; $fAidat = (int)handle('POST', 'club/sport', [], ['sport' => 'football'], $B)['groups'][0]['id']; handle('POST', 'dues/generate', [], ['period' => date('Y-m')], $B); $chF = (int)q('SELECT id FROM dues_charges WHERE club_id=? AND athlete_id=?', [$clubB, $fid])->fetchColumn();
$ac($clubB, ['basketball' => $sinirsiz]);
$kapali = [call('GET', 'match', ['id' => $fm], [], $B), call('GET', 'athlete-card', ['id' => $fid], [], $B), call('GET', 'athlete-photo', ['id' => $fid], [], $B), call('GET', 'dues/athlete', ['athlete_id' => $fid], [], $B), call('GET', 'athlete-attendance', ['athlete_id' => $fid], [], $B),
    call('POST', 'groups', [], ['id' => $fg, 'name' => 'x'], $B), call('POST', 'schedules', [], ['group_id' => $fg, 'weekday' => 1, 'start_time' => '10:00'], $B), call('POST', 'trainings', [], ['group_id' => $fg, 'training_date' => date('Y-m-d'), 'start_time' => '10:00'], $B), call('POST', 'matches', [], ['group_id' => $fg, 'opponent' => 'x', 'match_date' => date('Y-m-d'), 'start_time' => '10:00'], $B),
    call('POST', 'matches/cancel', [], ['id' => $fm], $B), call('POST', 'news', [], ['title' => 'x', 'group_id' => $fg], $B), call('POST', 'dues/pay', [], ['charge_id' => $chF, 'amount' => 1], $B), call('POST', 'dues/custom', [], ['athlete_id' => $fid, 'amount' => 1], $B), call('POST', 'exemptions', [], ['athlete_id' => $fid], $B), call('POST', 'athletes/account', [], ['id' => $fid], $B),
    call('POST', 'athletes', [], ['full_name' => 'x', 'birth_date' => '2015-01-01', 'group_id' => $fg], $B), call('GET', 'athlete-card', ['id' => $fid], [], $pF), call('GET', 'dues/athlete', ['athlete_id' => $fid], [], $pF), call('GET', 'child-trainings', ['athlete_id' => $fid], [], $sp)];
check('yetkisi kalkan branşa yönetici, veli ve sporcu ulaşamaz: ' . implode(',', array_column($kapali, 0)), $chF > 0 && !array_filter($kapali, fn($r) => !in_array($r[0], [403, 404], true)));
check('yetkisi kalkan branş listelerde yok, bakılan branş kendiliğinden değişir', $me($B)['sport']['key'] === 'basketball' && !in_array($fid, $idsA(handle('GET', 'athletes', [], [], $B)['rows']), true) && !handle('GET', 'athletes', [], [], $pF)['rows'] && !handle('GET', 'home', [], [], $sp)['children'] && !in_array('U12 Futbol', array_column(handle('GET', 'groups', ['all' => 1], [], $B)['rows'], 'name'), true));
$ac($clubB, ['basketball' => $sinirsiz, 'football' => $sinirsiz]);
$uy = fn(int $sinir) => (function () use ($ac, $clubB, $sinirsiz, $sinir, $B) { $ac($clubB, ['basketball' => $sinirsiz, 'football' => ['parent' => $sinir, 'athlete' => 0, 'coach' => null]]); return array_map(fn($x) => [$x['role'], $x['full']], handle('GET', 'home', [], [], $B)['license_warnings']); })();
check('dolan hak yöneticiye bildirilir, boş, sınırsız ve sıfır hak bildirilmez', $uy(1) === [['parent', 1]] && $uy(2) === []); check('hoca ve veli lisans uyarısı görmez', !isset(handle('GET', 'home', [], [], $coachB)['license_warnings']) && !isset(handle('GET', 'home', [], [], $pF)['license_warnings']));
$ac($clubB, ['basketball' => $sinirsiz, 'football' => $sinirsiz]);
q('UPDATE clubs SET color_primary=?,color_secondary=? WHERE id=?', [...SPORTS['basketball']['colors'], $clubB]); check('veli çocuğunun branşının rengini görür', $renk($pF) === SPORTS['football']['colors']);
check('yetki geri gelince kayıtlar aynen durur', count(handle('GET', 'athletes', [], [], $pF)['rows']) === 2 && call('GET', 'athlete-card', ['id' => $fid], [], $B)[0] === 200);
// Süre ve kapatma
$ac($clubB, ['basketball' => $sinirsiz], true, date('Y-m-d H:i:s', time() - 60)); check('süresi dolan kulüp kapanır', call('GET', 'me', [], [], $B)[0] === 402 && call('GET', 'home', [], [], $coachB)[0] === 402 && call('GET', 'me', [], [], $A)[0] === 200);
$ac($clubB, ['basketball' => $sinirsiz], false); check('lisansı kapatılan kulüp kapanır', call('GET', 'me', [], [], $B)[0] === 402);
$ac($clubB, []); check('branş yetkisi olmayan kulüp kapalıdır', call('GET', 'me', [], [], $B)[0] === 402);
$ac($clubB, ['basketball' => $sinirsiz], true, date('Y-m-d H:i:s', time() + 86400)); check('süresi süren kulüp açıktır', call('GET', 'me', [], [], $B)[0] === 200);
// Lisans paneli bağlantısı
$gelen = []; $yanit = null; App::$config['license_key'] = str_repeat('k', 32); App::$config['license_http'] = function ($url, $key, $body) use (&$gelen, &$yanit) { $gelen[] = [$url, $key, $body]; return $yanit; };
$sorma = function () use ($clubB) { q('UPDATE clubs SET license_next_sync=NULL,license_asked_at=NULL WHERE id=?', [$clubB]); }; $lim = fn($p, $a, $c) => ['parent' => $p, 'athlete' => $a, 'coach' => $c];
$sorma(); $yanit = ['ok' => true, 'known' => true, 'active' => true, 'until' => (time() + 86400) * 1000, 'sports' => [['key' => 'basketball', 'limits' => $lim(100, 50, 20)], ['key' => 'tennis', 'limits' => $lim(null, 0, 5)], ['key' => 'bilinmeyen', 'limits' => $lim(1, 1, 1)]]];
$m1 = $me($B); check('panelin verdiği branşlar ve sınırlar uygulanır', array_column($m1['sports'], 'key') === ['basketball', 'tennis'] && license_sports($clubB) === ['basketball' => $lim(100, 50, 20), 'tennis' => $lim(null, 0, 5)]);
$gB1 = json_encode($gelen[0][2], JSON_UNESCAPED_UNICODE); check('panele yalnız kulüp kodu ve sayılar gider', $gelen[0][1] === str_repeat('k', 32) && $gelen[0][2]['club']['code'] === 'kulup-b' && array_keys($gelen[0][2]) === ['club', 'catalog', 'usage'] && !str_contains($gB1, '555') && !str_contains($gB1, 'Fut Veli'));
$n = count($gelen); $me($B); $me($B); check('panele her istekte sorulmaz', count($gelen) === $n);
$lisansli = license_sports($clubB);
foreach ([null, ['ok' => false], ['ok' => true, 'known' => false], ['ok' => true, 'known' => true, 'active' => true, 'until' => null], ['ok' => true, 'known' => true, 'active' => true, 'until' => null, 'sports' => [['key' => 'football']]], ['ok' => true, 'known' => true, 'active' => true, 'until' => null, 'sports' => [['key' => 'football', 'limits' => ['parent' => 5]]]]] as $i => $bozuk) { $sorma(); $yanit = $bozuk; $me($B); check("panel yanıtı yok ya da eksikse eldeki lisans kalır ($i)", license_sports($clubB) === $lisansli); }
$ac($clubB, ['basketball' => $sinirsiz], false); q('UPDATE clubs SET license_next_sync=?,license_asked_at=? WHERE id=?', [date('Y-m-d H:i:s', time() + 800), date('Y-m-d H:i:s', time() - 70), $clubB]); $yanit = ['ok' => true, 'known' => true, 'active' => true, 'until' => null, 'sports' => [['key' => 'basketball', 'limits' => $sinirsiz]]];
check('panelden açılan kulüp beklemeden açılır', call('GET', 'me', [], [], $B)[0] === 200); $n = count($gelen); handle('GET', 'sports', [], [], $B); check('elle yenileme de dakikada birden sık sormaz', count($gelen) === $n); unset(App::$config['license_key'], App::$config['license_http']);
// Örnek kulüpte branş başına uydurma kayıt
q("UPDATE clubs SET code='ornek' WHERE id=?", [$clubB]); $ac($clubB, array_fill_keys(array_keys(SPORTS), $sinirsiz)); $dolu = [];
foreach (array_diff(array_keys(SPORTS), ['football']) as $k) { $c = call('POST', 'club/sport', [], ['sport' => $k], $B); $h = $c[0] === 200 ? call('GET', 'home', [], [], $B) : $c; $dolu[$k] = $h[0] === 200 && $h[1]['stats']['athletes'] > 0 && $h[1]['next_match'] !== null && $h[1]['last_match'] !== null && ($h[1]['last_match']['opponent'] === '') === !SPORTS[$k]['team']; }
check('örnek kulüpte her branş kendi kaydıyla açılır: ' . implode(',', array_keys(array_filter($dolu, fn($x) => !$x))), !in_array(false, $dolu, true));
$say = (int)q('SELECT COUNT(*) FROM athletes WHERE club_id=?', [$clubB])->fetchColumn(); handle('POST', 'club/sport', [], ['sport' => 'tennis'], $B); check('ikinci geçişte yeniden kayıt eklenmez', $say === (int)q('SELECT COUNT(*) FROM athletes WHERE club_id=?', [$clubB])->fetchColumn());
check('iki branşta çocuğu olan veli hepsini birlikte görür', count(array_unique(array_column(handle('GET', 'home', [], [], handle('POST', 'preview', [], ['user_id' => (int)q("SELECT id FROM users WHERE club_id=? AND phone='5550000100'", [$clubB])->fetchColumn()], $B)['auth']['access_token'])['children'], 'sport'))) > 1);
// Kurulumdan kalma, boş bölümü olan örnek kulüp basketbol dışındaki branşta doldurulur
seed_demo('kulup-t'); $T = login('kulup-t', '5550000001'); $ct = (int)$me($T)['club']['id']; foreach (['match_squad', 'club_matches'] as $tb) q("DELETE FROM $tb WHERE club_id=?", [$ct]);
q("UPDATE club_groups SET sport='taekwondo' WHERE club_id=?", [$ct]); q("UPDATE clubs SET sport='taekwondo' WHERE id=?", [$ct]); $ac($ct, ['taekwondo' => $sinirsiz]); q("UPDATE clubs SET code='x-b' WHERE id=?", [$clubB]); q("UPDATE clubs SET code='ornek' WHERE id=?", [$ct]);
check('örnek veri bireysel branşta da yüklenir', call('POST', 'demo/fill', [], [], $T)[0] === 200 && $me($T)['sport']['key'] === 'taekwondo' && array_keys(license_sports($ct)) === ['taekwondo'] && (function () use ($T) { $x = array_values(array_filter(handle('GET', 'matches', ['scope' => 'past'], [], $T)['rows'], fn($m) => $m['title'] === 'Kış Kupası')); return $x && $x[0]['our_score'] === null && $x[0]['result_note'] === '2 altın, 1 gümüş' && $x[0]['opponent'] === ''; })());
handle('POST', 'club/sport', [], ['sport' => 'basketball'], $B);

// ---- 21) Yöneticinin veli ve hoca ekranını görmesi ----
$kisiler = handle('GET', 'preview', [], [], $B)['rows']; $veliler = array_values(array_filter($kisiler, fn($k) => $k['role'] === 'parent')); $hocalar = array_values(array_filter($kisiler, fn($k) => $k['role'] === 'coach'));
check('önizleme listesinde çocuğu olan veliler ve hocalar var', $veliler && $hocalar && $veliler[0]['detail'] !== '' && !array_filter($kisiler, fn($k) => $k['role'] === 'admin'));
check('önizleme yalnız yöneticiye açık', call('GET', 'preview', [], [], $pB)[0] === 403 && call('POST', 'preview', [], ['user_id' => $veliler[0]['id']], $coachB)[0] === 403);
check('başka kulübün velisi önizlenemez', call('POST', 'preview', [], ['user_id' => $veliler[0]['id']], $A)[0] === 404 && !array_intersect($idsA($kisiler), $idsA(handle('GET', 'preview', [], [], $A)['rows'])));
check('yönetici hesabı önizlenemez', call('POST', 'preview', [], ['user_id' => $me($B)['user']['id']], $B)[0] === 400);
$oz = handle('POST', 'preview', [], ['user_id' => $veliler[0]['id']], $B)['auth']['access_token']; $ben = $me($oz)['user'];
check('önizleme o velinin ekranını açar', $ben['role'] === 'parent' && $ben['id'] === (int)$veliler[0]['id'] && $ben['preview'] === true && handle('GET', 'home', [], [], $oz)['children'] && $me($B)['user']['preview'] === false);
check('önizlemede yönetici verisi kapalı', call('GET', 'cash', [], [], $oz)[0] === 403 && call('GET', 'dues', [], [], $oz)[0] === 403);
$kapali = true; foreach (['trainings/reply', 'users/password', 'notifications/read', 'club', 'preview', 'attendance'] as $yol) $kapali = $kapali && call('POST', $yol, [], [], $oz)[0] === 403; check('önizlemede hiçbir şey değiştirilemez', $kapali);
$oz2 = handle('POST', 'preview', [], ['user_id' => $hocalar[0]['id']], $B)['auth']['access_token'];
check('yeni önizleme eskisini kapatır', call('GET', 'me', [], [], $oz)[0] === 401 && $me($oz2)['user']['role'] === 'coach');
check('önizlemeden çıkış yöneticinin oturumunu kapatmaz', call('POST', 'logout', [], [], $oz2)[0] === 200 && call('GET', 'me', [], [], $oz2)[0] === 401 && call('GET', 'me', [], [], $B)[0] === 200);
$oz = handle('POST', 'preview', [], ['user_id' => $veliler[0]['id']], $B)['auth']['access_token']; q('UPDATE users SET is_active=0 WHERE id=?', [$me($B)['user']['id']]);
check('kapatılan yöneticinin önizlemesi de kapanır', call('GET', 'me', [], [], $oz)[0] === 401);

// ---- Pasife düşme ayarı, yeniden aktif etme, yönetim paneli, takımlar ----
$kE = create_club('kulup-e', 'Pasif Kulübü', 'E Yönetici', '5551114400', 'sifre12345', 'football'); $cE = $kE['club_id']; $E = login('kulup-e', '5551114400', 'sifre12345');
handle('POST', 'club', [], ['name' => 'Pasif Kulübü', 'dues_amount' => 1000, 'dues_day' => 1], $E); $gE = handle('POST', 'groups', [], ['name' => 'U10'], $E)['id'];
$ekle = fn(string $ad, string $tel) => handle('POST', 'athletes', [], ['full_name' => $ad, 'birth_date' => '2015-01-01', 'group_id' => $gE, 'guardian_name' => 'Veli', 'guardian_phone' => $tel, 'jersey_no' => 7, 'position' => 'Kaleci'], $E);
$e1 = $ekle('Borçlu Bir', '5558800001'); $e2 = $ekle('Borçsuz İki', '5558800002'); $e3 = $ekle('Korunan Üç', '5558800003'); $e4 = $ekle('Yeni Borç', '5558800004');
$pE = login('kulup-e', '5558800001', $e1['parent_initial_password']);
handle('POST', 'users', [], ['role' => 'coach', 'full_name' => 'E Hoca', 'phone' => '5558800009', 'password' => 'hoca12345', 'group_ids' => [$gE]], $E); $hE = login('kulup-e', '5558800009', 'hoca12345');
$borcYaz = function (int $id, int $gun) use ($cE) { static $n = 0; $n++; q('INSERT INTO dues_charges(club_id,athlete_id,period,amount_kurus,discount_kurus,due_date,created_at) VALUES(?,?,?,?,?,?,?)', [$cE, $id, date('Y-m', strtotime(date('Y-m-01') . " -$n months")), 100000, 0, date('Y-m-d', strtotime("-$gun days")), now()]); return (int)App::$pdo->lastInsertId(); };
$b1a = $borcYaz($e1['id'], 70); $b1b = $borcYaz($e1['id'], 40); $borcYaz($e3['id'], 90); $borcYaz($e4['id'], 10);
handle('POST', 'dues/no-passive', [], ['athlete_id' => $e3['id'], 'value' => 1], $E);
$aktif = fn(int $id) => (int)q('SELECT is_active FROM athletes WHERE id=?', [$id])->fetchColumn(); $bag = fn(int $id) => q('SELECT group_id,parent_user_id,user_id,guardian_phone,jersey_no,position FROM athletes WHERE id=?', [$id])->fetch();
$gunE = date('Y-m-d', strtotime('+3 days')); $tE = handle('POST', 'trainings', [], ['group_id' => $gE, 'training_date' => $gunE, 'start_time' => '18:00'], $E)['id'];
handle('POST', 'trainings/reply', [], ['athlete_id' => $e1['id'], 'training_id' => $tE, 'reply' => 'yes'], $pE); $bag0 = $bag($e1['id']);
$pas = handle('GET', 'passive', [], [], $E);
check('pasife düşme kapalı başlar ve kimse düşmez', $pas['auto'] === 0 && $pas['locked_until'] === null && count($pas['overdue']) === 3 && $aktif($e1['id']) === 1);
check('geçersiz gün reddedilir', call('POST', 'passive/settings', [], ['auto' => 1, 'days' => 0], $E)[0] === 400 && call('POST', 'passive/settings', [], ['auto' => 1, 'days' => 366], $E)[0] === 400 && call('POST', 'passive/settings', [], ['auto' => 1, 'days' => 'x'], $E)[0] === 400);
check('ayarı yalnız yönetici görür ve değiştirir', call('GET', 'passive', [], [], $hE)[0] === 403 && call('GET', 'passive', [], [], $pE)[0] === 403 && call('POST', 'passive/settings', [], ['auto' => 1, 'days' => 30], $pE)[0] === 403 && call('POST', 'passive/activate', [], ['athlete_id' => $e1['id']], $hE)[0] === 403);
$ay = handle('POST', 'passive/settings', [], ['auto' => 1, 'days' => 30], $E);
check('açılınca yalnız sınırı aşan ve korunmayan düşer', $ay['passivated'] === 1 && $aktif($e1['id']) === 0 && $aktif($e2['id']) === 1 && $aktif($e3['id']) === 1 && $aktif($e4['id']) === 1);
check('pasife düşünce grup, veli ve yanıt bağı kopmaz', $bag($e1['id']) === $bag0 && (int)$bag0['parent_user_id'] > 0 && (int)q('SELECT COUNT(*) FROM training_replies WHERE athlete_id=?', [$e1['id']])->fetchColumn() === 1);
$sat = array_column($ay['rows'], null, 'id')[$e1['id']]; check('pasif listesi borcu, nedeni ve grubu yazar', $sat['debt'] === 2000.0 && $sat['months'] === 2 && $sat['passive_reason'] === 'debt' && $sat['group_name'] === 'U10' && $sat['passive_since'] === date('Y-m-d') && $sat['has_parent'] === 1);
check('veli pasif çocuğunu yine görür', handle('GET', 'home', [], [], $pE)['children'][0]['full_name'] === 'Borçlu Bir');
check('ayar ayda bir kez değişir', call('POST', 'passive/settings', [], ['auto' => 0, 'days' => 30], $E)[0] === 409 && call('POST', 'passive/settings', [], ['auto' => 1, 'days' => 45], $E)[0] === 409 && $ay['locked_until'] === date('Y-m-d', strtotime('+30 days')));
check('aynı ayarı yeniden kaydetmek hata vermez', call('POST', 'passive/settings', [], ['auto' => 1, 'days' => 30], $E)[0] === 200);
// Yeniden aktif etme
check('aidat almadan aktif edilmez', call('POST', 'passive/activate', [], ['athlete_id' => $e1['id'], 'method' => 'cash'], $E)[0] === 400 && $aktif($e1['id']) === 0);
$kE0 = handle('GET', 'cash', [], [], $E)['balance']['total'];
check('başka sporcunun ayı ile aktif edilmez', call('POST', 'passive/activate', [], ['athlete_id' => $e1['id'], 'charge_ids' => [$b1a, $borcYaz($e2['id'], 5)], 'method' => 'cash'], $E)[0] === 409 && handle('GET', 'cash', [], [], $E)['balance']['total'] === $kE0);
check('başka kulüp aktif edemez', call('POST', 'passive/activate', [], ['athlete_id' => $e1['id'], 'charge_ids' => [$b1a], 'method' => 'cash'], $D)[0] === 404 && $aktif($e1['id']) === 0);
$ak = handle('POST', 'passive/activate', [], ['athlete_id' => $e1['id'], 'charge_ids' => [$b1a], 'method' => 'cash'], $E);
check('aidat alınınca aynı bağlarla aktif olur', $ak['amount'] === 1000.0 && $aktif($e1['id']) === 1 && $bag($e1['id']) === $bag0 && handle('GET', 'cash', [], [], $E)['balance']['total'] === $kE0 + 1000.0 && (int)handle('GET', 'home', [], [], $pE)['children'][0]['next_training']['id'] === $tE && handle('GET', 'home', [], [], $pE)['children'][0]['next_training']['reply'] === 'yes');
check('aktif sporcu ikinci kez aktif edilmez', call('POST', 'passive/activate', [], ['athlete_id' => $e1['id'], 'charge_ids' => [$b1b], 'method' => 'cash'], $E)[0] === 409);
$dun = fn() => q('UPDATE clubs SET passive_checked_on=? WHERE id=?', [date('Y-m-d', strtotime('-1 day')), $cE]);
$dun(); handle('GET', 'home', [], [], $E); check('kalan borçta gün sayımı aktif edildiği günden başlar', $aktif($e1['id']) === 1);
q('UPDATE athletes SET passive_grace=? WHERE id=?', [date('Y-m-d', strtotime('-31 days')), $e1['id']]); handle('GET', 'home', [], [], $E); check('denetim günde bir kez çalışır', $aktif($e1['id']) === 1);
$dun(); handle('GET', 'home', [], [], $pE); check('ertesi gün veli girse de sınırı aşan kendiliğinden düşer', $aktif($e1['id']) === 0 && (int)q("SELECT COUNT(*) FROM notifications WHERE club_id=? AND kind='passive'", [$cE])->fetchColumn() >= 1);
q("UPDATE club_sports SET limit_parent=2 WHERE club_id=?", [$cE]); $kE1 = handle('GET', 'cash', [], [], $E)['balance']['total'];
check('veli hakkı doluysa aktif edilmez ve para yazılmaz', call('POST', 'passive/activate', [], ['athlete_id' => $e1['id'], 'charge_ids' => [$b1b], 'method' => 'cash'], $E)[0] === 409 && $aktif($e1['id']) === 0 && handle('GET', 'cash', [], [], $E)['balance']['total'] === $kE1);
q('UPDATE club_sports SET limit_parent=NULL WHERE club_id=?', [$cE]); q('UPDATE clubs SET passive_changed_at=? WHERE id=?', [date('Y-m-d H:i:s', strtotime('-30 days')), $cE]);
check('otuz gün sonra ayar yeniden değişir', call('POST', 'passive/settings', [], ['auto' => 0, 'days' => 30], $E)[0] === 200 && handle('GET', 'dues', [], [], $E)['over_limit'] === []);
q("UPDATE dues_charges SET due_date='2020-01-01' WHERE athlete_id=?", [$e4['id']]); $dun(); handle('GET', 'home', [], [], $E); check('kapalıyken kimse düşmez', $aktif($e4['id']) === 1);
handle('POST', 'athletes', [], ['id' => $e2['id'], 'full_name' => 'Borçsuz İki', 'birth_date' => '2015-01-01', 'group_id' => $gE, 'guardian_phone' => '5558800002', 'is_active' => 0], $E);
check('elle pasife alınan da listede', array_column(handle('GET', 'passive', [], [], $E)['rows'], 'passive_reason', 'id')[$e2['id']] === 'manual');
q('DELETE FROM dues_charges WHERE athlete_id=?', [$e2['id']]); check('borcu olmayan aidatsız aktif edilir', call('POST', 'passive/activate', [], ['athlete_id' => $e2['id']], $E)[0] === 200 && $aktif($e2['id']) === 1);
// Panel, geçmiş, takımlar
$pn = handle('GET', 'panel', [], [], $E);
check('panel sayıları doğru', $pn['counts']['athletes'] === 3 && $pn['counts']['passive'] === 1 && $pn['counts']['coaches'] === 1 && $pn['counts']['parents'] === 4 && $pn['counts']['groups'] === 1 && $pn['debtors'] === 2 && $pn['todo']['corrections'] === 0);
$gc = handle('GET', 'history', [], [], $E); check('geçmiş kimin ne yaptığını yazar', in_array('Sporcuyu yeniden aktif etti', array_column($gc['rows'], 'text'), true) && in_array('Kendiliğinden', array_column($gc['rows'], 'who'), true) && in_array('Borçlu Bir', array_column($gc['rows'], 'target'), true));
$gc2 = handle('GET', 'history', ['before' => $gc['rows'][2]['id']], [], $E); check('geçmiş sayfalanır', $gc2['rows'][0]['id'] < $gc['rows'][2]['id']);
$eksik = array_diff(q('SELECT DISTINCT action FROM audit_log')->fetchAll(PDO::FETCH_COLUMN), array_keys(HISTORY_LABELS)); check('bütün işlemlerin adı var: ' . implode(',', $eksik), !$eksik);
check('panel ve geçmiş yalnız yöneticinin', $denied(call('GET', 'panel', [], [], $hE)) && $denied(call('GET', 'panel', [], [], $pE)) && $denied(call('GET', 'history', [], [], $hE)) && $denied(call('GET', 'history', [], [], $pE)));
$tk = handle('GET', 'teams', [], [], login('kulup-e', '5558800002', $e2['parent_initial_password']));
check('veli takımını görür, başka çocuğun adını görmez', count($tk['rows']) === 1 && $tk['rows'][0]['athlete_count'] === 3 && $tk['rows'][0]['coaches'] === ['E Hoca'] && array_column($tk['rows'][0]['children'], 'full_name') === ['Borçsuz İki'] && !str_contains(json_encode($tk, JSON_UNESCAPED_UNICODE), 'Korunan'));
check('takım sayfası yönetici ve hocaya kapalı', $denied(call('GET', 'teams', [], [], $hE)));

// ---- Üye kodları: 1. veli, 2. veli, sporcu ----
$posta = []; $postaCalisir = true; App::$config['mail_test'] = function ($to, $subject, $text) use (&$posta, &$postaCalisir) { if ($postaCalisir) $posta[] = [$to, $subject, $text]; return $postaCalisir; };
$pin = function () use (&$posta) { preg_match('/(\d{6})/', end($posta)[1], $m); return $m[1]; }; $temiz = fn() => q('DELETE FROM login_attempts');
$kK = create_club('kulup-k', 'Kod Kulübü', 'K Yönetici', '5551114500', 'sifre12345', 'football'); $cK = $kK['club_id']; $K = login('kulup-k', '5551114500', 'sifre12345'); $gK = (int)handle('POST', 'groups', [], ['name' => 'U14'], $K)['id'];
$ac($cK, ['football' => ['parent' => 4, 'athlete' => 3, 'coach' => 1]]);
$kayit = fn(array $x) => handle('POST', 'athletes', [], $x + ['codes' => 1, 'birth_date' => '2012-05-01', 'group_id' => $gK], $K);
$kodlar = function (int $id, ?string $t = null) use ($K) { $r = handle('GET', 'codes', ['athlete_id' => $id], [], $t ?? $K)['rows'][0]; return array_column($r['codes'], 'code', 'kind'); };
$c1 = $kayit(['full_name' => 'Ali Yıldız', 'guardian_name' => 'Ayşe Yıldız', 'guardian_phone' => '0555 900 00 01']); $c2 = $kayit(['full_name' => 'Efe Yıldız']); $k1 = $kodlar($c1['id']); $k2 = $kodlar($c2['id']);
check('her çocuğa üç ayrı kod çıkar, veli hesabı telefonla açılmaz', array_keys($k1) === ['parent1', 'parent2', 'athlete'] && count(array_unique([...array_values($k1), ...array_values($k2)])) === 6 && $c1['parent_user_id'] === null && $c1['parent_login_code'] === null && !q('SELECT 1 FROM users WHERE club_id=? AND role<>?', [$cK, 'admin'])->fetchColumn());
$hak = handle('GET', 'codes', [], [], $K)['seats']; check('kalan sporcu lisans kodu yazılır', $hak['athlete'] === ['limit' => 3, 'used' => 2, 'left' => 1] && $hak['parent']['left'] === 4);
$kim = handle('POST', 'code/check', [], ['code' => strtolower($k1['parent1'])], null); check('kod kimin olduğunu söyler, tam adı vermez', $kim['kind'] === 'parent' && $kim['child'] === 'Ali Y.' && $kim['group_name'] === 'U14' && $kim['used'] === 0 && !str_contains(json_encode($kim, JSON_UNESCAPED_UNICODE), 'Yıldız') && handle('POST', 'code/check', [], ['code' => $k1['athlete']], null)['kind'] === 'athlete');
$v1 = ['code' => $k1['parent1'], 'full_name' => 'Ayşe Yıldız', 'phone' => '5559000001', 'email' => 'Ayse@ornek.com', 'username' => 'Ayşe.Y', 'password' => 'velisifre1'];
foreach (['email' => 'bozuk', 'username' => '1a', 'password' => 'kisa', 'phone' => '12', 'full_name' => ''] as $alan => $kotu) check("kayıtta hatalı $alan reddedilir", call('POST', 'code/start', [], [$alan => $kotu] + $v1)[0] === 400);
$postaCalisir = false; check('e-posta gönderilemezse hesap açılmaz', call('POST', 'code/start', [], $v1)[0] === 503 && !q('SELECT 1 FROM email_checks')->fetchColumn()); $postaCalisir = true;
$b1 = handle('POST', 'code/start', [], $v1, null); check('doğrulama e-postası gider, hesap henüz yok', end($posta)[0] === 'ayse@ornek.com' && !isset($b1['auth']) && call('POST', 'login', [], ['username' => 'ayse.y', 'password' => 'velisifre1'])[0] === 401);
check('yanlış doğrulama kodu geçmez', call('POST', 'code/confirm', [], ['token' => $b1['token'], 'pin' => $pin() === '000000' ? '111111' : '000000'])[0] === 400);
$V1 = handle('POST', 'code/confirm', [], ['token' => $b1['token'], 'pin' => $pin()], null)['auth']['access_token']; $evV = handle('GET', 'home', [], [], $V1);
check('veli koduyla kendi çocuğuna bağlanır, başkasını görmez', array_column($evV['children'], 'full_name') === ['Ali Yıldız'] && call('GET', 'athlete-card', ['id' => $c2['id']], [], $V1)[0] === 404);
check('doğrulama iki kez kullanılamaz', call('POST', 'code/confirm', [], ['token' => $b1['token'], 'pin' => $pin()])[0] === 410);
check('kullanıcı adıyla, büyük harfle ve telefonla girilir', isset(handle('POST', 'login', [], ['username' => 'AYŞE.Y', 'password' => 'velisifre1'], null)['auth']) && isset(handle('POST', 'login', [], ['username' => '0555 900 00 01', 'password' => 'velisifre1'], null)['auth']) && call('POST', 'login', [], ['username' => 'ayse.y', 'password' => 'x'])[0] === 401);
check('aynı telefon iki kulüpteyse kulüp kodu istenir', call('POST', 'login', [], ['username' => '5550000100', 'password' => 'ornek1234'])[0] === 409);
check('yöneticiye kimin bağlandığı bildirilir', handle('GET', 'notifications', [], [], $K)['rows'][0]['title'] === 'Ali Yıldız velisine bağlandı');
// Kardeş, aynı hesaba
$bk = handle('POST', 'family/add', [], ['code' => $k2['parent1']], $V1); check('kardeş eklenmeden önce kim olduğu sorulur', $bk['child'] === 'Efe Y.' && $bk['added'] === 0 && count(handle('GET', 'home', [], [], $V1)['children']) === 1);
handle('POST', 'family/add', [], ['code' => $k2['parent1'], 'confirm' => 1], $V1); check('kardeş aynı hesaba eklenir, tek veli hakkı düşer', count(handle('GET', 'home', [], [], $V1)['children']) === 2 && handle('GET', 'codes', [], [], $K)['seats']['parent']['used'] === 1);
check('aynı çocuk ikinci kez ve sporcu koduyla eklenmez', call('POST', 'family/add', [], ['code' => $k2['parent2'], 'confirm' => 1], $V1)[0] === 409 && call('POST', 'family/add', [], ['code' => $k2['athlete'], 'confirm' => 1], $V1)[0] === 409);
check('var olan telefonla ikinci hesap açılmaz', call('POST', 'code/start', [], ['code' => $k2['parent2'], 'username' => 'ayse.iki'] + $v1)[0] === 409);
// İkinci veli
$v2 = ['code' => $k1['parent2'], 'full_name' => 'Can Yıldız', 'phone' => '5559000002', 'email' => 'can@ornek.com', 'username' => 'can', 'password' => 'velisifre2'];
check('alınmış kullanıcı adı reddedilir', call('POST', 'code/start', [], ['username' => 'ayse.y'] + $v2)[0] === 409);
$b2 = handle('POST', 'code/start', [], $v2, null); $V2 = handle('POST', 'code/confirm', [], ['token' => $b2['token'], 'pin' => $pin()], null)['auth']['access_token'];
check('ikinci veli yalnız kendi kodundaki çocuğu görür', array_column(handle('GET', 'home', [], [], $V2)['children'], 'full_name') === ['Ali Yıldız'] && call('GET', 'dues/athlete', ['athlete_id' => $c1['id']], [], $V2)[0] === 200 && call('GET', 'dues/athlete', ['athlete_id' => $c2['id']], [], $V2)[0] !== 200 && count(handle('GET', 'teams', [], [], $V2)['rows'][0]['children']) === 1);
handle('POST', 'club', [], ['name' => 'Kod Kulübü', 'dues_amount' => 1000, 'dues_day' => 1, 'sibling_discount' => 10], $K); handle('POST', 'dues/generate', [], ['period' => date('Y-m')], $K);
check('kardeş indirimi kodla bağlı velide de uygulanır', (int)q('SELECT SUM(discount_kurus) FROM dues_charges WHERE club_id=?', [$cK])->fetchColumn() === 10000);
$ht = handle('POST', 'dues/remind', [], ['period' => date('Y-m')], $K); $alan = fn($t) => count(array_filter(handle('GET', 'notifications', [], [], $t)['rows'], fn($n) => $n['kind'] === 'remind')); check('aidat hatırlatması iki veliye de gider, bir kez', $ht['count'] === 2 && $alan($V1) === 2 && $alan($V2) === 1 && handle('POST', 'dues/remind', [], ['period' => date('Y-m')], $K)['count'] === 0);
// Sporcu
$temiz(); $s1 = ['code' => $k1['athlete'], 'parent_phone' => '5559000009']; check('sporcuda velisinin telefonu tutmazsa kayıt olmaz', call('POST', 'code/start', [], $s1 + ['username' => 'ali', 'password' => 'sporcu123'])[0] === 403);
$s1['parent_phone'] = '0 555 900 0002'; check('veli telefonu tutunca doğrulanır', handle('POST', 'code/start', [], $s1, null) === ['verified' => 1]);
$S1 = handle('POST', 'code/start', [], $s1 + ['username' => 'ali', 'password' => 'sporcu123', 'phone' => ''], null)['auth']['access_token']; $ben = handle('GET', 'me', [], [], $S1)['user'];
check('sporcu kendi telefonunu yazmadan kaydolur ve kendi ekranını görür', $ben['role'] === 'athlete' && $ben['phone'] === '' && handle('GET', 'home', [], [], $S1)['children'][0]['full_name'] === 'Ali Yıldız' && call('GET', 'dues/athlete', ['athlete_id' => $c1['id']], [], $S1)[0] === 403);
check('yönetici telefonsuz sporcuyu kaydedebilir, yer tutucu görünmez', !str_contains(json_encode(array_column(handle('GET', 'users', [], [], $K)['rows'], 'phone')), 'x') && call('POST', 'users', [], ['id' => $ben['id'], 'full_name' => 'Ali Yıldız', 'phone' => '', 'role' => 'athlete'], $K)[0] === 200);
for ($i = 0; $i < 6; $i++) $son = call('POST', 'code/start', [], ['code' => $k2['athlete'], 'parent_phone' => '555800000' . $i])[0]; check('veli telefonu denenerek bulunamaz', $son === 429); $temiz();
// Hesabı geri alma
$gr = handle('POST', 'code/check', [], ['code' => $k1['parent1']], null); check('ikinci girişte e-posta gizlenerek yazılır', $gr['used'] === 1 && $gr['email_hint'] === 'ay***@ornek.com');
$b3 = handle('POST', 'code/start', [], ['code' => $k1['parent1'], 'email' => 'baska@ornek.com'], null); check('ikinci girişte kod eski adrese gider, yazılan adrese gitmez', end($posta)[0] === 'ayse@ornek.com');
check('kısa şifre reddedilir', call('POST', 'code/confirm', [], ['token' => $b3['token'], 'pin' => $pin(), 'password' => 'x'])[0] === 400);
$b3y = handle('POST', 'code/confirm', [], ['token' => $b3['token'], 'pin' => $pin(), 'password' => 'yenisifre9'], null);
check('hesap aynı hesaptır, eski oturum ve şifre kapanır', $b3y['username'] === 'ayse.y' && count(handle('GET', 'home', [], [], $b3y['auth']['access_token'])['children']) === 2 && call('GET', 'me', [], [], $V1)[0] === 401 && call('POST', 'login', [], ['username' => 'ayse.y', 'password' => 'velisifre1'])[0] === 401); $V1 = $b3y['auth']['access_token'];
$b4 = handle('POST', 'code/start', [], ['code' => $k1['parent1']], null); $yp = $pin() === '000000' ? '111111' : '000000'; for ($i = 0; $i < 5; $i++) call('POST', 'code/confirm', [], ['token' => $b4['token'], 'pin' => $yp, 'password' => 'yenisifre9']);
check('beş hatadan sonra doğru kod da geçmez', call('POST', 'code/confirm', [], ['token' => $b4['token'], 'pin' => $pin(), 'password' => 'yenisifre9'])[0] === 429);
$b5 = handle('POST', 'code/start', [], ['code' => $k1['parent1']], null); q('UPDATE email_checks SET expires_at=?', ['2020-01-01 00:00:00']); check('süresi geçen doğrulama çalışmaz', call('POST', 'code/confirm', [], ['token' => $b5['token'], 'pin' => $pin(), 'password' => 'yenisifre9'])[0] === 410);
for ($i = 0; $i < 6; $i++) $son = call('POST', 'code/start', [], ['code' => $k1['parent1']])[0]; check('e-posta gönderimi sınırlıdır', $son === 429); $temiz();
handle('POST', 'code/start', [], $s1, null); check('sporcunun hesabı velisinin e-postasıyla geri alınır', end($posta)[0] === 'can@ornek.com');
// Yanlış kişiye verilen kod
$yeniK = handle('POST', 'codes/reset', [], ['athlete_id' => $c1['id'], 'kind' => 'parent2'], $K); $kY = array_column($yeniK['codes'], 'code', 'kind');
check('kod yenilenince bağ kopar, eski kod ve oturum kapanır', $kY['parent2'] !== $k1['parent2'] && $kY['parent1'] === $k1['parent1'] && call('GET', 'me', [], [], $V2)[0] === 401 && call('POST', 'code/check', [], ['code' => $k1['parent2']])[0] === 401 && call('GET', 'me', [], [], $V1)[0] === 200);
$b6 = handle('POST', 'code/start', [], ['code' => $kY['parent2']] + $v2, null); $V2 = handle('POST', 'code/confirm', [], ['token' => $b6['token'], 'pin' => $pin()], null)['auth']['access_token']; check('aynı veli yeni kodla aynı telefon ve kullanıcı adıyla kaydolur', count(handle('GET', 'home', [], [], $V2)['children']) === 1);
handle('POST', 'codes/reset', [], ['athlete_id' => $c2['id'], 'kind' => 'parent1'], $K); check('başka çocuğu olan velinin hesabı açık kalır', array_column(handle('GET', 'home', [], [], $V1)['children'], 'full_name') === ['Ali Yıldız']); $k2 = $kodlar($c2['id']);
// Yetki ve kulüp ayrımı
check('kodları yalnız yönetici görür ve yeniler', !array_filter([$V1, $S1], fn($t) => !$denied(call('GET', 'codes', [], [], $t)) || !$denied(call('POST', 'codes/reset', [], ['athlete_id' => $c1['id'], 'kind' => 'parent1'], $t)) || !$denied(call('POST', 'codes/fill', [], [], $t)) || !$denied(call('POST', 'athletes/import', [], ['rows' => [[]]], $t))) && $denied(call('GET', 'codes', [], [], $coachA)) && $denied(call('GET', 'codes', [], [], $hE)));
check('başka kulübün kodu görülmez ve yenilenmez', handle('GET', 'codes', ['athlete_id' => $c1['id']], [], $E)['rows'] === [] && call('POST', 'codes/reset', [], ['athlete_id' => $c1['id'], 'kind' => 'parent1'], $E)[0] === 404 && !str_contains(json_encode(handle('GET', 'codes', [], [], $E)), $k1['parent1']));
check('başka kulübün kodu veli hesabına eklenmez', call('POST', 'family/add', [], ['code' => $k2['parent1'], 'confirm' => 1], $pE)[0] === 422 && q('SELECT parent_user_id FROM athletes WHERE id=?', [$c2['id']])->fetchColumn() === null); $temiz();
for ($i = 0; $i < 10; $i++) call('POST', 'code/check', [], ['code' => 'AAAA-AAA' . ($i % 8 + 2)]); check('üye kodu denemesi sınırlıdır', call('POST', 'code/check', [], ['code' => $k2['parent1']])[0] === 429); $temiz();
check('eski uygulama yeni kodla karışmaz', call('POST', 'login-code', [], ['code' => $k2['parent1']])[0] === 409 && handle('POST', 'code/check', [], ['code' => handle('POST', 'users', [], ['full_name' => 'K Hoca', 'phone' => '5559000088', 'role' => 'coach'], $K)['login_code']], null)['kind'] === 'login');
// Lisans hakkı
$c3 = $kayit(['full_name' => 'Üçüncü Çocuk']); $c4 = $kayit(['full_name' => 'Dördüncü Çocuk']); check('hak bitince çocuk kaydedilir, sporcu kodu çıkmaz, veli kodu çıkar', $c3['athlete_code_missing'] === 0 && $c4['athlete_code_missing'] === 1 && array_keys($kodlar($c4['id'])) === ['parent1', 'parent2'] && call('POST', 'codes/reset', [], ['athlete_id' => $c4['id'], 'kind' => 'athlete'], $K)[0] === 409);
$duz = ['id' => $c3['id'], 'full_name' => 'Üçüncü Çocuk', 'birth_date' => '2012-05-01', 'group_id' => $gK, 'codes' => 1]; handle('POST', 'athletes', [], $duz + ['is_active' => 0], $K);
$df = handle('POST', 'codes/fill', [], [], $K); check('ayrılan çocuğun hakkı geri döner ve sıradakine verilir', $df === ['created' => 1, 'without_seat' => 0] && count($kodlar($c4['id'])) === 3 && call('POST', 'athletes', [], $duz + ['is_active' => 1], $K)[0] === 409);
check('pasif çocuğun kodu çalışmaz', call('POST', 'code/check', [], ['code' => q('SELECT code FROM member_codes WHERE athlete_id=? AND kind=?', [$c3['id'], 'parent1'])->fetchColumn()])[0] === 409);
$ac($cK, ['football' => ['parent' => 2, 'athlete' => 60, 'coach' => 1]]); check('veli hakkı doluysa yeni veli kaydolamaz', call('POST', 'code/start', [], ['code' => $k2['parent1'], 'full_name' => 'Yeni', 'phone' => '5559000077', 'email' => 'y@ornek.com', 'username' => 'yeniveli', 'password' => 'velisifre3'])[0] === 409);
$ac($cK, ['football' => ['parent' => 90, 'athlete' => 60, 'coach' => 1]]);
// Eski veli hesabı, telefonla açılmış
$eski = handle('POST', 'athletes', [], ['full_name' => 'Eski Kayıt', 'birth_date' => '2011-01-01', 'group_id' => $gK, 'guardian_name' => 'Eski Veli', 'guardian_phone' => '5559000050'], $K); handle('POST', 'codes/fill', [], [], $K); $kE1 = $kodlar($eski['id']);
$be = handle('POST', 'code/start', [], ['code' => $kE1['parent1'], 'full_name' => 'Eski Veli', 'phone' => '5559000050', 'email' => 'eski@ornek.com', 'username' => 'eskiveli', 'password' => 'velisifre5'], null); $VE = handle('POST', 'code/confirm', [], ['token' => $be['token'], 'pin' => $pin()], null)['auth']['access_token'];
check('telefonla açılmış eski veli hesabı kodla kullanıcı adına geçer, ikinci hesap açılmaz', handle('GET', 'me', [], [], $VE)['user']['id'] === $eski['parent_user_id'] && handle('POST', 'code/check', [], ['code' => $kE1['parent1']], null)['used'] === 1);
handle('POST', 'athletes', [], ['id' => $c1['id'], 'full_name' => 'Ali Yıldız', 'birth_date' => '2012-05-01', 'group_id' => $gK, 'guardian_phone' => '5559000099'], $K); check('telefon değişince kodla kurulan bağ kopmaz', count(handle('GET', 'home', [], [], $V1)['children']) === 1 && count(handle('GET', 'home', [], [], $V2)['children']) === 1);
// Listeden yükleme
$liste = [['full_name' => 'Liste Bir', 'birth_date' => '2010-02-03', 'group_name' => 'u-14', 'guardian_phone' => '5559000060', 'guardian_name' => 'L Veli'], ['full_name' => 'Liste İki', 'birth_date' => '2009-02-03', 'group_name' => 'U16'], ['full_name' => 'ALİ YILDIZ', 'birth_date' => '2012-05-01', 'group_id' => $gK]];
$n0 = (int)q('SELECT COUNT(*) FROM athletes WHERE club_id=?', [$cK])->fetchColumn(); $yh = handle('POST', 'athletes/import', [], ['rows' => [...$liste, ['full_name' => '', 'birth_date' => 'x']], 'create_groups' => ['U16']], $K);
check('listede hata varsa hiçbir şey yazılmaz', array_column($yh['errors'], 'row') === [3] && $n0 === (int)q('SELECT COUNT(*) FROM athletes WHERE club_id=?', [$cK])->fetchColumn() && count(handle('GET', 'groups', [], [], $K)['rows']) === 1);
$yh = handle('POST', 'athletes/import', [], ['rows' => $liste, 'create_groups' => ['U16']], $K); $lk = handle('GET', 'codes', ['athlete_id' => $yh['ids'][0]], [], $K)['rows'][0];
check('liste gruplara dağılır, olmayan grup açılır, kayıtlı çocuk atlanır', $yh['added'] === 2 && $yh['skipped'][0]['row'] === 2 && $lk['group_name'] === 'U14' && count($lk['codes']) === 3 && in_array('U16', array_column(handle('GET', 'groups', [], [], $K)['rows'], 'name'), true));
check('veli kaydolmadan sporcu listedeki telefonla doğrulanır', handle('POST', 'code/start', [], ['code' => $lk['codes'][2]['code'], 'parent_phone' => '5559000060'], null) === ['verified' => 1]);
check('başka kulübün grubuna liste yüklenmez', handle('POST', 'athletes/import', [], ['rows' => [['full_name' => 'X', 'birth_date' => '2010-01-01', 'group_id' => $gE]]], $K)['added'] === 0 && call('POST', 'athletes/import', [], ['rows' => array_fill(0, 501, $liste[0])], $K)[0] === 400);
handle('POST', 'athletes/erase', [], ['id' => $c1['id'], 'confirm_name' => 'Ali Yıldız'], $K); check('veri silinince kodlar, e-posta ve iki veli hesabı da silinir', !q('SELECT 1 FROM member_codes WHERE athlete_id=?', [$c1['id']])->fetchColumn() && !q("SELECT 1 FROM users WHERE email IN ('ayse@ornek.com','can@ornek.com') OR username IN ('ayse.y','can','ali')")->fetchColumn() && call('GET', 'me', [], [], $V2)[0] === 401);
$eksik = array_diff(q('SELECT DISTINCT action FROM audit_log')->fetchAll(PDO::FETCH_COLUMN), array_keys(HISTORY_LABELS)); check('kod işlemlerinin geçmişte adı var: ' . implode(',', $eksik), !$eksik);

array_map('unlink', glob($yuklemeDizini . '/*/*.jpg')); array_map('rmdir', glob($yuklemeDizini . '/*')); @rmdir($yuklemeDizini);

// ---- Deneme idmanı ----
// Önceki bölümlerde şifresi ve lisansı değişen kulüpler yerine iki yeni örnek kulüp
seed_demo('deneme-a'); seed_demo('deneme-b'); $A = login('deneme-a', '5550000001'); $B = login('deneme-b', '5550000001'); $coachA = login('deneme-a', '5550000002'); $parentA = login('deneme-a', '5550000100');
$clubA = (int)handle('GET', 'me', [], [], $A)['club']['id']; $gB = handle('GET', 'groups', [], [], $B)['rows'];
$temiz(); $ay = fn(array $x) => handle('POST', 'trials/settings', [], $x + ['open' => 1, 'note' => 'Spor ayakkabısı getirin', 'contact_phone' => '0555 111 22 33', 'city' => 'Ankara'], $A);
check('deneme kapalıyken kulüp listede yok ve başvuru almaz', !in_array('deneme-a', array_column(handle('GET', 'trial/clubs', [], [], null)['rows'], 'code'), true) && call('GET', 'trial/club', ['code' => 'deneme-a'])[0] === 404 && call('POST', 'trial/apply', [], ['code' => 'deneme-a'])[0] === 404);
check('telefonsuz deneme açılmaz, il listeden seçilir', call('POST', 'trials/settings', [], ['open' => 1, 'contact_phone' => ''], $A)[0] === 400 && call('POST', 'trials/settings', [], ['open' => 1, 'contact_phone' => '5551112233', 'city' => 'Paris'], $A)[0] === 400);
$ay([]); $dk = handle('GET', 'trial/club', ['code' => 'DENEME-A'], [], null); $dg = array_values(array_filter($dk['groups'], fn($g) => $g['slots']))[0]; $sl = $dg['slots'][0];
check('deneme sayfası yalnız kulübün kendi bilgisini verir', $dk['club']['phone'] === '5551112233' && !isset($dk['club']['id']) && !str_contains(json_encode($dk), 'full_name') && !array_intersect(array_column($dk['groups'], 'id'), $idsA($gB)) && array_column(handle('GET', 'trial/clubs', [], [], null)['rows'], 'code') === ['deneme-a']);
$bs = ['code' => 'deneme-a', 'child_name' => 'Deniz  Aday', 'birth_year' => 2015, 'parent_name' => 'Ece Aday', 'phone' => '0555 222 33 44', 'group_id' => $dg['id'], 'date' => $sl['date'], 'time' => $sl['time'], 'consent' => 1];
check('deneme başvurusu denetlenir', !array_filter([['consent' => 0], ['child_name' => ''], ['birth_year' => 15], ['phone' => '123'], ['group_id' => (int)$gB[0]['id']], ['date' => '2020-01-01'], ['website' => 'x']], fn($x) => call('POST', 'trial/apply', [], $x + $bs)[0] < 400));
$br = handle('POST', 'trial/apply', [], $bs, null); handle('POST', 'trial/apply', [], $bs, null); $td = handle('GET', 'trials', [], [], $A);
check('başvuru WhatsApp mesajı verir, yinelenince tek kayıt kalır', $br['phone'] === '5551112233' && str_contains($br['text'], 'Deniz Aday') && str_contains($br['text'], $sl['label']) && count($td['rows']) === 1 && $td['counts']['new'] === 1 && handle('GET', 'panel', [], [], $A)['todo']['trials'] === 1 && handle('GET', 'home', [], [], $A)['trials_new'] === 1);
$t1 = $td['rows'][0]; check('başvuru yöneticiye bildirilir, hoca kesinleşmeden görmez', handle('GET', 'notifications', [], [], $A)['rows'][0]['kind'] === 'trial' && handle('GET', 'trials', [], [], $coachA)['rows'] === [] && !array_filter([$parentA], fn($t) => call('GET', 'trials', [], [], $t)[0] !== 403));
check('başvuruya başka kulüp ulaşamaz', handle('GET', 'trials', [], [], $B)['rows'] === [] && call('POST', 'trials', [], ['id' => $t1['id'], 'status' => 'closed'], $B)[0] === 404 && call('POST', 'trials/delete', [], ['id' => $t1['id']], $B)[0] === 404);
check('gelecekteki denemeye geldi denmez', call('POST', 'trials', [], ['id' => $t1['id'], 'status' => 'came', 'trial_date' => date('Y-m-d', strtotime('+2 days')), 'start_time' => '17:00'], $A)[0] === 400);
$cg = (int)handle('GET', 'me', [], [], $coachA)['groups'][0]['id']; handle('POST', 'trials', [], ['id' => $t1['id'], 'status' => 'planned', 'group_id' => $cg, 'trial_date' => date('Y-m-d'), 'start_time' => '17:00'], $A); $th = handle('GET', 'home', [], [], $coachA)['trials_today'];
check('hoca gününü telefonsuz görür ve geldi işaretler', count($th) === 1 && $th[0]['phone'] === '' && $th[0]['parent_name'] === '' && handle('POST', 'trials', [], ['id' => $t1['id'], 'status' => 'came'], $coachA)['row']['status'] === 'came' && call('POST', 'trials', [], ['id' => $t1['id'], 'status' => 'closed'], $coachA)[0] === 403);
$ya = handle('POST', 'athletes', [], ['full_name' => 'Deniz Aday', 'birth_date' => '2015-01-01', 'group_id' => $cg, 'guardian_name' => 'Ece Aday', 'guardian_phone' => '5552223344', 'codes' => 1, 'trial_id' => $t1['id']], $A);
$tj = handle('GET', 'trials', [], [], $A)['rows'][0]; check('kadroya alınan başvuru kapanır, ikinci kez alınmaz', $tj['status'] === 'joined' && (int)$tj['athlete_id'] === $ya['id'] && call('POST', 'athletes', [], ['full_name' => 'X Y', 'birth_date' => '2015-01-01', 'group_id' => $cg, 'codes' => 1, 'trial_id' => $t1['id']], $A)[0] === 409 && !q("SELECT 1 FROM athletes WHERE full_name='X Y'")->fetchColumn());
handle('POST', 'athletes/erase', [], ['id' => $ya['id'], 'confirm_name' => 'Deniz Aday'], $A); check('silinen çocuğun başvurusu da silinir', handle('GET', 'trials', [], [], $A)['rows'] === []);
for ($i = 0; $i < 9; $i++) $son = call('POST', 'trial/apply', [], ['child_name' => "Aday $i"] + $bs)[0]; check('deneme başvurusu sınırlıdır', $son === 429); $temiz();
q("UPDATE trial_requests SET updated_at='2020-01-01 00:00:00'"); check('eski başvurular kendiliğinden silinir', handle('GET', 'trials', [], [], $A)['rows'] === []); $ay(['open' => 0]);

// ---- Canlı maç ----
$cm = (int)handle('POST', 'matches', [], ['group_id' => $cg, 'opponent' => 'Canlı Rakip', 'match_date' => date('Y-m-d'), 'start_time' => '10:00'], $coachA)['id']; $cl = fn($x, $t = null) => call('POST', 'matches/live', [], $x + ['id' => $cm], $t ?? $coachA);
check('canlı maçı yalnız yetkili hoca ve kendi kulübü açar', $cl(['action' => 'start'], $parentA)[0] === 403 && $cl(['action' => 'start'], $B)[0] === 404 && $cl(['action' => 'score', 'side' => 'us'])[0] === 409);
$cl(['action' => 'start']); $cl(['action' => 'score', 'side' => 'us']); $cl(['action' => 'score', 'side' => 'them']); $cl(['action' => 'score', 'side' => 'them']); $cs = $cl(['action' => 'undo'])[1];
check('canlı skor işler ve geri alınır', $cs['live'] === 1 && $cs['our'] === 1 && $cs['their'] === 1 && count($cs['events']) === 3 && $cs['minute'] === 1 && $cl(['action' => 'score', 'side' => 'us', 'points' => 4])[0] === 400);
q('UPDATE club_matches SET live_since=? WHERE id=?', [date('Y-m-d H:i:s', time() - 600), $cm]); $cb = $cl(['action' => 'break'])[1]; check('arada süre durur', $cb['live'] === 2 && $cb['minute'] === 11 && $cl(['action' => 'resume'])[1]['live'] === 1);
$vg = (int)q('SELECT group_id FROM athletes WHERE club_id=? AND parent_user_id=(SELECT id FROM users WHERE club_id=? AND phone=?) LIMIT 1', [$clubA, $clubA, '5550000100'])->fetchColumn();
check('canlı maç yalnız kendi grubunun velisine açıktır', call('GET', 'matches/live', ['id' => $cm], [], $B)[0] === 404 && (call('GET', 'matches/live', ['id' => $cm], [], $parentA)[0] === 200) === ($vg === $cg));
$ce = $cl(['action' => 'end'])[1]; check('canlı maç bitince sonuç yazılır', $ce['live'] === 0 && $ce['status'] === 'played' && $ce['our'] === 1 && handle('GET', 'match', ['id' => $cm], [], $A)['match']['our_score'] == 1 && $cl(['action' => 'score', 'side' => 'us'])[0] === 409);
check('canlı maç kaydı silinebilir', call('POST', 'matches/delete', [], ['id' => $cm], $A)[0] === 200);
check('ileri tarihli maç canlı başlamaz', call('POST', 'matches/live', [], ['action' => 'start', 'id' => handle('POST', 'matches', [], ['group_id' => $cg, 'opponent' => 'İleri', 'match_date' => date('Y-m-d', strtotime('+3 days')), 'start_time' => '10:00'], $A)['id']], $A)[0] === 400);

// ---- Ayrılabilecek sporcular ----
$rk = handle('POST', 'athletes', [], ['full_name' => 'Riskli Çocuk', 'birth_date' => '2014-01-01', 'group_id' => $cg, 'guardian_phone' => '5553334455', 'codes' => 1], $A)['id']; $ys = (int)q("SELECT id FROM users WHERE club_id=? AND role='admin' LIMIT 1", [$clubA])->fetchColumn();
for ($i = 14; $i > 0; $i--) { q("INSERT INTO trainings(club_id,group_id,training_date,start_time,status,created_by) VALUES(?,?,?,?,'completed',?)", [$clubA, $cg, date('Y-m-d', strtotime("-$i days")), '06:15', $ys]); q('INSERT INTO attendance(club_id,training_id,athlete_id,status,marked_by,updated_at) VALUES(?,?,?,?,?,?)', [$clubA, App::$pdo->lastInsertId(), $rk, $i > 4 ? 'present' : 'absent', $ys, now()]); }
$rb = fn() => array_column(handle('GET', 'risks', [], [], $A)['rows'], null, 'id')[$rk] ?? null; $r1 = $rb();
check('devamı kesilen çocuk nedeniyle listelenir', $r1 && $r1['level'] === 'high' && str_contains($r1['reasons'][0], 'Üst üste 4') && $r1['phone'] === '5553334455' && $r1['last_seen'] === date('Y-m-d', strtotime('-5 days')));
check('ayrılabilecekleri yalnız yönetici görür', call('GET', 'risks', [], [], $coachA)[0] === 403 && call('GET', 'risks', [], [], $parentA)[0] === 403 && !array_filter(handle('GET', 'risks', [], [], $B)['rows'], fn($r) => $r['id'] === $rk) && call('POST', 'risks/contact', [], ['athlete_id' => $rk], $B)[0] === 404);
handle('POST', 'risks/contact', [], ['athlete_id' => $rk, 'note' => 'Arandı'], $A); check('görüşülen çocuk iki hafta listeden düşer', $rb() === null && array_column(handle('GET', 'risks', [], [], $A)['contacted'], 'contact_note', 'id')[$rk] === 'Arandı');
q('UPDATE retention_contacts SET contacted_at=?', [date('Y-m-d H:i:s', strtotime('-15 days'))]); check('iki hafta sonra yeniden görünür', $rb() !== null);

// ---- Aidat takibi ----
$ra = (int)q('SELECT a.id FROM athletes a JOIN club_groups g ON g.id=a.group_id WHERE a.club_id=? AND a.parent_user_id IS NOT NULL AND a.is_active=1 AND a.group_id=? ORDER BY a.id LIMIT 1', [$clubA, $vg])->fetchColumn(); $rv = (int)q('SELECT parent_user_id FROM athletes WHERE id=?', [$ra])->fetchColumn();
q('DELETE FROM dues_payments WHERE club_id=?', [$clubA]); q('DELETE FROM dues_charges WHERE club_id=?', [$clubA]); q("DELETE FROM notifications WHERE club_id=? AND kind='remind'", [$clubA]);
$borc = function (int $gun, int $k = 100000) use ($clubA, $ra) { $d = date('Y-m-d', strtotime("-$gun days")); q('INSERT INTO dues_charges(club_id,athlete_id,period,amount_kurus,due_date,created_at) VALUES(?,?,?,?,?,?)', [$clubA, $ra, substr($d, 0, 7), $k, $d, now()]); return (int)App::$pdo->lastInsertId(); };
$ch = $borc(8); $yn = fn() => (int)q("SELECT COUNT(*) FROM notifications WHERE club_id=? AND user_id=? AND kind='remind'", [$clubA, $rv])->fetchColumn(); $ertesi = fn() => q('UPDATE clubs SET remind_checked_on=NULL WHERE id=?', [$clubA]);
handle('GET', 'home', [], [], $A); check('aidat takibi kapalıyken kendiliğinden hatırlatma gitmez', $yn() === 0);
$rm = handle('POST', 'reminders/settings', [], ['auto' => 1], $A); $ertesi(); handle('GET', 'home', [], [], $A); check('aidat takibi açılınca sırası gelen veliye bir kez yazılır', $yn() === 1 && $rm['auto'] === 1 && $rm['month']['sent'] === 1);
q('UPDATE dues_charges SET due_date=? WHERE id=?', [$d15 = date('Y-m-d', strtotime('-8 days')), $ch]); q('UPDATE dues_reminders SET step=1 WHERE club_id=?', [$clubA]); $ertesi(); handle('GET', 'home', [], [], $A); check('sonraki adımda yeniden hatırlatılır', $yn() === 2);
check('hatırlatma adımları doğru', array_map('remind_step', [-5, -2, 0, 1, 6, 7, 20, 30, 45, 61]) === [null, -2, -2, 1, 1, 7, 15, 30, 30, 60]);
$rs = array_column(handle('GET', 'reminders', [], [], $A)['rows'], null, 'id')[$ra]; check('WhatsApp sırası hazır mesajla gelir', $rs['waiting'] === 1 && $rs['days'] === 8 && $rs['debt'] === 1000.0 && str_contains($rs['text'], '1.000,00 TL') && $rs['phone'] !== '');
handle('POST', 'reminders/sent', [], ['athlete_id' => $ra], $A); check('yazılan veli bir hafta sıradan düşer', array_column(handle('GET', 'reminders', [], [], $A)['rows'], 'waiting', 'id')[$ra] === 0);
check('aidat takibini yalnız kendi yöneticisi görür', !array_filter([$coachA, $parentA], fn($t) => call('GET', 'reminders', [], [], $t)[0] !== 403 || call('POST', 'reminders/settings', [], ['auto' => 1], $t)[0] !== 403 || call('GET', 'earnings', [], [], $t)[0] !== 403 || call('GET', 'invites', [], [], $t)[0] !== 403) && call('POST', 'reminders/sent', [], ['athlete_id' => $ra], $B)[0] === 404 && !in_array($ra, array_column(handle('GET', 'reminders', [], [], $B)['rows'], 'id'), true));
$e0 = handle('GET', 'earnings', [], [], $A)['month']; handle('POST', 'dues/pay', [], ['charge_id' => $ch, 'amount' => 600], $A); $e1 = handle('GET', 'earnings', [], [], $A);
check('hatırlatmadan sonra ödenen geciken aidat kazanca yazılır', $e1['month']['late'] === round($e0['late'] + 600, 2) && $e1['month']['late_count'] === 1 && count($e1['trend']) === 6 && handle('GET', 'earnings', [], [], $B)['month']['late'] === 0.0);
q('DELETE FROM dues_reminders WHERE club_id=?', [$clubA]); check('hatırlatmasız ödeme kazanca yazılmaz', handle('GET', 'earnings', [], [], $A)['month']['late'] === 0.0);

// ---- Veli daveti ----
$pv = function () use ($clubA, $rv) { return open_session(['club_id' => $clubA, 'id' => $rv])['auth']['access_token']; }; $pT = $pv(); $ay(['open' => 1]);
check('davet kapalıyken veliye görünmez', handle('GET', 'invite', [], [], $pT) === ['open' => 0]);
handle('POST', 'invites/settings', [], ['open' => 1, 'text' => 'Bir ay 250 TL indirim', 'amount' => 250], $A); $dv = handle('GET', 'invite', [], [], $pT); $temiz();
check('veli kendi davet bağlantısını alır', strlen($dv['token']) === 12 && handle('GET', 'invite', [], [], $pT)['token'] === $dv['token'] && $dv['reward'] === 'Bir ay 250 TL indirim' && call('GET', 'invite', [], [], $coachA)[0] === 403);
$tarih = handle('GET', 'trial/club', ['code' => 'deneme-a'], [], null); $gg = array_values(array_filter($tarih['groups'], fn($g) => $g['slots']))[0]; $bs2 = ['group_id' => $gg['id'], 'date' => $gg['slots'][0]['date'], 'time' => $gg['slots'][0]['time'], 'child_name' => 'Davetli Çocuk', 'invite' => $dv['token']] + $bs;
handle('POST', 'trial/apply', [], $bs2, null); $dn = handle('GET', 'notifications', [], [], $pT)['rows'][0]; $ds = handle('GET', 'trials', [], [], $A)['rows'][0];
check('davetle gelen başvuru davet edeni taşır, veliye çocuğun adı gitmez', $ds['inviter'] !== null && $dn['kind'] === 'invite' && !str_contains(json_encode([$dn, handle('GET', 'invite', [], [], $pT)], JSON_UNESCAPED_UNICODE), 'Davetli') && handle('GET', 'invite', [], [], $pT)['counts']['applied'] === 1);
check('başka kulübün daveti işlemez', invite_owner((int)handle('GET', 'me', [], [], $B)['club']['id'], $dv['token']) === null && call('POST', 'invites/reward', [], ['id' => $ds['id']], $B)[0] === 404 && call('POST', 'invites/reward', [], ['id' => $ds['id']], $A)[0] === 400);
$dc = handle('POST', 'athletes', [], ['full_name' => 'Davetli Çocuk', 'birth_date' => '2015-01-01', 'group_id' => $cg, 'codes' => 1, 'trial_id' => $ds['id']], $A)['id']; $od = handle('POST', 'invites/reward', [], ['id' => $ds['id'], 'discount' => 1], $A);
check('ödül davet eden velinin aidatından bir kez düşer', (int)q('SELECT amount_kurus FROM dues_charges WHERE id=?', [$ch])->fetchColumn() === 75000 && str_contains($od['rows'][0]['reward_note'], '250,00') && call('POST', 'invites/reward', [], ['id' => $ds['id'], 'discount' => 1], $A)[0] === 409 && $od['top'][0]['joined'] === 1);
$e2 = handle('GET', 'earnings', [], [], $A)['month']; check('denemeden gelen sporcu kazanca yazılır', $e2['athletes'] === 1 && $e2['invited'] === 1 && handle('GET', 'panel', [], [], $A)['earnings']['athletes'] === 1);
// ---- Oyuncu kartı, lig, evde görev, mektup ----
$oteki = (int)q('SELECT id FROM athletes WHERE club_id=? AND group_id=? AND id<>? AND (parent_user_id IS NULL OR parent_user_id<>?) AND (parent2_user_id IS NULL OR parent2_user_id<>?) AND is_active=1 AND deleted_at IS NULL ORDER BY id LIMIT 1', [$clubA, $vg, $ra, $rv, $rv])->fetchColumn();
$pu = fn($x) => array_fill_keys(score_set((string)q('SELECT sport FROM club_groups WHERE id=?', [$vg])->fetchColumn()), $x);
$kaydet = fn($t, $x = []) => call('POST', 'card', [], $x + ['athlete_id' => $ra, 'scores' => $pu(70), 'note' => 'Bu ay çok çalıştı.'], $t);
check('oyuncu kartına yalnız hoca ve yönetici puan verir', $kaydet($pT)[0] === 403 && $kaydet($B)[0] === 404 && $kaydet($A, ['scores' => $pu(120)])[0] === 400 && $kaydet($A, ['scores' => []])[0] === 400 && $kaydet($A)[0] === 200);
$gecen = date('Y-m', strtotime('first day of last month')); q('UPDATE player_scores SET period=? WHERE club_id=?', [$gecen, $clubA]); $kaydet($A, ['scores' => $pu(76)]); $kt = handle('GET', 'card', ['athlete_id' => $ra], [], $pT);
check('kart dönem dönem yükselir', $kt['overall'] === 76 && $kt['overall_before'] === 70 && count($kt['history']) === 2 && !isset($kt['this_month']));
check('veli başka çocuğun kartını, mektubunu, filmini, görevini göremez', !array_filter(['card', 'letter', 'season', 'tasks', 'league'], fn($y) => call('GET', $y, ['athlete_id' => $oteki], [], $pT)[0] !== 404 || ($y !== 'tasks' && call('GET', $y, ['athlete_id' => $ra], [], $B)[0] < 400)) && !handle('GET', 'tasks', ['athlete_id' => $ra], [], $B)['rows']);
$lg = handle('GET', 'league', ['athlete_id' => $ra, 'season' => 1], [], $pT); $benim = array_filter($lg['rows'], fn($r) => $r['mine']); $adlar = q('SELECT full_name FROM athletes WHERE club_id=? AND group_id=? AND id<>? AND is_active=1', [$clubA, $vg, $ra])->fetchAll(PDO::FETCH_COLUMN);
check('ligde veli yalnız kendi çocuğunun adını görür', count($benim) === 1 && count($lg['rows']) > 1 && !array_filter($adlar, fn($x) => str_contains(json_encode($lg, JSON_UNESCAPED_UNICODE), $x)) && !array_filter($lg['rows'], fn($r) => !$r['mine'] && isset($r['id'])) && isset(handle('GET', 'league', ['group_id' => $vg, 'season' => 1], [], $A)['rows'][0]['full_name']));
$gv = call('POST', 'tasks', [], ['group_id' => $vg, 'title' => 'Duvar pası', 'detail' => '50 kez', 'points' => 20, 'due_date' => date('Y-m-d', strtotime('+5 days'))], $A)[1]['id']; $vid = "\0\0\0\x18ftypmp42" . random_bytes(1048576 + 5000); $boy = strlen($vid);
$yk = fn($at, $t = null, $x = []) => call('POST', 'tasks/upload', [], $x + ['task_id' => $gv, 'athlete_id' => $ra, 'size' => $boy, 'offset' => $at, 'consent' => 1, 'data' => base64_encode(substr($vid, $at, 1048576))], $t ?? $pT);
check('video onaysız, yabancı dosyayla, yöneticiyle ve başka çocuk için yüklenmez', $yk(0, null, ['consent' => 0])[0] === 400 && $yk(0, null, ['data' => base64_encode('bu bir video değil')])[0] === 400 && $yk(0, $A)[0] === 403 && $yk(0, null, ['athlete_id' => $oteki])[0] === 404 && $yk(0, null, ['size' => 99999999])[0] === 400);
$y1 = $yk(0)[1]; $y2 = $yk(1048576)[1]; $vs = handle('GET', 'tasks/videos', ['task_id' => $gv], [], $A)['rows'][0]; $dosya = video_file((string)q('SELECT file_path FROM task_videos WHERE id=?', [$vs['id']])->fetchColumn());
check('video parça parça yüklenir ve bozulmaz', $y1 === ['next' => 1048576, 'done' => 0] && $y2['done'] === 1 && $vs['status'] === 'sent' && hash_file('sha256', $dosya) === hash('sha256', $vid));
$ln = handle('GET', 'tasks/video-link', ['id' => $vs['id']], [], $A)['token']; $acik = handle('GET', 'media', ['t' => $ln], [], null)['__type']; q('UPDATE media_links SET expires_at=?', ['2020-01-01 00:00:00']);
check('videoyu yalnız yetkili açar, bağlantının süresi dolar', $acik === 'video/mp4' && call('GET', 'tasks/video-link', ['id' => $vs['id']], [], $B)[0] === 404 && call('GET', 'media', ['t' => 'x'])[0] === 404 && call('GET', 'media', ['t' => $ln])[0] === 404);
$p0 = handle('GET', 'card', ['athlete_id' => $ra], [], $pT)['points']; handle('POST', 'tasks/review', [], ['id' => $vs['id'], 'ok' => 1, 'reply' => 'Harika'], $A);
check('onaylanan görev puan kazandırır ve kilitlenir', handle('GET', 'card', ['athlete_id' => $ra], [], $pT)['points'] === $p0 + 20 && handle('GET', 'tasks', ['athlete_id' => $ra], [], $pT)['rows'][0]['status'] === 'ok' && $yk(0)[0] === 409);
q('UPDATE task_videos SET created_at=? WHERE id=?', [date('Y-m-d H:i:s', strtotime('-15 days')), $vs['id']]); player_tick($clubA); clearstatcache();
check('video iki hafta sonra silinir, onay kalır', !is_file($dosya) && handle('GET', 'tasks/videos', ['task_id' => $gv], [], $A)['rows'][0]['status'] === 'ok');
q("INSERT INTO trainings(club_id,group_id,training_date,start_time,duration_minutes,status,created_by) VALUES(?,?,?,?,90,'completed',?)", [$clubA, $vg, "$gecen-11", '06:20', $ys]); q("INSERT INTO attendance(club_id,training_id,athlete_id,status,marked_by,updated_at) VALUES(?,?,?,'present',?,?)", [$clubA, App::$pdo->lastInsertId(), $ra, $ys, now()]);
$mk = handle('GET', 'letter', ['athlete_id' => $ra, 'period' => $gecen], [], $pT); check('gelişim mektubu yoklamadan ve hoca notundan yazılır', str_contains($mk['sentences'][0], 'idman') && $mk['note'] === 'Bu ay çok çalıştı.' && $mk['stats']['came'] >= 1);
q('UPDATE clubs SET letter_period=? WHERE id=?', ['2020-01', $clubA]); player_tick($clubA); player_tick($clubA);
check('mektup haberi ayda bir kez gider', (int)q("SELECT COUNT(*) FROM notifications WHERE club_id=? AND user_id=? AND kind='letter' AND ref_id=?", [$clubA, $rv, $ra])->fetchColumn() === 1);
$sz = handle('GET', 'season', ['athlete_id' => $ra], [], $pT); check('sezon özeti hesaplanır', $sz['came'] >= 1 && $sz['overall'] === 76 && $sz['overall_first'] === 70 && $sz['points'] > 0);
// ---- İdman günü, yol grubu, sınav, asistan, hava ----
$bt = now(); $sim = date('H:i', time() - 600); if (date('Y-m-d', time() - 600) !== date('Y-m-d')) $sim = '00:00';
q("INSERT INTO trainings(club_id,group_id,training_date,start_time,duration_minutes,status,created_by) VALUES(?,?,?,?,90,'scheduled',?)", [$clubA, $vg, date('Y-m-d'), $sim, $ys]); $bi = (int)App::$pdo->lastInsertId();
$yok = function (string $st) use ($bi, $ra, $A) { $r = handle('GET', 'attendance', ['training_id' => $bi], [], $A); return handle('POST', 'attendance', [], ['training_id' => $bi, 'revision' => $r['training']['revision'], 'items' => [['athlete_id' => $ra, 'status' => $st]]], $A); };
$hab = fn($tur, $kim = null) => q('SELECT title FROM notifications WHERE club_id=? AND user_id=? AND kind=? ORDER BY id', [$clubA, $kim ?? $rv, $tur])->fetchAll(PDO::FETCH_COLUMN);
$yok('present'); $yok('late'); check('ulaştı haberi bir kez gider', count($hab('arrival')) === 1 && str_ends_with($hab('arrival')[0], 'idmana ulaştı'));
$yok('absent'); check('yanlış işaret düzeltilince veliye düzeltme gider', count($hab('arrival')) === 2 && str_starts_with($hab('arrival')[1], 'Düzeltme') && handle('GET', 'handover', ['training_id' => $bi], [], $A)['rows'] === []); $yok('present');
$tes = handle('POST', 'handover', [], ['training_id' => $bi, 'athlete_ids' => [$ra], 'with' => 'Annesi'], $A); handle('POST', 'handover', [], ['training_id' => $bi, 'athlete_ids' => [$ra]], $A);
$ck = array_values(array_filter(handle('GET', 'home', [], [], $pT)['children'], fn($c) => (int)$c['id'] === $ra))[0]; check('teslim bir kez yazılır, veli kartında görünür', $tes['rows'][0]['left_with'] === 'Annesi' && count($hab('arrival')) === 4 && $ck['arrival']['with'] === 'Annesi' && $ck['overall'] === 76);
check('teslim ekranı veliye ve başka kulübe kapalı', call('GET', 'handover', ['training_id' => $bi], [], $pT)[0] >= 403 && call('GET', 'handover', ['training_id' => $bi], [], $B)[0] === 404 && call('POST', 'handover', [], ['training_id' => $bi, 'athlete_ids' => [$oteki]], $A)[0] === 400);
handle('POST', 'daily/settings', [], ['arrival_notice' => 0], $A); $yok('absent'); check('kulüp kapatınca geliş haberi gitmez', count($hab('arrival')) === 4); handle('POST', 'daily/settings', [], ['arrival_notice' => 1], $A);

check('yol grubu kulüp açmadan kullanılamaz', handle('GET', 'carpools', [], [], $pT)['open'] === 0 && call('POST', 'carpools', [], ['athlete_id' => $ra, 'name' => 'Mahalle', 'consent' => 1], $pT)[0] === 403); handle('POST', 'daily/settings', [], ['carpool_open' => 1], $A);
$v2 = (int)handle('POST', 'users', [], ['role' => 'parent', 'full_name' => 'İkinci Veli', 'phone' => '5557778899', 'password' => 'gecici1234'], $A)['id']; q('UPDATE athletes SET parent_user_id=? WHERE id=?', [$v2, $oteki]); $p2 = open_session(['club_id' => $clubA, 'id' => $v2])['auth']['access_token'];
check('kurallar onaylanmadan yol grubu kurulmaz', call('POST', 'carpools', [], ['athlete_id' => $ra, 'name' => 'Mahalle'], $pT)[0] === 400); $yg = handle('POST', 'carpools', [], ['athlete_id' => $ra, 'name' => 'Mahalle', 'consent' => 1], $pT)['rows'][0];
check('üye olmayan veli yol grubunu göremez ve yönetemez', handle('GET', 'carpools', [], [], $p2)['rows'] === [] && call('POST', 'carpools/leave', [], ['id' => $yg['id']], $p2)[0] === 404 && call('POST', 'carpools', [], ['athlete_id' => $oteki, 'code' => 'YANLIS22', 'consent' => 1], $p2)[0] === 404 && call('GET', 'carpools', [], [], $A)[0] === 403);
$kt2 = handle('POST', 'carpools', [], ['athlete_id' => $oteki, 'code' => strtolower($yg['code']), 'consent' => 1], $p2)['rows'][0]; $og = q('SELECT full_name FROM athletes WHERE id=?', [$oteki])->fetchColumn(); check('koda katılan veli yalnız çocukların adını görür', count($kt2['members']) === 2 && $hab('carpool')[0] === 'Mahalle grubuna katılım' && !str_contains(json_encode($kt2, JSON_UNESCAPED_UNICODE), (string)q('SELECT full_name FROM athletes WHERE id=?', [$ra])->fetchColumn()));
$surus = fn($t, $x) => call('POST', 'carpools/ride', [], $x + ['id' => $yg['id'], 'training_id' => $bi, 'direction' => 'back'], $t); $s1 = $surus($p2, ['take' => 1]); $s2 = $surus($pT, ['take' => 1]); $yok('present');
check('bir yolculuğu tek veli üstlenir, hoca kimin alacağını görür', $s1[0] === 200 && $s2[0] === 409 && handle('GET', 'handover', ['training_id' => $bi], [], $A)['rows'][0]['pickup']['name'] === 'İkinci Veli'); $surus($pT, ['athlete_id' => $ra, 'in' => 0]);
check('bu kez gelmeyen çocuk listeden düşer', handle('GET', 'handover', ['training_id' => $bi], [], $A)['rows'][0]['pickup'] === null && $surus($pT, ['athlete_id' => $oteki, 'in' => 0])[0] === 404); q('UPDATE athletes SET parent_user_id=NULL WHERE id=?', [$oteki]); check('velisi değişen çocuk ve veli yol grubundan düşer', handle('GET', 'carpools', [], [], $p2)['rows'] === [] && count(handle('GET', 'carpools', [], [], $pT)['rows'][0]['members']) === 1);
handle('POST', 'carpools/leave', [], ['id' => $yg['id']], $pT); check('ayrılan veli grubu görmez', handle('GET', 'carpools', [], [], $pT)['rows'] === []);

$sg = date('Y-m-d', strtotime('+4 days')); $tid = []; foreach ([1, 3] as $g) { q("INSERT INTO trainings(club_id,group_id,training_date,start_time,duration_minutes,status,created_by) VALUES(?,?,?,'23:40',60,'scheduled',?)", [$clubA, $vg, date('Y-m-d', strtotime("+$g days")), $ys]); $tid[$g] = (int)App::$pdo->lastInsertId(); }
$se = array_values(array_filter(handle('POST', 'exams', [], ['athlete_id' => $ra, 'title' => 'Matematik', 'exam_date' => $sg], $pT)['rows'], fn($e) => $e['title'] === 'Matematik'))[0]; $oner = array_column($se['trainings'], 'advice', 'id'); check('sınavla çakışan idmanlar önerisiyle gelir', $oner[$tid[3]] === 'skip' && $oner[$tid[1]] === 'light');
check('sınavı başka kulüp ve başka veli göremez', call('POST', 'exams/plan', [], ['id' => $se['id'], 'items' => []], $p2)[0] === 404 && call('POST', 'exams/decide', [], ['id' => $se['id'], 'ok' => 1], $B)[0] === 404 && call('POST', 'exams/decide', [], ['id' => $se['id'], 'ok' => 1], $pT)[0] === 403);
handle('POST', 'exams/plan', [], ['id' => $se['id'], 'items' => [['training_id' => $tid[3], 'choice' => 'skip'], ['training_id' => $tid[1], 'choice' => 'light']]], $pT); $bek = handle('GET', 'panel', [], [], $A)['todo']['exams']; handle('POST', 'exams/decide', [], ['id' => $se['id'], 'ok' => 1, 'reply' => 'Başarılar'], $A);
$yr = fn($i) => array_values(array_filter(handle('GET', 'attendance', ['training_id' => $i], [], $A)['rows'], fn($r) => (int)$r['athlete_id'] === $ra))[0]; check('onaylanan plan idmana mazeret ve hafif program olarak düşer', $bek === 1 && $yr($tid[3])['reason'] === 'Sınav: Matematik' && $yr($tid[1])['light'] === 'Matematik' && $yr($tid[1])['reply'] === null);
q('UPDATE exams SET exam_date=? WHERE id=?', [date('Y-m-d', strtotime('-1 day')), $se['id']]); $once = count($hab('exam')); q("UPDATE trainings SET status='completed' WHERE id=?", [$bi]); exam_tick($clubA); exam_tick($clubA); check('sınavdan sonra dönüş bir kez hatırlatılır', count($hab('exam')) === $once + 1);
handle('POST', 'exams/delete', [], ['id' => $se['id']], $pT); check('silinen sınavın mazereti kalkar', $yr($tid[3])['reply'] === null);

$sor = fn($m, $t = null) => handle('POST', 'ask', [], ['text' => $m], $t ?? $pT); check('asistan kulübün bilgisiyle cevaplar', $sor('İdman kaçta?')['go'] === 'trainings' && str_contains($sor('borcum ne kadar')['answer'], 'orç') && $sor('Çocuğum kaç idmana geldi?')['go'] === 'attendance' && $sor('SIRADAKİ MAÇ NE ZAMAN')['go'] === 'matches' && $sor('hocası kim')['go'] === 'contact');
$sor('Forma nereden alınır?'); $sor('forma NEREDEN alınır'); $cv = handle('GET', 'answers', [], [], $A)['rows'][0]; handle('POST', 'answers', [], ['id' => $cv['id'], 'question' => $cv['question'], 'answer' => 'Kulüp binasından.'], $A); check('cevapsız soru yöneticiye düşer ve öğrenilir', (int)$cv['asked'] === 2 && $sor('formayı nereden alırım')['answer'] === 'Kulüp binasından.' && call('GET', 'answers', [], [], $pT)[0] === 403 && handle('GET', 'answers', [], [], $B)['rows'] === [] && call('POST', 'ask', [], ['text' => 'idman'], $A)[0] === 403);
App::$config['weather_test'] = function () { $s = []; for ($i = -2; $i < 90; $i++) $s[] = ['time' => gmdate('Y-m-d\TH:00:00\Z', time() + $i * 3600), 'data' => ['instant' => ['details' => ['air_temperature' => 12.4, 'wind_speed' => 3]], 'next_1_hours' => ['summary' => ['symbol_code' => 'rain'], 'details' => ['precipitation_amount' => 5]]]]; return json_encode(['properties' => ['timeseries' => $s]]); };
q('UPDATE clubs SET city=? WHERE id=?', ['İzmir', $clubA]); $sp = (string)q('SELECT sport FROM club_groups WHERE id=?', [$vg])->fetchColumn(); q("UPDATE club_groups SET sport='football' WHERE id=?", [$vg]); $hv = weather_for(['club_id' => $clubA], [$tid[1]]); q('UPDATE club_groups SET sport=? WHERE id=?', [$sp, $vg]); check('açık sahada yağış uyarısı verilir', ($hv[$tid[1]]['severe'] ?? 0) === 1 && $hv[$tid[1]]['text'] === 'yağmurlu' && is_array(handle('GET', 'weather', [], [], $pT)['rows']));
App::$config['weather_test'] = fn() => null; q('UPDATE clubs SET city=? WHERE id=?', ['Van', $clubA]); check('hava kaynağı yanıt vermezse uygulama durmaz', handle('GET', 'weather', [], [], $pT)['rows'] === []);
$eksik = array_diff(q('SELECT DISTINCT action FROM audit_log')->fetchAll(PDO::FETCH_COLUMN), array_keys(HISTORY_LABELS)); check('yeni işlemlerin geçmişte adı var: ' . implode(',', $eksik), !$eksik); $temiz();

echo "Geçen: $pass\n";
if ($failures) { echo "KALAN (" . count($failures) . "):\n - " . implode("\n - ", $failures) . "\n"; exit(1); }
echo "Tüm testler geçti.\n";
