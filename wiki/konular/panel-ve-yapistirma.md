---
amac: Yüzen panelin nasıl açıldığını, klavyeyle nasıl yönetildiğini ve seçilen öğenin önceki uygulamaya nasıl yapıştırıldığını açıklar.
tur: konu
kaynaklar: ["[[CLAUDE|CLAUDE.md]]", "[[README]]"]
guncelleme: 2026-12-20
---

# Panel ve yapıştırma

Panel, ekranın altına tam genişlikte açılan, kartları yatay kayan bir penceredir (Paste.app tarzı çekmece). Asıl zor kısım şudur: panel klavyeyi almalı ama kullanıcının çalıştığı uygulamadan odağı çalmamalı. Yoksa yapıştırma yanlış yere gider.

## Parçalar

- `Copia/UI/ClipboardPanel.swift`: `ClipboardPanel` (NSPanel alt sınıfı, tuşları yakalar) ve `PanelController` (aç/kapa, konum, yapıştırma akışı).
- `Copia/UI/PanelViewModel.swift`: liste, seçim, arama, filtreler, panolar, kilit durumu.
- `Copia/UI/PanelView.swift`, `Copia/UI/ClipCardView.swift`: SwiftUI görünüm ve kartlar.
- `Copia/Clipboard/Paster.swift`: panoya yazma ve Cmd+V üretme.

## Odak çalmayan panel

Panel `.nonactivatingPanel` stiliyle kurulur: key pencere olabilir (klavye alır) ama Copia uygulamasını öne getirmez. Açılırken öndeki uygulama `previousApp` olarak saklanır. Yapıştırırken panel gizlenir, `previousApp.activate()` ile odak geri verilir. Gerekçe: [[odak-calmayan-panel]].

- Panel tüm masaüstlerinde ve tam ekran uygulamaların üstünde görünür; boyutu kalıcı hatırlanır, her açılışta imlecin olduğu ekranın altına yerleşir.
- Panel dışına (başka uygulamaya) tıklamak paneli kapatır. Düzenleyici açıkken veya Touch ID sorulurken kapatmaz.
- "Açmak için Touch ID" açıksa hedef uygulama Touch ID sorulmadan **önce** kaydedilir, çünkü istem öndeki uygulamayı değiştirebilir.

## Yapıştırma (Paster)

1. Öğe türüne göre panoya yazılır, ardından `markOwnChange()` (bkz. [[pano-yakalama]]).
2. Öğenin "son kullanım" zamanı güncellenir.
3. Hedef uygulama öne alınır, 0,15 sn beklenir ve CGEvent ile Cmd+V basılır.

