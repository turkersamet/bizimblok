# Bizim Blok — Uçtan Uca MVP Uygulama Yol Haritası

> **Yöntem:** Tüm fazlarda *"önce tüm UI'ı mock veriyle çiz"* yerine **hafif iskelet/tema → veritabanı → RLS/RPC → test → ekran** şeklinde **dikey kesit (vertical slice)** sırası izlenir. Tüm şemalar Supabase PostgreSQL üzerinde ileriye uyumlu kurulur; modüller `sistem_ayarlar` feature flag bayraklarıyla kademeli açılır.

```mermaid
flowchart LR
  A["Aşama 0\nİskelet & Tema"] --> F1["Faz 1 (v1.0a)\nÇekirdek Canlı"]
  F1 --> F11["Faz 1.1 (v1.0a.1)\nTemel Dönem Geçişi"]
  F11 --> F2["Faz 2 (v1.0b)\nOtomasyon & Online POS"]
  F2 --> F3["Faz 3 (v1.0c)\nHukuk & Kurumsal"]
  F3 --> F4["Faz 4 (v1.1+)\nModüler Büyüme & SaaS"]
```

---

## Aşama 0 — Ortam, İskelet & Design System ✅ *(Tamamlandı — `staging`/`prod` ve AB bölgesi Faz 1.7 öncesi)*

1. **Ortam & Altyapı Kurulumu (`dev` / `staging` / `prod`)**
   - [x] `dev` Supabase (`cdyedygmrvjwonqojald`, `PostgreSQL >= 15`, `pg_cron`, `btree_gist`) ve Firebase (`bizimblok-37cc5`) projeleri bağlı; yerel Docker + `supabase` + `gitleaks` kurulu. *(`staging`/`prod` ve AB bölgesi eşleştirmesi Faz 1.7 öncesi tamamlanacak.)*
   - [x] Env/Secret şablon ayrımı: istemci (`APP_ENV`, `MIN_SUPPORTED_VERSION`, `SUPABASE_URL`, `SUPABASE_ANON_KEY`, `FIREBASE_PROJECT_ID`, `FIREBASE_REGION`, `SENTRY_DSN`) ve Supabase Vault (`supabase/.env.vault.example`).
   - [x] CI temeli: `gitleaks`, dependency audit, lint, formatter (`.github/workflows/ci.yml`, `.gitleaks.toml`).
2. **Design System & Çekirdek Yardımcılar ([06-ui-screens-ux.md](./06-ui-screens-ux.md))**
   - [x] `AppColors` (açık/koyu mod, WCAG AA ≥ 4.5:1 testli), `AppTheme` (Material 3), `Outfit` tipografi (`assets/fonts/`, `tabular-nums`), `4 px` spacing, radius (`14/12/999 px`) ve buton hiyerarşisi.
   - [x] Ortak yardımcı fonksiyonlar: `formatKurusTL` (`1.250,50 ₺`), `BigInt` aritmetik, `gunFarkiIstanbul` (`Europe/Istanbul`), Türkçe arama normalizasyonu (paylaşılan test vektörüyle), plaka normalizasyonu, TCKN/Vergi No/IBAN `MOD-97` doğrulayıcıları.
   - [x] Ortak UI kabuğu: `loading` (skeleton), `empty`, `error` (+ `Yeniden Dene`), `partialSuccess`, responsive navigasyon (`<600` alt bar, `600–1024` `NavigationRail`, `>1024` katlanabilir kenar menü) ve `go_router` (`refreshListenable` + guard).
   - [x] Standart `/v1/` API istemci zarfı (`X-App-Version` → `426 GUNCELLEME_GEREKLI` handling, `idempotencyKey` üretimi, hata kodu → Türkçe mesaj eşlemesi).

---

## Faz 1 — Çekirdek Canlı (`v1.0a`)

> **Hedef:** İlk canlıya çıkış, temel aidat & kasa yönetimi, dekontlu ödeme bildirimi ve yasal çıktılar. (`faz2OtomasyonAktif = false`, `faz3HukukKurumsalAktif = false`.)

