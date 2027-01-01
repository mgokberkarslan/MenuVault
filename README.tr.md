# MenuVault

[English](README.md) · **Türkçe** · [Deutsch](README.de.md) · [Français](README.fr.md) · [Español](README.es.md)

Bitwarden® kasanız için küçük, yerel bir macOS menü çubuğu uygulaması.

> MenuVault resmi olmayan, bağımsız bir projedir. Bitwarden, Inc. ile bağlantısı yoktur ve onun tarafından onaylanmamıştır.

| Kasa | Kayıt | Aynı kayıt, ekran kaydında |
|:---:|:---:|:---:|
| ![Kasa](docs/images/tr/list.png) | ![Kayıt](docs/images/tr/item.png) | ![Aynı kayıt, ekran kaydında](docs/images/tr/recording.png) |
| **Yeni kayıt** | **Kayıt düzenleme** | **Kilitli** |
| ![Yeni kayıt](docs/images/tr/new.png) | ![Kayıt düzenleme](docs/images/tr/edit.png) | ![Kilitli](docs/images/tr/locked.png) |

Görüntülerdeki bütün kayıtlar uydurmadır.

## Özellikler

- Menü çubuğundan hesap, kart ve güvenli not arama, tek tıkla kopyalama
- 2FA kodları, notlar, özel alanlar, kart bilgileri ve siteyi açan düğme
- Hesap, kart ve not oluşturma ve düzenleme, özel alanlar dahil, isterseniz rastgele parolayla
- Touch ID ile kilit açma
- Açılan değerler, 2FA kodları ve notlar macOS ekran görüntüsünde ve ekran kaydında boş çıkar, siz okumaya devam edersiniz
- Pencere kapanınca hemen ya da seçilen süre sonunda (en çok 1 saat), ekran kilitlenince ve Mac uyuyunca otomatik kilit
- Kopyalanan parolaları panodan silme
- Türkçe, İngilizce, Almanca, Fransızca ve İspanyolca
- `bw` aracının yeni sürümünü denetleme ve istediğinizde Homebrew ile güncelleme

Kayıt silmek, klasöre taşımak, dosya eklemek ya da ilkinden sonraki web adreslerini değiştirmek için resmi Bitwarden® uygulamasını kullanın.

## Gereksinimler

