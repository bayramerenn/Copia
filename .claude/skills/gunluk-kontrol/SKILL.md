---
name: gunluk-kontrol
description: Copia'nın günlük durum özetini çıkarır - açık worktree ve dallar, commit edilmemiş işler, derleme sağlığı, gelen kutusu, açık sorular ve hatırlatmalar. Proje sahibi "günlük kontrol", "bugün ne var", "nerede kaldık" dediğinde ya da günün ilk oturumunda kullan.
---

# Günlük kontrol

Yalnızca okur, hiçbir şeyi değiştirmez (derleme hariç; o da yalnızca `build/` ya da DerivedData'ya yazar). Sonucu proje sahibine kısa, sade Türkçe bir özet olarak ver: önce dikkat isteyenler, sonra "yolunda" olanlar tek satırda.

## Bakılacaklar

1. **Gelen kutusu:** `wiki/gelen-kutusu.md`'de not var mı? Varsa en başta söyle ve işlemeyi öner.
2. **Nerede kaldık:** `wiki/durum.md` → "Sırada" ilk üç madde; `grep "^## \[" wiki/log.md | tail -5`.
3. **Paralel işler:** `git worktree list` ve `git branch -vv`. Commit edilmemiş değişikliği olan worktree'ler (`git -C <yol> status --short`), `main`'e göre önde/geride olan dallar, `main`'e birleşmiş ama silinmemiş dallar. Başka bir worktree'de iş varsa yalnızca bildir; dokunma.
4. **Uzak depo:** `git fetch --quiet` sonrası `main` ile `origin/main` farkı. Açık PR'lar: `gh pr list`.
5. **Derleme:** `xcodebuild -project Copia.xcodeproj -scheme Copia -configuration Debug build -quiet 2>&1 | grep -E "error:|warning:" | sort -u | head -20`. Hata varsa en başa koy; uyarı sayısını söyle.
6. **Açık sorular:** `wiki/acik-sorular.md` → "Karar bekleyenler" ve "Senin yapacağın işler"; en eski ya da en acil iki tanesi.
7. **Hatırlatmalar:** `wiki/durum.md` içinde tarihi gelmiş ya da geçmiş hatırlatma var mı?

Özette dikkat isteyen bir şey çıkarsa ne yapılabileceğini bir cümleyle öner; kendi başına düzeltmeye girişme.