### 1.1 Veritabanı Çekirdeği & Güvenlik (`supabase/migrations/0001_core_schema.sql`) ✅ *(Tamamlandı — Yerel + Bulut `dev`)*
- [x] Bağımlılık sırasına göre 39 çekirdek tablo + `0001`–`0004` migration'ları bulut Supabase `dev`'e push edildi.
- [x] JWT köprü ve yardımcı fonksiyonlar (`SECURITY DEFINER SET search_path = public`): `app_auth_uid()`, `app_kisi_id()`, `app_is_sistem_yoneticisi()`, `app_is_yapi_yonetici_aktif()`, `app_is_yapi_yonetici_donem()`, `app_is_yapi_yonetici_herhangi()`, `app_is_yapi_yonetici_veya_ust_yapi()`, `app_is_alt_blok_temsilci()`.
- [x] Trigger & güvenlik: `prevent_delete`, `prevent_update`, `prevent_mahsup_tahsilat_update`, `prevent_tahsilat_immutable_update`, `prevent_tahakkuk_immutable_update` (`COALESCE` NULL-safe fix), `mask_sensitive_fields(jsonb)` ve `sistem_ayarlar` Faz 1 seed'i.
- [x] Tüm 39 çekirdek tabloda `ENABLE ROW LEVEL SECURITY` + `SELECT` politikaları (istemci yazma kapalı).
- [x] **Test:** `pgTAP` ile append-only, doğrudan yazma reddi, `kisi_ibanlari`/`kisi_hassas_veriler` izolasyonu, `mask_sensitive_fields` ve `CHECK` kısıtları doğrulandı (`43/43 PASS`).

### 1.2 Auth, Davet & 5 Dakikalık Hızlı Kurulum ✅ *(Canlı Auth & RPC Tamamlandı — Google/Apple/MFA/App Check sonra)*
- [x] **Backend:** Firebase Auth (E-posta/Şifre, Telefon OTP + `TR` bölge ayarı), `authStateChanges` oturum kalıcılığı, `jose` RS256 JWKS doğrulamalı tek girişli `rpc` Edge Function (`/functions/v1/rpc/{rpcAdi}` canlıda), `hizliKurulumTamamla` (`0002_hizli_kurulum.sql`).
- [x] **Ekranlar:** `/giris`, `/kayit`, `/sifre-sifirla`, `/baslangic`, `/davet-sahiplen` (`#code=` fragment), `/yapilar`, `/yapilar/yeni`, `/yapi/:id/kurulum`, `/hata/403`, `/hata/404`, `/bakim`, `/guncelleme-gerekli`.
- [x] **Çıktı:** Kullanıcı canlı giriş yapıp 5 dakikada yapısını, 1 yıllık eşit dağıtımlı `IsletmeProjesi`, `genel` + 1 `banka`/`nakit` cüzdanı ve aidat şablonunu gerçek Supabase veritabanında oluşturabiliyor.

### 1.3 Yapı, Bölüm, Kişi, İletişim & Davet ✅ *(Tamamlandı — `0003`–`0009` canlıda; `kisiBirlestir`/`rolSenkronizeEt` sonra)*
- [x] **Backend:** `yapiOlustur`, `bolumOlustur`, `bolumSakinEkle`, `bolumSakinleriListele` (`0004`), `yapiGorevliEkle` (`0009`: `temsilci`/`denetci`/`yonetici`/`personel`/`tedarikci`/`avukat`), `kisiOlustur`, `kisiOzetGetir` (eski yönetici maskeli; `yapiId` boşsa tüm yetkili yapıların birleşimi), `davetOlustur`, `davetDogrulaVeSahiplen`, `yapiAyarlariGuncelle`, `yapilarListele`, `altBloklarListele` (`harici_yonetim_mi` + `0007` RLS sıkılaştırması), `bolumlerListele`.
- [x] **Ekranlar & Widget'lar:** `YapiKarti` (`Harici Yönetim` rozeti dahil), `BolumKarti`, `KisiKarti` (`0505 555 44 55` formatı), `/yapi/:id` (canlı + hiyerarşik başlık + `Temsilci/Denetçi/Görevli Ekle`), `/yapi/:id/bolum/:bolumId` (canlı + `Sakin Ekle` alt sheet/FAB + `+90 ` önek), `/yapi/:id/davetler`, `/yapi/:id/ayarlar`, `/kisiler` (tüm yapılar veya seçili yapı), `/kisi/:kisiId`.

