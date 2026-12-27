# 06 — UI/UX, Ekran Envanteri, Widget'lar ve Kritik Akışlar

> **Mobile-First & Sıfır Yatay Taşma:** Sabit `maxHeight`, ekranı kilitleyen sabit piksel genişliği veya taşma üreten katı kolon oranları kullanılmaz. Minimum dokunma alanı `48×48 dp`, metin kontrastı `≥ 4.5:1` (WCAG AA), `textScaleFactor` `1.0–2.0` arası taşmasız yerleşim zorunludur.

---

## 1. Herkes İçin Kolay Kullanım İlkeleri (Tüm Kullanıcı Tipleri)

Ayrı bir "basit/profesyonel mod" ayrımı yapılmaz; aşağıdaki kolaylıklar her kullanıcıya varsayılan olarak sunulur:
1. **5 Dakikalık Hızlı Kurulum Sihirbazı (`/yapilar/yeni` → `hizliKurulumTamamla`):** `Apartman` veya `Site` (`blokSayisi`, varsayılan açık *"Tüm blokları da ben yönetiyorum"* anahtarı; kapatılırsa bloklar **`Harici Yönetim`** olarak açılır ve Site ↔ Blok aidatı cari olarak takip edilir) + bölüm sayısı (site için **blok başına bölüm**) + sabit aylık aidat + opsiyonel IBAN → sistem tek seferde varsayılan `esit` dağıtımlı 1 yıllık `IsletmeProjesi`, `genel` + 1 `banka`/`nakit` cüzdanı ve aylık aidat şablonunu hazırlar. *(Üst başlık hiyerarşisi: `Site Adı` → `Site Adı - Blok Adı` → `Site Adı - Blok Adı - Daire X`.)*
2. **Akıllı Varsayılanlar:** `isletme` fonu açık, `%5` faiz ve `5 gün` vade müsamahası hazır gelir; diğer fonlar (`yedekAkce`, `demirbas`, `kidemTazminati`) ihtiyaç anında formdaki *"Gelişmiş"* bölümünden seçilir.
3. **Tek Akış "Gider Kaydet ve Öde":** Kullanıcı tek formda fatura girip *"Hemen Ödendi"* seçebilir; backend ayrı `tahakkuk` + `tahsilat` satırı üretir.
4. **Sade, Katlanabilir Menü:** Sık kullanılanlar (`Özet`, `Aidat & Borçlar`, `Tahsilat`, `Duyurular`, `Talepler`) üstte; ileri araçlar (`İç Tahakkuk`, `Dava`, `Devir-Teslim`, `Sayaç`, `Kurul`, `Organizasyon`) katlanabilir *"Gelişmiş"* grubunda yer alır.
5. **Canlı Önizleme & WhatsApp Paylaşım Metni:** Toplu borçlandırmada anlık özet (*"12 bölüm × 1.000,00 ₺ = 12.000,00 ₺"*); SMS kontörü olmadan tek tıkla kopyalanabilir veya `wa.me` ile paylaşılabilir hazır hatırlatma metni.
6. **Yumuşak `kararId` Uyarısı & "+ Hızlı Karar Ekle":** **Hiçbir** işlemde (`faizIndirimiUygula`, `fonTransferiOlustur`, bütçe/oran sapması, özel fon harcaması) `kararId` zorunlu değildir; form kilitlenmek yerine *"Karar no girilmedi — denetim izinde 'Onaysız' işaretlenecek"* onay kutusuyla ilerler ve dialog içinde **"+ Hızlı Karar Ekle"** mini satırı sunulur.
7. **Kasadaki Gerçek Para:** Ana ekranda en üstte **`Nakit + Banka`** toplamı tek net rakam olarak gösterilir; teknik **`genel_*`** cüzdanları UI listelerinde gizlenir.
8. **Kart Rozet Sınırı:** Özet kartlarında (`YapiKarti`, `TahakkukKarti`, `BolumKarti`) en kritik **1–2 durum rozeti** gösterilir (alt satırdaki sayısal `_StatBadge` sayaçları bu sınıra dahil değildir); diğerleri detay ekranında yer alır.
9. **Sade Varsayılanlar:** `bulunduguKatMin`/`bulunduguKatMax` dağıtım modelleri *"Gelişmiş"* altında gizlenir; `Genel Kurul`da varsayılan akış `Anket + Karar PDF`tir (dijital hazirun/vekalet opsiyoneldir).
10. **Sade Türkçe UI Etiket Sözlüğü (Veri Modeli Aynı Kalır):**
    - `Tahakkuk` → *"Borç / Alacak Kaydı"* | `Ters Kayıt + Mahsup` → *"İptal Et (Düzeltme Kaydıyla)"* | `Virman` → *"Hesaplar Arası Aktarım"* | `Açılış Devri` → *"Eski Dönemden Kalan Bakiye"* | `Kıstelyevm` → *"Gün Bazlı Paylaştırma"* | `Blok Notu` → *"Yönetime Not"*.
11. **"Gelir Kaydet ve Tahsil Et" & Tek "Düzelt / Geri Al" Aksiyonu:** `"Gider Kaydet ve Öde"` akışının simetriği olarak peşin gelirler için `"Gelir Kaydet ve Tahsil Et"` (`gelirKaydetVeTahsilEt`) sunulur. Düzeltmelerde ayrı menüler yerine tek **"Düzelt / Geri Al"** aksiyonu açılır; sistem arka planda `mahsup` ise ters kayıt, gerçek tahsilatsa düzeltme (`tahsilatDuzelt`) seçer.
12. **Faz 1–2 Sade Form Kuralı & Tek Dokunuşlu `kararId`:** `faz2OtomasyonAktif == false` iken `faizOrani` ve `avans` ayarları işlem formlarından gizlenir (yalnızca yapı ayarları sayfasında *"Faz 2'de aktif"* etiketiyle görünür). `kararId` uyarısı oturum içinde bir kez bilgilendirilir; her formda tekrar onay kutusu yerine **"Kaydet (Kararsız)"** ve ikincil **"Karar Bağla"** butonları sunulur.
13. **Rol Bazlı Kısa Bilgilendirme Bantları & Sakin Sade Özet:**
    - **`sakin`/`malik`/`kiraci` Ödeme Ekranı:** Üstte tek net rakam (*"Ödenecek Toplam: X ₺"*), altında açılır *"Detayı Göster"* alanı (anapara, gecikme/temerrüt faizi, avans). Ödeme sonrası dekont/makbuz doğrudan indirilir.
    - **`malik` (kiraya veren & hisseli):** *"Kiracı avansına aktar"* vs *"Malik avansına aktar"* ve *"varsayılan borç sorumlu malik"* yanında 1 cümlelik mikro-kopya yer alır.
    - **`denetci`:** `cooling-off` ve *"Neden bireysel daire borcunu göremiyorum? (KMK m. 41 & KVKK gereği mali/yapısal denetim toplam ve maskeli hareketlerle yürütülür)"* bilgi kutusu gösterilir; her hareket satırında doğrudan **"Şerh / Not Ekle"** ikonu bulunur.
    - **`temsilci`:** `denetci` yetki farkı ve Temsilciler Kurulu arsa payı ağırlığı kısa açıklama kartıyla sunulur.
    - **`eski yönetici`:** *"Canlı kasa/banka bakiyesi yerine görev sonu devir-teslim özeti gösterilir"* açıklaması yer alır.
14. **Genel Cüzdan & Yönetici Bildirim Özeti:** Teknik `genel_*` cüzdanları tüm UI listeleri, PDF/rapor ve form seçimlerinden kesinlikle gizlidir. `yonetici` `/yapi/:id/bildirimler` ekranında teknik alanlar (`dedupeKey`, `denemeSayisi`) olmadan *"Gönderilen / Başarısız Hatırlatmalar Özeti"* görür.
15. **Hazır Banka Şablonları & Tek Tık Ziyaretçi Çıkışı:** Banka ekstresi içe aktarmada yaygın 6 banka (Ziraat, Garanti, İş Bankası, Yapı Kredi, VakıfBank, Akbank) hazır şablonu ve `UTF-8`/`Windows-1254` otomatik kodlama algılama sunulur. `guvenlik`/`danisma` ekranında aktif ziyaretçi satırlarında tek dokunuşluk **"Çıkış Yap"** butonu yer alır.

---

## 1.5. Tasarım Sistemi, Görsel Dil ve Renk Token'ları

> **Tasarım Hedefi:** Kullanımı kolay, yeterince detaylı ama anlaşılır, güncel ve modern görünümlü, insanların günlük bankacılık/fintech uygulamalarından alışık olduğu düzende; renkleri tutarlı, canlı ve güven verici bir arayüz (Material 3 temelli).

### Görsel & Yapısal İlkeler
- **Alışıldık Düzen:** Mobilde alt sekme çubuğu (`≤ 5` sekme), üstte arama/geri/bağlam değiştirici, tek bakışta ana KPI kartı ve ferah dikey kart listeleri kullanılır; kullanıcı arayüzü yeniden öğrenmek zorunda kalmaz.
- **Sakin ve Ferah Kartlar:** Ağır kalın renkli dış çerçeveler yerine **nötr ince kenarlık (`1 px`) + hafif gölge + yumuşak tonlu durum rozeti** tercih edilir.
- **Rakam Okunabilirliği:** Tüm parasal tutarlarda **`tabular-nums`** (`FontFeature.tabularFigures()`) kullanılır; listelerde alt alta gelen tutarlar düzgün hizalanır.
- **Yeterli Detay, Kademeli Açılım:** Ana ekranda yalnızca karar için gereken özet (tutar, son gün, durum) gösterilir; faiz/kırılım/teknik detaylar *"Detayı Göster"* alanı veya detay ekranında açılır.

### Renk Paleti (`AppColors` — Açık & Koyu Mod, WCAG AA ≥ 4.5:1)

| Rol / Token | Açık Mod | Koyu Mod | Kullanım Amacı |
|---|---|---|---|
| `AppColors.derinLacivert` (Marka) | `#0F2B46` | `#E6EEF8` | Ana başlıklar, güçlü marka vurgusu, güven tonu |
| `AppColors.canliMavi` (Primary CTA) | `#1D6FE2` | `#4D94FF` | Ana butonlar, aktif sekme, seçili filtre, linkler |
| `AppColors.arkaPlan` | `#F6F8FB` | `#0B1220` | Sayfa arka planı (ferah, göz yormayan nötr) |
| `AppColors.kartYuzeyi` | `#FFFFFF` | `#152033` | Kartlar, dialoglar, alt sheet'ler |
| `AppColors.kenarlik` | `#E2E8F0` | `#24344D` | İnce `1 px` ayırıcılar ve kart kenarlığı |
| `AppColors.koyuCelikGrisi` (İkincil Metin) | `#475569` | `#94A3B8` | Açıklama, tarih, alt bilgi metinleri |
| `AppColors.basariYesili` (Gelir / Ödendi) | `#16A34A` *(arka plan `#DCFCE7`)* | `#4ADE80` *(arka plan `#143322`)* | Ödenen tutarlar, onaylı durumlar, pozitif özet |
| `AppColors.altinSarisi` (Uyarı / Yaklaşan) | `#D97706` *(arka plan `#FEF3C7`)* | `#FBBF24` *(arka plan `#3A2E10`)* | Yaklaşan vade, `≤ 30 gün` kalan dönem |
| `AppColors.turuncu` (Dikkat / Geçici) | `#EA580C` *(arka plan `#FFEDD5`)* | `#FB923C` *(arka plan `#3B1E10`)* | Geçici bütçe, gecikmiş gider, dikkat gerektiren aksiyon |
| `AppColors.koyuKirmizi` (Hata / Gecikme) | `#DC2626` *(arka plan `#FEE2E2`)* | `#F87171` *(arka plan `#3D1519`)* | Gecikmiş alacak, hata mesajı, ters kayıt/iptal uyarısı |

### Tipografi Skalası (`Outfit` — Sistem Fallback Destekli)

| Seviye | Boyut | Ağırlık | Satır Yüksekliği | Kullanım |
|---|---|---|---|---|
| **KPI / Ana Tutar** | `26–28 px` | `w800` | `1.2` | Cüzdan toplamı, ödenecek toplam (`tabular-nums`) |
| **Ekran Başlığı** | `20 px` | `w700` | `1.25` | AppBar ve sayfa başlıkları |
| **Kart / Bölüm Başlığı** | `16 px` | `w600` | `1.3` | Yapı adı, grup başlığı, tutar özeti |
| **Gövde Metni** | `14–15 px` | `w400 / w500` | `1.45` | Açıklamalar, form etiketleri, liste satırları |
| **İkincil / Meta** | `12–13 px` | `w500` | `1.35` | Tarih, kategori, alt açıklama |
| **Durum Rozeti** | `11 px` | `w600` | `1.2` | `Ödendi`, `Gecikmiş`, `Geçici Bütçe` çipleri (min `11 px`) |

### Spacing, Radius, Gölge & Bileşen Standartları
- **Boşluk Sistemi:** `4 px` tabanlı (`4 / 8 / 12 / 16 / 20 / 24 / 32 px`). Ekran kenar boşluğu mobilde `16 px`, geniş ekranda `24 px`; kart iç boşluğu `14–16 px`; kartlar arası `12 px`.
- **Köşe Yarıçapı (`border-radius`):** Kart `14 px`, buton ve form alanı `12 px`, alt sheet üst köşe `20 px`, durum rozeti `999 px` (pill).
- **Gölge (Elevation):** Açık modda yumuşak tek katman (`rgba(15, 43, 70, 0.05)`, `blur: 12`, `offset: (0, 3)`); koyu modda gölge yerine belirgin `1 px` kenarlık (`#24344D`).
- **Buton Hiyerarşisi:** Her görünümde en fazla **`1` adet ana (`FilledButton`, `canliMavi`)** aksiyon; ikincil aksiyonlar `OutlinedButton`, ters kayıt/iptal/silme aksiyonları kırmızı `TextButton` / `FilledButton.tonal` + onay dialogu ile sunulur.

---

## 2. Ekran Envanteri & `RoutePaths`

