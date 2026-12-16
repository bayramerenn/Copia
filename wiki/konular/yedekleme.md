---
amac: Şifreli iCloud yedeğinin ne zaman alındığını, nasıl şifrelendiğini ve geri yüklemenin nasıl çalıştığını özetler.
tur: konu
kaynaklar: ["[[CLAUDE|CLAUDE.md]]", "[[README]]"]
guncelleme: 2026-12-17
---
# Yedekleme

## Ne

Copia panoları ve kartları parolayla şifrelenmiş bir dosyaya yazar ve iCloud Drive › "Copia Backups" klasörüne koyar. Mac kaybolursa ya da değişirse bu dosyadan geri yüklenir. Karar: [[sifreli-icloud-yedek]].

- Motor: `Copia/Backup/BackupService.swift`
- Yedek parolası: `Copia/Backup/BackupPasswordStore.swift` (giriş anahtarlığı)
- İkinci şifreli kopya anahtarı: `Copia/Backup/BackupEscrow.swift`
- Otomatik yedek: `Copia/App/AppDelegate.swift` ("Auto-backup" bölümü)
- Ayarlar ekranı: `Copia/UI/SettingsView.swift` (Backup bölümü)

## Ne zaman alınır

- Günde **en fazla bir kez**, yalnızca yedek parolası belirlenmişse ve iCloud Drive açıksa.
- Açılışta ve 6 saatte bir, kendiliğinden; Touch ID gerekmez.
- İstisna: yedek parolası belirlenmeden önce kilitlenmiş ve ikinci kopyası henüz olmayan kart varsa yedek, bir Touch ID onayını bekler. O onayda eksik ikinci kopyalar hazırlanır, sonrası yine sorusuz.
- Ayarlar'daki "Back Up Now" her an yedek alır (gerekirse Touch ID ister).
- Otomatik yedek arka planda çalışır, paneli kilitlemez; hata olursa yalnızca log yazar, kullanıcıya soru sormaz.
- Klasörde en yeni 7 yedek kalır.
- **Değişiklik yoksa yedek alınmaz.** Her yedeğin içerik parmak izi (SHA-256) saklanır; aynıysa dosya yazılmaz. Aksi halde aynı yedekler, farklı eski yedekleri 7'lik sınırın dışına iterdi. Bir kartı yalnızca kullanmak (`lastUsedAt`) değişiklik sayılmaz. Kilitli kartlar ikinci kopyalarıyla karşılaştırılır, Touch ID gerekmez. Klasörde hiç yedek kalmamışsa içerik aynı olsa da yedek alınır.

## Şifreleme

- Parola PBKDF2-HMAC-SHA256 ile (rastgele tuz, 600 bin tur) bir AES-256 anahtarına çevrilir; dosya AES-GCM ile mühürlenir. Parolanın kendisi dosyaya yazılmaz.
- Dosya başlığı (sihirli sözcük, tuz, tur sayısı) da doğrulanır; başlıkla oynanırsa "yanlış parola" hatası alınır.
- Kilitli kartlar yedekte **ikinci şifreli kopya** olarak durur: kart kilitlenirken içeriği, yalnızca yedek parolasıyla açılan ayrı bir anahtara (escrow anahtarı) da mühürlenir. Bu anahtarın gizli yarısı diskte ve yedekte yalnızca parolayla şifreli durur; açık yarısı mühürlemek için yeter, bu yüzden kilitlemek yine soru sormaz.
- Parola değişince yalnızca escrow anahtarı yeni parolayla yeniden şifrelenir; kopyalar geçerli kalır. Parola kaldırılınca anahtar ve tüm kopyalar silinir.

## Geri yükleme

- Kimliği (id) zaten bulunan pano ve kartlar atlanır; aynı yedeği iki kez yüklemek kopya üretmez.
- Kilitli kartlar ikinci kopyadan açılır, eklenir ve hemen bu Mac'in kasa anahtarıyla yeniden kilitlenir.
- Yedeğin kurulu olmadığı bir Mac'te (yeni Mac) geri yükleme, parolayı ve escrow anahtarını o Mac'e de kurar; otomatik yedek orada hemen devam eder. Bu yol henüz denenmedi.
- Geri yükleme Touch ID istemez, yalnızca yedek parolasını ister.

## Tuzaklar

- **Yedek parolası unutulursa yedek açılamaz.** Sahibe parolayı Passwords uygulamasına kaydetmesi söylendi.
- Yedek parolası anahtarlıkta durduğu için otomatik yedek sormadan çalışır; parolayı değiştirmek veya kaldırmak Touch ID ister.
- Biçim sürümü değişirse eski sürümü okumaya devam edin; yedekler yıllarca saklanabilir.

**İlgili sayfalar:** [[sifreli-icloud-yedek]], [[kilitli-ogeler]], [[ayarlar-ve-kisayollar]], [[depolama-ve-arama]], [[gizlilik]]