### 1.4 Tekil İşletme Projesi, Cüzdan & Çekirdek Finans ✅ *(Temel Canlı Akış Tamamlandı — `0008_finans_cekirdegi.sql`)*
- [x] **Backend:** `cuzdanOlustur`, `tahakkukOlustur`, `giderKaydetVeOde`, `gelirKaydetVeTahsilEt`, `tahsilatOlustur` (Faz 1: `tutarKurus > guncelBakiyeKurus` → `422 AVANS_DEVRE_DISI`), `tersKayitOlustur`, `finansOzetGetir` (`genel` cüzdanları gizli). *(Toplu borçlandırma & işletme projesi düzenleme formları Faz 1.5+ ile genişletilecek.)*
- [x] **Ekranlar & Dialoglar:** `TahakkukKarti`, `TahsilatKarti`, `CuzdanKarti`, `/yapi/:id/finans` (**Kasadaki Gerçek Para**, tek akış **"Gider Kaydet ve Öde"** / **"Gelir Kaydet ve Tahsil Et"**, tek **"Düzelt / Geri Al"** ters kayıt dialogu).
- [x] **Sade UX:** Türkçe etiket sözlüğü, `genel_*` cüzdanları UI/raporda gizli, `faz2OtomasyonAktif == false` iken faiz/avans alanları formlarda gizli; Flutter testleri yeşil (`2.0x` yazı ölçeğinde sıfır taşma).

### 1.5 Sakin Portalı, Dekontlu Ödeme & WhatsApp Hatırlatma ✅ *(Tamamlandı — `0010_odeme_bildirimleri.sql` & Firebase Storage)*
- [x] **Backend:** `odemeBildirimiOlustur` (yalnızca tutar + dekont yolu; cüzdan/borç dağılımı sunucuda + magic-byte doğrulama), `odemeBildirimiOnayla`, `odemeBildirimleriListele`, `dekontUrlGetir` (ilk 16 bayt `PDF/PNG/JPEG/WEBP` kontrolü + `15 dk` GCS V4 signed URL; `FIREBASE_SERVICE_ACCOUNT_JSON` secret'ı tanımlı). *(Firebase Console'da `storage.rules` yayını doğrulanmalıdır.)*
- [x] **Ekranlar & Servisler:** `DekontValidator`/`DekontUploadService` (`file_picker` + `firebase_storage`, max `5 MB`), `storage.rules` (doğrudan okuma kapalı), `/sakin/bakiye`, `/yapi/:id/odeme-bildirimleri` (dekont yükleme + `"Dekontu Gör"`), `OdemeBildirimiKarti`, WhatsApp paylaşım metni (`wa.me`); Flutter testleri yeşil (`2.0x` yazı ölçeğinde sıfır taşma).

### 1.6 Operasyon, Yasal Çıktılar, Denetim & KVKK Temel ✅ *(Tamamlandı — `0013`, `0014`, `0034`, `0035`)*
- [x] **Backend (`0013`–`0014`, `0034`–`0035` + `rpc`):** `profilGetir`, `profilGuncelle`, `kararOlustur`/`kararlarListele`, `duyuruOlustur`/`duyurularListele`, `belgeOlustur`/`belgelerListele`, `talepOlustur`/`talepDurumGuncelle`/`taleplerListele`, `denetimKayitlariListele`, `yasalRaporOlustur` (`kmkIsletmeDefteri`, `bolumEkstresi`, `donemOzeti`; Formula Injection korumalı CSV + `dogrulamaKodu`), `asenkronRaporTalepEt`, `raporIsleriIsleCron`, `cihazKaydet`, `tumCihazlardanCikisYap`, `kvkkVeriDisaAktar` (`24 sa` rate-limit), `kvkkVeriSilmeIsle` (hukuki saklama kontrolü), `kvkkTalepleriListele`.
- [x] **Ekranlar:** `/hesap/profil` (`Destek & Yardım` bağlantısı dahil), `/hesap/guvenlik`, `/hesap/kvkk`, `/destek`, `/yasal/:sayfa` (`YasalMetinPage`), `/yapi/:id/operasyon`, `/yapi/:id/denetim-kayitlari`, `/yapi/:id/raporlar` (**`Asenkron Kuyruğa Al (>500 satır)`** + **`Kuyruğu İşle`**).

