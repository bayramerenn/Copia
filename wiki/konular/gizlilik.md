---
amac: Copia'nın gizlilik ilkelerini ve hiçbir değişikliğin bozmaması gereken kuralları listeler.
tur: konu
kaynaklar: ["[[CLAUDE|CLAUDE.md]]", "[[README]]"]
guncelleme: 2026-12-19
---

# Gizlilik

Pano yöneticisi kullanıcının kopyaladığı her şeyi görür: parolalar, tokenlar, kişisel mesajlar. Bu yüzden gizlilik bir özellik değil, ürünün temelidir.

## İlkeler

- **Yalnızca yerel:** her şey Mac'te, yerel SQLite ve `blobs/` klasöründe durur. Ağ bağlantısı, hesap, bulut eşitleme, telemetri, çökme raporu gönderimi yok. Karar: [[yalnizca-yerel-veri]]. Tek istisna isteğe bağlı yedek: parolayla şifrelenmiş dosya iCloud Drive klasörüne yazılır ([[yedekleme]]).
- **Gizli içerik alınmaz:** parola yöneticilerinin `org.nspasteboard.ConcealedType` ile işaretlediği içerik kaydedilmez (Ayarlar'da kapatılabilir, varsayılan açık). Kontrol `Copia/Clipboard/PasteboardReader.swift` içinde, herhangi bir şey diske yazılmadan **önce** yapılır.
- **Yok sayılan uygulamalar:** listedeki uygulamalardan kopyalanan hiçbir şey saklanmaz. Varsayılan liste Anahtarlık Erişimi ve Parolalar uygulamasıdır (`Copia/Support/AppSettings.swift`).
- **Kilitli öğeler:** hassas öğe şifrelenir, aramadan çıkar, Touch ID ister. Bkz. [[kilitli-ogeler]].
- **Silinen gerçekten silinir:** `PRAGMA secure_delete = ON` silinen veriyi dosyada sıfırlar; kayıt silinince blob dosyası da silinir. Bkz. [[depolama-ve-arama]].
- **Kendi yazdığını tekrar yakalamaz:** Copia panoya yazınca `markOwnChange()` çağrılır; çözülmüş kilitli içerik ayrıca `ConcealedType` ile işaretlenir.

## Asla loglanmayacaklar

- Pano içeriği, önizleme, başlık, dosya yolları, URL'ler.
- Çözülmüş (revealed) kilitli içerik, `secret` verisi, anahtar baytları, `LAContext`.
- İçerik özeti (`contentHash`) ve kaynak uygulamayla birlikte zaman damgası gibi kullanıcı davranışını ele veren ayrıntılar.

Mevcut loglar (`NSLog("Copia: ...")`) yalnızca işlem adını ve hata nesnesini yazar. Yeni log eklerken hata mesajının içerik taşımadığından emin olun.

## Bozulmaması gereken değişmezler

1. Uygulama ağa çıkmaz; ağ kütüphanesi, analitik veya güncelleme denetleyicisi eklenmez (eklenecekse önce karar sayfası yazılır).
2. Gizli işaretli içerik ve yok sayılan uygulamaların içeriği **hiçbir aşamada** diske (veritabanı ya da blob) yazılmaz.
3. Kilitli öğenin düz metni veritabanında, FTS indeksinde veya `blobs/` içinde kalmaz; sadece `secret` ve `.sealed` dosyası olarak durur.
4. Kilitli öğenin `contentHash`'i düz içerikten türetilmez.
5. Kilitlemek soru sormaz; çözmek her zaman doğrulanmış oturum ister.
6. Çözülmüş içerik yalnızca bellekte tutulur ve oturum kilitlenince atılır.
7. Kilitli öğe panel dışına sürüklenemez ve doğrulama olmadan panoya yazılamaz.
8. Oturum ekran kilidi, ekran koruyucu ve uykuda hemen kilitlenir.
9. Uygulama kilidini kapatmak doğrulama ister.
10. `secure_delete` açık kalır.
11. App Sandbox kapalı kalır (otomatik yapıştırma için gerekli); bu gizlilik açığı değildir ama kod bu yetkiyi pano dışında kullanmamalıdır.

## Bilinen sınırlar

- Kart başlıkları şifrelenmez.
- Secure Enclave olmayan Mac'lerde koruma daha zayıftır.
- Yakalama 0,4 sn'de bir yoklamayla yapılır; gizli işaret koymayan bir uygulamadan kopyalanan parola, yok sayılan listede değilse kaydedilir.

**İlgili sayfalar:** [[kilitli-ogeler]], [[pano-yakalama]], [[depolama-ve-arama]], [[ayarlar-ve-kisayollar]], [[urun]], [[yalnizca-yerel-veri]], [[touch-id-kilit]]

Uzak masaüstü ve ekran paylaşımında içeriğin görünmesi ayrı bir sayfada: [[uzak-masaustu]].
