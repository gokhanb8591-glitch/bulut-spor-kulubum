/// Derleme anında verilen ayarlar (bkz. kimlik.env ve .github/workflows/apk.yml).
class Ayarlar {
  static const uygulamaAdi = String.fromEnvironment('APP_NAME', defaultValue: 'Bulut Spor Kulübüm');
  static const varsayilanSunucu = String.fromEnvironment('API_BASE', defaultValue: '');
  static const anaRenk = 0xFF167BB2;
  static const koyuRenk = 0xFF121F3C;
}
