# 12 — Rol Bazlı Panel Mimarisi & Uygulama Planı

> **Amaç:** Mevcut yönetici odaklı arayüzü koruyarak, her kullanıcı rolünün **yalnızca kendi işine, verisine ve yetkisine ait** sade, güvenli ve izole bir panele inmesini sağlamak.
>
> **Temel İlke:** `Fail-Closed` (Varsayılan en kısıtlı yetki). Yönetici yetkisi yalnızca açıkça doğrulanmışsa (`yoneticiAktifMi == true`) açılır; asla "bilinmiyorsa yönetici say" varsayımı kullanılmaz.

---

## 1. Mevcut Durum & Kök Neden Analizi

Kaynak kod incelemesinde rol karışıklığına yol açan **5 somut kök neden** doğrulandı:

| # | Dosya | Sorun | Etki |
|---|---|---|---|
| 1 | [app_router.dart](file:///d:/projeler/bizim_blok/lib/core/routing/app_router.dart#L81-L83) | `final isYonetici = yapiBaglam == null ? true : ...` | `yapiId` yokken (`/yapilar`, `/kisiler`) veya bağlam yüklenirken **herkes yönetici menüsünü** görüyor. |
| 2 | [giris_page.dart](file:///d:/projeler/bizim_blok/lib/features/auth/screens/giris_page.dart#L78-L90) & [app_router.dart](file:///d:/projeler/bizim_blok/lib/core/routing/app_router.dart#L341-L348) | Giriş sonrası herkes koşulsuz `/yapilar` ekranına yönlendiriliyor. | Avukat, tedarikçi, personel ve sakin kendi panelleri yerine yapı listesine düşüyor. |
| 3 | [yapilar_page.dart](file:///d:/projeler/bizim_blok/lib/features/yapi/screens/yapilar_page.dart#L145-L170) | `"Boş Yapı Ekle"` ve `"Yeni Yapı (Hızlı Kurulum)"` butonlarında rol kontrolü yok. | Sakin/avukat/tedarikçi/personel bile yeni yapı oluşturma butonlarını görüyor. |
| 4 | [yapi_detay_page.dart](file:///d:/projeler/bizim_blok/lib/features/yapi/screens/yapi_detay_page.dart) & [operasyon_page.dart](file:///d:/projeler/bizim_blok/lib/features/operasyon/screens/operasyon_page.dart) | Tek bir büyük ekran tüm roller için ortak kullanılıyor. | Yöneticiye özel aksiyonlar ve sekmeler diğer rollere de karışıyor. |
| 5 | [app_router.dart](file:///d:/projeler/bizim_blok/lib/core/routing/app_router.dart#L325-L360) | `GoRouter.redirect` içinde rol bazlı route guard yok. | Yetkisiz roller URL ile `/yapi/:id/finans`, `/yapi/:id/ayarlar`, `/kisiler` gibi rotaları açabiliyor. |

---

## 2. Hedef Mimari: Role-First Routing & Çoklu Rol Bağlamı

### 2.1 Giriş Sonrası Ana Rota Karar Ağacı (`homeRouteFor(baglam)`)

```mermaid
flowchart TD
    LOGIN["Giriş Başarılı → kullaniciBaglamOzeti"] --> CHK_SYS{"sistem_yoneticisi?"}
    CHK_SYS -- Evet --> SYS["/sistem (Platform Paneli)"]
    CHK_SYS -- Hayır --> CHK_YON{"En az 1 aktif yonetici?"}
    CHK_YON -- Evet --> YON["/yapilar (Mevcut Yönetici Arayüzü)"]
    CHK_YON -- Hayır --> CHK_DEN{"denetci?"}
    CHK_DEN -- Evet --> DEN["/panel/denetci"]
    CHK_DEN -- Hayır --> CHK_TEM{"temsilci?"}
    CHK_TEM -- Evet --> TEM["/panel/temsilci"]
    CHK_TEM -- Hayır --> CHK_AV{"avukat?"}
    CHK_AV -- Evet --> AV["/panel/avukat"]
    CHK_AV -- Hayır --> CHK_TED{"tedarikci?"}
    CHK_TED -- Evet --> TED["/panel/tedarikci"]
    CHK_TED -- Hayır --> CHK_PER{"personel?"}
    CHK_PER -- Evet --> PER["/panel/personel"]
    CHK_PER -- Hayır --> CHK_SAK{"malik / kiraci / sakin?"}
    CHK_SAK -- Evet --> SAK["/panel/sakin"]
    CHK_SAK -- Hayır --> CHK_ARS{"gecmis_roller icinde yonetici?"}
    CHK_ARS -- Evet --> ARS["/panel/arsiv (Salt Okunur)"]
    CHK_ARS -- Hayır --> BEK["/baslangic (Sadece yeni yönetici / davet bekleyen)"]
```

### 2.2 Çoklu Rol Geçişi (`Panel Switcher`)
Birden fazla rolü olan kullanıcılar (ör. `ahmet.yilmaz` = `yonetici` + `malik`, `hakan.arslan` = `temsilci` + `malik`, `tarik.guven` = `sistem_yoneticisi` + `yonetici`) için Top Bar'daki bağlam değiştiriciye **`Panelim`** sekmesi eklenir:
- Örnek: `Yönetici Paneli` ↔ `Sakin Panelim (A Blok Daire 1)`.
- Tek rollü kullanıcılarda (ör. `avukat`, `tedarikci`, `kiraci`, `personel`) bu menü **hiç gösterilmez**; arayüz maksimum sade kalır.

### 2.3 Top Bar (`GlobalTopBarActions`) Sadeleştirme
| Bileşen | Yönetici / Sistem | Denetçi / Temsilci | Sakin / Malik / Kiracı | Personel | Avukat | Tedarikçi |
|---|---|---|---|---|---|---|
| **Bağlam Değiştirici** | Yapı / Site listesi | Kendi yapı/bloğu | Kendi daireleri | Atandığı yapı | **Gizli** | **Gizli** |
| **Hızlı Arama (`Ctrl+K`)** | Tüm yetkili kapsam | Kendi kapsamı | Kendi duyuru/talep | Plaka (sadece güvenlik) | Dava dosya no | İş emri no |
| **Bildirim Merkezi** | Açık | Açık | Açık | Açık | Açık | Açık |
| **Tema & Profil** | Açık | Açık | Açık | Açık | Açık | Açık |
| **Çıkış Yap (`Icons.logout`)** | Açık | Açık | Açık | Açık | Açık | Açık |

---

## 3. Her Rol İçin Ayrı Panel Tasarımı (8 Panel)

### Panel 1 — Yönetici Paneli *(Mevcut Arayüz — Odak Noktamız)*
- **Rotalar:** `/yapilar`, `/yapi/:id`, `/yapi/:id/finans`, `/yapi/:id/odeme-bildirimleri`, `/yapi/:id/operasyon`, `/kisiler`, `/yapi/:id/raporlar`, `/yapi/:id/periyodik-sablonlar`, `/yapi/:id/avans-havuzu`, `/yapi/:id/banka-eslestirme`, `/yapi/:id/davalar`, `/yapi/:id/davetler`, `/yapi/:id/ayarlar`, `/yapi/:id/devir-teslim`.
- **Değişiklik:** Mevcut tüm ekranlar ve gelişmiş modüller **aynen korunur**. Sadece `yapi_yetkileri.yonetici_aktif_mi == true` olanlara açık olacak şekilde guard ile korunur.
- **Kırmızı Çizgi:** `Harici Yönetim` blokların (`C Blok`) verileri site yöneticisine kesinlikle kapalı kalır.

---

### Panel 2 — Sakin / Malik / Kiracı Paneli (`/panel/sakin`)
> **Hedef Kullanıcılar:** `malik`, `kiraci`, `sakin` (hane halkı).
> **Göremez:** Yapı ekleme, diğer daireler, kişiler listesi, kasa/banka/bütçe, banka eşleştirme, periyodik şablon, dava yönetimi, ayarlar, davetler.

| Sol Menü / Sekme | `malik` | `kiraci` | `sakin` (hane halkı) | İçerik & Aksiyonlar |
|---|---|---|---|---|
| **Özetim** | ✅ | ✅ | ✅ | Kendi daire kart(lar)ı, güncel borç rozeti (`sakin`'de gizli), son 3 duyuru, açık talepler |
| **Yapılarım / Dairelerim** | ✅ | ✅ | ✅ | Sadece kendi sakin/malik olduğu yapı ve dairelerin kartları (yeni yapı ekle **yok**) |
| **Borç & Tahakkuk** | ✅ | ✅ | ❌ | Sadece kendi sorumlu olduğu tahakkuklar (malik ayrıca kiracısının gecikmiş borcunu görüp ödeyebilir) |
| **Ödeme Geçmişi & Dekont** | ✅ | ✅ | ❌ | Makbuzlar, dekont yükleme, Sanal POS ödeme, avans bakiyesi |
| **Duyurular & Anketler** | ✅ | ✅ | ✅ | Yapı/blok duyuruları, aktif anketlerde oy kullanma |
| **Taleplerim & Rezervasyon** | ✅ | ✅ | ✅ | Arıza/istek açma, takip, ortak alan rezervasyonu, taşınma talebi |
| **Hanem** | ✅ | ✅ | ✅ | Hane halkı listesi, kayıtlı araç plakaları, evcil hayvan, acil yakın (`yapi_hayati_bilgiler`) |
| **Belgeler & SSS** | ✅ | ✅ | ✅ | Yönetim planı, karar özetleri, SSS kartları |

*(Tekrar kullanılacak mevcut bileşenler: `SakinBakiyePage`, `OdemeBildirimi` formu, `YapiHayatiBilgiler`, `Talepler` kartları.)*

---

### Panel 3 — Avukat / Vekil Paneli (`/panel/avukat`)
> **Hedef Kullanıcılar:** `avukat`.
> **Göremez:** **Herhangi bir yapı listesi bile görmez!** Kişiler, kasa, banka, aidat yönetimi, duyuru/talep/anket, ayarlar **tamamen kapalıdır**.

| Sol Menü / Sekme | İçerik & Aksiyonlar |
|---|---|
| **Dava Dosyalarım** | Tüm yapılardan **yalnızca `avukat_kisi_id` kendisine atanmış** davalar / icralar (durum/aşama filtresi, dosya no arama) |
| **Dosya Detayı** | Bağlı tahakkuk özeti (salt okunur), duruşma notları ekleme, durum geçişi önerme (`onerilen_durum`), masraf önerme (`dava_masraflari`) |
| **Özel Hukuk Kayıtları** | Sadece ilgili dosyalara ait miras, boşanma, icra ihalesi, karar iptali kayıtları |
| **Tebligat Bilgisi** | Maskeli & `denetim_kayitlari`'na (`kvkkExport`/`tcknRead`) loglanan tebligat iletişim sorgusu |
| **Profil** | Hesap, güvenlik ve çıkış |

---

### Panel 4 — Tedarikçi Paneli (`/panel/tedarikci`)
> **Hedef Kullanıcılar:** `tedarikci`.
> **Göremez:** **Herhangi bir yapı listesi görmez!** Kişiler, daireler, finans, dava, duyuru, ayarlar **tamamen kapalıdır**.

| Sol Menü / Sekme | İçerik & Aksiyonlar |
|---|---|
| **İş Emirlerim** | Yalnızca kendisine havale edilmiş `tedarikci_is_emirleri` (`atandi` → `kabulEdildi`/`reddedildi` → `tamamlandi`, servis notu ve fotoğraf ekleme) |
| **Tekliflerim** | Kendisine ait `tedarikci_teklifleri` durumu (`secildi_mi`) |
| **Sözleşmelerim** | Kendisine ait `tedarikci_sozlesmeleri` (tutar, teminat, stopaj, bitiş tarihi, belge indirme) |
| **Profil & IBAN** | Firma bilgileri, varsayılan IBAN ve çıkış |

---

### Panel 5 — Personel Paneli (`/panel/personel`)
> **Hedef Kullanıcılar:** `personel` (`gorev_alanlari` değerine göre dinamik olarak özelleşir).
> **Göremez:** Finans, kasa, borç/aidat, kişiler tam listesi, dava, ayarlar, yeni yapı ekleme.

| Görev Alanı | Görünecek Özel Sekmeler |
|---|---|
| **`guvenlik`** | **Kapı & Ziyaretçi** (`guvenlik_kayitlari` giriş/çıkış), **Plaka Sorgu** (sadece audit'li araç sahibi doğrulama), **Kargo & Emanet**, **Vardiya Devri**, **Görevlerim**, **İzinlerim** |
| **`teknik`** | **Arıza & İş Görevlerim**, **Teknik Ölçümler** (`hidrofor`, `jeneratör`, `havuz pH`), **Görevlerim**, **İzinlerim** |
| **`temizlik`** | **Temizlik Görevlerim**, **Stok Bildirimleri** (`eksik` / `siparisEdildi` / `teminEdildi`), **İzinlerim** |
| **`danisma`** | **Kargo & Emanet**, **Görevlerim**, **Duyuru Özeti**, **İzinlerim** |

*(Çoklu görev alanı olan personel birleşik sekmeleri görür.)*

---

### Panel 6 — Denetçi Paneli (`/panel/denetci`)
> **Hedef Kullanıcılar:** `denetci`.
> **Kural:** Salt okunur tam şeffaflık + **`Denetim Şerhi Yazma`** yetkisi. Mutasyon butonları (tahsilat ekle, borçlandırma, silme, ayar değiştirme) **tamamen gizlenir**.

| Sol Menü / Sekme | İçerik & Aksiyonlar |
|---|---|
| **Denetim Özeti** | Kasa/banka bakiyeleri (teknik `genel` gizli), tahsilat oranı, mutabakat uyarıları |
| **Defter & Belgeler** | Salt okunur tahakkuk/tahsilat, resmi belgeler, karar defteri |
| **Kasa & SGK / Kıdem** | `kasa_mutabakatlari`, kıdem fonu ve personel izin kontrolü (`app_denetci_personel_sgk_kidem_kontrol`) |
| **Şerhlerim** | `denetim_serhleri` listesi ve yeni şerh ekleme |
| **Raporlar** | Dönem özeti / KMK defteri PDF indirme |

---

### Panel 7 — Blok Temsilcisi Paneli (`/panel/temsilci`)
> **Hedef Kullanıcılar:** `temsilci` (`birim_tipi = 'blok'`).
> **Kural:** Yalnızca kendi temsilcisi olduğu bloğun özetine ve blok notlarına erişir. Kendi dairesi de varsa `Panel Değiştir` ile `Sakin Panelim`e geçebilir.

| Sol Menü / Sekme | İçerik & Aksiyonlar |
|---|---|
| **Blok Özeti** | Sadece kendi bloğunun doluluk, gecikmiş alacak özeti (isimler maskeli/özet), açık arızalar |
| **Blok Notları & Talepler** | `blok_notu` ekleme, blok içi talep özeti |
| **Kurul Kararları** | `temsilcilerKurulu` ve `genelKurul` kararları, genel kurul hazirun/vekalet özeti |
| **Blok Raporu** | `blokOzet` PDF raporu |

---

### Panel 8 — Platform Yöneticisi (`/sistem`) & Eski Yönetici Arşiv (`/panel/arsiv`)
- **Platform Yöneticisi (`sistem_yoneticileri`):** Organizasyonlar, SMS kontör / sağlayıcı onayı, POS onayı, `sistem_ayarlar`, `cron_calisma_log`, `kvkk_talepleri`, `denetim_kayitlari` (`/sistem/izleme`, `/sistem/organizasyonlar`).
- **Eski Yönetici Arşivi (`gecmis_roller` içinde `yonetici`, aktif `yonetici` değil):** Yalnızca görev yaptığı tarih aralığındaki (`gorev_baslangic..gorev_bitis`) devir-teslim tutanakları, dönem özeti ve karar defteri — **%100 salt okunur**.

---

## 4. GoRouter Guard & Yetki Tablosu

`goRouterProvider.redirect` içine tek bir merkezi `_canAccessRoute(location, baglam)` fonksiyonu eklenir:

| Route Öneki | İzinli Roller | Yetkisizse Yönlendirme |
|---|---|---|
| `/yapilar`, `/yapi/yeni` | `yonetici`, `sistem_yoneticisi` | `homeRouteFor(baglam)` |
| `/yapi/:id/finans`, `/avans-havuzu`, `/banka-eslestirme`, `/periyodik-sablonlar`, `/ayarlar`, `/davetler`, `/devir-teslim` | `yonetici` (o `yapi_id` için `yonetici_aktif_mi == true`), `sistem_yoneticisi` | `homeRouteFor(baglam)` |
| `/kisiler`, `/kisi/:id` | `yonetici`, `sistem_yoneticisi` | `homeRouteFor(baglam)` |
| `/panel/sakin/**` | `malik`, `kiraci`, `sakin` | `homeRouteFor(baglam)` |
| `/panel/avukat/**` | `avukat` | `homeRouteFor(baglam)` |
| `/panel/tedarikci/**` | `tedarikci` | `homeRouteFor(baglam)` |
| `/panel/personel/**` | `personel` | `homeRouteFor(baglam)` |
| `/panel/denetci/**` | `denetci`, `sistem_yoneticisi` | `homeRouteFor(baglam)` |
| `/panel/temsilci/**` | `temsilci` | `homeRouteFor(baglam)` |
| `/panel/arsiv/**` | `gecmis_roller` içinde `yonetici` | `homeRouteFor(baglam)` |
| `/sistem/**` | `sistem_yoneticisi` | `homeRouteFor(baglam)` |
| `/hesap/**` | Tüm giriş yapmış kullanıcılar | — |

---

## 5. Backend (Supabase RPC / Edge Function) Gereksinimleri

Yeni panellerin **yapı ID'si bilmek zorunda kalmadan** (`actor_uid` bazlı) çalışması ve sıfır veri sızıntısı için eklenecek 4 ince özet RPC (`SECURITY DEFINER SET search_path = public`, `REVOKE ALL FROM PUBLIC, anon, authenticated; GRANT EXECUTE TO service_role;`):

| RPC Adı | Rol | Ne Döner? |
|---|---|---|
| `sakinPanelOzeti` | `malik`, `kiraci`, `sakin` | Kullanıcının tüm daireleri, aktif tahakkukları/ödemeleri (`sakin` için `[]`), duyurular, talepler, hane bilgileri (`yapi_hayati_bilgiler`). |
| `avukatDosyalarimGetir` | `avukat` | Sadece `avukat_kisi_id = app_kisi_id()` olan `davalar`, `dava_masraflari`, `dava_durusma_notlari` ve ilişkili `ozel_hukuk_kayitlari`. |
| `tedarikciIslerimGetir` | `tedarikci` | Sadece kendisine atanan `tedarikci_is_emirleri`, `tedarikci_teklifleri`, `tedarikci_sozlesmeleri`. |
| `personelPanelOzeti` | `personel` | Kullanıcının `gorev_alanlari`'na göre görevler, (güvenlik ise) ziyaretçi/kargo/vardiya, (teknik ise) ölçüm, (temizlik ise) stok ve kendi izin kayıtları. |

*(Denetçi, Temsilci, Eski Yönetici ve Sistem Yöneticisi için mevcut RPC'ler doğrudan yeniden kullanılabilir.)*

---

## 6. Uygulama Fazları (Dikey Kesit Planı)

| Faz | Kapsam | Çıktı | Öncelik |
|---|---|---|---|
| **Faz R0** | Güvenlik & Yönlendirme Temeli | `yapiBaglam == null ? true` hatasını kaldır, `homeRouteFor()` + `_canAccessRoute()` guard'ı ekle, `/yapilar` üzerindeki yeni yapı butonlarını yalnızca yöneticiye göster. | **P0 (İlk Adım)** |
| **Faz R1** | Sakin + Avukat + Tedarikçi Panelleri | 3 özet RPC + `lib/features/paneller/sakin/`, `avukat/`, `tedarikci/` ekranları + mevcut kart/aksiyonların yeniden kullanımı. | **P0** |
| **Faz R2** | Personel Paneli (4 Alt Alan) | `personelPanelOzeti` RPC + `lib/features/paneller/personel/` (`guvenlik`, `teknik`, `temizlik`, `danisma` dinamik sekmeleri). | **P1** |
| **Faz R3** | Denetçi + Temsilci + Arşiv Panelleri | Salt okunur `denetci`, blok-odaklı `temsilci` ve tarih-sınırlı `arsiv` panelleri. | **P1** |
| **Faz R4** | Sistem Paneli + Çoklu Rol Switcher + Test | Top Bar `Panel Değiştir`, 20 demo kullanıcıyla widget & route guard testleri (`390×844`, `2.0x` yazı ölçeği). | **P2** |

---

## 7. Demo Kullanıcı Kabul Doğrulama Matrisi

| Demo Hesap | Giriş Sonrası Rota | Görmesi Gereken | Kesinlikle Görmemesi Gereken |
|---|---|---|---|
| `admin@demo.bizimblok.com` | `/sistem` | Sistem izleme, orglar, ayarlar, KVKK, (+ Yönetici Paneli geçişi) | — |
| `ahmet.yilmaz@demo.bizimblok.com` | `/yapilar` | Tüm yönetici modülleri (`A`/`B`/`Tesis`), (+ Sakin Panelim `A-1`) | **`C Blok` (Harici Yönetim)** |
| `selin.kaya@demo.bizimblok.com` | `/yapilar` | Yalnızca `C Blok` tam yönetimi | `A`/`B`/`Tesis` ve site finansı |
| `murat.demir@demo.bizimblok.com` | `/yapilar` | `Çamlıca Apt.` tam yönetimi | `Zümrüt Sitesi` |
| `kemal.oz@demo.bizimblok.com` | `/panel/arsiv` | `Çamlıca Apt.` 2025–2026/06 salt okunur arşivi | Tüm yazma/düzenleme butonları |
| `ayse.celik@demo.bizimblok.com` | `/panel/denetci` | Salt okunur finans/belge/SGK + Şerh yazma | Tahsilat/borç/ayar butonları |
| `hakan.arslan@demo.bizimblok.com` | `/panel/temsilci` | Yalnızca `B Blok` özeti/notları (+ Sakin Panelim `B-2`) | `A`/`C` blok, tam kasa/kişiler |
| `zeynep.aksoy@demo.bizimblok.com` | `/panel/sakin` | `A-2`, `A-3`, `B-1` daireleri, borç/ödeme, kiracı borcu ödeme | Yönetici menüleri, diğer daireler |
| `muhasebe@demo.bizimblok.com` | `/panel/sakin` | `A-5 Dükkan 1`, borç/ödeme/dekont/duyuru/talep | Yönetici menüleri, yapı ekle |
| `emre.sahin@demo.bizimblok.com` | `/panel/sakin` | `A-2`, kendi borcu/ödeme, talep, duyuru, hane | Yönetici menüleri, malik verisi |
| `elif.sahin@demo.bizimblok.com` | `/panel/sakin` | `A-2`, duyuru, talep, anket, rezervasyon, hane | **Tüm borç/ödeme/finans alanları** |
| `mustafa.kurt@demo.bizimblok.com` | `/panel/personel` | Kapı/plaka sorgu/kargo/vardiya/görev/izin | Finans, borç, yapı ekle |
| `ibrahim.yildiz@demo.bizimblok.com` | `/panel/personel` | Arıza görevleri, teknik ölçüm, izin | Finans, plaka sorgu, kargo |
| `fatma.ozturk@demo.bizimblok.com` | `/panel/personel` | Temizlik görevleri, stok bildirimleri, izin | Finans, plaka sorgu, teknik |
| `ali.koc@demo.bizimblok.com` | `/panel/personel` | Kargo/emanet, görevler, izin | Finans, plaka sorgu |
| `servis@demo.bizimblok.com` | `/panel/tedarikci` | İş emirleri, teklifler, sözleşmeler, IBAN | **Yapı listesi, kişiler, finans** |
| `av.deniz.aydin@demo.bizimblok.com` | `/panel/avukat` | Sadece atanan dava/icra dosyaları, duruşma, tebligat | **Yapı listesi, kişiler, finans** |

> **Öneri:** Onay verirseniz hemen **Faz R0** (`fail-closed` route guard + giriş yönlendirmesi) ve **Faz R1** (`Sakin`, `Avukat`, `Tedarikçi` ayrı panelleri + RPC'ler) ile başlayalım; her faz sonunda `flutter analyze`, `flutter test` ve demo hesaplarla canlı doğrulama yapalım.