- macOS 14 ya da sonrası. Şimdiye kadar yalnızca Apple silicon işlemcili bir Mac’te, macOS 27 ile denendi.
- [Homebrew](https://brew.sh) ve resmi Bitwarden® komut satırı aracı (`bw`)
- Yalnızca uygulamayı kendiniz derleyecekseniz Xcode

## Kurulum

Resmi komut satırı aracını kurun:

```bash
brew install bitwarden-cli
```

`bw` başka bir yolla, örneğin npm ile kurulduysa MenuVault bilinen klasörlere bakar. Bulamazsa dosyayı siz seçebilir ya da Terminal’e sordurabilirsiniz. `bw`’yi uygulama içinden güncellemek yalnızca Homebrew ile çalışır.

İlk kullanımda uygulamanın içinden Bitwarden® hesabınıza giriş yapın. ABD sunucusunu, AB sunucusunu ya da kendi sunucunuzu seçebilir; doğrulama uygulamasından, e-postadan ya da YubiKey’den gelen kodu girebilirsiniz. Kurumsal giriş (SSO), geçiş anahtarı ve Duo için Terminal’de `bw login` çalıştırın; AB sunucusu için önce `bw config server https://vault.bitwarden.eu` çalıştırın.

[Son sürümden](https://github.com/mgokberkarslan/MenuVault/releases/latest) `MenuVault.dmg` dosyasını indirip açın ve MenuVault’u yanındaki Applications (Uygulamalar) klasörüne sürükleyin. İndirilen sürüm Apple silicon işlemcili Mac’ler içindir.

Uygulama Apple tarafından onaylanmadığı için macOS ilk açılışı engeller. İzin vermek için **Sistem Ayarları → Gizlilik ve Güvenlik** bölümünde **Yine de Aç** düğmesine basın. Bunu istemezseniz uygulamayı kendiniz derleyebilirsiniz.

### Kaynaktan derleme

```bash
git clone https://github.com/mgokberkarslan/MenuVault.git
cd MenuVault
scripts/build.sh
rm -rf /Applications/MenuVault.app
cp -R build/MenuVault.app /Applications/
```

Güncellerken önce MenuVault’tan çıkın, sonra bu klasörde `git pull` ve son üç komutu yeniden çalıştırın. Çalışan uygulamanın üzerine kopyalamak yenisinin açılmasını engelleyebildiği için eski kopya silinir.

## Kullanım

- Menü çubuğundaki anahtar simgesine tıklayın ve ana parolanızla kilidi açın. Touch ID’yi dişli menüsünden açabilirsiniz.
- Return’e basmak ya da tıklamak kaydı açar, Esc listeye döner. Yukarı ve aşağı oklar seçimi değiştirir.
- Kutuya tıklamak değeri kopyalar. Göz düğmesi değeri gösterir, sonra metnin bir kısmını seçebilirsiniz.
- Üstteki **+** düğmesi yeni kayıt oluşturur, kalem düğmesi açık kaydı düzenler. **Kaydet**’e (⌘S) basana kadar kasanızda bir şey değişmez.
- ⌘Q ve ⌘W yalnızca pencereyi kapatır. Çıkmak için menü çubuğu simgesine sağ tıklayın.

## Güvenlik

> [!WARNING]
> MenuVault bağımsız bir güvenlik denetiminden geçmedi. Kasanızı emanet etmeden önce aşağıdaki güvenlik notlarını okuyun.

- E-postanız, ana parolanız ve giriş kodlarınız `bw`’ye standart girdiyle iletilir. MenuVault bunları hiçbir zaman saklamaz.
- Kasa kayıtları yalnızca bellekte tutulur, diske yazılmaz.
- Touch ID açıkken oturum anahtarı şifreli olarak saklanır. Şifreyi çözen anahtarı Secure Enclave korur ve parmak iziniz gerekir. Bu durumda kilitlemek oturum anahtarını bellekten siler ama iptal etmez.
- Touch ID açıkken kayıt listesinin şifreli bir kopyası kilitliyken bellekte kalır, böylece kilit hemen açılır.
- Site logoları Bitwarden® logo servisinden ya da kendi sunucunuzdan alınır. Yalnızca alan adı gönderilir. Logoları kapatabilirsiniz.
- Uygulama günde bir kez Homebrew’un herkese açık sürüm sayfasından yeni `bw` sürümüne, bu projenin GitHub sayfasından da yeni MenuVault sürümüne bakar. Hesap ya da kasa bilgisi gönderilmez.

### Sınırlar

- Kayıttan gizleme, macOS’un kendi ekran görüntüsü aracıyla (⌘⇧5) denendi. Başka kayıt ya da ekran paylaşma uygulamaları farklı davranabilir, önce kendiniz deneyin.
- Kayıt adları ve listedeki kartların son dört hanesi gizlenmez.
- Kayıt oluştururken ya da düzenlerken parola, 2FA anahtarı, kart numarası, güvenlik kodu ve gizli özel alanlar ekran kaydında görünmez. Kullanıcı adı ve not dahil diğer alanlar görünür.
- Uygulama, zararlı yazılımlara ya da Erişilebilirlik izni verdiğiniz uygulamalara karşı korumaz.

## Katkı

Hata bildirimleri ve pull request’ler memnuniyetle karşılanır. Bildirimlere ya da ekran görüntülerine gerçek kasa verisi koymayın.

### Çeviriler

**Çeviri düzeltmelerine açığız.** Çevirilerin hepsi ana dili o dil olan kişilerce denetlenmedi. Arayüzdeki bütün metinler [`Strings.swift`](Sources/MenuVaultCore/Strings.swift) dosyasındadır ve her metnin beş dili bir arada durur. Tek bir kelime için bile issue ya da pull request açabilirsiniz.

### Testler

```bash
swift test
```

Testler sahte bir `bw` kullanır, kasanıza dokunmaz.

## Lisans

MenuVault, [GNU Genel Kamu Lisansı v3.0](LICENSE) ile yayınlanır.

Bitwarden, Bitwarden, Inc. şirketinin Amerika Birleşik Devletleri’nde ve/veya diğer ülkelerde ticari markası ya da tescilli ticari markasıdır.
