---
amac: Pano değişikliklerinin bildirim yerine 0,4 saniyelik yoklamayla yakalanma kararını kaydeder.
tur: karar
durum: aktif
tarih: 2026-07-11
kaynaklar: ["[[CLAUDE|CLAUDE.md]]", "README.md"]
guncelleme: 2026-12-17
---
# changeCount yoklaması (0,4 sn)

**Karar:** `Copia/Clipboard/ClipboardMonitor.swift`, `NSPasteboard.general.changeCount` değerini yaklaşık 0,4 saniyede bir kontrol eder. Değer değiştiyse yeni içerik okunur.

**Neden:**
- macOS'ta pano değişince haber veren bir bildirim yok. Paste benzeri tüm uygulamalar bu yolla çalışıyor.
- 0,4 sn, yakalama gecikmesi ile CPU kullanımı arasında bir denge. Değerin ölçüme dayanıp dayanmadığı kayıtlı değil.

**Yan kararlar:**
- Uygulamanın kendi yazdığı içerik tekrar yakalanmasın diye `markOwnChange()` var.
- İki yoklama arasına düşen taze kopya kaybolmasın diye panel açılmadan hemen önce `checkNow()` çağrılır.

**Elenen seçenekler:** Kayıtlı değil. (Daha kısa/uzun aralık veya uyarlanabilir aralık denendi mi, bilinmiyor.)

**İlgili sayfalar:** [[pano-yakalama]], [[mimari]], [[gizlilik]]
