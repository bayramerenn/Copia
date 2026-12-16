---
amac: Hedef uygulama Finder olduğunda sentetik ⌘V gönderilmemesi kararını kaydeder.
tur: karar
durum: aktif
tarih: 2026-12-16
kaynaklar: ["[[CLAUDE|CLAUDE.md]]", "commit 829be9c"]
guncelleme: 2026-12-17
---
# Finder'a otomatik yapıştırma yok

**Karar:** `Copia/Clipboard/Paster.swift`, hedef uygulama Finder ise öğeyi yalnızca panoya kopyalar, ⌘V üretmez.

**Neden:**
- Finder, metin yapıştırmayı açık klasörde "Pasted …" adlı bir dosyaya çeviriyor. Koddaki notta "which is never what the user meant" diye yazıyor.

**Elenen seçenekler:** Kayıtlı değil. (Kullanıcıya ayar olarak sunmak düşünüldü mü, bilinmiyor.)

**İlgili sayfalar:** [[panel-ve-yapistirma]], [[odak-calmayan-panel]], [[touch-id-kilit]]
