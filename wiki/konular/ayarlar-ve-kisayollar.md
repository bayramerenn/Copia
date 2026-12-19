---
amac: Kullanıcı ayarlarının nerede tutulduğunu, global kısayolların nasıl bağlandığını ve Ayarlar ekranlarının neyi yönettiğini özetler.
tur: konu
kaynaklar: ["[[CLAUDE|CLAUDE.md]]", "[[README]]"]
guncelleme: 2026-12-20
---

# Ayarlar ve kısayollar

## Ayarlar nerede tutulur

Tüm tercihler `Copia/Support/AppSettings.swift` içinde `Defaults` kütüphanesinin anahtarları olarak tanımlıdır (arka planda `UserDefaults`). Anahtarlar üç gruptadır:

- **Genel:** girişte açılma, menü çubuğunda görünme, yapıştırma hedefi (öndeki uygulama / yalnızca pano), her zaman düz metin, ses, geçmiş saklama süresi.
- **Güvenlik:** panel için Touch ID, kilidin açık kalma süresi, kilitli öğe yapıştırıldıktan sonra panoyu temizleme ([[kilitli-ogeler]]).
- **Gizlilik:** gizli içeriği atla, yok sayılan uygulamalar ([[gizlilik]]).

Ayarlar okunduğu anda etkili olur; çoğu yerde değer işlem anında `Defaults[...]` ile okunur, önbelleğe alınmaz.

Önemli varsayılanlar ve nedenleri:

- Saklama süresi **sonsuz**: kullanıcı kısa bir süre seçmedikçe hiçbir şey otomatik silinmez. Sabitlenmiş öğeler ve panodaki öğeler temizlikten korunur ([[depolama-ve-arama]]).
- Girişte açılma: ilk açılışta bir kez sorulur (2026-12-20'den beri; önceden sormadan açıktı). Açılışta `LoginItemManager` değeri sisteme uygular.
- Gizlilik anahtarları `nonisolated` tanımlıdır, çünkü ana iş parçacığı dışından `PasteboardReader` okur. Yeni bir anahtarı okuyucuda kullanacaksanız aynısını yapın.

## Global kısayollar

`Copia/Support/HotkeyManager.swift`, KeyboardShortcuts kütüphanesiyle dört adlandırılmış kısayolu tanımlar ve `AppDelegate`'teki eylemlere bağlar: paneli aç/kapa (varsayılan ⌘⇧V), sonraki/önceki pano, seçili öğeyi yapıştırmadan kopyala. Tüm kısayollar Ayarlar'dan değiştirilebilir ve tuş bırakılınca (key-up) çalışır.

**Kural:** "Seçiliyi kopyala" varsayılan olarak ⌘C'dir. Sistemin normal kopyalamasını bozmamak için yalnızca panel açıkken etkindir: açılışta kapatılır, `PanelController` paneli gösterirken açar, gizlerken tekrar kapatır. Bu dengeyi bozan bir değişiklik tüm sistemde ⌘C'yi kırar. Kütüphane, Ayarlar'da kısayol sıfırlanınca ya da yeniden kaydedilince onu hemen sistem geneline bağlıyor; bu yüzden Ayarlar bu iki işten sonra kısayolu yeniden kapatıyor (2026-12-20).

Panel içindeki gezinme, ⌘P, ⌘E, ⌘L gibi tuşlar global değildir; panelin kendisi yakalar ([[panel-ve-yapistirma]]).

## Girişte açılma

`Copia/Support/LoginItemManager.swift`, `SMAppService.mainApp` ile uygulamayı giriş öğesi yapar veya kaldırır. Hata olursa yalnızca log yazar. Xcode'dan çalıştırırken uyarı vermesi normaldir.

İlk açılışta "Open Copia at login?" sorusu bir kez gösterilir (`askOnFirstLaunchIfNeeded`). Sahibin kararı: girişe sormadan eklemek bazı kullanıcıları rahatsız eder, ama pano yöneticisi çalışmıyorsa kopyalar kaybolur; ikisinin ortası olarak sormak seçildi. Ayar daha önce Ayarlar'dan değiştirildiyse ya da giriş öğesi zaten kayıtlıysa (eski kurulumlar) soru sorulmaz.

- Tuzak: Defaults kütüphanesi varsayılan değerleri kaydettiği için `UserDefaults.object(forKey:)` hiç `nil` dönmez; "kullanıcı değiştirdi mi" sorusu için yalnızca uygulamanın kalıcı alanına bakılır.
- Tuzak: Test için ayrı bir paket kimliğiyle açılan Copia kopyası da kendini giriş öğesi olarak kaydedebilir; testten sonra `openAtLogin` kapalıyken bir kez açılıp kaydı kaldırılmalı. Kaldırılsa bile macOS kaydı Sistem Ayarları > Genel > Giriş Öğeleri'nde "Copia" adıyla tutmaya devam ediyor ve gerçek Copia ile karışıyor (2026-12-20'de sahibin listesinde böyle bir kopya kaldı). Bu yüzden ilk açılış testleri farklı bir uygulama adıyla (`PRODUCT_NAME`) derlenmeli; `sfltool resetbtm` tüm uygulamaların izinlerini sıfırladığı için kullanılmamalı.

## Menü çubuğu simgesi

"Show in Menu Bar" kapatılınca simge kaldırılır. Uygulamaya yine ⌘⇧V, panelin "…" menüsü veya uygulamayı yeniden başlatmak ile ulaşılır; kullanıcı hiçbir zaman dışarıda kalmaz.

## Ayarlar ekranı

`Copia/UI/SettingsView.swift`, solda kenar çubuğu olan tek pencere: **Genel**, **Gizlilik**, **Güvenlik**, **Yedekleme**, **Kısayollar**.

Pencereyi SwiftUI'nin `Settings` sahnesi değil `Copia/Support/SettingsWindow.swift` açar; her açılışta o anki masaüstü alanına gelir ve öne çıkar. Panelde ⌘, paneli kapatıp Ayarlar'ı açar. Karar: [[kendi-ayarlar-penceresi]].

- Genel: Erişilebilirlik izninin durumunu gösterir ve geçmişi silme (istenirse sabitlenmişler dahil) sunar. Silme sonrası açık panel `clipHistoryChanged` bildirimiyle yenilenir.
- Güvenlik: Touch ID kilidini açmak serbesttir, **kapatmak Touch ID ister**; böylece açık bırakılmış bir Mac'te kilit kolayca kaldırılamaz.
- Yedekleme: yedek parolası, "Back Up Now", "Show in Finder", "Restore from Backup…". Parolayı değiştirmek/kaldırmak Touch ID ister ([[yedekleme]]).
- Kısayollar: her eylem için kayıt alanı ve varsayılana dön düğmesi.
- Ayarlar penceresi `AppDelegate` dışında olduğu için repository'ye `AppEnvironment.shared` üzerinden ulaşır.

**İlgili sayfalar:** [[yedekleme]] · [[kendi-ayarlar-penceresi]] · [[mimari]] · [[panel-ve-yapistirma]] · [[gizlilik]] · [[kilitli-ogeler]] · [[depolama-ve-arama]] · [[teknoloji-yigini]]
