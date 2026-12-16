---
name: migration-ekle
description: Copia veritabanına (GRDB + FTS5) güvenli bir şema değişikliği ekler. Yeni kolon, tablo, indeks ya da FTS değişikliği gerektiğinde kullan.
---

# Migration ekle

Veritabanı proje sahibinin gerçek pano geçmişini taşıyor (`~/Library/Application Support/Copia/paste.sqlite`). Bozulursa geri dönüş yok.

## Kurallar

1. **Eski migration'a asla dokunma.** `Copia/Storage/Database.swift` içinde `AppDatabase.migrator`'a yalnızca en sona yeni bir `registerMigration` eklenir. Ad biçimi mevcutlarla aynı: `vN-kisa-ad` (son ad için `grep registerMigration Copia/Storage/Database.swift`).
2. **Var olan veriyle çalışmalı.** Yeni kolon ya `NULL` olabilmeli ya da varsayılan değeri olmalı. Eski satırları dolduran bir adım gerekiyorsa aynı migration içinde yap.
3. **FTS'i unutma.** Aranan bir alanı değiştiriyorsan FTS tablosunun ve tetikleyicilerin de güncel kaldığını doğrula. Kilitli öğelerin düz metin alanları boş kalmalı; yeni bir metin alanı ekliyorsan kilitlemede o da temizlenmeli (bkz. `wiki/konular/kilitli-ogeler.md`).
4. **Model ve depo:** `ClipItem` / `Board` kodlama anahtarlarını ve `ClipRepository` sorgularını aynı commit'te güncelle. Yeni her öğeye İngilizce `///` doküman yorumu.
5. **Geri dönüş yok:** GRDB yeni migration'ı uyguladıktan sonra eski bir sürüm veritabanını açarken hata verebilir. Bunu proje sahibine söyle.

## Deneme

1. Derle (`derle-ve-dene` skill'i).
2. Gerçek veritabanıyla açmadan önce proje sahibine sor ve yedek öner: `cp -R ~/Library/Application\ Support/Copia <scratchpad>/copia-yedek` (onayla).
3. Açılışta migration'ın hatasız geçtiğini, eski öğelerin göründüğünü, aramanın ve kilitli öğelerin çalıştığını dene.

## Wiki

- `wiki/konular/depolama-ve-arama.md`: kolon listesi yazma; yalnızca yeni davranışı ve nedenini yaz.
- Şema değişikliği bir karar içeriyorsa `wiki/kararlar/` altında sayfa aç.
- `wiki/log.md` kaydı.
