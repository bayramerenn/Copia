---
amac: Copia'nın hangi dil, arayüz çatısı ve kütüphanelerle yazıldığını ve neden bunların seçildiğini kaydeder.
tur: karar
durum: aktif
tarih: 2026-07-11
kaynaklar: ["[[CLAUDE|CLAUDE.md]]", "README.md", "commit bfd03cf"]
guncelleme: 2026-12-17
---
# Teknoloji yığını

**Karar:** Uygulama yerel bir macOS uygulaması olarak Swift ile yazılır. Arayüz AppKit ile SwiftUI'ın karışımıdır: panel `NSPanel` (AppKit), içindeki görünümler SwiftUI. Bağımlılıklar yalnızca SPM ile gelen üç paket: GRDB.swift (SQLite + FTS5), KeyboardShortcuts (global kısayol), Defaults (ayarlar). Hedef sürüm macOS 14.0. DI konteyneri yok; her şey `Copia/App/AppDelegate.swift` içinde bağlanır.

**Neden:**
- Pano yöneticisi sistemle sıkı çalışıyor (pasteboard, CGEvent, Erişilebilirlik, Secure Enclave). Bunlar en rahat yerel API'lerle kullanılıyor.
- Odak çalmayan panel SwiftUI'ın tek başına veremeyeceği bir AppKit özelliği. Bu yüzden karışık yapı seçildi (bkz. [[odak-calmayan-panel]]).
- GRDB, migration ve FTS5 desteğini hazır veriyor (bkz. [[fts5-arama]]).
- Proje 2026-07-09'da boş bir Xcode SwiftUI şablonuyla başladı. Asıl kod geçmişe ilk kez 2026-07-11'de, [[acik-kaynak-copia]] commit'iyle girdi. Aradaki yazım süreci git'te yok.

**Elenen seçenekler:** Kayıtlı değil. (Electron, Catalyst, Core Data gibi seçeneklerin düşünülüp düşünülmediği bilinmiyor.)

**İlgili sayfalar:** [[mimari]], [[depolama-ve-arama]], [[ayarlar-ve-kisayollar]], [[sandbox-kapali]], [[menu-cubugu-ajani]]