### 1.7 Faz 1 Kabul & Çıkış Kapısı 🚧 *(Otomasyon, Güvenlik & PDF/QR Kapıları Yeşil — Yerel `pgTAP` & AB `staging`/`prod` bekliyor)*
- [x] `gitleaks git .` (`no leaks found`), `dart format --set-exit-if-changed`, `flutter analyze --fatal-infos` (`0` bulgu), `flutter test` (`47/47` yeşil: `BigInt`, `Largest Remainder`, `DekontValidator`, `YasalPdfService` `%PDF` + `Outfit` + `İcra Emri PDF` + QR, `SayacCsvParser`, `textScaleFactor: 2.0`, WCAG AA).
- [x] `sistem_ayarlar` seed doğrulandı (`faz2OtomasyonAktif`, `faz3HukukKurumsalAktif`, `sayacAktif`, `genelKurulAktif` → `false`) ve `kmkIsletmeDefteri` / `bolumEkstresi` / `donemOzeti` için standart şablonlu **ikili PDF + QR** (`Outfit` font, vergi no, `Europe/Istanbul` tarih, `Sayfa X / Y`, `dogrulamaKodu`) eklendi.
- [ ] Yerel `supabase start` sonrası `supabase test db` (`0007_harici_blok_izolasyonu_test.sql` dahil) ve `staging`/`prod` AB bölgesi (`eu-central-1` / `europe-west3`) kurulumu.

---

## Faz 1.1 — Temel Dönem Geçişi (`v1.0a.1` — İlk 12 Ay Dolmadan) ✅ *(Canlı — `0015_faz1_1_donem_gecisi.sql`)*

- [x] **Kapsam:** Sade `donemKapatVeArsivle` (Geçici bütçe ve tam devir-teslim hariç): `1) butceler → eski_butceler` → `2) eski isletme_projeleri.aktif_mi = false` → `3) yeni 1 yıllık proje aktif_mi = true` → `4) butceler yeni dönem` → `5) denetim_kayitlari`.
- [x] **UX:** `/yapi/:id/raporlar` üzerinde tek kart (`Dönemi Kapat ve Arşivle`); açık tahakkuk varsa uyarı onay dialogu açılır (`uyariOnayMi`).
- **Kabul:** İlk dönem bitişinde `DONEM_KAPATILMADI` kilidinin kullanıcıları bloke etmeden temiz devir yapması.

---

## Faz 2 — Otomasyon & Online Tahsilat (`v1.0b`, `faz2OtomasyonAktif`)

### 2.1 Periyodik Tahakkuk Motoru & Temel `pg_cron` ✅ *(Tamamlandı — `0016` & `0017` canlıda)*
- [x] Tablolar: `periyodik_tahakkuk_sablonlari`, `periyodik_uretim_log` (RLS deny-all).
- [x] RPC & Cron: `periyodikSablonKaydet`, `periyodikSablonlarListele`, `periyodikEkUret` (Largest Remainder + idempotent), `periyodikTahakkukUretCron` (`01:30 TRT`), `davetSureDolumCron` (saatlik), `idempotencyKeysTemizleCron` (`03:00 TRT`), `raporDosyaTemizleCron` (`03:30 TRT`), `retentionTemizleCron` (Pazar `04:00 TRT`).
- [x] Ekran: `/yapi/:id/periyodik-sablonlar`.

