---
amac: Copia'nın yayınlanma yolunu, sahibin bir kerelik kurulum işlerini ve ileride ücretli olursa izlenecek yolu özetler.
tur: konu
kaynaklar: ["[[CLAUDE|CLAUDE.md]]", "[[README]]"]
guncelleme: 2026-12-20
---
# Dağıtım

Karar: [[dagitim-ve-guncelleme]]. Yayın script'i: `scripts/release.sh` (adımlar dosyanın başında yazıyor).

## Bir kerelik kurulum (sahip yapar)

Parola, sertifika ve anahtar işlerini Claude yapmaz:
1. Apple Developer Program üyeliği.
2. Xcode'da geliştirici hesabıyla oturum açık olmalı (Settings › Accounts). Sahip bireysel geliştirici (Account Holder); hesapta Apple'ın bulutta yönettiği Developer ID sertifikası var, script onu kullanıyor, Mac'e ayrıca sertifika kurmak gerekmiyor. Hesaptaki Developer ID sertifikalarının (bulut olanlar dahil) görünen bitiş tarihi 2027-02-02; o tarihten önce yayın yapılırken yenilenip yenilenmediğine bakılmalı. Süresi dolan sertifikayla imzalanmış ve notarize edilmiş sürümler çalışmaya devam eder.
3. Notarization için uygulamaya özel parola ve `notarytool store-credentials` ile `copia-notary` profili.
4. Sparkle'ın `generate_keys` aracıyla güncelleme imza anahtarı. Gizli anahtar anahtar zincirinde kalır; açık anahtar uygulamanın Info.plist'ine girer. Gizli anahtar kaybolursa mevcut kurulumlara bir daha güncelleme gönderilemez, bu yüzden yedeklenmeli.
5. Herkese açık `Copia-releases` reposu, GitHub Pages açık.

## Değişmemesi gerekenler

- Güncelleme adresi kurulu her Copia'nın içine yazılı; sonradan değişirse eski kurulumlar güncelleme alamaz. Taşınacaksa eski adresten yönlendirme kalmalı.
- Bundle kimliği aynı kalmalı; ayarlar, veriler ve anahtar zinciri kayıtları buna bağlı.
- Derleme numarası her sürümde artmalı; Sparkle sürümleri bununla karşılaştırıyor. Script commit sayısını kullanıyor.

## İmza değişince

Developer ID imzasına geçmek uygulamanın imzasını değiştirir. macOS Erişilebilirlik iznini sıfırlayabilir, anahtar zinciri bir kez izin sorabilir. Secure Enclave anahtarı ve kasa dosyaları takım kimliğine bağlı; takım değişmediği için açılmaya devam etmesi beklenir ama denenmedi. İlk imzalı sürüm kurulmadan önce yedek alınmalı, kurulunca kilitli bir kart açılıp denenmeli ([[acik-sorular]]).

## Testler

`CopiaTests` hedefi migration'ları, kayıt deposunu, aramayı, yedek şifrelemesini ve küçük resimleri test eder. Testler gerçek veriye dokunmaz: veritabanları bellekte, dosyalar geçici bir ana klasörde. Kilitleme ve Touch ID gerçek donanım ve anahtar zinciri istediği için testte yok; bunlar elle denenir.

## İleride ücretli olursa

- MIT ile yayımlanmış sürümler MIT kalır, sonraki sürümler kapalı ya da ücretli olabilir. Bunun için kodun tek sahibi sahip olmalı; dışarıdan katkı kabul edilirse CLA gerekir. Hukuki kısım için uzmana danışılmalı.
- Mac App Store yolu kapalı ([[sandbox-kapali]]). Satış Paddle, Lemon Squeezy gibi vergiyi üstlenen bir hizmetle ya da Setapp ile yapılır.
- Lisans kontrolü çevrimdışı olmalı: imzalı lisans anahtarını uygulama ağa çıkmadan doğrular. Böylece [[yalnizca-yerel-veri]] ilkesi korunur.
- Güncelleme kanalı aynı kalır; ücretli sürümler de aynı appcast'ten gelir.

**İlgili sayfalar:** [[dagitim-ve-guncelleme]], [[acik-kaynak-copia]], [[urun]]
