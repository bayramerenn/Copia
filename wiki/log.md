---
amac: Projede olan her şeyin tarih sırasıyla, sadece sona eklenerek tutulan kaydı.
tur: gunluk
guncelleme: 2026-12-17
---
# Günlük

Kurallar:
- Yeni kayıt her zaman en alta eklenir.
- Eski kayıtlar hiç değiştirilmez. Yanlış bir kayıt varsa altına `duzeltme` türünde yeni kayıt yazılır.
- Başlık biçimi: `## [YYYY-AA-GG] tür | kısa başlık`
- Türler: `karar`, `is`, `arastirma`, `test`, `wiki`, `duzeltme`
- Son beş kayıt: `grep "^## \[" wiki/log.md | tail -5`

## [2026-07-09] is | Proje boş Xcode şablonuyla başladı

İlk commit (fd8f991), "Paste" adında boş bir SwiftUI Xcode projesi. İçinde yalnızca şablon `ContentView` ve uygulama dosyası var. Asıl kodun yazımı git geçmişine girmedi. Kod bir sonraki commit'te topluca geldi. Bkz. [[teknoloji-yigini]].

## [2026-07-11] karar | Ad Copia oldu, proje açık kaynağa hazırlandı

bfd03cf ile uygulama "Paste"ten "Copia"ya çevrildi ve asıl kod tek seferde eklendi (yaklaşık 3.600 satır ekleme): yakalama, depolama, panel, panolar, ayarlar. Yorumlar ve CLAUDE.md İngilizceye çevrildi. README, CONTRIBUTING, MIT lisansı ve `.gitignore` eklendi. Temel mimari kararlar bu committe görünür hâle geldi: [[acik-kaynak-copia]], [[ingilizce-kod-dili]], [[sandbox-kapali]], [[changecount-yoklama]], [[odak-calmayan-panel]], [[yalnizca-yerel-veri]], [[fts5-arama]], [[blob-deposu]], [[menu-cubugu-ajani]].

## [2026-07-11] is | Panolar düzenlenebilir oldu

b140162 ile panolar (board) artık yalnızca silinmiyor, adı ve rengi de değiştirilebiliyor. Yeni pano formu, düzenlemeyi de karşılayan ortak bir forma dönüştürüldü. Bkz. [[panolar]].

## [2026-07-11] is | README'ye panel ekran görüntüsü eklendi

e5177a1 ile README'ye panelin ekran görüntüsü (`docs/panel.png`) eklendi. 3281d51 ile kırpılmış görüntü, kırpılmamış bir yakalamayla değiştirildi. Bkz. [[urun]].

## [2026-12-16] duzeltme | Arama ve blob deposu hataları giderildi

ccfe603 ile pano filtresi sonuç limitinden önce uygulanır oldu, sonuçlar önce sabitlenenler olacak şekilde sıralandı. FTS5'in indeksleyemediği sorgularda (`://`, `@`) LIKE yedeği eklendi. Ardışık kopyada sahipsiz kalan blob dosyaları artık siliniyor. TIFF görseller yakalanırken PNG'ye çevriliyor. Bkz. [[fts5-arama]], [[blob-deposu]].

## [2026-12-16] karar | Geçmiş varsayılan olarak sonsuza kadar tutuluyor

06649da ile saklama süresinin varsayılanı bir aydan "sonsuz"a çevrildi. Öğeler kullanıcı istemeden budanmasın diye. Daha önce süre seçmiş kullanıcıların tercihi korunuyor. Bkz. [[sonsuz-gecmis]].

## [2026-12-16] karar | Touch ID ile kilitli öğeler, güvenli panolar ve uygulama kilidi

829be9c ile hassas öğeler Secure Enclave anahtarıyla şifrelenip Touch ID ile açılabilir oldu. Güvenli panoya bırakılan öğe kendiliğinden kilitleniyor. Panelin açılışı isteğe bağlı olarak Touch ID'ye bağlanabiliyor. Aynı committe Finder'a ⌘V gönderilmemesi, yeniden açılışta panelin gösterilmesi ve SQLite `secure_delete` da geldi. Bkz. [[touch-id-kilit]], [[finder-yapistirma-yok]], [[kilitli-ogeler]].

