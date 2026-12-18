---
amac: Panoların şeritteki sırasının kullanıcı tarafından sürükleyerek belirlenmesi kararını kaydeder.
tur: karar
durum: aktif
tarih: 2026-12-17
kaynaklar: ["[[CLAUDE|CLAUDE.md]]"]
guncelleme: 2026-12-18
---

# Karar: Panolar sürükleyerek sıralanır

**Karar:**
- Pano çipleri sürüklenerek yer değiştirir. Sıra veritabanında `board.sortOrder` kolonunda tutulur (migration `v5-board-order`); eski panolar oluşturulma sırasını korur.
- Sürükleme Copia'nın kendi hareket takibiyle (`DragGesture`) yapılır, macOS sürükle-bırak sistemiyle değil. Tutulan çip imleçle birlikte kayar; kenarı komşu çipin ortasını geçince yalnızca o komşuyla yer değiştirir, her yer değiştirme hemen kaydedilir (2026-12-18).
- Sağ tık menüsünde "Move Left / Move Right" da var; sürüklemeden sıralamak isteyen için.
- "Clipboard History" çipi sabit, hep başta.
- Yedek dosyaları sırayı taşır; sıra alanı olmayan eski yedekler de açılır (sırası 0 sayılır).

**Neden:** Proje sahibi panoların yerini sürükleyerek değiştirmek istedi (2026-12-17). Sıra önceden yalnızca oluşturulma zamanına bağlıydı, değiştirilemiyordu.

**Elenen seçenekler:**
- Sırayı yalnızca bırakınca kaydetmek: sürükleme panel dışında bırakılınca ekrandaki sıra ile kayıtlı sıra ayrışıyordu.
- Sağ tık menüsüne yalnızca "Sola/Sağa taşı": istenen davranış sürüklemeydi; menü sadece ek yol olarak kaldı.
- macOS sürükle-bırakı (`onDrag`/`onDrop`): ikinci sürüklemede çalışmıyordu. SwiftUI önceki sürüklemenin veri sağlayıcısını yeniden kullanıyor, sürüklenen panonun kimliği bayatlıyordu; bırakınca sıralamak düzeltti ama görünüm basitti (2026-12-17).
- Apple'ın `reorderable()` API'si: macOS 27 gerektiriyor (dağıtım hedefi 14) ve sahip denediğinde iki çipin arasına denk getirmek zordu, çip bir seferde iki yer atlıyordu (2026-12-18).

**İlgili sayfalar:** [[panolar]], [[depolama-ve-arama]].
