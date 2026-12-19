---
amac: Copia'nın parçalarını, bunların nasıl birbirine bağlandığını ve kopyalamadan yapıştırmaya verinin yolunu tek sayfada gösterir.
tur: konu
kaynaklar: ["[[CLAUDE|CLAUDE.md]]", "[[README]]"]
guncelleme: 2026-12-20
---

# Mimari

Copia bir menü çubuğu ajanıdır: Dock'ta simgesi yoktur (`INFOPLIST_KEY_LSUIElement = YES`). Arka planda panoyu izler, geçmişi yerel SQLite'a yazar, ⌘⇧V ile alttan açılan bir panelde gösterir ve seçileni önceki uygulamaya yapıştırır.

## Kim kimi kurar

DI konteyneri (bağımlılıkları otomatik kuran bir çerçeve) yoktur. Her şey `Copia/App/AppDelegate.swift` içindeki `applicationDidFinishLaunching` içinde, elle ve sırayla kurulur:

1. Tek kopya kontrolü: aynı bundle id ile çalışan başka Copia varsa yenisi kapanır.
2. Depolama: `AppDatabase` → `ClipRepository`, `BlobStore`, `SecureVault`.
3. Yakalama: `PasteboardReader` + `ClipboardMonitor`.
4. Yapıştırma ve arayüz: `Paster` → `PanelController` (içinde `PanelViewModel` ve SwiftUI `PanelView`).
5. Kısayollar (`HotkeyManager`), menü çubuğu simgesi, giriş öğesi ve açılışta bir kez geçmiş temizliği.

`Copia/App/CopiaApp.swift` yalnızca SwiftUI `Settings` sahnesini verir (asıl Ayarlar penceresini `SettingsWindow` açar, [[kendi-ayarlar-penceresi]]); menü çubuğu simgesi SwiftUI değil, `AppDelegate` içindeki bir `NSStatusItem`'dır (sol tık panel, sağ tık Ayarlar/Çıkış menüsü).

SwiftUI Ayarlar ekranı `AppDelegate`'e ulaşamaz. Bu yüzden `Copia/Support/AppEnvironment.swift` repository'yi paylaşır ve `clipHistoryChanged` bildirimiyle açık paneli yeniler.

## Veri akışı

```
 kullanıcı ⌘C            0,4 sn'de bir
 ─────────────► NSPasteboard ◄────────── ClipboardMonitor (yoklama)
                                              │ PasteboardReader → ClipItem
                                              │ (büyük veri → BlobStore)
                                              ▼
                                        ClipRepository (GRDB + FTS5)
                                              │
 ⌘⇧V ─► HotkeyManager ─► PanelController ◄────┘  liste / arama
                              │ seçim (Return / tık)
                              ▼
                           Paster ── panoya yaz + markOwnChange
                              │ previousApp.activate() + Cmd+V (CGEvent)
                              ▼
                        önceki uygulama
```

## Değişmemesi gerekenler

- **Panel odak çalmaz.** Yapıştırmanın çalışması buna bağlıdır; ayrıntı [[panel-ve-yapistirma]] ve [[odak-calmayan-panel]].
- **Kendi yazdığımız pano yeniden yakalanmaz.** Panoya yazan her yol `monitor.markOwnChange()` çağırmalıdır ([[pano-yakalama]]).
- **Sandbox kapalı kalır.** Cmd+V üretmek ve Erişilebilirlik izni için gerekir ([[sandbox-kapali]]).
- **Tüm veri yerelde.** Ağ, hesap, telemetri yok ([[yalnizca-yerel-veri]]).
- Arayüz tipleri çoğunlukla `@MainActor`; `PasteboardReader`, `ClipRepository`, `BlobStore` gibi depolama tipleri `nonisolated`. `PasteboardReader`'ın okuduğu `Defaults` anahtarları da bu yüzden `nonisolated` tanımlıdır.

## Dikkat

- Açılışta bir hata olursa (`do/catch`) yalnızca log yazılır; uygulama çalışır ama monitör ve panel kurulmamış olur. Sessiz bozulmayı burada arayın.
- Her yeni yakalamadan sonra `pruneHistory()` çalışır; yani saklama süresi temizliği sürekli küçük adımlarla yapılır.
- Uygulama zaten açıkken tekrar başlatılırsa (`applicationShouldHandleReopen`) panel açılır; menü simgesi gizliyken bile uygulamaya böyle ulaşılır.

## Nerede ne var

| Klasör | İçerik |
| --- | --- |
| `Copia/App/` | Giriş noktası ve kablolama |
| `Copia/Clipboard/` | Yakalama ve yapıştırma |
| `Copia/UI/` | Panel, kartlar, düzenleyici, Ayarlar |
| `Copia/Support/` | Ayar anahtarları, kısayollar, giriş öğesi |
| `Copia/Storage/` | Veritabanı ve blob dosyaları |
| `Copia/Security/` | Kilitli öğeler, Touch ID oturumu |

**İlgili sayfalar:** [[pano-yakalama]] · [[panel-ve-yapistirma]] · [[ayarlar-ve-kisayollar]] · [[depolama-ve-arama]] · [[kilitli-ogeler]] · [[teknoloji-yigini]] · [[urun]]

**Açılış hatası (2026-12-20):** `applicationDidFinishLaunching` içindeki kurulum başarısız olursa (veritabanı, blob deposu, kasa) Copia hatayı loglar, "Copia could not start" uyarısını veri klasörünün yoluyla gösterir ve kapanır. Önceden yalnızca loglanıyordu; menü çubuğu simgesi görünüyor ama hiçbir şey kaydedilmiyordu.
