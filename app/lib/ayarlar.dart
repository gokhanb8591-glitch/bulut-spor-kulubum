/// Derleme anında verilen ayarlar (bkz. kimlik.env ve .github/workflows/apk.yml).
class Ayarlar {
  static const uygulamaAdi = String.fromEnvironment('APP_NAME', defaultValue: 'Bulut Spor Kulübüm');
  static const varsayilanSunucu = String.fromEnvironment('API_BASE', defaultValue: '');

  /// Kulübe özel uygulamada yalnız o kulübün kodu; ortak uygulamada boştur.
  static const kulupKodu = String.fromEnvironment('CLUB_CODE');
  static const anaRenk = int.fromEnvironment('CLUB_COLOR', defaultValue: 0xFF167BB2);
  static const koyuRenk = 0xFF14303A;
}
