---
amac: Wiki'nin haritası. Her sayfa burada tek satırlık özetiyle listelenir; Claude bir şey ararken önce bu sayfayı okur.
tur: indeks
guncelleme: 2026-12-20
---

# Copia wiki

Copia'nın ortak hafızası: ne yaptık, neden yaptık, kurallarımız ne, nerede kaldık. Wiki'yi Claude yazar ve günceller, sen okursun. Aklına gelenleri [[gelen-kutusu]] sayfasına yazarsan Claude onları sonraki çalışmada wiki'ye işler.

Çalışma kuralları [[CLAUDE|CLAUDE.md]] dosyasında (İngilizce). Depo herkese açık; wiki'ye gizli bilgi yazılmaz.

## Başlangıç

- [[durum]]: Nerede kaldık, sırada ne var.
- [[log]]: Kronolojik kayıt. Yeni kayıtlar en alta eklenir, eskiler değiştirilmez.
- [[acik-sorular]]: Senin karar vermeni bekleyen konular ve koddaki riskler.
- [[gelen-kutusu]]: Senin notların. Claude okuyup işler.

## Konular

- [[urun]]: Copia nedir, kimin için, hangi ilkelerden taviz verilmez.
- [[mimari]]: Bileşenler, `AppDelegate`'teki bağlama, kopyalamadan yapıştırmaya veri akışı.
- [[pano-yakalama]]: Pano yoklaması, kendi yazdığımız içeriği atlama, tür önceliği, gizli içerik ve yok sayılan uygulamalar.
- [[panel-ve-yapistirma]]: Odak çalmayan panel, önceki uygulamaya ⌘V, izin yokken yalnızca kopyalama, klavye, arama ve kartlar.
- [[ayarlar-ve-kisayollar]]: Ayar grupları, genel kısayol, "⌘C yalnızca panel açıkken" kuralı, girişte başlatma.
- [[depolama-ve-arama]]: SQLite/GRDB, yalnızca yeni migration ekleme, tekilleştirme, FTS5 araması, saklama temizliği, blob dosyaları.
- [[panolar]]: Panoların modeli, renkler, sürükle-bırak, güvenli panolar, temizlikle ilişkisi.
- [[kilitli-ogeler]]: Secure Enclave ile şifreleme, Touch ID, oturum süresi, mühürlü dosyalar, uygulama kilidi.
- [[yedekleme]]: Parolayla şifrelenmiş iCloud yedeği, ne zaman alındığı, geri yükleme.
- [[gizlilik]]: Yalnızca yerel çalışma, asla saklanmaması ve loglanmaması gerekenler, bozulmaması gereken kurallar.
- [[uzak-masaustu]]: AnyDesk gibi uzak masaüstü oturumlarında Copia içeriğini karşı taraftan gizleme; bilinenler ve önlemler.
- [[dagitim]]: Yayın yolu, sahibin bir kerelik kurulum işleri, ileride ücretli olursa izlenecek yol.
- [[skiller-ve-ajanlar]]: Tekrar eden işler için skill'ler ve ajanlar; hangisi ne zaman.

## Kararlar

| Karar | Tarih | Özet |
| --- | --- | --- |
| [[teknoloji-yigini]] | 2026-07-11 | Swift, AppKit+SwiftUI, GRDB, KeyboardShortcuts, Defaults, macOS 14; DI konteyneri yok. |
| [[sandbox-kapali]] | 2026-07-11 | Sentetik ⌘V ve Erişilebilirlik için App Sandbox kapalı; Mac App Store yolu pratikte kapanıyor. |
| [[changecount-yoklama]] | 2026-07-11 | Pano bildirimi olmadığı için `changeCount` 0,4 sn'de bir yoklanıyor. |
| [[odak-calmayan-panel]] | 2026-07-11 | Panel odak çalmayan bir `NSPanel`; yapıştırma için önceki uygulama saklanıyor. |
| [[yalnizca-yerel-veri]] | 2026-07-11 | Tüm veri Mac'te kalıyor; ağ, hesap, telemetri, senkronizasyon yok. |
| [[fts5-arama]] | 2026-07-11 | FTS5 ile önek araması; indekslenemeyen sorgularda LIKE yedeği (2026-12-16). |
| [[blob-deposu]] | 2026-07-11 | Görseller ve zengin metin veritabanında değil `blobs/` klasöründe; görseller PNG'ye çevriliyor. |
| [[acik-kaynak-copia]] | 2026-07-11 | Ad Paste'ten Copia'ya döndü, MIT lisansıyla açık kaynağa hazırlandı. |
| [[ingilizce-kod-dili]] | 2026-07-11 | Kod yorumları ve depo belgeleri İngilizce; her öğeye `///` doküman yorumu zorunlu. |
| [[menu-cubugu-ajani]] | 2026-07-11 | Dock simgesi yok, menü çubuğunda yaşıyor; yeniden açınca panel gösteriliyor. |
| [[sonsuz-gecmis]] | 2026-12-16 | Saklama süresinin varsayılanı bir aydan "sonsuz"a çevrildi. |
| [[touch-id-kilit]] | 2026-12-16 | Kilitli öğeler Secure Enclave anahtarıyla şifreleniyor, Touch ID ile açılıyor; güvenli panolar ve uygulama kilidi. |
| [[finder-yapistirma-yok]] | 2026-12-16 | Hedef Finder ise ⌘V gönderilmiyor, öğe yalnızca kopyalanıyor. |
| [[pano-ogeleri-korunur]] | 2026-12-16 | Panolardaki öğeler temizlikte silinmiyor; kart başlıkları şifrelenmiyor. |
| [[pano-siralama]] | 2026-12-17 | Pano çipleri sürüklenerek sıralanır; sıra veritabanında, Clipboard History sabit. |
| [[wiki-obsidian]] | 2026-12-17 | Proje hafızası Obsidian'da, LLM Wiki düzeniyle, Türkçe tutulur. |
| [[sifreli-icloud-yedek]] | 2026-12-17 | Pano ve kartlar yedek parolasıyla şifrelenip iCloud Drive'a yedekleniyor; en fazla 6 saatte bir; son 24 saat tam, öncesi günde bir yedek olarak 7 gün tutuluyor. |
| [[kendi-ayarlar-penceresi]] | 2026-12-17 | Ayarlar penceresini SwiftUI sahnesi değil Copia açıyor; o anki masaüstü alanında ve önde açılıyor. |
| [[uygulama-ikonu]] | 2026-12-20 | İkon: koyu zeminde metal kartlardan bir "C"; mor ve pastel geçişler bilerek elendi. |
| [[dagitim-ve-guncelleme]] | 2026-12-20 | Developer ID + notarization; sürümler ayrı public release reposunda; Sparkle ile uygulama içi güncelleme; yerel yayın script'i. |

## Ham kaynaklar

Bu dosyalar asıl kaynaktır. Wiki onları özetler ama yerlerini almaz. Çelişki çıkarsa ham kaynak doğrudur ve wiki düzeltilir.

- [[README]]: Özellikler, kısayollar, kurulum.
- [[CONTRIBUTING]]: Katkı kuralları ve klasör düzeni.
- [[CLAUDE|CLAUDE.md]]: Mimari ve çalışma kuralları.
- Kod: `Copia/` (migration'lar `Copia/Storage/Database.swift` içinde). Obsidian'da görünmez; wiki sayfaları dosya yollarını yazar.
