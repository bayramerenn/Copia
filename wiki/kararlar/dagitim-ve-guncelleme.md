---
amac: Copia'nın nasıl imzalanıp dağıtıldığı ve güncellemelerin kullanıcıya nasıl ulaştığı kararını kaydeder.
tur: karar
durum: aktif
tarih: 2026-12-20
kaynaklar: ["[[CLAUDE|CLAUDE.md]]", "[[README]]"]
guncelleme: 2026-12-20
---
# Dağıtım ve güncelleme

**Karar:**
- Copia, Developer ID ile imzalanıp Apple'a notarize ettirilerek dağıtılır. Sahip ücretli Apple Developer Program üyeliğini alıyor.
- Sürümler ayrı, herkese açık bir `Copia-releases` reposunda durur: zip dosyaları o reponun Releases sayfasında, güncelleme listesi (`appcast.xml`) aynı reponun GitHub Pages sayfasında. Kod reposu private olsa da indirme ve güncelleme çalışmaya devam eder.
- Uygulama içi güncelleme Sparkle ile yapılır. Güncellemeler Sparkle'ın EdDSA anahtarıyla imzalanır; anahtar yalnızca sahibin anahtar zincirinde durur.
- Sürümü sahibin Mac'inde `scripts/release.sh` yayınlar (derleme, imza, notarization, appcast, GitHub Release, etiket). İmza ve notarization bilgileri GitHub'a konmaz.

**Neden:**
- Notarize edilmemiş bir uygulamayı macOS ilk açılışta engelliyor; kullanıcıdan "yine de aç" istemek güven kaybettirir.
- Sahip yeni sürümün kullanıcıya kendiliğinden haber verilmesini istedi; bunu yalnızca uygulama içi güncelleme sağlıyor.
- İleride ücretli olma ihtimali var. Güncelleme adresi kod reposuna bağlı olsaydı repo private olunca güncellemeler dururdu. Ayrı release reposu ve Pages adresi buna karşı koruyor; ileride bir alan adı alınırsa Pages'e bağlanır, eski adres yönlenir. Ayrıntı: [[dagitim]].

**Sonuçları:**
- [[yalnizca-yerel-veri]] kararına ikinci istisna: Copia güncelleme kontrolü için `appcast.xml`'i indirir. Pano içeriği, kart ya da kullanım bilgisi gönderilmez. Otomatik kontrol kullanıcı izniyle açılır ve Ayarlar'dan kapatılabilir.
- Mac App Store yolu yok ([[sandbox-kapali]]).

**Elenen seçenekler:**
- Yalnızca GitHub Releases: kullanıcıya haber gitmiyor.
- Homebrew cask: haber ancak `brew upgrade` ile; sonraya bırakıldı, istenirse eklenebilir.
- İmzasız dağıtım: Gatekeeper uyarısı yüzünden elendi.
- GitHub Actions ile yayın: sertifikanın GitHub'a konması gerekirdi; yerel script tercih edildi.
- Kod reposunun Releases sayfasından güncelleme: repo private olursa kırılır.

**İlgili sayfalar:** [[dagitim]], [[yalnizca-yerel-veri]], [[acik-kaynak-copia]], [[sandbox-kapali]], [[gizlilik]]
