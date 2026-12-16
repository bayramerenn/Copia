---
amac: Tekrar eden işler için yazılan skill'lerin ve ajanların ne işe yaradığını ve ne zaman kullanılacağını anlatır.
tur: konu
kaynaklar: ["[[CLAUDE|CLAUDE.md]]"]
guncelleme: 2026-12-17
---

# Skill'ler ve ajanlar

**Bu ne:** Sık tekrar eden işler, adımları ve dersleri unutulmasın diye `.claude/skills/` (skill) ve `.claude/agents/` (ajan) altında yazılı. Skill, Claude'un bir işi yaparken izlediği talimattır; ajan ayrı çalışıp sonucu rapor eden yardımcıdır. Sen de adıyla çağırabilirsin (örnek: `/gunluk-kontrol`).

**Neden (2026-12-17):** Wiki düzeni kurulurken Nighttold'da işe yarayan skill ve ajan yapısı Copia'ya uyarlandı. Copia'nın sunucusu, mağazası ve testçisi yok; bu yüzden oradaki yayın skill'leri yerine Copia'nın kendi riskleri yazıldı: gerçek pano geçmişini bozmamak, kilitli öğelerin sızmaması ve doküman kuralı.

| Ad | Tür | Ne zaman |
| --- | --- | --- |
| `gunluk-kontrol` | skill | Günün ilk oturumunda: gelen kutusu, nerede kaldık, açık worktree ve dallar, derleme, açık sorular. Yalnızca okur. |
| `derle-ve-dene` | skill | Bir iş "bitti" denmeden önce derleyip gerçek uygulamada denemek. |
| `migration-ekle` | skill | Veritabanı şemasına kolon, tablo ya da FTS değişikliği eklemek. |
| `wiki-bakim` | skill | Wiki'de çelişki, eskimiş bilgi, yetim sayfa ve kırık link taraması. |
| `dokuman-denetimi` | ajan | Commit/PR öncesi: değişen Swift kodunda İngilizce `///` yorum kuralı. Yalnızca okur. |
| `gizlilik-denetimi` | ajan | Yakalama, depolama, kilit ya da yeni kütüphaneye dokunan işlerde gizlilik değişmezleri. Yalnızca okur. |

**Skill olmayan iki düzen:**
- `.githooks/pre-commit`: wiki dışında bir dosya değişip `wiki/log.md` ve `wiki/durum.md` commit'e eklenmemişse commit durur (2026-12-17'den beri `durum.md` de denetleniyor). Konu ve karar sayfalarını hook denetlemiyor. Her yeni klonda bir kez `git config core.hooksPath .githooks` gerekir.
- `.gitattributes` içinde `wiki/log.md merge=union`: paralel worktree'ler aynı anda günlüğe yazınca git iki kaydı da alt alta koyar.

**İlkeler:**
- Proje sahibinin gerçek pano geçmişine dokunan her adım (silme, temizlik, migration denemesi, açık Copia'yı kapatma) onay bekler; skill'ler onayın yerini tutmaz.
- Pano içeriği, anahtar ve kişisel veri skill çıktılarına ve wiki'ye yazılmaz. Depo herkese açık.
- Bir skill'in anlattığı adım yanlış çıkarsa skill düzeltilir; aynı hata ikinci kez yaşanmaz.

**İlgili sayfalar:** [[wiki-obsidian]], [[gizlilik]], [[kilitli-ogeler]], [[depolama-ve-arama]].
