/// Arayüzdeki bütün Türkçe metinler bu dosyadadır.
class M {
  // Genel
  static const kaydet = 'Kaydet';
  static const vazgec = 'Vazgeç';
  static const tamam = 'Tamam';
  static const yenile = 'Yenile';
  static const ekle = 'Ekle';
  static const sec = 'Seçin';
  static const evet = 'Evet';
  static const kayitYok = 'Kayıt yok.';
  static const zorunlu = 'Bu alan zorunlu.';
  static const kaydedildi = 'Kaydedildi.';
  static const aktif = 'Aktif';
  static const pasif = 'Pasif';
  static const hepsi = 'Tümü';
  // Bağlantı
  static const zamanAsimi = 'Bağlantı zaman aşımına uğradı. Tekrar deneyin.';
  static const internetYok = 'İnternet bağlantınızı kontrol edin.';
  static const gecersizYanit = 'Sunucudan geçerli yanıt alınamadı.';
  static const islemOlmadi = 'İşlem tamamlanamadı.';
  static const sunucuYok = 'Sunucu adresi ayarlanmamış. Giriş ekranından girin.';
  static const guvenliAdres = 'Sunucu adresi https:// ile başlamalı.';
  // Giriş
  static const kulupKodu = 'Kulüp kodu';
  static const telefon = 'Telefon';
  static const sifre = 'Şifre';
  static const girisYap = 'Giriş Yap';
  static const sunucuAdresi = 'Sunucu adresi';
  static const sunucuAyari = 'Sunucu ayarı';
  static const cikis = 'Çıkış Yap';
  static const sifreDegistir = 'Şifre Değiştir';
  static const mevcutSifre = 'Mevcut şifre';
  static const yeniSifre = 'Yeni şifre (en az 8 karakter)';
  static const sifreDegisti = 'Şifreniz değişti.';
  // Roller
  static const roller = {'admin': 'Yönetici', 'coach': 'Hoca', 'parent': 'Veli', 'athlete': 'Sporcu'};
  // Menü
  static const yoklama = 'İdmanlar ve Yoklama';
  static const duzeltmeler = 'Düzeltme İstekleri';
  static const sporcular = 'Sporcular';
  static const uyeler = 'Üyeler ve Roller';
  static const gruplar = 'Gruplar';
  static const sahalar = 'Sahalar';
  static const idmanSaatleri = 'İdman Saatleri';
  static const kulupAyarlari = 'Kulüp Ayarları';
  static const cocuklarim = 'Çocuklarım';
  // Yeni görünüm
  static const anaSayfa = 'Ana sayfa';
  static const yoklamaKisa = 'Yoklama';
  static const kadro = 'Kadro';
  static const daha = 'Daha';
  static const merhaba = 'Merhaba';
  static const sporcu = 'sporcu';
  static const aylikKatilim = 'aylık katılım';
  static const bugunIdman = 'bugünkü idman';
  static const bekleyenIstek = 'bekleyen istek';
  static const bugunkuIdmanlar = 'Bugünkü idmanlar';
  static const bugunIdmanYok = 'Bugün idman yok.';
  static const yoklamaBekliyor = 'Yoklama bekliyor';
  static const katilim = 'katılım';
  static const formaNo = 'Forma numarası';
  static const fotoDegistir = 'Fotoğraf Yükle';
  static const kameradan = 'Kamerayla çek';
  static const galeriden = 'Galeriden seç';
  static const fotoYuklendi = 'Fotoğraf yüklendi.';
  static const duzenle = 'Düzenle';
  static const sporcuEkle = 'Sporcu';
  static const grupYok = 'Önce bir grup ekleyin.';
  static const bilgiler = 'Bilgiler';
  static const yonetim = 'Yönetim';
  static const hesap = 'Hesap';
  static const yas = 'yaş';
  // Kulüp
  static const kulupAdi = 'Kulüp adı';
  static const brans = 'Branş';
  static const anaRenk = 'Ana renk (#RRGGBB)';
  static const ikinciRenk = 'İkinci renk (#RRGGBB)';
  static const paraBirimi = 'Para birimi (ör. TRY)';
  static const aidatTutari = 'Aylık aidat tutarı';
  static const odemeGunu = 'Ödeme günü (1-28)';
  static const pasifGun = 'Borçtan pasife düşürme (gün, 0 = kapalı)';
  // Grup, saha, saat
  static const grupAdi = 'Grup adı';
  static const dogumYiliIlk = 'Doğum yılı (ilk)';
  static const dogumYiliSon = 'Doğum yılı (son)';
  static const sahaAdi = 'Saha adı';
  static const grup = 'Grup';
  static const saha = 'Saha';
  static const gun = 'Gün';
  static const baslangic = 'Başlangıç saati';
  static const sure = 'Süre (dakika)';
  static const gunler = {'1': 'Pazartesi', '2': 'Salı', '3': 'Çarşamba', '4': 'Perşembe', '5': 'Cuma', '6': 'Cumartesi', '7': 'Pazar'};
  static const silinsinMi = 'Bu kayıt silinsin mi?';
  static const sil = 'Sil';
  // Üyeler
  static const adSoyad = 'Ad soyad';
  static const rol = 'Rol';
  static const yetkiliGruplar = 'Yetkili gruplar (hoca için)';
  static const ilkSifre = 'İlk şifre (boşsa otomatik üretilir)';
  static const geciciSifre = 'Geçici şifre';
  static const sifreyiIlet = 'Bu şifreyi üyeye iletin. Bir daha gösterilmez.';
  static const sifreSifirla = 'Şifreyi Sıfırla';
  static const durum = 'Durum';
  // Sporcu
  static const dogumTarihi = 'Doğum tarihi';
  static const veliAdi = 'Veli adı';
  static const veliTelefonu = 'Veli telefonu';
  static const veliHesabiAcildi = 'Veli hesabı açıldı';
  static const yoklamaGecmisi = 'Yoklama Geçmişi';
  // İdman ve yoklama
  static const idmanEkle = 'İdman Ekle';
  static const tarih = 'Tarih';
  static const saatlerdenUret = 'İdman saatlerinden 4 hafta üret';
  static const uretildi = 'idman oluşturuldu.';
  static const idmanDurumlari = {'scheduled': 'Planlandı', 'completed': 'Tamamlandı', 'approved': 'Onaylandı', 'cancelled': 'İptal'};
  static const yoklamaDurumlari = {'present': 'Geldi', 'absent': 'Gelmedi', 'excused': 'İzinli', 'late': 'Geç kaldı'};
  static const idmaniBitir = 'İdmanı Bitir';
  static const onayla = 'Onayla';
  static const reddet = 'Reddet';
  static const iptalEt = 'İdmanı İptal Et';
  static const duzeltmeIste = 'Düzeltme İste';
  static const gerekce = 'Gerekçe';
  static const duzeltmeGonderildi = 'Düzeltme isteği yöneticiye gönderildi.';
  static const degisiklikYok = 'Değişiklik yapmadınız.';
  static const bekleyenDuzeltme = 'bekleyen düzeltme';
  static const isaretlendi = 'işaretlendi';
  static const isteyen = 'İsteyen';
}
