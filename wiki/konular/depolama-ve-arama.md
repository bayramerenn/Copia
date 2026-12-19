---
amac: Kopyalanan öğelerin nerede, nasıl saklandığını, nasıl arandığını ve ne zaman silindiğini özetler.
tur: konu
kaynaklar: ["[[CLAUDE|CLAUDE.md]]", "[[README]]"]
guncelleme: 2026-12-20
---

# Depolama ve arama

## Ne var, nerede

- **Veritabanı:** `~/Library/Application Support/Copia/paste.sqlite`. GRDB'nin `DatabaseQueue`'su ile açılır (tek bağlantı, yazmalar sırayla). Kurulum ve şema: `Copia/Storage/Database.swift`.
- **Büyük içerik (blob):** resim, RTF/HTML ve kilitli öğelerin şifreli dosyaları `.../Copia/blobs/` altında durur. Veritabanında yalnızca göreli yol (`blobs/<uuid>.<uzantı>`) tutulur. Bkz. `Copia/Storage/BlobStore.swift`, karar: [[blob-deposu]].
- **Küçük resimler:** her PNG görselin yanında en fazla 640 piksel genişlikte bir `<uuid>.thumb.jpg` durur. Panel tam görseli değil bunu okur; büyük ekran görüntülerinde kaydırma bu yüzden akıcı. Yakalarken yazılır, yoksa ilk gösterimde üretilir. Bellekte en fazla 40 MB'lık bir önbellek tutulur, fazlası atılır. Kilitli görselin küçük resmi tutulmaz: kilitlenince dosya ve bellekteki kopya silinir, açılan kilitli görselin küçük resmi yalnızca kartın kendisinde durur. Açılışta yarım kalmış geçici dosyalar ve görseli silinmiş küçük resimler temizlenir. Bkz. `Copia/Storage/ThumbnailStore.swift`, `Copia/UI/ThumbnailCache.swift`.
- **Tüm okuma/yazma:** `Copia/Storage/ClipRepository.swift`. Modeller: `Copia/Storage/ClipItem.swift`, `Copia/Storage/Board.swift`.
- Açılışta `PRAGMA secure_delete = ON` çalışır: silinen veri dosyada sıfırlarla ezilir. Kilitlenen bir öğenin eski düz metni dosyanın boş sayfalarında kalmasın diye vardır. Kaldırmayın.

## Migration disiplini

- Şema sürümlü migration'larla kurulur (`AppDatabase.migrator`).
- **Kural:** yayınlanmış bir migration'ı asla değiştirmeyin; her şema değişikliği için **yeni** bir migration ekleyin. Kullanıcıların diskindeki veritabanı eski migration'ları zaten çalıştırdı; eskisini düzenlerseniz o makinelerde hiç çalışmaz ya da şema ayrışır.
- FTS tablosuna yeni sütun gerekirse tablo silinip yeniden kurulur (örnek: başlıkların aranabilir olması için yapılan migration). Bunu da yeni migration olarak yapın.

## Tekilleştirme (contentHash)

- Her öğenin içeriğinden SHA-256 özeti (`contentHash`) hesaplanır (`Copia/Clipboard/PasteboardReader.swift`).
- `insert` yalnızca **en son kullanılan** öğeyle karşılaştırır: aynıysa yeni kayıt açılmaz, eskisinin `lastUsedAt`'i güncellenir ve yeni yazılmış blob dosyası silinir (yetim dosya kalmasın). Yani sadece art arda aynı kopyalar birleşir; araya başka kopya girerse yeni kayıt oluşur.
- Kilitli öğelerin özeti rastgele (`locked:<uuid>`) olur; kısa sırların özetten kaba kuvvetle bulunmasını engeller. Bu yüzden kilitli öğe hiçbir şeyle tekilleşmez. Bkz. [[kilitli-ogeler]].

## Arama (FTS5)

- FTS5, SQLite'ın tam metin arama modülüdür. `clipItem_fts` tablosu `clipItem`'a tetikleyicilerle bağlıdır; başlık, içerik, önizleme ve kaynak uygulama adı aranır. Karar: [[fts5-arama]].
- Önek araması yapılır: "keyc" → "Keycloak".
- Sorguda FTS'nin indeksleyebileceği harf yoksa ("://", "@" gibi) düz `LIKE` alt dize aramasına düşülür; `%` ve `_` kaçışlanır.
- **Filtre belirteçleri** (arama çubuğundaki çipler): tür, uygulama, pano (`Copia/UI/SearchToken.swift`). SQL'de `LIMIT`'ten **önce** uygulanır, yoksa eşleşmeler kesilir.
- Sıralama her yerde aynı: önce sabitlenenler, sonra en son kullanılan. Arama ile normal liste bu sırayı paylaşmalı.
- Kilitli öğelerin metin sütunları boş olduğu için aramada çıkmazlar; **başlıkları ise şifrelenmez ve aranabilir**.

## Saklama süresi (retention)

- Varsayılan "sonsuza dek" ([[sonsuz-gecmis]]); kullanıcı gün/hafta/ay/yıl seçebilir (`Copia/Support/AppSettings.swift`).
- Temizlik (`prune`) uygulama açılışında ve her yeni yakalamadan sonra çalışır (`Copia/App/AppDelegate.swift`).
- **Hayatta kalanlar:** sabitlenmiş öğeler ve bir panoya atanmış öğeler hiç silinmez ([[pano-ogeleri-korunur]]). Yaş `createdAt`'e göre ölçülür, `lastUsedAt`'e göre değil.
- Silinen her kaydın blob dosyası da silinir.

## Tuzaklar

- Blob yolu her zaman göreli tutulmalı; mutlak yol yazarsanız kullanıcı adı/dizin değişince bozulur.
- Bir kaydı silen her yol blob'unu da silmeli; aksi halde `blobs/` klasöründe yetim dosya birikir. Bütün silmeler `ClipRepository` içindeki tek bir yardımcıdan geçer; o yardımcı küçük resmi de (dosya ve bellek) siler.
- "Geçmişi sil" (`deleteAll`) iki türlüdür: biri saklama temizliği gibi sabitlenmiş ve pano öğelerini korur, diğeri (yalnızca Ayarlar'da) her şeyi siler. Ayrıntı: [[panolar]].

**İlgili sayfalar:** [[mimari]], [[pano-yakalama]], [[panolar]], [[kilitli-ogeler]], [[gizlilik]], [[fts5-arama]], [[blob-deposu]], [[sonsuz-gecmis]], [[pano-ogeleri-korunur]]
