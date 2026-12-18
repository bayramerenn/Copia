---
amac: Panoların (pinboard) ne olduğunu, nasıl çalıştığını ve geçmiş temizliğiyle ilişkisini anlatır.
tur: konu
kaynaklar: ["[[CLAUDE|CLAUDE.md]]", "[[README]]"]
guncelleme: 2026-12-18
---

# Panolar

## Ne

Pano, kullanıcının öğeleri gruplamak için açtığı renkli bir kategoridir ("Müşteri A", "SQL parçaları" gibi). Panelin üst şeridinde çip olarak görünür; en baştaki "Clipboard History" çipi panosuz tüm geçmiştir.

- Model: `Copia/Storage/Board.swift` (ad, renk, oluşturulma zamanı, güvenli mi, şeritteki sırası).
- Bir öğe **en fazla bir** panoya aittir (`ClipItem.boardId`). Öğe kopyalanmaz, sadece etiketlenir; geçmişte de görünmeye devam eder.
- İşlemler: `Copia/Storage/ClipRepository.swift` (oluştur, güncelle, sil, ata). Arayüz: `Copia/UI/BoardChip.swift`, `Copia/UI/PanelView.swift`, durum: `Copia/UI/PanelViewModel.swift`.

## Renk, ad değiştirme

- Renkler sabit 8'lik bir paletten seçilir (`Board.palette`), başında `#` olmayan hex olarak saklanır.
- Çipin sağ tık menüsünde "Edit Board…" ad, renk ve güvenli ayarını tek formda değiştirir; "Delete Board" panoyu siler.
- **Pano silinince öğeler silinmez**, sadece atamaları boşaltılır ve geçmişte kalırlar.
- Form açıkken panelin klavye kısayolları kapatılır (`isModalOpen`), yoksa yazılan harfler aramaya gider.

## Sürükle-bırak

- Kart bir çipe bırakılınca o panoya atanır; "Clipboard History" çipine bırakmak atamayı kaldırır.
- macOS sürüklemesi kimlik taşımadığı için sürüklenen öğenin kimliği `DragSession.draggedItemID` içinde tutulur (`Copia/UI/BoardChip.swift`). Kimlik her fare basışında yeniden belirlenir: Copia'da basılınca imlecin altındaki kart, başka uygulamada basılınca boş. Neden (2026-12-18): kimlik yalnızca sürükleme başlarken yazıldığında, dışarı bırakılan bir sürüklemeden kalıp sonraki ilgisiz bir bırakmada yanlış kartı panoya atayabiliyordu; SwiftUI de aynı kartın ikinci sürüklemesinde başlangıç kodunu çalıştırmayabiliyor, bu yüzden kimliği sürükleme başlangıcına bağlamak tekrar sürüklemeyi bozdu.
- Sürüklerken imlecin hemen altında küçük bir kart görünür; çipler açık kalır. SwiftUI kopyayı kartın merkezine hizaladığı için kopya, kartı ortalayan saydam ve kenarlarından genişletilmiş bir tuvaldir, küçük kart tuvalde imlecin altına konur (`Copia/UI/ClipCardView.swift`, `dragPreview`). Küçük sabit kopya imleçten uzakta kalıyordu, kart boyutundaki kopya çipleri kapatıyordu (2026-12-18).
- Kartın tıklama alanı kendi yuvarlak çerçevesiyle sınırlıdır. Kart yüksekliğine büyütülen çok geniş bir resim kartın dışına taşıyor, çizimde kesilse de tıklamaları yanındaki kartlardan alıyordu: soldaki karta basınca bu kart sürükleniyordu (2026-12-18).
- Şerit, çipler sığdığı sürece onların genişliğinde durur; yer kalmayınca kısalır ve yana kaydırılır (2026-12-18'e kadar 400 pt ile sınırlıydı).
- **Sıralama:** Pano çipleri macOS sürükle-bırakıyla değil, şeridin kendi hareket takibiyle sıralanır (`Copia/UI/PanelView.swift`, "Board reordering"). Tutulan çip imleçle kayar, komşusunun ortasını geçince onunla yer değiştirir; sıra her yer değiştirmede kaydedilir, bu yüzden sürükleme yarıda bırakılsa da tutarlı kalır. Sağ tık menüsünde "Move Left / Move Right" da var. "Clipboard History" çipi hep başta durur, sürüklenemez. Yeni pano şeridin sonuna eklenir. Karar: [[pano-siralama]].
- Aynı sürükleme panelin dışına (başka uygulamaya) bırakılırsa içerik oraya yapıştırılır. Kilitli öğe dışarı **sürüklenemez** (boş sağlayıcı döner), ama panoya bırakılabilir.

## Güvenli panolar

- "Lock items on this board" açık bir panoya bırakılan her öğe otomatik kilitlenir (şifrelenir). Kilitleme Touch ID istemez. Bkz. [[kilitli-ogeler]].
- Var olan bir panoyu sonradan güvenli yapmak, içindeki **tüm** öğeleri hemen kilitler.
- Güvenliği kapatmak öğelerin kilidini **açmaz**; kilitli kalırlar, tek tek ⌘L ile açılmaları gerekir.
- Çipte küçük bir kilit simgesi güvenli panoyu gösterir.

## Saklama süresiyle ilişki

- Otomatik temizlik bir panoya atanmış öğeye **dokunmaz**; sabitlenmiş öğeler gibi kalıcıdır. Karar: [[pano-ogeleri-korunur]].
- "Geçmişi sil" de pano öğelerini korur: paneldeki "Clear History…" (onay sorar) ve Ayarlar'daki "Keep pinned and board items, erase the rest" sabitlenmiş ve panodaki kartlara dokunmaz. Yalnızca Ayarlar'daki "Erase everything…" pano kartlarını da siler; panolar boş olarak kalır. 2026-12-18'e kadar iki silme de pano öğelerini siliyordu.

## Arama ve filtre

- Bir pano seçiliyken liste ve arama o panoyla sınırlanır; ayrıca arama çubuğuna pano belirteci eklenebilir. Bkz. [[depolama-ve-arama]].
- Pano çipleri arasında kısayolla gezilebilir (sonuncudan sonra "Clipboard History"ye döner). Kısayol: [[ayarlar-ve-kisayollar]].

**İlgili sayfalar:** [[panel-ve-yapistirma]], [[depolama-ve-arama]], [[kilitli-ogeler]], [[ayarlar-ve-kisayollar]], [[pano-ogeleri-korunur]], [[sonsuz-gecmis]]
