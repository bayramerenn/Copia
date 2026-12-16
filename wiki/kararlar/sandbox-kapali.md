---
amac: App Sandbox'ın neden kapalı olduğunu ve neden açılmaması gerektiğini kaydeder.
tur: karar
durum: aktif
tarih: 2026-07-11
kaynaklar: ["[[CLAUDE|CLAUDE.md]]", "README.md", "CONTRIBUTING.md"]
guncelleme: 2026-12-17
---
# App Sandbox kapalı

**Karar:** Xcode projesinde `ENABLE_APP_SANDBOX = NO`. CLAUDE.md, README ve CONTRIBUTING aynı uyarıyı yapıyor: açmayın.

**Neden:**
- Otomatik yapıştırma, öndeki uygulamaya sentetik ⌘V (CGEvent) göndererek çalışıyor. Bunun için Erişilebilirlik izni gerekiyor. Sandbox içinde başka uygulamaya olay göndermek mümkün değil.
- Erişilebilirlik izni yoksa uygulama çökmüyor, yalnızca kopyalıyor. Kullanıcı yapıştırmayı elle yapıyor.

**Sonuçları:**
- Mac App Store dağıtımı bu yapıyla pratikte kapalı (App Store sandbox ister). Dağıtım kanalı henüz belirlenmedi (bkz. [[acik-sorular]]).
- Hardened Runtime ve notarization ayarları projede görünmüyor.

**Elenen seçenekler:** Sandbox açık kalıp yalnızca "panoya kopyala" ile yetinmek. Bu, ürünün ana vaadini (her yere doğrudan yapıştırma) bozardı. Açık bir tartışma kaydı yok, gerekçe dokümanlardan çıkarıldı.

**İlgili sayfalar:** [[panel-ve-yapistirma]], [[odak-calmayan-panel]], [[gizlilik]], [[teknoloji-yigini]]
