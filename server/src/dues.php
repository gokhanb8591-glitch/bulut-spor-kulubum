<?php
declare(strict_types=1);
// Aidat ve kasa. Tutarlar içeride kuruş, istek ve yanıtta lira (iki ondalık) olarak gider.
// Bütün para işlemleri yalnız yöneticiye açıktır; veli yalnız kendi çocuklarının aidatını okur.

function kurus(mixed $v, string $err = 'Geçerli bir tutar girin.', bool $zero = false): int {
    $s = str_replace([' ', ','], ['', '.'], trim((string)$v));
    if (!preg_match('/^\d{1,8}(\.\d{1,2})?$/', $s)) fail($err);
    [$l, $k] = array_pad(explode('.', $s), 2, '');
    $n = (int)$l * 100 + (int)str_pad($k, 2, '0');
    if ($n === 0 && !$zero) fail($err);
    return $n;
}
function lira(mixed $k): float { return round((int)$k / 100, 2); }
/** Boşlukları atar, denetim basamaklarını (mod 97) doğrular. Boş bırakılabilir. */
function iban_field(string $raw): string {
    $s = strtoupper(preg_replace('/\s+/', '', $raw) ?? ''); if ($s === '') return '';
    $err = 'IBAN hatalı. Baştan kontrol edin.';
    if (!preg_match('/^[A-Z]{2}\d{2}[A-Z0-9]{11,30}$/', $s) || (str_starts_with($s, 'TR') && !preg_match('/^TR\d{24}$/', $s))) fail($err);
    $mod = 0;
    foreach (str_split(substr($s, 4) . substr($s, 0, 4)) as $ch) foreach (str_split((string)(ctype_digit($ch) ? $ch : ord($ch) - 55)) as $d) $mod = ($mod * 10 + (int)$d) % 97;
    if ($mod !== 1) fail($err);
    return $s;
}
function period_field(array $d, string $key, ?string $default = null): string {
    $v = trim((string)($d[$key] ?? '')); if ($v === '' && $default !== null) return $default;
    if (!preg_match('/^20\d{2}-(0[1-9]|1[0-2])$/', $v)) fail('Geçerli bir ay seçin.');
    return $v;
}
function method_field(array $b): string { $m = (string)($b['method'] ?? 'cash'); if (!in_array($m, ['cash', 'transfer'], true)) fail('Ödeme yöntemi seçin.'); return $m; }
function past_date_field(array $b, string $key): string {
    $d = empty($b[$key]) ? date('Y-m-d') : date_field($b, $key);
    if ($d > date('Y-m-d')) fail('Tarih gelecekte olamaz.');
    return $d;
}
const PAID_SQL = '(SELECT COALESCE(SUM(p.amount_kurus),0) FROM dues_payments p WHERE p.club_id=c.club_id AND p.charge_id=c.id AND p.cancelled_at IS NULL)';

// ---- Tahakkuk --------------------------------------------------------------------

/**
 * Dönem için kime ne kadar yazılacağını hesaplar: muaflar çıkar, kardeşlerden ilki tam, diğerleri indirimli öder.
 * Kardeş başka branşta da olsa indirim uygulanır; yetkisi olmayan branşın sporcusuna aidat yazılmaz. $all değilse yalnız bakılan branş döner.
 */