## [2026-12-16] karar | Pano öğeleri budanmıyor, kartlara başlık verilebiliyor

34cd3d2 ile saklama süresi dolsa bile panolardaki öğeler silinmiyor. Panolar kalıcı arşiv, geçmiş kısa ömürlü olabilsin diye. Kartlara aranabilir başlık verilebiliyor (⌘R). Başlıklar kilitli kartlarda da şifrelenmiyor. Bkz. [[pano-ogeleri-korunur]], [[panolar]].

## [2026-12-17] wiki | Proje wiki'si kuruldu
Nighttold'da işe yarayan LLM Wiki düzeni Copia'ya uyarlandı: `wiki/` (durum, log, açık sorular, gelen kutusu, 10 konu, 15 karar), `CLAUDE.md`'ye wiki kuralları, commit'te log kaydını zorunlu kılan `.githooks/pre-commit`, log için `merge=union` ve Obsidian ayarı. Copia'ya özgü skill'ler (`gunluk-kontrol`, `derle-ve-dene`, `migration-ekle`, `wiki-bakim`) ve iki denetçi ajan (`dokuman-denetimi`, `gizlilik-denetimi`) yazıldı. Sayfalar kodu ve git geçmişini okuyan üç ajanla çıkarıldı; bulunan 15 riskli nokta [[acik-sorular]] sayfasında. `CLAUDE.md`'deki "dosyalar blob'a yazılır" cümlesi düzeltildi: dosyalar yalnızca yol olarak saklanıyor. Bkz. [[wiki-obsidian]], [[skiller-ve-ajanlar]].

## [2026-12-17] karar | Commit kancası durum sayfasını da istiyor
Proje sahibinin isteğiyle `.githooks/pre-commit` sıkılaştırıldı: wiki dışında bir dosya değişen commit'te artık hem `wiki/log.md` hem `wiki/durum.md` bulunmalı. Neden: yalnızca log'u denetlemek, "nerede kaldık" sayfasının eskimesine izin veriyordu. Konu ve karar sayfaları hâlâ hook'la değil kuralla güncelleniyor. Bkz. [[wiki-obsidian]], [[skiller-ve-ajanlar]].
## [2026-12-17] karar | Şifreli iCloud yedeği ve Copia'nın kendi Ayarlar penceresi
Kasa anahtarı yalnızca bu Mac'te çalıştığı için kilitli kartlar Mac kaybında kurtarılamıyordu; Copia artık panoları ve kartları yedek parolasıyla şifrelenmiş bir dosya olarak iCloud Drive › Copia Backups'a günde bir kez yedekliyor ve başka Mac'e geri yükleyebiliyor. Yedekleme ve geri yükleme iki yalıtılmış ana klasörde uçtan uca denendi; sahip parolasını belirledi ve ilk yedek alındı. Aynı committe Ayarlar penceresi SwiftUI sahnesinden Copia'nın kendi penceresine taşındı, çünkü tam ekran alanlarda açılmıyor ve ⌘, çalışmıyordu. Bkz. [[sifreli-icloud-yedek]], [[yedekleme]], [[kendi-ayarlar-penceresi]], [[yalnizca-yerel-veri]].

