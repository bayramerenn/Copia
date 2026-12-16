---
amac: Saklama süresi dolsa bile bir panoya (board) konmuş öğelerin silinmemesi kararını kaydeder.
tur: karar
durum: aktif
tarih: 2026-12-16
kaynaklar: ["[[CLAUDE|CLAUDE.md]]", "commit 34cd3d2"]
guncelleme: 2026-12-17
---
# Pano öğeleri budanmaz

**Karar:** Geçmiş budaması (`prune`, `Copia/Storage/ClipRepository.swift`) artık bir panoya atanmış öğeleri silmiyor. Budamanın dışında kalanlar: sabitlenmiş öğeler ve herhangi bir panodaki öğeler.

**Neden:**
- Commit mesajındaki gerekçe: panolar kalıcı bir arşiv gibi davranmalı, geçmiş ise kısa ömürlü kalabilmeli. Kullanıcı kısa bir saklama süresi seçse bile özenle düzenlediği panolar kaybolmamalı.

**Aynı committe gelen ilgili karar: kart başlıkları**
- Kartlara başlık verilebiliyor (⌘R veya "Rename…"). Başlık kart başlığındaki tür etiketinin yerini alıyor ve aranabiliyor (FTS indeksi başlık sütunuyla yeniden kuruldu).
- Başlıklar kilitli kartlarda bile şifrelenmiyor. Bu bilinçli bir tercih olarak commit mesajında yazıyor. Gerekçesi yazılmamış. Muhtemel neden, kilitli kartın kim olduğunu görmeden de bulunabilmesi. Sahibin teyidi gerekir (bkz. [[acik-sorular]]).

**Elenen seçenekler:** Kayıtlı değil.

**İlgili sayfalar:** [[panolar]], [[sonsuz-gecmis]], [[depolama-ve-arama]], [[touch-id-kilit]], [[fts5-arama]]