function dues_plan(array $u, string $period, bool $all = false): array {
    $clubId = $u['club_id']; $args = [$period, $clubId, $period, $period]; $licensed = group_filter_sql($u, 'a.group_id', $args, true); $view = allowed_groups($u, $all ? null : $u['sport']);
    $club = q('SELECT dues_amount,sibling_discount FROM clubs WHERE id=?', [$clubId])->fetch();
    $base = (int)round((float)$club['dues_amount'] * 100); $pct = (int)$club['sibling_discount'];
    $rows = q('SELECT a.id,a.group_id,a.parent_user_id,a.parent2_user_id,a.dues_kurus,(SELECT COUNT(*) FROM dues_charges c WHERE c.club_id=a.club_id AND c.athlete_id=a.id AND c.period=?) has_charge
               FROM athletes a WHERE a.club_id=? AND a.is_active=1 AND a.deleted_at IS NULL
               AND NOT EXISTS(SELECT 1 FROM dues_exemptions e WHERE e.club_id=a.club_id AND e.athlete_id=a.id AND e.from_period<=? AND (e.to_period IS NULL OR e.to_period>=?))' . $licensed . '
               ORDER BY a.birth_date,a.id', $args)->fetchAll();
    $seen = []; $plan = [];
    foreach ($rows as $a) {
        $amount = $a['dues_kurus'] === null ? $base : (int)$a['dues_kurus'];
        if ($amount <= 0) continue;
        $discount = 0;
        // Velilerinden biri ortaksa kardeştir.
        $veli = array_filter([$a['parent_user_id'], $a['parent2_user_id']]);
        if (array_intersect_key($seen, array_flip($veli))) $discount = (int)round($amount * $pct / 100);
        foreach ($veli as $v) $seen[$v] = true;
        if ($amount - $discount <= 0 || (int)$a['has_charge'] || !in_array((int)$a['group_id'], $view, true)) continue;
        $plan[] = ['athlete_id' => (int)$a['id'], 'parent' => $a['parent_user_id'], 'amount' => $amount - $discount, 'discount' => $discount];
    }
    return $plan;
}
function dues_generate(array $u, string $period, bool $all = false): int {
    $day = (int)q('SELECT dues_day FROM clubs WHERE id=?', [$u['club_id']])->fetchColumn();
    $due = $period . '-' . str_pad((string)$day, 2, '0', STR_PAD_LEFT);
    return tx(function () use ($u, $period, $due, $all) {
        // Aynı anda iki istek gelirse ikincisi bekler ve yazılanları görür.
        if (App::$pdo->getAttribute(PDO::ATTR_DRIVER_NAME) === 'mysql') q('SELECT id FROM clubs WHERE id=? FOR UPDATE', [$u['club_id']]);
        $plan = dues_plan($u, $period, $all);
        foreach ($plan as $p) q('INSERT INTO dues_charges(club_id,athlete_id,period,amount_kurus,discount_kurus,due_date,created_at) VALUES(?,?,?,?,?,?,?)',
            [$u['club_id'], $p['athlete_id'], $period, $p['amount'], $p['discount'], $due, now()]);
        if ($plan) {
            notify($u, array_filter(array_column($plan, 'parent')), 'dues', tr_period($period) . ' aidatı oluştu', 'Son ödeme günü: ' . tr_date($due));
            audit($u, 'dues.generate', 'dues', null, ['period' => $period, 'count' => count($plan)]);
        }
        return count($plan);
    });
}
/** Kulüp ayarında açıksa içinde bulunulan ayın aidatını yönetici uygulamayı açınca kendiliğinden yazar. */
function dues_auto(array $u): void {
    if ($u['role'] === 'admin' && (int)q('SELECT dues_auto FROM clubs WHERE id=?', [$u['club_id']])->fetchColumn() && dues_plan($u, date('Y-m'), true)) dues_generate($u, date('Y-m'), true);
}
function r_dues_generate(array $u, array $b): array {
    need_role($u, 'admin'); $period = period_field($b, 'period');
    if ($period > date('Y-m', strtotime('first day of next month'))) fail('En fazla bir sonraki ayın aidatı oluşturulabilir.');
    $n = dues_generate($u, $period);
    if (!$n && !q('SELECT 1 FROM dues_charges WHERE club_id=? AND period=?', [$u['club_id'], $period])->fetchColumn()) fail('Aidat yazılacak sporcu yok. Kulüp ayarlarından aylık aidat tutarını girin.');
    return ['created' => $n];
}

// ---- Listeler ---------------------------------------------------------------------

function charge_out(array $c): array {
    $left = (int)$c['amount_kurus'] - (int)$c['paid'];
    return ['id' => (int)$c['id'], 'athlete_id' => (int)$c['athlete_id'], 'period' => $c['period'], 'due_date' => $c['due_date'], 'note' => $c['note'],
        'amount' => lira($c['amount_kurus']), 'discount' => lira($c['discount_kurus']), 'paid' => lira($c['paid']), 'remaining' => lira($left),
        'status' => $left <= 0 ? 'paid' : ($c['due_date'] < date('Y-m-d') ? 'overdue' : ((int)$c['paid'] > 0 ? 'partial' : 'open'))]
        + array_intersect_key($c, array_flip(['full_name', 'group_name', 'jersey_no', 'guardian_phone', 'photo_v']));
}
/** Bir ayın aidat listesi ve özeti. */
function r_dues(array $u, array $qy): array {
    need_role($u, 'admin'); dues_auto($u);
    $period = period_field($qy, 'period', date('Y-m')); $args = [$u['club_id'], $period]; $view = group_filter_sql($u, 'a.group_id', $args);
    $rows = q('SELECT c.*,' . PAID_SQL . ' paid,a.full_name,a.jersey_no,a.guardian_phone,a.photo_path,g.name group_name FROM dues_charges c
               JOIN athletes a ON a.club_id=c.club_id AND a.id=c.athlete_id JOIN club_groups g ON g.club_id=a.club_id AND g.id=a.group_id
               WHERE c.club_id=? AND c.period=?' . $view . ' ORDER BY a.full_name,a.id', $args)->fetchAll();
    $sum = ['total' => 0, 'paid' => 0, 'paid_count' => 0, 'count' => count($rows)];
    foreach ($rows as &$r) {
        $sum['total'] += (int)$r['amount_kurus']; $sum['paid'] += (int)$r['paid']; if ((int)$r['paid'] >= (int)$r['amount_kurus']) $sum['paid_count']++;
        $r['photo_v'] = photo_version($r['photo_path']); $r = charge_out($r);
    }
    $args = [$u['club_id'], date('Y-m-d')]; $view = group_filter_sql($u, 'a.group_id', $args);
    $debt = q('SELECT COALESCE(SUM(x.k),0) FROM (SELECT c.amount_kurus-' . PAID_SQL . ' k FROM dues_charges c JOIN athletes a ON a.club_id=c.club_id AND a.id=c.athlete_id WHERE c.club_id=? AND c.due_date<?' . $view . ') x WHERE x.k>0', $args)->fetchColumn(); $args = [$u['club_id']]; $view = group_filter_sql($u, 'a.group_id', $args);
    return ['period' => $period, 'rows' => $rows, 'missing' => count(dues_plan($u, $period)), 'over_limit' => dues_over_limit($u), 'at_risk' => dues_at_risk($u),
        'protected' => q('SELECT a.id,a.full_name,g.name group_name FROM athletes a JOIN club_groups g ON g.club_id=a.club_id AND g.id=a.group_id WHERE a.club_id=? AND a.no_passive=1 AND a.deleted_at IS NULL' . $view . ' ORDER BY a.full_name', $args)->fetchAll(),
        'summary' => ['total' => lira($sum['total']), 'paid' => lira($sum['paid']), 'remaining' => lira($sum['total'] - $sum['paid']), 'paid_count' => $sum['paid_count'], 'count' => $sum['count'], 'overdue_total' => lira($debt)]];
}
/**
 * Günü geçmiş borcu olan aktif sporcular ve borcun kaç gündür beklediği. Yeniden aktif edilen sporcuda gün sayısı o tarihten başlar.
 * $all ise yetkili bütün branşlar.
 */
function overdue_athletes(array $u, bool $all = false): array {
    $args = [$u['club_id'], date('Y-m-d')]; $view = group_filter_sql($u, 'a.group_id', $args, $all);
    $rows = q('SELECT a.id,a.full_name,a.no_passive,a.passive_grace,a.jersey_no,a.photo_path,g.name group_name,MIN(c.due_date) oldest,COUNT(*) months,SUM(c.amount_kurus-' . PAID_SQL . ') debt FROM dues_charges c JOIN athletes a ON a.club_id=c.club_id AND a.id=c.athlete_id
               JOIN club_groups g ON g.club_id=a.club_id AND g.id=a.group_id
               WHERE c.club_id=? AND a.is_active=1 AND a.deleted_at IS NULL AND c.due_date<? AND c.amount_kurus>' . PAID_SQL . $view . ' GROUP BY a.id,a.full_name,a.no_passive,a.passive_grace,a.jersey_no,a.photo_path,g.name ORDER BY oldest,a.full_name', $args)->fetchAll();
    foreach ($rows as &$r) {
        $r['debt'] = lira($r['debt']); $r['photo_v'] = photo_version($r['photo_path']);
        $r['counted_from'] = max($r['oldest'], (string)$r['passive_grace']); $r['overdue_days'] = (int)round((strtotime(date('Y-m-d')) - strtotime($r['counted_from'])) / 86400);
        unset($r['photo_path'], $r['passive_grace']);
    }
    return $rows;
}
/**
 * Borç ödenmezse pasif sınırına ulaşacakları günle birlikte borçlu sporcular.
 * "Pasife düşmesin" işaretli sporcular listede no_passive=1 ile gelir, pasife alınamaz.
 */
function dues_at_risk(array $u, bool $all = false): array {
    $days = passive_days($u['club_id']); if ($days <= 0) return [];
    $rows = overdue_athletes($u, $all);
    foreach ($rows as &$r) { $r['passive_on'] = date('Y-m-d', strtotime($r['counted_from'] . ' +' . ($days + 1) . ' days')); $r['over'] = $r['passive_on'] <= date('Y-m-d') ? 1 : 0; }
    return $rows;
}
/** Gün sınırını aşanlar. */
function dues_over_limit(array $u, bool $all = false): array { return array_values(array_filter(dues_at_risk($u, $all), fn($r) => $r['over'] && !(int)$r['no_passive'])); }
/** "Pasife düşmesin" işaretini koyar ya da kaldırır; borcu değiştirmez. */
function r_dues_no_passive(array $u, array $b): array {
    need_role($u, 'admin'); $a = athlete_row($u, (int)($b['athlete_id'] ?? 0)); $on = empty($b['value']) ? 0 : 1;
    q('UPDATE athletes SET no_passive=? WHERE club_id=? AND id=?', [$on, $u['club_id'], $a['id']]);
    audit($u, 'dues.no_passive', 'athlete', (int)$a['id'], ['value' => $on]);
    return ['no_passive' => $on];
}
function r_dues_passivate(array $u, array $b): array {
    need_role($u, 'admin');
    $allowed = array_map('intval', array_column(dues_over_limit($u), 'id'));
    $ids = array_values(array_intersect(array_map('intval', (array)($b['athlete_ids'] ?? [])), $allowed));
    if (!$ids) fail('Pasife alınacak sporcu seçin.');
    foreach ($ids as $id) { athlete_set_active($u['club_id'], $id, false, 'debt'); audit($u, 'athlete.passive_debt', 'athlete', $id); }
    return ['count' => count($ids)];
}
/** Bir sporcunun aidat dökümü: yönetici ya da sporcunun velisi. */
function r_dues_athlete(array $u, array $qy): array {
    need_role($u, 'admin', 'parent');
    $a = athlete_for($u, (int)($qy['athlete_id'] ?? 0));
    $charges = array_map('charge_out', q('SELECT c.*,' . PAID_SQL . ' paid FROM dues_charges c WHERE c.club_id=? AND c.athlete_id=? ORDER BY c.period DESC', [$u['club_id'], $a['id']])->fetchAll());
    $pay = q('SELECT p.id,p.charge_id,c.period,p.amount_kurus,p.method,p.paid_on,p.note FROM dues_payments p JOIN dues_charges c ON c.club_id=p.club_id AND c.id=p.charge_id
              WHERE p.club_id=? AND c.athlete_id=? AND p.cancelled_at IS NULL ORDER BY p.paid_on DESC,p.id DESC', [$u['club_id'], $a['id']])->fetchAll();
    foreach ($pay as &$p) { $p['amount'] = lira($p['amount_kurus']); unset($p['amount_kurus']); if ($u['role'] !== 'admin') unset($p['note']); }
    if ($u['role'] !== 'admin') foreach ($charges as &$c) unset($c['note']);
    return ['athlete' => ['id' => (int)$a['id'], 'full_name' => $a['full_name'], 'custom_amount' => $a['dues_kurus'] === null ? null : lira($a['dues_kurus'])] + ($u['role'] === 'admin' ? ['no_passive' => (int)$a['no_passive']] : []),
        'charges' => $charges, 'payments' => $pay, 'debt' => round(array_sum(array_map(fn($c) => max(0, $c['remaining']), $charges)), 2),
        'exemptions' => q('SELECT id,from_period,to_period' . ($u['role'] === 'admin' ? ',reason' : '') . ' FROM dues_exemptions WHERE club_id=? AND athlete_id=? ORDER BY from_period DESC', [$u['club_id'], $a['id']])->fetchAll()];
}

// ---- Tahsilat ----------------------------------------------------------------------

function charge_lock(array $u, int $id): array {
    $lock = App::$pdo->getAttribute(PDO::ATTR_DRIVER_NAME) === 'mysql' ? ' FOR UPDATE' : '';
    $a = q('SELECT athlete_id FROM dues_charges WHERE club_id=? AND id=?' . $lock, [$u['club_id'], $id])->fetchColumn();
    if (!$a) fail(Msg::NOT_FOUND, 404);
    athlete_row($u, (int)$a);
    return q('SELECT c.*,' . PAID_SQL . ' paid FROM dues_charges c WHERE c.club_id=? AND c.id=?' . $lock, [$u['club_id'], $id])->fetch();
}
function r_dues_pay(array $u, array $b): array {
    need_role($u, 'admin');
    $amount = kurus($b['amount'] ?? ''); $method = method_field($b); $on = past_date_field($b, 'paid_on'); $note = str_field($b, 'note', 255, false);
    return tx(function () use ($u, $b, $amount, $method, $on, $note) {
        $c = charge_lock($u, (int)($b['charge_id'] ?? 0)); $left = (int)$c['amount_kurus'] - (int)$c['paid'];
        if ($left <= 0) fail('Bu aidat zaten ödenmiş.', 409);
        if ($amount > $left) fail('Tutar kalan borçtan (' . number_format($left / 100, 2, ',', '.') . ') fazla olamaz.');
        q('INSERT INTO dues_payments(club_id,charge_id,amount_kurus,method,paid_on,note,created_by,created_at) VALUES(?,?,?,?,?,?,?,?)', [$u['club_id'], $c['id'], $amount, $method, $on, $note, $u['id'], now()]);
        $id = (int)App::$pdo->lastInsertId();
        audit($u, 'dues.pay', 'payment', $id, ['amount' => $amount]);
        $a = club_row($u, 'athletes', (int)$c['athlete_id']);
        notify($u, [$a['parent_user_id'], $a['parent2_user_id']], 'payment', 'Ödemeniz alındı', "{$a['full_name']} · " . tr_period($c['period']) . ' · ' . number_format($amount / 100, 2, ',', '.'), (int)$a['id']);
        return ['id' => $id, 'remaining' => lira($left - $amount)];
    });
}
/** Bir sporcunun seçilen aylarının kalan borcunu tek seferde tahsil eder. Biri alınamazsa hiçbiri yazılmaz. */
function r_dues_pay_many(array $u, array $b): array {
    need_role($u, 'admin'); $ids = array_values(array_unique(array_map('intval', (array)($b['charge_ids'] ?? [])))); sort($ids);
    if (!$ids || count($ids) > 36) fail('Tahsil edilecek ayları seçin.');
    $method = method_field($b); $on = past_date_field($b, 'paid_on'); $note = str_field($b, 'note', 255, false);
    return tx(function () use ($u, $ids, $method, $on, $note) {
        $sum = 0; $periods = []; $athlete = null;
        foreach ($ids as $id) {
            $c = charge_lock($u, $id); $left = (int)$c['amount_kurus'] - (int)$c['paid'];
            if ($athlete !== null && $athlete !== (int)$c['athlete_id']) fail('Aylar aynı sporcuya ait olmalı.');
            $athlete = (int)$c['athlete_id'];
            if ($left <= 0) fail(tr_period($c['period']) . ' aidatı zaten ödenmiş.', 409);
            q('INSERT INTO dues_payments(club_id,charge_id,amount_kurus,method,paid_on,note,created_by,created_at) VALUES(?,?,?,?,?,?,?,?)', [$u['club_id'], $id, $left, $method, $on, $note, $u['id'], now()]);
            audit($u, 'dues.pay', 'payment', (int)App::$pdo->lastInsertId(), ['amount' => $left]);
            $sum += $left; $periods[] = $c['period'];
        }
        sort($periods); $a = club_row($u, 'athletes', $athlete);
        notify($u, [$a['parent_user_id'], $a['parent2_user_id']], 'payment', 'Ödemeniz alındı', "{$a['full_name']} · " . implode(', ', array_map('tr_period', $periods)) . ' · ' . number_format($sum / 100, 2, ',', '.'), $athlete);
        return ['count' => count($ids), 'amount' => lira($sum)];
    });
}
/** Yanlış girilen tahsilat silinmez, iptal edilir; kayıt izi kalır. */
function r_dues_pay_cancel(array $u, array $b): array {
    need_role($u, 'admin'); $p = club_row($u, 'dues_payments', (int)($b['id'] ?? 0));
    if ($p['cancelled_at']) fail('Bu tahsilat zaten iptal edilmiş.');
    q('UPDATE dues_payments SET cancelled_at=?,cancelled_by=? WHERE club_id=? AND id=? AND cancelled_at IS NULL', [now(), $u['id'], $u['club_id'], $p['id']]);
    audit($u, 'dues.pay_cancel', 'payment', (int)$p['id']);
    return ['ok' => true];
}
/** Tek ayın tutarını değiştirir. Sıfır tutar o ayı ücretsiz yapar. */
function r_dues_charge(array $u, array $b): array {
    need_role($u, 'admin'); $amount = kurus($b['amount'] ?? '', 'Geçerli bir tutar girin.', true); $note = str_field($b, 'note', 255, false);
    return tx(function () use ($u, $b, $amount, $note) {
        $c = charge_lock($u, (int)($b['id'] ?? 0));
        if ($amount < (int)$c['paid']) fail('Tutar, ödenen tutardan az olamaz.');
        q('UPDATE dues_charges SET amount_kurus=?,note=? WHERE club_id=? AND id=?', [$amount, $note, $u['club_id'], $c['id']]);
        audit($u, 'dues.charge', 'charge', (int)$c['id'], ['old' => (int)$c['amount_kurus'], 'new' => $amount]);
        return ['ok' => true];
    });
}
/** Ödenmemiş aidatların velilerine uygulama içi hatırlatma gönderir; aynı gün ikinci kez göndermez. */
function r_dues_remind(array $u, array $b): array {
    need_role($u, 'admin'); $period = period_field($b, 'period', date('Y-m'));
    $args = [$u['club_id'], $period]; $view = group_filter_sql($u, 'a.group_id', $args);
    $rows = q('SELECT a.parent_user_id,a.parent2_user_id,a.id,a.full_name,c.due_date,c.amount_kurus-' . PAID_SQL . ' k FROM dues_charges c JOIN athletes a ON a.club_id=c.club_id AND a.id=c.athlete_id
               WHERE c.club_id=? AND c.period=? AND (a.parent_user_id IS NOT NULL OR a.parent2_user_id IS NOT NULL) AND a.deleted_at IS NULL AND c.amount_kurus>' . PAID_SQL . $view, $args)->fetchAll();
    $n = 0;
    foreach ($rows as $r) { $yeni = false; foreach (array_filter([$r['parent_user_id'], $r['parent2_user_id']]) as $veli) {
        if (q("SELECT 1 FROM notifications WHERE club_id=? AND user_id=? AND kind='remind' AND ref_id=? AND created_at>=?", [$u['club_id'], $veli, $r['id'], date('Y-m-d 00:00:00')])->fetchColumn()) continue;
        notify($u, [$veli], 'remind', 'Aidat hatırlatması', "{$r['full_name']} · " . tr_period($period) . ' · kalan ' . number_format($r['k'] / 100, 2, ',', '.'), (int)$r['id']); $yeni = true;
    } if ($yeni) { $n++; remind_log($u, $r + ['days' => (int)round((strtotime(date('Y-m-d')) - strtotime($r['due_date'])) / 86400)], 'app'); } }
    return ['count' => $n];
}

// ---- Muafiyet ve özel tutar ----------------------------------------------------------

function r_exemptions(array $u): array {
    need_role($u, 'admin'); $args = [date('Y-m'), $u['club_id']]; $view = group_filter_sql($u, 'a.group_id', $args);
    return ['rows' => q('SELECT e.id,e.athlete_id,a.full_name,g.name group_name,e.from_period,e.to_period,e.reason,CASE WHEN e.to_period IS NOT NULL AND e.to_period<? THEN 0 ELSE 1 END is_active
                         FROM dues_exemptions e JOIN athletes a ON a.club_id=e.club_id AND a.id=e.athlete_id JOIN club_groups g ON g.club_id=a.club_id AND g.id=a.group_id
                         WHERE e.club_id=? AND a.deleted_at IS NULL' . $view . ' ORDER BY is_active DESC,a.full_name', $args)->fetchAll()];
}
/** Muafiyet ekler; aralıktaki hiç ödeme alınmamış aidatları kaldırır, ödeme alınmış olana dokunmaz. */
function r_exemption_save(array $u, array $b): array {
    need_role($u, 'admin'); $a = athlete_row($u, (int)($b['athlete_id'] ?? 0));
    $from = period_field($b, 'from_period', date('Y-m')); $to = empty($b['to_period']) ? null : period_field($b, 'to_period');
    if ($to !== null && $to < $from) fail('Bitiş ayı başlangıçtan önce olamaz.');
    $reason = str_field($b, 'reason', 255, false);
    return tx(function () use ($u, $a, $from, $to, $reason) {
        q('INSERT INTO dues_exemptions(club_id,athlete_id,from_period,to_period,reason,created_by,created_at) VALUES(?,?,?,?,?,?,?)', [$u['club_id'], $a['id'], $from, $to, $reason, $u['id'], now()]);
        $id = (int)App::$pdo->lastInsertId();
        $ids = q('SELECT c.id FROM dues_charges c WHERE c.club_id=? AND c.athlete_id=? AND c.period>=? AND c.period<=? AND NOT EXISTS(SELECT 1 FROM dues_payments p WHERE p.club_id=c.club_id AND p.charge_id=c.id)',
                 [$u['club_id'], $a['id'], $from, $to ?? '9999-12'])->fetchAll(PDO::FETCH_COLUMN);
        foreach ($ids as $cid) q('DELETE FROM dues_charges WHERE club_id=? AND id=?', [$u['club_id'], $cid]);
        audit($u, 'exemption.save', 'athlete', (int)$a['id'], ['from' => $from, 'to' => $to, 'removed' => count($ids)]);
        return ['id' => $id, 'removed' => count($ids)];
    });
}
function r_exemption_delete(array $u, array $b): array {
    need_role($u, 'admin'); $e = club_row($u, 'dues_exemptions', (int)($b['id'] ?? 0));
    q('DELETE FROM dues_exemptions WHERE club_id=? AND id=?', [$u['club_id'], $e['id']]);
    audit($u, 'exemption.delete', 'athlete', (int)$e['athlete_id']);
    return ['ok' => true];
}
/** Sporcuya özel aylık tutar; boş bırakılırsa kulüp tutarına döner. Yazılmış ayları değiştirmez. */
function r_dues_custom(array $u, array $b): array {
    need_role($u, 'admin'); $a = athlete_row($u, (int)($b['athlete_id'] ?? 0));
    $k = trim((string)($b['amount'] ?? '')) === '' ? null : kurus($b['amount'], 'Geçerli bir tutar girin.', true);
    q('UPDATE athletes SET dues_kurus=? WHERE club_id=? AND id=?', [$k, $u['club_id'], $a['id']]);
    audit($u, 'dues.custom', 'athlete', (int)$a['id'], ['amount' => $k]);
    return ['ok' => true];
}

// ---- Kasa --------------------------------------------------------------------------

function cash_sum(array $u, string $sql, array $args): int { return (int)q($sql, array_merge([$u['club_id']], $args))->fetchColumn(); }
function r_cash(array $u, array $qy): array {
    need_role($u, 'admin'); $period = period_field($qy, 'period', date('Y-m'));
    $from = "$period-01"; $to = date('Y-m-t', strtotime($from));
    $rows = q("SELECT * FROM (
        SELECT p.id,'dues' source,'in' direction,'Aidat' category,p.amount_kurus,p.method,p.paid_on entry_date,a.full_name note,p.created_at FROM dues_payments p
          JOIN dues_charges c ON c.club_id=p.club_id AND c.id=p.charge_id JOIN athletes a ON a.club_id=c.club_id AND a.id=c.athlete_id WHERE p.club_id=? AND p.cancelled_at IS NULL AND p.paid_on BETWEEN ? AND ?
        UNION ALL
        SELECT e.id,'entry',e.direction,e.category,e.amount_kurus,e.method,e.entry_date,e.note,e.created_at FROM cash_entries e WHERE e.club_id=? AND e.cancelled_at IS NULL AND e.entry_date BETWEEN ? AND ?
        ) x ORDER BY entry_date DESC,created_at DESC,id DESC", [$u['club_id'], $from, $to, $u['club_id'], $from, $to])->fetchAll();
    $s = ['dues' => 0, 'other_in' => 0, 'out' => 0];
    foreach ($rows as &$r) { $s[$r['source'] === 'dues' ? 'dues' : ($r['direction'] === 'in' ? 'other_in' : 'out')] += (int)$r['amount_kurus']; $r['amount'] = lira($r['amount_kurus']); unset($r['amount_kurus'], $r['created_at']); }
    $bal = [];
    foreach (['cash', 'transfer'] as $m) $bal[$m] = lira(cash_sum($u, 'SELECT COALESCE(SUM(amount_kurus),0) FROM dues_payments WHERE club_id=? AND cancelled_at IS NULL AND method=?', [$m])
        + cash_sum($u, "SELECT COALESCE(SUM(CASE WHEN direction='in' THEN amount_kurus ELSE -amount_kurus END),0) FROM cash_entries WHERE club_id=? AND cancelled_at IS NULL AND method=?", [$m]));
    // Son altı ayın gelir ve gideri
    $trend = [];
    for ($i = 5; $i >= 0; $i--) {
        $f = date('Y-m-01', strtotime("$from -$i months")); $t = date('Y-m-t', strtotime($f));
        $trend[] = ['period' => substr($f, 0, 7),
            'in' => lira(cash_sum($u, 'SELECT COALESCE(SUM(amount_kurus),0) FROM dues_payments WHERE club_id=? AND cancelled_at IS NULL AND paid_on BETWEEN ? AND ?', [$f, $t]) + cash_sum($u, "SELECT COALESCE(SUM(amount_kurus),0) FROM cash_entries WHERE club_id=? AND direction='in' AND cancelled_at IS NULL AND entry_date BETWEEN ? AND ?", [$f, $t])),
            'out' => lira(cash_sum($u, "SELECT COALESCE(SUM(amount_kurus),0) FROM cash_entries WHERE club_id=? AND direction='out' AND cancelled_at IS NULL AND entry_date BETWEEN ? AND ?", [$f, $t]))];
    }
    return ['period' => $period, 'rows' => $rows, 'trend' => $trend, 'balance' => $bal + ['total' => round($bal['cash'] + $bal['transfer'], 2)],
        'summary' => ['dues' => lira($s['dues']), 'other_in' => lira($s['other_in']), 'out' => lira($s['out']), 'net' => lira($s['dues'] + $s['other_in'] - $s['out'])]];
}
function r_cash_save(array $u, array $b): array {
    need_role($u, 'admin'); $dir = (string)($b['direction'] ?? ''); if (!in_array($dir, ['in', 'out'], true)) fail('Gelir ya da gider seçin.');
    $cat = str_field($b, 'category', 60, false); if ($cat === '') fail('Tür zorunlu.');
    q('INSERT INTO cash_entries(club_id,direction,category,amount_kurus,method,entry_date,note,created_by,created_at) VALUES(?,?,?,?,?,?,?,?,?)',
      [$u['club_id'], $dir, $cat, kurus($b['amount'] ?? ''), method_field($b), past_date_field($b, 'entry_date'), str_field($b, 'note', 255, false), $u['id'], now()]);
    $id = (int)App::$pdo->lastInsertId(); audit($u, 'cash.save', 'cash', $id);
    return ['id' => $id];
}
function r_cash_cancel(array $u, array $b): array {
    need_role($u, 'admin'); $e = club_row($u, 'cash_entries', (int)($b['id'] ?? 0));
    q('UPDATE cash_entries SET cancelled_at=?,cancelled_by=? WHERE club_id=? AND id=? AND cancelled_at IS NULL', [now(), $u['id'], $u['club_id'], $e['id']]);
    audit($u, 'cash.cancel', 'cash', (int)$e['id']);
    return ['ok' => true];
}
