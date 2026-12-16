---
amac: Pano geçmişinin varsayılan olarak hiç silinmemesi kararını kaydeder.
tur: karar
durum: aktif
tarih: 2026-12-16
kaynaklar: ["[[CLAUDE|CLAUDE.md]]", "commit 06649da"]
guncelleme: 2026-12-17
---
# Geçmiş varsayılan olarak sonsuza kadar tutulur

**Karar:** `historyRetention` ayarının varsayılanı "bir ay"dan "sonsuza kadar"ya çevrildi (`Copia/Support/AppSettings.swift`). Kullanıcı Ayarlar'da daha kısa bir süre (gün, hafta, ay, yıl) seçmedikçe hiçbir öğe otomatik silinmiyor.

**Neden:**
- Commit mesajına göre amaç, öğelerin kullanıcı istemeden budanmaması. Pano yöneticisinin değeri eski içeriği geri bulabilmekte.
- Daha önce kendi süresini seçmiş kullanıcıların tercihi korunuyor. Yalnızca varsayılan değişti.

**Bilinen tutarsızlık:** README hâlâ "old items are pruned automatically" diyor. Bu ancak kullanıcı bir süre seçtiyse doğru (bkz. [[acik-sorular]]).

**Sonraki ilgili karar:** Aynı gün budamanın panodaki öğelere hiç dokunmaması kararı alındı (bkz. [[pano-ogeleri-korunur]]). Sabitlenen öğeler zaten baştan beri korunuyordu.

**Elenen seçenekler:** Önceki varsayılan olan "bir ay" terk edildi. Başka bir ara değer düşünüldü mü, kayıtlı değil.

**İlgili sayfalar:** [[depolama-ve-arama]], [[ayarlar-ve-kisayollar]], [[fts5-arama]], [[blob-deposu]]
