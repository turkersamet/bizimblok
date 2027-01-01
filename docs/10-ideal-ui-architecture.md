# 10 — İdeal Arayüz Mimarisi, Düzen, Widget Sözleşmeleri ve Kullanım Mantığı

> **Amaç:** Bu belge, [09-use-cases.md](./09-use-cases.md) içinde tanımlanan **516 kullanım senaryosunun** ve **19 kullanıcı tipinin** tamamını; **çok kullanışlı, bilgilendirici, detaylı ama karmaşadan uzak** tek bir tutarlı arayüz mimarisinde nasıl buluşturacağımızı tarif eder. Mevcut teknik token'lar ve rota sözleşmeleri için [06-ui-screens-ux.md](./06-ui-screens-ux.md) esas alınır; bu belge **"ideal ürün deneyimi, yerleşim, widget anatomisi ve kullanım mantığı"** katmanını bütüncül olarak tamamlar.

---

## İçindekiler

1. [Temel Arayüz Felsefesi (Karmaşadan Uzak Derinlik)](#1-temel-arayüz-felsefesi-karmaşadan-uzak-derinlik)
2. [Arayüzün Kullanım Mantığı: 4 Çekirdek Zihinsel Model](#2-arayüzün-kullanım-mantığı-4-çekirdek-zihinsel-model)
3. [Uygulama Kabuğu (App Shell), Navigasyon ve Bağlam Düzeni](#3-uygulama-kabuğu-app-shell-navigasyon-ve-bağlam-düzeni)
4. [Görsel Sistem: Renk, Tipografi, Tema (`Dark Mode`) ve Erişilebilirlik](#4-görsel-sistem-renk-tipografi-tema-dark-mode-ve-erişilebilirlik)
5. [Rol Bazlı Ana Ekran (Dashboard) Yerleşimleri](#5-rol-bazlı-ana-ekran-dashboard-yerleşimleri)
6. [Çekirdek Widget Kütüphanesi ve Görsel Anatomisi](#6-çekirdek-widget-kütüphanesi-ve-görsel-anatomisi)
7. [Form, Dialog, Alt Sheet ve Toplu İşlem Deneyimi](#7-form-dialog-alt-sheet-ve-toplu-işlem-deneyimi)
8. [Grafikler, Göstergeler ve Özet Panelleri](#8-grafikler-göstergeler-ve-özet-panelleri)
9. [Zorunlu Sistem Durumları (`loading`, `empty`, `error`, `offline`, `partialSuccess`)](#9-zorunlu-sistem-durumları-loading-empty-error-offline-partialsuccess)
10. [Kullanım Senaryosu (`09-use-cases.md`) ↔ Arayüz Eşleşme Matrisi](#10-kullanım-senaryosu-09-use-casesmd--arayüz-eşleşme-matrisi)
11. [Arayüz Anti-Pattern ve Kalite Kontrol Listesi](#11-arayüz-anti-pattern-ve-kalite-kontrol-listesi)

---

## 1. Temel Arayüz Felsefesi (Karmaşadan Uzak Derinlik)

516 kullanım senaryosu olan bir uygulama **"her şeyi aynı ekrana yığarsa"** kullanılamaz hale gelir; **"detayları saklamak için fazla sadeleştirirse"** gerçek hayattaki KMK, muhasebe ve hukuk işlerini çözemez. İdeal denge 6 ilkede kurulur:

- [x] **Önce Karar, Sonra Detay (Progressive Disclosure):** Her ekranda en üstte yalnızca kullanıcının o anki kararını veren **1 ana özet** ve **1 ana aksiyon** bulunur. Alt kırılımlar (faiz hesabı, dağıtım formülü, denetim izi, dayanak karar, dosya eki) tek dokunuşla açılır (`ExpansionTile`, alt sheet veya detay sayfası).
- [x] **Ayrı "Basit / Uzman Mod" Yok:** İlk kez yöneticilik yapan bir apartman yöneticisi de 80 siteli bir profesyonel yönetim firması da aynı tutarlı dili kullanır. Karmaşık modüller (dava, sayaç, genel kurul, iç tahakkuk, devir-teslim) katlanabilir *"Gelişmiş"* grubunda veya ilgili yapı özelliği açıksa görünür.
- [x] **Rolüne Göre Sessiz Arayüz:** 19 kullanıcı tipi için tek dev menü çizilmez. Her kullanıcı **yalnızca kendi işine yarayan menü ve kartları** görür; yetkisiz modüller gizlenir (silik/kilitli düğme kalabalığı yaratılmaz).
- [x] **Sade Türkçe, Doğru Muhasebe:** Veritabanı ve hukuk dili içeride korunur (`tahakkuk`, `mahsup`, `kıstelyevm`, `ic_tahakkuk`), kullanıcıya ise net gündelik karşılıkları ve gerektiğinde tek cümlelik mikro-açıklama eşlik eder.
- [x] **Bilgilendirici ama Sakin:** Sayfalar kırmızı/turuncu alarmlarla bağırmaz. Renk yalnızca **gerçek anlam** taşır (yeşil = tamam/onaylı, sarı = yaklaşıyor/bekliyor, turuncu = dikkat/eksik/geçici, kırmızı = gecikme/hata/iptal). Kartlarda en kritik **1–2 durum rozeti** gösterilir.
- [x] **Her Ekranda Mobile-First & Sıfır Taşma:** Sabit `maxHeight`, sabit piksel genişliği ve yatay kaydırma çubuğu yoktur. `360–390 px` telefondan geniş masaüstü monitöre, `textScaleFactor: 1.0–2.0` arasında tüm kartlar esnek `Wrap` / `Expanded` / `Flexible` mimarisiyle taşmasız akar.

---

## 2. Arayüzün Kullanım Mantığı: 4 Çekirdek Zihinsel Model

Kullanıcı uygulamayı 2 dakika içinde içselleştirebilmeli. Bunun için tüm ekranlar **4 değişmez mantık** etrafında çalışır:

### 2.1. `Tahakkuk (açık)` → `Tahsilat/Ödeme` → `Tahakkuk (kapalı)`
Kullanıcı herhangi bir mali kart gördüğünde şu üç durumdan birini tek bakışta okur:
- [x] **`Açık` (Henüz ödenmedi / tahsil edilmedi):** Parasal yükümlülük veya alacak doğmuştur, henüz tam kapanmamıştır. Üzerinde net kalan tutar ve ana aksiyon (`Öde` / `Tahsil Et`) bulunur.
- [x] **`Kısmi` (`Açık` alt durumu):** Bir kısmı ödenmiş/tahsil edilmiş, kalan bakiye nedeniyle hâlâ **`açık`**tır. İnce ilerleme çubuğu *"1.200,00 TL / 2.000,00 TL ödendi"* şeklinde gösterir.
- [x] **`Kapalı` (Tamamlandı):** Ödeme/tahsilat tamamlanmıştır (veya ters kayıtla dengelenmiştir). Bağlı ödeme/tahsilat ve dekontu tek dokunuşla açılır.
- [x] **Eşzamanlı kayıt (`"Gider Kaydet ve Öde"` / `"Gelir Kaydet ve Tahsil Et"`):** Formdaki *"Hemen ödendi / tahsil edildi"* anahtarı açıldığında kullanıcıya alt not olarak **"Aynı anda kapalı borç/alacak kaydı ve bağlı ödeme oluşturulacaktır"** bilgisi gösterilir.
- [x] **Tahakkuksuz erken/fazla ödeme:** Açık borcu olmayan veya borcu aşan para girişi havada gösterilmez; **`Avans Havuzu`** etiketiyle ayrı ve anlaşılır kutuda bekler.

### 2.2. Hiyerarşik Bağlam: `Organizasyon → Site → Blok → Bölüm`
Kullanıcı nerede olduğunu **her saniye** üst başlıktan okur:
- [x] `Yönetim Firması` → `Güneş Sitesi` → `Güneş Sitesi - A Blok` → `Güneş Sitesi - A Blok - Daire 4`
- [x] **Harici Yönetim İzolasyonu:** Site altındaki harici yönetilen bloklar belirgin ama sakin bir **`Harici Yönetim`** rozetiyle işaretlenir; site yöneticisi o bloğa tıkladığında iç sakinler yerine yalnızca blok cari/iç tahakkuk özetini görür ve nedenini açıklayan tek satırlık bilgi bandı okur.

### 2.3. "Bana Ne Düşüyor?" Aksiyon Önceliği
Özellikle yönetici ve personel ekranları bir **"iş listesi + sağlık özeti"** gibi açılır. En üstte her zaman:
- [x] **Şimdi Aksiyon Bekleyenler** (onay bekleyen dekont, gecikmiş acil talep, vadesi geçen fatura)
- [x] **Durum Özeti** (kasadaki gerçek para, tahsilat oranı, bütçe gerçekleşmesi)
- [x] **Yaklaşan Zamanlar & Eksik Rehberi** (30 gün içinde biten sözleşme/görev/dönem, eksik yapı bilgileri)

### 2.4. Kapalı Kayıt & Güvenli İlk Adım
Oturumu olmayan kişi yalnızca **Giriş** ve **Yönetici Kayıt** ekranlarını görür. Kayıt olabilen tek rol yöneticidir; diğer herkes için sakin ve açıklayıcı yönlendirmeler sunulur:
- [x] *"Malik, kiracı, sakin veya personel misiniz? Hesabınız yöneticiniz tarafından davet linki ile oluşturulur."* → **`Davet Kodum Var`**
- [x] *"Yöneticiniz henüz Bizim Blok kullanmıyor mu?"* → **`Yöneticime Öner`** (paylaşılabilir tanıtım metni)
- [x] *"Tedarikçi misiniz?"* → **`Tedarikçi Platformu Bilgilendirmesi`**
- [x] Zorunlu **Gizlilik ve KVKK kullanım koşulu** onaylanmadan hesap aktifleşmez ve içeri geçilmez; **pazarlama izni** isteğe bağlıdır.

---

## 3. Uygulama Kabuğu (App Shell), Navigasyon ve Bağlam Düzeni

### 3.1. Ekran Boyutuna Göre Responsive Kabuk (`ShellRoute`)

```text
MASAÜSTÜ (> 1024 px): Katlanabilir Sol Menü (240 px / 76 px)
+------------------+--------------------------------------------------+
| [B] Bizim Blok   |  Güneş Sitesi - A Blok      [Ara] [🔔] [Tema] [👤]|
|------------------|--------------------------------------------------|
| ▾ Site Değiştir  |  ┌────────────────────────────────────────────┐  |
|                  |  │   Sayfa İçeriği (max akışkan okuma alanı)  │  |
|  Ana Sayfa       |  │   Kartlar / Özet / Listeler                │  |
|  Aidat & Borç    |  └────────────────────────────────────────────┘  |
|  Tahsilat/Dekont |                                                  |
|  Cüzdan & Banka  |                                                  |
|  Duyuru & Talep  |                                                  |
|  Kişiler         |                                                  |
|  Raporlar        |                                                  |
| ▸ Gelişmiş       |                                                  |
|------------------|                                                  |
|  Ayarlar / KVKK  |                                                  |
+------------------+--------------------------------------------------+

TABLET (600–1024 px): Etiketli Sol NavigationRail (80–96 px)
+------+--------------------------------------------------------------+
| ikon |  Üst Bağlam Başlığı                     [Ara] [🔔] [Tema] [👤]|
| +ad  |--------------------------------------------------------------|
|      |  İçerik (2 kolonlu esnek grid / Wrap)                        |
+------+--------------------------------------------------------------+

MOBİL (< 600 px): Dar Sol İkon Rayı (minWidth: 52 px, tooltip'li)
+----+----------------------------------------------------------------+
| 🏠 |  Güneş Sitesi                           [Ara] [🔔] [👤]        |
| 💳 |----------------------------------------------------------------|
| 📥 |  Tek kolonlu ferah kart akışı                                  |
| 📢 |  (yatay kaydırma YOK, 2.0x yazı ölçeğinde taşmasız)            |
| ⋯  |                                                                |
+----+----------------------------------------------------------------+
```

> **Kabuk dışı ekranlar:** `/giris`, `/kayit`, `/sifre-sifirla`, `/baslangic`, `/davet-sahiplen`, `/yapilar/yeni`, `/yapi/:id/kurulum`, `/hata/*`, `/bakim`, `/guncelleme-gerekli` ekranlarında sol navigasyon gizlenir; kullanıcı dikkat dağılmadan tek odağa yönlenir.

### 3.2. Üst Bağlam Çubuğu (Top Bar) Bileşenleri
- [x] **Sol:** Geri dönüş oku (alt sayfalarda) + hiyerarşik başlık (`Site Adı - Blok Adı - Daire X`).
- [x] **Orta/Sağ:**
  - [x] **Bağlam / Yapı / Rol Değiştirici:** Birden fazla sitede veya çoklu rolde (ör. A Sitesi `yonetici`, B Sitesi `malik`) çalışan kullanıcı tek dokunuşla geçiş yapar; veri kapsamı anında güncellenir.
  - [x] **Global Hızlı Arama (`Ctrl+K` / büyüteç ikonu):** Türkçe karakter duyarsız arama (`sisli` → `Şişli`, `34abc123` → `34 ABC 123`) ile daire, kişi, tahakkuk, dekont, talep, belge, plaka (yalnızca yetkili rollerde) bulur.
  - [x] **Bildirim Merkezi (`🔔`):** Okunmamış sayı rozeti; kategori filtreli (`Acil`, `Finans`, `Talep`, `Sistem`).
  - [x] **Tema & Profil (`👤`):** Tek menüde **Tema (`Sistem` / `Açık` / `Koyu`)**, profil, güvenlik (`Tüm Cihazlardan Çık`), KVKK ve destek.

### 3.3. Menü Gruplandırması (Rol Bazlı Sadeleşme)
- [x] **Birincil Grup (Her zaman üstte, max 5–7 öğe):**
  - [x] *Yönetici:* `Özet`, `Aidat & Borçlar`, `Tahsilat & Dekont`, `Cüzdan & Banka`, `Duyuru & Talep`, `Kişiler`, `Raporlar`
  - [x] *Malik / Kiracı:* `Borcum & Ödeme`, `Duyurular`, `Taleplerim`, `Belgeler`, `Kararlar`
  - [x] *Hane Halkı:* `Duyurular`, `Taleplerim`, `Anketler`, `Rezervasyon`
  - [x] *Personel (`güvenlik`/`danışma`):* `Kapı & Ziyaretçi`, `Plaka Sorgu`, `Rezervasyon`, `Duyurular`
  - [x] *Personel (`teknik`/`temizlik`):* `Görevlerim`, `Yeni Arıza Bildir`, `Duyurular`
  - [x] *Denetçi / Temsilci:* `Özet Rapor`, `Hareket İnceleme` / `Blok Talepleri`, `Şerhler / Notlar`, `Kararlar`
  - [x] *Tedarikçi:* `İş Emirlerim`, `Sözleşmeler & Bakım`, `Cari Hesabım`
  - [x] *Avukat:* `Dava & İcra Dosyaları`, `İcra Dökümleri`, `Masraf & Cari`
  - [x] *Organizasyon Yöneticisi:* `Portföy Özeti`, `Yapılar`, `Ekip & Yetki`, `SMS & Abonelik`, `Raporlar`
  - [x] *Sistem Yöneticisi:* `Sağlık & Cron`, `Mutabakat`, `Bildirim / DLQ`, `Organizasyonlar`, `POS & Ayarlar`, `KVKK & Break-Glass`
- [x] **Katlanabilir `"Gelişmiş"` Grubu (Yönetici):** `Periyodik Şablonlar`, `Avans & Transfer`, `Banka Eşleştirme`, `İç Tahakkuklar`, `Dava & İcra`, `Sayaç Okuma`, `Genel Kurul`, `Anketler`, `Güvenlik`, `Rezervasyon`, `Devir-Teslim`, `Denetim İzi`, `Toplu Veri Aktarımı`, `Yapı Ayarları`.

### 3.4. Üç Katmanlı Navigasyon Mantığı (Sol Menü vs Detay İçi Geçişler)
**Her şey aynı sol navigasyon çubuğuna yığılmaz.** İdeal düzende 3 ayrı ve birbiriyle çakışmayan katman çalışır:
- [x] **Katman 1 — Kalıcı Sol Navigasyon (Global / Modül Düzeyi):** Yalnızca ana modülleri taşır (`Özet`, `Aidat & Borçlar`, `Tahsilat & Dekont`, `Cüzdan & Banka`, `Duyuru & Talep`, `Kişiler`, `Raporlar` + katlanabilir `Gelişmiş`). Hangi ekranda olunursa olunsun modüller arası hızlı atlama sağlar; alt detay sayfaları (`Daire 4`, `Ahmet Yılmaz`, `Ziraat Bankası`, `Tahakkuk #123`) asla sol menüde yer almaz.
- [x] **Katman 2 — Bağlam İçi Sekmeler & Hızlı Aksiyon Butonları (Detay Ekranı İçi):** Bir varlığın detay ekranına girildiğinde sol menü sabit kalır, **o varlığın kendi sekmeleri ve ilişkili hızlı butonları sayfa içinde görünür**:
  - [x] *Yapı Detayı (`/yapi/:id`):* `Genel Özet` | `Bloklar / Bölümler` | `Kişiler & Roller` | `Finans Özeti` | `Belgeler & Görevliler` sekmeleri + `Kurulum Rehberi`, `Davetler`, `Ayarlar` butonları.
  - [x] *Bölüm Detayı (`/yapi/:id/bolum/:bolumId`):* `Özet & Borç` | `Sakinler` | `Tahakkuk/Tahsilat` | `Talepler` | `Eklenti & Sayaç` sekmeleri + `Sakin Ekle`, `Tahakkuk/Tahsilat Ekle`, `Ekstre PDF`, `WhatsApp Hatırlatma` butonları.
  - [x] *Kişi Detayı (`/kisi/:kisiId`):* `İletişim & Profil` | `Bağlı Yapı & Bölümler` | `Finansal Hareketler / Cari` | `Talepler & Davalar` | `Davet & Yetki` sekmeleri + `Davet Gönder`, `Düzenle`, `Rol Ata/Bitir` butonları.
  - [x] *Cüzdan Detayı (`/yapi/:id/cuzdanlar/:cuzdanId`):* `Hareketler` | `Transferler` | `Ayarlar & IBAN` sekmeleri + `Para Girişi`, `Gider Öde`, `Hesaplar Arası Aktarım`, `Mutabakat Notu` butonları.
  - [x] *Finans Özeti (`/yapi/:id/finans`):* `Özet` | `Açık Tahakkuklar` | `Tahsilatlar` | `Gecikmişler` | `Beklenenler` | `Bütçe` sekmeleri + `Gider Kaydet ve Öde`, `Gelir Kaydet ve Tahsil Et`, `Tahsilat Ekle`, `Toplu Aidat`.
- [x] **Katman 3 — Üst Başlık (`Breadcrumb`) & Kart İçi Çapraz Geçiş:** Kullanıcı daima `Güneş Sitesi > A Blok > Daire 4 > Tahakkuk #123` yolunu görür ve istediği seviyeye tek dokunuşla geri döner. Bir kartın içindeki ilişkili ada (ör. `TahakkukKarti` içindeki `Daire 4` veya `TahsilatKarti` içindeki `Ziraat Bankası`) tıklamak doğrudan ilgili detay ekranına atlar.

---

## 4. Görsel Sistem: Renk, Tipografi, Tema (`Dark Mode`) ve Erişilebilirlik

- [x] **Otomatik & Manuel `Dark Mode`:** Cihazın sistem temasına göre otomatik açık/koyu açılır; kullanıcı profil menüsünden `Sistem`, `Açık`, `Koyu` seçebilir. Koyu modda gölge yerine ince `1 px` kenarlık (`#24344D`) kullanılır; hiçbir ekran parlak beyaz blokla göz yormaz.
- [x] **Tutarlı Renk Semantiği ([06-ui-screens-ux.md](./06-ui-screens-ux.md) `AppColors` ile birebir):**
  - [x] `canliMavi` → Birincil aksiyon, aktif seçim, bağlantı
  - [x] `basariYesili` → `Kapalı` / Ödendi / Onaylandı / Gelir
  - [x] `altinSarisi` → `Onay Bekliyor` / Yaklaşan vade (`≤ 30 gün`) / Uyarı
  - [x] `turuncu` → `Geçici Bütçe` / `Kısmi` / Eksik bilgi dikkati
  - [x] `koyuKirmizi` → `Gecikmiş` / Hata / Reddedildi / Ters kayıt / Acil
  - [x] `derinLacivert` / `koyuCelikGrisi` → Marka otoritesi ve nötr metinler
- [x] **Tipografi (`Outfit` + `tabular-nums`):** Tüm tutar, telefon (`0505 555 44 55`), tarih (`GG.AA.YYYY`) ve sayaç sayıları `tabular-nums` ile alt alta mükemmel hizalanır. PDF çıktılarda `₺` yerine **`TL`** kullanılır.
- [x] **Kontrast & Dokunma Alanı:** Tüm metinler WCAG AA (`≥ 4.5:1`), tüm etkileşimli alanlar en az **`48×48 dp`**.
- [x] **2.0x Yazı Ölçeği Kuralı:** Sabit yükseklikli kart/satır yasaktır; yan yana etiket + tutar daralırsa otomatik alt alta (`Wrap`) iner.
- [x] **Mikro-Etkileşimler:** Finansal mutasyonlarda iyimser (optimistik) bakiye güncellemesi **yapılmaz**; buton üzerinde kilit + dönen gösterge çıkar ve yalnızca sunucu onayı sonrası bakiye yenilenir.

---

## 5. Rol Bazlı Ana Ekran (Dashboard) Yerleşimleri

### 5.1. Giriş, Yönetici Kayıt & Dengeli Kurulum Sihirbazı
- [x] **Giriş Ekranı:** Ortada/yanda sade kart: `+90 ` telefon veya e-posta girişi, *"Giriş Yap"*, altında ayrılmış ikincil yönlendirme kutusu:
  - [x] *"Yeni yönetici misiniz?"* → **`Yönetici Hesabı Oluştur`**
  - [x] *"Malik / kiracı / sakin / personel misiniz? Hesabınız yöneticiniz tarafından davet linki ile oluşturulur."* → **`Davet Kodum Var`** | **`Yöneticime Öner`**
- [x] **Kayıt & KVKK Kilidi:** Adım 1 (Kimlik + Bireysel / Firma seçimi) → Adım 2 (Zorunlu **KVKK / Gizlilik / Kullanım Koşulu** onay kutusu; onaylanmadan devam butonu pasif + isteğe bağlı **Pazarlama İzni**) → Adım 3 (**Dengeli Yapı Kurulumu**).
- [x] **Dengeli Kurulum Sihirbazı (Ne eksik ne boğucu):**
  - [x] *Üstte ince ilerleme çubuğu:* `1. Yapı Tipi` → `2. Bölümler & Yönetim` → `3. Aidat & Hesap` → `4. Hazır!`
  - [x] Doğru sorularla kademeli açılım (ör. *"Site"* seçilirse blok sayısı + *"Tüm blokları da ben yönetiyorum"* anahtarı + **blok başına bölüm sayısı**; *"Apartman"* seçilirse sadece bölüm sayısı).
  - [x] İlk kurulumda yalnızca çekirdek alanlar istenir; eklentiler, ortak alanlar, demirbaşlar, resmi bilgiler ve muafiyetler *"Sonra tamamla (rehberde hatırlatılacak)"* notuyla tek tıkla geçilebilir.
  - [x] Kayıt bitiminde **yapı, varsayılan cüzdanlar (`genel` gizli + banka/nakit), dönem/işletme projesi iskeleti ve otomatik periyodik `pg_cron` ilişkileri** hazır olduğu kısa özetle gösterilir.

### 5.2. Apartman / Site Yöneticisi — Komuta Merkezi

```text
+----------------------------------------------------------------------+
|  Güneş Sitesi                           [+ Hızlı İşlem]  [Duyuru]    |
+----------------------------------------------------------------------+
|  ┌──────────────────────┐  ┌──────────────────────┐  ┌────────────┐  |
|  │ Kasadaki Gerçek Para │  │ Bu Ay Tahsilat       │  │ Açık İşler │  |
|  │ 284.500,00 ₺         │  │ %78  (39/50 bölüm)   │  │ 3 Dekont   │  |
|  │ Banka + Nakit        │  │ ████████░░           │  │ 2 Acil Tal.│  |
|  └──────────────────────┘  └──────────────────────┘  └────────────┘  |
|                                                                      |
|  ┌─ Proaktif Rehber (%72 tamam) ──────────────────────────────────┐  |
|  │ ⚠ 2 resmi belge eksik (Asansör muayene, Yangın sigortası)  [>] │  |
|  │ ○ 6 dairenin sakini henüz davetini kabul etmedi            [>] │  |
|  │ ○ Bu ayın elektrik faturası henüz onaylanmadı              [>] │  |
|  └────────────────────────────────────────────────────────────────┘  |
|                                                                      |
|  ┌─ Yaklaşan Otomatik Süreçler ───────────────────────────────────┐  |
|  │ • 12 gün: Asansör bakım sözleşmesi bitiyor                     │  |
|  │ • 01.01: Aylık aidat otomatik tahakkuku (50 bölüm)             │  |
|  │ • 45 gün: Yöneticilik görev dönemi bitişi                      │  |
|  └────────────────────────────────────────────────────────────────┘  |
|                                                                      |
|  ┌─ Son Mali Hareketler ────────┐  ┌─ Açık Talepler / Duyuru ─────┐  |
|  │ • Daire 4 — Aidat  [Kapalı]  │  │ • B Blok Asansör [Acil]      │  |
|  │ • Elektrik Fat.     [Açık]   │  │ • Otopark aydınlatma [İşl.]  │  |
|  └──────────────────────────────┘  └──────────────────────────────┘  |
+----------------------------------------------------------------------+
```
- [x] **`+ Hızlı İşlem` Menüsü (Tek dokunuş, max 5 madde):** `Gider Kaydet ve Öde`, `Gelir Kaydet ve Tahsil Et`, `Tahsilat Ekle`, `Toplu Aidat Oluştur`, `Kişi / Sakin Ekle`.

### 5.3. Diğer Roller — Odaklı Tek Bakış Düzeni
- [x] **Profesyonel Yönetim Firması (`organizasyonYoneticisi`):** Üstte portföy toplam KPI şeridi (`Toplam Yapı`, `Toplam Nakit`, `Ortalama Tahsilat`, `Kritik Yapılar`, `Kalan SMS Kontörü / Abonelik`). Altında sıralanabilir/filtrelenebilir **Site Sağlık Kartları** (kırmızı/sarı/yeşil sağlık noktası + tek tık siteye geçiş).
- [x] **Harici Yönetilen Blok Yöneticisi:** Normal yönetici düzeniyle aynı; üstte tek satır bilgi rozeti: *"Bu blok üst site yönetiminden izoledir. Site ile yalnızca ortak gider carisi paylaşılır."*
- [x] **Eski Yönetici:** Üstte sakin mavi/gri bilgi bandı: *"Salt-okunur görev dönemi arşivi (01.01.2025 – 31.12.2025). Canlı kasa bakiyesi gösterilmez."* Ana bloklar: `Devir-Teslim Tutanağı`, `Dönem Özeti & Raporlar`, `Dönem Hareketleri`, `Maskeli Denetim İzi`.
- [x] **Bağımsız Denetçi (`denetci`):** Üstte KMK m. 41 / KVKK açıklama bandı (+ varsa `cooling-off` dönem uyarısı). Kartlar: `Kasa/Banka Özeti`, `Bütçe Sapmaları`, **`kendiIslemiMi` İşaretli İşlemler**, `Şüpheli/Düzeltme/Ters Kayıt Listesi`, **`+ Denetim Şerhi Ekle`**.
- [x] **Blok Temsilcisi (`temsilci`):** Yalnızca sorumlu olduğu blok başlığı; `Blok Özet Bütçesi`, `Blok Ortak Alan Talepleri`, `Yönetime Notlar`, `Temsilciler Kurulu Oylamaları`.
- [x] **Kat Maliki (`malik`):** Üstte tek net hero kart (`Ödenecek Toplam: X TL` + **`Öde / Dekont Yükle`**). Altında: *"Açık Borçlarım"* → *"Detayı Göster"*, varsa ayrı **"Kiracılı Daire Gecikme Özeti"** (gizli kişisel verili + `Kiracı Borcunu Öde`), *"Son Duyurular"*, *"Belgeler & Kararlar"*, *"Taleplerim"*.
- [x] **Kiracı (`kiraci`):** Üstte yalnızca kiracı sorumluluğundaki `Ödenecek Toplam: X TL` + **`Öde / Dekont Yükle`**. Altında: `Açık Borçlar`, `Sayaç/Tüketim Özeti`, `Duyurular`, `Taleplerim`, `Ortak Alan Rezervasyonu`, `Taşınma / Borcu Yoktur Belgesi`.
- [x] **Ayrılan Malik / Ayrılan Kiracı:** Tek odaklı sade ekran: `Eski Dönem Bakiye Özeti` (`0,00 TL` ise yeşil *"Borcunuz Yok"* + PDF indir) → `Eski Makbuz & Ekstreler` → `Dayanak Belge Talep Et`. Güncel bina duyuruları/sakinleri görünmez.
- [x] **Hane Halkı (`sakin`):** Finansal kart **yok**. Sade 3 blok: `Güncel Duyurular`, `Ortak Alan Taleplerim (+ Yeni Talep)`, `Anketler & Rezervasyon`.
- [x] **Personel (`teknik` / `temizlik`):** Büyük dokunma alanlı **Görev Listesi** (`Acil` en üstte), her kartta tek dokunuş **`İşe Başla`** / **`Fotoğraf Ekle & Kapat`**, altta **`+ Yeni Arıza Bildir`**.
- [x] **Personel (`guvenlik` / `danisma`):** Üstte büyük **`+ Ziyaretçi / Araç Girişi`** ve **`Plaka Sorgula`** kutusu (altında `"Her sorgu kayıt altındadır"` mikro-notu). Ortada **`İçerideki Aktif Ziyaretçiler`** listesi (tek dokunuş **`Çıkış Yap`**). Sağ/altta `Bugünkü Rezervasyon Onayları` ve `Vardiya Notu`.
- [x] **Tedarikçi (`tedarikci`):** `Atanan İş Emirleri`, `Yaklaşan Periyodik Bakımlar`, `Bekleyen Hakediş / Cari Özet` (`açık → kapalı` fatura durumu).
- [x] **Avukat (`avukat`):** `Yeni Dava Önerileri (Onay Bekliyor)`, `Aktif İcra / Dava Dosyaları` (aşama rozetli), `Yaklaşan Süre / Duruşma`, `Masraf & Vekalet Cari Özeti`.
- [x] **Genel Kurul Vekili (`vekil`):** Süresi sınırlı tek etkinlik ekranı: `Toplantı Gündemi`, `Temsil Edilen Malik & Arsa Payı`, `Belgeler`, **`Oy Kullan`**, üstte `Erişim Bitiş Zamanı` rozeti.
- [x] **Platform / Sistem Yöneticisi (`sistemYoneticisi`):** Sağlık trafik ışıkları (`DB`, `Cron`, `Mutabakat`, `Bildirim/DLQ`, `POS`, `KVKK`), `Aktif Break-Glass Oturumu` üst uyarı bandı (varsa geri sayım + `Sonlandır` butonu).

---

## 6. Çekirdek Widget Kütüphanesi ve Görsel Anatomisi

Her widget: sabit `maxHeight` içermez, `minHeight` + `Wrap` + `Expanded`/`Flexible` ile esner, `1 px` nötr kenarlığa ve en fazla **1–2 kritik durum rozetine** sahiptir.

### 6.1. `BakiyeHeroKarti` (`Kasadaki Gerçek Para`)
- [x] **Gösterim:** Büyük `26–28 px w800 tabular-nums` tutar (`Nakit + Banka`). Teknik **`genel_*`** cüzdanları kesinlikle dahil edilmez ve listelenmez.
- [x] **Alt satır:** Cüzdan kırılım hapları (`Banka: 260.000,00 ₺`, `Nakit: 24.500,00 ₺`, varsa ayrı `Demirbaş Fonu: 120.000,00 ₺`).
- [x] **Tıklama:** `/yapi/:id/cuzdanlar` detayına gider.

### 6.2. `TahakkukKarti` (`Açık / Kısmi / Kapalı` Görsel Dili)

```text
+-------------------------------------------------------------------+
|  Daire 4 — Ahmet Y.          [Açık]  [Gecikmiş 12 gün]  1.500,00 ₺ |
|  Ocak 2027 Aidatı • Son ödeme: 15.01.2027 • Sorumlu: Kiracı        |
|  ████████░░░░░░░░  500,00 ₺ ödendi / Kalan: 1.000,00 ₺            |
|  ──────────────────────────────────────────────────────────────── |
|  [Detayı Göster ▾]          [WhatsApp]  [Tahsil Et (Primary)]     |
+-------------------------------------------------------------------+
```
- [x] **Rozetler:** `Açık`, `Kısmi`, `Kapalı`, `Ters Kayıt`, `Açılış Devri`, `Düzeltildi`, `Kıstelyevm`, `Bütçe Dışı` (aynı anda max 2 ana rozet; kalanı detayda).
- [x] **Alt kart (`Detayı Göster`):** `%90` genişlikte (dar ekranda `100%`) anapara, gecikme/temerrüt faizi, bağlı tahsilatlar, dayanak karar ve varsa *"Düzelt / Geri Al"* aksiyonu.

### 6.3. `TahsilatKarti` (Bağlı Hareket Kanıtı)
- [x] **Alanlar:** Ödeme yöntemi ikonu (`Nakit` / `Havale` / `POS` / `Mahsup`), tutar (`tabular-nums`), tarih (`GG.AA.YYYY`), **hedef cüzdan adı**, bağlı tahakkuk özeti, `kendiIslemiMi` şeffaflık rozeti (varsa).
- [x] **Aksiyon:** `Dekontu Gör` (15 dk signed URL), `Makbuz PDF`, `Düzelt / Geri Al` (tek aksiyon; arka planda `mahsup` ise ters kayıt, gerçek tahsilatsa düzeltme).

### 6.4. `ProaktifRehberKarti` (Eksik Tamamlama & Rutin İşler)
- [x] **Başlık:** *"Kurulum & Rutin Takibi"* + ilerleme yüzdesi (`%72`).
- [x] **Satırlar:** Her satırda öncelik ikonu (`Yasal Risk` / `Finans` / `Operasyon`), 1 satır net açıklama, sağda **`Tamamla →`** ve `⋯` menüsünde **`Ertele`** / **`Bu yapıda geçerli değil`**.
- [x] **Boş/Tamamlanmış durum:** *"Her şey güncel! Harika iş."* — gereksiz yer kaplamaz, ince tek satıra katlanır.

### 6.5. `OtomatikSurecTakvimKarti` (Periyodik Gelir/Gider & Süreler)
- [x] **Görünüm:** Kronolojik mini zaman çizelgesi (bugün → 7 → 15 → 30 → 60 gün).
- [x] **Türler:** Otomatik aidat üretimi, periyodik gider tahakkuku (değişken tutarlı fatura ise *"Gerçek tutarı gir"* etiketi), sözleşme/sigorta/muayene bitişi, yöneticilik/denetçilik görev dönemi bitişi.

### 6.6. `DekontIncelemeKarti` (Hızlı & Güvenli Onay)
- [x] **Masaüstü:** Solda zoomlanabilir dekont önizlemesi (PDF/PNG/JPEG/WEBP), sağda otomatik kontrol özeti (`Gönderen`, `Daire`, `Tutar`, `Açık Borç`, `Mükerrer Uyarısı`, `Hedef Cüzdan`).
- [x] **Mobil:** Üstte önizleme, altta akışkan bilgi ve **tek dokunuş `Onayla` / `Gerekçeyle Reddet`** (ret gerekçeleri hazır çip: *Okunaksız*, *Eksik tutar*, *Yanlış hesap*, *Mükerrer*).

### 6.7. `BankaEslestirmeKarti` (Akıllı Öneri)
- [x] `< 600 px` ekranda **tablo yerine kart/accordion** kullanılır; banka açıklaması, tarih, tutar ve sağda/altta **`Önerilen Eşleşme: Daire 7 (%94 güven)`** chip'i bulunur.
- [x] Tek dokunuş aksiyonlar: `Onayla`, `Farklı Daire/Gider Seç`, `Yok Say (Virman/Masraf)`.

### 6.8. `YapiKarti`, `BolumKarti`, `KisiKarti` ve `CuzdanKarti` (İlk Bakışta Okunan Taslaklar)

```text
YAPI KARTI
+-------------------------------------------------------------------+
|  Güneş Sitesi (Site)         [Geçici Bütçe]  [Dönem: 45 gün]      |
|  3 Blok • 50 Bölüm • Tahsilat: %78                                |
|  Kasa+Banka: 284.500,00 ₺        Açık Talep: 2    Dekont: 3       |
+-------------------------------------------------------------------+
  *(Harici yönetilen alt bloksa [Harici Yönetim] rozeti gösterilir;
    site yöneticisinde sakin/bakiye içi değil blok cari özeti yer alır.)*

BÖLÜM KARTI
+-------------------------------------------------------------------+
|  A Blok - Daire 4            [Kiracılı]  [Gecikmiş]               |
|  Kiracı: Ahmet Y. • Malik: Ayşe K.                                |
|  Açık Borç: 1.500,00 ₺ (2 kalem)          [Detay >]  [Tahsil Et]  |
+-------------------------------------------------------------------+

KİŞİ KARTI
+-------------------------------------------------------------------+
|  [AY]  Ahmet Yılmaz          [Kayıtlı]                            |
|  0505 555 44 55 • Kiracı (A Blok - Daire 4)                       |
|  Açık Sorumluluk: 1.500,00 ₺              [Ara]  [WhatsApp]  [>]  |
+-------------------------------------------------------------------+

CÜZDAN KARTI  (Teknik genel_* cüzdanları GİZLİDİR)
+-------------------------------------------------------------------+
|  Ziraat İşletme Hesabı       [Banka]          TR** **** **** 4512 |
|  Canlı Bakiye: 260.000,00 ₺                   Son hareket: Bugün  |
|  [IBAN Kopyala]  [Aktarım Yap]  [Hareketler >]                    |
+-------------------------------------------------------------------+
```
- [x] **`YapiKarti`:** Yapı adı, tip (`Site`/`Apartman`/`Blok`), en fazla 2 kritik rozet (`Harici Yönetim` / `Geçici Bütçe` / `Proje Eksik` / `Süresi Doldu` / `N Gün`), kompakt `_StatBadge` sayıları (`bölüm`, `açık talep`, `bekleyen dekont`, `tahsilat %`) ve `Kasa+Banka`.
- [x] **`BolumKarti`:** Bölüm etiketi (`A Blok - Daire 4`), sorumlu kişi(ler) (malik/kiracı ayrı net etiket), `Boş` / `Kiracılı` / `Hisseli` / `İcrada` / `Gecikmiş` rozeti ve açık bakiye (`tabular-nums`).
- [x] **`KisiKarti`:** Baş harf avatarı, ad soyad, formatlı telefon (**`0505 555 44 55`**), aktif rol çipleri, davet durumu (`Kayıtlı` / `Davet Bekliyor` / `Davetsiz`) ve varsa açık bakiye/sorumluluk özeti.
- [x] **`CuzdanKarti`:** Cüzdan adı, tür (`Banka`/`Nakit`/`Fon`), maskeli/kopyalanabilir IBAN, canlı bakiye (`tabular-nums`), son hareket tarihi ve hızlı aksiyonlar (`IBAN Kopyala`, `Aktarım Yap`, `Hareketler`). *(Teknik `genel_*` cüzdanları gizli.)*

### 6.9. Operasyon, Hukuk, Kurul ve Denetim Kartları
- [x] **`TalepKarti`:** Kategori ikonu, aciliyet şeridi (`Acil`/`Normal`), başlık, konum (`B Blok Lobi`), durum (`Alındı → İşlemde → Çözüldü`), fotoğraf sayısı, atanan kişi/tedarikçi.
- [x] **`DavaKarti`:** Borçlu/daire, aşama stepper'ı (`İhtar → İcra → Tebliğ → İtiraz → Tahsilat/Kapalı`), toplam takip tutarı, sorumlu avukat, *"İcra Emri PDF"*.
- [x] **`GenelKurulKarti`:** Tarih/saat (1. ve 2. toplantı), hazirun yeter sayı barı (`%62 / %50+1`), vekalet sayısı ve karar sayısı.
- [x] **`DenetimFarkKarti`:** Tarih, aktör (maskeli/rol), işlem tipi (`Ters Kayıt`, `Faiz İndirimi`, `kendiIslemiMi`), **`Eski Değer → Yeni Değer`** sade fark satırı, doğrudan **`Şerh Ekle`** aksiyonu.

### 6.10. Detay Ekranları İçerik Envanteri (Her Varlığın İçinde Neler Görünür?)
- [x] **Yapı Detay Ekranı (`/yapi/:id`):** Üstte `YapiKarti` özeti + `Kasadaki Gerçek Para` + tahsilat oranı; alt sekmelerde: bloklar/bölümler (harici bloklar rozetli ve izole), aktif görevliler (`yönetici`, `denetçi`, `temsilci`, `personel`, `tedarikçi`, `avukat`), finansal özet ve bütçe sapması, proaktif eksik rehberi, resmi bilgiler (vergi no, SGK, yönetim planı, banka/IBAN), yaklaşan sözleşme/dönem/muayene tarihleri, belgeler ve hızlı aksiyonlar (`Kurulum`, `Davetler`, `Ayarlar`, `Duyuru`).
- [x] **Bölüm Detay Ekranı (`/yapi/:id/bolum/:bolumId`):** Bölüm kimliği (tip, kat, brüt/net m², arsa payı, yönetim planı muafiyetleri), eklentiler (otopark, depo, şarj soketi, sayaç no), aktif ve geçmiş sakinler (malik/hissedar/kiracı/hane halkı, varsayılan borç sorumlusu, tarih aralıkları), açık/kısmi/kapalı tahakkuk ve tahsilat geçmişi, avans bakiyesi, bağlı talepler ve icra/dava durumu, tek tık `Sakin Ekle`, `Tahakkuk/Tahsilat`, `Ekstre PDF`, `WhatsApp Hatırlatma` ve `Borcu Yoktur` çıktısı.
- [x] **Kişi Detay Ekranı (`/kisi/:kisiId`):** Kimlik ve iletişim (ad soyad, `0505 555 44 55`, e-posta, adres, iletişim/İYS tercihleri, yalnızca yetkili rolde ve denetim izli TCKN/IBAN), davet ve hesap durumu (`Kayıtlı` / `Davet Bekliyor` / `Davetsiz`), bağlı olduğu tüm yapı/blok/bölüm ve aktif/geçmiş roller (eski görev dönemleri dahil), toplam açık sorumluluk/cari özeti (tedarikçi/avukat için cari hareketler), bağlı talepler ve davalar, acil durum kişisi/plakalar ve hızlı aksiyonlar (`Düzenle`, `Davet Gönder`, `Rol Ata/Bitir`).
- [x] **Cüzdan Detay Ekranı (`/yapi/:id/cuzdanlar/:cuzdanId`):** Canlı bakiye, cüzdan türü (`Banka`/`Nakit`/`Fon`), IBAN (kopyala), bağlı dönem başı/giriş/çıkış özeti, kronolojik tüm para hareketleri (`Tahsilat`/`Ödeme`/`Transfer`), banka ekstresi mutabakat durumu, ay sonu sayım/mutabakat notu ve hızlı aksiyonlar (`Para Girişi`, `Gider Öde`, `Hesaplar Arası Aktarım`).
- [x] **Finans Özeti (`/yapi/:id/finans`):** `BakiyeHeroKarti` (`Nakit + Banka`, `genel_*` gizli), bu ay tahsilat oranı, bütçe vs gerçekleşen barları, 3 aylık nakit akışı tahmini, alacak yaşlandırma şeridi (`1–30 / 31–60 / 61–90 / 90+`), son `açık/kısmi/kapalı` tahakkuklar ve tahsilatlar, bekleyen dekont ve eşleşmemiş banka hareketi kısayolları, hızlı aksiyonlar (`Gider Kaydet ve Öde`, `Gelir Kaydet ve Tahsil Et`, `Tahsilat Ekle`, `Toplu Aidat`).
- [x] **Tahakkuk Detay Ekranı (`/yapi/:id/tahakkuklar/:tahakkukId`):** Durum (`Açık` / `Kısmi` / `Kapalı`), sorumlu kişi/bölüm, dağıtım kuralı ve kalem kırılımı (anapara, gecikme faizi, temerrüt faizi), dayanak işletme projesi/karar/talep, bağlı tüm ödeme/tahsilatlar, varsa icra/dava bağlantısı, ters kayıt/düzeltme tarihçesi ve aksiyonlar (`Tahsil Et/Öde`, `Faiz İndirimi`, `Kıstelyevm`, `Düzelt / Geri Al`, `WhatsApp Hatırlatma`).
- [x] **Tahsilat Detay Ekranı (`/yapi/:id/tahsilatlar/:tahsilatId`):** Ödeme tutarı, tarih (`GG.AA.YYYY`), yöntem (`Nakit`/`Havale`/`POS`/`Mahsup`), hedef cüzdan, ödeyen kişi ve makbuz no, kapatılan tahakkukların kuruş kırılımı (anapara + faiz + temerrüt + avansa aktarılan), dekont önizleme (`15 dk` signed URL), `kendiIslemiMi` / `orgYoneticiMudahalesi` şeffaflık bilgisi, denetim fark geçmişi ve aksiyonlar (`Makbuz PDF`, `Düzelt / Geri Al`).

---

## 7. Form, Dialog, Alt Sheet ve Toplu İşlem Deneyimi

- [x] **Nerede Dialog, Nerede Tam Ekran?**
  - [x] *1–4 alanlı hızlı aksiyonlar* (tahsilat ekle, şerh ekle, ret gerekçesi, ziyaretçi çıkışı) → **Mobilde Alt Sheet, Masaüstünde Modal Dialog**.
  - [x] *Çok adımlı/kritik akışlar* (kurulum, toplu borçlandırma, banka ekstresi içe aktarma, Excel onboarding, dönem kapanışı, devir-teslim) → **Tam Ekran / Adımlı Sayfa**.
- [x] **Tek Akış `"Gider Kaydet ve Öde"` / `"Gelir Kaydet ve Tahsil Et"`:** Varsayılan açık veya tek dokunuş anahtarla *"Hemen ödendi / tahsil edildi"*; seçiliyse cüzdan, ödeme tarihi ve fatura/fiş fotoğrafı aynı formda açılır.
- [x] **Canlı Dağıtım Önizlemesi:** Toplu aidat/sayaç dağıtımında `Kaydet`e basmadan önce: *"50 bölüm × ~1.000,00 TL = 50.000,00 TL (En Büyük Kalan farkı: +0,01 TL, 3 bölümde)"* özeti ve aranabilir bölüm listesi.
- [x] **Dry-Run Excel/CSV İçe Aktarma:** `1. Dosya Yükle` → `2. Sütun Eşleştir (6 Türk bankası hazır şablonu)` → `3. Hata/Mükerrer Önizlemesi` (yalnızca hatalı satırları filtreleme) → `4. Onayla ve Aktar`.
- [x] **Akıllı Girdi Standardı:** Telefonda `+90 ` hazır gelir, TCKN/IBAN/Vergi No anında doğrulanır, para girişinde binlik ayırıcı ve en fazla 2 ondalık desteklenir.
- [x] **Yumuşak `kararId` Akışı:** Hiçbir form `kararId` girilmedi diye kilitlenmez; **`Kaydet (Kararsız)`** ve ikincil **`Karar Bağla / + Hızlı Karar Ekle`** birlikte sunulur.
- [x] **Kilit & Çift Gönderim Koruması:** Her finansal gönderim butonu tıklandığında devre dışı kalır ve benzersiz `idempotencyKey` taşır; zayıf bağlantıda iki kez dokunulsa bile çift kayıt oluşmaz.

---

## 8. Grafikler, Göstergeler ve Özet Panelleri

Tüm grafikler sade, dokunmatik dostu, koyu mod uyumlu ve `Wrap` ile taşmasız olmalıdır (karmaşık 3B grafikler yasaktır):
- [x] **Tahsilat Oranı Halkası / İlerleme Çubuğu:** Bu ay tahsil edilen / toplam tahakkuk (`%78 — 39/50 bölüm`).
- [x] **Bütçe vs Gerçekleşen Yatay Barlar:** Kalem bazında planlanan vs harcanan; `%80` sarı, `%100+` turuncu/kırmızı.
- [x] **3 Aylık Nakit Akışı Tahmini:** Beklenen tahsilatlar vs yaklaşan periyodik gider/maaş/fatura yükümlülükleri (nakit sıkışmasını erken gösterir).
- [x] **Alacak Yaşlandırma Şeridi:** `1–30 gün` | `31–60 gün` | `61–90 gün` | `90+ gün` (tıklanınca filtrelenmiş listeye iner).
- [x] **Çoklu Site Sağlık Matrisi (`organizasyonYoneticisi`):** Site başına renkli durum noktası, tahsilat %, açık acil talep ve kalan SMS/sözleşme günü.

---

## 9. Zorunlu Sistem Durumları (`loading`, `empty`, `error`, `offline`, `partialSuccess`)

| Durum | Görsel & Davranış Kuralı |
|---|---|
| **`loading`** | İçerik yerleşimiyle aynı boyutta **iskelet (skeleton)**; zıplayan ekran veya ortada sonsuz spinner yok. |
| **`empty`** | Kısa açıklama + tek birincil aksiyon (ör. *"Henüz açık talebiniz yok"* + **`+ Yeni Talep Aç`**). |
| **`error`** | Teknik kod yerine anlaşılır Türkçe neden + **`Yeniden Dene`** + gerekirse **`Desteğe Bildir`**. |
| **`partialSuccess`** | Toplu işlemlerde özet banner (`46 başarılı, 4 hatalı`) + yalnızca hatalı satırları indirme/düzeltme aksiyonu. |
| **`offline` / Zayıf Sinyal** | Üstte ince sabit sarı/gri bant: *"Çevrimdışısınız — saha kayıtları geçici korunuyor"* (finansal mutasyonlar kilitlenir, talep/sayaç taslağı kaybolmaz). |
| **Bakım / Güncelleme / 403 / 404** | Tam ekran sade yönlendirme; `/guncelleme-gerekli` kapatılamaz, `/bakim` yalnızca `sistemYoneticisi`ne baypaslıdır. |

---

## 10. Kullanım Senaryosu (`09-use-cases.md`) ↔ Arayüz Eşleşme Matrisi

| `09-use-cases.md` Bölümü | Ana Ekran / Giriş Noktası | Kritik Widget / Desen |
|---|---|---|
| **1. Yeni Yönetici Kaydı & Davet** | `/giris`, `/kayit`, `/davet-sahiplen` | Kapalı giriş kartı, KVKK kilidi, `Dark Mode`, davet/öneri yönlendirmeleri |
| **2. Yönetici (Kurulum, Rehber, Otomasyon, Finans, Hukuk, Kurul)** | `/yapilar/yeni`, `/yapi/:id`, `/finans`, `/odeme-bildirimleri`, `/banka-eslestirme`, `/operasyon`, `/raporlar` | `BakiyeHeroKarti`, `ProaktifRehberKarti`, `OtomatikSurecTakvimKarti`, `TahakkukKarti`, `DekontIncelemeKarti`, `BankaEslestirmeKarti`, `GenelKurulKarti` |
| **3. Harici Blok Yöneticisi** | `/yapi/:blokId` | `Harici Yönetim` izolasyon bandı, blok cari/iç tahakkuk özeti |
| **4. Eski Yönetici** | `/yapi/:id` (arşiv), `/devir-teslim` | Salt-okunur dönem bandı, devir-teslim onay/itiraz kartı, maskeli denetim izi |
| **5. Profesyonel Firma (`orgYon.`)** | `/org/:orgId/panel` | Portföy KPI şeridi, site sağlık matrisi, ekip/abonelik/SMS kartları |
| **6. Sistem Yöneticisi** | `/sistem/*` | Trafik ışığı sağlık paneli, mutabakat/DLQ listesi, **break-glass** geri sayım bandı |
| **7. Bağımsız Denetçi (`denetci`)** | `/yapi/:id/ozet-rapor`, `/denetim-kayitlari` | KMK m. 41 bilgi bandı, `cooling-off` uyarısı, `DenetimFarkKarti`, şerh butonu |
| **8. Blok Temsilcisi (`temsilci`)** | `/yapi/:id/ozet-rapor`, `/talepler` | Blok özet bütçesi, ortak alan talepleri, yönetime not kartı |
| **9–10. Kat Maliki & Kiracı** | `/sakin/bakiye`, `/sakin/odeme`, `/sakin/*` | Tek rakam ödeme hero kartı, *"Detayı Göster"*, kiracılı gecikme özeti, dekont yükleyici |
| **11–12. Ayrılan Malik / Kiracı** | `/sakin/bakiye` (arşiv modu) | Eski dönem bakiye özeti, *"Borcu Yoktur"* PDF, dayanak belge talebi |
| **13. Hane Halkı (`sakin`)** | `/sakin/duyurular`, `/sakin/talepler` | Finanssız sade 3 bloklu ekran (duyuru, talep, anket/rezervasyon) |
| **14. Personel (`teknik`/`temizlik`/`güvenlik`)** | `/yapi/:id/talepler`, `/yapi/:id/guvenlik` | Büyük dokunmalı görev kartları, `Plaka Sorgula` (audit notlu), tek tık `Çıkış Yap` |
| **15. Tedarikçi** | `/tedarikci` | İş emri kartları, bakım takvimi, `açık → kapalı` cari özeti |
| **16. Avukat** | `/avukat`, `/yapi/:id/davalar` | `DavaKarti` aşama stepper'ı, icra emri PDF, çift zincirli masraf/cari kartı |
| **17. Genel Kurul Vekili** | `/yapi/:id/genel-kurul` | Süreli erişim rozeti, gündem & oy kullanma kartları |
| **18. Dış Taraflar & Resmi Denetim** | QR doğrulamalı PDF / `/belgeler` | Standart `Outfit` + `TL` + `Sayfa X / Y` + `Europe/Istanbul` + QR doğrulama |
| **19. Çoklu Rol & Kriz Senaryoları** | Üst bağlam değiştirici, `/hesap/guvenlik`, tüm ekranlar | `kendiIslemiMi` rozeti, `offline` bant, `tumCihazlardanCikisYap`, `2.0x` yazı ölçeği |

---

## 11. Arayüz Anti-Pattern ve Kalite Kontrol Listesi

Yeni bir ekran veya bileşen geliştirilirken şu hatalar **kesinlikle** yapılmaz:
- [x] Sabit `maxHeight`, sabit piksel genişliği veya `< 600 px` ekranda yatay kaydırmalı dev tablo kullanmak.
- [x] Bir ekranda birden fazla yarışan birincil (`FilledButton`) aksiyon koymak.
- [x] Teknik `genel_*` cüzdanlarını herhangi bir liste, kasa toplamı, form veya PDF'de göstermek.
- [x] Onaysız/bekleyen finansal işlemde bakiyeyi sunucu yanıtı gelmeden iyimser olarak güncellemek.
- [x] Kullanıcının yetkisi olmayan modüllerin menü öğelerini kilitli/gri olarak kalabalık şekilde göstermek.
- [x] Bir karta 3–4'ten fazla durum rozeti doldurup ana tutar ve aksiyonu boğmak.
- [x] `catch (_)` veya ham teknik hata kodu (`PGRST116`, `23505`, `500`) ile kullanıcıyı çıkmaza bırakmak.
- [x] Koyu modda (`dark mode`) sert beyaz arka plan veya düşük kontrastlı gri metin (`< 4.5:1`) bırakmak.
- [x] Finansal kartlarda `Tahakkuk (açık / kısmi / kapalı)` durumunu belirsiz bırakıp sadece *"Ödendi"* / *"Bekliyor"* gibi kopuk etiketler kullanmak.
- [x] `kararId` eksikliğini sert kilitleme (`submit disabled`) sebebi yapmak.
- [x] Yeni yöneticiden kurulumda 30+ alanı tek uzun formda isteyip kullanıcıyı kaçırmak (veya kritik alanları tamamen atlayıp rehbersiz bırakmak).
