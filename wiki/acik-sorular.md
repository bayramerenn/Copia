---
amac: Karar bekleyen konuları, araştırılacakları ve proje sahibinin yapması gereken işleri tek yerde toplar.
tur: sorular
guncelleme: 2026-12-19
---
# Açık sorular

## Karar bekleyenler

| Konu | Neden önemli | Ne gerekiyor |
| --- | --- | --- |
| Dağıtım kanalı | Sandbox kapalı ([[sandbox-kapali]]). Mac App Store pratikte mümkün değil. Şu an tek yol kaynaktan derlemek. | GitHub Releases, Homebrew cask, kendi site gibi seçeneklerden birini seçmek. |
| İmzalama ve notarization | İmzasız/notarize edilmemiş uygulamayı Gatekeeper engelliyor. Erişilebilirlik izni de imzaya bağlı, imza değişince izin sıfırlanabiliyor. Hardened Runtime ayarı projede görünmüyor. | Developer ID ile imzalama ve notarization akışını kurmak ya da şimdilik ertelemek. |
| Sürümleme | `MARKETING_VERSION` hâlâ 1.0, hiç git etiketi yok. | Sürüm numaralama kuralı ve ilk etiketli sürüm. |
| Otomatik güncelleme | Uygulamada güncelleme mekanizması yok. Ağ yok kararıyla ([[yalnizca-yerel-veri]]) çatışabilir. | Güncellemeyi elle mi bırakacağız, Sparkle gibi bir şey mi eklenecek? Eklenirse "No network" vaadi nasıl yazılacak? |
| Test hedefi | Projede test hedefi yok. Şifreleme ([[touch-id-kilit]]) ve migration'lar hata kaldırmaz. | Test hedefi eklenip eklenmeyeceği, eklenirse önce neyin test edileceği. |
| Kilitli kart başlıkları | Başlıklar kilitli kartlarda da düz metin ve aranabilir ([[pano-ogeleri-korunur]]). Kullanıcı başlığa hassas bilgi yazarsa korunmaz. | Bilinçli bir tercih olduğunu teyit etmek, gerekirse arayüzde uyarı göstermek. |
| `paste.sqlite` dosya adı | Ad değişikliğinden sonra ([[acik-kaynak-copia]]) veritabanı adı eski kaldı. | Bırakılacak mı, yoksa taşıma (migration) ile `copia.sqlite` mı olacak? |

## Koddaki riskler (2026-12-17 taraması)

Wiki kurulurken kodu okuyan ajanların gördüğü, henüz düzeltilmemiş noktalar. Her biri ya bir hata ya da senin kararını bekleyen bir davranış. Düzeltilen madde buradan silinir ve [[log]]'a yazılır.

| Konu | Neden önemli | Nerede |
| --- | --- | --- |
| Kilitli ama çözülmemiş öğede yapıştırma yine ⌘V gönderiyor | Panoda o an ne varsa o yapışır; şu an yalnızca üst katman koruyor. | `Copia/Clipboard/Paster.swift` |
| ⌘C kısayolu panel kapalıyken de kayıtlı kalabilir | Ayarlar'da kısayolu sıfırlamak ya da yeniden kaydetmek sistem genelinde ⌘C'yi ele geçirebilir. Kütüphane davranışı doğrulanmadı. | `Copia/UI/SettingsView.swift` |
| İzin yokken her yapıştırmada Erişilebilirlik penceresi yeniden açılıyor | Rahatsız edici. | `Copia/Clipboard/Paster.swift` |
| Girişte başlatma ilk açılışta sormadan açılıyor | `openAtLogin` varsayılanı `true`. Bilinçli mi? | `Copia/App/AppDelegate.swift` |
| Açılış hatası yalnızca loglanıyor | Uygulama çalışıyor görünür ama panel ve yakalama kurulmamış olur. | `Copia/App/AppDelegate.swift` |
| Okuma, PNG çevirme ve blob yazma ana thread'de; kaynak uygulama yoklama anındaki ön uygulama | Büyük görselde takılma; yanlış kaynak uygulama adı. | `Copia/Clipboard/ClipboardMonitor.swift` |
| Saklama süresi `createdAt`'e göre | Sık kullanılan eski öğe de siliniyor. Bilinçli mi? | `Copia/Storage/ClipRepository.swift` (`prune`) |
| `hash` ve `pngData` doküman yorumları karışmış | Doküman kuralına aykırı (küçük). | `Copia/Clipboard/PasteboardReader.swift` |

## Araştırılacaklar

- Yeni bir Mac'te geri yüklemenin parolayı ve escrow anahtarını o Mac'e kurması gerçek anahtarlıkla denenmedi ([[yedekleme]]). Sahip bu testi sonraya erteledi; nasıl denenir: ikinci bir Mac'te ya da ayrı bir macOS kullanıcı hesabında Copia'yı kurup Settings › Backup › Restore from Backup.
- Geri yükleme, iCloud'un diskten kaldırdığı (yalnızca bulutta duran) bir yedek dosyasını önce indirmeyi `NSFileCoordinator` ile tetikliyor; bu yol denenmedi ([[yedekleme]]). Sahip bu testi sonraya erteledi; nasıl denenir: Finder'da yedek dosyasına sağ tık › "Remove Download", sonra o dosyadan geri yükleme.

- Tekilleştirme yalnızca en son kayda karşı yapılıyor ([[depolama-ve-arama]]). Aynı içerik araya başka kopya girince yeni satır oluyor. Bu istenen davranış mı, yoksa tüm geçmişte tekilleştirme mi gerekiyor?
- Sonsuz geçmişte ([[sonsuz-gecmis]]) veritabanı ve `blobs/` klasörü zamanla ne kadar büyüyor? Arama hızı binlerce görselde nasıl? Boyut sınırı veya uyarı gerekir mi?
- Secure Enclave olmayan Mac'lerde kilitli öğelerin koruması daha zayıf ([[touch-id-kilit]]). Bu durumda kullanıcıya bir bilgi gösterilmeli mi?
- 0,4 sn yoklama aralığının pil/CPU etkisi ölçülmedi ([[changecount-yoklama]]).

## Senin yapacağın işler

- Yukarıdaki dağıtım, imzalama ve sürümleme kararlarını vermek.
- README'nin güncellenmesine onay vermek: eksik kısayollar (⌘L, ⌘R) ve saklama süresiyle ilgili eski cümle ([[durum]]).
- [[durum]] sayfasındaki "Sırada" listesini teyit etmek veya düzeltmek. Liste yalnızca repodaki boşluklardan çıkarıldı.
- Kararlarda "Elenen seçenekler: Kayıtlı değil." yazan yerler için hatırladıklarını eklemek. Özellikle [[teknoloji-yigini]], [[yalnizca-yerel-veri]], [[acik-kaynak-copia]].
