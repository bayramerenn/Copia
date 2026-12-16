---
amac: Panoların şeritteki sırasının kullanıcı tarafından sürükleyerek belirlenmesi kararını kaydeder.
tur: karar
durum: aktif
tarih: 2026-12-17
kaynaklar: ["[[CLAUDE|CLAUDE.md]]"]
guncelleme: 2026-12-17
---

# Karar: Panolar sürükleyerek sıralanır

**Karar:**
- Pano çipleri sürüklenerek yer değiştirir. Sıra veritabanında `board.sortOrder` kolonunda tutulur (migration `v5-board-order`); eski panolar oluşturulma sırasını korur.
- Yer değiştirme sürükleme çipin üstüne gelir gelmez olur ve hemen kaydedilir; bırakma ayrıca bir şey yapmaz.
- "Clipboard History" çipi sabit, hep başta.
- Yedek dosyaları sırayı taşır; sıra alanı olmayan eski yedekler de açılır (sırası 0 sayılır).

**Neden:** Proje sahibi panoların yerini sürükleyerek değiştirmek istedi (2026-12-17). Sıra önceden yalnızca oluşturulma zamanına bağlıydı, değiştirilemiyordu.

**Elenen seçenekler:**
- Sırayı yalnızca bırakınca kaydetmek: sürükleme panel dışında bırakılınca ekrandaki sıra ile kayıtlı sıra ayrışıyordu.
- Sağ tık menüsüne "Sola/Sağa taşı": istenen davranış sürüklemeydi.

**İlgili sayfalar:** [[panolar]], [[depolama-ve-arama]].