## [2026-12-17] karar | Panolar sürükleyerek sıralanıyor
Proje sahibi pano çiplerinin yerini sürükleyerek değiştirmek istedi. `board` tablosuna `sortOrder` kolonu eklendi (migration `v5-board-order`, eski panolar oluşturulma sırasını koruyor); çip başka bir çipin üstüne gelince yer değiştiriyor ve sıra hemen kaydediliyor. Yedekler sırayı taşıyor, sıra alanı olmayan eski yedekler de açılıyor. Derleme temiz; uygulamada henüz denenmedi. Bkz. [[pano-siralama]], [[panolar]].
## [2026-12-17] karar | Kilitli kartlar yedeğe Touch ID'siz giriyor
Kilitli kart varken otomatik yedek Touch ID'yi bekliyordu; sahip bunu kaldırmak istedi. Kart kilitlenirken içeriği, yalnızca yedek parolasıyla açılan bir escrow anahtarına da mühürleniyor (`v5-escrow` migration'ı); yedek bu kopyaları kartları açmadan taşıyor. Yalıtılmış iki ana klasörde Touch ID kullanılmadan yedek alındı, parola değişimi ve geri yükleme denendi, kilitli kartın içeriği doğru geldi. Sahibin gerçek verisinde kopya henüz oluşmadı, çünkü onay sırasında başka bir çalışma alanının derlediği eski Copia çalışıyordu. Bkz. [[sifreli-icloud-yedek]], [[yedekleme]], [[kilitli-ogeler]].

## [2026-12-17] karar | Değişmeyen içerik yeniden yedeklenmiyor
Sahip, değişmeyen içeriğin her gün yeniden yedeklenmesini sorguladı. 7 yedek sınırı yüzünden aynı yedekler farklı eski yedekleri siliyordu; artık her yedeğin içerik parmak izi saklanıyor ve aynıysa dosya yazılmıyor. Kartı yalnızca kullanmak değişiklik sayılmıyor, kilitli kartlar Touch ID'siz karşılaştırılıyor. Altı senaryo yalıtılmış bir ana klasörde denendi. Bkz. [[yedekleme]], [[sifreli-icloud-yedek]].

## [2026-12-17] test | Ayarlar kısayolu ve değişiklik kontrolü sahipte doğrulandı
Sahip, gerçek kurulumda panelde ⌘, ile Ayarlar'ın açıldığını ve "Back Up Now"ın değişiklik yokken yedek almayıp "Already up to date" dediğini doğruladı. Yeni Mac'e geri yükleme ve yalnızca bulutta duran yedekten geri yükleme testleri sahibin isteğiyle sonraya bırakıldı; [[durum]] ve [[acik-sorular]] sayfalarına not edildi. Bkz. [[yedekleme]], [[kendi-ayarlar-penceresi]].

## [2026-12-18] duzeltme | Pano sıralaması kendi sürükleme hareketine taşındı
Board çipleri ikinci sürüklemede yer değiştirmiyordu: SwiftUI önceki sürüklemenin veri sağlayıcısını yeniden kullanıyor, sürüklenen panonun kimliği bayatlıyordu. Apple'ın `reorderable()` API'si denendi ama iki çipin arasına denk getirmek zordu. Sahibin onayıyla sıralama macOS sürükle-bırakından çıkarılıp şeridin kendi hareket takibine (`DragGesture`) taşındı; çip imleçle kayıyor, komşunun ortasını geçince tek adım yer değiştiriyor. Sağ tık menüsüne "Move Left / Move Right" eklendi. Sahip uygulamada denedi. Bkz. [[pano-siralama]], [[panolar]].

## [2026-12-18] karar | Yedek 6 saatte bir alınıyor, eski yedekler seyreltiliyor
Sahip yedeğin ne zaman alındığını sordu ve gün içinde eklenen bilginin bir sonraki güne kadar yedeksiz kaldığını gördü. Otomatik yedek aralığı 24 saatten 6 saate indi, kontrol saatte bir yapılıyor. Düz 7 yedek sınırı bu sıklıkta iki güne inecekti, 28 yedek de fazla bulundu; artık son 24 saat tam, öncesi günde bir yedek olarak 7 gün tutuluyor. Silme mantığı örnek dosya adlarıyla ayrı bir betikte denendi; kurulan sürüm hemen bir yedek aldı. Bkz. [[yedekleme]], [[sifreli-icloud-yedek]].

