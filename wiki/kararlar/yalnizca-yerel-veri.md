---
amac: Tüm verinin yalnızca kullanıcının Mac'inde tutulması, ağ/hesap/telemetri olmaması kararını kaydeder.
tur: karar
durum: aktif
tarih: 2026-07-11
kaynaklar: ["[[CLAUDE|CLAUDE.md]]", "README.md"]
guncelleme: 2026-12-17
---
# Yalnızca yerel veri

**Karar:** Pano geçmişi `~/Library/Application Support/Copia/` altında yerel bir SQLite dosyasında ve blob klasöründe durur. Uygulamada ağ isteği, hesap, senkronizasyon veya telemetri yok. README bunu özellik olarak yazıyor: "No network, no accounts, no telemetry."

**Neden:**
- Pano, parola ve kişisel veri gibi en hassas içeriği taşıyor. Dışarı hiçbir şey gitmemesi gizlilik vaadinin temeli.
- Altyapı basit kalıyor: sunucu yok, kimlik doğrulama yok.

**Sonuçları:**
- Cihazlar arası senkronizasyon (iCloud vb.) yok. İleride istenirse bu kararın yeniden açılması gerekir.
- Yedekleme kullanıcının kendi Time Machine/Finder yedeğine kalıyor.

**Elenen seçenekler:** Kayıtlı değil.

**İlgili sayfalar:** [[gizlilik]], [[depolama-ve-arama]], [[blob-deposu]], [[urun]], [[acik-sorular]]
