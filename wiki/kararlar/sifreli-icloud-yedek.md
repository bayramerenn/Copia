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

**Bilinen sınır:** Kilitli kart varsa yedek, kartları çözebilmek için Touch ID ile açılan bir oturumu bekliyor. Bunu kaldıracak "ikinci şifreli kopya" önerisi [[acik-sorular]] sayfasında bekliyor.

**İlgili sayfalar:** [[yedekleme]], [[kilitli-ogeler]], [[touch-id-kilit]], [[yalnizca-yerel-veri]], [[gizlilik]]