## [2026-12-18] duzeltme | Veri kaybettiren silmeler güvenli hale getirildi
Board'larda kalıcı bilgi tutulmaya başlayınca üç silme yolu riskli bulundu (Gemini incelemesiyle de doğrulandı). Sahibin seçimiyle paneldeki "Clear History…" artık onay soruyor ve yalnızca sabitlenmemiş, board'a atanmamış kartları siliyor; Ayarlar'daki "Keep pinned…" seçeneği board kartlarını da koruyor; düz ⌫ artık kart silmiyor, yalnızca ⌘⌫ siliyor. Sahip onay penceresini panelde gördü. Bkz. [[panel-ve-yapistirma]], [[panolar]], [[acik-sorular]].

## [2026-12-18] duzeltme | Board şeridi genişledi, kart sürükleme düzeltildi
Sahip board şeridinin dar kaldığını söyledi: şerit 400 pt ile sınırlıydı, artık çipler kadar genişliyor ve yer kalmayınca kaydırılıyor. Gemini'nin bulduğu "eski sürükleme kimliği" hatası düzeltilirken ilk deneme aynı kartın ikinci sürüklemesini bozdu (SwiftUI başlangıç kodunu yeniden çalıştırmıyor); kimlik artık fare basışında imlecin altındaki karttan alınıyor. Sahibin şikâyet ettiği "kopya imleçten uzakta" sorunu, kopyanın kartla aynı boyuta getirilmesiyle çözüldü. Claude ekranda arka arkaya ve aynı kartla sürüklemeyi denedi; test sırasında yanlış klasöre düşen bir test dosyası geri alındı. Bkz. [[panolar]].

## [2026-12-18] duzeltme | Kart sürüklemede yanlış kart ve çipleri kapatan kopya
Sahip ilk kartı sürükleyince kopyanın imleçten uzakta çıktığını, kart boyutundaki kopyanın da board çiplerini kapattığını bildirdi. Claude ekranda inceledi: çok geniş bir ekran görüntüsü kartın dışına taşıyor ve soldaki iki kartın tıklamalarını alıyordu, yani başka bir kart sürükleniyordu (sahibin denemesinde bu kart "Nighttold"a gitti). Kartın tıklama alanı kendi çerçevesiyle sınırlandı; sürükleme kopyası, imlecin altında küçük bir kart gösteren saydam bir tuvale çevrildi. İki ayrı tutuş noktasıyla ve gerçek bir bırakmayla denendi. Bkz. [[panolar]].

## [2026-12-19] is | Fare tekerleğiyle kartlar arasında kaydırma
Sahip yüzlerce kart arasında ok tuşlarıyla tek tek gitmenin yavaş olduğunu söyledi ve seçeneklerden fare tekerleğini seçti. İlk sürüm dikey olayı yatay olaya çeviriyordu; düz tekerlekte yavaş kaldı, sahibin Logitech faresinde hiç çalışmadı. Geçici bir kayıtla farenin evresiz, tık başına ~103 noktalık hassas olaylar gönderdiği görüldü; artık imlecin altındaki yana kayan alan doğrudan kaydırılıyor. Sahip Logitech faresiyle doğruladı. Bu süreçte Claude kısa bir "bozulmuş" bildirimini yanlış okuyup çalışan değişikliği bir kez geri aldı. Bkz. [[panel-ve-yapistirma]].

## [2026-12-19] duzeltme | Kasa anahtarı sessizce yeniden üretilmiyor
Gemini incelemesinde de çıkan risk: `vault-public` okunamazsa Copia yeni anahtar çiftini `vault-key`'in üstüne yazıyor, eski kilitli kartlar sessizce açılamaz oluyordu. Artık açık anahtar gizli anahtardan geri çıkarılıyor; gizli anahtar okunamıyorsa kilitleme hata veriyor, yeni çift yalnızca hiç anahtar yokken üretiliyor. Gerçek `SecureVault` dosyası geçici bir klasörde beş senaryoyla (Secure Enclave ile) denendi, hepsi geçti. Kilitleme hatasının kullanıcıya gösterilmemesi yeni açık soru olarak eklendi. Bkz. [[kilitli-ogeler]], [[acik-sorular]].

