---
amac: AnyDesk gibi uzak masaüstü oturumlarında Copia içeriğinin karşı tarafa görünmemesi için bilinenleri ve alınan önlemleri özetler.
tur: konu
kaynaklar: ["[[CLAUDE|CLAUDE.md]]"]
guncelleme: 2026-12-20
---

# Uzak masaüstü ve ekran paylaşımı

## Sorun

Sahibe AnyDesk ile bağlanan kişi, sahip Copia panelini açınca kartları görebiliyordu (2026-12-19, sahip denedi). Copia'da şifre ve bağlantı bilgileri durduğu için bu ciddi bir sızıntı.

## Bilinenler (2026-12-19 araştırması)

- Apple: ekran yakalamayı engelleyen herkese açık bir API yok; ekran paylaşımını haber veren bir API da yok.
- `NSWindow.sharingType = .none` yakalamanın bazı yollarında pencereyi gizliyor, bazılarında gizlemiyor. Sahibin Mac'inde (macOS 27.2.1) yapılan testte ScreenCaptureKit, ekran görüntüsü yolları ve `screencapture` paneli göremedi; sürekli akış veren `CGDisplayStream` gördü. Web'deki "macOS 15'ten beri işe yaramıyor" raporları bu sonuçla tam uyuşmuyor; davranış sürüme ve yakalama kurulumuna göre değişiyor.
- AnyDesk 9.8.2: `.none` ile panel karşı tarafa görünmedi (sahip denedi). RustDesk açık kaynak kodunda `CGDisplayStream` kullanıyor, onu büyük olasılıkla görmez. TeamViewer, Chrome Uzak Masaüstü ve macOS Ekran Paylaşma denenmedi.
- Bağlantıyı fark etmek mümkün (sahibin Mac'inde canlı oturumla doğrulandı): AnyDesk her gelen oturumda ayrı bir `AnyDesk --backend` süreci başlatıyor, istek gelir gelmez beliriyor ve oturum bitince kapanıyor. Ayrıca SkyLight'ın özel `SLSIsScreenWatcherPresent` işlevi, bağlantı kabul edildikten birkaç saniye sonra `true` oluyor ve bitince `false`a dönüyor; bu işaret AnyDesk'e özel değil, ekranı izleyen her araçta açılması beklenir.
- AnyDesk oturumu panoyu da karşı tarafa aktarıyor. Panel gizli olsa bile oturum sırasında kopyalanan bir şifre karşıya gidebilir; sahibe AnyDesk'te pano paylaşımını kapatması önerildi.
- Şifre ve pano yöneticilerinin çoğu bu konuda bir şey yapmıyor; macOS'ta yakalama korumasını belgeleyen az sayıda örnek var (KeePassXC).

Ayrıntılı rapor repo dışında: `/Users/bayrameren/orca/reports/Uzak masaüstünde Copia gizliliği.md`.

## Önlemler

1. Panel `sharingType = .none` ile açılıyor (`Copia/UI/ClipboardPanel.swift`). Ucuz ama garanti değil.
2. **Gizli görünüm** (`Copia/Security/ScreenShareMonitor.swift`): saniyede bir ekran izleyici işaretine ve AnyDesk `--backend` sürecine bakılır. Biri açıksa kartların içeriği "Hidden" yazısıyla değişir; başlık, tür ve kaynak uygulama görünür kalır, dosya adları ve karakter sayısı gizlenir, düzenleyici açılmaz. İkisi de iki kontrol üst üste kapalıysa içerik geri gelir. Elle açma düğmesi yok: eklenen göz düğmesini sahip istemedi, kaldırıldı (2026-12-19). Bu katman, `.none`'ın işe yaramadığı araçlarda da içeriği gizler. Sahip AnyDesk oturumunda canlı denedi, sorun çıkmadı (2026-12-20).
   - Denendi (2026-12-19): ekran kaydı (`screencapture -v`) başlayınca gizli görünüm kendiliğinden açıldı, bitince kapandı. Tek kare ekran görüntüleri işareti açmıyor.
   - Kart başlıkları gizlenmiyor; başlığa gizli bilgi yazılmamalı.
   - Henüz yok: oturum sırasında kilitli kartı panoya yazmadan önce uyarmak (AnyDesk panoyu karşıya aktarıyor).

**İlgili sayfalar:** [[gizlilik]], [[kilitli-ogeler]], [[panel-ve-yapistirma]]
