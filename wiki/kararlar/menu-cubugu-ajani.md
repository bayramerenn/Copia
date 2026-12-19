---
amac: Uygulamanın Dock simgesi olmadan menü çubuğu ajanı olarak çalışması kararını kaydeder.
tur: karar
durum: aktif
tarih: 2026-07-11
kaynaklar: ["[[CLAUDE|CLAUDE.md]]", "README.md", "commit 829be9c"]
guncelleme: 2026-12-20
---
# Menü çubuğu ajanı

**Karar:** Copia Dock'ta görünmez (`LSUIElement = YES`). Menü çubuğunda logonun tek renkli siluetiyle yaşar (2026-12-20'ye kadar sistemin pano simgesiydi, bkz. [[uygulama-ikonu]]). `Copia/App/CopiaApp.swift` yalnızca MenuBarExtra ve Ayarlar sahnelerini sağlar. Asıl giriş noktası global kısayol (⌘⇧V). Varsayılan olarak girişte açılıyor.

**Neden:**
- Pano yöneticisi sürekli arka planda çalışan bir yardımcı. Dock'ta yer kaplaması ve ⌘Tab listesine girmesi istenmiyor.

**Sonradan eklenen (2026-12-16, 829be9c):** Uygulama zaten çalışırken yeniden açılırsa (Finder veya Spotlight'tan) panel gösteriliyor. Böylece menü çubuğu simgesi gizlense bile uygulamaya ulaşılabiliyor.

**Elenen seçenekler:** Kayıtlı değil.

**İlgili sayfalar:** [[mimari]], [[ayarlar-ve-kisayollar]], [[panel-ve-yapistirma]], [[teknoloji-yigini]]
