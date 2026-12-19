---
amac: Karar bekleyen konuları, araştırılacakları ve proje sahibinin yapması gereken işleri tek yerde toplar.
tur: sorular
guncelleme: 2026-12-20
---
# Açık sorular

## Karar bekleyenler

| Konu | Neden önemli | Ne gerekiyor |
| --- | --- | --- |
| İmza değişince izinler ve kasa | Developer ID imzasına geçince macOS Erişilebilirlik iznini sıfırlayabilir; anahtar zincirindeki yedek parolası ve Secure Enclave anahtarı imzaya/takıma bağlı. Takım aynı (Q3AY3CJ5UB) olduğu için kasanın açılması beklenir ama denenmedi ([[dagitim]]). | İlk imzalı sürümü kurmadan önce yedek almak; kurunca kilitli bir kartı açıp yapıştırmayı denemek, gerekirse Erişilebilirlik iznini yeniden vermek. |
| Kilitli kart başlıkları | Başlıklar kilitli kartlarda da düz metin ve aranabilir ([[pano-ogeleri-korunur]]). Kullanıcı başlığa hassas bilgi yazarsa korunmaz. | Bilinçli bir tercih olduğunu teyit etmek, gerekirse arayüzde uyarı göstermek. |
| `paste.sqlite` dosya adı | Ad değişikliğinden sonra ([[acik-kaynak-copia]]) veritabanı adı eski kaldı. | Bırakılacak mı, yoksa taşıma (migration) ile `copia.sqlite` mı olacak? |

## Koddaki riskler (2026-12-17 taraması)

Wiki kurulurken kodu okuyan ajanların gördüğü, henüz düzeltilmemiş noktalar. Her biri ya bir hata ya da senin kararını bekleyen bir davranış. Düzeltilen madde buradan silinir ve [[log]]'a yazılır.

| Konu | Neden önemli | Nerede |
| --- | --- | --- |
| Kaynak uygulama yoklama anındaki ön uygulama | Kopya 0,4 sn yoklama aralığında başka uygulamaya geçildiyse yanlış kaynak uygulama adı yazılabilir. | `Copia/Clipboard/ClipboardMonitor.swift` |
| Saklama süresi `createdAt`'e göre | Sık kullanılan eski öğe de siliniyor. Bilinçli mi? | `Copia/Storage/ClipRepository.swift` (`prune`) |
| `hash` ve `pngData` doküman yorumları karışmış | Doküman kuralına aykırı (küçük). | `Copia/Clipboard/PasteboardReader.swift` |

## Araştırılacaklar

- Yeni bir Mac'te geri yüklemenin parolayı ve escrow anahtarını o Mac'e kurması gerçek anahtarlıkla denenmedi ([[yedekleme]]). Sahip bu testi sonraya erteledi; nasıl denenir: ikinci bir Mac'te ya da ayrı bir macOS kullanıcı hesabında Copia'yı kurup Settings › Backup › Restore from Backup.
- Geri yükleme, iCloud'un diskten kaldırdığı (yalnızca bulutta duran) bir yedek dosyasını önce indirmeyi `NSFileCoordinator` ile tetikliyor; bu yol denenmedi ([[yedekleme]]). Sahip bu testi sonraya erteledi; nasıl denenir: Finder'da yedek dosyasına sağ tık › "Remove Download", sonra o dosyadan geri yükleme.

- Tekilleştirme yalnızca en son kayda karşı yapılıyor ([[depolama-ve-arama]]). Aynı içerik araya başka kopya girince yeni satır oluyor. Bu istenen davranış mı, yoksa tüm geçmişte tekilleştirme mi gerekiyor?
- Sonsuz geçmişte ([[sonsuz-gecmis]]) veritabanı ve `blobs/` klasörü zamanla ne kadar büyüyor? Arama hızı binlerce görselde nasıl? Boyut sınırı veya uyarı gerekir mi?
- Secure Enclave olmayan Mac'lerde kilitli öğelerin koruması daha zayıf ([[touch-id-kilit]]). Bu durumda kullanıcıya bir bilgi gösterilmeli mi?
- 0,4 sn yoklama aralığının pil/CPU etkisi ölçülmedi ([[changecount-yoklama]]).

## Senin yapacağın işler

- Yukarıdaki dağıtım, imzalama ve sürümleme kararlarını vermek.
- [[durum]] sayfasındaki "Sırada" listesini teyit etmek veya düzeltmek. Liste yalnızca repodaki boşluklardan çıkarıldı.
- Kararlarda "Elenen seçenekler: Kayıtlı değil." yazan yerler için hatırladıklarını eklemek. Özellikle [[teknoloji-yigini]], [[yalnizca-yerel-veri]], [[acik-kaynak-copia]].
