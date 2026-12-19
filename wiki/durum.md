---
amac: "Nerede kaldık?" sorusunun cevabı; projenin şu anki aşaması, bitenler ve sıradaki işler.
tur: durum
guncelleme: 2026-12-18
---
# Nerede kaldık?

**Şu anki aşama:** Copia çalışan, özellikleri büyük ölçüde tamamlanmış bir menü çubuğu pano yöneticisi. Temel akış (yakalama → depolama → arama → panel → yapıştırma) Temmuz 2026'da hazırdı. 16 Aralık 2026'da arama/blob hataları düzeltildi, geçmiş varsayılan olarak kalıcı yapıldı, Touch ID ile kilitli öğeler ve kart başlıkları eklendi. Sürüm numarası hâlâ 1.0. Etiketlenmiş bir sürüm, imzalı/notarize edilmiş bir dağıtım veya test hedefi yok. Ürün geliştirmede ileri, yayınlama tarafında başlangıçta.

## Bitenler

- Panonun otomatik yakalanması: düz metin, zengin metin, görsel, dosya, URL. Parola yöneticilerinin "concealed" içeriği ve seçilen uygulamalar atlanıyor. [[pano-yakalama]], [[changecount-yoklama]], [[gizlilik]]
- ⌘⇧V ile açılan, odak çalmayan panel. Seçilen öğe önceki uygulamaya yapıştırılıyor. Erişilebilirlik izni yoksa yalnızca kopyalanıyor. [[panel-ve-yapistirma]], [[odak-calmayan-panel]], [[finder-yapistirma-yok]]
- FTS5 ile önek araması ve tür/uygulama/pano filtreleri. LIKE yedeği var. [[fts5-arama]], [[depolama-ve-arama]]
- Yerel SQLite ve blob deposu. Ağ yok. [[yalnizca-yerel-veri]], [[blob-deposu]]
- Panolar (board): oluşturma, sürükle-bırak, ad/renk düzenleme, silme, çipleri sürükleyerek ya da sağ tık menüsüyle sıralama (2026-12-18'de sahip denedi). Panodaki öğeler budanmıyor. [[panolar]], [[pano-ogeleri-korunur]]
- Sabitleme, metin öğesini düzenleme, kart başlığı. [[panel-ve-yapistirma]]
- Saklama süresi ayarı. Varsayılan "sonsuz". [[sonsuz-gecmis]], [[ayarlar-ve-kisayollar]]
- Touch ID ile kilitli öğeler, güvenli panolar, isteğe bağlı uygulama kilidi. [[touch-id-kilit]], [[kilitli-ogeler]]
- Ayarlanabilir kısayollar, girişte başlatma, menü çubuğu simgesi. [[ayarlar-ve-kisayollar]], [[menu-cubugu-ajani]]
- Proje wiki'si, commit kancası (log ve durum sayfasını zorunlu tutuyor), skill'ler ve denetçi ajanlar (2026-12-17). [[wiki-obsidian]], [[skiller-ve-ajanlar]]
- Parolayla şifrelenmiş iCloud yedeği ve geri yükleme (2026-12-17). Sahip parolasını belirledi, ilk yedek alındı. [[yedekleme]], [[sifreli-icloud-yedek]]
- Ayarlar penceresi artık her zaman önde ve o anki masaüstü alanında açılıyor; panelde ⌘, çalışıyor (2026-12-17). [[kendi-ayarlar-penceresi]]
- Kilitli kartlar yedeğe Touch ID'siz giriyor: kilitlenirken yedek parolasıyla açılan ikinci bir şifreli kopya tutuluyor (2026-12-17). Sahibin kilitli kartının kopyası hazırlandı, "Back Up Now" Touch ID istemeden çalıştı. [[yedekleme]]
- Son yedekten beri değişiklik yoksa yeni yedek alınmıyor (2026-12-17). [[yedekleme]]
- Silmeler güvenli hale geldi: paneldeki "Clear History" onay soruyor ve sabitlenmiş/board kartlarını koruyor, Ayarlar'daki "Keep pinned…" board kartlarını da koruyor, düz ⌫ artık kart silmiyor (yalnızca ⌘⌫) (2026-12-18). [[panel-ve-yapistirma]], [[panolar]]
- Kartı board'a sürükleme düzeltildi: eski bir sürüklemeden kalan kart yanlış board'a atanamıyor, aynı kart tekrar tekrar sürüklenebiliyor, sürüklerken imlecin altında küçük bir kart görünüyor ve çipleri kapatmıyor, geniş resimli bir kart artık yanındaki kartların tıklamalarını çalmıyor; board şeridi panel genişliğince açılıyor (2026-12-18, Claude ekranda denedi). [[panolar]]
- Kasa anahtarı artık sessizce yeniden üretilmiyor: açık anahtar dosyası kaybolursa gizli anahtardan geri çıkarılıyor, gizli anahtar okunamazsa kilitleme hata veriyor ve panelde uyarı çıkıyor; açılamayan kilitli kart da uyarı veriyor (2026-12-19). [[kilitli-ogeler]]
- Copia paneli ekran paylaşımından gizleniyor; AnyDesk'e bağlanan kişi paneli artık görmüyor (2026-12-19, sahip denedi). Ek olarak ekran paylaşılırken ya da biri uzaktan bağlıyken kart içerikleri kendiliğinden gizleniyor; göz düğmesiyle elle de açılıyor. [[uzak-masaustu]]
- Panel artık 50 kartta kesilmiyor, kaydırdıkça eski kartlar yükleniyor; üst şeritte toplam kart/sonuç sayısı görünüyor (2026-12-19, sahip denedi). [[panel-ve-yapistirma]]
- Panelde fare tekerleğiyle kartlar yana kayıyor; Logitech'in yumuşak kaydırmasında da çalışıyor (2026-12-19, sahip denedi). [[panel-ve-yapistirma]]
- Yedek artık en fazla 6 saatte bir alınıyor; son 24 saatin yedekleri tam, öncesi günde bir yedek olarak 7 gün tutuluyor (2026-12-18). [[yedekleme]]
- Açık kaynak hazırlığı: ad değişikliği, İngilizce kod, README, CONTRIBUTING, MIT. [[acik-kaynak-copia]], [[ingilizce-kod-dili]]

## Sırada

> Aşağıdakiler yalnızca repoda görülen boşluklardan çıkarıldı. Kodda hiç TODO/FIXME yok. Sıralama ve öncelik **sahibin teyidini bekliyor**.

- **Ertelenen yedek testleri (sahip "sonra yaparız" dedi, 2026-12-17):** (1) yeni bir Mac'te ya da ikinci bir kullanıcı hesabında geri yükleme; yedek parolası ve escrow anahtarının oraya kendiliğinden kurulduğunu görmek, (2) iCloud'un yalnızca bulutta tuttuğu bir yedek dosyasından geri yükleme. [[yedekleme]], [[acik-sorular]]

- [[acik-sorular]] → "Koddaki riskler": özellikle kilitlemede içerik kaybı. Hangilerinin düzeltileceğine sen karar ver.
- README'yi güncellemek. Kısayol tablosunda ⌘L (kilitle) ve ⌘R (başlık) yok. "Old items are pruned automatically" cümlesi yeni varsayılanla ([[sonsuz-gecmis]]) ve pano korumasıyla ([[pano-ogeleri-korunur]]) uyuşmuyor.
- CONTRIBUTING'deki proje düzeni listesini güncellemek. 829be9c ile gelen `Copia/Security` klasörü orada yok.
- Uygulama ikon setinde ad sonu " 1" olan kopya PNG dosyaları duruyor (`Copia/Assets.xcassets/AppIcon.appiconset/`). Temizlik gerekebilir.
- Dağıtım: imzalama, notarization, sürüm etiketi ve indirme kanalı yok. Açık kaynak bir uygulama için bir sonraki büyük adım bu görünüyor. [[acik-sorular]]
- Test hedefi yok. Özellikle şifreleme ve migration'lar için otomatik test eklenmesi düşünülebilir. [[acik-sorular]]

## Bekleyen kullanıcı işleri

Senden karar veya iş bekleyen her şey [[acik-sorular]] sayfasında.