## [2026-12-19] duzeltme | Kilitleme ve açma hataları artık panelde görünüyor
Kilitleme başarısız olunca kart kilitsiz kalıyor ama yalnızca sistem günlüğüne yazılıyordu; sahip güvenli bir panoya bıraktığı şifreyi kilitli sanabilirdi. Sahibin onayıyla panelin üstüne birkaç saniye duran kırmızı bir uyarı satırı eklendi: tek kart kilitleme, güvenli panoya bırakma, panoyu güvenli yapma, kilidi kaldırma ve açılamayan kilitli kartlar için. Sahte bir ana klasörde anahtar okunamaz yapılarak denendi: uyarı çıktı, kart kilitsiz kaldı, anahtar dosyası değişmedi. Açılamayan kart uyarısı Touch ID gerektirdiği için denenmedi. Bkz. [[kilitli-ogeler]], [[acik-sorular]].

## [2026-12-19] is | Kaydırdıkça yükleme ve kart sayacı
Panel en fazla 50 kart gösteriyordu (Gemini incelemesinde çıktı); sahibin 116 kartının yarısından fazlasına kaydırarak ulaşılamıyordu. Sahibin seçimiyle liste 50'lik sayfalarla, sona yaklaşınca yükleniyor; sahibin isteğiyle üst şeride görünümün toplamını gösteren bir sayaç eklendi. Claude ekranda listenin sonuna kadar kaydırıp en eski kartları ve arama sayacını gördü; pano sayacını sahip doğruladı. Bkz. [[panel-ve-yapistirma]].

## [2026-12-19] arastirma | Uzak masaüstünde Copia gizliliği
Sahip, AnyDesk ile bağlanan kişinin Copia panelini görebildiğini söyledi. Üç yönlü araştırma yapıldı: pencereyi yakalamadan gizleme, diğer şifre ve pano yöneticileri, oturumu fark etme. Panele `sharingType = .none` verildi; sahip canlı AnyDesk oturumunda panelin artık görünmediğini doğruladı. Aynı oturumda AnyDesk'in `--backend` süreci ve SkyLight'ın ekran izleyici işareti bağlantıyı güvenilir şekilde gösterdi. Bkz. [[uzak-masaustu]], [[gizlilik]].

## [2026-12-19] is | Ekran paylaşılırken kart içerikleri gizleniyor
`sharingType = .none` her uzak masaüstü aracında işe yaramadığı için sahibin onayıyla ikinci katman eklendi: ekran izleyici işareti ya da AnyDesk oturum süreci görülünce kart içerikleri gizleniyor, oturum bitince geri geliyor; göz düğmesiyle elle de açılıyor. Claude bir ekran kaydı başlatarak kendiliğinden açılıp kapandığını ve düğmeyi ekranda denedi. Bkz. [[uzak-masaustu]].

## [2026-12-19] karar | Gizli görünümün göz düğmesi kaldırıldı
Claude gizli görünümü elle açmak için üst şeride bir göz düğmesi eklemişti; sahip amacını anlamadı ve istemedi, kaldırıldı. Gizli görünüm yalnızca ekran paylaşımı ya da uzak bağlantı fark edilince açılıyor. Bkz. [[uzak-masaustu]].

## [2026-12-19] duzeltme | Kilitlerken resim kaybı ve şifre yöneticisi işaretleri
Gemini incelemesinden kalan iki hata düzeltildi. Kilitlerken blob dosyası okunamazsa hata yutuluyor ve resim mühürlenmeden siliniyordu; artık kilitleme hata verip hiçbir şeyi silmiyor (okunamayan dosyanın hata verdiği sahte ana klasörde doğrulandı, panel uyarısı daha önce denenmişti; uçtan uca kilitleme ekran kontrolü onayı gelmediği için denenmedi). Yakalama artık `TransientType` ve `AutoGeneratedType` işaretli kopyaları da atlıyor; üç işaret ve iki işaretsiz metinle denendi. Bkz. [[kilitli-ogeler]], [[pano-yakalama]], [[acik-sorular]].

