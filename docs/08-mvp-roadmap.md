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

## Aşama 0 — Ortam, İskelet & Design System

1. **Ortam & Altyapı Kurulumu (`dev` / `staging` / `prod`)**
   - Ayrı Supabase (`PostgreSQL >= 15`, `pg_cron`, `btree_gist`, Supavisor `transaction` pooling) ve Firebase projeleri (aynı AB bölgesi: `eu-central-1` / `europe-west3`).
   - Env/Secret ayrımı: istemci (`APP_ENV`, `MIN_SUPPORTED_VERSION`, `SUPABASE_URL`, `SUPABASE_ANON_KEY`, `FIREBASE_PROJECT_ID`, `FIREBASE_REGION`, `SENTRY_DSN`) ve Supabase Vault (`SUPABASE_SERVICE_ROLE_KEY`, `ALLOWED_ORIGINS`, `CRON_TARGET_BASE_URL`, `CRON_INTERNAL_SECRET`, sağlayıcı config'leri).
   - CI temeli: `gitleaks`, dependency audit, lint, formatter.
2. **Design System & Çekirdek Yardımcılar ([06-ui-screens-ux.md](./06-ui-screens-ux.md))**
   - `AppColors` (açık/koyu mod, WCAG AA ≥ 4.5:1), `AppTheme` (Material 3), `Outfit` tipografi skalası (`tabular-nums`), `4 px` spacing, radius (`14/12/999 px`) ve buton hiyerarşisi.
   - Ortak yardımcı fonksiyonlar: `formatKurusTL` (`1.250,50 ₺`), `BigInt` aritmetik, `gunFarkiIstanbul` (`Europe/Istanbul`), Türkçe arama normalizasyonu (paylaşılan test vektörüyle), plaka normalizasyonu, TCKN/Vergi No/IBAN `MOD-97` doğrulayıcıları.
   - Ortak UI kabuğu: `loading` (skeleton), `empty`, `error` (+ `Yeniden Dene`), `partialSuccess`, responsive navigasyon (`<600` alt bar, `600–1024` `NavigationRail`, `>1024` katlanabilir kenar menü) ve `go_router` temel route/guard yapısı.
   - Standart `/v1/` API istemci zarfı (`X-App-Version` → `426 GUNCELLEME_GEREKLI` handling, `idempotencyKey` üretimi, hata kodu → Türkçe mesaj eşlemesi).

---

## Faz 1 — Çekirdek Canlı (`v1.0a`)

> **Hedef:** İlk canlıya çıkış, temel aidat & kasa yönetimi, dekontlu ödeme bildirimi ve yasal çıktılar. (`faz2OtomasyonAktif = false`, `faz3HukukKurumsalAktif = false`.)

### 1.1 Veritabanı Çekirdeği & Güvenlik (`supabase/migrations/0001_core_schema.sql`)
- Bağımlılık sırasına göre çekirdek tablolar: `organizasyonlar` → `sistem_ayarlar` → `sistem_yoneticileri` → `kisiler` → `kisi_ibanlari` → `kisi_hassas_veriler` → `iletisimler` → `kisi_tanimlayicilar` → `kullanicilar` → `kullanici_cihazlari` → `yapilar` → `bolumler` → `gecmis_sakinler` → `kisi_davetler` (`yapi_id` dahil) → `kisi_roller` → `yapi_yetkileri` → `organizasyon_yetkileri` → `kisi_birlestirme_log` → `isletme_projeleri` → `butceler` → `alt_butceler` → `eski_butceler` → `cuzdanlar` → `periyodik_tahakkuk_sablonlari` → `davalar` → `kararlar` → `duyurular` → `belgeler` → `talepler` (`kategori`, `yanit_metni`, `yanit_tarihi`, `'yanitlandi'`) → `tahakkuklar` → `tahsilatlar` → `faiz_indirimleri` → `odeme_bildirimleri` → `bildirim_kuyrugu` → `rapor_isleri` → `denetim_kayitlari` → `idempotency_keys` → `kvkk_talepleri` → `cron_calisma_log`.
- JWT köprü ve yardımcı fonksiyonlar: `app_auth_uid()`, `app_kisi_id()`, `app_is_sistem_yoneticisi()`, `app_is_yapi_yonetici_aktif()`, `app_is_yapi_yonetici_donem()`, `app_is_yapi_yonetici_herhangi()`, `app_is_yapi_yonetici_veya_ust_yapi()`.
- Trigger & güvenlik: `prevent_delete`, `prevent_update`, `prevent_mahsup_tahsilat_update`, `prevent_tahsilat_immutable_update`, `prevent_tahakkuk_immutable_update`, `mask_sensitive_fields(jsonb)` ve `sistem_ayarlar` Faz 1 seed'i.
- Tüm çekirdek tablolarda `ENABLE ROW LEVEL SECURITY` + `SELECT` politikaları (istemci yazma kapalı).
- **Test:** `pgTAP` ile append-only, doğrudan yazma reddi, `kisi_ibanlari`/`kisi_hassas_veriler` izolasyonu, `mask_sensitive_fields` ve `CHECK` kısıtlarını doğrula.

### 1.2 Auth, Davet & 5 Dakikalık Hızlı Kurulum
- **Backend:** Firebase Auth (Telefon OTP, E-posta/Şifre, Google/Apple, MFA/TOTP), Custom Claim `kisiId`, `claimRefreshRequired` hydration, `App Check`, CORS, rate-limit, `hizliKurulumTamamla`.
- **Ekranlar:** `/giris`, `/kayit`, `/sifre-sifirla`, `/baslangic`, `/davet-sahiplen` (`#code=` fragment + `history.replaceState`), `/yapilar`, `/yapilar/yeni`, `/yapi/:id/kurulum`, `/hata/403`, `/hata/404`, `/bakim`, `/guncelleme-gerekli`.
- **Çıktı:** Yeni kullanıcı giriş yapıp 5 dakikada yapısını, 1 yıllık eşit dağıtımlı `IsletmeProjesi`, `genel` + 1 `banka` cüzdanı ve aidat şablonunu oluşturabilir.

### 1.3 Yapı, Bölüm, Kişi, İletişim & Davet
- **Backend:** `yapiOlustur`, `bolumOlustur`, `blokOlustur`, `kisiOlustur`, `kisiGuncelle`, `iletisimGuncelle`, `kisiOzetGetir` (eski yönetici maskeli), `davetOlustur`, `davetDogrulaVeSahiplen`, `kisiBirlestir` (internal), `rolSenkronizeEt`, `yapiAyarlariGuncelle`.
- **Ekranlar & Widget'lar:** `YapiKarti`, `BolumKarti`, `KisiKarti`, `/yapi/:id`, `/yapi/:id/bolum/:bolumId`, `/yapi/:id/davetler`, `/yapi/:id/ayarlar`, `/kisiler`, `/kisi/:kisiId`.

### 1.4 Tekil İşletme Projesi, Cüzdan & Çekirdek Finans
- **Backend:** `isletmeProjesiKaydet`, `isletmeProjesiKesinlestir`, `butceGuncelle`, `cuzdanOlustur`, `cuzdanGuncelle`, `acilisDevriOlustur`, `tahakkukOlustur`, `topluBorclandirmaOlustur` (`Largest Remainder`, `LIMIT 500` chunk), `giderKaydetVeOde`, `gelirKaydetVeTahsilEt`, `tahsilatOlustur` (Faz 1: `tutarKurus > guncelBakiyeKurus` → `422 AVANS_DEVRE_DISI`), `tersKayitOlustur`, `topluTersKayitOlustur`.
- **Ekranlar & Dialoglar:** `TahakkukKarti`, `TahsilatKarti`, `CuzdanKarti`, `/yapi/:id/finans`, `/yapi/:id/tahakkuklar/:id`, `/yapi/:id/tahsilatlar`, `/yapi/:id/tahsilatlar/:id`, `/yapi/:id/butce`, `/yapi/:id/beklenen`, `/yapi/:id/gecikmis-gelirler`, `/yapi/:id/gecikmis-giderler`, `/yapi/:id/cuzdanlar*`, `/yapi/:id/isletme-projeleri*`, canlı önizleme & tek `"Düzelt / Geri Al"` aksiyonu.
- **Sade UX:** Türkçe etiket sözlüğü, `genel_*` cüzdanları UI/raporda gizli, `faz2OtomasyonAktif == false` iken faiz/avans alanları formlarda gizli, `"Kaydet (Kararsız)"` + `"Karar Bağla"`.

### 1.5 Sakin Portalı, Dekontlu Ödeme & WhatsApp Hatırlatma
- **Backend:** `odemeBildirimiOlustur` (yalnızca tutar + dekont; cüzdan/borç dağılımı sunucuda), `odemeBildirimiOnayla`, Firebase Storage yükleme + magic-byte doğrulaması + `15 dk` signed URL.
- **Ekranlar:** `/sakin/bakiye` (tek net tutar + açılır *"Detayı Göster"*), `/sakin/odeme` (dekont sekmesi), `/yapi/:id/odeme-bildirimleri`, `OdemeBildirimiKarti`, `OdemeBildirimiIncelemeDialog`, WhatsApp paylaşım metni (`wa.me`).

### 1.6 Operasyon, Yasal Çıktılar, Denetim & KVKK Temel
- **Backend:** `kararOlustur`, `duyuruOlustur`, `belgeOlustur`, `talepOlustur`, `talepDurumGuncelle`, `yasalRaporOlustur` (`kmkIsletmeDefteri`, `bolumEkstresi`, `donemOzeti`; `>500 satır` asenkron `rapor_isleri`), `bildirimOkunduIsaretle`, `cihazKaydet`, `tumCihazlardanCikisYap`, `kvkkVeriSilmeIsle`, `kvkkVeriDisaAktar`.
- **Ekranlar:** `/yapi/:id/talepler*`, `/yapi/:id/kararlar*`, `/yapi/:id/duyurular*`, `/yapi/:id/belgeler`, `/yapi/:id/raporlar`, `/yapi/:id/raporlar/asenkron`, `/yapi/:id/denetim-kayitlari`, `/yapi/:id/kvkk`, `/yapi/:id/bildirimler` (sade özet), `/sakin/talepler`, `/sakin/duyurular`, `/sakin/kararlar`, `/sakin/belgeler`, `/hesap/profil`, `/hesap/ibanlar`, `/hesap/guvenlik`, `/hesap/kvkk-silme`, `/hesap/kvkk-disa-aktar`, `/bildirimler`, `/yasal/*`, `/destek`.

### 1.7 Faz 1 Kabul & Çıkış Kapısı
- `pgTAP`, `BigInt` taşma, `Largest Remainder`, paralel `FOR UPDATE` + çift `idempotencyKey`, `mask_sensitive_fields`, `textScaleFactor: 2.0`, WCAG AA ve `5 dakikalık` smoke test yeşil.
- Canlıda `faz2OtomasyonAktif = false` iken faiz/avans kapalı; `kmkIsletmeDefteri` ve `bolumEkstresi` PDF/Excel çıktıları standart şablonda (vergi no, `Europe/Istanbul` tarih, sayfa `X / Y`, QR/doğrulama kodu).

---

## Faz 1.1 — Temel Dönem Geçişi (`v1.0a.1` — İlk 12 Ay Dolmadan)

- **Kapsam:** Sade `donemKapatVeArsivle` (Geçici bütçe ve tam devir-teslim hariç): `1) butceler → eski_butceler` → `2) eski isletme_projeleri.aktif_mi = false` → `3) yeni proje aktif_mi = true` → `4) yeni butceler`.
- **UX:** Uyarı yoksa tek ekran özet + onay; uyarı varsa tek kaydırılabilir sayfa (`Özet → Uyarı Onayı → Kapat`).
- **Kabul:** İlk dönem bitişinde `DONEM_KAPATILMADI` kilidinin kullanıcıları bloke etmeden temiz devir yapması.

---

## Faz 2 — Otomasyon & Online Tahsilat (`v1.0b`, `faz2OtomasyonAktif`)

### 2.1 Periyodik Tahakkuk Motoru & Temel `pg_cron`
- Tablolar: `periyodik_tahakkuk_sablonlari`, `periyodik_uretim_log`.
- RPC & Cron: `periyodikSablonKaydet`, `periyodikEkUret`, `periyodikTahakkukUretCron` (`01:30 TRT`), `davetSureDolumCron` (saatlik), `idempotencyKeysTemizleCron` (`03:00 TRT`), `raporDosyaTemizleCron` (`03:30 TRT`), `retentionTemizleCron` (Pazar `04:00 TRT`).
- Ekran: `/yapi/:id/periyodik-sablonlar`, `PeriyodikSablonDialog`.

### 2.2 Gece Faiz, Temerrüt & Mutabakat Motoru
- Tablolar: `mutabakat_uyarilari`.
- Cron: `geceFaizHesaplaCron` (`00:00 TRT`, `HALF_UP` kümülatif, `LIMIT 500`, `gecikmeyeDustuMu`), `finansalMutabakatKontrolCron` (`00:45 TRT`, 5 değişmez kontrolü, `pg_advisory_lock`).
- Ekran: `/sistem/mutabakat-uyarilari`, `/sistem/cron-log`.

### 2.3 Avans Havuzu & Cüzdan/Fon Transferleri
- Tablolar: `avans_bakiyeleri`, `avans_hareketleri`, `cuzdan_transferleri`.
- RPC: `avansMahsupUygula`, `avansIadeEt`, `cuzdanTransferOlustur`, `fonTransferiOlustur`.
- Ekran: `/yapi/:id/avans-havuzu` ve transfer/avans dialogları.

### 2.4 Banka Ekstresi İçe Aktarma & Akıllı Eşleştirme
- Tablolar: `banka_hareketleri`, `banka_ekstre_sablonlari`.
- RPC: `bankaEkstresiIceAktar` (dosya içi `gunIciSiraNo` hash, `UTF-8`/`Windows-1254` oto algılama, Formula Injection nötralizasyonu, 6 hazır Türk bankası şablonu), `bankaEslestirmeOnayla`, `bankaHareketiYokSay`.
- Ekran: `/yapi/:id/banka-eslestirme` (`< 600px` accordion/satır-kart).

### 2.5 Sanal POS (6493) & İade / Chargeback
- Tablolar: `odeme_niyetleri`, `odeme_iade_hareketleri`, `yapi_pos_yapilandirmalari`.
- RPC & Webhook: `yapiPosYapilandir`, `sanalPosOdemeBaslat` (`ORDER BY id FOR UPDATE`, `409 AKTIF_ODEME_VAR`), `POST /v1/webhooks/sanal-pos/{saglayici}` (`HMAC-SHA256`, `±300 sn`, `beklenenCekimKurus` kontrolü, `sanal_pos_komisyonu`, `iade_borcu`), `odemeNiyetiDurumKontrolCron` (`*/5 dk`, `zamanAsimi → basarili` istisnası dahil), `malikKiraciGecikmisOzetGetir`, `malikKiraciBorcuOde`.
- Ekran: `/yapi/:id/ayarlar/sanal-pos`, `/sakin/odeme` (sepet sekmesi), `/sakin/odeme/sonuc` (`3 sn` poll / `60 sn`), `/sistem/pos-onaylari`.
- Test: Staging sandbox + **Safari (macOS/iOS WebView)** 3DS redirect dönüş testi.

### 2.6 SMS / E-posta Bildirim Kuyruğu & İYS
- Tablolar: `organizasyon_sms_bakiyeleri`, `sms_kontor_hareketleri`.
- Worker & Webhook: `bildirimKuyruguIsleCron` (`*/1 dk`, exponential backoff + `5 hata → 5 dk` circuit breaker), `POST /v1/webhooks/sms/{saglayici}`, `POST /v1/webhooks/eposta/{saglayici}` (`hardBounce`/`complaint`), `bildirimYenidenDene`, `smsKontorYukle`.
- Ekran: `/yapi/:id/bildirim-sablonlari`, `/sistem/bildirim-kuyrugu`, `/sistem/dlq`.

---

## Faz 3 — Hukuk, Gelişmiş Düzeltme & Kurumsal (`v1.0c`, `faz3HukukKurumsalAktif`)

### 3.1 Kontrollü Düzeltme, Kronolojik Replay & Kıstelyevm
- RPC: `tahsilatDuzelt` (`grup`/`tekilSatir`, `>50` olayda `REPLAY_LIMIT_ASILDI`, yalnızca `aciklama`/`dekontPath` değişiminde replay yok), `faizIndirimiUygula` (`sabitTutar`/`yuzde`/`tamaminiSilVeDurdur`), `kistelyevmDuzelt` (sabit `30 gün`), `tahsilatManuelMutabakatOnayla`, `mutabakatCozulduIsaretle`.
- Test: Kısmi ödeme + kıstelyevm + `faiz_indirimleri` + chargeback zincirleme replay testi.

### 3.2 Dava, İcra & Avukat Portalı
- RPC: `davaAcVeTahakkukBagla`, `davayaTahakkukEkle`, `davaKapat` (`yasal_takip_bitis_tarihi`), `avukatDavaGuncelle` (düşük riskli alanlar doğrudan, durum/masraf/tahakkuk onaylı), `avukatDavaOneriKararVer`, `avukatDavaOzetGetir`.
- Ekran & Çıktı: `DavaKarti`, `/yapi/:id/davalar*`, `/avukat`, `icraOdemeEmri` PDF, `/sakin/bakiye` *"Yasal Takip / Dava Özeti"* kartı.

### 3.3 Tam Dönem Kapanışı & Devir-Teslim
- Tablolar: `devir_teslim_tutanaklari`.
- RPC & Cron: `donemKapatVeArsivle` (Geçici bütçe `geciciMi: true` dahil), `devirTeslimOlustur`, `devirTeslimOnayla`, `devirTeslimItirazEt`, `devirTeslimTimeoutCron` (varsayılan hatırlatma; `devirOtoItirazAktif` opsiyonel).
- Ekran & Çıktı: `/yapi/:id/devir-teslim`, `devirTeslimTutanagi` PDF.

### 3.4 Bağımsız Denetçi, Blok Temsilcisi & Tedarikçi Portalları
- Tablolar: `denetim_serhleri`.
- RPC: `denetciOzetGetir`, `denetciHareketGetir` (`cooling-off` hariç), `denetimSerhiEkle`, `denetimKarariEkle`, `temsilciBlokOzetGetir`, `blokNotuEkle`, `blokNotuYanitla`, `cuzdanOzetGetir` (`SECURITY DEFINER`), `dayanakKararTalepEt`, `dayanakKararPaylas`, `dayanakKararUrlGetir`, `icTahakkukTahsilatBaslat`.
- Ekran: `/yapi/:id/ozet-rapor` (bilgi kutusu + satır içi şerh ikonu), `/yapi/:id/ic-tahakkuklar`, `/tedarikci*` (iş tamamlama, kendi ödeme ve sözleşme belgeleri).

### 3.5 Toplu Veri Aktarımı
- RPC & Ekran: `onboardingIceAktar` (dry-run hata raporu), `/onboarding-import` (4 adımlı sihirbaz).

---

## Faz 4 — Modüler Büyüme (`v1.1+`)

1. **Sayaç Okuma (`sayacAktif`):** `sayac_dagitim_donemleri`, `sayac_okumalari`, `sayacOkumaDagit` (`HALF_UP` ortak pay + Largest Remainder, eksik okuma modları), `sayacOzetGetir`, CSV içe aktarma, `/yapi/:id/sayac-okuma`.
2. **Genel Kurul, Vekalet & Anket (`genelKurulAktif`, `anketAktif`):** `genel_kurullar`, `vekalet_kayitlari`, `anketler`, `anket_oylari`, `genelKurulOlustur`, `genelKurulOzetGetir` (anonim), `anketOlustur`, `anketOyVer` (hisseli mülkiyet kuralı), dışarıdan atanan `vekil` portalı, `/yapi/:id/genel-kurul`, `/yapi/:id/anketler`, `/sakin/anketler`.
3. **Güvenlik, Plaka & Rezervasyon (`guvenlikAktif`, `rezervasyonAktif`):** `guvenlik_kayitlari`, `ortak_alan_rezervasyonlari` (`EXCLUDE USING gist`), `guvenlikKaydiOlustur` (tek dokunuş *"Çıkış Yap"*), `plakaSorgula` (`limit 5`, maskeli + audit), `rezervasyonOlustur`, `rezervasyonKararVer`, `/yapi/:id/guvenlik`, `/yapi/:id/rezervasyon`, `/sakin/rezervasyon`.
4. **SaaS Çoklu Organizasyon & Sistem Yönetimi (`saasOrgAktif`):** `abonelikUzat`, `abonelikYenilemeTalepEt`, `kullaniciDurumGuncelle`, `/org/:orgId/*`, `/sistem/organizasyonlar*`, `/sistem/abonelikler`, `/sistem/kvkk`, `/sistem/ayarlar`, `/sistem/yoneticiler`, `/sistem/destek` (süre sınırlı audit kayıtlı break-glass).

---

## Canlıya Çıkış Kapısı (Her Faz İçin Go / No-Go)

| Kriter | Hedef |
|---|---|
| Güvenlik & Mutabakat | `0` kritik/yüksek SAST/gitleaks bulgusu, `0` açık `mutabakat_uyarilari`, `0` DLQ |
| Test & Yük | Finansal `%100` yeşil, kapsam `≥ %85`; 1.000+ bölümde `topluBorclandirmaOlustur < 15 s`, `geceFaizHesaplaCron < 30 s`, `p95` okuma `< 500 ms` |
| DR & Runbook | `docs/runbooks/` (6 dosya hazır), `1` başarılı restore drill (`RPO ≤ 15 dk`, `RTO ≤ 2 sa`) |
| Sağlayıcı & Yasal (Faz 2 / Mağaza) | 1 Sanal POS + 1 SMS + 1 E-posta sandbox + 6493/İYS/sender ID + KVKK Md. 9 DPA + mağaza hesap silme videosu |
| Smoke Test & Rollback | `5 dk` içinde giriş → bakiye → test tahakkuk/tahsilat/ters kayıt → PDF → FCM; `5xx > %2` veya sapma `> 0` durumunda rollback / `bakimModu` |
