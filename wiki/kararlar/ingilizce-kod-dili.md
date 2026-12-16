---
amac: Koddaki tüm yorum ve belgelerin İngilizce olması ve her öğeye /// belge yorumu yazılması kuralını kaydeder.
tur: karar
durum: aktif
tarih: 2026-07-11
kaynaklar: ["[[CLAUDE|CLAUDE.md]]", "CONTRIBUTING.md", "commit bfd03cf"]
guncelleme: 2026-12-17
---
# Kod içi dil İngilizce, her öğeye belge yorumu

**Karar:** Koddaki tüm yorumlar (belge ve satır içi) ile proje belgeleri (README, CONTRIBUTING, CLAUDE.md) İngilizce. Eklenen veya değiştirilen her tür, metot, özellik ve enum case için `///` belge yorumu zorunlu. Parametre, dönüş değeri ve fırlattığı hatalar da yazılıyor.

**Neden:**
- İlk kod Türkçe yorumlarla yazılmıştı. Açık kaynak hazırlığında İngilizceye çevrildi (bkz. [[acik-kaynak-copia]]). Yabancı katkıcıların kodu okuyabilmesi için.
- Belge yorumu kuralının gerekçesi yazılı değil. Test hedefi olmadığı için niyeti kodun yanında tutmaya yaradığı düşünülebilir, ama bu bir çıkarım.

**Not:** Bu wiki bilerek Türkçe. Sahip Türkçe okuyor. Kod ve repo içi İngilizce belgeler bu kuraldan etkilenmiyor (bkz. [[wiki-obsidian]]).

**Elenen seçenekler:** Türkçe yorumlarla devam etmek terk edildi.

**İlgili sayfalar:** [[skiller-ve-ajanlar]], [[wiki-obsidian]], [[acik-kaynak-copia]]
