# Sunucu kurulumu (cPanel, SSH gerekmez)

Gerekenler: PHP 8.1 ya da üzeri, MySQL 8 ya da MariaDB 10.4 ve üzeri, https ile açılan bir alan adı.

## Adımlar

1. **Veritabanı.** cPanel > "MySQL Databases": yeni bir veritabanı ve yeni bir kullanıcı oluşturun, kullanıcıyı veritabanına "ALL PRIVILEGES" ile ekleyin. Veritabanı adını, kullanıcı adını ve şifreyi not alın. Başka bir sitenin veritabanını kullanmayın.
2. **Dosyalar.** cPanel > "File Manager" > `public_html`: `bulut-sunucu-kurulum.zip` dosyasını yükleyin, "Extract" ile açın, zip dosyasını silin. `public_html/bulut` klasörü oluşur; başka bir şey taşımanız gerekmez.
3. **Kurulum sayfası.** Tarayıcıda `https://ALANADINIZ/bulut/kur.php` adresini açın. Veritabanı bilgilerini girin; isterseniz ilk kulübü ve örnek kulübü de aynı ekrandan açın. "Kur"a basın.
   - Sayfa ayar dosyasını kendisi yazar, tabloları kurar ve kendini kilitler.
   - Ekranda çıkan geçici şifreleri ve sunucu adresini not alın; bir daha gösterilmez.
4. **Uygulama.** Telefonda uygulamayı açın, giriş ekranında "Sunucu ayarı"na kurulum sayfasının gösterdiği adresi (`https://ALANADINIZ/bulut/api.php`) yazın; kulüp kodu, telefon ve şifreyle girin.

PHP sürümü 8.1'den eskiyse cPanel > "Select PHP Version" (ya da "MultiPHP Manager") bölümünden yükseltin; `pdo_mysql` eklentisi açık olsun.

## Denetim

- `https://ALANADINIZ/bulut/api.php?r=me` adresi `{"success":false,"message":"Oturum açmanız gerekiyor."}` yazıyorsa sunucu çalışıyor.
- `https://ALANADINIZ/bulut/sunucu/config.php` adresi "403 Forbidden" vermeli. Vermiyorsa barındırma `.htaccess` dosyasını uygulamıyor demektir; bana haber verin.

## Sonradan: yeni kulüp, lisans, unutulan yönetici şifresi

`public_html/bulut/sunucu/config.php` dosyasında `'setup_key' => ''` satırına en az 16 karakterlik bir anahtar yazın ve `https://ALANADINIZ/bulut/kur.php` sayfasını açın. Sayfada şunlar yapılır:

- **Yeni kulüp:** kulübü ve yöneticisini açar.
- **Kulüp lisansı:** kulübün hangi branşları kullanacağını ve her branşta kaç veli, sporcu ve hocanın giriş yapabileceğini belirler. İşaretlenmeyen branşa kulüp ulaşamaz; kayıtları silinmez.
- **Yönetici şifresini unuttu:** yöneticiye tek kullanımlık giriş kodu verir.
- **Doğrulama e-postası:** velilere giden doğrulama kodlarını gönderecek adres. cPanel > "Email Accounts" bölümünde bir adres açın, bilgilerini yazın ve deneme e-postası gönderin. E-posta gitmezse veliler kodlarıyla kaydolamaz.
- **WebFabrik lisans paneli:** panel hazır olduğunda verdiği anahtar buraya yazılır, yetkiler bundan sonra panelden gelir.

İşiniz bitince sayfanın altındaki "Sayfayı kilitle" düğmesine basın.

## Güncelleme

Yeni `bulut-sunucu-kurulum.zip` dosyasını yine `public_html` içine yükleyip "Extract" ile açın ve var olan dosyaların üzerine yazılmasına izin verin. Ayar dosyası (`sunucu/config.php`) ve yüklenen fotoğraflar (`sunucu/uploads`) pakette olmadığı için yerinde kalır. Tablolar ilk istekte kendiliğinden güncellenir; kurulum sayfasını açmanız gerekmez.

## Yedek

cPanel > "Backup" ya da "phpMyAdmin > Export" ile veritabanının düzenli yedeğini alın. Yedek dosyaları çocuklara ait kişisel veri içerir; şifreli ve erişimi kısıtlı bir yerde saklayın.