### 2.2 Gece Faiz, Temerrüt & Mutabakat Motoru ✅ *(Tamamlandı — Backend, Cron & UI)*
- [x] Tablolar: `mutabakat_uyarilari` (RLS aktif).
- [x] Cron & RPC: `app_gece_faiz_hesapla_cron` (`00:00 TRT`, `HALF_UP`, `LIMIT 500`, `faz2OtomasyonAktif` korumalı, `pg_advisory_lock`), `app_finansal_mutabakat_kontrol_cron` (`00:45 TRT`, `pg_advisory_lock`), `mutabakatUyarilariListele`, `cronLogListele`.
- [x] Ekran: `/sistem/mutabakat-uyarilari`, `/sistem/cron-log` (`SistemIzlemePage`).

### 2.3 Avans Havuzu & Cüzdan/Fon Transferleri ✅ *(Tamamlandı — Backend & UI)*
- [x] Tablolar: `avans_bakiyeleri`, `avans_hareketleri`, `cuzdan_transferleri` (RLS aktif).
- [x] RPC: `cuzdanTransferOlustur` (`ORDER BY id FOR UPDATE` deadlock korumalı + idempotent), `avansMahsupUygula`, `avansIadeEt`, `avansBakiyeleriListele`, `cuzdanTransferleriListele`.
- [x] Ekran: `/yapi/:id/avans-havuzu` (`AvansTransferPage`, sol menüde **`Transfer`**) ve transfer/iade dialogları.

### 2.4 Banka Ekstresi İçe Aktarma & Akıllı Eşleştirme ✅ *(Tamamlandı — Backend, UI & Test)*
- [x] Tablolar: `banka_hareketleri` (`UNIQUE satir_hash`), `banka_ekstre_sablonlari` (6 hazır Türk bankası şablonu seed).
- [x] RPC: `bankaEkstresiIceAktar` (idempotent + Formula Injection nötralizasyonu), `bankaEslestirmeOnayla`, `bankaHareketiYokSay`, `bankaHareketleriListele`, `bankaSablonlariListele`.
- [x] Ekran & Test: `/yapi/:id/banka-eslestirme` (`BankaEslestirmePage`, sol menüde **`Banka`**) ve `faz2_4_banka_test.dart` (`2.0x` taşmasız).

### 2.5 Sanal POS (6493) & İade / Chargeback 🚧 *(Altyapı & Ayar UI Canlı — Canlı Sağlayıcı Anahtarı Bekliyor)*
- [x] Tablolar: `yapi_pos_yapilandirmalari`, `odeme_niyetleri`, `odeme_iade_hareketleri` (RLS aktif).
- [x] RPC: `yapiPosGetir`, `yapiPosYapilandir` (`posConfigChange` audit), `sanalPosOdemeBaslat` (`AKTIF_ODEME_VAR` korumalı), `odemeNiyetleriListele`.
- [x] Ekran: `/yapi/:id/ayarlar/sanal-pos` (`SanalPosAyarPage`, `YapiAyarlarPage` içinden erişilir).
- [ ] Harici sağlayıcı aşaması: `POST /v1/webhooks/sanal-pos/{saglayici}` (`HMAC-SHA256`), `odemeNiyetiDurumKontrolCron`, Safari 3DS sandbox testi.

### 2.6 SMS / E-posta Bildirim Kuyruğu & İYS ✅ *(Altyapı, Kuyruk İşleyici, Webhook & İYS/Sender ID UI Hazır — `0023` & `0035`)*
- [x] Tablolar: `organizasyon_sms_bakiyeleri`, `sms_kontor_hareketleri`, `bildirim_supresyon_listesi`, `bildirim_saglayici_ayarlari` (RLS aktif).
- [x] RPC & Cron: `bildirimKuyruguListele`, `bildirimYenidenDene` (`bildirimRetry` audit), `smsKontorYukle`, `bildirimKuyruguIsle` (`app_bildirim_kuyrugu_isle_cron` — 2 dk cron), `bildirimWebhookIsle` (`hardBounce`/`complaint`/`iysRed`), `iysSenderAyarKaydet`, `iysSenderAyarGetir`.
- [x] Ekran: `/sistem/bildirim-kuyrugu`, `/sistem/dlq` (`BildirimKuyruguPage` — **`Kuyruğu İşle`**, **`İYS / Sender ID`**, **`Bounce / Şikayet`**). *(Canlı sağlayıcı API anahtarı girildiğinde dış gönderime hazırdır.)*