## [2026-12-19] test | Kilitleme hataları uçtan uca denendi, eksik dosya uyarısı eklendi
Sahibin isteğiyle denenmemiş kısımlar sahte ana klasörde ve sahibin Touch ID'siyle denendi. Okunamayan resim dosyalı kart kilitlenmedi, uyarı çıktı, dosya yerinde kaldı. Kilitli kartın şifreli dosyası silinince Copia kartı uyarısız ve içi boş açıyordu; artık metni gösterip "tam açılamadı" uyarısı veriyor. Bu durum daha önce yanlışlıkla düzeltildi sayılıp açık sorulardan silinmişti. Bkz. [[kilitli-ogeler]].

## [2026-12-20] duzeltme | Açılmamış kilitli kartta yapıştırma durduruluyor
Gemini incelemesinden: `Paster.paste`, açılmamış kilitli kartta panoya bir şey yazmadan yine ⌘V gönderiyordu; yalnızca panel katmanı koruyordu. Yapıştırma ve kopyalama artık en başta bu durumu reddediyor. Hata panelde oluşmadığı için gösterilemedi; sahip normal ve kilitli kart yapıştırmanın bozulmadığını doğruladı. Bkz. [[kilitli-ogeler]].

## [2026-12-20] duzeltme | Erişilebilirlik izni penceresi açılış başına bir kez
İzin verilmemişken her yapıştırmada sistem izin penceresi yeniden açılıyordu. Artık açılış başına bir kez soruluyor; sonraki yapıştırmalar yalnızca panoya kopyalıyor, izin Ayarlar'dan verilebiliyor. Denemek sahibin iznini geri almayı gerektirdiği için ekranda denenmedi. Bkz. [[panel-ve-yapistirma]].

## [2026-12-20] karar | Girişte başlatma ilk açılışta soruluyor
Copia ilk açılışta kendini sormadan giriş öğesi yapıyordu. Sahip "ilk açılışta sorsun" seçeneğini seçti. Test sırasında iki hata yakalandı: Defaults'un kayıtlı varsayılanları yüzünden ayar hep "değiştirilmiş" görünüyordu, ve ilk hatalı deneme test kopyasını giriş öğesi yaptı; ikisi düzeltildi, test kopyalarının kayıtları kaldırıldı (macOS listesinde kapalı kayıt olarak kalabilirler). Temiz bir test kimliğinde soru çıktı; sahibin kurulumunda çıkmadı. Bkz. [[ayarlar-ve-kisayollar]].

## [2026-12-20] duzeltme | Test kopyası giriş öğeleri listesinde kaldı
İlk açılış testinden kalan test kopyası, sahibin Giriş Öğeleri listesinde ikinci bir "Copia" olarak göründü. Kayıt kapalı ve işaret ettiği dosya silindi; macOS'un kaydı kaldırmasının tek komut yolu tüm uygulamaların izinlerini sıfırladığı için kullanılmadı, sahibe düğmeyi kapatması önerildi. Bundan sonra bu tür testler farklı bir uygulama adıyla derlenecek. Bkz. [[ayarlar-ve-kisayollar]].

## [2026-12-20] duzeltme | Açılış başarısız olunca uyarı ve çıkış
Açılış hatası yalnızca loglanıyordu; Copia çalışıyor görünüp hiçbir şey kaydetmiyordu. Artık uyarı gösterip kapanıyor. Veri klasörünün yerine dosya konan sahte bir ana klasörde denendi; uygulamanın uyarıyı gösterip beklediği süreç durumundan doğrulandı, ekran görüntüsü alınmadı. Bu testte sahip sık izin isteklerinden rahatsız oldu: her test kopyası ayrı kimlik aldığı için izin yeniden soruluyordu; bundan sonra tek bir sabit test kimliği kullanılacak. Bkz. [[mimari]].

