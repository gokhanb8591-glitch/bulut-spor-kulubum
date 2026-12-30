<?php
declare(strict_types=1);
/**
 * Branş şablonları. Kulüp açılırken bir branş seçilir; uygulama mevki listesini,
 * terimleri, saha çizimini ve branş renklerini buradan alır. Yeni branş eklemek için bu diziye satır eklenir.
 */
const SPORTS = [
    'football' => ['label' => 'Futbol', 'team' => true, 'jersey' => true, 'roster_label' => 'Kadro', 'event_label' => 'Maç', 'events_label' => 'Maçlar', 'venue_label' => 'Saha',
        'score_label' => 'Gol', 'player_score_label' => 'gol', 'score_detail_label' => '', 'position_label' => 'Mevki', 'positions' => ['Kaleci', 'Defans', 'Orta saha', 'Forvet'], 'colors' => ['#1B7A43', '#D7F26B']],
    'basketball' => ['label' => 'Basketbol', 'team' => true, 'jersey' => true, 'roster_label' => 'Kadro', 'event_label' => 'Maç', 'events_label' => 'Maçlar', 'venue_label' => 'Salon',
        'score_label' => 'Sayı', 'player_score_label' => 'sayı', 'score_detail_label' => 'Çeyrek sonuçları (ör. 18-12, 20-15)', 'position_label' => 'Mevki', 'positions' => ['Oyun kurucu', 'Şutör gard', 'Kısa forvet', 'Uzun forvet', 'Pivot'], 'colors' => ['#B8480B', '#FFD08A']],
    'volleyball' => ['label' => 'Voleybol', 'team' => true, 'jersey' => true, 'roster_label' => 'Kadro', 'event_label' => 'Maç', 'events_label' => 'Maçlar', 'venue_label' => 'Salon',
        'score_label' => 'Set', 'player_score_label' => 'sayı', 'score_detail_label' => 'Set sonuçları (ör. 25-20, 22-25)', 'position_label' => 'Mevki', 'positions' => ['Pasör', 'Pasör çaprazı', 'Smaçör', 'Orta oyuncu', 'Libero'], 'colors' => ['#1D57B0', '#FFD84D']],
    'handball' => ['label' => 'Hentbol', 'team' => true, 'jersey' => true, 'roster_label' => 'Kadro', 'event_label' => 'Maç', 'events_label' => 'Maçlar', 'venue_label' => 'Salon',
        'score_label' => 'Gol', 'player_score_label' => 'gol', 'score_detail_label' => 'İlk yarı sonucu (ör. 14-12)', 'position_label' => 'Mevki', 'positions' => ['Kaleci', 'Oyun kurucu', 'Sol kanat', 'Sağ kanat', 'Sol bek', 'Sağ bek', 'Pivot'], 'colors' => ['#7A3FA0', '#FFD84D']],
    'swimming' => ['label' => 'Yüzme', 'team' => false, 'jersey' => false, 'roster_label' => 'Sporcular', 'event_label' => 'Yarış', 'events_label' => 'Yarışlar', 'venue_label' => 'Havuz',
        'position_label' => 'Stil', 'positions' => ['Serbest', 'Sırtüstü', 'Kurbağalama', 'Kelebek', 'Karışık'], 'colors' => ['#0A7F8B', '#B9F3FA']],
    'tennis' => ['label' => 'Tenis', 'team' => false, 'jersey' => false, 'roster_label' => 'Sporcular', 'event_label' => 'Müsabaka', 'events_label' => 'Müsabakalar', 'venue_label' => 'Kort',
        'position_label' => 'Seviye', 'positions' => ['Başlangıç', 'Orta', 'İleri', 'Performans'], 'colors' => ['#A8481F', '#E3F56B']],
    'tabletennis' => ['label' => 'Masa tenisi', 'team' => false, 'jersey' => false, 'roster_label' => 'Sporcular', 'event_label' => 'Müsabaka', 'events_label' => 'Müsabakalar', 'venue_label' => 'Salon',
        'position_label' => 'Seviye', 'positions' => ['Başlangıç', 'Orta', 'İleri', 'Performans'], 'colors' => ['#14506B', '#FFB37A']],
    'badminton' => ['label' => 'Badminton', 'team' => false, 'jersey' => false, 'roster_label' => 'Sporcular', 'event_label' => 'Müsabaka', 'events_label' => 'Müsabakalar', 'venue_label' => 'Salon',
        'position_label' => 'Seviye', 'positions' => ['Başlangıç', 'Orta', 'İleri', 'Performans'], 'colors' => ['#2B7A4B', '#F4F0C2']],
    'taekwondo' => ['label' => 'Taekwondo', 'team' => false, 'jersey' => false, 'roster_label' => 'Sporcular', 'event_label' => 'Müsabaka', 'events_label' => 'Müsabakalar', 'venue_label' => 'Salon',
        'position_label' => 'Kuşak', 'positions' => ['Beyaz', 'Sarı', 'Yeşil', 'Mavi', 'Kırmızı', 'Siyah'], 'colors' => ['#B3202C', '#FFE1A8']],
    'karate' => ['label' => 'Karate', 'team' => false, 'jersey' => false, 'roster_label' => 'Sporcular', 'event_label' => 'Müsabaka', 'events_label' => 'Müsabakalar', 'venue_label' => 'Salon',
        'position_label' => 'Kuşak', 'positions' => ['Beyaz', 'Sarı', 'Turuncu', 'Yeşil', 'Mavi', 'Kahverengi', 'Siyah'], 'colors' => ['#8E1B26', '#FFD84D']],
    'judo' => ['label' => 'Judo', 'team' => false, 'jersey' => false, 'roster_label' => 'Sporcular', 'event_label' => 'Müsabaka', 'events_label' => 'Müsabakalar', 'venue_label' => 'Salon',
        'position_label' => 'Kuşak', 'positions' => ['Beyaz', 'Sarı', 'Turuncu', 'Yeşil', 'Mavi', 'Kahverengi', 'Siyah'], 'colors' => ['#234A9A', '#FFE45C']],
    'boxing' => ['label' => 'Boks ve kick boks', 'team' => false, 'jersey' => false, 'roster_label' => 'Sporcular', 'event_label' => 'Müsabaka', 'events_label' => 'Müsabakalar', 'venue_label' => 'Salon',
        'position_label' => 'Seviye', 'positions' => ['Başlangıç', 'Orta', 'İleri', 'Performans'], 'colors' => ['#9C1C1C', '#CFE4FF']],
    'wrestling' => ['label' => 'Güreş', 'team' => false, 'jersey' => false, 'roster_label' => 'Sporcular', 'event_label' => 'Müsabaka', 'events_label' => 'Müsabakalar', 'venue_label' => 'Salon',
        'position_label' => 'Stil', 'positions' => ['Serbest', 'Grekoromen'], 'colors' => ['#8A2D1C', '#FFD84D']],
    'gymnastics' => ['label' => 'Jimnastik', 'team' => false, 'jersey' => false, 'roster_label' => 'Sporcular', 'event_label' => 'Müsabaka', 'events_label' => 'Müsabakalar', 'venue_label' => 'Salon',
        'position_label' => 'Dal', 'positions' => ['Artistik', 'Ritmik', 'Trampolin', 'Aerobik'], 'colors' => ['#A8327A', '#FFD6EE']],
    'athletics' => ['label' => 'Atletizm', 'team' => false, 'jersey' => false, 'roster_label' => 'Sporcular', 'event_label' => 'Yarış', 'events_label' => 'Yarışlar', 'venue_label' => 'Pist',
        'position_label' => 'Dal', 'positions' => ['Kısa mesafe', 'Orta mesafe', 'Uzun mesafe', 'Atlama', 'Atma'], 'colors' => ['#B5401F', '#FFE1A8']],
    'archery' => ['label' => 'Okçuluk', 'team' => false, 'jersey' => false, 'roster_label' => 'Sporcular', 'event_label' => 'Müsabaka', 'events_label' => 'Müsabakalar', 'venue_label' => 'Atış alanı',
        'position_label' => 'Yay', 'positions' => ['Klasik yay', 'Makaralı yay', 'Geleneksel yay'], 'colors' => ['#1F5C8C', '#FFD84D']],
    'cycling' => ['label' => 'Bisiklet', 'team' => false, 'jersey' => false, 'roster_label' => 'Sporcular', 'event_label' => 'Yarış', 'events_label' => 'Yarışlar', 'venue_label' => 'Parkur',
        'position_label' => 'Dal', 'positions' => ['Yol', 'Dağ', 'Pist', 'BMX'], 'colors' => ['#2F6B1E', '#FFE45C']],
    'individual' => ['label' => 'Diğer branş', 'team' => false, 'jersey' => false, 'roster_label' => 'Sporcular', 'event_label' => 'Müsabaka', 'events_label' => 'Müsabakalar', 'venue_label' => 'Tesis',
        'position_label' => 'Kategori', 'positions' => [], 'colors' => ['#167BB2', '#CFEBFB']],
];
function sport_template(?string $key): array {
    $key = isset(SPORTS[(string)$key]) ? (string)$key : 'individual';
    return ['key' => $key] + SPORTS[$key];
}
