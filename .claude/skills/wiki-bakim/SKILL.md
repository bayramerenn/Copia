---
name: wiki-bakim
description: Copia wiki'sinin sağlık kontrolü. Çelişkileri, eskimiş bilgileri, yetim sayfaları ve kırık linkleri bulup düzeltir. Proje sahibi "wiki bakımı" dediğinde ya da büyük bir işin sonunda kullan.
---

# Wiki bakımı

Kurallar `CLAUDE.md` içindeki "Wiki: the project's memory" bölümündedir. Sırayla şunları yap:

1. **Kırık linkler:** `wiki/` içindeki her `[[...]]` linkinin var olan bir dosyaya gittiğini kontrol et (`|` sonrası takma adı ve `#` sonrası başlığı at). Kontrolü kasanın kökünden yap; `[[README]]`, `[[CLAUDE]]`, `[[CONTRIBUTING]]` gibi ham kaynak linkleri de geçerlidir.
2. **Yetim sayfalar:** Hiçbir sayfadan link almayan wiki sayfalarını bul; `index.md`'ye ve ilgili bir sayfaya bağla.
3. **İndeks:** `index.md` listesinin `wiki/konular/` ve `wiki/kararlar/` dosyalarıyla birebir eşleştiğini kontrol et.
4. **Frontmatter:** Her sayfada `amac`, `tur` ve `guncelleme`; kararlarda ayrıca `durum` ve `tarih`.
5. **Ham kaynakla çelişki:** Sayfaları koda karşı doğrula. Örnekler: konu sayfasında anılan dosya yolları hâlâ var mı (`git ls-files`)? `depolama-ve-arama` son migration'ı biliyor mu (`registerMigration` satırları)? `durum.md`'de "sırada" yazan iş kodda bitmiş mi? Ham kaynak doğrudur; wiki'yi düzelt.
6. **Tekrar:** Wiki'ye kopyalanmış ham ayrıntı (kolon listesi, Defaults anahtarları, kısayol tablosu, komut) varsa sil, yerine kaynağın yolunu yaz.
7. **Eskimiş bilgi:** 30 günden uzun süredir güncellenmemiş `konu` sayfalarına bak; ilgili kodda o tarihten sonra commit var mı (`git log --since=<guncelleme> -- <yol>`)?
8. **Açık sorular:** `acik-sorular.md` içinde artık karara bağlanmış madde var mı?
9. **Gelen kutusu:** `gelen-kutusu.md` boş mu? İşlenmemiş not varsa işle.
10. **Gizlilik:** Depo herkese açık. Wiki'de anahtar, şifre, e-posta, pano içeriği ya da kişisel veri olmadığını kontrol et.

Bitince `log.md`'ye `## [YYYY-AA-GG] wiki | Bakım` kaydı ekle. Ardından proje sahibine Türkçe kısa bir özet ver: ne bulundu, ne düzeltildi, hangi kararlar onu bekliyor.
