---
amac: Copia verisinin parolayla şifrelenmiş bir dosya olarak iCloud Drive'a yedeklenmesi kararını kaydeder.
tur: karar
durum: aktif
tarih: 2026-12-17
kaynaklar: ["[[CLAUDE|CLAUDE.md]]", "[[README]]"]
guncelleme: 2026-12-17
---
# Parolayla şifrelenmiş iCloud yedeği

**Karar:** Copia, panoları ve kartları (kilitli olanlar dahil) tek bir `.copiabackup` dosyasına yazar ve bu dosyayı iCloud Drive › "Copia Backups" klasörüne koyar. Dosya kullanıcının belirlediği **yedek parolasıyla** şifrelenir. Yedek günde en fazla bir kez kendiliğinden alınır, son 7 yedek tutulur. Geri yükleme Ayarlar › Backup'tan, parola girilerek yapılır. Ayrıntılar: [[yedekleme]].

**Neden:**
- Kasa anahtarı Secure Enclave'de ve yalnızca bu Mac'te çalışıyor ([[touch-id-kilit]]). Mac bozulursa ya da değişirse kilitli kartlar kalıcı olarak kayboluyordu. Sahip Copia'yı VPN ve veritabanı bilgileri için de kullanmak istediğinden bu kabul edilemez hale geldi.
- Parolayla şifrelenen yedek başka bir Mac'te açılabiliyor; geri yüklenen kilitli kartlar yeni Mac'in anahtarıyla yeniden kilitleniyor.
- Copia ağa çıkmıyor: yalnızca iCloud Drive klasörüne dosya yazıyor, eşitlemeyi macOS yapıyor. [[yalnizca-yerel-veri]] kararının ruhu korunuyor.

**Elenen seçenekler:**
- *Veritabanı dosyasını doğrudan iCloud'a koymak:* kilitli kartlar başka Mac'te açılamaz, ayrıca çalışan SQLite dosyası eşitlenirken bozulabilir.
- *Mac'in Passwords uygulamasını kullanmak:* kullanıcı adı/şifre için iyi, ama host, port, DB adı gibi serbest alanlar yok; alanları ayrı ayrı kopyalamak zahmetli.
- *Parolasız, Secure Enclave anahtarlı yedek:* yalnızca aynı Mac'te açılır; amaç olan "Mac kaybında kurtarma"yı sağlamaz.

**Ek karar (2026-12-17): ikinci şifreli kopya.** Kilitli kart varken yedek önceleri Touch ID ile açılan bir oturumu bekliyordu; kullanıcı gün boyunca Touch ID kullanmazsa hiç yedek alınmıyordu. Artık kart kilitlenirken içeriği, yedek parolasıyla korunan ayrı bir anahtara da mühürleniyor ("escrow" kopyası). Yedek kilitli kartları açmadan bu kopyaları taşıyor, böylece Touch ID gerekmiyor. Kopyalar yedek dosyasıyla aynı parolayla korunduğu için koruma zayıflamıyor. Elenen seçenek: yedeği yalnızca Touch ID anlarında almak (yedeksiz günler bırakıyordu).

**Ek karar (2026-12-17): değişmeyen içerik yedeklenmez.** 7 yedek sınırı yüzünden her gün aynı yedeği almak, farklı eski yedekleri siler ve geri dönülebilecek geçmişi kısaltır. Elenen seçenek: her gün koşulsuz yedek.

**İlgili sayfalar:** [[yedekleme]], [[kilitli-ogeler]], [[touch-id-kilit]], [[yalnizca-yerel-veri]], [[gizlilik]]
