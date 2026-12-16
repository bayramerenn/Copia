---
amac: Ayarlar penceresinin SwiftUI Settings sahnesi yerine Copia'nın kendi penceresi olması kararını kaydeder.
tur: karar
durum: aktif
tarih: 2026-12-17
kaynaklar: ["[[CLAUDE|CLAUDE.md]]"]
guncelleme: 2026-12-17
---
# Copia'nın kendi Ayarlar penceresi

**Karar:** Ayarlar penceresini `Copia/Support/SettingsWindow.swift` oluşturur ve yönetir. Menü çubuğu menüsü, panelin "…" menüsü, panelde ⌘, ve uygulama menüsündeki "Settings…" hepsi bu pencereyi açar. Pencere her açılışta o anki masaüstü alanına (tam ekran uygulamaların alanı dahil) gelir ve öne çıkar; panelden açılırken panel önce kapanır.

**Neden:**
- SwiftUI'nin `Settings` sahnesi yalnızca SwiftUI içinden (`SettingsLink`) güvenilir açılıyor. AppKit kodundan `showSettingsWindow:` ile açma denemesi pencereyi hiç açmadı ya da başka bir masaüstü alanında açtı.
- Copia bir menü çubuğu ajanı ([[menu-cubugu-ajani]]); macOS onun pencerelerini kendiliğinden öne getirmiyor. Sahip tam ekran bir uygulamadayken Ayarlar'a hiç ulaşamadı.
- macOS uygulama menüsüne kendiliğinden "Settings… ⌘," ekliyor ve ⌘, panele ulaşmadan onu yakalıyordu. Panel artık ⌘,'yi menüden önce yakalıyor, menü öğesi de aynı pencereyi açıyor.

**Elenen seçenekler:**
- *Gizli bir SwiftUI görünümünden `openSettings` çağırmak:* çalışabilir ama kırılgan, ve pencerenin hangi masaüstü alanında açılacağını yine kontrol edemiyor.

**İlgili sayfalar:** [[ayarlar-ve-kisayollar]], [[menu-cubugu-ajani]], [[panel-ve-yapistirma]]