---

## Faz 3 — Hukuk, Gelişmiş Düzeltme & Kurumsal (`v1.0c`, `faz3HukukKurumsalAktif`)

### 3.1 Kontrollü Düzeltme, Kronolojik Replay & Kıstelyevm ✅ *(Tamamlandı — `0024` & `0025`, Backend & UI)*
- [x] RPC & UI: `faizIndirimiUygula` (`FinansOzetPage` → **`Faiz İndirimi`**), `kistelyevmDuzelt` (sabit `30 gün`, **`Kıstelyevm`**), `tahsilatDuzelt` (`>50` olayda `409 REPLAY_LIMIT_ASILDI`, **`Düzelt`**), `mutabakatCozulduIsaretle` (`SistemIzlemePage` → **`Çözüldü İşaretle`**).

### 3.2 Dava, İcra & Avukat Portalı ✅ *(Tamamlandı — `0026` & `0035`)*
- [x] Tablo & RPC: `dava_masraflari`, `davalarListele`, `davaAcVeTahakkukBagla`, `davaDurumGuncelle` (terminal kapanışta faiz durur), `avukatDavaOneriKararVer`, `davaMasrafEkle`, `davaMasrafKararVer`, `davaMasraflariListele`.
- [x] Ekran & PDF: `/yapi/:id/davalar` (`DavalarPage` — **`Öneriyi Onayla/Reddet`**, **`Masraflar`**, **`İcra Emri PDF`** via `YasalPdfService.buildIcraOdemeEmriPdf`) ve `/avukat`.

### 3.3 Tam Dönem Kapanışı & Devir-Teslim ✅ *(Tamamlandı — `0027_faz3_3_devir_teslim.sql`, Backend & UI)*
- [x] Tablo: `devir_teslim_tutanaklari` (RLS aktif, `genel` cüzdanları hariç snapshot).
- [x] RPC: `devirTeslimListele`, `devirTeslimOlustur`, `devirTeslimOnayla`, `devirTeslimItirazEt` (`devirTeslim` audit).
- [x] Ekran: `/yapi/:id/devir-teslim` (`DevirTeslimPage`, **`Raporlar`** ekranındaki `Dönem Geçişi` kartından erişilir).

### 3.4 Bağımsız Denetçi, Blok Temsilcisi & Tedarikçi Portalları ✅ *(Temel Canlı Akış Tamamlandı — `0028`)*
- [x] Tablo: `denetim_serhleri` (RLS aktif).
- [x] RPC: `denetciOzetGetir` (bireysel borç ve `genel` cüzdanları gizli), `denetimSerhiEkle`, `denetimSerhleriListele`, `tedarikciIsleriListele`.
- [x] Ekran: `/yapi/:id/ozet-rapor` (`OzetRaporPage`), `/tedarikci` (`TedarikciPortalPage`).

### 3.5 Toplu Veri Aktarımı ✅ *(Tamamlandı — `0029_faz3_5_onboarding_import.sql`, Backend & UI)*
- [x] RPC & Ekran: `onboardingIceAktar` (dry-run hata raporu + idempotent bölüm ekleme), `/onboarding-import` (`OnboardingImportPage`, **`Yapı Ayarları`** ekranından erişilir).

---

## Faz 4 — Modüler Büyüme (`v1.1+`) ✅ *(Tüm Ana Modüller & SaaS Paneli Canlı — `0030`–`0034`)*