## [2026-12-20] duzeltme | Büyük görsel kopyalanınca donma giderildi
Yakalama tüm işi ana thread'de yapıyordu. Panodan ham veri okuma ana thread'de kaldı; özet, PNG çevirme ve dosya/veritabanı yazımı seri bir arka plan kuyruğuna taşındı. Sabit test kimliğiyle sahte ana klasörde denendi: metin, dosya, zengin metin ve 113 MB'lık TIFF doğru sırayla kaydedildi, TIFF PNG'ye çevrildi; işleme sırasında ana thread örneklerin tamamında boştaydı. Ekran kontrolü istenmedi. Bkz. [[pano-yakalama]].

## [2026-12-20] duzeltme | Test kopyaları sahibin geçmişine girdi
Arka plan yakalama testinde gerçek Copia kapatılmadığı için panoya yazılan test içerikleri (iki 55 MB'lık resim dahil yedi kart) sahibin geçmişine kaydedildi; sahip sildi. `derle-ve-dene` skill'ine yalıtılmış test kuralları eklendi: sabit test kimliği, panoya yazan testten önce gerçek Copia'yı kapatmak, ekransız doğrulama. Bkz. [[skiller-ve-ajanlar]].

## [2026-12-20] duzeltme | Resim kaydırması için diskte küçük resim; ⌘C kısayolu
Panel her kartta tam görseli çözdüğü için büyük ekran görüntülerinde kaydırma takılıyordu. Sahip bellek ve disk seçeneklerinden diske kaydetmeyi seçti: her PNG'nin yanında 640 piksellik bir JPEG küçük resim tutuluyor, bellekte sınırlı bir önbellek var. Gizlilik denetimi sonrası kilitlenen/silinen görselin küçük resmi bellekten de atılıyor, kilitli kartlar küçük resim üretmiyor, açılışta yarım kalan dosyalar temizleniyor. Ayrıca Ayarlar'da kısayol sıfırlanınca ⌘C'nin sistem genelinde kalması düzeltildi. Sabit test kimliğiyle denendi; ⌘C düzeltmesi ekranda denenmedi. Bkz. [[depolama-ve-arama]], [[ayarlar-ve-kisayollar]].

## [2026-12-20] is | README ve CONTRIBUTING güncellendi; AnyDesk gizli görünümü denendi
README'ye eksik kısayollar (⌘L, ⌘R, ⌘,), sonsuz geçmiş varsayılanı, pano ve sabitleme koruması, ekran paylaşımında gizleme, küçük resimler ve yedek konumu eklendi. CONTRIBUTING'e `Security` ve `Backup` klasörleri ile migration, gizlilik ve test kuralları eklendi. Sahip, uzak oturumda kart içeriklerinin kendiliğinden gizlenmesini AnyDesk ile denedi, sorun çıkmadı. Bkz. [[uzak-masaustu]], [[durum]].

## [2026-12-20] is | İkon setindeki kopya dosyalar kaldırıldı
`AppIcon.appiconset` içinde `icon_32 1.png`, `icon_256 1.png`, `icon_512 1.png` adlı üç dosya asıllarıyla birebir aynıydı ve `Contents.json` 32, 256 ve 512 puntoluk 1x boyutlar için bunları gösteriyordu. JSON asıl dosyalara yönlendirildi, kopyalar silindi; derleme ikonu sorunsuz üretti. Bkz. [[durum]].
## [2026-12-20] karar | Yeni uygulama ikonu
Sahip mor ve pastel geçişli yapay zekâ çıktılarını istemedi; Claude'un beş renk önerisinden sonra Gemini'de ürettiği siyah zemin ve metal kartlardan "C" tasarımını seçti. Claude gri zemini maskeyle kesti, ikonu 1024'lük tuvalde 824 piksellik gövdeye yerleştirdi, on boyutu yeniden üretti ve eski " 1" kopyalarını sildi; uygulama derlendi, paketteki ikon kontrol edildi. Bkz. [[uygulama-ikonu]], [[durum]].

## [2026-12-20] is | Menü çubuğu simgesi logoya çevrildi
Sahip menü çubuğunda da logonun görünmesini istedi. Renkli logo 18 pikselde okunmadığı için metal kartlardan tek renkli bir siluet çıkarıldı ve `MenuBarIcon` şablon görseli olarak eklendi; `AppDelegate` artık sistem simgesi yerine bunu kullanıyor. Test kimliği ve sahte ana klasörle çalıştırılıp menü çubuğunda ekran görüntüsüyle görüldü. Bkz. [[uygulama-ikonu]], [[menu-cubugu-ajani]].

## [2026-12-20] karar | Dağıtım: Developer ID, ayrı release reposu, Sparkle
Sahip ücretli Apple Developer üyeliği alacak, yeni sürümün kullanıcıya kendiliğinden haber verilmesini istedi ve ileride ücretli olma ihtimalini sordu. Karar: Developer ID + notarization, sahibin Mac'inde çalışan `scripts/release.sh`, zip ve appcast için ayrı public `Copia-releases` reposu (kod reposu private olsa da güncelleme sürer), Sparkle ile güncelleme. "Ağa çıkmaz" ilkesine güncelleme kontrolü istisnası eklendi; pano içeriği yine gönderilmiyor. Bkz. [[dagitim-ve-guncelleme]], [[dagitim]], [[yalnizca-yerel-veri]].

## [2026-12-20] is | Birim testleri ve Sparkle eklendi
`CopiaTests` hedefi eklendi (39 test: migration, kayıt deposu, arama, yedek şifrelemesi, escrow, küçük resimler); test sırasında uygulama hiçbir şey kurmuyor ve dosyalar geçici bir ana klasöre gidiyor, gerçek verinin değişmediği kontrol edildi. Sparkle paketi, Hardened Runtime, Ayarlar'da güncelleme bölümü ve menüde "Check for Updates…" eklendi; imza anahtarı girilene kadar güncelleme kontrolü kapalı. İlk sürüm sahibin sertifika ve anahtar kurulumunu bekliyor. Bkz. [[dagitim]].

## [2026-12-20] is | Yayın için kurulum ve gizlilik düzeltmeleri
Gizlilik denetimi engel bulmadı; önerileri uygulandı: script açık anahtarı olmayan sürümü reddediyor, sürüm notları appcast'in içine yazılıyor (güncelleme penceresi web sayfası yüklemiyor), Sparkle'ın sistem bilgisi gönderimi kapalı, test sırasında anahtar zinciri okunmuyor ve yazılmıyor. Sahip bireysel geliştirici; script Apple'ın bulut Developer ID sertifikasını kullanıyor. Sahip `copia-notary` notarization profilini ve Sparkle imza anahtarını kurdu, açık anahtar projeye yazıldı. Bkz. [[dagitim]].

## [2026-12-20] is | İlk sürüm 1.0.0 yayımlandı
Public `Copia-releases` reposu ve GitHub Pages açıldı; `scripts/release.sh 1.0.0` uygulamayı derledi, bulut Developer ID sertifikasıyla imzaladı, Apple notarization'ı kabul etti, zip ve appcast yayımlandı, `v1.0.0` etiketi pushlandı. Yedek alındıktan sonra imzalı sürüm sahibin Mac'ine kuruldu; sahip yapıştırmayı, kilitli kartı Touch ID ile açmayı ve "Check for Updates…" denedi, üçü de çalıştı. Spotlight'ta görünen iki eski Copia kopyası çöp kutusuna taşındı. Bkz. [[dagitim]], [[dagitim-ve-guncelleme]].

## [2026-12-20] is | README'ye kurulum bölümü
README yalnızca kaynaktan derlemeyi anlatıyordu; sahip, insanların uygulamayı nasıl kuracağını göremedi. Özelliklerin altına "Installation" eklendi: `Copia-releases`'tan son sürümü indirme, Applications'a sürükleme, Erişilebilirlik izni ve otomatik güncelleme. Bkz. [[dagitim]].