Cmd+V üretmek **Erişilebilirlik izni** ister. İzin yoksa öğe yalnızca panoya kopyalanır ve sistem izin penceresi açılış başına bir kez gösterilir (2026-12-20'ye kadar her yapıştırmada açılıyordu); kullanıcı kendisi yapıştırır. "To clipboard" ayarında veya hedef Finder ise de Cmd+V gönderilmez (Finder yapıştırmayı dosya oluşturmaya çevirir).

Kilitli öğeler çözülmüş içerikle ve "gizli" işaretiyle yazılır, istenirse 60 sn sonra pano temizlenir. Gizli bir kilitli öğeye ilk Return/tık yalnızca Touch ID ile içeriği gösterir, yapıştırmaz; kullanıcı ne yapıştıracağını önce görmeli. Ayrıntı: [[kilitli-ogeler]].

## Klavye

SwiftUI bazı tuşları yuttuğu için tuşlar `ClipboardPanel.sendEvent` içinde, SwiftUI'ye ulaşmadan yakalanır (oklar/Tab gezinme, Return yapıştır, Esc, ⌘ kısayolları). Geri kalan her tuş arama alanına akar; bu yüzden panelde yazmaya başlamak doğrudan arar.

- **Kural:** Bir açılır pencere (popover), yeniden adlandırma ya da düzenleyici açıkken tuşlar dokunulmadan geçer (`isModalOpen` / `editingItem`). Yeni bir popover ya da onay penceresi eklerken `isModalOpen`'ı ayarlamayı unutmayın; yoksa tuşlar panele gider.
- ⌫ önce arama metnini, o boşsa son filtre etiketini siler; **kart silmez**. Kartı yalnızca ⌘⌫ siler. Neden: boş aramada yanlışlıkla basılan ⌫ kartı onaysız siliyordu, board'larda kalıcı bilgi tutulunca risk büyüdü (2026-12-18).
- Paneldeki "Clear History…" önce onay sorar ve yalnızca sabitlenmemiş, board'a atanmamış kartları siler.
- Esc: önce aramayı ve filtreleri temizler, boşsa paneli kapatır.

## Fare tekerleği

Kart listesi ve pano şeridi yalnızca yana kayar. Fare tekerleğinin dikey hareketi `ClipboardPanel.sendEvent` içinde yakalanır ve imlecin altındaki yana kayan alan doğrudan o kadar kaydırılır (2026-12-19).

- Trackpad ve Magic Mouse kaydırmaları hep bir hareket evresi taşır ve dokunulmadan geçer; evresi olmayan dikey kaydırma fare tekerleği sayılır. "Hassas" işaretine bakılmaz, çünkü Logitech Options+ gibi yumuşak kaydırma sürücüleri de hassas olay gönderir (sahibin faresi tık başına ~103 nokta).
- Neden olayın kendisini değiştirmiyoruz: dikey olayı yatay alanlara kopyalamak düz tekerlekte çalıştı ama Logitech'in hassas olaylarını macOS yok saydı; sahip denediğinde kaydırma olmadı.

## Arama etiketleri ve kartlar

- Arama çubuğundaki etiketler (`Copia/UI/SearchToken.swift`) tür, uygulama ve pano filtreleridir. Aynı kategori içinde VEYA, kategoriler arasında ve metinle VE ile birleşir. Filtre menüsü yalnızca veritabanında gerçekten olan tür ve uygulamaları listeler.
- Her açılışta arama ve filtreler sıfırlanır. Liste 50'lik sayfalarla yüklenir: sondan 10 kart kala (kaydırınca ya da ok tuşuyla) sıradaki sayfa eklenir; arama ve pano görünümü de böyle (`PanelViewModel.loadMoreIfNeeded`). 2026-12-19'a kadar liste 50'de kesiliyordu, eski kartlara yalnızca aramayla ulaşılıyordu.
- Üst şeridin sağındaki sayaç o anki görünümün gerçek toplamını gösterir (yüklenmemiş sayfalar dahil): geçmişte "items", arama ya da filtre varken "results".
- Kartın başlık rengi türden gelir (`Copia/UI/KindStyle.swift`). Kart başka bir uygulamaya sürüklenebilir; kilitli kart dışarı sürüklenmez, yalnızca panel içindeki bir panoya bırakılabilir ([[panolar]]).
- Kartlara elle başlık verilebilir; boş başlık başlığı kaldırır.

## Düzenleyici

Metin, zengin metin ve URL kartları düzenlenebilir (kilitliler hariç). Düzenleyici `Copia/UI/EditItemSheet.swift` içinde ayrı bir pencerede açılır (kalın/italik/altı çizili/üstü çizili, karakter-kelime-satır sayacı). Biçim eklenirse öğe zengin metin olarak kaydedilir. Not: bu pencere Copia'yı öne getirir (`NSApp.activate`); panelin "odak çalmama" kuralının bilinçli tek istisnasıdır.

**İlgili sayfalar:** [[mimari]] · [[pano-yakalama]] · [[ayarlar-ve-kisayollar]] · [[panolar]] · [[kilitli-ogeler]] · [[depolama-ve-arama]] · [[odak-calmayan-panel]] · [[sandbox-kapali]]
