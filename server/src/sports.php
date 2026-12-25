<?php
declare(strict_types=1);
/**
 * Branş şablonları. Kulüp açılırken bir branş seçilir; uygulama mevki listesini,
 * terimleri ve görselleri buradan alır. Yeni branş eklemek için bu diziye satır eklenir.
 */
const SPORTS = [
    'football' => ['label' => 'Futbol', 'team' => true, 'jersey' => true, 'roster_label' => 'Kadro', 'event_label' => 'Maç', 'events_label' => 'Maçlar',
        'score_label' => 'Gol', 'player_score_label' => 'gol', 'score_detail_label' => '',
        'position_label' => 'Mevki', 'positions' => ['Kaleci', 'Defans', 'Orta saha', 'Forvet']],
    'basketball' => ['label' => 'Basketbol', 'team' => true, 'jersey' => true, 'roster_label' => 'Kadro', 'event_label' => 'Maç', 'events_label' => 'Maçlar',
        'score_label' => 'Sayı', 'player_score_label' => 'sayı', 'score_detail_label' => 'Çeyrek sonuçları (ör. 18-12, 20-15)',
        'position_label' => 'Mevki', 'positions' => ['Oyun kurucu', 'Şutör gard', 'Kısa forvet', 'Uzun forvet', 'Pivot']],
    'volleyball' => ['label' => 'Voleybol', 'team' => true, 'jersey' => true, 'roster_label' => 'Kadro', 'event_label' => 'Maç', 'events_label' => 'Maçlar',
        'score_label' => 'Set', 'player_score_label' => 'sayı', 'score_detail_label' => 'Set sonuçları (ör. 25-20, 22-25)',
        'position_label' => 'Mevki', 'positions' => ['Pasör', 'Pasör çaprazı', 'Smaçör', 'Orta oyuncu', 'Libero']],
    'swimming' => ['label' => 'Yüzme', 'team' => false, 'jersey' => false, 'roster_label' => 'Sporcular', 'event_label' => 'Yarış', 'events_label' => 'Yarışlar',
        'position_label' => 'Stil', 'positions' => ['Serbest', 'Sırtüstü', 'Kurbağalama', 'Kelebek', 'Karışık']],
    'tennis' => ['label' => 'Tenis', 'team' => false, 'jersey' => false, 'roster_label' => 'Sporcular', 'event_label' => 'Müsabaka', 'events_label' => 'Müsabakalar',
        'position_label' => 'Seviye', 'positions' => ['Başlangıç', 'Orta', 'İleri', 'Performans']],
    'individual' => ['label' => 'Diğer branş', 'team' => false, 'jersey' => false, 'roster_label' => 'Sporcular', 'event_label' => 'Müsabaka', 'events_label' => 'Müsabakalar',
        'position_label' => 'Kategori', 'positions' => []],
];
function sport_template(?string $key): array {
    $key = isset(SPORTS[(string)$key]) ? (string)$key : 'individual';
    return ['key' => $key] + SPORTS[$key];
}
