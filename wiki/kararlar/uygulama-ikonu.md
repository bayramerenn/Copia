---
amac: Copia'nın uygulama ikonunun neden siyah zemin üzerinde metal kartlardan bir "C" olduğunu kaydeder.
tur: karar
durum: aktif
tarih: 2026-12-20
kaynaklar: ["[[CLAUDE|CLAUDE.md]]"]
guncelleme: 2026-12-20
---
# Uygulama ikonu

**Karar:** İkon, koyu grafit zeminde fırçalanmış metal kartların yay boyunca dizilip bir "C" oluşturduğu tasarım. Kartlardan birinde küçük turuncu bir ışık var. Görseli sahip Gemini ile üretti; Claude gri zemini kesti, ikonu Apple'ın ızgarasına (1024'lük tuvalde 824 piksellik gövde) yerleştirdi ve tüm boyutları üretti. Dosyalar: `Copia/Assets.xcassets/AppIcon.appiconset/`.

**Neden:**
- Kartlar pano geçmişini, "C" harfi Copia adını taşıyor. Küçük boyutta (32 piksel) bile "C" olarak okunuyor.
- Siyah ve metal, gizlilik odaklı sade bir araç hissi veriyor ve Dock'taki renkli ikonlar arasında ayırt ediliyor.

**Elenen seçenekler:**
- Mor ya da pastel geçişli ikonlar: sahip, yapay zekâ çıktılarının hep bu tarzda olduğu için istemedi.
- Buzlu camdan yarı saydam kart yığını: fazla sıradan, küçük boyutta dağılıyor.
- Claude'un çizdiği beş renk yönü (Grafit, Kobalt, Krem, Zümrüt, Sinyal): sahip Gemini'deki metal sürümü seçti.

**Menü çubuğu simgesi (2026-12-20):** Logonun kartlarından çıkarılmış tek renkli bir siluet; `MenuBarIcon` adıyla şablon görsel olarak duruyor, macOS açık ve koyu menü çubuğunda kendisi renklendiriyor. Renkli logo 18 pikselde siyah bir kareye döndüğü ve menü çubuğu simgeleri tek renk olduğu için kullanılmadı. Görsel bulunamazsa eski sistem simgesi (`doc.on.clipboard`) çıkıyor.

**İlgili sayfalar:** [[urun]], [[menu-cubugu-ajani]], [[acik-kaynak-copia]]
