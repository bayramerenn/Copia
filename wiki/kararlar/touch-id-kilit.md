---
amac: Hassas öğelerin Secure Enclave anahtarıyla şifrelenip Touch ID ile açılması kararını kaydeder.
tur: karar
durum: aktif
tarih: 2026-12-16
kaynaklar: ["[[CLAUDE|CLAUDE.md]]", "README.md", "commit 829be9c"]
guncelleme: 2026-12-17
---
# Touch ID ile kilitli öğeler

**Karar:** Kullanıcı bir öğeyi kilitleyebilir (⌘L veya kart menüsü) ya da "güvenli pano"ya bırakabilir. Kilitli öğe ECDH P-256 + AES-GCM ile şifrelenir (`Copia/Security/SecureVault.swift`). Özel anahtar Secure Enclave'de, `.userPresence` korumasının arkasında durur. Açmak Touch ID veya giriş parolası ister. İsteğe bağlı olarak tüm panelin açılışı da Touch ID'ye bağlanabilir.

**Neden:**
- Kilitleme yalnızca açık anahtarla yapılıyor. Böylece güvenli panoya bırakmak gibi işlemler kullanıcıya soru sormadan yapılabiliyor. Doğrulama yalnızca okurken gerekiyor.
- Kilitli öğenin düz metin sütunları temizleniyor. Böylece FTS indeksinden de düşüyor, blob'u şifreli `.sealed` dosyayla değişiyor.
- SQLite `secure_delete` açıldı. Silinen düz metin diskte boş sayfalarda kalmasın diye.
- `Copia/Security/SecuritySession.swift` tek doğrulamayla ayarlanabilir bir süre açık kalıyor. Ekran kilidi, ekran koruyucu, uyku veya kullanıcı değişiminde tekrar kilitleniyor. Her öğede tekrar Touch ID sormamak için.

**Aynı committe gelen yan kararlar:**
- Gizli kilitli öğeye ilk tık yalnızca gösterir, ikinci tık yapıştırır.
- Yapıştırılan kilitli öğe panoya "concealed" işaretiyle yazılır ve varsayılan olarak 60 sn sonra temizlenir.
- Panel açılışı için Touch ID ayarını kapatmak da Touch ID ister.
- Finder'a ⌘V gönderilmez (bkz. [[finder-yapistirma-yok]]).

**Bilinen sınır:** Secure Enclave olmayan Mac'lerde özel anahtar giriş anahtar zincirinde tutuluyor. Bu daha zayıf: diğer uygulamalara karşı koruyor, uygulamanın kendi sürecine karşı korumuyor (kod içi notta yazılı). Kart başlıkları kilitli kartlarda da şifrelenmiyor (bkz. [[pano-ogeleri-korunur]]).

**Elenen seçenekler:** Kayıtlı değil. (Simetrik anahtarı doğrudan anahtar zincirinde tutmak gibi seçeneklerin tartışması yok. Açık/özel anahtar ayrımının sebebi yukarıdaki "sormadan kilitleme" ihtiyacı.)

**İlgili sayfalar:** [[kilitli-ogeler]], [[gizlilik]], [[panolar]], [[sandbox-kapali]], [[fts5-arama]]