1. **Sayaç Okuma (`sayacAktif`):** [x] `sayac_dagitim_donemleri`, `sayacDonemiOlustur`, `sayacDonemleriListele`, `sayacOzetGetir`, **`sayacCsvDagit` (`0035`, Largest Remainder)**, `SayacCsvParser`, `/yapi/:id/sayac-okuma` (`SayacOkumaPage` — **`CSV Dağıt`**).
2. **Genel Kurul, Vekalet & Anket (`genelKurulAktif`, `anketAktif`):** [x] `genel_kurullar`, `anketler`, `anket_oylari`, `genelKurulOlustur`, `genelKurullarListele`, `genelKurulOzetGetir`, `anketOlustur`, `anketlerListele`, `anketOyVer`, `/yapi/:id/genel-kurul` (`GenelKurulPage`), `/yapi/:id/anketler` (`AnketlerPage`).
3. **Güvenlik, Plaka & Rezervasyon (`guvenlikAktif`, `rezervasyonAktif`):** [x] `guvenlik_kayitlari`, `ortak_alan_rezervasyonlari`, `guvenlikKaydiOlustur`, `guvenlikKayitlariListele`, `guvenlikCikisYap`, `plakaSorgula` (`limit 5` + `plakaRead` audit), `rezervasyonOlustur`, `rezervasyonlarListele`, `rezervasyonKararVer`, `/yapi/:id/guvenlik`, `/yapi/:id/rezervasyon` (`RezervasyonPage`).
4. **SaaS Çoklu Organizasyon & Sistem Yönetimi (`saasOrgAktif`):** [x] `organizasyonlarListele`, `organizasyonOlustur`, `abonelikUzat`, `abonelikYenilemeTalepEt`, `smsKontorYukle` *(simülasyon UI)*, `/sistem/organizasyonlar`, `/org/:orgId/panel` (`OrganizasyonPanelPage`, **`Profil`** ekranından erişilir).
5. **Kişi Detayı, Ayrı Finans Detay Ekranları, Modüler Edge Function & `docs/` Senkronizasyonu (`0033`–`0035`):** [x] `kisiDetayGetir`, `kisiGuncelle`, `KisiDetayPage` (`/kisi/:kisiId`), `Boş Yapı Ekle` (`yapiOlustur`), `Sanal POS` simülasyon (`sanalPosOdemeBaslat`), `AppErrorReporter` (`0` `catch (_)`), ayrı ekranlar (`CuzdanlarListePage`, `CuzdanDetayPage`, `TahakkukDetayPage`, `TahsilatlarListePage`, `ButceYonetimPage`, `FiltreliTahakkukListPage`, `YasalMetinPage`), `supabase/functions/rpc/handlers/` modüler yapısı (`135` RPC), `pgTAP` (`0001`, `0002`, `0003`, `0007`, `0035`). *(Migration aralığı: `0001`–`0035`.)*

---

## Canlıya Çıkış Kapısı (Her Faz İçin Go / No-Go)

| Kriter | Hedef |
|---|---|
| Güvenlik & Mutabakat | `0` kritik/yüksek SAST/gitleaks bulgusu, `0` açık `mutabakat_uyarilari`, `0` DLQ |
| Test & Yük | Finansal `%100` yeşil, kapsam `≥ %85`; 1.000+ bölümde `topluBorclandirmaOlustur < 15 s`, `geceFaizHesaplaCron < 30 s`, `p95` okuma `< 500 ms` |
| DR & Runbook | `docs/runbooks/` (6 dosya hazır), `1` başarılı restore drill (`RPO ≤ 15 dk`, `RTO ≤ 2 sa`) |
| Sağlayıcı & Yasal (Faz 2 / Mağaza) | 1 Sanal POS + 1 SMS + 1 E-posta sandbox + 6493/İYS/sender ID + KVKK Md. 9 DPA + mağaza hesap silme videosu |
| Smoke Test & Rollback | `5 dk` içinde giriş → bakiye → test tahakkuk/tahsilat/ters kayıt → PDF → FCM; `5xx > %2` veya sapma `> 0` durumunda rollback / `bakimModu` |
