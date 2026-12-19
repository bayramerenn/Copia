---
name: derle-ve-dene
description: Copia'yı derleyip çalıştırır ve bir değişikliği gerçek uygulamada dener - panel, yakalama, yapıştırma, kilitli öğeler. Bir iş "bitti" denmeden önce, proje sahibi "dene", "çalıştır", "derle" dediğinde kullan.
---

# Derle ve dene

## 1. Derle

```sh
xcodebuild -project Copia.xcodeproj -scheme Copia -configuration Debug -derivedDataPath build build -quiet
```

- Hata yoksa ve yeni uyarı çıkmadıysa devam et. Değiştirdiğin dosyalarda yeni uyarı varsa düzelt.
- Değiştirdiğin her öğede İngilizce `///` doküman yorumu var mı bak (CLAUDE.md "Documentation Rule"). Emin değilsen `dokuman-denetimi` ajanını çalıştır.

## 2. Çalıştırmadan önce: gerçek veriye dikkat

- Debug ve Release aynı paket kimliğini (`com.bayram.Copia`) ve aynı veri klasörünü (`~/Library/Application Support/Copia/`) kullanıyor. **Denediğin sürüm proje sahibinin gerçek pano geçmişine yazar.** Silme, temizlik süresi, migration ya da kilitleme denemesinden önce proje sahibine sor; gerekirse önce klasörün yedeğini almayı öner (yedeği sen alacaksan onay iste).
- Proje sahibinin açık bir Copia'sı varsa onu kapatmadan önce sor. İki kopya aynı anda panoyu yoklarsa her kopyayı iki kez kaydedebilir.
- Yeni bir migration eklediysen eski sürüme geri dönmenin veritabanını açamayabileceğini proje sahibine söyle.

### Yalıtılmış test (gerçek veriye dokunmadan)

- Sabit bir test kimliği kullan: `PRODUCT_BUNDLE_IDENTIFIER=com.bayram.CopiaTest`, sahte ana klasörle başlat: `CFFIXED_USER_HOME=<scratchpad>/fakehome`. Her teste yeni bir kimlik verme; ekran kontrolü izni kimliğe bağlı, her yeni kimlik yeniden izin ister.
- **Panoya yazan testten önce gerçek Copia'yı kapat** (`/Applications/Copia.app`), test bitince yeniden aç. Mac'te tek pano var; açık kalan gerçek Copia test kopyalarını sahibin geçmişine kaydeder (2026-12-20'de iki 55 MB'lık test resmi böyle girdi, sahip elle sildi).
- Panel ekran paylaşımından gizli (`sharingType = .none`), ekran görüntüsünde görünmez. Paneli görmen gerekiyorsa yalnızca test derlemesinde geçici olarak `.readOnly` yap ve kaynak dosyayı hemen geri al.
- Ekran gerekmeyen doğrulamaları ekransız yap: süreç durumu (`sample`), pencere listesi (CGWindowList), veritabanı (`sqlite3 -readonly`).
- Ekran kontrolünü bir test turu bitmeden bırakma; her bırakış yeni bir onay ister.
- Giriş öğesi kaydeden testlerde (girişte başlatma) test kopyası macOS'un Giriş Öğeleri listesinde "Copia" adıyla kalabilir; bkz. [[ayarlar-ve-kisayollar]].

## 3. Çalıştır

```sh
open build/Build/Products/Debug/Copia.app
```

Uygulama menü çubuğunda açılır, Dock'ta görünmez.

## 4. Dene

GUI denemesi için `computer-use` skill'ini kullan. Kontrol listesi (yalnızca değişikliğin dokunduğu satırlar):

- **Yakalama:** Başka bir uygulamada metin, görsel ve dosya kopyala; ⌘⇧V ile panelde en başta görünüyor mu?
- **Odak:** Panel açılınca önceki uygulama hâlâ önde mi (menü çubuğu adı değişmemeli)?
- **Yapıştırma:** Return ile öğe önceki uygulamaya yapışıyor mu? Accessibility izni yoksa yalnızca panoya kopyalanmalı.
- **Arama:** Yazınca anında filtreleniyor mu; tür/uygulama/pano belirteçleri çalışıyor mu?
- **Kilitli öğe:** ⌘L ile kilitle (Touch ID sormamalı), göster/yapıştır (Touch ID sormalı), aramada çıkmamalı.
- **Ekran düzeni:** Panel çoklu ekranda ve tam ekran uygulamanın üstünde doğru yerde mi?

Gördüğünü proje sahibine yaz; ekran görüntüsünde pano içeriği varsa içeriği sohbete aktarma.

## 5. Kayda geçir

Denemenin sonucunu (ne denendi, ne geçti, ne denenmedi) commit öncesi `wiki/log.md` kaydına ve gerekiyorsa `wiki/durum.md`'ye yaz.
