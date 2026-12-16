---
amac: Büyük içeriklerin (görsel, dosya) veritabanı yerine ayrı dosyalarda tutulması kararını kaydeder.
tur: karar
durum: aktif
tarih: 2026-07-11
kaynaklar: ["[[CLAUDE|CLAUDE.md]]", "README.md", "commit ccfe603"]
guncelleme: 2026-12-17
---
# Blob deposu

**Karar:** Görsel ve dosya gibi büyük içerikler `Copia/Storage/BlobStore.swift` ile `~/Library/Application Support/Copia/blobs/` klasörüne dosya olarak yazılır. Veritabanında yalnızca yolu tutulur.

**Neden:**
- SQLite dosyasını küçük ve hızlı tutmak. Metin ve FTS indeksi büyük ikili veriyle şişmiyor.
- Tekilleştirme `contentHash` ile yapılıyor, ama yalnızca en son kayda karşı: aynı içerik art arda kopyalanırsa yeni satır açılmaz, eskisinin `lastUsedAt` değeri güncellenir. Araya başka kopya girerse aynı içerik yeni satır (ve yeni blob) olarak kaydedilir.

**Sonradan yapılan düzeltmeler (2026-12-16, ccfe603):**
- Ardışık kopya tespit edildiğinde yeni yazılan blob dosyası siliniyor. Önceden `blobs/` içinde sahipsiz dosyalar kalıyordu.
- Görseller yakalama anında PNG'ye çevriliyor. Önceden TIFF baytları `.png` uzantısıyla saklanıp PNG gibi geri yapıştırılıyordu.
- Kilitli öğelerin blob'u şifreli `.sealed` dosyayla değiştiriliyor (bkz. [[touch-id-kilit]]).

**Elenen seçenekler:** Kayıtlı değil. (Blob'ları SQLite içinde BLOB sütunu olarak tutmak düşünüldü mü, bilinmiyor.)

**İlgili sayfalar:** [[depolama-ve-arama]], [[pano-yakalama]], [[yalnizca-yerel-veri]]
