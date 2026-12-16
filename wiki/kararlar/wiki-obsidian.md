---
amac: Proje hafızasının neden ve nasıl Obsidian'da, LLM Wiki düzeniyle tutulduğunu kaydeder.
tur: karar
durum: aktif
tarih: 2026-12-17
kaynaklar: ["[[CLAUDE|CLAUDE.md]]"]
guncelleme: 2026-12-17
---

# Karar: Obsidian'da LLM Wiki

**Karar:**
- Depo klasörü aynı zamanda bir Obsidian kasası. Wiki `wiki/` klasöründe, Andrej Karpathy'nin "LLM Wiki" düzenine göre.
- Wiki'yi Claude yazar ve korur; proje sahibi okur ve yön verir. Wiki Türkçe; kod, kod yorumları, README ve CLAUDE.md İngilizce kalır.
- Düzen, proje sahibinin başka bir projesinde (Nighttold) iki hafta boyunca işe yaradığı görülen yapının Copia'ya uyarlanmış hali.

**Katmanlar:**

| Katman | Copia'da | Kim yazar |
| --- | --- | --- |
| Ham kaynaklar | Kod, `README.md`, `CONTRIBUTING.md`, migration'lar (`Copia/Storage/Database.swift`) | Asıl gerçek |
| Wiki | `wiki/`: durum, log, kararlar, konular | Claude |
| Şema | `CLAUDE.md` | Birlikte |

**İşlemler:**
- **Besleme:** Her commit öncesi değişiklik wiki'ye işlenir. `.githooks/pre-commit`, wiki dışında bir dosya değişip `wiki/log.md` ve `wiki/durum.md` eklenmemişse commit'i durdurur.
- **Sorgu:** Claude bir şey ararken önce [[index]] sayfasını okur.
- **Bakım:** `/wiki-bakim` ile çelişki, eskimiş bilgi, yetim sayfa ve kırık link taraması.
- **Çakışma:** Copia birden çok worktree'de paralel geliştiriliyor; `.gitattributes` içindeki `merge=union` iki oturumun log kayıtlarını elle birleştirmeye gerek bırakmadan alt alta koyar.

**Neden:**
- Her yeni oturumda "ne yaptık, nerede kaldık" sıfırdan cevaplanmasın.
- Kararların nedeni commit mesajlarında kaybolmasın.
- Proje sahibi projeyi Türkçe takip edebilsin.

**Elenen seçenekler:**
- Bilgiyi Claude'un kendi hafıza dosyalarında tutmak: oturumlar ve worktree'ler arasında paylaşılmıyor, proje sahibi okuyamıyor.
- Wiki'yi İngilizce yazmak: depo açık kaynak olduğu için düşünüldü, ama wiki'nin asıl okuru proje sahibi.

**Açık:** Depo herkese açık olduğundan wiki de herkese görünür. Wiki'ye gizli bilgi yazılmaz; yine de wiki'nin depoda kalıp kalmayacağı [[acik-sorular]] sayfasında.

**İlgili sayfalar:** [[skiller-ve-ajanlar]], [[log]], [[durum]].
