---
amac: Tüm verinin yalnızca kullanıcının Mac'inde tutulması, ağ/hesap/telemetri olmaması kararını kaydeder.
tur: karar
durum: aktif
tarih: 2026-07-11
kaynaklar: ["[[CLAUDE|CLAUDE.md]]", "README.md"]
guncelleme: 2026-12-20
---
# Yalnızca yerel veri

**Karar:** Pano geçmişi `~/Library/Application Support/Copia/` altında yerel bir SQLite dosyasında ve blob klasöründe durur. Uygulamada ağ isteği, hesap, senkronizasyon veya telemetri yok. README bunu özellik olarak yazıyor: "No network, no accounts, no telemetry."

**Neden:**
- Pano, parola ve kişisel veri gibi en hassas içeriği taşıyor. Dışarı hiçbir şey gitmemesi gizlilik vaadinin temeli.
- Altyapı basit kalıyor: sunucu yok, kimlik doğrulama yok.

**Sonuçları:**
- Cihazlar arası canlı senkronizasyon yok.
- 2026-12-17 itibarıyla isteğe bağlı bir istisna var: kullanıcı yedek parolası belirlerse Copia, parolayla şifrelenmiş bir yedek dosyasını iCloud Drive klasörüne yazıyor ([[sifreli-icloud-yedek]]). Copia yine ağa çıkmıyor; dosyayı macOS eşitliyor.
- 2026-12-20 itibarıyla ikinci istisna: Copia güncelleme kontrolü için yalnızca sürüm listesini (`appcast.xml`) indiriyor; otomatik kontrol kullanıcı izniyle açılıyor. Pano içeriği hiçbir zaman gönderilmiyor ([[dagitim-ve-guncelleme]]).

**Elenen seçenekler:** Kayıtlı değil.

**İlgili sayfalar:** [[gizlilik]], [[depolama-ve-arama]], [[blob-deposu]], [[urun]], [[acik-sorular]], [[sifreli-icloud-yedek]], [[dagitim-ve-guncelleme]]
