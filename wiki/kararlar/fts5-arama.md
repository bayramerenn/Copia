---
amac: Aramanın SQLite FTS5 ile yapılması ve FTS5'in yetmediği durumdaki LIKE yedeğinin kararını kaydeder.
tur: karar
durum: aktif
tarih: 2026-07-11
kaynaklar: ["[[CLAUDE|CLAUDE.md]]", "README.md", "commit ccfe603", "commit 34cd3d2"]
guncelleme: 2026-12-17
---
# FTS5 ile arama

**Karar:** Arama, `clipItem` tablosuyla trigger'lar üzerinden senkron tutulan bir FTS5 sanal tablosunda önek eşlemesiyle yapılır ("keyc" → "Keycloak"). Sorgu `Copia/Storage/ClipRepository.swift` içinde. Panelde yazmaya başlamak doğrudan aramaya dönüşür. Tür, uygulama ve pano için filtre token'ları var.

**Neden:**
- Geçmiş sonsuza kadar tutulabildiği için (bkz. [[sonsuz-gecmis]]) satır sayısı büyüyebiliyor. Tam metin indeksi her tuşta hızlı sonuç veriyor.
- GRDB, FTS5 senkronizasyonunu hazır sunuyor.

**Sonradan yapılan düzeltmeler (2026-12-16, ccfe603):**
- Pano filtresi sonuç limitinden önce SQL'de uygulanıyor. Önceden eşleşmeler limitte kesiliyordu.
- Sonuçlar, son kullanılanlar listesiyle aynı şekilde önce sabitlenenler olacak biçimde sıralanıyor.
- Sorguda FTS5'in indeksleyebileceği karakter yoksa ("://", "@" gibi) düz `LIKE` eşlemesine düşülüyor.
- Her tuşta yalnızca öğe listesi yeniden sorgulanıyor.

**Sonraki değişiklik:** 34cd3d2 ile kart başlıkları FTS indeksine eklendi (indeks yeniden kuruldu). Kilitli öğeler indeks dışında kalıyor (bkz. [[touch-id-kilit]]).

**Elenen seçenekler:** Yalnızca `LIKE` ile arama tek başına yeterli görülmedi, yedek olarak kaldı. Başka bir arama motoru düşünüldü mü, kayıtlı değil.

**İlgili sayfalar:** [[depolama-ve-arama]], [[panel-ve-yapistirma]], [[pano-ogeleri-korunur]]
