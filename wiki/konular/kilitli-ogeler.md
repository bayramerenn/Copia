---
amac: Kilitli öğelerin nasıl şifrelendiğini, Touch ID oturumunun nasıl işlediğini ve uygulama kilidini açıklar.
tur: konu
kaynaklar: ["[[CLAUDE|CLAUDE.md]]", "[[README]]"]
guncelleme: 2026-12-20
---

# Kilitli öğeler

## Ne

Hassas bir öğe ⌘L ile ya da güvenli bir panoya bırakılarak kilitlenir. Kilitli öğenin içeriği diskte şifrelidir, aramada çıkmaz; göstermek, yapıştırmak veya kopyalamak için Touch ID (ya da oturum parolası) gerekir. Karar: [[touch-id-kilit]].

- Şifreleme: `Copia/Security/SecureVault.swift`
- Oturum: `Copia/Security/SecuritySession.swift`
- Kilitle / aç / göster: `Copia/Storage/ClipRepository.swift` (dosyanın sonundaki "Locked items" bölümü)
- Arayüz: `Copia/UI/PanelViewModel.swift`, `Copia/UI/ClipCardView.swift`

## Şifreleme nasıl

- **ECDH P-256 + AES-GCM** ("zarf şifreleme"): her şifrelemede geçici bir anahtar çifti üretilir, kasanın açık anahtarıyla ortak sır çıkarılır, HKDF ile AES-256 anahtarı türetilir, veri AES-GCM ile mühürlenir.
- **Kilitlemek soru sormaz:** mühürlemek yalnızca açık anahtarı ister. Bu sayede güvenli panoya sürükleme anında, sessizce kilitler.
- **Açmak Touch ID ister:** özel anahtar Secure Enclave'de (çipteki güvenli bölge) `.userPresence` erişim koşuluyla durur; kullanıcı doğrulanmadan bu uygulama dahil kimse kullanamaz. Diskteki `vault-key` dosyası sadece bu Mac'te işe yarayan bir tutamaçtır.
- Secure Enclave olmayan Mac'lerde özel anahtar giriş anahtarlığında durur; koruma daha zayıftır (diğer uygulamalara karşı korur, bu sürecin kendisine karşı değil).
- Anahtar dosyaları `Application Support/Copia/` altında, 0600 izinle yazılır.
- **Anahtar asla yenisiyle değiştirilmez.** Yeni anahtar çifti yalnızca hiç gizli anahtar yokken (ilk kilitlemede) üretilir. `vault-public` kaybolur ya da bozulursa açık anahtar `vault-key`'den Touch ID'siz geri çıkarılıp yeniden yazılır; `vault-key` var ama okunamıyorsa kilitleme hata verir ve panelin üstünde kırmızı bir uyarı satırı "kart kilitlenemedi, hâlâ kilitsiz" der; kilitli bir kart açılamazsa ya da şifreli dosyası eksik veya okunamazsa da aynı satır uyarır (`PanelViewModel.showError`); dosya eksikse kartın metni yine gösterilir. 2026-12-19'a kadar eksik dosya sessizce yok sayılıyor, kart içi boş açılıyordu. Uyarı satırına pano içeriği yazılmaz. Neden: eskiden `vault-public` okunamayınca yeni çift `vault-key`'in üstüne yazılıyor, o ana kadarki kilitli kartlar sessizce açılamaz oluyordu (2026-12-19).

## Kilitlenince veriye ne olur

- Metin ve önizleme tek bir şifreli paket olarak `secret` sütununa yazılır.
- Düz metin sütunları **boşaltılır**; bu, öğeyi FTS indeksinden de çıkarır.
- Blob dosyası şifrelenip `.sealed` uzantılı yeni dosyaya yazılır, düz blob silinir. Blob dosyası var ama okunamıyorsa kilitleme hata verir ve hiçbir şey silinmez (2026-12-19'a kadar hata yutuluyor, resim mühürlenmeden siliniyordu).
- `contentHash` rastgele bir değerle değiştirilir.
- Yedek parolası belirlenmişse içeriğin ikinci bir şifreli kopyası (`escrow`) yedek anahtarına mühürlenir; yedekler kartı Touch ID'siz taşıyabilsin diye ([[yedekleme]]).
- **Başlık şifrelenmez** ve aranabilir kalır. Başlığa sır yazılmamalı.
- Kilitli öğe yerinde düzenlenemez.

## Oturum (SecuritySession)

- Bir başarılı doğrulama oturumu Ayarlar'daki süre kadar (1 / 5 / 15 dk) açık tutar. Bu sürede kilitli öğeler gösterilip yapıştırılabilir, ikinci kez sorulmaz (doğrulanmış `LAContext` kasaya verilir).
- Süre dolunca, ekran kilitlenince, ekran koruyucu başlayınca, ekran uyuyunca veya Mac uyuyunca oturum **hemen** kilitlenir.
- Kilitlenince bildirim yayınlanır ve bellekteki çözülmüş içerik (`revealed`) atılır. Çözülmüş içerik asla diske yazılmaz.

## Yapıştırma

- `Paster.paste` ve `Paster.copy`, açılmamış kilitli kartta hiçbir şey yapmaz; panel zaten göndermiyor ama yeni bir kısayol bu katmanı atlarsa eski panoyu ⌘V ile yapıştırmasın diye (2026-12-20).
- Çözülmüş içerik panoya yazılırken `ConcealedType` işareti eklenir; böylece diğer pano yöneticileri (ve Copia'nın kendisi) onu kaydetmez.
- "Clear the clipboard 60 seconds after pasting" açıksa (varsayılan), 60 sn sonra pano hâlâ aynıysa temizlenir.

## Uygulama kilidi

- "Require Touch ID to open Copia" açıksa paneli açmak için oturumun açık olması gerekir; oturum kilitlenince panel kapanır (`Copia/UI/ClipboardPanel.swift`).
- Bu ayarı **kapatmak** da Touch ID ister; kilitsiz bir Mac başındaki biri sessizce kapatamasın diye (`Copia/UI/SettingsView.swift`).

## Tuzaklar

- Kasa anahtarı kaybolursa (dosya silinir, başka Mac'e taşınır, yedekten başka makineye dönülür) kilitli öğeler kasadan **geri getirilemez**. Kurtarmanın tek yolu parolayla şifrelenmiş iCloud yedeği ([[yedekleme]]).
- Touch ID istemi pencere odağını alır; panel istem kapanınca odağı geri ister ve istem açıkken dış tıklamalarla kapanmaz (`isAuthenticating`).
- Şifreli biçimin ilk baytı sürüm numarasıdır. Biçimi değiştirirseniz sürümü artırın ve eski sürümü okumaya devam edin.

**İlgili sayfalar:** [[yedekleme]], [[panolar]], [[gizlilik]], [[depolama-ve-arama]], [[panel-ve-yapistirma]], [[ayarlar-ve-kisayollar]], [[touch-id-kilit]], [[yalnizca-yerel-veri]]
