---
amac: Kopyalanan içeriğin nasıl fark edildiğini, hangi türe çevrildiğini ve neyin bilerek atlandığını açıklar.
tur: konu
kaynaklar: ["[[CLAUDE|CLAUDE.md]]", "[[README]]"]
guncelleme: 2026-12-17
---

# Pano yakalama

Kullanıcı ek bir tuşa basmaz; sistemdeki her ⌘C otomatik kaydedilir. Bu iş iki parçadır: değişikliği fark eden `ClipboardMonitor` ve içeriği okuyup `ClipItem`'a çeviren `PasteboardReader`.

## Değişikliği fark etme: yoklama

macOS panonun değiştiğini haber veren bir bildirim sunmaz. Bu yüzden `Copia/Clipboard/ClipboardMonitor.swift` her 0,4 saniyede `NSPasteboard.general.changeCount` sayacına bakar (yoklama, "polling"). Sayaç değiştiyse içerik okunur, kaydedilir ve `onNewItem` ile panel ve temizlik tetiklenir. Neden bu yol seçildi: [[changecount-yoklama]].

- Zamanlayıcı `RunLoop.main` üzerinde `.common` modunda çalışır; menü açıkken veya sürükleme sırasında da yoklama durmaz.
- **`markOwnChange()`**: Copia panoya kendisi yazdığında (yapıştırma, kopyalama, kilitli öğenin 60 sn sonra silinmesi) sayacı "görüldü" yapar. Bu olmazsa yapıştırdığımız öğe yeni bir kopya gibi tekrar geçmişe düşer. **Panoya yazan her yeni kod bunu çağırmalı.**
- **`checkNow()`**: Panel açılmadan hemen önce çağrılır. Kullanıcı kopyalayıp 0,4 sn içinde ⌘⇧V'ye basarsa son kopya da listede olur.
- Kaynak uygulama, yoklama anındaki öndeki uygulamadır; kopyalama anındaki değil. Kopyaladıktan hemen sonra uygulama değiştirilirse yanlış uygulama yazılabilir.

## İçeriği okuma: tür önceliği

`Copia/Clipboard/PasteboardReader.swift` panodaki türlere şu sırayla bakar, ilk uyan kazanır:

**dosya > zengin metin (RTF/HTML) > URL > düz metin > görsel**

Görsel bilerek en sonda: bazı uygulamalar (ör. JetBrains) metin kopyalarken bir de görsel ekler; metin varken görsel kaydedilmemeli. URL ayrı bir pano türünden değil, düz metnin tek bir http(s) adresi gibi görünmesinden anlaşılır.

## Neler atlanır

- **Gizli içerik:** Parola yöneticileri panoya `org.nspasteboard.ConcealedType` işareti koyar. Ayar açıksa (varsayılan açık) bu içerik hiç kaydedilmez.
- **Yok sayılan uygulamalar:** Bundle id'si listede olan uygulamadan gelen kopya kaydedilmez. Varsayılan liste Anahtar Zinciri ve Parolalar uygulamalarıdır.
- Boş pano veya tanınmayan tür: `nil` döner, hiçbir şey olmaz.

Ayrıntı ve gerekçe: [[gizlilik]].

## Blob'a devir

Büyük veri veritabanına değil `BlobStore` ile dosyaya yazılır (bkz. [[depolama-ve-arama]]):

- Zengin metin: RTF/HTML verisi blob'a, düz metin hali `textContent`'e (arama ve önizleme için).
- Görsel: her zaman **PNG** olarak saklanır; TIFF gelirse önce PNG'ye çevrilir, çünkü `Paster` geri yazarken `.png` türünü kullanır.
- Dosya: blob yoktur; yalnızca yollar (satır başına bir yol) saklanır. Dosya taşınır veya silinirse yapıştırma boş kalır.

Tekrarları ayıklamak için her öğeye içerikten SHA-256 `contentHash` hesaplanır; aynı içerik yeni satır açmaz.

## Dikkat

- Okuma, PNG çevirimi ve blob yazımı ana iş parçacığında (zamanlayıcı içinde) yapılır. Çok büyük görsellerde kısa takılma olabilir.
- Okuyucudaki yorum "geçici (transient) içerik de atlanır" der ama kodda yalnızca Concealed türü kontrol edilir.

**İlgili sayfalar:** [[mimari]] · [[panel-ve-yapistirma]] · [[depolama-ve-arama]] · [[gizlilik]] · [[kilitli-ogeler]] · [[changecount-yoklama]]