- **Kimlik & Onboarding:** `/giris`, `/kayit`, `/sifre-sifirla`, `/baslangic`, `/davet-sahiplen` (URL fragment **`#code=`** + `history.replaceState`), `/onboarding-import` (F3).
- **Yapı & Birim:** `/yapilar`, `/yapilar/yeni`, `/yapi/:yapiId`, `/yapi/:yapiId/kurulum`, `/yapi/:yapiId/bolum/:bolumId`, `/yapi/:yapiId/davetler`, `/yapi/:yapiId/kvkk`, `/yapi/:yapiId/ayarlar`, `/yapi/:yapiId/ayarlar/sanal-pos` (F2), `/yapi/:yapiId/devir-teslim` (F3).
- **Finans:** `/yapi/:yapiId/finans`, `/yapi/:yapiId/tahakkuklar/:tahakkukId`, `/yapi/:yapiId/tahsilatlar`, `/yapi/:yapiId/tahsilatlar/:tahsilatId`, `/yapi/:yapiId/butce`, `/yapi/:yapiId/gecikmis-gelirler`, `/yapi/:yapiId/gecikmis-giderler`, `/yapi/:yapiId/beklenen`, `/yapi/:yapiId/ozet-rapor` (F3), `/yapi/:yapiId/avans-havuzu` (F2), `/yapi/:yapiId/ic-tahakkuklar` (F3), `/yapi/:yapiId/cuzdanlar`, `/yapi/:yapiId/cuzdanlar/:cuzdanId`, `/yapi/:yapiId/isletme-projeleri*`, `/yapi/:yapiId/periyodik-sablonlar` (F2), `/yapi/:yapiId/banka-eslestirme` (F2, `< 600px` satır-kart/accordion önizleme), `/yapi/:yapiId/odeme-bildirimleri`, `/yapi/:yapiId/sayac-okuma` (F4), `/yapi/:yapiId/raporlar`.
- **Operasyon & Hukuk:** `/yapi/:yapiId/operasyon` (birleşik `Talepler`, `Duyurular`, `Kararlar`, `Denetim İzi` sekmeli), `/yapi/:yapiId/raporlar` (anlık `KMK İşletme Defteri` / `Bölüm Ekstresi` / `Dönem Özeti`, Formula Injection korumalı CSV, `Outfit` + QR'lı `%PDF` `TL`, `Dönemi Kapat ve Arşivle`), `/yapi/:yapiId/talepler*`, `/yapi/:yapiId/davalar*` (F3), `/yapi/:yapiId/kararlar*`, `/yapi/:yapiId/duyurular*`, `/yapi/:yapiId/belgeler`, `/yapi/:yapiId/genel-kurul` (F4), `/yapi/:yapiId/anketler` (F4), `/yapi/:yapiId/guvenlik` (F4), `/yapi/:yapiId/rezervasyon` (F4).
- **Hesap, Bildirim, Yasal & Hata:** `/hesap/profil` (ad/telefon düzenleme + KVKK geçişi), `/hesap/kvkk` (dışa aktar `24 sa` + silme), `/hesap/ibanlar`, `/hesap/guvenlik`, `/hesap/kvkk-silme`, `/hesap/kvkk-disa-aktar`, `/bildirimler`, `/yapi/:yapiId/bildirimler`, `/yapi/:yapiId/raporlar/asenkron`, `/yasal/*`, `/destek`, `/hata/403`, `/hata/404`, `/bakim`, `/guncelleme-gerekli`.
- **Kişiler & Portallar:** `/kisiler`, `/kisi/:kisiId`, `/avukat` (çoklu yapı atanmış dava & cari portalı), `/sakin/bakiye`, `/sakin/odeme` (F2 sepet + F1 dekontlu bildirim), `/sakin/odeme/sonuc` (F2, 3DS callback), `/sakin/talepler`, `/sakin/duyurular`, `/sakin/anketler` (F4), `/sakin/kararlar`, `/sakin/belgeler`, `/sakin/rezervasyon` (F4), `/tedarikci*` (F3).
- **Yönetim, Org & Sistem:** `/yapi/:yapiId/denetim-kayitlari`, `/yapi/:yapiId/bildirim-sablonlari` (F2), `/org/:orgId/*` (F4, panelde POS/DLQ/mutabakat özet kartı dahil), `/sistem/mutabakat-uyarilari`, `/sistem/dlq`, `/sistem/bildirim-kuyrugu`, `/sistem/cron-log`, `/sistem/pos-onaylari`, `/sistem/abonelikler`, `/sistem/organizasyonlar*`, `/sistem/kvkk`, `/sistem/ayarlar`, `/sistem/yoneticiler`, `/sistem/destek`.

### Responsive Breakpoint & Navigasyon Standardı
- **Kalıcı Sol Navigasyon (`ShellRoute`):** Kimlik/onboarding/kurulum/hata ekranları (`/giris`, `/kayit`, `/sifre-sifirla`, `/baslangic`, `/davet-sahiplen`, `/yapilar/yeni`, `/yapi/:id/kurulum`, `/hata/*`, `/bakim`, `/guncelleme-gerekli`) hariç tüm ana ekranlarda sol navigasyon çubuğu görünür:
  - **`< 600 px` (Mobil / Dar):** Daraltılmış sol ikon rayı (`NavigationRail`, `minWidth: 52`, tooltip'li; `2.0x` yazı ölçeğinde taşmasız).
  - **`600–1024 px` (Tablet):** Etiketli sol `NavigationRail`.
  - **`> 1024 px` (Geniş Web/Masaüstü):** Katlanabilir sol kenar menü (`240 / 76 px`).
- **Oturum Kalıcılığı & Giriş Yönlendirmesi:** Firebase `authStateChanges()` ile oturum otomatik korunur; giriş/yenileme sonrasında kullanıcı doğrudan `/yapilar` ekranına gider (`/baslangic` yalnızca kullanıcının hiç yapısı yoksa veya yeni yapı eklerken açılır).
- **Telefon & Giriş Form UX:** Telefon girişinde `+90 ` öneki hazır gelir, veritabanına E.164 (`+905055554455`) yazılır, kartlarda **`0505 555 44 55`** (`tabular-nums`) olarak gösterilir (maskelenmiş/e-posta dokunulmaz). `/giris` ekranında `min 10 karakter` kuralı uygulanmaz (yalnızca `/kayit` / şifre belirlemede geçerlidir).
- **Zorunlu Güncelleme (`/guncelleme-gerekli`):** API `426 GUNCELLEME_GEREKLI` veya `X-App-Version < MIN_SUPPORTED_VERSION` durumunda kapatılamayan güncelleme yönlendirme ekranı açılır.

### WhatsApp Hatırlatma Paylaşım Metni Şablonu (Faz 1)
- `"Sayın {adBasHarf}, {yapiAdi} {bolumEtiketi} için {donem} dönemine ait {tutarTL} tutarındaki ödemenizin son günü {sonOdeme}'dir. Detay: {kisaLink}"` — TCKN, IBAN veya açık telefon içermez; `Uri.encodeComponent` ile `https://wa.me/` bağlantısı üretilir.

### Auth Guard, Landing & Yönlendirme Kuralları
- Oturum yok → `/giris` (`/yasal/*`, `/destek`, `/davet-sahiplen` açık; `redirectAfterLogin` korunur).
- Rolsüz → `/baslangic`; yalnızca `malik`/`kiraci` → `/sakin/bakiye`; `sakin` → `/sakin/duyurular`; `tedarikci` → `/tedarikci`; `avukat` → `/yapi/:id/davalar`; `personel` → `/yapi/:id/guvenlik` (kapalıysa `/talepler`); `denetci`/`temsilci` → `/yapi/:id/ozet-rapor`; tek yapı → `/yapi/:id`; çok yapı → `/yapilar`.
- **Kanonik Sakin Yönlendirmesi:** Yalnızca `malik`/`kiraci`/`sakin` `/yapi/:id/(kararlar|belgeler|duyurular|rezervasyon|anketler|talepler)` açarsa `/sakin/*` karşılığına yönlendirilir.
- **Claim Hydration:** `kisiId` claim eksikse tek seferlik `getIdToken(true)`; hâlâ boşsa `/baslangic`.
- **Çoklu Rol / Yapı:** Ayrı alt sekmeler ve üst barda bağlam/yapı değiştirici.
- **Faz Flag Guard:** Kapalı faz modüllerinin menüsü gizlenir, deep-link'te *"Bu modül henüz aktif değil."* kartı gösterilir.

---

## 3. Çekirdek Widget & Zorunlu Ekran Durumları

- **Zorunlu Durumlar:** Her ekranda `loading` (layout kayması yapmayan skeleton), `empty` (açıklama + birincil aksiyon), `error` (hata kodu eşlemeli Türkçe mesaj + `Yeniden Dene`), `partialSuccess` (toplu işlemlerde `başarılı / hatalı` satır özeti).
- **`TahakkukKarti`:** Ana kart + `%90` genişliğinde alt kartlar (faiz/temerrüt/ödeme); dar ekranda (`< 360px`) alt alta `Wrap`. Rozet çipleri: `Ters Kayıt`, `Açılış Devri`, `Düzeltildi`, `Bütçe Dışı`, `Kıstelyevm`.
- **`TahsilatKarti`:** Ödeme yöntemi ikonu, cüzdan yönü, tutar, kırılım çipi ve `dekontPath` için `15 dk` signed URL önizleme.
- **`YapiKarti` & `BolumKarti`:** Sabit `maxHeight` yok; `minHeight` + `Wrap` + `Semantics`. `YapiKarti` rozetleri: `Geçici Bütçe` (`aktifProjeGeciciMi`), `Proje Eksik`, `Süresi Doldu`, `N Gün`.
- **`CuzdanKarti`, `OdemeBildirimiKarti`, `TalepKarti`, `DavaKarti`, `KisiKarti`:** Sabit `maxHeight` yok, `minHeight` ile esner.
- **Grid Listeler:** `Tahakkuklar` için `LayoutBuilder` + satır-gruplu `SliverList.builder`; `Bakiye`/`İstatistik`/`Kişi` için `LayoutBuilder` + `Wrap` (`.floor()` kolon hesabı).
- **Optimistik UI Yasağı:** Finansal mutasyonlarda sunucu onayı gelmeden UI bakiyesi güncellenmez.

---

## 4. Kritik İş-İşlem Akışları & Form Kuralları

- **Çoklu Borç Sepeti ile Sanal POS Ödeme (F2):** Sepet → komisyon/taksit özeti + Mesafeli Satış onayı → `Ödemeyi Başlat` (kilitli + `idempotencyKey`) → 3DS redirect → dönüşte `3 sn` poll (max `60 sn`).
- **Dönem Kapanışı (`donemKapatVeArsivle`):** Açık uyarı yoksa ve yeni proje hazırsa **tek ekran özet + tek onay butonu**; açık uyarı varsa tek kaydırılabilir sayfada **Özet → Uyarı Onayı → Kapat** (yapı adını yazarak kesinleştirme yalnızca uyarılı/büyük kapanışta istenir).
- **Banka Ekstresi İçe Aktarma (F2):** Dosya seç → kolon eşleştir → mükerrer & hata önizleme → onayla (`< 600px` accordion/kart).
- **Toplu Borçlandırma & Geri Alma:** Largest Remainder önizleme → `idempotencyKey` kilitli chunk ilerleme → geri almada ters kayıt + `mahsup` uyarısı.
- **Terminoloji & Format:** UI'da `"daire"` yerine **`"bölüm"`** (yalnızca `BolumTipi.daire` etiketi `"Daire"`). Para: **`1.250,50 ₺`** (`tr_TR`), Tarih: **`GG.AA.YYYY`** (`Europe/Istanbul`).
- **Başlıca Form Kuralları:**
  - TCKN (`11` hane + algoritma), Vergi No (`10` hane), IBAN (`TR` + `24` rakam + `MOD-97`), Telefon (`+90` E.164), E-posta (RFC), Tutar (`> 0`, max `2` ondalık).
  - `Yapı`: `ad` `2–120`, `arsaAlani > 0`, `vergiNumarasi` opsiyonel (`10` hane).
  - `Bölüm`: `bolumNumarasi > 0` (tekil), `arsaPayi > 0`, hisse toplamı `1.0 ± 0.001`.
  - `Anket`: `2–10` seçenek; `arsaPayiAgirlikliMi == true` ise `hedefRoller.length == 1 && hedefRoller[0] IN (malik, temsilci)`.
  - `Periyodik Şablon`: `tetiklemeGunu` `1–31`, `bitisDonemi >= baslangicDonemi` (opsiyonel).
  - `Talep`: `baslik` `3–120`, `aciklama` `5–1.000`, max `5` foto (`5 MB`/foto).
  - `Banka CSV/XLSX`: max `10 MB / 5.000` satır, Formula Injection nötralizasyonu.
  - Hisseli mülkiyet anketinde ikinci ortak malik oy değiştirmeye çalışırsa ilk oyun `oyVerenKisiId`/`oyTarihi` özetiyle bilgi kartı gösterilir.
- **Geri Al (Undo):** Operasyonel taslak silme/arşivleme ve filtre sıfırlamada `5 sn` snackbar `Geri Al`; finansal mutasyonlarda ters kayıt kullanılır.

<!-- LOSSLESS_REFERENCE_START -->

---

> **Kayıpsız Tam UI/UX, Widget Kodları, Dialoglar, Ekran Sözleşmeleri & Form Kuralları:** Aşağıdaki bölümler orijinal şartnameden eksiksiz aktarılmıştır.

## Tam Referans — Finans Widget Kodları, Ekranlar & Dialoglar

## WİDGET’LAR

### TAHAKKUK KARTI

Tahakkuk kartı iki parçadır: **Ana kart** ve **alt kartlar**. Alt kartlar genişliği ana kartın `%90`’ı olacak şekilde ana karta bitişik olarak alt alta yerleşir; faiz ve tahsilat bilgilerini gösterir.

- **Esnek Yerleşim (Sıfır Yatay Taşma):** Sabit `maxHeight` veya katı `%75/%25` kolon kilidi **kullanılmaz**. Geniş ekranlarda `Row` içinde `Expanded` + esnek `Flexible` bloklarla iki kolon gösterilir; dar ekranlarda (`maxWidth < 360`) açıklama ile tutar/durum bloğu `Wrap` veya alt alta yerleşime geçerek okunabilirliği korur.
- Ana kartın 1. bloğunda açıklama, tarih-saat, kategori ve karşı taraf adı; 2. bloğunda tutar, güncel bakiye ve ödeme durumu (‘Ödendi’, kalan gün veya geciken gün) yer alır.
- Alt kartların leading kısmında ikon + ‘Ödeme’/‘Faiz’/‘Temerrüt’ etiketi + tarih-saat; en sağda tutar (faizse kalan tutar da dahil) yer alır. Tahsilat yeşil, faiz kırmızı ağırlıklıdır.
- **Normal** ve **Birimli** iki modu vardır. **Alan Sırası:** `normal` modda `Açıklama → Tarih-Saat → Kategori → Karşı Taraf Adı` | `Tutar → Güncel Bakiye → Durum`; `birimliMi: true` modda leading alanında ana kartın diğer bölümünde yer almayan kaynak/hedef taraf adı ayrıca gösterilir.
- **Durum Rozet Çipleri (`Wrap`):** Kartın alt başlık satırında gerektiğinde `Ters Kayıt`, `Açılış Devri`, `Düzeltildi`, `Bütçe Dışı` ve `Kıstelyevm` çipleri taşmasız (`Wrap(spacing: 6, runSpacing: 4)`) gösterilir.
- Karta tıklanınca **Tahakkuk Detay Dialogu** açılır.
- Görüntüleyen aktör açısından gider `-` kırmızı, ödenmiş gelir `+` yeşil, ödenmemiş gelir gri gösterilir.

### TAHSİLAT KARTI

Tahsilat hareketlerini `/yapi/:yapiId/tahsilatlar` ve `/yapi/:yapiId/cuzdanlar/:cuzdanId` ekranlarında gösteren sabit yükseklik sınırı olmayan esnek karttır (`minHeight: 72`):
- **1. Blok (Leading/Sol):** Ödeme yöntemi ikonu (`nakit`, `bankaHavale`, `eft`, `krediKarti`, `otomatikOdeme`, `mahsup`), açıklama, tarih-saat ve `kaynakCuzdanAdi → hedefCuzdanAdi` özeti.
- **2. Blok (Trailing/Sağ):** Toplam tutar (`formatKurusTL`), alt satırda anapara / faiz / temerrüt / avans kırılım çipi (`Wrap`).
- **Rozetler (`Wrap`):** Gerektiğinde `Düzeltildi`, `Ters Kayıt`, `Grup (${odemeGrupId})` ve `Dekontlu` çipleri taşmasız gösterilir.
- **Etkileşim:** Karta tıklanınca detay alt sheet'i / `/yapi/:yapiId/tahsilatlar/:tahsilatId` açılır; varsa `dekontPath` için `15 dk` signed URL ile önizleme ve `mahsup` dışı gerçek tahsilatlarda yetkili yönetici için `Tahsilat Düzelt` aksiyonu sunulur.

### BAKİYE KARTI

Bakiye tanımı ve tutarını kompakt kart içinde alt alta gösteren, sabit yükseklik sınırı olmayan esnek karttır. Tıklandığında üst widget’a bildirir.

### İSTATİSTİK KARTI

Solda ikon, sağda `Expanded` içinde iki satır (tanım ve miktar) gösteren esnek karttır.

### DİĞER ÇEKİRDEK KART SÖZLEŞMELERİ (`CuzdanKarti`, `OdemeBildirimiKarti`, `TalepKarti`, `DavaKarti`, `KisiKarti`)

- **`CuzdanKarti`:** Tip ikonu + `gorunenAd` + `fonTuru` rozeti; sağda `guncelBakiyeKurus` (`formatKurusTL`). `CuzdanTuru.borc` kartları mutlak borç olarak kırmızı/turuncu etiketlenir.
- **`OdemeBildirimiKarti`:** Gönderen adı/bölüm no + `islemTarihi` + `tutarKurus`; `durum` rozeti (`Beklemede` / `Onaylandı` / `Reddedildi`) ve varsa `Dekontlu` çipi. Tıklandığında `OdemeBildirimiIncelemeDialog` açılır.
- **`TalepKarti`:** Öncelik şeridi (`acil`/`yuksek`/`normal`/`dusuk`), `baslik`, bölüm no (veya `Ortak Alan`), `durum` rozeti ve `olusturulmaTarihi`. Tıklandığında `/yapi/:yapiId/talepler/:talepId` açılır.
- **`DavaKarti`:** `dosyaNo`/`mahkemeAdi`, bağlı bölüm/tahakkuk sayısı, `durum` rozeti ve varsa `Önerilen Durum Onayı Bekliyor` çipi. Tıklandığında `/yapi/:yapiId/davalar/:davaId` açılır.
- **`KisiKarti`:** Solda avatar/baş harfler, sağda `Expanded` içinde ad, rol rozetleri ve `birincilIletisim` (`eski yönetici` için sunucuda maskelenmiş). Sabit `maxHeight` yoktur (`minHeight: 68`).

### TAHAKKUKLAR GRID LİSTESİ

Parametre olarak `birimliMi` ve tahakkuk id listesi alır; ilgili tahakkuk ve tahsilatları getirip akışkan grid halinde gösterir. *(Not: Örnekteki `CustomScrollView` mutlaka sınırlı yükseklikli bir parent — ör. `Expanded` — içinde veya üst bir `CustomScrollView`'ın doğrudan sliver'ı olarak kullanılır; sınırsız `Column` içine çıplak konulmaz.)* Alt kart sayıları değişken olduğundan sabit kare kutu üreten `SliverGridDelegateWithMaxCrossAxisExtent` ve 1.000+ kayıtta sanallaştırmasız bellek yükü oluşturan düz `Wrap` **kullanılmaz**; bunun yerine `LayoutBuilder` ile kolon sayısını (`1`, `2`, `3`...) hesaplayıp **`SliverList.builder` içinde satır-gruplu `Row` (`CrossAxisAlignment.start`)** ile hem dinamik yükseklikli hem de sanallaştırılmış yerleşim kurulur:

```dart
LayoutBuilder(
  builder: (context, constraints) {
    const spacing = 12.0;
    final columns = (constraints.maxWidth / 460).floor().clamp(1, 4);
    final rowCount = (tahakkuklar.length / columns).ceil();
    return CustomScrollView(
      slivers: [
        SliverList.builder(
          itemCount: rowCount,
          itemBuilder: (context, rowIndex) {
            final start = rowIndex * columns;
            final end = (start + columns).clamp(0, tahakkuklar.length);
            return Padding(
              padding: const EdgeInsets.only(bottom: spacing),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: List.generate(columns, (colIndex) {
                  final idx = start + colIndex;
                  return Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(left: colIndex == 0 ? 0 : spacing),
                      child: idx < end
                          ? TahakkukKarti(tahakkuk: tahakkuklar[idx], birimliMi: birimliMi)
                          : const SizedBox.shrink(),
                    ),
                  );
                }),
              ),
            );
          },
        ),
      ],
    );
  },
)
```

### BAKİYELER VE İSTATİSTİKLER GRID LİSTESİ

Sabit `crossAxisCount = 7` veya erişilebilirlik font büyütmesinde (`textScaleFactor > 1.3`) dikey taşma üreten sabit `childAspectRatio: 2.2` **kullanılmaz**. `LayoutBuilder` + satır-gruplu `ListView.builder` (veya az öğeli özet şeritlerde `Wrap`) ve yalnızca `ConstrainedBox(minHeight: 72)` ile her kartın en az `~150px` genişliğini ve içeriğine göre esneyen yüksekliğini koruyan akışkan yerleşim kullanılır:

```dart
LayoutBuilder(
  builder: (context, constraints) {
    const spacing = 8.0;
    final columns = (constraints.maxWidth / 180).floor().clamp(1, 6);
    final itemWidth = (constraints.maxWidth - spacing * (columns - 1)) / columns;
    return Wrap(
      spacing: spacing,
      runSpacing: spacing,
      children: kartlar.map((k) => SizedBox(width: itemWidth, child: k)).toList(),
    );
  },
)
```

Kartlara tıklandığında ilgili kart kimliği üst widget’a bildirilir.

## EKRANLAR

Tüm listeleme ekranlarında ortak standartlar: **cursor-based sayfalama (`limit(25)`)**, arama çubuğu, tarih/kategori/cüzdan filtreleri, **boş durum (empty state)** ve **hata/yeniden dene** görünümü bulunur.

### AKTÖR FİNANS EKRANI

Aktörün tüm finansal hareketlerini görüntüleyip filtreleyebildiği, arama yapabildiği, yeni tahakkuk/tahsilat ekleyebildiği ve cüzdanları arasında gezinebildiği ekrandır.

### GECİKMİŞ GELİRLER / GİDERLER EKRANLARI

Giriş yapmış yöneticinin yetkili olduğu tüm birimlerin vadesi geçmiş aktif gelir veya gider tahakkuklarını listeler. Özet kartlarda anapara ve faiz ayrı ayrı gösterilir.

### BEKLENEN GELİRLER / GİDERLER EKRANLARI

Vadesi henüz gelmemiş aktif gelir veya gider tahakkuklarını vade tarihine göre artan sırada listeler.

### İŞLETME PROJELERİ EKRANI

Yapının dönem bazlı asıl ve ek işletme projelerini listeler, durum rozeti (`Taslak` / `Kesinleşti` / `Ek`) ve PDF önizleme bağlantısı içerir.

### İŞLETME PROJESİ EKLEME/GÜNCELLEME EKRANI

Initial olarak `IsletmeProjesi` alırsa güncelleme, almazsa yeni ekleme modunda açılır. Kesinleşmiş (`kesinlestiMi == true`) projelerde tutarlar değiştirilemez; yeni ek işletme projesi açılması gerekir.

## DİALOGLAR

Tüm dialoglar mobilde tam ekran / alt sheet veya `ConstrainedBox(maxWidth: 640)` ile akışkan açılır; yatay kaydırma oluşmaz.

### TAHAKKUK DETAY DİALOGU
- **Amaç:** Seçilen tahakkukun tüm bilgilerini, faiz/temerrüt dökümünü ve bağlı tahsilat geçmişini gösterir.
- **İçerik:** Kaynak–hedef, kategori, açıklama, `tutarKurus`, `guncelAnaparaKurus`, `faiz`, `guncelBakiyeKurus`, vade/durum, `olusturulmaTarihi`, varsa `iliskiliTahakkukId` / `topluIslemId`.
- **Aksiyonlar:** `Tahsilat Ekle` (aktifse), `Yasal Takip Başlat` (gecikmişse), `Ters Kayıt Oluştur` (silme/iptal yerine).

### TAHAKKUK EKLEME FORM DİALOGU
- **Amaç:** Tekil tahakkuk oluşturur.
- **Alanlar:** Kaynak/Hedef seçici (`TarafTuru` + arama), kategori, açıklama, tutar (`₺` giriş → kuruşa çevrilir), `zamani` (normal tahakkukta en fazla 45 gün geçmiş; ilk kurulum açılış devrinde `acilisDevriOlustur` ile 45 gün sınırı aranmaz ve `AltButce.tahakkukEdenKurus`'u etkilemez), `sonOdeme`, `faizOrani` (varsayılan `butce.faizOrani`), periyodik ayarları.
- **Doğrulama:** Tutar > 0, kaynak ve hedef seçili olmalı (aynı aktör yalnızca düzeltme açıklamasında izinli). Supabase Edge Function / RPC üzerinden kaydedilir.

### TAHSİLAT EKLEME FORM DİALOGU
- **Amaç:** Bir tahakkuka kısmi, tam veya fazla ödeme (avans havuzu destekli) tahsilatı girer.
- **Alanlar:** Tahsilat tutarı ("Tamamını Öde" kısayolu; `guncelBakiyeKurus` aşılırsa artan kısım `AvansBakiye`'ye aktarılacağı uyarıyla gösterilir), kaynak/hedef cüzdan seçici (varsayılan `genel`), yöntem, tarih, açıklama, isteğe bağlı dekont yükleme.
- **Önizleme:** Girilen tutarın temerrüt faizi → gecikme faizi → anapara → avans havuzu dağılımını anlık gösterir.
- **Güvenlik:** Form açılışında `idempotencyKey` üretilir; gönderim butonu işlem bitene kadar kilitlenir.

### TOPLU BORÇLANDIRMA FORM DİALOGU
- **Amaç:** Bir yapının tüm bloklarına veya bölümlerine tek seferde borç tahakkuku oluşturur.
- **Alanlar:** Hedef yapı, kategori, açıklama, toplam tutar veya birim başı tutar, `DagitimModeli`, `zamani`, `sonOdeme`, hariç tutulan bölümler.
- **Önizleme:** Largest Remainder kuruş dağıtım tablosu ve toplam doğrulaması (`sum(payKurus) == toplamTutarKurus`) onay öncesi gösterilir.

### ALT BÜTÇE EKLEME FORM DİALOGU
- **Amaç:** İşletme projesine veya bütçeye yeni gelir/gider alt bütçe kalemi ekler.
- **Alanlar:** `IslemTipi` (gelir/gider), `kategori`, `miktarKurus` (₺ giriş), `DagitimModeli`.

### BÜTÇE GÜNCELLEME FORM DİALOGU
- **Amaç:** Aktif bütçenin rehber parametrelerini (`faizOrani`, `yasalTemerrutFaizOrani`, `aidatGunu`, `sonOdemeMusadesi`, `ekButceLimiti`) günceller. Alt bütçe tutarları doğrudan değiştirilmez; ek işletme projesi ile eklenir.

### CÜZDAN EKLEME/GÜNCELLEME DİALOGU
- **Amaç:** Aktöre yeni özel cüzdan ekler veya mevcut cüzdanın görünen adını/aktiflik durumunu günceller.
- **Kısıt:** Varsayılan `genel` cüzdan silinemez ve pasife alınamaz. `CuzdanTip` ve `CuzdanTuru` oluşturulduktan sonra değiştirilemez (bakiye tutarlılığı için).

### TAHSİLAT DÜZELTME DİALOGU (`tahsilatDuzelt`)
- **Amaç:** Gerçek tahsilatlarda (`nakit`, `bankaHavale`, `eft`, `krediKarti`, `otomatikOdeme`) banka/fiili kayda göre kontrollü tutar, tarih, cüzdan veya açıklama düzeltmesi yapar (`mahsup` tahsilatlarında kapalıdır).
- **Önizleme & Onay:** `odemeGrupId` paylaşan kayıtlarda varsayılan `grup` modu seçilidir (`tekilSatir` modu ek yönetici onayı ister). Etkilenecek sonraki tahsilat/faiz olayı sayısı (`replay`) önceden gösterilir; `> 50` olayda **`REPLAY_LIMIT_ASILDI`** uyarısıyla `mutabakat_uyarilari` inceleme kaydına yönlendirilir.

### FAİZ AFFI / SULH / İSKONTO DİALOGU (`faizIndirimiUygula`)
- **Amaç:** Anaparaya dokunmadan gecikme veya temerrüt faizini kısmen/tamamen siler (`sabitTutar`, `yuzde`, `tamaminiSilVeDurdur`).
- **Alanlar & Kısıt:** `kararId` (opsiyonel/teşvik; girilmezse yumuşak uyarı + `'onaysiz'` audit izi), indirim tipi, tutar/yüzde ve açıklama. Güncel faiz → indirim sonrası kalan faiz önizlemesi ve onay kutusu zorunludur.

### AVANS MAHSUP VE AVANS İADE DİALOGU (`avansMahsupUygula` / `avansIadeEt`)
- **Amaç:** Aynı `FonTuru` içindeki `AvansBakiye`yi açık tahakkuka mahsup eder veya nakit/havale ile iade eder (`kategoriKodu: 'avans_iadesi'`, `butceDisiMi: true`).
- **Kısıt:** Farklı fonlar arası otomatik mahsup kapalıdır; iade tutarı kullanılabilir `AvansBakiye.bakiyeKurus` değerini aşamaz.

### TOPLU TAHSİLAT / ÇOKLU BORÇ KAPATMA DİALOGU
- **Amaç:** Seçilen birden fazla açık tahakkuku tek `odemeGrupId` ve tek dekont/yöntemle kapatır.
- **Önizleme:** `icra_masrafi` → temerrüt → gecikme → anapara → avans dağıtım özeti ve toplam kontrolü onay öncesi gösterilir.

### SAKİN DEVRİ VE KISTELYEVM DİALOGU (`kistelyevmDuzelt`)
- **Amaç:** Bölüm satışı veya kiracı giriş-çıkışında devir tarihini alır, eski/yeni sakinin gün paylarını Largest Remainder ile önizler ve `rolSenkronizeEt` + kıstelyevm tahakkuklarını atomik tetikler.
- **Uyarı:** Ödenen anapara önce eski sakin payına sayılır; fazla kısım eski sakinin `AvansBakiye` havuzuna aktarılır.

### DAVA AÇMA / KAPATMA VE BORÇ EKLEME DİALOGU
- **Amaç:** Seçilen gecikmiş tahakkukları davaya bağlar (`davaAcVeTahakkukBagla`), sonradan doğan borcu mevcut davaya ekler veya davayı `reddedildi`/`feragat`/`sulh` ile kapatarak `yasalTakipBitisTarihi` set eder.

### TALEP ATAMA VE MASRAF BAĞLAMA DİALOGU
- **Amaç:** Açık talebe `personel` veya `tedarikci` atar; çözüm/kapatma aşamasında varsa oluşan masraf tahakkukunu (`tahakkukId`) bağlar. *(Taslak `IsletmeProjesi`, `Anket`, `Duyuru` silinebilir; `yokSayildi` banka hareketi ve `reddedildi` ödeme bildirimi yalnızca gerekçeli yeni kayıt/durum incelemesiyle yönetilir.)*

---

## Tam Referans — Birim Ekranları & Widget Kodları (`YapiKarti`, `BolumKarti`, Secondary App Bar)

## EKRANLAR

Hiyerarşik düzen: **Yapı Listesi** (toplu yapılar + blok olmayan ana yapılar) → **Yapı Ekranı** (toplu ise bloklar, ana ise bölümler) → **Bölüm Ekranı** (sakinler). İleri gidiş kart tıklamasıyla, geri gidiş Secondary App Bar’daki geri butonuyladır.

### YAPI LİSTESİ EKRANI
Toplu yapıları ve blok türünde olmayan ana yapıları `olusturulmaTarihi` azalan sırayla akışkan grid’de listeler.

### YAPI EKRANI
Üstte **Yapı Özet Menü Kartı**, altında bağlı blok (`Yapi` kartları) veya bölüm (`Bolum` kartları) listesi yer alır.

### BÖLÜM EKRANI
Üstte **Bölüm Özet Menü Kartı**, altında bölümün aktif sakinleri (`KisiKart`) listelenir. Geçmiş sakinler sekmesi alt koleksiyondan lazy-load edilir.

## WİDGET’LAR

### YAPI KARTI

Tüm verisini doğrudan kendisine verilen `Yapi` modelinden (denormalize özet alanlar dahil) alır; **hiçbir dış/async provider çağrısı yapmaz**. Sabit `maxHeight` kullanılmaz; yalnızca `minHeight` vardır ve içerik büyüdüğünde kart taşmadan esner. Rozet (**`kalanGun`**) aktif `IsletmeProjesi.donemBitisi` tarihinden `Yapi.aktifProjeBitisTarihi` alanına denormalize edilerek hesaplanır (N+1 sorgu oluşmaz; aktif işletme projesi / bütçe döneminin bitişine kalan günü gösterir; `aktifProjeBitisTarihi == null` ise sessizce gizlemek yerine **`Proje Eksik`** uyarı rozeti gösterilir) ve kartın içinde güvenli boşlukla sunulur (komşu kartların üstüne binmez). Örnek kodda kullanılan `formatKurusTL`, `_StatBadge`, `_getTipRenk`, `_getTipEtiketi` ve renk/ikon çözümleyicileri ortak UI yardımcı katmanından (`core/utils/formatters.dart` ve `core/widgets/stat_badge.dart`) sağlanır.

```dart
Widget buildYapiKarti(BuildContext context, Yapi yapi) {
  final isTopluYapi = yapi.tip == YapiTipi.toplu;
  final borderColor = _getYapiRenk(yapi.tur);
  final icon = _getYapiIkon(yapi.tur);
  final kalanGun = yapi.aktifProjeBitisTarihi != null
      ? gunFarkiIstanbul(yapi.aktifProjeBitisTarihi!, istanbulSimdi())
      : null;

  return Container(
    constraints: const BoxConstraints(minHeight: 112),
    decoration: BoxDecoration(
      color: AppColors.kartYuzeyi,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: AppColors.kenarlik, width: 1.0),
      boxShadow: [
        BoxShadow(
          color: AppColors.derinLacivert.withValues(alpha: 0.05),
          blurRadius: 12,
          offset: const Offset(0, 3),
        ),
      ],
    ),
    child: Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(13),
        onTap: () {
          context.push('/yapi/${yapi.id}');
        },
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              // 1. Satır: Simge + Ad + Opsiyonel Kalan Gün / Proje Eksik Rozeti (kart içinde, taşmasız)
              Row(
                children: [
                  Icon(icon, color: borderColor, size: 26),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      yapi.ad,
                      style: const TextStyle(
                        fontFamily: 'Outfit',
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                        color: AppColors.derinLacivert,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (yapi.aktifProjeGeciciMi) ...[
                    const SizedBox(width: 8),
                    Flexible(
                      fit: FlexFit.loose,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: AppColors.turuncu,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Text(
                          'Geçici Bütçe',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: 'Outfit',
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ] else if (kalanGun == null || kalanGun <= 30) ...[
                    const SizedBox(width: 8),
                    Flexible(
                      fit: FlexFit.loose,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: kalanGun == null ? AppColors.koyuKirmizi : AppColors.altinSarisi,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          kalanGun == null
                              ? 'Proje Eksik'
                              : (kalanGun < 0
                                  ? 'Süresi Doldu'
                                  : (kalanGun == 0 ? 'Bugün Doluyor' : '$kalanGun Gün')),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: 'Outfit',
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: kalanGun == null ? Colors.white : AppColors.derinLacivert,
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 8),
              // 2. Satır: Blok/Bölüm sayısı & İletişim Kişisi (akışkan Wrap)
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 12,
                runSpacing: 4,
                children: [
                  Text(
                    isTopluYapi
                        ? '${yapi.blokSayisi} Blok | ${yapi.toplamBolumSayisi} Bölüm'
                        : '${yapi.toplamBolumSayisi} Bölüm',
                    style: const TextStyle(
                      fontFamily: 'Outfit',
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppColors.koyuCelikGrisi,
                    ),
                  ),
                  if (yapi.iletisimKisiAdi?.isNotEmpty == true)
                    Text(
                      yapi.iletisimKisiAdi!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: 'Outfit',
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: AppColors.koyuCelikGrisi,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              // 3. Satır: Gecikmiş Bakiye & Sayaçlar (Wrap ile dar ekranda taşmasız)
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 12,
                runSpacing: 6,
                children: [
                  Wrap(
                    spacing: 10,
                    runSpacing: 4,
                    children: [
                      if (yapi.gecikmisAlacakKurus > 0)
                        Text(
                          'Alacak: ${formatKurusTL(yapi.gecikmisAlacakKurus)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: 'Outfit',
                            fontSize: 14,
                            fontWeight: FontWeight.w900,
                            color: AppColors.koyuKirmizi,
                          ),
                        ),
                      if (yapi.gecikmisBorcKurus > 0)
                        Text(
                          'Borç: ${formatKurusTL(yapi.gecikmisBorcKurus)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: 'Outfit',
                            fontSize: 14,
                            fontWeight: FontWeight.w900,
                            color: AppColors.turuncu,
                          ),
                        ),
                    ],
                  ),
                  Wrap(
                    spacing: 12,
                    runSpacing: 4,
                    children: [
                      Semantics(label: '${yapi.acikTalepSayisi} açık talep', child: _StatBadge(icon: Icons.construction, count: yapi.acikTalepSayisi)),
                      Semantics(label: '${yapi.gorevliIdleri.length} görevli', child: _StatBadge(icon: Icons.engineering, count: yapi.gorevliIdleri.length)),
                      Semantics(label: '${yapi.aktifDavaSayisi} aktif dava', child: _StatBadge(icon: Icons.balance, count: yapi.aktifDavaSayisi)),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
```

### BÖLÜM KARTI

Tüm verisini doğrudan kendisine verilen `Bolum` modelinden alır; dış provider çağrısı yapmaz. Sabit `maxHeight` yoktur.

```dart
Widget buildBolumKarti(BuildContext context, Bolum bolum) {
  final borderColor = _getTipRenk(bolum.tip);
  return Container(
    constraints: const BoxConstraints(minHeight: 76),
    decoration: BoxDecoration(
      color: AppColors.kartYuzeyi,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: AppColors.kenarlik, width: 1.0),
      boxShadow: [
        BoxShadow(
          color: AppColors.derinLacivert.withValues(alpha: 0.05),
          blurRadius: 12,
          offset: const Offset(0, 3),
        ),
      ],
    ),
    child: Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(13),
        onTap: () {
          context.push('/yapi/${bolum.yapiId}/bolum/${bolum.id}');
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 10.0),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 36),
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '${bolum.bolumNumarasi}',
                        style: const TextStyle(
                          fontFamily: 'Outfit',
                          fontSize: 22,
                          fontWeight: FontWeight.w900,
                          color: AppColors.derinLacivert,
                        ),
                      ),
                      if (bolum.kapiNumarasi?.isNotEmpty == true)
                        Text(
                          bolum.kapiNumarasi!,
                          style: const TextStyle(
                            fontFamily: 'Outfit',
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: AppColors.koyuCelikGrisi,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            bolum.iletisimKisiAdi?.isNotEmpty == true
                                ? bolum.iletisimKisiAdi!
                                : 'İletişim Kişisi Yok',
                            style: const TextStyle(
                              fontFamily: 'Outfit',
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.derinLacivert,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        if (bolum.dolulukDurumu != DolulukDurumu.dolu) ...[
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                            decoration: BoxDecoration(
                              color: AppColors.koyuCelikGrisi.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              bolum.dolulukDurumu == DolulukDurumu.bos ? 'Boş Bölüm' : 'Tadilatta',
                              style: const TextStyle(
                                fontFamily: 'Outfit',
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: AppColors.koyuCelikGrisi,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                        ],
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: _getTipRenk(bolum.tip).withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: _getTipRenk(bolum.tip).withValues(alpha: 0.35), width: 1.0),
                          ),
                          child: Text(
                            _getTipEtiketi(bolum.tip),
                            style: TextStyle(
                              fontFamily: 'Outfit',
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: _getTipRenk(bolum.tip),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 12,
                      runSpacing: 4,
                      children: [
                        if (bolum.gecikmisBakiyeKurus > 0)
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 260),
                            child: Text(
                              bolum.enEskiGecikmisSonOdeme != null
                                  ? '${formatKurusTL(bolum.gecikmisBakiyeKurus)} | ${gecikmeGunuHesapla(bolum.enEskiGecikmisSonOdeme!)} Gün'
                                  : formatKurusTL(bolum.gecikmisBakiyeKurus),
                              softWrap: true,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontFamily: 'Outfit',
                                fontSize: 14,
                                fontWeight: FontWeight.w900,
                                color: AppColors.koyuKirmizi,
                              ),
                            ),
                          ),
                        Wrap(
                          spacing: 10,
                          runSpacing: 4,
                          children: [
                            Semantics(label: '${bolum.acikTalepSayisi} açık talep', child: _StatBadge(icon: Icons.construction, count: bolum.acikTalepSayisi)),
                            Semantics(label: '${bolum.aktifDavaSayisi} aktif dava', child: _StatBadge(icon: Icons.balance, count: bolum.aktifDavaSayisi)),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
```

### SECONDARY APP BAR, HIZLI BAĞLANTI KARTLARI VE ÖZET MENÜ KARTLARI
- **Secondary App Bar:** Yapı listesinde yalnızca arama çubuğu; yapı ve bölüm ekranlarında arama çubuğu + geri butonu içerir.
- **Yapı / Bölüm Hızlı Bağlantı Kartları:** Net gelir-gider, gecikmiş alacak, aktif dava, açık talep vb. bilgileri gösterir ve tıklandığında ilgili ekrana yönlendirir. Erişilebilirlik font büyütmesinde (`textScaleFactor > 1.3`) dikey taşma oluşmaması için sabit `childAspectRatio` yerine `LayoutBuilder` + `Wrap` ve `minHeight` ile akışkan yerleşir.
- **Yapı / Bölüm Özet Menü Kartı:** İlgili ekranın en üstünde genişliğe yayılır, yüksekliğini içeriğe göre alır.

---

## Tam Referans — Kişiler Ekranları & Widget'ları

## EKRANLAR VE WİDGET’LAR

- **Kişi Ekle/Güncelle Ekranı:** Initial `Kisi` verilmişse güncelleme, verilmemişse ekleme modunda açılır.
- **Kişi Listesi:** Verilen kişi listesini reaktif olarak `Kişi Kartı` ile `Kişiler Grid Listesi` içinde gösterir.
- **Kişi Ekranı:** Kişinin tüm bilgilerini eksiksiz gösterir. Roller **Supabase PostgreSQL RLS** düzeyinde yalnızca görüntüleyen kullanıcının yetkili olduğu birimleri döndürecek şekilde filtrelenir.
- **Kişi Kartı:** Solda avatar/baş harfler, sağda `Expanded` içinde ad, rol ve `kisi.birincilIletisim`. Sabit `maxHeight` yerine `minHeight` kullanılır.
- **Kişiler Grid Listesi:** `LayoutBuilder` + `Wrap` (`.floor()` kolon hesabı ve `minHeight`) ile mobilde 1, tablette 2, geniş ekranda 3–4 akışkan kolon.

---

## Tam Referans — Ekran Envanteri, Auth Guard, Ekran Bazlı Widget Sözleşmeleri, Kritik Akışlar & Onay/Hata Metinleri

## EKRAN ENVANTERİ, `RoutePaths` VE AUTH GUARD

- **Kimlik & Onboarding:** `/giris`, `/kayit`, `/sifre-sifirla`, `/baslangic` (rolsüz kullanıcı yönlendirme), `/davet-sahiplen` (deep link — kod query param `?code=` yerine URL fragment `#code=` ile taşınır ve okuma sonrası `history.replaceState` ile temizlenir), `/onboarding-import` (Excel/CSV sihirbazı).
- **Yapı & Birim:** `/yapilar`, `/yapilar/yeni` (`rolsüz` ilk yapı kurulumu + mevcut yönetici / org yöneticisi için yeni yapı), `/yapi/:yapiId` *(alt yapı/`blok` deep-link'lerinde üst `topluYapi` breadcrumb'ı)*, `/yapi/:yapiId/kurulum` (ilk kurulum kontrol listesi: Bölüm → Cüzdan → İşletme Projesi → Açılış Devri → Periyodik Şablon), `/yapi/:yapiId/bolum/:bolumId`, `/yapi/:yapiId/davetler` (toplu davet izleme/yeniden gönderme), `/yapi/:yapiId/kvkk` (Legal Hold / KVKK silme takip görünümü), `/yapi/:yapiId/ayarlar`, `/yapi/:yapiId/ayarlar/sanal-pos` (6493 `merchant`/`sub-merchant` onboarding ve onay durumu), `/yapi/:yapiId/devir-teslim`.
- **Finans:** `/yapi/:yapiId/finans`, `/yapi/:yapiId/tahakkuklar/:tahakkukId` (deep-link detay), `/yapi/:yapiId/tahsilatlar`, `/yapi/:yapiId/tahsilatlar/:tahsilatId` (deep-link detay & dekont), `/yapi/:yapiId/butce`, `/yapi/:yapiId/gecikmis-gelirler`, `/yapi/:yapiId/gecikmis-giderler`, `/yapi/:yapiId/beklenen`, `/yapi/:yapiId/ozet-rapor` (`denetci`/`temsilci` toplu özet ekranı), `/yapi/:yapiId/avans-havuzu`, `/yapi/:yapiId/ic-tahakkuklar`, `/yapi/:yapiId/cuzdanlar`, `/yapi/:yapiId/cuzdanlar/:cuzdanId`, `/yapi/:yapiId/isletme-projeleri`, `/yapi/:yapiId/isletme-projeleri/yeni`, `/yapi/:yapiId/isletme-projeleri/:projeId`, `/yapi/:yapiId/periyodik-sablonlar`, `/yapi/:yapiId/banka-eslestirme`, `/yapi/:yapiId/odeme-bildirimleri`, `/yapi/:yapiId/sayac-okuma` *(200+ bölüm için CSV/Excel toplu okuma içe aktarma dahil; `denetci`/`temsilci` yalnızca `sayacOzetGetir` toplamını görür)*, `/yapi/:yapiId/raporlar`.
- **Operasyon & Hukuk:** `/yapi/:yapiId/talepler`, `/yapi/:yapiId/talepler/:talepId` (yönetici ve atanan `personel` detay), `/yapi/:yapiId/davalar`, `/yapi/:yapiId/davalar/:davaId`, `/yapi/:yapiId/kararlar`, `/yapi/:yapiId/kararlar/:kararId`, `/yapi/:yapiId/duyurular`, `/yapi/:yapiId/duyurular/:duyuruId`, `/yapi/:yapiId/belgeler`, `/yapi/:yapiId/genel-kurul`, `/yapi/:yapiId/anketler`, `/yapi/:yapiId/guvenlik`, `/yapi/:yapiId/rezervasyon`.
- **Kişiler & Sakin Portalı:** `/kisiler`, `/kisi/:kisiId`, `/sakin/bakiye` *(aktif ve ayrılan `malik`/`kiraci` için `Ekstre / Makbuz İndir`)*, `/sakin/odeme` (sepet + dekontlu bildirim sekmesi), `/sakin/odeme/sonuc` (3DS callback deep link — `niyetId`, `status`, `hataKodu`; refresh'te `OdemeNiyeti` sorgulanır, istemci asla başarı yazmaz), `/sakin/talepler`, `/sakin/duyurular`, `/sakin/anketler`, `/sakin/kararlar`, `/sakin/belgeler`, `/sakin/rezervasyon`.
- **Tedarikçi Portalı:** `/tedarikci` (atanan işler), `/tedarikci/isler/:talepId` (iş tamamlama: fotoğraf + açıklama + opsiyonel `faturaPath` veya `mazeretNotu`), `/tedarikci/odemeler` (kendi tahakkuk ve tahsilatları), `/tedarikci/belgeler` (yalnızca `tedarikciKisiId` eşleşen sözleşmeler).
- **Ortak Hesap, Bildirim, Yasal & Hata Ekranları:** `/hesap/profil` (MFA, şifre, bildirim tercihleri, **aktif cihazlar tekil çıkış / tüm cihazlardan çıkış**, e-posta doğrulama durumu, KVKK silme girişi), `/hesap/ibanlar` (`Kisi.ibanlari` yönetimi), `/hesap/guvenlik` (MFA kurulum/kurtarma), `/hesap/kvkk-silme`, `/hesap/kvkk-disa-aktar` (`bekliyor → isleniyor → imzalı indirme bağlantısı`), `/bildirimler` (uygulama içi bildirim geçmişi), `/yasal/kvkk`, `/yasal/aydinlatma`, `/yasal/acik-riza`, `/yasal/kullanim-kosullari`, `/yasal/mesafeli-satis`, `/destek` (SSS & iletişim), `/hata/403`, `/hata/404`, `/bakim`.
- **Yönetim, Organizasyon & Denetim:** `/yapi/:yapiId/denetim-kayitlari` (`yonetici`/`orgYon.` için maskeli CSV/PDF dışa aktarma dahil), `/yapi/:yapiId/bildirim-sablonlari` (SMS/e-posta şablonları, İYS/başlık durumu ve gönderim öncesi kontör maliyeti önizleme), `/org/:orgId/panel` (bağlı yapıların POS/DLQ/mutabakat özet kartı dahil), `/org/:orgId/yoneticiler`, `/org/:orgId/sms-kontor` (abonelik grace period uyarı bandı, `sms_kontor_hareketleri` geçmişi ve paket yenileme talebi dahil), `/org/:orgId/kvkk` (bağlı tüm yapılarda bekleyen KVKK/Legal Hold özeti), `/org/:orgId/raporlar` (çoklu yapı konsolide özet), `/org/:orgId/ayarlar` (firma profil/fatura bilgileri), `/sistem/mutabakat-uyarilari`, `/sistem/dlq`, `/sistem/bildirim-kuyrugu` (kalıcı `basarisiz` SMS/e-posta izleme ve manuel yeniden tetikleme), `/sistem/cron-log` (`cron_calisma_log` izleme & kısmi başarısız yapı yeniden tetikleme), `/sistem/pos-onaylari` (`yapi_pos_yapilandirmalari` onay/ret), `/sistem/abonelikler` (paket yenileme/süre uzatma onayı), `/sistem/organizasyonlar`, `/sistem/organizasyonlar/:orgId/sms-kontor`, `/sistem/ayarlar` (feature flag / kill-switch yönetimi), `/sistem/yoneticiler` (`sistem_yoneticileri` yönetimi), `/sistem/destek` (audit kayıtlı salt-okunur destek görünümü).
- **Auth Guard:** Oturum yoksa yalnızca `/giris`, `/kayit`, `/sifre-sifirla`, `/davet-sahiplen`, `/yasal/*` ve `/destek` açıktır. **Claim Hydration:** `davetDogrulaVeSahiplen` ve `yapiOlustur` `claimRefreshRequired: true` döndürdüğünde veya korumalı bir Supabase sorgusu öncesinde token'da `kisiId` claim'i eksikse istemci tek seferlik `getIdToken(true)` çalıştırır; hâlâ boşsa `/baslangic` ekranına yönlendirip oturum yenileme aksiyonu sunar. `donemBitisi` geçmiş ve kapatılmamış yapılarda üstte kalıcı uyarı bandı ve `/yapi/:yapiId/isletme-projeleri` → `Dönem Kapat` aksiyonu gösterilir. **Kanonik Sakin Yönlendirmesi:** Yalnızca `malik`/`kiraci`/`sakin` rolündeki kullanıcı `/yapi/:yapiId/(kararlar|belgeler|duyurular|rezervasyon|anketler|talepler)` linkine giderse `/sakin/*` karşılığına yönlendirilir (çift rota karmaşası önlenir). **Rol Bazlı Yapı Özeti Yönlendirmesi:** `denetci` veya `temsilci` `/yapi/:yapiId` rotasına giderse bireysel bölüm verisi göstermeyen `/yapi/:yapiId/ozet-rapor` ekranına (`temsilci` için `?blokId=...`) yönlendirilir. **Yeni Yapı Kurulum Akışı:** `yapiOlustur` başarıyla tamamlandığında kullanıcı doğrudan `/yapi/:yapiId/kurulum` ekranına yönlendirilir. **Faz 2 Modül Guard:** `sayacAktif`, `genelKurulAktif`, `anketAktif`, `guvenlikAktif`, `rezervasyonAktif` veya `saasOrgAktif` bayrağı kapalıyken ilgili menü öğeleri gizlenir ve deep-link’te *"Bu modül henüz aktif değil."* kartı gösterilir. **E-posta doğrulama kapısı:** Finansal mutasyon, yapı kurma ve davet gönderme öncesi e-posta veya telefon doğrulaması tamamlanmış olmalıdır. **Çoklu rol çakışma önceliği:** Aynı yapıda birden fazla role sahip kullanıcıda izinlerin birleşimi (`union`) uygulanır — tek istisna: **`yonetici` + `denetci` birlikte atanamaz (SoD)**; `yonetici` + `malik`/`kiraci` kendi bölüm işleminde `kendiIslemiMi: true` audit izi bırakır. Süresi dolmuş `eski yönetici` rolü yalnızca ilgili yönetim sekmesinde salt-okunur bandı gösterir, aktif `malik`/`kiraci` haklarını kısıtlamaz.

## UÇTAN UCA AKIŞ, ROL × AKSİYON MATRİSİ VE FORM/UI STANDARTLARI

- **Ana Akış:** `Kayıt/Davet → Rol Sahiplenme → Yapı/Bölüm Kurulumu → İşletme Projesi → Periyodik/Toplu Tahakkuk → Tahsilat/Banka Eşleştirme → Dönem Kapanışı (donemKapatVeArsivle)`.
- **Zorunlu Ekran Durumları:** `loading` (layout kayması yapmayan skeleton), `empty` (kısa açıklama + birincil aksiyon), `error` (hata kodu eşlemeli mesaj + `Yeniden Dene`), `partialSuccess` (toplu işlemlerde `başarılı / hatalı` satır özeti).
- **Rol × Aksiyon Özeti:** `sistemYoneticisi` (DLQ/mutabakat/cron/POS onayı/SMS kontör; müşteri yapılarında varsayılan audit kayıtlı `SO`), `organizasyonYoneticisi` (bağlı yapılar + kota/SMS kontör + devir/atama + denetim izi), `yonetici` (yapı finans & operasyon yazma; `topluYapi`de alt blok özet kalıtımı), `denetci` (KMK m. 41 bağımsız yapı denetimi: bütçe özeti + `denetciHareketGetir` ile maskeli gider/banka/virman/ters kayıt/faiz affı/audit log salt-okunur), `temsilci` (KMK blok temsilcisi: blok özeti + blok ortak alan `talepler` SO + Temsilciler Kurulu oy + blok notu), `malik` (kendi bölümü/sorumlu borçları + KMK müteselsil sorumlu kiracı gecikmiş özeti + genel kurul/arsa payı ağırlıklı oy), `kiraci` (kendi `kiraci` borçları + ödeme/talep + ortak alan rezervasyon önceliği), `ayrılan malik/kiraci` (eski `sorumlu_kisi_id` borcu salt-okunur + ödeme/ekstre), `sakin` (talep/duyuru/rezervasyon), `personel` (atanan talep, güvenlik/plaka sorgu [audit kayıtlı] ve `gorevAlani` security/danışma ise rezervasyon onayı), `tedarikci` (davetle kaydolunca atanan işleri tamamlama + kendi tahakkuk/ödemeleri), `avukat` (davetle kaydolunca atanan `davalar` + icra dökümü PDF salt-okunur).
- **Form Validasyonları:** TCKN (11 hane + algoritma kontrolü), Vergi No (10 hane), IBAN (`TR` + 24 rakam + MOD-97), Telefon (`+90` E.164), E-posta (RFC format), Tutar (`> 0`, en fazla 2 ondalık kuruş), Açıklama (varsayılan `min 3 / max 500` karakter; aksi belirtilen formlarda *Ek Form Alan Kuralları* tablosu esastır).
- **Erişilebilirlik:** Minimum dokunma alanı `48×48 dp`, metin kontrastı `≥ 4.5:1` (WCAG AA), `textScaleFactor` `1.0–2.0` arası taşmasız yerleşim.

## NAVİGASYON, LANDİNG ROUTE VE YETKİSİZ ERİŞİM KURALLARI

- **Çoklu Rol / Çoklu Yapı (Ayrı Alt Sekmeler & Bağlam Değiştirici):** Aynı kullanıcı hem `yonetici` hem başka bir yapıda `malik`/`kiraci` ise (veya aynı yapıda hem `denetci` hem `malik` ise) uygulama içinde **ayrı alt sekmeler** (`Yönetim`, `Denetim`, `Temsilcilik`, `Sakinim`, `Tedarikçi`, `Hukuk` — varsayılan açılış önceliği bu sırayladır; yalnızca kullanıcının aktif sahip olduğu rollerin sekmeleri görünür) sunulur. Birden fazla yapı/bölüm/bloğa/organizasyona bağlı **`organizasyonYoneticisi`**, `malik`/`kiraci` ("Aktif Bölümlerim" / "Ayrıldığım Bölümler" sekmesi dahil), `temsilci`, `personel`, `avukat` ve `tedarikci` için üst barda **bağlam/yapı değiştirici (workspace switcher)** gösterilir.
- **Sakin Finansal Fallback:** `sakin` rolü yanlışlıkla `/sakin/bakiye` veya `/sakin/odeme` deep-link'ine giderse `/sakin/duyurular` ekranına yönlendirilir (diğer yetkisiz rollerde `403`).
- **Başlangıç (Landing) Ekranı Kararı:**
  - Oturum yok → `/giris`.
  - Rolü/yapısı olmayan yeni kullanıcı → `/baslangic` (`Davet Kodu ile Katıl` veya `Yeni Yapı Oluştur`).
  - Yalnızca `malik`/`kiraci`/`sakin` → `/sakin/bakiye` (`sakin` için `/sakin/duyurular`).
  - Yalnızca `tedarikci` → `/tedarikci`.
  - Yalnızca `avukat` → `/avukat` (tek yapıysa `/yapi/:yapiId/davalar`).
  - Yalnızca `personel` → `gorev_alanlari` içinde `'guvenlik'` veya `'danisma'` varsa `/yapi/:yapiId/guvenlik` (`guvenlikAktif == false` iken `/yapi/:yapiId/talepler`), yalnızca `'teknik'`/`'temizlik'` ise `/yapi/:yapiId/talepler`.
  - Yalnızca `denetci` / `temsilci` → `/yapi/:yapiId/ozet-rapor` (`temsilci` için `?blokId=...`).
  - Tek aktif yönetilen yapı → `/yapi/:yapiId`; birden fazla yapı → `/yapilar`.
- **Deep-Link Koruma:** `/davet-sahiplen`, `/sakin/odeme` ve bildirim linki açıldığında oturum yoksa hedef rota bellekte saklanır (`redirectAfterLogin`), giriş tamamlanınca otomatik yönlendirilir.
- **Yetkisiz Erişim (403) ve Bulunamadı (404):**
  - Yetki yoksa **403 Erişim Yok** ekranı (*"Bu içeriği görüntüleme yetkiniz yok."*, `Ana Sayfaya Dön` butonu).
  - Silinmiş/geçersiz `yapiId`/`bolumId` → **404 Kayıt Bulunamadı** + üst listeye dönüş.
  - Oturum süresi dolduğunda mevcut ekran state'i kaybolmadan yeniden giriş modalı açılır.
- **Geri Dönüş (Back) Kuralı:** Çok adımlı formlarda kaydedilmemiş değişiklik varsa *"Değişiklikler kaybolacak. Çıkmak istiyor musunuz?"* onayı istenir.

## EKRAN BAZLI WİDGET SÖZLEŞMELERİ (ÖZET)

| Ekran | Veri Kaynağı | Yenileme | Varsayılan Sıralama / Filtre | Empty / Hata |
|---|---|---|---|---|
| `/yapilar` | Supabase `yapi_yetkileri` + `yapilar` | Stream + Pull-to-refresh | `olusturulmaTarihi DESC` | *"Henüz yapınız yok."* + `Yapı Oluştur` / `Davet Kodu Gir` |
| `/yapi/:id` | Supabase PostgreSQL `bolumler` (sub) | Stream + Pull-to-refresh | `bolumNumarasi ASC` | *"Bölüm eklenmemiş."* + `Bölüm Ekle` |
| `/yapi/:id/davetler`, `/yapi/:id/kvkk`, `/yapi/:id/kurulum` | Supabase (`kisi_davetler`, `kisi_hassas_veriler` özet) + Supabase (`kvkk_talepleri`) | Tekil fetch + işlem sonrası invalidate | Bekleyen/süresi dolmuş davetler; Legal Hold durumları; ilk kurulum kontrol adımları (`Bölüm → Cüzdan → Proje → Devir → Şablon`) | *"Kayıt bulunamadı."* |
| `/sistem/cron-log`, `/sistem/pos-onaylari` | Supabase (`cron_calisma_log`, `yapi_pos_yapilandirmalari`) | Tekil fetch + Pull-to-refresh | `calisma_tarihi DESC` / `durum='bekliyor'` üstte; kısmi başarısız yapı yeniden tetikleme & 6493 onay/ret | *"Açık kayıt yok."* |
| `/yapi/:id/finans`, `/yapi/:id/tahsilatlar`, `/yapi/:id/butce` | Supabase (`tahakkuklar`, `tahsilatlar`, `butceler`, `alt_butceler`, `cuzdanlar`) | Tekil fetch (`limit(25)`) + Pull-to-refresh | `zamani DESC`; filtre: `tip`, `fonTuru`, `kategoriKodu`, `cuzdanId`, `butceDisiMi` | *"Henüz finansal hareket yok."* + `Tahakkuk Ekle` |
| `/yapi/:id/cuzdanlar/:cuzdanId` | Supabase (`cuzdanlar`, `tahsilatlar`, `cuzdan_transferleri`) | Tekil fetch (`limit(25)`) + Pull-to-refresh | `zamani DESC` | *"Bu cüzdanda hareket yok."* |
| `/yapi/:id/kararlar/:kararId`, `/davalar/:davaId`, `/duyurular/:duyuruId` | Supabase PostgreSQL ilgili alt koleksiyon (`+` Supabase bağlı tahakkuk özeti) | Stream / Tekil fetch | İlgili kayıt detayı + ekler/PDF | *"Kayıt bulunamadı."* |
| `/hesap/ibanlar` | Supabase PostgreSQL (`kisiler.ibanlari`) | Tekil fetch + kaydet onay | `varsayilanMi DESC` (`MOD-97` doğrulamalı) | *"Kayıtlı IBAN yok."* + `IBAN Ekle` |
| `/sistem/ayarlar`, `/sistem/yoneticiler`, `/sistem/destek` | Supabase (`sistem_ayarlar`) + Supabase (`sistem_yoneticileri`, `denetim_kayitlari`) | Tekil fetch + audit log | Kill-switch toggle / MFA durumu / salt-okunur destek arama | *"Kayıt bulunamadı."* |
| `/yapi/:id/beklenen` | Supabase (`tahakkuklar`) | Tekil fetch (`limit(25)`) + Pull-to-refresh | `son_odeme >= bugun`, `son_odeme ASC` | *"Vadesi gelmemiş kayıt yok."* |
| `/yapi/:id/ozet-rapor` | Supabase RPC (`denetciOzetGetir` / `temsilciBlokOzetGetir`) | Tekil fetch + Pull-to-refresh | `fon_turu`, `alt_butce_id` (kişi/bölüm satırı içermez) | *"Özet veri bulunamadı."* |
| `/yapi/:id/avans-havuzu` | Supabase (`avans_bakiyeleri`, `avans_hareketleri`) | Tekil fetch + işlem sonrası invalidate | `bakiye_kurus DESC`, `fon_turu` | *"Kullanılabilir avans bakiyesi yok."* |
| `/yapi/:id/ic-tahakkuklar` | Supabase (`tahakkuklar` `ic_tahakkuk_mi=true`) | Tekil fetch + Pull-to-refresh | `zamani DESC`, `karsi_yapi_id` | *"İç tahakkuk kaydı yok."* |
| `/yapi/:id/bolum/:bolumId` | Supabase (`bolumler`, `gecmis_sakinler`, `kisi_roller`; `bolumSakinEkle` / `bolumSakinleriListele` RPC) + Supabase (`tahakkuklar`) | Stream + lazy-load geçmiş sakinler | Aktif sakinler üstte; tahakkuklar `son_odeme ASC` | *"Sakin atanmamış."* + `Sakin Ekle` (alt sheet/FAB) |
| `/yapi/:id/talepler` | Supabase (`talepler`) | Stream + Pull-to-refresh | `durum` filtreli, `oncelik DESC`, `olusturulmaTarihi DESC` | *"Açık talep yok."* + `Talep Ekle` |
| `/kisiler` & `/kisi/:kisiId` | Supabase (`kisiler`, `kisi_roller`, `iletisimler`) | Tekil fetch (`limit(25)`) + arama | `adi ASC` (TCKN/hassas veri yalnızca yetkili RPC) | *"Kayıtlı kişi yok."* + `Kişi Ekle` |
| `/sakin/bakiye`, `/sakin/talepler`, `/sakin/duyurular` | Supabase (`tahakkuklar`, `avans_bakiyeleri`) + Supabase PostgreSQL (`talepler`, `duyurular`) | Stream / Tekil fetch | `son_odeme ASC`, `olusturulmaTarihi DESC`, `yayinTarihi DESC` | *"Kayıt bulunmuyor."* |
| `/yapi/:id/gecikmis-*` | Supabase PostgREST (`tahakkuklar`) | Tekil fetch (`limit(25)`) + Pull-to-refresh | `son_odeme ASC` | *"Gecikmiş kayıt yok."* |
| `/yapi/:id/banka-eslestirme` | Supabase (`banka_hareketleri` + `denetci` için maskeli `denetciHareketGetir`) | Tekil fetch + işlem sonrası invalidate | `durum IN ('onerildi','beklemede')`, `islem_tarihi DESC`; `< 600px` dar ekranda yatay taşmasız satır-kart/accordion önizleme | *"Eşleşecek hareket yok."* + `Ekstre Yükle` |
| `/yapi/:id/odeme-bildirimleri` | Supabase (`odeme_bildirimleri`) | Realtime / 30 sn poll + Pull-to-refresh | `durum='beklemede'`, `olusturulma_tarihi ASC` | *"Bekleyen ödeme bildirimi yok."* |
| `/yapi/:id/cuzdanlar` | Supabase (`cuzdanlar` + `cuzdan_transferleri`) | Tekil fetch + işlem sonrası invalidate | `fon_turu`, `tip` | *"Özel cüzdan yok."* + `Cüzdan Ekle` |
| `/sakin/odeme` | Supabase (`tahakkuklar` + `odeme_niyetleri`) | `isleniyor` iken 3 sn poll (max 60 sn) | `son_odeme ASC` | *"Ödenecek borcunuz bulunmuyor."* |
| `/yapi/:id/davalar` | Supabase (`davalar`) | Stream | `onerilen_durum IS NOT NULL` üstte, `baslangic_tarihi DESC` | *"Aktif dava yok."* |
| `/avukat` | Supabase (`davalar`, `tahakkuklar`, `tahsilatlar`) | Tekil fetch + Pull-to-refresh | `yapi_id`, `durum` filtreli (atanan davalar ve kendi vekalet/masraf carisi) | *"Atanmış dava yok."* |
| `/sistem/kvkk` | Supabase (`kvkk_talepleri`) | Tekil fetch + Pull-to-refresh | `durum IN ('bekliyor','basarisiz')` üstte, `olusturulma_tarihi DESC` | *"Açık KVKK talebi yok."* |
| `/yapi/:id/bildirimler` | Supabase (`bildirim_kuyrugu`) | Tekil fetch + Pull-to-refresh | `planlanan_zaman DESC` (`eski yönetici` için dönem filtresi) | *"Bildirim kaydı yok."* |
| `/yapi/:id/raporlar/asenkron` | Supabase (`rapor_isleri` / `bildirim_kuyrugu`) | Tekil fetch + Pull-to-refresh | `olusturulma_tarihi DESC`, `15 dk` signed URL indirme | *"Hazırlanmış asenkron rapor yok."* |
| `/guncelleme-gerekli` | İstemci guard (`MIN_SUPPORTED_VERSION` / `426`) | Statik | Uygulama mağazasına yönlendirme (kapatılamaz modal) | — |
| `/yapi/:id/periyodik-sablonlar` | Supabase (`periyodik_tahakkuk_sablonlari`) | Tekil fetch + işlem sonrası invalidate | `aktif_mi DESC`, `kategori` | *"Tanımlı şablon yok."* + `Şablon Ekle` |
| `/yapi/:id/sayac-okuma` | Supabase (`sayac_dagitim_donemleri` + `sayac_okumalari`) | Tekil fetch + Pull-to-refresh | `donem_anahtari DESC`, `bolum_id` | *"Dönem okuması girilmemiş."* + `Okuma Başlat` |
| `/yapi/:id/devir-teslim` | Supabase (`devir_teslim_tutanaklari`) | Tekil fetch + işlem sonrası invalidate | `devir_tarihi DESC` | *"Devir-teslim tutanağı yok."* |
| `/yapi/:id/genel-kurul` | Supabase (`genel_kurullar`) | Stream | `toplantiTarihi DESC` | *"Planlı veya geçmiş kurul yok."* + `Kurul Ekle` |
| `/yapi/:id/anketler` | Supabase (`anketler` + `oylar`) | Stream | `aktifMi DESC`, `bitisTarihi ASC` | *"Aktif anket yok."* |
| `/yapi/:id/raporlar` | Supabase RPC (`yasalRaporOlustur`) | Manuel tetikleme (`Export`) | Dönem + `FonTuru` + `AltButce` filtresi; indirme ilerleme + geçmiş rapor önbelleği | *"Seçili dönemde veri yok."* |
| `/yapi/:id/kararlar` | Supabase (`kararlar`) | Stream | `kararTarihi DESC` | *"Karar kaydı yok."* + `Karar Ekle` |
| `/yapi/:id/duyurular` | Supabase (`duyurular`) | Stream | `yayinTarihi DESC` | *"Henüz duyuru yayınlanmadı."* |
| `/yapi/:id/belgeler` | Supabase (`belgeler`) | Stream | `sonGecerlilikTarihi ASC` | *"Belge/sözleşme yüklenmemiş."* |
| `/yapi/:id/guvenlik` | Supabase (`guvenlik_kayitlari`) | Stream + Pull-to-refresh | `islemZamani DESC`; plaka arama sonucu: `Ad Soyad + Bölüm No + Telefon` | *"Bugün giriş/kargo kaydı yok."* |
| `/yapi/:id/rezervasyon` | Supabase (`ortak_alan_rezervasyonlari`) | Stream + Pull-to-refresh | `durum='onayBekliyor'` üstte, `baslangicZamani ASC` | *"Bekleyen rezervasyon yok."* |
| `/yapi/:id/denetim-kayitlari` | Supabase (`denetim_kayitlari` + `denetci` için maskeli `denetciHareketGetir`) | Tekil fetch (`limit(25)`) | `olusturulma_tarihi DESC` | *"Denetim kaydı bulunamadı."* |
| `/sistem/mutabakat-uyarilari` & `/sistem/dlq` | Supabase (`mutabakat_uyarilari`, `bildirim_kuyrugu`) | Tekil fetch + Pull-to-refresh | `durum='acik'/'dlq'`, `olusturulma_tarihi ASC`; JSON payload modalı + toplu yeniden dene + `REPLAY_LIMIT_ASILDI` manuel mutabakat onayı | *"Açık uyarı / DLQ yok."* |
| `/sistem/organizasyonlar` & `/:orgId/sms-kontor` | Supabase (`organizasyonlar`) + özet view | Tekil fetch + Pull-to-refresh | `maxYapiSayisi`/`maxBolumSayisi`/`smsKontorBakiyesi` kullanım çubukları + yönetici atama/devir + kontör yükleme uyarısı | *"Bağlı organizasyon yok."* |
| `/yapi/:id/ayarlar` | Supabase (`yapilar`) | Tekil fetch + kaydet onay | `YapiAyarlari`, `bankaHesaplari` ekle/sil, `faizOrani` değişiminde `kararId` opsiyonel/teşvik | *"Ayarlar yüklenemedi."* |
| `/yapi/:id/ayarlar/sanal-pos` | Supabase (`yapi_pos_yapilandirmalari`) | Tekil fetch + kaydet onay | `mod`, `komisyonYapidanKesilsinMi`, `maxTaksitSayisi`, onay durumu rozeti | *"Sanal POS başvurusu yok."* |
| `/yapi/:id/isletme-projeleri`, `/yeni`, `/:projeId` | Supabase (`isletme_projeleri`, `alt_butceler`) | Tekil fetch + işlem sonrası invalidate | `donemBaslangici DESC`, `durum` (`Taslak`/`Kesinleşti`/`Ek`/`Geçici`) | *"İşletme projesi tanımlanmamış."* + `Proje Ekle` |
| `/yapi/:id/tahakkuklar/:tahakkukId`, `/tahsilatlar/:tahsilatId` | Supabase (`tahakkuklar`, `tahsilatlar`, `faiz_indirimleri`; `avukat` dava bağlı kayıtlarda `avukatDavaOzetGetir` RPC fallback) | Tekil fetch + işlem sonrası invalidate | Faiz/temerrüt/tahsilat kırılımı, `dekontPath` 15 dk signed URL | *"Kayıt bulunamadı."* |
| `/yapi/:id/talepler/:talepId` | Supabase (`talepler`) | Stream | Mesaj/durum zaman çizelgesi, foto/fatura önizleme, `tahakkukId` bağlantısı | *"Talep bulunamadı."* |
| `/giris`, `/kayit`, `/sifre-sifirla`, `/davet-sahiplen` | Firebase Auth + Supabase Edge Functions (`davetDogrulaVeSahiplen`) | Form submit | Telefon OTP geri sayımı, KVKK sürüm onay kutuları, deep-link `redirectAfterLogin` | inline hata mesajı |
| `/hesap/kvkk-silme`, `/hesap/kvkk-disa-aktar` | Supabase (`kvkk_talepleri`) + Supabase Edge Functions | Tekil fetch + re-auth | Legal Hold kartı, `24 sa` rate-limit göstergesi, `15 dk` indirme bağlantısı | *"Aktif talep yok."* |
| `/org/:orgId/panel`, `/yoneticiler`, `/kvkk`, `/raporlar`, `/ayarlar` | Supabase (`organizasyonlar`) + Supabase (`organizasyon_yetkileri`, `kvkk_talepleri`, `mutabakat_uyarilari`, `bildirim_kuyrugu`, `yapi_pos_yapilandirmalari`) | Tekil fetch + Pull-to-refresh | Yapı kota çubukları, bağlı yapıların POS/DLQ/mutabakat özet kartı (SO), yönetici devir/atama, konsolide özet, firma fatura profili | *"Kayıt bulunamadı."* |
| `/sistem/abonelikler` | Supabase (`organizasyonlar`) + `abonelikUzat` RPC | Tekil fetch + onay | `abonelikBitisTarihi ASC` (grace period üstte), süre uzatma & referans no | *"Bekleyen abonelik yenilemesi yok."* |
| `/onboarding-import` | Supabase RPC (`onboardingIceAktar`) | 4 adımlı sihirbaz | Şablon indir → sütun eşleştir → dry-run hata önizleme → onayla | *"Hatalı satır bulunamadı."* |
| `/tedarikci`, `/tedarikci/isler/:talepId`, `/tedarikci/odemeler`, `/tedarikci/belgeler` | Supabase PostgreSQL (`talepler`, `belgeler` `tedarikciKisiId`) + Supabase (`tahakkuklar`/`tahsilatlar`) | Stream / Tekil fetch | Atanan iş (`durum` filtreli), `İş Kabul / Mazeret Notu`, `Tamamlandı` (fotoğraf + açıklama + opsiyonel `faturaPath` → `cozuldu`), kendi tahakkuk/ödeme/sözleşme listesi | *"Atanmış işiniz yok."* |
| `/baslangic` | Supabase (`kisi_davetler` özeti RPC) | Tekil fetch + Pull-to-refresh | Bekleyen/süresi dolmuş davet kartı (`Yeniden Davet İste` / `Çıkış Yap`), `Davet Kodu ile Katıl`, 2 adımlı `Yeni Yapı Oluştur` | *"Bekleyen davetiniz yok."* |
| `/sakin/odeme/sonuc` | Supabase (`odeme_niyetleri` `niyetId`) | `isleniyor` iken 3 sn poll (max 60 sn) | 3DS dönüş durumu, referans no, `Ödemelere Dön` (refresh'te yeniden sorgular) | *"Ödeme sonucu bekleniyor..."* |
| `/hesap/guvenlik` | Firebase Auth (MFA / TOTP) | Tekil fetch + re-auth | TOTP kurulum, tek seferlik kurtarma kodları (hash), aktif oturumlar | *"MFA henüz etkin değil."* |
| `/hata/403`, `/hata/404`, `/bakim` | İstemci guard / Remote Config `bakimModu` | Statik + yeniden dene | Durum açıklaması, `Ana Sayfaya Dön` / `Yeniden Dene` (`sistemYon.` `/bakim` bypass edebilir) | — |
| `/yapi/:id/bildirim-sablonlari` | Supabase (`bildirim_kuyrugu` + `organizasyonlar`) | Tekil fetch + kaydet onay | SMS/e-posta şablonları, alıcı sayısı ve gönderim öncesi kontör maliyeti önizlemesi | *"Tanımlı bildirim şablonu yok."* |
| `/yasal/*`, `/destek` | Statik / Remote Config sürüm yönetimi | Tekil fetch | KVKK aydınlatma, açık rıza, kullanım koşulları, mesafeli satış, SSS ve destek iletişim | *"İçerik yüklenemedi."* |
| `/hesap/profil` & `/bildirimler` | Firebase Auth + Supabase (`kullanicilar`, `bildirim_kuyrugu`) | Stream + Pull-to-refresh | MFA, şifre, bildirim tercihleri, `Tüm Cihazlardan Çıkış`, KVKK silme girişi; bildirimlerde `okundu` rozeti | *"Bildiriminiz yok."* |
| `/sakin/anketler`, `/sakin/kararlar`, `/sakin/belgeler`, `/sakin/rezervasyon` | Supabase (yapı bazlı tablolar) | Stream | Aktif anketler, karar PDF'leri, ortak belgeler, kendi rezervasyon talepleri | *"Kayıt bulunmuyor."* |

- **Tek DB Güncelleme Notu:** Finansal mutasyonlar tek PostgreSQL ACID transaction içinde işlendiğinden ayrı DB↔DB outbox bekleme rozeti yoktur; işlem tamamlandığında ilgili provider'lar `invalidate` edilip canlı değer gösterilir.

## KRİTİK İŞ-İŞLEM AKIŞLARI (MUTLU YOL + KURTARMA)

1. **Çoklu Borç Sepeti ile Sanal POS Ödeme (`/sakin/odeme`):**
   - Sakin **birden fazla borcu** (farklı `FonTuru` dahil) sepete ekler → Tutar/komisyon ve taksit özeti + **Ön Bilgilendirme / Mesafeli Satış onay kutusu** → `Ödemeyi Başlat` (buton kilitlenir, `idempotencyKey` üretilir) → sağlayıcı barındırmalı **3DS redirect** → Dönüşte `OdemeNiyeti.durum` sorgulanır.
   - `isleniyor` durumunda 3 sn poll (max 60 sn); süre aşılırsa *"Ödemeniz banka tarafından işleniyor. Sonuçlandığında bildirim alacaksınız; lütfen tekrar ödeme yapmayın."* gösterilir ve `Tekrar Öde` butonu kilitlenir.
2. **Dönem Kapanışı (`donemKapatVeArsivle` — Uyarı Yoksa Tek Ekran, Uyarı Varsa 3 Adımlı Sihirbaz):**
   - Adım 1 (Ön Kontrol): Açık `odeme_bildirimleri`, `bildirim_kuyrugu` `basarisiz` kayıtlar ve yeni `IsletmeProjesi` durumu gösterilir. Açık uyarı varsa **engellenmez**; yöneticinin *"Uyarıları inceledim ve sorumluluğu kabul ederek dönemi kapatıyorum."* onay kutusunu işaretlemesi zorunludur (onay `denetim_kayitlari`na yazılır).
   - Adım 2 (Özet): Devreden açık alacak/borç, `devirTahsilat` başlangıcı ve arşivlenecek dönem bilgileri özetlenir.
   - Adım 3 (Onay): *"Bu işlem mevcut dönemi kalıcı olarak kapatır ve arşivler. Geri alınamaz."* uyarısı + yapı adını yazarak kesinleştirme.
3. **Banka Ekstresi İçe Aktarma:**
   - Dosya seç (`CSV/XLSX`, max `10 MB` / `5.000` satır) → Kolon eşleştir → Mükerrer & hata önizleme (`partialSuccess` satır raporu) → Onayla.
   - Eşleştirme adımında çıkılırsa şablon taslak olarak saklanır; dosya yeniden seçildiğinde aynı şablon önerilir.
4. **Toplu Borçlandırma & Geri Alma:**
   - Önizleme (Largest Remainder kuruş kontrolü) → Gönderim (`idempotencyKey` kilitli) → Chunk bazlı ilerleme (`X / N bölüm işlendi`).
   - Geri alma: *"Bu toplu işlemdeki N tahakkuk silinmez; ters kayıt ile kapatılır. Gerçek tahsilat bulunan satırlar atlanır."* onayı sonrası çalışır.
5. **Ağ Kesintisi / Çift Gönderim Koruması:**
   - Gönderim butonu yanıt gelene kadar `disabled` + spinner gösterir; ağ kesilirse form değerleri ve `idempotencyKey` korunarak *"Bağlantı kesildi. Tekrar dene butonuna basarsanız çift kayıt oluşmaz."* bandı çıkar.

## ROL BAZLI GÖRÜNÜRLÜK, DİL VE FORM ONAY STANDARTLARI

- **Rolsüz Yeni Kullanıcı (`/baslangic`):** Yalnızca `Davet Kodu ile Katıl`, `Yeni Yapı Oluştur` ve `Profil / Hesap` aksiyonları görünür.
- **Eski Yönetici (`yoneticiAktifMi == false && gorevBitis != null`):** Üstte sabit gri bilgi bandı: *"Bu yapıdaki yöneticilik göreviniz [baslangic]–[bitis] döneminde sona ermiştir. Yalnızca kendi dönem kayıtlarınızı salt-okunur görüntüleyebilirsiniz."* Tüm yazma aksiyonları gizlenir.
- **Dönem Kapanışı Gecikmiş Aktif Yönetici:** Sabit uyarı bandı: *"Aktif bütçe dönemi sona erdi. Geçmişe dönük düzeltmeler hariç yeni işlem yapabilmek için dönemi kapatın."* + `Dönem Kapat` aksiyonu.
- **`/yapi/:id/finans` Yerleşim Sırası:** Üst KPI (`tahakkukEden`, `gerceklesen`, `gecikmisAlacak`/`gecikmisBorc`) → hızlı eylem çubuğu (`Tahakkuk`, `Tahsilat`, `Toplu Borç`, `Virman`) → filtre barı → liste. `/yapi/:id/beklenen`, `/yapi/:id/gecikmis-*` kart ve filtre sözleşmesini birebir paylaşır.
- **`/giris`, `/kayit`, `/davet-sahiplen` ve `/baslangic`:** Girişte telefon OTP geri sayımı, şifre sıfırlama linki, KVKK `aydinlatmaVersiyonu` + `acikRizaVersiyonu` onay kutuları; `/baslangic` ekranında bekleyen/süresi dolmuş davet kartı ve 2 adımlı `Yeni Yapı Oluştur` formu bulunur.
- **Yönetici Ek Dialog Sözleşmeleri:**
  - `YapiOlusturDialog` / `/yapilar/yeni`: Mevcut `yonetici`/`orgYon.` için 2 adımlı yeni yapı kurulumu (`ad`, `tip`, `tur`, `arsaAlani`, opsiyonel `ustYapiId`).
  - `BlokFormDialog` & `BolumFormDialog`: Blok/bölüm ekleme-düzenleme; hisseli mülkiyette `varsayilanBorcSorumluMalikId` seçicisi ve hisse toplamı `1.0` doğrulama uyarısı.
  - `PeriyodikSablonDialog`: Şablon ekleme/güncelleme + dönem içi sonradan eklenen bölüm için `periyodikEkUret` tekil tetikleme butonu.
  - `OdemeBildirimiIncelemeDialog`: `dekontPath` için `15 dk` signed URL ile anlık önizleme/yenileme, `Onayla` ve `retNedeni` zorunlu `Reddet` aksiyonları.
  - `DavetOlusturDialog`: `Kisi` üzerinden SMS/e-posta davet oluşturma, kalan rate-limit göstergesi, yeniden gönderme ve iptal aksiyonu.
- **Abonelik Süresi Doldu / Grace Period Bandı (`orgYon.`/`yonetici`):** `abonelikBitisTarihi` dolduğunda `15 gün` boyunca *"Aboneliğiniz sona erdi. Kalan süre sonunda yönetim ekranları salt-okunur moda alınacaktır."* uyarısı; süre sonunda yalnızca yazma butonları kilitlenir, sakin tahsilatları kesintisiz sürer.
- **PostgREST DTO Eşleme Kuralı (`TahakkukDto`):** `tahakkuklar` tablosu `faiz_*` düz sütunları döndürür; Dart istemcisi doğrudan `Tahakkuk.fromJson` yerine `TahakkukDto` → `Tahakkuk` mapper katmanıyla iç içe `Faiz?` nesnesine dönüştürür (hiçbir `faiz_*` alanı `0` dışıysa `Faiz` nesnesi üretilir).
- **`/yapi/:id/genel-kurul`, `/yapi/:id/anketler`, `/yapi/:id/devir-teslim`:** Kurul ekranında hazirun işaretleme + nisap (yeter sayı) göstergesi (`denetci`/`temsilci` için **`genelKurulOzetGetir` anonimleştirilmiş görünümü**: `vekaletler`, `katilanBolumIdleri` ve `hazirunPdfPath` gizlidir); anketlerde oy sayısı vs arsa payı ağırlığı grafiği + erken kapatma (oy veren bölüm listesi yöneticide açık, sakinlerde anonim; **hisseli mülkiyette** ikinci ortak malik oy vermeye/değiştirmeye çalıştığında ilk oyun `oyVerenKisiId` ve `oyTarihi` özetiyle bilgi kartı gösterilir ve yalnızca çoğunluk hisse sahibi / temsilci değişikliğe izin alır); devir-teslimde çift taraflı onay kartı, `cuzdanBakiyeleriOzetKurus` tablosu ve itiraz şerhi.
- **Kayıtlı Diğer Roller (`denetci`/`temsilci`/`avukat`):** `YapiYetkiKaydi.rolGorevDonemleri` yalnızca denetim izi için tutulur; görev süresi sona eren `eski denetci`, `eski temsilci` ve `eski avukat` için ilgili yapı ekranları `403` döner (yalnızca `eski yönetici` dönem içi salt-okunur erişime sahiptir).
- **`/sakin/bakiye` & `/sakin/odeme`:** `AvansBakiye` kartı, gecikme/temerrüt faiz ayrımı, aktif/ayrılan sakin için kendi hakkındaki açık dava varsa salt-okunur *"Yasal Takip / Dava Özeti"* kartı, hisseli mülkiyette `varsayilanBorcSorumluMalikId` bilgisi ve diğer ortak malik özetinin salt-okunur gösterimi, kiraya verilen bölümde **`malikKiraciGecikmisOzetGetir` destekli *"Kiracı Gecikmiş Borç Özeti (KMK Müteselsil)"* kartı** (kişisel veri gizli; gecikmiş borç yoksa gizlenir veya *"Gecikmiş borç yok."* gösterir), ayrılan sakin için `Eski Dönem Salt-Okunur` bandı (**ödeme yapabilir + kendi ekstre/makbuz PDF indirebilir; borç dayanağı `kararlar` metni için *"Dayanak Kararı İste"* aksiyonuyla yöneticiye talep/bildirim iletilir; yönetici `dayanakKararPaylas` ile paylaştığında `15 dk` `signedUrl` `/bildirimler` detay ekranında açılır**), `/sakin/odeme` içinde çift sekme (`Online Sepet Ödeme` / `Dekontlu Ödeme Bildirimi`), komisyonun kime yansıyacağı bilgisi ve geçmiş bildirim durum rozetleri.
- **Tedarikçi IBAN Uyarısı:** Gider tahakkuku/ödeme formunda seçili `tedarikci`nin `Kisi.ibanlari` listesi boşsa yöneticiye *"Tedarikçinin kayıtlı IBAN bilgisi bulunmuyor."* bilgi uyarısı gösterilir.
- **`/hesap/kvkk-silme`:** `/hesap/profil` üzerinden açılır; `aktifDavaVarMi` durumunda **Legal Hold bilgilendirme kartı** gösterilir, silme onayından sonra otomatik oturum kapatılır.
- **`denetci` vs `temsilci` Görünümü (KMK Ayrımı):**
  - **`denetci` (KMK m. 41 Bağımsız Denetçi):** Bireysel sakin borç/kimlik satırları (`/yapi/:id/gecikmis-*`, `/yapi/:id/bolum/:bolumId`, `/kisi/:kisiId`, `/yapi/:id/odeme-bildirimleri`) kapalıdır (403); ancak **`denetciOzetGetir`** toplamlarına ek olarak **`denetciHareketGetir`** ile kişisel verisi maskelenmiş gider, banka hareketi/virman, ters kayıt, faiz affı ve `denetim_kayitlari` özetini salt-okunur denetleyebilir.
  - **`temsilci` (KMK Blok Temsilcisi):** Yalnızca atandığı blok (`blokIdleri`) için **`temsilciBlokOzetGetir`** finansal özetini, blok ortak alan `talepler`ini salt-okunur, Temsilciler Kurulu oylama/gündemini ve blok duyurularını görür; bireysel sakin verileri kapalıdır (403).
- **Sakin Ödeme Fon Gruplaması:** `/sakin/odeme` ekranında kullanıcı `FonTuru` seçmez; sepet arka planda fon kırılımını otomatik hesaplar.
- **`personel` Ortak Alan Rezervasyonu & Plaka Sorgu:** `danisma`/`guvenlik` birleşik profili (`danisma` ve `guvenlik` etiket olarak korunur) `ortak_alan_rezervasyonlari` onay/ret (`tadilatta` bölümlerde yeni rezervasyon kapalıdır) ve `plakaSorgula` (**varsayılan maskeli telefon** + audit kayıtlı *"Numarayı Göster"* / *"Sakinle İletişim Bildirimi Gönder"*) işlemlerini yürütür.
- **`denetci` Cooling-Off Bandı:** Eski `yonetici` kökenli `denetci`de üstte *"Eski yöneticilik döneminiz hariç denetim modundasınız."* bilgi bandı gösterilir.
- **`talepler` (`kategori = 'blok_notu'`) Durum Rozetleri & Fatura Red Döngüsü:** `temsilci` blok notlarında `Açık` / `Yanıtlandı` / `Kapatıldı` rozetleri gösterilir; `tedarikci` faturası hatalıysa yönetici `cozuldu → islemde` dönüşüyle düzeltme talep eder.
- **Düşük Bağlantı & Ekran Okuyucu:** `3 sn` üzeri beklemelerde *"Bağlantı yavaş, veriler yükleniyor..."*; offline iken üstte ince çevrimdışı mod bandı; tüm ikon rozetleri (`_StatBadge`) `Semantics` etiketi taşır ve anlam yalnızca renkle verilmez.
- **Geri Al (Undo) & Taslak Koruması:** Operasyon ekranlarında (`Duyuru`, `Talep`, `Belge`) taslak silme/arşivleme, filtre sıfırlama ve bildirim okundu işaretleme işlemlerinde `5 sn` snackbar `Geri Al` aksiyonu sunulur; finansal mutasyonlarda `Undo` yerine ters kayıt/kontrollü düzeltme kullanılır.
- **Terminoloji, Format & Standart Rozetler:** UI'da `"daire"` yerine **`"bölüm"`** (yalnızca `BolumTipi.daire` etiketi `"Daire"`); para formatı **`1.250,50 ₺`** (`tr_TR`); tarih formatı **`GG.AA.YYYY`** (`Europe/Istanbul`). Standart rozetler: `Proje Eksik`, `Süresi Doldu`, `Dönem Kapalı`, `Ters Kayıt`, `Açılış Devri`, `Düzeltildi`, `Senkron Hatası`, `İletişim Kişisi Yok`, `Boş Bölüm`.
- **Kritik Onay Diyalogları:**
  - `Ters Kayıt`: *"Bu tahakkuk silinmez. Kaynak ve hedefi ters çevrilmiş dengeleme kaydı oluşturulacak ve mahsupla kapatılacaktır."* (`Vazgeç` / `Ters Kayıt Oluştur`)
  - `Faiz Affı`: *"Bu işlem anaparaya dokunmadan faiz bakiyesini düşürür; karar defteri (`kararId`, opsiyonel — girilmezse 'Onaysız' işaretlenir) ile kayıt altına alınır."*
  - `Tahsilat Düzeltme` (Replay > 0): *"Bu düzeltme kendisinden sonraki N tahsilat/faiz kaydını kronolojik olarak yeniden hesaplayacaktır."*
  - `KVKK Hesap Silme`: *"Resmi muhasebe ve dava kayıtları yasal zorunluluk gereği saklanır; iletişim bilgileriniz ve hesabınız kalıcı olarak kapatılır."* + yeniden kimlik doğrulama (re-auth).
- **Inline Hata Örnekleri:** `"Geçerli bir 11 haneli TCKN girin."`, `"IBAN TR ile başlamalı ve 26 karakter olmalıdır."`, `"Tutar 0'dan büyük olmalıdır."`, `"Son ödeme tarihi tahakkuk tarihinden önce olamaz."`, `"Son endeks önceki endeksten küçükse 'Sayaç Değişti' seçeneğini işaretleyin."`

## Tam Referans — Ek Form Alan Kuralları (Tüm Formlar)

## EK FORM ALAN KURALLARI (TÜM FORMLAR)

| Form | Zorunlu Alanlar | Sınırlar & Kurallar |
|---|---|---|
| **Yapı Oluştur / Güncelle** | `ad`, `tip`, `tur`, `arsaAlani` | `ad` min 2 / max 120 karakter; `arsaAlani > 0`; `tur==blok` ise `ustYapiId` zorunlu; `vergiNumarasi` opsiyonel (doluysa `10` hane); `faizOrani` değişiminde `kararId` opsiyonel/teşvik. |
| **Bölüm Oluştur / Güncelle** | `bolumNumarasi`, `arsaPayi`, `tip`, `dolulukDurumu`, `aidatBedeliKurus` | `bolumNumarasi > 0` (yapı içinde tekil); `arsaPayi > 0`; `aktifMalikler.hisseOrani` toplamı `(toplam - 1.0).abs() <= 0.001`. |
| **Kişi & İletişim** | `tipi`, `adi` *(tüzel: `resmiAdi`, `vergiNumarasi`, `vergiDairesi`)* | Vergi no `10` hane; TCKN opsiyonel `11` hane + algoritma (`kisi_hassas_veriler`); tel `+90` E.164; e-posta RFC. |
| **Talep / Arıza** | `baslik`, `aciklama`, `oncelik` | `baslik` min 3 / max 120; `aciklama` min 5 / max 1.000; max `5` foto (`5 MB`/foto). |
| **Duyuru** | `baslik`, `icerik`, `yayinTarihi` | `baslik` min 3 / max 150; `icerik` min 5 / max 5.000; `gecerlilikBitisi >= yayinTarihi`. |
| **Karar** | `tur`, `kararNo`, `baslik`, `ozet`, `kararTarihi` | `kararNo` yapı içinde tekil; `resmiPdfPath` PDF max `10 MB`. |
| **Belge / Sözleşme** | `tur`, `baslik`, `dosyaPath` | `sonGecerlilikTarihi >= baslangicTarihi`; `uyariOncesiGun` `1–180`; dosya max `10 MB`. |
| **Ortak Alan Rezervasyonu** | `alanAdi`, `bolumId`, `baslangicZamani`, `bitisZamani` | `bitisZamani > baslangicZamani`; max `24` saat tek rezervasyon; çakışma transaction kilidiyle kontrol edilir. |
| **Genel Kurul** | `tur`, `toplantiTarihi`, `gundemMaddeleri` | En az `1` gündem maddesi; hazirun katılan bölüm listesi yalnızca `aktifMi == true` bölümleri kabul eder. |
| **Anket** | `baslik`, `secenekler`, `bitisTarihi` | Min `2` / max `10` seçenek; `arsaPayiAgirlikliMi == true` ise `hedefRoller.length == 1 && hedefRoller[0] IN (malik, temsilci)`. |
| **Ödeme Bildirimi** | `tutarKurus`, `islemTarihi`, `dekontPath` *(ret işleminde `retNedeni`; cüzdan ve borç seçimi sunucuda otomatik)* | `tutarKurus > 0`; `islemTarihi` en fazla `45` gün geçmiş ve ileri tarihli olamaz; dekont max `10 MB`; `retNedeni` min `5` / max `300` karakter. |
| **Tahakkuk / Tahsilat / Ters Kayıt** | `kaynak`, `hedef`, `tutarKurus`, `kategoriKodu`, `aciklama`, `zamani` | `tutarKurus > 0`; `aciklama` min `3` / max `500` karakter; `faizOrani` `0–20%`. |
| **Tahsilat Düzeltme / Faiz İndirimi / Avans İade / Kıstelyevm** | `aciklama` *(faiz affında `kararId` opsiyonel/teşvik, kıstelyevmde `devirTarihi`)* | `aciklama` min `5` / max `500`; yalnızca `aciklama`/`dekontPath` değişiminde replay çalışmaz; `iadeTutari <= AvansBakiye.bakiyeKurus`; `devirTarihi` ilgili dönem içinde olmalıdır. |
| **Rezervasyon Ret / Tedarikçi İş Tamamlama** | `aciklama` *(malzeme/dış masraf varsa fotoğraf + opsiyonel `faturaPath`; rutin işte foto opsiyonel)* | Ret gerekçesi min `5` / max `300` karakter; tedarikçi mazeret/ret notu min `5` karakter. |
| **Dava Açma** | `bagliTahakkukIdleri` (min 1), `baslangicTarihi`, `yasalTemerrutFaizOrani` | Oran `0–20%` (`CHECK <= 20.0`); `dosyaNo`/`mahkemeAdi` opsiyonel, max 120 karakter. |
| **Hızlı Kurulum (`hizliKurulumTamamla`)** | `yapiAdi`, `daireSayisi`, `aidatKurus` *(opsiyonel: `iban`)* | `yapiAdi` min 2 / max 120; `daireSayisi` `1–500`; `aidatKurus > 0`; `iban` doluysa `MOD-97`. |
| **Gider Kaydet ve Öde (`giderKaydetVeOde`)** | `karsiTarafId`, `kategoriKodu`, `tutarKurus`, `cuzdanId`, `yontem`, `zamani`, `aciklama` | `tutarKurus > 0`; `yontem != mahsup`; `cuzdanId` `fon_turu` uyumlu; `dekontPath` max `10 MB`. |
| **Devir-Teslim İtiraz** | `aciklama` (min 10 / max 1000 karakter) | Yalnızca `durum == 'onayBekliyor'` iken itiraz edilebilir; gerekçe tutanağa şerh olarak işlenir. |
| **Banka Kolon Eşleştirme** | `islemTarihi`, `tutar`, `aciklama` kolon eşlemeleri | Dosya max `10 MB` / `5.000` satır; `UTF-8`/`Windows-1254`; Formula Injection (`=`, `+`, `-`, `@`) nötralize edilir. |
| **Sayaç Okuma** | `bolumId`, `donemAnahtari`, `oncekiEndeks`, `sonEndeks`, `carpan` | `carpan > 0`; `sonEndeks < oncekiEndeks` ise `sayacDegistiMi` onayı ve net `tuketim >= 0` zorunludur. |
| **Periyodik Şablon** | `tip`, `fonTuru`, `kategori`, `periyot`, `baslangicDonemi`, `tetiklemeGunu`, `sonOdemeMusadesi` | `tetiklemeGunu` `1–31`; `bitisDonemi` opsiyonel (`>= baslangicDonemi`); `tip==gider` ise `sabitToplamTutarKurus > 0` zorunlu; `tip==gelir` ve toplam tutar doluysa `dagitimModeli` zorunlu. |
| **Vekalet Kaydı** | `bolumId`, `malikKisiId`, `vekilKisiId` | `malikKisiId != vekilKisiId`; `belgePath` (PDF/JPG/PNG, max `10 MB`) opsiyonel. |
