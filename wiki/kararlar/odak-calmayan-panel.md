---
amac: Panelin odak çalmayan bir NSPanel olması ve yapıştırma için önceki uygulamanın saklanması kararını kaydeder.
tur: karar
durum: aktif
tarih: 2026-07-11
kaynaklar: ["[[CLAUDE|CLAUDE.md]]", "README.md"]
guncelleme: 2026-12-17
---
# Odak çalmayan panel

**Karar:** ⌘⇧V ile açılan panel, `.nonactivatingPanel` stilinde bir `NSPanel` (`Copia/UI/ClipboardPanel.swift`). Açıldığı anda öndeki uygulama `previousApp` olarak saklanır. Öğe seçilince `Copia/Clipboard/Paster.swift` o uygulamayı öne getirir ve ⌘V üretir.

**Neden:**
- Kullanıcı yazdığı uygulamadan kopma hissi yaşamamalı. README'deki vaat: "The panel never steals focus".
- Yapıştırmanın doğru yere gitmesi için hedef uygulamanın panel açılmadan önce bilinmesi gerekiyor.
- Panel yine de klavye girişi alabiliyor (arama, ok tuşları). Bunun için panel key pencere olabiliyor ama uygulamayı aktive etmiyor.

**Sonradan eklenen istisnalar:**
- Erişilebilirlik izni yoksa ya da ayarlarda hedef "panoya" seçiliyse yalnızca kopyalanır.
- Hedef Finder ise ⌘V gönderilmez (bkz. [[finder-yapistirma-yok]]).

**Elenen seçenekler:** Kayıtlı değil.

**İlgili sayfalar:** [[panel-ve-yapistirma]], [[sandbox-kapali]], [[ayarlar-ve-kisayollar]], [[teknoloji-yigini]]
