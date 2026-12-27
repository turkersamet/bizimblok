# 03 — Veritabanı Şeması (Supabase PostgreSQL + Firebase Auth/FCM/Storage)

> **Altyapı Şartı:** Supabase **`PostgreSQL >= 15`** (`UNIQUE NULLS NOT DISTINCT` için zorunlu), **`pg_cron`** ve **`btree_gist`** eklentileri aktif olmalıdır. Tüm parasal sütunlar `BIGINT` (TL kuruş), gün sınırları `DATE` (`Europe/Istanbul`), zaman damgaları `TIMESTAMPTZ` tipindedir.

---

## 1. JWT Köprü Fonksiyonları

```sql
CREATE OR REPLACE FUNCTION app_auth_uid() RETURNS TEXT LANGUAGE SQL STABLE AS $$
  SELECT COALESCE(NULLIF(current_setting('app.auth_uid', true), ''), auth.jwt() ->> 'sub');
$$;

CREATE OR REPLACE FUNCTION app_kisi_id() RETURNS TEXT LANGUAGE SQL STABLE AS $$
  SELECT COALESCE(NULLIF(current_setting('app.kisi_id', true), ''), auth.jwt() ->> 'kisiId');
$$;

CREATE TABLE sistem_yoneticileri (
  auth_uid TEXT PRIMARY KEY,
  aktif_mi BOOLEAN NOT NULL DEFAULT TRUE,
  mfa_aktif_mi BOOLEAN NOT NULL DEFAULT TRUE,
  guncellenme_tarihi TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE OR REPLACE FUNCTION app_is_sistem_yoneticisi() RETURNS BOOLEAN LANGUAGE SQL STABLE AS $$
  SELECT EXISTS (
    SELECT 1 FROM sistem_yoneticileri s
    WHERE s.auth_uid = app_auth_uid() AND s.aktif_mi = TRUE
  );
$$;
```

---

## 2. Çekirdek Tablo Envanteri

| Grup | Tablolar |
|---|---|
| **Kimlik & Yetki** | `organizasyonlar`, `organizasyon_yetkileri`, `sistem_yoneticileri`, `kisiler`, `kisi_ibanlari`, `kisi_hassas_veriler`, `iletisimler`, `kisi_tanimlayicilar`, `kullanicilar`, `kullanici_cihazlari`, `kisi_davetler`, `kisi_roller`, `kisi_birlestirme_log`, `sistem_ayarlar` |
| **Yapı & Operasyon** | `yapilar`, `bolumler`, `gecmis_sakinler`, `talepler`, `davalar`, `kararlar`, `duyurular`, `belgeler`, `denetim_serhleri`, `bildirim_kuyrugu`, `rapor_isleri` |
| **Faz 4 Modülleri** | `sayac_dagitim_donemleri`, `sayac_okumalari`, `genel_kurullar`, `vekalet_kayitlari`, `anketler`, `anket_oylari`, `guvenlik_kayitlari`, `ortak_alan_rezervasyonlari` |
| **Finans & Muhasebe** | `isletme_projeleri`, `butceler`, `alt_butceler`, `eski_butceler`, `cuzdanlar`, `cuzdan_transferleri`, `tahakkuklar`, `tahsilatlar`, `faiz_indirimleri`, `avans_bakiyeleri`, `avans_hareketleri`, `periyodik_tahakkuk_sablonlari`, `periyodik_uretim_log`, `banka_hareketleri`, `banka_ekstre_sablonlari`, `odeme_bildirimleri`, `odeme_niyetleri`, `odeme_iade_hareketleri`, `yapi_pos_yapilandirmalari`, `devir_teslim_tutanaklari`, `mutabakat_uyarilari` |
| **Sistem, Audit & KVKK** | `denetim_kayitlari`, `idempotency_keys`, `cron_calisma_log`, `kvkk_talepleri`, `organizasyon_sms_bakiyeleri`, `sms_kontor_hareketleri` |

---

## 3. Çekirdek DDL (Finans & Kritik Kısıtlar)

> **Migration Bağımlılık Sırası Notu:** Aşağıdaki bloklar okunabilirlik için özet şablondur; `supabase/migrations/0001_core_schema.sql` içinde gerçek tablo oluşturma sırası `organizasyonlar → sistem_ayarlar → kisiler → yapilar → bolumler → isletme_projeleri → butceler → alt_butceler → davalar → kararlar → cuzdanlar → periyodik_tahakkuk_sablonlari → tahakkuklar → tahsilatlar` olmalıdır.

```sql
CREATE TABLE tahakkuklar (
  id TEXT PRIMARY KEY,
  schema_version INT NOT NULL DEFAULT 1,
  yapi_id TEXT NOT NULL REFERENCES yapilar(id),
  karsi_yapi_id TEXT REFERENCES yapilar(id),
  bolum_id TEXT REFERENCES bolumler(id),
  kaynak_id TEXT NOT NULL,
  kaynak_turu TEXT NOT NULL CHECK (kaynak_turu IN ('topluYapi', 'anaYapi', 'blok', 'bolum', 'kisi')),
  kaynak_adi TEXT NOT NULL,
  hedef_id TEXT NOT NULL,
  hedef_turu TEXT NOT NULL CHECK (hedef_turu IN ('topluYapi', 'anaYapi', 'blok', 'bolum', 'kisi')),
  hedef_adi TEXT NOT NULL,
  sorumlu_kisi_id TEXT REFERENCES kisiler(id),
  sorumluluk_tipi TEXT CHECK (sorumluluk_tipi IN ('malik', 'kiraci', 'yapi')),
  tutar_kurus BIGINT NOT NULL CHECK (tutar_kurus > 0),
  fon_turu TEXT NOT NULL DEFAULT 'isletme' CHECK (fon_turu IN ('isletme', 'yedekAkce', 'demirbas', 'kidemTazminati')),
  kategori TEXT NOT NULL,
  kategori_kodu TEXT NOT NULL,
  alt_butce_id TEXT REFERENCES alt_butceler(id),
  karsi_alt_butce_id TEXT REFERENCES alt_butceler(id),
  dagitim_modeli TEXT CHECK (dagitim_modeli IS NULL OR dagitim_modeli IN ('esit', 'arsaPayi', 'metrekare', 'bulunduguKatMin', 'bulunduguKatMax')),
  aciklama TEXT NOT NULL,
  sablon_id TEXT, -- migration'da: REFERENCES periyodik_tahakkuk_sablonlari(id)
  karar_id TEXT, -- migration'da: REFERENCES kararlar(id) (opsiyonel)
  donem_anahtari TEXT CHECK (donem_anahtari IS NULL OR donem_anahtari ~ '^\d{4}-(0[1-9]|1[0-2])$'),
  kistelyevm_sira_no INT NOT NULL DEFAULT 0,
  faiz_orani DOUBLE PRECISION NOT NULL DEFAULT 5.0 CHECK (faiz_orani >= 0 AND faiz_orani <= 20.0),
  yasal_takip_baslangic_tarihi DATE,
  yasal_takip_bitis_tarihi DATE,
  yasal_temerrut_faiz_orani DOUBLE PRECISION CHECK (yasal_temerrut_faiz_orani IS NULL OR (yasal_temerrut_faiz_orani >= 0 AND yasal_temerrut_faiz_orani <= 20.0)),
  dava_id TEXT REFERENCES davalar(id),
  zamani TIMESTAMPTZ NOT NULL,
  son_odeme DATE,
  toplu_islem_id TEXT,
  yonetici_id TEXT,
  arama_anahtarlari TEXT[] NOT NULL DEFAULT '{}',
  guncel_anapara_kurus BIGINT NOT NULL CHECK (guncel_anapara_kurus >= 0 AND guncel_anapara_kurus <= tutar_kurus),
  guncel_bakiye_kurus BIGINT NOT NULL CHECK (guncel_bakiye_kurus >= 0),
  faiz_tutar_kurus BIGINT NOT NULL DEFAULT 0 CHECK (faiz_tutar_kurus >= 0),
  faiz_guncel_bakiye_kurus BIGINT NOT NULL DEFAULT 0 CHECK (faiz_guncel_bakiye_kurus >= 0),
  faiz_dondurulan_gecikme_kurus BIGINT NOT NULL DEFAULT 0 CHECK (faiz_dondurulan_gecikme_kurus >= 0),
  faiz_silinen_gecikme_kurus BIGINT NOT NULL DEFAULT 0 CHECK (faiz_silinen_gecikme_kurus >= 0),
  faiz_temerrut_tutar_kurus BIGINT NOT NULL DEFAULT 0 CHECK (faiz_temerrut_tutar_kurus >= 0),
  faiz_guncel_temerrut_bakiye_kurus BIGINT NOT NULL DEFAULT 0 CHECK (faiz_guncel_temerrut_bakiye_kurus >= 0),
  faiz_dondurulan_temerrut_kurus BIGINT NOT NULL DEFAULT 0 CHECK (faiz_dondurulan_temerrut_kurus >= 0),
  faiz_silinen_temerrut_kurus BIGINT NOT NULL DEFAULT 0 CHECK (faiz_silinen_temerrut_kurus >= 0),
  faiz_son_anapara_degisim_tarihi DATE,
  faiz_durduruldu_mu BOOLEAN NOT NULL DEFAULT FALSE,
  faiz_bitis_tarihi DATE,
  faiz_zamani DATE,
  gecikmeye_dustu_mu BOOLEAN NOT NULL DEFAULT FALSE,
  ic_tahakkuk_mi BOOLEAN NOT NULL DEFAULT FALSE,
  butce_disi_mi BOOLEAN NOT NULL DEFAULT FALSE,
  ters_kayit_mi BOOLEAN NOT NULL DEFAULT FALSE,
  ters_kayitla_kapatildi_mi BOOLEAN NOT NULL DEFAULT FALSE,
  kistelyevm_duzeltme_mi BOOLEAN NOT NULL DEFAULT FALSE,
  acilis_devri_mi BOOLEAN NOT NULL DEFAULT FALSE,
  iliskili_tahakkuk_id TEXT REFERENCES tahakkuklar(id),
  olusturan_kullanici_id TEXT NOT NULL,
  olusturulma_tarihi TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  aktif_mi BOOLEAN NOT NULL DEFAULT TRUE,
  CHECK (acilis_devri_mi OR kistelyevm_duzeltme_mi OR ters_kayit_mi OR son_odeme IS NULL OR son_odeme >= (zamani AT TIME ZONE 'Europe/Istanbul')::DATE),
  CHECK (NOT ic_tahakkuk_mi OR karsi_yapi_id IS NOT NULL),
  CHECK (guncel_bakiye_kurus = guncel_anapara_kurus + faiz_guncel_bakiye_kurus + faiz_guncel_temerrut_bakiye_kurus),
  CHECK (NOT ters_kayit_mi OR iliskili_tahakkuk_id IS NOT NULL),
  CHECK (NOT ters_kayitla_kapatildi_mi OR NOT aktif_mi),
  CHECK ((guncel_bakiye_kurus = 0) = (NOT aktif_mi))
);

CREATE UNIQUE INDEX uq_tahakkuk_periyodik
  ON tahakkuklar (sablon_id, donem_anahtari, bolum_id, sorumluluk_tipi, sorumlu_kisi_id, kistelyevm_sira_no)
  NULLS NOT DISTINCT
  WHERE sablon_id IS NOT NULL AND ters_kayit_mi = FALSE AND ters_kayitla_kapatildi_mi = FALSE;

CREATE TABLE tahsilatlar (
  id TEXT PRIMARY KEY,
  schema_version INT NOT NULL DEFAULT 1,
  idempotency_key TEXT NOT NULL,
  yapi_id TEXT NOT NULL REFERENCES yapilar(id),
  bolum_id TEXT REFERENCES bolumler(id),
  tahakkuk_id TEXT NOT NULL REFERENCES tahakkuklar(id),
  odeme_grup_id TEXT,
  kaynak_cuzdan_id TEXT NOT NULL REFERENCES cuzdanlar(id),
  kaynak_cuzdan_adi TEXT NOT NULL,
  hedef_cuzdan_id TEXT NOT NULL REFERENCES cuzdanlar(id),
  hedef_cuzdan_adi TEXT NOT NULL,
  tutar_kurus BIGINT NOT NULL CHECK (tutar_kurus > 0),
  fon_turu TEXT NOT NULL DEFAULT 'isletme' CHECK (fon_turu IN ('isletme', 'yedekAkce', 'demirbas', 'kidemTazminati')),
  anaparadan_dusen_kurus BIGINT NOT NULL CHECK (anaparadan_dusen_kurus >= 0),
  faizden_dusen_kurus BIGINT NOT NULL CHECK (faizden_dusen_kurus >= 0),
  temerrut_faizden_dusen_kurus BIGINT NOT NULL DEFAULT 0 CHECK (temerrut_faizden_dusen_kurus >= 0),
  avansa_aktarilan_kurus BIGINT NOT NULL DEFAULT 0 CHECK (avansa_aktarilan_kurus >= 0),
  yontem TEXT NOT NULL CHECK (yontem IN ('nakit', 'bankaHavale', 'eft', 'krediKarti', 'otomatikOdeme', 'mahsup')),
  mahsup_tipi TEXT CHECK (yontem <> 'mahsup' OR mahsup_tipi IN ('tersKayit', 'avansMahsup', 'karsilikliMahsup')),
  ters_kayit_mi BOOLEAN NOT NULL DEFAULT FALSE,
  duzeltildi_mi BOOLEAN NOT NULL DEFAULT FALSE,
  iliskili_tahsilat_id TEXT REFERENCES tahsilatlar(id),
  arama_anahtarlari TEXT[] NOT NULL DEFAULT '{}',
  aciklama TEXT,
  dekont_path TEXT,
  yonetici_id TEXT,
  odeyen_kisi_id TEXT REFERENCES kisiler(id),
  olusturan_kullanici_id TEXT NOT NULL,
  zamani TIMESTAMPTZ NOT NULL,
  olusturulma_tarihi TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  guncellenme_tarihi TIMESTAMPTZ,
  CHECK (anaparadan_dusen_kurus + faizden_dusen_kurus + temerrut_faizden_dusen_kurus + avansa_aktarilan_kurus = tutar_kurus),
  UNIQUE (idempotency_key, tahakkuk_id)
);

CREATE TABLE idempotency_keys (
  idempotency_key TEXT PRIMARY KEY,
  actor_uid TEXT NOT NULL,
  yapi_id TEXT,
  rpc_adi TEXT NOT NULL,
  request_hash TEXT NOT NULL,
  sonuc JSONB,
  olusturulma_tarihi TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  expires_at TIMESTAMPTZ NOT NULL
);

CREATE TABLE denetim_kayitlari (
  id TEXT PRIMARY KEY,
  schema_version INT NOT NULL DEFAULT 1,
  yapi_id TEXT,
  koleksiyon TEXT NOT NULL,
  dokuman_id TEXT NOT NULL,
  islem_tipi TEXT NOT NULL,
  yapan_kullanici_id TEXT NOT NULL,
  eski_ozet JSONB,
  yeni_ozet JSONB,
  ip_adresi TEXT,
  kaynak_olusturulma_tarihi TIMESTAMPTZ,
  olusturulma_tarihi TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE bildirim_kuyrugu (
  id TEXT PRIMARY KEY,
  dedupe_key TEXT NOT NULL UNIQUE,
  yapi_id TEXT NOT NULL REFERENCES yapilar(id),
  hedef_kisi_id TEXT NOT NULL REFERENCES kisiler(id),
  olay TEXT NOT NULL,
  kanal TEXT NOT NULL CHECK (kanal IN ('push', 'sms', 'eposta')),
  baslik TEXT NOT NULL,
  icerik TEXT NOT NULL,
  referans_id TEXT,
  durum TEXT NOT NULL DEFAULT 'sirada' CHECK (durum IN ('sirada', 'gonderildi', 'basarisiz', 'atlandi')),
  okundu_mu BOOLEAN NOT NULL DEFAULT FALSE,
  okunma_tarihi TIMESTAMPTZ,
  deneme_sayisi INT NOT NULL DEFAULT 0,
  hata_mesaji TEXT,
  planlanan_zaman TIMESTAMPTZ NOT NULL,
  gonderim_tarihi TIMESTAMPTZ
);

-- Ortak alan rezervasyonu çakışma kilidi (btree_gist zorunlu)
CREATE TABLE ortak_alan_rezervasyonlari (
  id TEXT PRIMARY KEY,
  yapi_id TEXT NOT NULL REFERENCES yapilar(id),
  alan_adi TEXT NOT NULL,
  bolum_id TEXT NOT NULL REFERENCES bolumler(id),
  talep_eden_kisi_id TEXT NOT NULL REFERENCES kisiler(id),
  baslangic_zamani TIMESTAMPTZ NOT NULL,
  bitis_zamani TIMESTAMPTZ NOT NULL,
  durum TEXT NOT NULL CHECK (durum IN ('onayBekliyor', 'onaylandi', 'reddedildi', 'iptalEdildi')),
  aciklama TEXT,
  olusturulma_tarihi TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  CHECK (bitis_zamani > baslangic_zamani),
  EXCLUDE USING gist (
    yapi_id WITH =,
    alan_adi WITH =,
    tstzrange(baslangic_zamani, bitis_zamani, '[)') WITH &&
  ) WHERE (durum = 'onaylandi')
);

-- Periyodik şablon bitis_donemi, isletme_projeleri & butceler yasal_temerrut_faiz_orani (<= 20.0),
-- banka_hareketleri (id = banka_hareket_hash), odeme_iade_hareketleri UNIQUE (odeme_niyet_id, saglayici_iade_id),
-- avans_bakiyeleri UNIQUE (yapi_id, aktor_id, fon_turu) tam migration dosyasında (supabase/migrations/0001_core_schema.sql) sürümlenir.
```

---

## 4. Append-Only & Değişmez Alan Trigger'ları

- **`prevent_delete()`:** `tahakkuklar`, `tahsilatlar`, `avans_hareketleri`, `faiz_indirimleri`, `denetim_kayitlari`, `denetim_serhleri`, `mutabakat_uyarilari`, `odeme_iade_hareketleri`.
- **`prevent_update()`:** `avans_hareketleri`, `faiz_indirimleri`, `denetim_kayitlari`, `denetim_serhleri`, `odeme_iade_hareketleri`.
- **`prevent_mahsup_tahsilat_update()`:** `OLD.yontem = 'mahsup'` ise güncelleme reddedilir.
- **`prevent_tahsilat_immutable_update()`:** `id`, `yapi_id`, `bolum_id`, `tahakkuk_id`, `odeme_grup_id`, `iliskili_tahsilat_id`, `idempotency_key`, `yontem`, `mahsup_tipi`, `ters_kayit_mi`, `fon_turu`, `olusturan_kullanici_id`, `olusturulma_tarihi` kilitlidir.
- **`prevent_tahakkuk_immutable_update()`:** Kimlik/tutar/taraf/sorumluluk/şablon/bütçe/`aciklama` alanları kilitlidir (`karar_id` yalnızca ilk kez `NULL → değer` atanabilir; `sorumlu_kisi_id` yalnızca `app.kisi_merge_mode = 'true'` ile `kisiBirlestir` RPC'sinde güncellenebilir).
- **`prevent_banka_hareket_immutable_update()`:** Finansal/hash/tarih alanları kilitlidir (`gonderen_adi`, `gonderen_iban` KVKK anonimleştirme istisnası).

---

## 5. `pg_cron` Takvimi (`Europe/Istanbul` = UTC+3, DST yok)

`pg_cron` varsayılan UTC çalışır. Tüm SQL gün sınırlarında `(NOW() AT TIME ZONE 'Europe/Istanbul')::DATE` kullanılır:

| TRT Saati | UTC Cron | Görev |
|---|---|---|
| `00:00` | `0 21 * * *` | `geceFaizHesaplaCron` (yapı bazlı fan-out, max 20 concurrency, `LIMIT 500`) |
| `00:45` | `45 21 * * *` | `finansalMutabakatKontrolCron` (`pg_advisory_lock` + `cron_calisma_log`) |
| `01:30` | `30 22 * * *` | `periyodikTahakkukUretCron` |
| `02:00` | `0 23 * * *` | `devirTeslimTimeoutCron` (`7 gün` yanıtsız `onayBekliyor` → varsayılan hatırlatma; `devirOtoItirazAktif` açıksa `'itirazli'` + audit) |
| `03:00` | `0 0 * * *` | `idempotencyKeysTemizleCron` (`expires_at < NOW()`, 90 gün) |
| `03:30` | `30 0 * * *` | `raporDosyaTemizleCron` (`24 sa` geçici PDF/Excel temizliği) |
| Saatlik | `0 * * * *` | `davetSureDolumCron` (`bekliyor → zamaniDoldu`) |
| Her 1 dk | `* * * * *` | `bildirimKuyruguIsleCron` (`limit(100)`, exponential backoff) |
| Her 5 dk | `*/5 * * * *` | `odemeNiyetiDurumKontrolCron` (`15 dk+` takılı niyetleri sorgular) |
| Pazar `04:00` | `0 1 * * 0` | `retentionTemizleCron` |

---

## 6. Firebase Kullanımı (Yalnızca Auth / FCM / Storage)

- **Auth:** Telefon OTP, E-posta/Şifre, Google/Apple Sign-In, MFA (TOTP). Custom Claim yalnızca `kisiId` (~30 byte).
- **FCM:** Push `data` payload standardı `{ eventType, yapiId, route, entityId }`.
- **Storage Yolları:**
  - `yapilar/{yapiId}/dekontlar/{yil}/{ay}/{dosyaId}` (max `10 MB`, `pdf`/`jpeg`/`png`/`webp`)
  - `yapilar/{yapiId}/belgeler/{belgeId}` (max `10 MB`)
  - `yapilar/{yapiId}/kararlar/{kararId}` ve `yapilar/{yapiId}/projeler/{projeId}` (max `10 MB`)
  - `yapilar/{yapiId}/talepler/{talepId}/{fotoId}` (max `5 MB`)
  - `yapilar/{yapiId}/tutanaklar/{tutanakId}` (max `10 MB`)
  - `kisiler/{kisiId}/profil/{dosyaId}` (max `5 MB`)
- **Güvenlik:** Public URL kullanılmaz; veritabanında yalnızca object path tutulur, okuma anında **`15 dakika` ömürlü signed URL** Edge Function tarafından üretilir.

---

## 7. Önemli İndeksler & Retention

- **İndeksler:** `tahakkuklar`: `(yapi_id, aktif_mi, son_odeme)`, `(yapi_id, aktif_mi, sorumlu_kisi_id, son_odeme)`, `(yapi_id, bolum_id, aktif_mi, son_odeme)`, `(yapi_id, olusturulma_tarihi DESC)`, `(toplu_islem_id)`, GIN `arama_anahtarlari`; `tahsilatlar`: `(yapi_id, olusturulma_tarihi DESC)`, `(tahakkuk_id, zamani DESC)`, `(odeme_grup_id)`, `(odeyen_kisi_id)`; `denetim_kayitlari`: `(yapi_id, olusturulma_tarihi DESC)`, `(yapi_id, kaynak_olusturulma_tarihi DESC)`; `bildirim_kuyrugu`: `(durum, planlanan_zaman)`; `kisi_roller`: `(kisi_id, aktif_mi)`, `(yapi_id, aktif_mi)`.
- **Retention:** `idempotency_keys` **90 gün**; `bildirim_kuyrugu` tamamlanan (`gonderildi`/`atlandi`) **90 gün** sonra arşiv, **1 yıl** sonra kalıcı silme; `guvenlik_kayitlari` ziyaretçi ad/plaka **180 gün** sonra anonimleştirme; kapatılan `talepler` fotoğrafları **1 yıl**; `tahakkuklar`, `tahsilatlar`, `denetim_kayitlari`, `kararlar`, `devir_teslim_tutanaklari` yasal saklama süresince (**en az 10 yıl**).
- **Ölçek Notu:** `tahakkuklar` ve `denetim_kayitlari` `> 5M` satıra ulaştığında yıllık `RANGE PARTITION` yapısına alınır.

<!-- LOSSLESS_REFERENCE_START -->

---

> **Kayıpsız Tam SQL DDL, Trigger, İndeks & RLS Politikaları:** Aşağıdaki SQL kodu **tüm çekirdek tabloların** DDL, trigger ve RLS tanımlarını tek kaynak Supabase PostgreSQL mimarisine uygun olarak eksiksiz içerir. *(Eksik 24 kimlik/yapı/operasyon/Faz 4 tablosu ve `bildirim_kuyrugu` / `ortak_alan_rezervasyonlari` RLS politikaları aşağıya eklenmiştir; mükerrer FK tanımları kaldırılmıştır.)*

## Tam Referans — Supabase PostgreSQL Çekirdek Şema, Trigger & RLS SQL

## ÇEKİRDEK SUPABASE POSTGRESQL ŞEMASI (ÖZET DDL)

Tüm `faiz` alanları indeks/cron/CHECK kolaylığı için **`tahakkuklar`** üzerinde düz sütunlar olarak tutulur; tüm parasal sütunlar `BIGINT` (TL kuruş), tüm gün sınırları `DATE` (`Europe/Istanbul`), tüm zaman damgaları `TIMESTAMPTZ` tipindedir:

```sql
CREATE OR REPLACE FUNCTION app_auth_uid() RETURNS TEXT LANGUAGE SQL STABLE AS $$
  SELECT COALESCE(NULLIF(current_setting('app.auth_uid', true), ''), auth.jwt() ->> 'sub');
$$;

CREATE OR REPLACE FUNCTION app_kisi_id() RETURNS TEXT LANGUAGE SQL STABLE AS $$
  SELECT COALESCE(NULLIF(current_setting('app.kisi_id', true), ''), auth.jwt() ->> 'kisiId');
$$;

CREATE TABLE tahakkuklar (
  id TEXT PRIMARY KEY,
  schema_version INT NOT NULL DEFAULT 1,
  yapi_id TEXT NOT NULL,
  karsi_yapi_id TEXT,
  bolum_id TEXT,
  kaynak_id TEXT NOT NULL,
  kaynak_turu TEXT NOT NULL CHECK (kaynak_turu IN ('topluYapi', 'anaYapi', 'blok', 'bolum', 'kisi')),
  kaynak_adi TEXT NOT NULL,
  hedef_id TEXT NOT NULL,
  hedef_turu TEXT NOT NULL CHECK (hedef_turu IN ('topluYapi', 'anaYapi', 'blok', 'bolum', 'kisi')),
  hedef_adi TEXT NOT NULL,
  sorumlu_kisi_id TEXT,
  sorumluluk_tipi TEXT CHECK (sorumluluk_tipi IN ('malik', 'kiraci', 'yapi')),
  tutar_kurus BIGINT NOT NULL CHECK (tutar_kurus > 0),
  fon_turu TEXT NOT NULL DEFAULT 'isletme' CHECK (fon_turu IN ('isletme', 'yedekAkce', 'demirbas', 'kidemTazminati')),
  kategori TEXT NOT NULL,
  kategori_kodu TEXT NOT NULL,
  alt_butce_id TEXT,
  karsi_alt_butce_id TEXT,
  dagitim_modeli TEXT CHECK (dagitim_modeli IS NULL OR dagitim_modeli IN ('esit', 'arsaPayi', 'metrekare', 'bulunduguKatMin', 'bulunduguKatMax')),
  aciklama TEXT NOT NULL,
  sablon_id TEXT, -- migration'da: REFERENCES periyodik_tahakkuk_sablonlari(id)
  karar_id TEXT, -- migration'da: REFERENCES kararlar(id) (opsiyonel)
  donem_anahtari TEXT CHECK (donem_anahtari IS NULL OR donem_anahtari ~ '^\d{4}-(0[1-9]|1[0-2])$'),
  kistelyevm_sira_no INT NOT NULL DEFAULT 0,
  faiz_orani DOUBLE PRECISION NOT NULL DEFAULT 5.0 CHECK (faiz_orani >= 0 AND faiz_orani <= 20.0),
  yasal_takip_baslangic_tarihi DATE,
  yasal_takip_bitis_tarihi DATE,
  yasal_temerrut_faiz_orani DOUBLE PRECISION CHECK (yasal_temerrut_faiz_orani IS NULL OR (yasal_temerrut_faiz_orani >= 0 AND yasal_temerrut_faiz_orani <= 20.0)),
  dava_id TEXT,
  zamani TIMESTAMPTZ NOT NULL,
  son_odeme DATE,
  toplu_islem_id TEXT,
  yonetici_id TEXT,
  arama_anahtarlari TEXT[] NOT NULL DEFAULT '{}',
  guncel_anapara_kurus BIGINT NOT NULL CHECK (guncel_anapara_kurus >= 0 AND guncel_anapara_kurus <= tutar_kurus),
  guncel_bakiye_kurus BIGINT NOT NULL CHECK (guncel_bakiye_kurus >= 0),
  -- Düzleştirilmiş Faiz sütunları (Dart Faiz modeliyle birebir)
  faiz_tutar_kurus BIGINT NOT NULL DEFAULT 0 CHECK (faiz_tutar_kurus >= 0),
  faiz_guncel_bakiye_kurus BIGINT NOT NULL DEFAULT 0 CHECK (faiz_guncel_bakiye_kurus >= 0),
  faiz_dondurulan_gecikme_kurus BIGINT NOT NULL DEFAULT 0 CHECK (faiz_dondurulan_gecikme_kurus >= 0),
  faiz_silinen_gecikme_kurus BIGINT NOT NULL DEFAULT 0 CHECK (faiz_silinen_gecikme_kurus >= 0),
  faiz_temerrut_tutar_kurus BIGINT NOT NULL DEFAULT 0 CHECK (faiz_temerrut_tutar_kurus >= 0),
  faiz_guncel_temerrut_bakiye_kurus BIGINT NOT NULL DEFAULT 0 CHECK (faiz_guncel_temerrut_bakiye_kurus >= 0),
  faiz_dondurulan_temerrut_kurus BIGINT NOT NULL DEFAULT 0 CHECK (faiz_dondurulan_temerrut_kurus >= 0),
  faiz_silinen_temerrut_kurus BIGINT NOT NULL DEFAULT 0 CHECK (faiz_silinen_temerrut_kurus >= 0),
  faiz_son_anapara_degisim_tarihi DATE,
  faiz_durduruldu_mu BOOLEAN NOT NULL DEFAULT FALSE,
  faiz_bitis_tarihi DATE,
  faiz_zamani DATE,
  gecikmeye_dustu_mu BOOLEAN NOT NULL DEFAULT FALSE,
  ic_tahakkuk_mi BOOLEAN NOT NULL DEFAULT FALSE,
  butce_disi_mi BOOLEAN NOT NULL DEFAULT FALSE,
  ters_kayit_mi BOOLEAN NOT NULL DEFAULT FALSE,
  ters_kayitla_kapatildi_mi BOOLEAN NOT NULL DEFAULT FALSE,
  kistelyevm_duzeltme_mi BOOLEAN NOT NULL DEFAULT FALSE,
  acilis_devri_mi BOOLEAN NOT NULL DEFAULT FALSE,
  iliskili_tahakkuk_id TEXT REFERENCES tahakkuklar(id),
  olusturan_kullanici_id TEXT NOT NULL,
  olusturulma_tarihi TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  aktif_mi BOOLEAN NOT NULL DEFAULT TRUE,
  CHECK (acilis_devri_mi = TRUE OR kistelyevm_duzeltme_mi = TRUE OR ters_kayit_mi = TRUE OR son_odeme IS NULL OR son_odeme >= (zamani AT TIME ZONE 'Europe/Istanbul')::DATE),
  CHECK (NOT ic_tahakkuk_mi OR karsi_yapi_id IS NOT NULL),
  CHECK (guncel_bakiye_kurus = guncel_anapara_kurus + faiz_guncel_bakiye_kurus + faiz_guncel_temerrut_bakiye_kurus),
  CHECK (NOT ters_kayit_mi OR iliskili_tahakkuk_id IS NOT NULL),
  CHECK (NOT ters_kayitla_kapatildi_mi OR NOT aktif_mi),
  CHECK ((guncel_bakiye_kurus = 0) = (NOT aktif_mi))
);

CREATE INDEX idx_tahakkuk_arama_gin ON tahakkuklar USING GIN (arama_anahtarlari);

CREATE UNIQUE INDEX uq_tahakkuk_periyodik
  ON tahakkuklar (sablon_id, donem_anahtari, bolum_id, sorumluluk_tipi, sorumlu_kisi_id, kistelyevm_sira_no)
  NULLS NOT DISTINCT
  WHERE sablon_id IS NOT NULL AND ters_kayit_mi = FALSE AND ters_kayitla_kapatildi_mi = FALSE;

CREATE TABLE tahsilatlar (
  id TEXT PRIMARY KEY,
  schema_version INT NOT NULL DEFAULT 1,
  idempotency_key TEXT NOT NULL, -- İstek tekilliği idempotency_keys PK'dedir; bölünmüş odeme_grup_id için UNIQUE (idempotency_key, tahakkuk_id) kullanılır
  yapi_id TEXT NOT NULL,
  bolum_id TEXT,
  tahakkuk_id TEXT NOT NULL REFERENCES tahakkuklar(id),
  odeme_grup_id TEXT,
  kaynak_cuzdan_id TEXT NOT NULL,
  kaynak_cuzdan_adi TEXT NOT NULL,
  hedef_cuzdan_id TEXT NOT NULL,
  hedef_cuzdan_adi TEXT NOT NULL,
  tutar_kurus BIGINT NOT NULL CHECK (tutar_kurus > 0),
  fon_turu TEXT NOT NULL DEFAULT 'isletme' CHECK (fon_turu IN ('isletme', 'yedekAkce', 'demirbas', 'kidemTazminati')),
  anaparadan_dusen_kurus BIGINT NOT NULL CHECK (anaparadan_dusen_kurus >= 0),
  faizden_dusen_kurus BIGINT NOT NULL CHECK (faizden_dusen_kurus >= 0),
  temerrut_faizden_dusen_kurus BIGINT NOT NULL DEFAULT 0 CHECK (temerrut_faizden_dusen_kurus >= 0),
  avansa_aktarilan_kurus BIGINT NOT NULL DEFAULT 0 CHECK (avansa_aktarilan_kurus >= 0),
  yontem TEXT NOT NULL CHECK (yontem IN ('nakit', 'bankaHavale', 'eft', 'krediKarti', 'otomatikOdeme', 'mahsup')),
  mahsup_tipi TEXT CHECK (yontem <> 'mahsup' OR mahsup_tipi IN ('tersKayit', 'avansMahsup', 'karsilikliMahsup')),
  ters_kayit_mi BOOLEAN NOT NULL DEFAULT FALSE,
  duzeltildi_mi BOOLEAN NOT NULL DEFAULT FALSE,
  iliskili_tahsilat_id TEXT REFERENCES tahsilatlar(id),
  arama_anahtarlari TEXT[] NOT NULL DEFAULT '{}',
  aciklama TEXT,
  dekont_path TEXT, -- Firebase Storage object path (süresi dolan signed URL saklanmaz)
  yonetici_id TEXT,
  odeyen_kisi_id TEXT, -- Örn. malikKiraciBorcuOde ile kiracı borcunu ödeyen malik (makbuz/RLS okuma için)
  olusturan_kullanici_id TEXT NOT NULL,
  zamani TIMESTAMPTZ NOT NULL,
  olusturulma_tarihi TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  guncellenme_tarihi TIMESTAMPTZ,
  CHECK (anaparadan_dusen_kurus + faizden_dusen_kurus + temerrut_faizden_dusen_kurus + avansa_aktarilan_kurus = tutar_kurus),
  UNIQUE (idempotency_key, tahakkuk_id)
);

CREATE INDEX idx_tahsilat_arama_gin ON tahsilatlar USING GIN (arama_anahtarlari);

CREATE TABLE faiz_indirimleri (
  id TEXT PRIMARY KEY,
  schema_version INT NOT NULL DEFAULT 1,
  yapi_id TEXT NOT NULL,
  tahakkuk_id TEXT NOT NULL REFERENCES tahakkuklar(id),
  tip TEXT NOT NULL CHECK (tip IN ('sabitTutar', 'yuzde', 'tamaminiSilVeDurdur')),
  neden TEXT NOT NULL CHECK (neden IN ('genelKurulAffi', 'sulh', 'tersKayit')),
  silinen_gecikme_faiz_kurus BIGINT NOT NULL DEFAULT 0 CHECK (silinen_gecikme_faiz_kurus >= 0),
  silinen_temerrut_faiz_kurus BIGINT NOT NULL DEFAULT 0 CHECK (silinen_temerrut_faiz_kurus >= 0),
  karar_id TEXT,
  olusturan_kullanici_id TEXT NOT NULL,
  islem_tarihi DATE NOT NULL,
  olusturulma_tarihi TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  CHECK (neden <> 'tersKayit' OR tip = 'tamaminiSilVeDurdur'),
  CHECK (silinen_gecikme_faiz_kurus + silinen_temerrut_faiz_kurus > 0)
);
-- Not: `karar_id` tüm işlemlerde opsiyoneldir (girilmezse yumuşak uyarı + denetim_kayitlari.yeni_ozet.kararDurumu = 'onaysiz').

-- [Tek DB Mimarisi] yapilar kaldırıldı; organizasyon_id ve ayarlar doğrudan `yapilar` tablosundadır.

CREATE TABLE yapi_yetkileri (
  auth_uid TEXT NOT NULL,
  yapi_id TEXT NOT NULL,
  aktif_roller TEXT[] NOT NULL DEFAULT '{}',
  gecmis_roller TEXT[] NOT NULL DEFAULT '{}',
  bolum_idleri TEXT[] NOT NULL DEFAULT '{}',
  bolum_yetkileri JSONB NOT NULL DEFAULT '[]'::JSONB, -- [{"bolum_id": "...", "rol_tipi": "malik|kiraci", "baslangic": "ISO8601"}] (RLS ile birebir snake_case)
  blok_idleri TEXT[] NOT NULL DEFAULT '{}',
  gecmis_blok_idleri TEXT[] NOT NULL DEFAULT '{}',
  gorev_alanlari TEXT[] NOT NULL DEFAULT '{}', -- personel aktif görev alanları birleşimi ('guvenlik' | 'teknik' | 'temizlik' | 'danisma')
  yonetici_aktif_mi BOOLEAN NOT NULL DEFAULT FALSE,
  gorev_baslangic TIMESTAMPTZ,
  gorev_bitis TIMESTAMPTZ,
  gorev_donemleri JSONB NOT NULL DEFAULT '[]'::JSONB,
  rol_gorev_donemleri JSONB NOT NULL DEFAULT '{}'::JSONB,
  guncellenme_tarihi TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  PRIMARY KEY (auth_uid, yapi_id)
);

CREATE TABLE organizasyon_yetkileri (
  auth_uid TEXT NOT NULL,
  organizasyon_id TEXT NOT NULL,
  aktif_roller TEXT[] NOT NULL DEFAULT '{}',
  guncellenme_tarihi TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  PRIMARY KEY (auth_uid, organizasyon_id)
);

CREATE TABLE periyodik_uretim_log (
  sablon_id TEXT NOT NULL,
  donem_anahtari TEXT NOT NULL,
  uretilen_adet INT NOT NULL DEFAULT 0,
  olusturulma_tarihi TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  PRIMARY KEY (sablon_id, donem_anahtari)
);

-- [Tek DB Mimarisi] DB↔DB bildirim_kuyrugu kaldırıldı; bildirimler `bildirim_kuyrugu` tablosundan işlenir.

CREATE TABLE sistem_yoneticileri (
  auth_uid TEXT PRIMARY KEY,
  aktif_mi BOOLEAN NOT NULL DEFAULT TRUE,
  mfa_aktif_mi BOOLEAN NOT NULL DEFAULT TRUE,
  guncellenme_tarihi TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE OR REPLACE FUNCTION app_is_sistem_yoneticisi() RETURNS BOOLEAN LANGUAGE SQL STABLE AS $$
  SELECT EXISTS (
    SELECT 1 FROM sistem_yoneticileri s
    WHERE s.auth_uid = app_auth_uid() AND s.aktif_mi = TRUE
  );
$$;

CREATE TABLE cron_calisma_log (
  id TEXT PRIMARY KEY,
  gorev_adi TEXT NOT NULL,
  calisma_tarihi DATE NOT NULL,
  yapi_id TEXT,
  durum TEXT NOT NULL CHECK (durum IN ('calisiyor', 'tamamlandi', 'kismiBasarili', 'basarisiz')),
  islenen_adet INT NOT NULL DEFAULT 0,
  hata_ozeti TEXT,
  baslangic_zamani TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  bitis_zamani TIMESTAMPTZ
);

CREATE TABLE idempotency_keys (
  idempotency_key TEXT PRIMARY KEY,
  actor_uid TEXT NOT NULL,
  yapi_id TEXT,
  rpc_adi TEXT NOT NULL, -- İsteğin geldiği somut RPC/Edge Function adı (ör. 'tahsilatOlustur', 'topluBorclandirmaOlustur', 'sanalPosOdemeBaslat')
  request_hash TEXT NOT NULL, -- SHA-256; aynı anahtar farklı (actor_uid, rpc_adi, request_hash) ile gelirse 409 IDEMPOTENCY_CAKISMA
  sonuc JSONB,
  olusturulma_tarihi TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  expires_at TIMESTAMPTZ NOT NULL
);

-- Kalan çekirdek tabloların özet DDL'leri (supabase/migrations/0001_core_schema.sql altında tam sürümlenir)
CREATE TABLE cuzdanlar (
  id TEXT PRIMARY KEY,
  schema_version INT NOT NULL DEFAULT 1,
  yapi_id TEXT NOT NULL,
  aktor_id TEXT NOT NULL,
  aktor_turu TEXT NOT NULL CHECK (aktor_turu IN ('topluYapi', 'anaYapi', 'blok', 'bolum', 'kisi')),
  aktorun_gorunen_adi TEXT NOT NULL,
  gorunen_ad TEXT NOT NULL,
  tip TEXT NOT NULL CHECK (tip IN ('genel', 'nakit', 'banka', 'kredi', 'krediKarti')),
  tur TEXT NOT NULL CHECK (tur IN ('varlik', 'borc')),
  fon_turu TEXT NOT NULL DEFAULT 'isletme' CHECK (fon_turu IN ('isletme', 'yedekAkce', 'demirbas', 'kidemTazminati')),
  acilis_bakiye_kurus BIGINT NOT NULL DEFAULT 0,
  guncel_bakiye_kurus BIGINT NOT NULL DEFAULT 0,
  istatistikler JSONB NOT NULL DEFAULT '{}'::JSONB,
  aktif_mi BOOLEAN NOT NULL DEFAULT TRUE,
  olusturulma_tarihi TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE cuzdan_transferleri (
  id TEXT PRIMARY KEY,
  idempotency_key TEXT NOT NULL UNIQUE,
  yapi_id TEXT NOT NULL,
  kaynak_cuzdan_id TEXT NOT NULL REFERENCES cuzdanlar(id),
  hedef_cuzdan_id TEXT NOT NULL REFERENCES cuzdanlar(id),
  tutar_kurus BIGINT NOT NULL CHECK (tutar_kurus > 0),
  karar_id TEXT,
  aciklama TEXT,
  olusturan_kullanici_id TEXT NOT NULL,
  olusturulma_tarihi TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  CHECK (kaynak_cuzdan_id <> hedef_cuzdan_id)
);

CREATE TABLE avans_bakiyeleri (
  id TEXT PRIMARY KEY,
  schema_version INT NOT NULL DEFAULT 1,
  yapi_id TEXT NOT NULL,
  aktor_id TEXT NOT NULL,
  aktor_turu TEXT NOT NULL CHECK (aktor_turu IN ('topluYapi', 'anaYapi', 'blok', 'bolum', 'kisi')),
  fon_turu TEXT NOT NULL DEFAULT 'isletme' CHECK (fon_turu IN ('isletme', 'yedekAkce', 'demirbas', 'kidemTazminati')),
  bakiye_kurus BIGINT NOT NULL DEFAULT 0 CHECK (bakiye_kurus >= 0),
  guncellenme_tarihi TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (yapi_id, aktor_id, fon_turu)
);

CREATE TABLE avans_hareketleri (
  id TEXT PRIMARY KEY,
  schema_version INT NOT NULL DEFAULT 1,
  yapi_id TEXT NOT NULL,
  avans_bakiye_id TEXT NOT NULL REFERENCES avans_bakiyeleri(id),
  aktor_id TEXT NOT NULL,
  tip TEXT NOT NULL CHECK (tip IN ('ekleme', 'mahsupDusumu', 'iade', 'duzeltme')),
  tutar_kurus BIGINT NOT NULL CHECK (tutar_kurus <> 0),
  tahsilat_id TEXT REFERENCES tahsilatlar(id),
  tahakkuk_id TEXT REFERENCES tahakkuklar(id),
  aciklama TEXT,
  olusturulma_tarihi TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE denetim_kayitlari (
  id TEXT PRIMARY KEY,
  schema_version INT NOT NULL DEFAULT 1,
  yapi_id TEXT,
  koleksiyon TEXT NOT NULL,
  dokuman_id TEXT NOT NULL,
  islem_tipi TEXT NOT NULL CHECK (islem_tipi IN (
    'create', 'update', 'delete', 'roleChange', 'faizIndirimi', 'devirTeslim',
    'tcknRead', 'plakaRead', 'manualReconciliation', 'bildirimRetry',
    'kvkkErase', 'kvkkExport', 'donemCloseWithWarning', 'reservationDecision',
    'vendorComplete', 'posConfigChange'
  )),
  yapan_kullanici_id TEXT NOT NULL,
  eski_ozet JSONB,
  yeni_ozet JSONB,
  ip_adresi TEXT,
  kaynak_olusturulma_tarihi TIMESTAMPTZ, -- İlgili kaynak kaydın ilk oluşturulma zamanı (eski yönetici dönem RLS optimizasyonu)
  olusturulma_tarihi TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE mutabakat_uyarilari (
  id TEXT PRIMARY KEY,
  schema_version INT NOT NULL DEFAULT 1,
  yapi_id TEXT NOT NULL,
  tip TEXT NOT NULL CHECK (tip IN ('tahakkukBakiye', 'tahsilatDagilim', 'cuzdanBakiye', 'avansBakiye', 'butceOzet')),
  ilgili_tablo TEXT NOT NULL,
  ilgili_kayit_id TEXT NOT NULL,
  beklenen_deger_kurus BIGINT NOT NULL,
  bulunan_deger_kurus BIGINT NOT NULL,
  fark_kurus BIGINT NOT NULL,
  durum TEXT NOT NULL DEFAULT 'acik' CHECK (durum IN ('acik', 'inceleniyor', 'cozuldu')),
  aciklama TEXT,
  olusturulma_tarihi TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  cozulme_tarihi TIMESTAMPTZ
);

CREATE TABLE odeme_niyetleri (
  id TEXT PRIMARY KEY,
  schema_version INT NOT NULL DEFAULT 1,
  idempotency_key TEXT NOT NULL UNIQUE,
  yapi_id TEXT NOT NULL,
  bolum_id TEXT,
  odeyen_kisi_id TEXT NOT NULL,
  tahakkuk_idleri TEXT[] NOT NULL,
  saglayici TEXT NOT NULL,
  saglayici_islem_id TEXT,
  tutar_kurus BIGINT NOT NULL CHECK (tutar_kurus > 0),
  komisyon_kurus BIGINT NOT NULL DEFAULT 0 CHECK (komisyon_kurus >= 0),
  vade_farki_kurus BIGINT NOT NULL DEFAULT 0 CHECK (vade_farki_kurus >= 0),
  komisyon_yapidan_kesilsin_mi BOOLEAN NOT NULL DEFAULT TRUE,
  iade_edilen_tutar_kurus BIGINT NOT NULL DEFAULT 0 CHECK (iade_edilen_tutar_kurus >= 0),
  odeme_grup_id TEXT,
  taksit_sayisi INT NOT NULL DEFAULT 1 CHECK (taksit_sayisi >= 1),
  durum TEXT NOT NULL CHECK (durum IN ('baslatildi', 'isleniyor', 'basarili', 'basarisiz', 'zamanAsimi', 'kismiIadeEdildi', 'iadeEdildi', 'chargeback')),
  olusan_tahsilat_idleri TEXT[] NOT NULL DEFAULT '{}',
  komisyon_tahsilat_idleri TEXT[] NOT NULL DEFAULT '{}', -- sanal_pos_komisyonu gider tahsilatı id'leri
  hata_kodu TEXT,
  olusturulma_tarihi TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  tamamlanma_tarihi TIMESTAMPTZ,
  CHECK (iade_edilen_tutar_kurus <= tutar_kurus + CASE WHEN komisyon_yapidan_kesilsin_mi THEN 0 ELSE komisyon_kurus END + vade_farki_kurus)
);

CREATE TABLE yapi_pos_yapilandirmalari (
  yapi_id TEXT PRIMARY KEY,
  schema_version INT NOT NULL DEFAULT 1,
  saglayici TEXT NOT NULL,
  mod TEXT NOT NULL CHECK (mod IN ('merchant', 'subMerchant')),
  durum TEXT NOT NULL DEFAULT 'bekliyor' CHECK (durum IN ('bekliyor', 'onaylandi', 'reddedildi')),
  komisyon_yapidan_kesilsin_mi BOOLEAN NOT NULL DEFAULT TRUE,
  max_taksit_sayisi INT NOT NULL DEFAULT 1 CHECK (max_taksit_sayisi BETWEEN 1 AND 12),
  alt_uye_isyeri_ref TEXT,
  ret_nedeni TEXT,
  guncellenme_tarihi TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE organizasyon_sms_bakiyeleri (
  organizasyon_id TEXT PRIMARY KEY,
  bakiye_adet BIGINT NOT NULL DEFAULT 0 CHECK (bakiye_adet >= 0),
  guncellenme_tarihi TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE sms_kontor_hareketleri (
  id TEXT PRIMARY KEY,
  organizasyon_id TEXT NOT NULL,
  yapi_id TEXT,
  tip TEXT NOT NULL CHECK (tip IN ('yukleme', 'rezerve', 'iade', 'duzeltme')),
  adet INT NOT NULL CHECK (adet <> 0),
  referans_id TEXT,
  aciklama TEXT,
  olusturan_kullanici_id TEXT NOT NULL,
  olusturulma_tarihi TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX idx_sms_kontor_org ON sms_kontor_hareketleri (organizasyon_id, olusturulma_tarihi DESC);
CREATE UNIQUE INDEX uq_odeme_niyet_saglayici_islem
  ON odeme_niyetleri (saglayici, saglayici_islem_id)
  WHERE saglayici_islem_id IS NOT NULL;

CREATE TABLE odeme_iade_hareketleri (
  id TEXT PRIMARY KEY,
  odeme_niyet_id TEXT NOT NULL REFERENCES odeme_niyetleri(id),
  saglayici_iade_id TEXT NOT NULL,
  tip TEXT NOT NULL CHECK (tip IN ('kismiIade', 'tamIade', 'chargeback')),
  tutar_kurus BIGINT NOT NULL CHECK (tutar_kurus > 0),
  olusan_tahsilat_idleri TEXT[] NOT NULL DEFAULT '{}',
  olusturulma_tarihi TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (odeme_niyet_id, saglayici_iade_id)
);

CREATE TABLE odeme_bildirimleri (
  id TEXT PRIMARY KEY,
  schema_version INT NOT NULL DEFAULT 1,
  yapi_id TEXT NOT NULL,
  bolum_id TEXT,
  gonderen_kisi_id TEXT NOT NULL,
  tahakkuk_idleri TEXT[] NOT NULL DEFAULT '{}',
  tutar_kurus BIGINT NOT NULL CHECK (tutar_kurus > 0),
  hedef_cuzdan_id TEXT NOT NULL REFERENCES cuzdanlar(id),
  dekont_path TEXT, -- Firebase Storage object path
  aciklama TEXT,
  durum TEXT NOT NULL DEFAULT 'beklemede' CHECK (durum IN ('beklemede', 'onaylandi', 'reddedildi')),
  ret_nedeni TEXT,
  odeme_grup_id TEXT,
  olusan_tahsilat_idleri TEXT[] NOT NULL DEFAULT '{}',
  degerlendiren_kullanici_id TEXT,
  islem_tarihi DATE NOT NULL,
  olusturulma_tarihi TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  degerlendirilme_tarihi TIMESTAMPTZ
);

CREATE TABLE banka_hareketleri (
  id TEXT PRIMARY KEY, -- banka_hareket_hash ile birebir aynı değer kullanılır
  schema_version INT NOT NULL DEFAULT 1,
  banka_hareket_hash TEXT NOT NULL UNIQUE,
  gun_ici_sira_no INT NOT NULL DEFAULT 1 CHECK (gun_ici_sira_no >= 1),
  yapi_id TEXT NOT NULL,
  cuzdan_id TEXT NOT NULL REFERENCES cuzdanlar(id),
  saglayici_referans_no TEXT,
  tutar_kurus BIGINT NOT NULL,
  aciklama TEXT NOT NULL,
  gonderen_adi TEXT,
  gonderen_iban TEXT,
  islem_tarihi DATE NOT NULL,
  durum TEXT NOT NULL DEFAULT 'beklemede' CHECK (durum IN ('beklemede', 'onerildi', 'eslesti', 'yokSayildi')),
  onerilen_tahakkuk_idleri TEXT[] NOT NULL DEFAULT '{}',
  eslesme_guven_skoru DOUBLE PRECISION CHECK (eslesme_guven_skoru IS NULL OR eslesme_guven_skoru BETWEEN 0.0 AND 1.0),
  odeme_grup_id TEXT,
  olusan_tahsilat_idleri TEXT[] NOT NULL DEFAULT '{}',
  olusturulma_tarihi TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  CHECK (id = banka_hareket_hash)
);

CREATE TABLE isletme_projeleri (
  id TEXT PRIMARY KEY,
  schema_version INT NOT NULL DEFAULT 1,
  yapi_id TEXT NOT NULL,
  yapi_adi TEXT NOT NULL,
  yonetici_id TEXT NOT NULL,
  karar_id TEXT,
  kesinlesti_mi BOOLEAN NOT NULL DEFAULT FALSE,
  ek_mi BOOLEAN NOT NULL DEFAULT FALSE,
  gecici_mi BOOLEAN NOT NULL DEFAULT FALSE,
  donem_baslangici DATE NOT NULL,
  donem_bitisi DATE NOT NULL,
  aidat_gunu INT NOT NULL DEFAULT 1 CHECK (aidat_gunu BETWEEN 1 AND 31),
  son_odeme_musadesi INT NOT NULL DEFAULT 5 CHECK (son_odeme_musadesi >= 0),
  faiz_orani DOUBLE PRECISION NOT NULL DEFAULT 5.0 CHECK (faiz_orani >= 0 AND faiz_orani <= 20.0),
  yasal_temerrut_faiz_orani DOUBLE PRECISION CHECK (yasal_temerrut_faiz_orani IS NULL OR (yasal_temerrut_faiz_orani >= 0 AND yasal_temerrut_faiz_orani <= 20.0)),
  ek_butce_limiti DOUBLE PRECISION CHECK (ek_butce_limiti IS NULL OR ek_butce_limiti >= 0),
  detaylar TEXT,
  resmi_pdf_path TEXT,
  aktif_mi BOOLEAN NOT NULL DEFAULT TRUE,
  olusturulma_tarihi TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  guncellenme_tarihi TIMESTAMPTZ,
  kesinlesme_tarihi TIMESTAMPTZ,
  silinme_tarihi TIMESTAMPTZ,
  CHECK (donem_bitisi >= donem_baslangici),
  -- Aynı yapı için örtüşen tarihli iki asıl aktif proje engeli (btree_gist eklentisi zorunludur)
  EXCLUDE USING gist (
    yapi_id WITH =,
    daterange(donem_baslangici, donem_bitisi, '[]') WITH &&
  ) WHERE (aktif_mi = TRUE AND ek_mi = FALSE AND silinme_tarihi IS NULL)
);

CREATE TABLE butceler (
  yapi_id TEXT PRIMARY KEY,
  schema_version INT NOT NULL DEFAULT 1,
  faiz_orani DOUBLE PRECISION NOT NULL DEFAULT 5.0 CHECK (faiz_orani >= 0 AND faiz_orani <= 20.0),
  yasal_temerrut_faiz_orani DOUBLE PRECISION CHECK (yasal_temerrut_faiz_orani IS NULL OR (yasal_temerrut_faiz_orani >= 0 AND yasal_temerrut_faiz_orani <= 20.0)),
  aidat_gunu INT NOT NULL DEFAULT 1 CHECK (aidat_gunu BETWEEN 1 AND 31),
  son_odeme_musadesi INT NOT NULL DEFAULT 5 CHECK (son_odeme_musadesi >= 0),
  donem_baslangici DATE NOT NULL,
  donem_bitisi DATE NOT NULL,
  ek_butce_limiti DOUBLE PRECISION NOT NULL DEFAULT 0.0 CHECK (ek_butce_limiti >= 0),
  istatistikler JSONB NOT NULL DEFAULT '{}'::JSONB,
  guncellenme_tarihi TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  CHECK (donem_bitisi >= donem_baslangici)
);

CREATE TABLE alt_butceler (
  id TEXT PRIMARY KEY,
  yapi_id TEXT NOT NULL REFERENCES butceler(yapi_id),
  tip TEXT NOT NULL CHECK (tip IN ('gelir', 'gider')),
  fon_turu TEXT NOT NULL DEFAULT 'isletme' CHECK (fon_turu IN ('isletme', 'yedekAkce', 'demirbas', 'kidemTazminati')),
  kategori TEXT NOT NULL,
  kategori_kodu TEXT NOT NULL,
  miktar_kurus BIGINT NOT NULL CHECK (miktar_kurus >= 0),
  tahakkuk_eden_kurus BIGINT NOT NULL DEFAULT 0 CHECK (tahakkuk_eden_kurus >= 0),
  dagitim_modeli TEXT NOT NULL CHECK (dagitim_modeli IN ('esit', 'arsaPayi', 'metrekare', 'bulunduguKatMin', 'bulunduguKatMax')),
  UNIQUE (yapi_id, tip, fon_turu, kategori_kodu, dagitim_modeli)
);

CREATE TABLE eski_butceler (
  id TEXT PRIMARY KEY,
  schema_version INT NOT NULL DEFAULT 1,
  donem_id TEXT NOT NULL,
  yapi_id TEXT NOT NULL,
  butce JSONB NOT NULL,
  arsivlenme_tarihi TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  arsivleyen_kullanici_id TEXT NOT NULL,
  UNIQUE (yapi_id, donem_id)
);

CREATE TABLE periyodik_tahakkuk_sablonlari (
  id TEXT PRIMARY KEY,
  schema_version INT NOT NULL DEFAULT 1,
  yapi_id TEXT NOT NULL,
  yonetici_id TEXT NOT NULL,
  tip TEXT NOT NULL CHECK (tip IN ('gelir', 'gider')),
  fon_turu TEXT NOT NULL DEFAULT 'isletme' CHECK (fon_turu IN ('isletme', 'yedekAkce', 'demirbas', 'kidemTazminati')),
  kategori TEXT NOT NULL,
  kategori_kodu TEXT NOT NULL,
  aciklama_sablonu TEXT NOT NULL,
  karsi_taraf_id TEXT,
  karsi_taraf_turu TEXT CHECK (karsi_taraf_turu IS NULL OR karsi_taraf_turu IN ('topluYapi', 'anaYapi', 'blok', 'bolum', 'kisi')),
  periyot TEXT NOT NULL CHECK (periyot IN ('aylik', 'ucAylik', 'altiAylik', 'yillik')),
  baslangic_donemi TEXT NOT NULL CHECK (baslangic_donemi ~ '^\d{4}-(0[1-9]|1[0-2])$'),
  bitis_donemi TEXT CHECK (bitis_donemi IS NULL OR bitis_donemi ~ '^\d{4}-(0[1-9]|1[0-2])$'),
  tetikleme_gunu INT NOT NULL DEFAULT 1 CHECK (tetikleme_gunu BETWEEN 1 AND 31),
  son_odeme_musadesi INT NOT NULL DEFAULT 5 CHECK (son_odeme_musadesi >= 0),
  dagitim_modeli TEXT CHECK (dagitim_modeli IS NULL OR dagitim_modeli IN ('esit', 'arsaPayi', 'metrekare', 'bulunduguKatMin', 'bulunduguKatMax')),
  varsayilan_sorumluluk_tipi TEXT CHECK (varsayilan_sorumluluk_tipi IS NULL OR varsayilan_sorumluluk_tipi IN ('malik', 'kiraci', 'yapi')),
  kistelyevm_uygulansin_mi BOOLEAN NOT NULL DEFAULT FALSE,
  sabit_toplam_tutar_kurus BIGINT CHECK (sabit_toplam_tutar_kurus IS NULL OR sabit_toplam_tutar_kurus > 0),
  haric_bolum_idleri TEXT[] NOT NULL DEFAULT '{}',
  aktif_mi BOOLEAN NOT NULL DEFAULT TRUE,
  son_uretilen_donem TEXT,
  olusturulma_tarihi TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  guncellenme_tarihi TIMESTAMPTZ,
  CHECK (tip <> 'gider' OR sabit_toplam_tutar_kurus IS NOT NULL),
  CHECK (tip <> 'gelir' OR varsayilan_sorumluluk_tipi IS NOT NULL),
  CHECK (tip <> 'gelir' OR sabit_toplam_tutar_kurus IS NULL OR dagitim_modeli IS NOT NULL),
  CHECK (bitis_donemi IS NULL OR bitis_donemi >= baslangic_donemi)
);

CREATE TABLE sayac_dagitim_donemleri (
  id TEXT PRIMARY KEY,
  schema_version INT NOT NULL DEFAULT 1,
  yapi_id TEXT NOT NULL,
  donem_anahtari TEXT NOT NULL,
  tip TEXT NOT NULL CHECK (tip IN ('isiPayOlcer', 'sicakSu', 'sogukSu', 'dogalgaz', 'elektrik')),
  ortak_pay_orani DOUBLE PRECISION NOT NULL DEFAULT 0.30 CHECK (ortak_pay_orani BETWEEN 0.0 AND 1.0),
  ortak_pay_dagitim_modeli TEXT NOT NULL DEFAULT 'metrekare' CHECK (ortak_pay_dagitim_modeli IN ('esit', 'arsaPayi', 'metrekare', 'bulunduguKatMin', 'bulunduguKatMax')),
  toplam_fatura_kurus BIGINT NOT NULL CHECK (toplam_fatura_kurus > 0),
  haric_bolum_idleri TEXT[] NOT NULL DEFAULT '{}',
  toplu_islem_id TEXT,
  olusturulma_tarihi TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  olusturan_kullanici_id TEXT NOT NULL
);

CREATE TABLE sayac_okumalari (
  id TEXT PRIMARY KEY,
  schema_version INT NOT NULL DEFAULT 1,
  yapi_id TEXT NOT NULL,
  dagitim_id TEXT NOT NULL REFERENCES sayac_dagitim_donemleri(id),
  bolum_id TEXT NOT NULL,
  donem_anahtari TEXT NOT NULL,
  tip TEXT NOT NULL CHECK (tip IN ('isiPayOlcer', 'sicakSu', 'sogukSu', 'dogalgaz', 'elektrik')),
  onceki_endeks DOUBLE PRECISION NOT NULL,
  son_endeks DOUBLE PRECISION NOT NULL,
  carpan DOUBLE PRECISION NOT NULL DEFAULT 1.0 CHECK (carpan > 0),
  sayac_degisti_mi BOOLEAN NOT NULL DEFAULT FALSE,
  tuketim DOUBLE PRECISION NOT NULL CHECK (tuketim >= 0),
  hesaplanan_ortak_pay_kurus BIGINT,
  hesaplanan_tuketim_pay_kurus BIGINT,
  hesaplanan_tutar_kurus BIGINT,
  okuma_tarihi TIMESTAMPTZ NOT NULL,
  okuyan_kullanici_id TEXT NOT NULL,
  UNIQUE (dagitim_id, bolum_id)
);

CREATE TABLE devir_teslim_tutanaklari (
  id TEXT PRIMARY KEY,
  schema_version INT NOT NULL DEFAULT 1,
  yapi_id TEXT NOT NULL,
  devreden_kullanici_id TEXT NOT NULL,
  devralan_kullanici_id TEXT NOT NULL,
  devir_tarihi TIMESTAMPTZ NOT NULL,
  devir_varlik_toplami_kurus BIGINT NOT NULL,
  devir_borc_toplami_kurus BIGINT NOT NULL DEFAULT 0,
  fon_bakiyeleri_kurus JSONB NOT NULL DEFAULT '{}'::JSONB,
  cuzdan_bakiyeleri_ozet_kurus JSONB NOT NULL DEFAULT '{}'::JSONB,
  acik_alacak_toplami_kurus BIGINT NOT NULL,
  acik_borc_toplami_kurus BIGINT NOT NULL,
  aktif_dava_sayisi INT NOT NULL DEFAULT 0,
  tutanak_pdf_path TEXT,
  durum TEXT NOT NULL CHECK (durum IN ('hazirlaniyor', 'onayBekliyor', 'tamamlandi', 'itirazli')),
  itiraz_aciklamasi TEXT,
  devreden_onay_tarihi TIMESTAMPTZ,
  devralan_onay_tarihi TIMESTAMPTZ,
  olusturulma_tarihi TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE kvkk_talepleri (
  id TEXT PRIMARY KEY,
  auth_uid TEXT NOT NULL,
  kisi_id TEXT NOT NULL,
  tip TEXT NOT NULL CHECK (tip IN ('export', 'erase')),
  durum TEXT NOT NULL CHECK (durum IN ('bekliyor', 'isleniyor', 'tamamlandi', 'basarisiz')),
  hukuki_saklama BOOLEAN NOT NULL DEFAULT FALSE,
  gerekce TEXT,
  hata_ozeti TEXT,
  olusturulma_tarihi TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  tamamlanma_tarihi TIMESTAMPTZ
);
CREATE INDEX idx_kvkk_talepleri_kullanici ON kvkk_talepleri (auth_uid, tip, olusturulma_tarihi DESC);

CREATE TABLE banka_ekstre_sablonlari (
  id TEXT PRIMARY KEY,
  schema_version INT NOT NULL DEFAULT 1,
  yapi_id TEXT NOT NULL REFERENCES yapilar(id),
  ad TEXT NOT NULL,
  tarih_kolonu TEXT NOT NULL,
  tutar_kolonu TEXT NOT NULL,
  aciklama_kolonu TEXT NOT NULL,
  gonderen_adi_kolonu TEXT,
  gonderen_iban_kolonu TEXT,
  referans_no_kolonu TEXT,
  kodlama TEXT NOT NULL DEFAULT 'UTF-8' CHECK (kodlama IN ('UTF-8', 'Windows-1254')),
  ondalik_ayirici TEXT NOT NULL DEFAULT ',' CHECK (ondalik_ayirici IN (',', '.')),
  tarih_formati TEXT NOT NULL DEFAULT 'GG.AA.YYYY',
  olusturan_kullanici_id TEXT NOT NULL,
  olusturulma_tarihi TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  guncellenme_tarihi TIMESTAMPTZ
);

CREATE TABLE kisi_birlestirme_log (
  id TEXT PRIMARY KEY,
  yapi_id TEXT NOT NULL REFERENCES yapilar(id),
  eski_yerel_kisi_id TEXT NOT NULL,
  yeni_global_kisi_id TEXT NOT NULL,
  islem_yapan_uid TEXT NOT NULL,
  olusturulma_tarihi TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE denetim_serhleri (
  id TEXT PRIMARY KEY,
  schema_version INT NOT NULL DEFAULT 1,
  yapi_id TEXT NOT NULL REFERENCES yapilar(id),
  ilgili_kayit_tipi TEXT NOT NULL CHECK (ilgili_kayit_tipi IN ('tahakkuk', 'tahsilat', 'banka_hareketi', 'donem_raporu')),
  ilgili_kayit_id TEXT NOT NULL,
  not_metni TEXT NOT NULL,
  belge_path TEXT,
  denetci_kullanici_id TEXT NOT NULL,
  olusturulma_tarihi TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX idx_denetim_serhleri_yapi ON denetim_serhleri (yapi_id, olusturulma_tarihi DESC);

-- Eksik 24 Çekirdek Tablonun DDL Tanımları (Kimlik, Yapı, Operasyon & Faz 4)
CREATE TABLE organizasyonlar (
  id TEXT PRIMARY KEY,
  schema_version INT NOT NULL DEFAULT 1,
  ad TEXT NOT NULL,
  vergi_dairesi TEXT NOT NULL,
  vergi_numarasi TEXT NOT NULL CHECK (char_length(vergi_numarasi) = 10),
  paket_kodu TEXT NOT NULL,
  max_yapi_sayisi INT NOT NULL CHECK (max_yapi_sayisi > 0),
  max_bolum_sayisi INT NOT NULL CHECK (max_bolum_sayisi > 0),
  sms_baslik_durumu TEXT NOT NULL DEFAULT 'onaysiz' CHECK (sms_baslik_durumu IN ('onaysiz', 'bekliyor', 'onaylandi')),
  iys_kodu TEXT,
  abonelik_bitis_tarihi TIMESTAMPTZ NOT NULL,
  aktif_mi BOOLEAN NOT NULL DEFAULT TRUE,
  olusturulma_tarihi TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  guncellenme_tarihi TIMESTAMPTZ
);

CREATE TABLE sistem_ayarlar (
  anahtar TEXT PRIMARY KEY,
  deger JSONB NOT NULL,
  aciklama TEXT,
  guncelleyen_uid TEXT,
  guncellenme_tarihi TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE kisiler (
  id TEXT PRIMARY KEY,
  schema_version INT NOT NULL DEFAULT 1,
  tipi TEXT NOT NULL CHECK (tipi IN ('gercek', 'tuzel')),
  adi TEXT NOT NULL,
  resmi_adi TEXT,
  vergi_dairesi TEXT,
  vergi_numarasi TEXT CHECK (vergi_numarasi IS NULL OR char_length(vergi_numarasi) = 10),
  birincil_iletisim TEXT,
  arama_anahtarlari TEXT[] NOT NULL DEFAULT '{}',
  yapi_id TEXT,
  yetkili_yapi_idleri TEXT[] NOT NULL DEFAULT '{}',
  ibanlari JSONB NOT NULL DEFAULT '[]'::JSONB, -- doğrudan SELECT yerine kisi_ibanlari / kisiOzetGetir RPC üzerinden rol/yapı izolasyonlu okunur
  adresi JSONB,
  foto_path TEXT,
  aktif_mi BOOLEAN NOT NULL DEFAULT TRUE,
  birlestirildi_kisi_id TEXT REFERENCES kisiler(id),
  olusturulma_tarihi TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  guncellenme_tarihi TIMESTAMPTZ,
  silinme_tarihi TIMESTAMPTZ,
  CHECK (tipi <> 'tuzel' OR (resmi_adi IS NOT NULL AND vergi_numarasi IS NOT NULL AND vergi_dairesi IS NOT NULL))
);
CREATE INDEX idx_kisiler_arama_gin ON kisiler USING GIN (arama_anahtarlari);

CREATE TABLE kisi_hassas_veriler (
  kisi_id TEXT PRIMARY KEY REFERENCES kisiler(id),
  kimlik_no TEXT CHECK (kimlik_no IS NULL OR kimlik_no ~ '^\d{11}$'),
  hukuki_saklama BOOLEAN NOT NULL DEFAULT FALSE,
  hukuki_saklama_nedeni TEXT,
  guncellenme_tarihi TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE iletisimler (
  id TEXT PRIMARY KEY,
  kisi_id TEXT NOT NULL REFERENCES kisiler(id),
  yapi_id TEXT,
  yetkili_yapi_idleri TEXT[] NOT NULL DEFAULT '{}',
  tipi TEXT NOT NULL CHECK (tipi IN ('cepTel', 'eposta', 'isTel', 'evTel', 'instagram', 'facebook', 'website')),
  deger TEXT NOT NULL,
  normalize_deger TEXT NOT NULL,
  ticari_ileti_izni BOOLEAN NOT NULL DEFAULT FALSE,
  varsayilan_mi BOOLEAN NOT NULL DEFAULT FALSE,
  dogrulandi_mi BOOLEAN NOT NULL DEFAULT FALSE,
  aktif_mi BOOLEAN NOT NULL DEFAULT TRUE,
  olusturulma_tarihi TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  dogrulanma_tarihi TIMESTAMPTZ,
  guncellenme_tarihi TIMESTAMPTZ
);

CREATE TABLE kisi_tanimlayicilar (
  id TEXT PRIMARY KEY,
  tip TEXT NOT NULL CHECK (tip IN ('telefon', 'eposta', 'google', 'apple')),
  normalize_deger TEXT NOT NULL,
  kisi_id TEXT NOT NULL REFERENCES kisiler(id),
  yapi_id TEXT,
  organizasyon_id TEXT REFERENCES organizasyonlar(id),
  kullanici_id TEXT,
  dogrulandi_mi BOOLEAN NOT NULL DEFAULT FALSE,
  olusturulma_tarihi TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  son_kullanim_tarihi TIMESTAMPTZ
);

CREATE TABLE kullanicilar (
  id TEXT PRIMARY KEY, -- Firebase Auth UID
  schema_version INT NOT NULL DEFAULT 1,
  kisi_id TEXT NOT NULL UNIQUE REFERENCES kisiler(id),
  ana_tanimlayici TEXT NOT NULL,
  durum TEXT NOT NULL DEFAULT 'onayBekliyor' CHECK (durum IN ('onayBekliyor', 'aktif', 'askiyaAlindi', 'engellendi', 'silindi')),
  basarisiz_giris_sayisi INT NOT NULL DEFAULT 0,
  kilitlenme_bitis_tarihi TIMESTAMPTZ,
  kvkk_onaylandi_mi BOOLEAN NOT NULL DEFAULT FALSE,
  kullanim_kosullari_onaylandi_mi BOOLEAN NOT NULL DEFAULT FALSE,
  aydinlatma_versiyonu TEXT,
  acik_riza_versiyonu TEXT,
  hukuki_onay_tarihi TIMESTAMPTZ,
  tercihler JSONB NOT NULL DEFAULT '{}'::JSONB,
  son_giris_tarihi TIMESTAMPTZ,
  son_giris_ip TEXT,
  olusturulma_tarihi TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  guncellenme_tarihi TIMESTAMPTZ
);

CREATE TABLE kullanici_cihazlari (
  kullanici_id TEXT NOT NULL REFERENCES kullanicilar(id) ON DELETE CASCADE,
  cihaz_id TEXT NOT NULL,
  fcm_token TEXT NOT NULL,
  platform TEXT NOT NULL CHECK (platform IN ('ios', 'android', 'web')),
  cihaz_modeli TEXT,
  os_surumu TEXT,
  son_guncelleme_tarihi TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  PRIMARY KEY (kullanici_id, cihaz_id)
);

CREATE TABLE kisi_davetler (
  id TEXT PRIMARY KEY,
  schema_version INT NOT NULL DEFAULT 1,
  yapi_id TEXT NOT NULL REFERENCES yapilar(id),
  kisi_id TEXT NOT NULL REFERENCES kisiler(id),
  davet_eden_kullanici_id TEXT NOT NULL,
  hedef_tip TEXT NOT NULL CHECK (hedef_tip IN ('telefon', 'eposta', 'google', 'apple')),
  hedef_normalize_deger TEXT NOT NULL,
  davet_kodu_hash TEXT NOT NULL,
  deneme_sayisi INT NOT NULL DEFAULT 0,
  max_deneme_sayisi INT NOT NULL DEFAULT 5,
  durum TEXT NOT NULL DEFAULT 'bekliyor' CHECK (durum IN ('bekliyor', 'kabulEdildi', 'iptalEdildi', 'zamaniDoldu')),
  olusturulma_tarihi TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  son_gecerlilik_tarihi TIMESTAMPTZ NOT NULL,
  kabul_tarihi TIMESTAMPTZ
);

CREATE TABLE yapilar (
  id TEXT PRIMARY KEY,
  schema_version INT NOT NULL DEFAULT 1,
  ad TEXT NOT NULL CHECK (char_length(ad) BETWEEN 2 AND 120),
  tip TEXT NOT NULL CHECK (tip IN ('toplu', 'ana')),
  tur TEXT NOT NULL CHECK (tur IN ('site', 'blok', 'apartman', 'tesis')),
  ust_yapi_id TEXT REFERENCES yapilar(id),
  organizasyon_id TEXT REFERENCES organizasyonlar(id),
  yonetici_id TEXT NOT NULL,
  banka_hesaplari JSONB NOT NULL DEFAULT '[]'::JSONB,
  iletisim_kisisi_id TEXT REFERENCES kisiler(id),
  iletisim_kisi_adi TEXT,
  adres JSONB,
  arsa_payi INT,
  arsa_payda INT,
  arsa_alani DOUBLE PRECISION NOT NULL CHECK (arsa_alani > 0),
  vergi_dairesi TEXT,
  vergi_numarasi TEXT CHECK (vergi_numarasi IS NULL OR char_length(vergi_numarasi) = 10),
  dosya_no TEXT,
  blok_sayisi INT NOT NULL DEFAULT 0,
  toplam_bolum_sayisi INT NOT NULL DEFAULT 0,
  temsilci_idleri TEXT[] NOT NULL DEFAULT '{}',
  denetci_idleri TEXT[] NOT NULL DEFAULT '{}',
  gorevli_idleri TEXT[] NOT NULL DEFAULT '{}',
  aktif_proje_bitis_tarihi DATE,
  aktif_proje_gecici_mi BOOLEAN NOT NULL DEFAULT FALSE,
  aidat_bedeli_kurus BIGINT,
  arama_anahtarlari TEXT[] NOT NULL DEFAULT '{}',
  gecikmis_alacak_kurus BIGINT NOT NULL DEFAULT 0,
  gecikmis_borc_kurus BIGINT NOT NULL DEFAULT 0,
  acik_talep_sayisi INT NOT NULL DEFAULT 0,
  aktif_dava_sayisi INT NOT NULL DEFAULT 0,
  ayarlar JSONB NOT NULL DEFAULT '{}'::JSONB,
  aktif_mi BOOLEAN NOT NULL DEFAULT TRUE,
  olusturulma_tarihi TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  guncellenme_tarihi TIMESTAMPTZ,
  silinme_tarihi TIMESTAMPTZ,
  kurulus_tarihi TIMESTAMPTZ,
  CHECK (tur <> 'site' OR tip = 'toplu'),
  CHECK (tur NOT IN ('blok', 'apartman') OR tip = 'ana'),
  CHECK (tur <> 'blok' OR ust_yapi_id IS NOT NULL)
);
CREATE INDEX idx_yapilar_arama_gin ON yapilar USING GIN (arama_anahtarlari);

CREATE TABLE bolumler (
  id TEXT PRIMARY KEY,
  schema_version INT NOT NULL DEFAULT 1,
  yapi_id TEXT NOT NULL REFERENCES yapilar(id),
  bolum_numarasi INT NOT NULL CHECK (bolum_numarasi > 0),
  kapi_numarasi TEXT,
  tasinmaz_no TEXT,
  arsa_payi INT NOT NULL CHECK (arsa_payi > 0),
  arsa_payda INT,
  tip TEXT NOT NULL CHECK (tip IN ('daire', 'isYeri', 'ticariOrtakAlan')),
  kat INT,
  alan_net DOUBLE PRECISION,
  alan_brut DOUBLE PRECISION,
  oda_sayisi TEXT,
  iletisim_kisisi_id TEXT REFERENCES kisiler(id),
  iletisim_kisi_adi TEXT,
  varsayilan_borc_sorumlu_malik_id TEXT REFERENCES kisiler(id),
  aktif_malikler JSONB NOT NULL DEFAULT '[]'::JSONB,
  aktif_kiracilar JSONB NOT NULL DEFAULT '[]'::JSONB,
  aktif_hane_halki JSONB NOT NULL DEFAULT '[]'::JSONB,
  plaka_bilgileri TEXT[] NOT NULL DEFAULT '{}',
  arama_anahtarlari TEXT[] NOT NULL DEFAULT '{}',
  doluluk_durumu TEXT NOT NULL DEFAULT 'dolu' CHECK (doluluk_durumu IN ('dolu', 'bos', 'tadilatta')),
  aidat_bedeli_kurus BIGINT NOT NULL DEFAULT 0 CHECK (aidat_bedeli_kurus >= 0),
  gecikmis_bakiye_kurus BIGINT NOT NULL DEFAULT 0 CHECK (gecikmis_bakiye_kurus >= 0),
  en_eski_gecikmis_son_odeme DATE,
  acik_talep_sayisi INT NOT NULL DEFAULT 0,
  aktif_dava_sayisi INT NOT NULL DEFAULT 0,
  aktif_mi BOOLEAN NOT NULL DEFAULT TRUE,
  olusturulma_tarihi TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  guncellenme_tarihi TIMESTAMPTZ,
  silinme_tarihi TIMESTAMPTZ,
  UNIQUE (yapi_id, bolum_numarasi)
);
CREATE INDEX idx_bolumler_plaka_gin ON bolumler USING GIN (plaka_bilgileri);
CREATE INDEX idx_bolumler_arama_gin ON bolumler USING GIN (arama_anahtarlari);

CREATE TABLE kisi_roller (
  id TEXT PRIMARY KEY,
  schema_version INT NOT NULL DEFAULT 1,
  kisi_id TEXT NOT NULL REFERENCES kisiler(id),
  yapi_id TEXT NOT NULL REFERENCES yapilar(id),
  birim_id TEXT NOT NULL,
  birim_tipi TEXT NOT NULL CHECK (birim_tipi IN ('topluYapi', 'anaYapi', 'blok', 'bolum')),
  rol_tipi TEXT NOT NULL CHECK (rol_tipi IN ('yonetici', 'denetci', 'temsilci', 'malik', 'kiraci', 'sakin', 'personel', 'tedarikci', 'avukat')),
  gorev_alani TEXT CHECK (gorev_alani IS NULL OR gorev_alani IN ('guvenlik', 'teknik', 'temizlik', 'danisma')),
  kurul_uyesi_mi BOOLEAN NOT NULL DEFAULT FALSE,
  cari_gorunen_ad TEXT,
  aktif_mi BOOLEAN NOT NULL DEFAULT TRUE,
  baslangic_tarihi TIMESTAMPTZ NOT NULL,
  bitis_tarihi TIMESTAMPTZ,
  atayan_kisi_id TEXT REFERENCES kisiler(id),
  aciklama TEXT,
  olusturulma_tarihi TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  CHECK (rol_tipi <> 'temsilci' OR birim_tipi = 'blok'),
  CHECK (rol_tipi <> 'personel' OR gorev_alani IS NOT NULL)
);
CREATE INDEX idx_kisi_roller_kisi_aktif ON kisi_roller (kisi_id, aktif_mi);
CREATE INDEX idx_kisi_roller_yapi_aktif ON kisi_roller (yapi_id, aktif_mi);

CREATE TABLE gecmis_sakinler (
  id TEXT PRIMARY KEY,
  schema_version INT NOT NULL DEFAULT 1,
  yapi_id TEXT NOT NULL REFERENCES yapilar(id),
  bolum_id TEXT NOT NULL REFERENCES bolumler(id),
  sakin JSONB NOT NULL,
  ayrilma_nedeni TEXT,
  arsivlenme_tarihi TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE talepler (
  id TEXT PRIMARY KEY,
  schema_version INT NOT NULL DEFAULT 1,
  yapi_id TEXT NOT NULL REFERENCES yapilar(id),
  bolum_id TEXT REFERENCES bolumler(id),
  olusturan_kisi_id TEXT NOT NULL REFERENCES kisiler(id),
  atanan_gorevli_id TEXT REFERENCES kisiler(id),
  baslik TEXT NOT NULL CHECK (char_length(baslik) BETWEEN 3 AND 120),
  aciklama TEXT NOT NULL CHECK (char_length(aciklama) BETWEEN 5 AND 1000),
  kategori TEXT NOT NULL DEFAULT 'ariza' CHECK (kategori IN ('ariza', 'sikayet', 'istek', 'blok_notu')),
  oncelik TEXT NOT NULL DEFAULT 'normal' CHECK (oncelik IN ('dusuk', 'normal', 'yuksek', 'acil')),
  durum TEXT NOT NULL DEFAULT 'acik' CHECK (durum IN ('acik', 'inceleniyor', 'islemde', 'yanitlandi', 'cozuldu', 'kapatildi')),
  yanit_metni TEXT,
  yanit_tarihi TIMESTAMPTZ,
  foto_paths TEXT[] NOT NULL DEFAULT '{}',
  fatura_path TEXT,
  mazeret_notu TEXT,
  tahakkuk_id TEXT,
  olusturulma_tarihi TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  guncellenme_tarihi TIMESTAMPTZ,
  kapatilma_tarihi TIMESTAMPTZ
);

CREATE TABLE davalar (
  id TEXT PRIMARY KEY,
  schema_version INT NOT NULL DEFAULT 1,
  yapi_id TEXT NOT NULL REFERENCES yapilar(id),
  bolum_id TEXT REFERENCES bolumler(id),
  bagli_tahakkuk_idleri TEXT[] NOT NULL, -- dizi bütünlüğü davaAcVeTahakkukBagla/davayaTahakkukEkle RPC ve tahakkuklar.dava_id FK'sı ile korunur
  dosya_no TEXT,
  mahkeme_adi TEXT,
  avukat_kisi_id TEXT REFERENCES kisiler(id),
  durum TEXT NOT NULL CHECK (durum IN ('hazirlik', 'icraTakibi', 'davaAcildi', 'istinaf', 'sonuclandi', 'tahsilEdildi', 'reddedildi', 'feragat', 'sulh')),
  onerilen_durum TEXT CHECK (onerilen_durum IS NULL OR onerilen_durum IN ('hazirlik', 'icraTakibi', 'davaAcildi', 'istinaf', 'sonuclandi', 'tahsilEdildi', 'reddedildi', 'feragat', 'sulh')),
  onerilen_durum_aciklama TEXT,
  onerilen_masraf_kurus BIGINT CHECK (onerilen_masraf_kurus IS NULL OR onerilen_masraf_kurus > 0),
  onerilen_tahakkuk_idleri TEXT[] NOT NULL DEFAULT '{}',
  baslangic_tarihi DATE NOT NULL,
  yasal_temerrut_faiz_orani DOUBLE PRECISION NOT NULL CHECK (yasal_temerrut_faiz_orani >= 0 AND yasal_temerrut_faiz_orani <= 20.0),
  aciklama TEXT,
  olusturulma_tarihi TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  guncellenme_tarihi TIMESTAMPTZ,
  kapanis_tarihi TIMESTAMPTZ
);

CREATE TABLE kararlar (
  id TEXT PRIMARY KEY,
  schema_version INT NOT NULL DEFAULT 1,
  yapi_id TEXT NOT NULL REFERENCES yapilar(id),
  tur TEXT NOT NULL CHECK (tur IN ('genelKurul', 'olaganustuGenelKurul', 'yonetimKurulu', 'denetimKurulu', 'temsilcilerKurulu')),
  karar_no TEXT NOT NULL,
  baslik TEXT NOT NULL,
  ozet TEXT NOT NULL,
  resmi_pdf_path TEXT,
  karar_tarihi DATE NOT NULL,
  olusturulma_tarihi TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (yapi_id, karar_no)
);

CREATE TABLE duyurular (
  id TEXT PRIMARY KEY,
  schema_version INT NOT NULL DEFAULT 1,
  yapi_id TEXT NOT NULL REFERENCES yapilar(id),
  hedef_bolum_idleri TEXT[] NOT NULL DEFAULT '{}',
  baslik TEXT NOT NULL CHECK (char_length(baslik) BETWEEN 3 AND 150),
  icerik TEXT NOT NULL CHECK (char_length(icerik) BETWEEN 5 AND 5000),
  karar_id TEXT REFERENCES kararlar(id),
  olusturan_kullanici_id TEXT NOT NULL,
  yayin_tarihi TIMESTAMPTZ NOT NULL,
  gecerlilik_bitisi TIMESTAMPTZ,
  CHECK (gecerlilik_bitisi IS NULL OR gecerlilik_bitisi >= yayin_tarihi)
);

-- `blok_notlari` sadeleştirme kapsamında `talepler` tablosuna (`kategori = 'blok_notu'`) birleştirilmiştir.

CREATE TABLE belgeler (
  id TEXT PRIMARY KEY,
  schema_version INT NOT NULL DEFAULT 1,
  yapi_id TEXT NOT NULL REFERENCES yapilar(id),
  tur TEXT NOT NULL CHECK (tur IN ('yonetimPlani', 'sigortaPolicesi', 'bakimSozlesmesi', 'periyodikRapor', 'sertifika', 'diger')),
  baslik TEXT NOT NULL,
  aciklama TEXT,
  tedarikci_kisi_id TEXT REFERENCES kisiler(id),
  sablon_id TEXT,
  dosya_path TEXT NOT NULL,
  baslangic_tarihi DATE,
  son_gecerlilik_tarihi DATE,
  uyari_oncesi_gun INT NOT NULL DEFAULT 30 CHECK (uyari_oncesi_gun BETWEEN 1 AND 180),
  olusturulma_tarihi TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  CHECK (son_gecerlilik_tarihi IS NULL OR baslangic_tarihi IS NULL OR son_gecerlilik_tarihi >= baslangic_tarihi)
);

CREATE TABLE genel_kurullar (
  id TEXT PRIMARY KEY,
  schema_version INT NOT NULL DEFAULT 1,
  yapi_id TEXT NOT NULL REFERENCES yapilar(id),
  tur TEXT NOT NULL CHECK (tur IN ('genelKurul', 'olaganustuGenelKurul', 'yonetimKurulu', 'denetimKurulu', 'temsilcilerKurulu')),
  toplanti_tarihi TIMESTAMPTZ NOT NULL,
  toplanti_yeri TEXT,
  gundem_maddeleri TEXT[] NOT NULL,
  katilan_bolum_idleri TEXT[] NOT NULL DEFAULT '{}',
  hazirun_pdf_path TEXT,
  karar_id TEXT REFERENCES kararlar(id),
  olusturulma_tarihi TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE vekalet_kayitlari (
  id TEXT PRIMARY KEY,
  genel_kurul_id TEXT NOT NULL REFERENCES genel_kurullar(id),
  yapi_id TEXT NOT NULL REFERENCES yapilar(id),
  bolum_id TEXT NOT NULL REFERENCES bolumler(id),
  malik_kisi_id TEXT NOT NULL REFERENCES kisiler(id),
  vekil_kisi_id TEXT NOT NULL REFERENCES kisiler(id),
  belge_path TEXT,
  olusturulma_tarihi TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  CHECK (malik_kisi_id <> vekil_kisi_id)
);

CREATE TABLE anketler (
  id TEXT PRIMARY KEY,
  schema_version INT NOT NULL DEFAULT 1,
  yapi_id TEXT NOT NULL REFERENCES yapilar(id),
  baslik TEXT NOT NULL,
  secenekler TEXT[] NOT NULL CHECK (array_length(secenekler, 1) BETWEEN 2 AND 10),
  arsa_payi_agirlikli_mi BOOLEAN NOT NULL DEFAULT FALSE,
  hedef_roller TEXT[] NOT NULL DEFAULT ARRAY['malik'],
  bitis_tarihi TIMESTAMPTZ NOT NULL,
  aktif_mi BOOLEAN NOT NULL DEFAULT TRUE,
  olusturulma_tarihi TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE anket_oylari (
  anket_id TEXT NOT NULL REFERENCES anketler(id),
  bolum_id TEXT NOT NULL REFERENCES bolumler(id),
  yapi_id TEXT NOT NULL REFERENCES yapilar(id),
  oy_veren_kisi_id TEXT NOT NULL REFERENCES kisiler(id),
  secenek_index INT NOT NULL CHECK (secenek_index >= 0),
  agirlik DOUBLE PRECISION NOT NULL DEFAULT 1.0 CHECK (agirlik > 0),
  oy_tarihi TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  PRIMARY KEY (anket_id, bolum_id)
);

CREATE TABLE guvenlik_kayitlari (
  id TEXT PRIMARY KEY,
  schema_version INT NOT NULL DEFAULT 1,
  yapi_id TEXT NOT NULL REFERENCES yapilar(id),
  bolum_id TEXT REFERENCES bolumler(id),
  tip TEXT NOT NULL CHECK (tip IN ('ziyaretciGiris', 'ziyaretciCikis', 'kargoTeslim')),
  iliskili_kayit_id TEXT REFERENCES guvenlik_kayitlari(id),
  ad_soyad TEXT,
  plaka TEXT,
  aciklama TEXT,
  kaydeden_kullanici_id TEXT NOT NULL,
  islem_zamani TIMESTAMPTZ NOT NULL,
  olusturulma_tarihi TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX idx_guvenlik_yapi_zaman ON guvenlik_kayitlari (yapi_id, islem_zamani DESC);

CREATE TABLE rapor_isleri (
  id TEXT PRIMARY KEY,
  schema_version INT NOT NULL DEFAULT 1,
  yapi_id TEXT NOT NULL REFERENCES yapilar(id),
  olusturan_kullanici_id TEXT NOT NULL,
  rapor_tipi TEXT NOT NULL CHECK (rapor_tipi IN ('kmkIsletmeDefteri', 'bolumEkstresi', 'donemOzeti', 'altButceOzet', 'blokOzet', 'icraOdemeEmri', 'devirTeslimTutanagi')),
  format TEXT NOT NULL CHECK (format IN ('pdf', 'xlsx')),
  durum TEXT NOT NULL DEFAULT 'sirada' CHECK (durum IN ('sirada', 'isleniyor', 'tamamlandi', 'basarisiz')),
  dosya_path TEXT,
  hata_mesaji TEXT,
  olusturulma_tarihi TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  tamamlanma_tarihi TIMESTAMPTZ,
  expires_at TIMESTAMPTZ
);
ALTER TABLE rapor_isleri ENABLE ROW LEVEL SECURITY;
CREATE POLICY rapor_isleri_select ON rapor_isleri FOR SELECT USING (
  olusturan_kullanici_id = app_auth_uid()
  OR app_is_yapi_yonetici_aktif(yapi_id)
);

-- Denetim kayıtları PII allowlist maskeleme fonksiyonu (allowlist dışı alanlar elenir)
CREATE OR REPLACE FUNCTION mask_sensitive_fields(p_input JSONB) RETURNS JSONB LANGUAGE plpgsql IMMUTABLE AS $$
DECLARE
  v_allow TEXT[] := ARRAY[
    'id','yapiId','bolumId','tutarKurus','farkKurus','durum','kategoriKodu',
    'kararId','kararDurumu','kendiIslemiMi','orgYoneticiMudahalesi','yontem',
    'fonTuru','zamani','sonOdeme','islemTipi','etkilenenSayisi','grupModu'
  ];
  v_result JSONB := '{}'::JSONB;
  v_key TEXT;
  v_val JSONB;
BEGIN
  IF p_input IS NULL OR jsonb_typeof(p_input) <> 'object' THEN
    RETURN p_input;
  END IF;
  FOR v_key, v_val IN SELECT * FROM jsonb_each(p_input) LOOP
    IF v_key IN ('tckn', 'kimlikNo') THEN
      v_result := jsonb_set(v_result, ARRAY[v_key], '"***********"'::JSONB);
    ELSIF v_key IN ('ibanNo', 'gonderenIban') AND jsonb_typeof(v_val) = 'string' THEN
      v_result := jsonb_set(v_result, ARRAY[v_key], to_jsonb(left(v_val #>> '{}', 4) || '****' || right(v_val #>> '{}', 4)));
    ELSIF v_key IN ('telefon', 'birincilIletisim') THEN
      v_result := jsonb_set(v_result, ARRAY[v_key], '"05** *** ** **"'::JSONB);
    ELSIF v_key = 'eposta' THEN
      v_result := jsonb_set(v_result, ARRAY[v_key], '"***@***"'::JSONB);
    ELSIF v_key IN ('acikAdres', 'dekontPath') THEN
      v_result := jsonb_set(v_result, ARRAY[v_key], '"[MASKED]"'::JSONB);
    ELSIF v_key = ANY(v_allow) THEN
      v_result := jsonb_set(v_result, ARRAY[v_key], mask_sensitive_fields(v_val));
    END IF;
  END LOOP;
  RETURN v_result;
END;
$$;

-- Faz 1 varsayılan feature flag seed örneği
INSERT INTO sistem_ayarlar (anahtar, deger, aciklama) VALUES
  ('faz2OtomasyonAktif', 'false'::JSONB, 'Periyodik üretim, gece faiz, avans, POS ve banka ekstresi'),
  ('faz3HukukKurumsalAktif', 'false'::JSONB, 'Dava/icra, tahsilatDuzelt replay, tam devir-teslim'),
  ('sayacAktif', 'false'::JSONB, 'Faz 4 sayaç okuma ve tüketim dağıtımı'),
  ('genelKurulAktif', 'false'::JSONB, 'Faz 4 genel kurul ve hazirun'),
  ('anketAktif', 'false'::JSONB, 'Faz 4 anket modülü'),
  ('guvenlikAktif', 'false'::JSONB, 'Faz 4 güvenlik, ziyaretçi ve plaka sorgu'),
  ('rezervasyonAktif', 'false'::JSONB, 'Faz 4 ortak alan rezervasyonu'),
  ('saasOrgAktif', 'false'::JSONB, 'Faz 4 çoklu organizasyon / SaaS'),
  ('bakimModu', 'false'::JSONB, 'Genel bakım modu kill-switch'),
  ('sanalPosAktif', 'false'::JSONB, 'Sanal POS kill-switch'),
  ('smsGonderimAktif', 'false'::JSONB, 'SMS gönderim kill-switch'),
  ('epostaGonderimAktif', 'false'::JSONB, 'E-posta gönderim kill-switch'),
  ('periyodikUretimAktif', 'false'::JSONB, 'Periyodik tahakkuk cron kill-switch')
ON CONFLICT (anahtar) DO NOTHING;

-- Not: Yukarıdaki tablolarda `id` ve `yapi_id` FK bağlantıları tek veritabanı ACID bütünlüğünü sağlar;
-- mükerrer `ALTER TABLE` FK eklemeleri kaldırılmıştır.

-- Append-only koruma trigger'ları (tahakkuklar, tahsilatlar, avans_hareketleri, faiz_indirimleri, denetim_kayitlari, mutabakat_uyarilari)
CREATE OR REPLACE FUNCTION prevent_delete() RETURNS TRIGGER LANGUAGE plpgsql AS $$
BEGIN
  RAISE EXCEPTION 'APPEND_ONLY_DELETE_FORBIDDEN: % tablosundan kayıt silinemez', TG_TABLE_NAME;
END;
$$;
CREATE TRIGGER trg_no_delete_tahakkuk BEFORE DELETE ON tahakkuklar FOR EACH ROW EXECUTE FUNCTION prevent_delete();
CREATE TRIGGER trg_no_delete_tahsilat BEFORE DELETE ON tahsilatlar FOR EACH ROW EXECUTE FUNCTION prevent_delete();
CREATE TRIGGER trg_no_delete_avans_hareket BEFORE DELETE ON avans_hareketleri FOR EACH ROW EXECUTE FUNCTION prevent_delete();
CREATE TRIGGER trg_no_delete_faiz_indirim BEFORE DELETE ON faiz_indirimleri FOR EACH ROW EXECUTE FUNCTION prevent_delete();
CREATE TRIGGER trg_no_delete_denetim BEFORE DELETE ON denetim_kayitlari FOR EACH ROW EXECUTE FUNCTION prevent_delete();
CREATE TRIGGER trg_no_delete_mutabakat BEFORE DELETE ON mutabakat_uyarilari FOR EACH ROW EXECUTE FUNCTION prevent_delete();
CREATE TRIGGER trg_no_delete_odeme_iade BEFORE DELETE ON odeme_iade_hareketleri FOR EACH ROW EXECUTE FUNCTION prevent_delete();

-- Salt-eklenir (append-only) tablolarda UPDATE engeli
CREATE OR REPLACE FUNCTION prevent_update() RETURNS TRIGGER LANGUAGE plpgsql AS $$
BEGIN
  RAISE EXCEPTION 'APPEND_ONLY_UPDATE_FORBIDDEN: % tablosundaki kayıt güncellenemez', TG_TABLE_NAME;
END;
$$;
CREATE TRIGGER trg_no_update_avans_hareket BEFORE UPDATE ON avans_hareketleri FOR EACH ROW EXECUTE FUNCTION prevent_update();
CREATE TRIGGER trg_no_update_faiz_indirim BEFORE UPDATE ON faiz_indirimleri FOR EACH ROW EXECUTE FUNCTION prevent_update();
CREATE TRIGGER trg_no_update_denetim BEFORE UPDATE ON denetim_kayitlari FOR EACH ROW EXECUTE FUNCTION prevent_update();
CREATE TRIGGER trg_no_update_odeme_iade BEFORE UPDATE ON odeme_iade_hareketleri FOR EACH ROW EXECUTE FUNCTION prevent_update();

-- Mahsup tahsilatlarında kontrollü düzeltme yasağı (ters kayıt zorunludur)
CREATE OR REPLACE FUNCTION prevent_mahsup_tahsilat_update() RETURNS TRIGGER LANGUAGE plpgsql AS $$
BEGIN
  IF OLD.yontem = 'mahsup' THEN
    RAISE EXCEPTION 'MAHSUP_UPDATE_FORBIDDEN: mahsup tahsilatları güncellenemez, ters kayıt kullanılmalıdır';
  END IF;
  RETURN NEW;
END;
$$;
CREATE TRIGGER trg_no_update_mahsup_tahsilat BEFORE UPDATE ON tahsilatlar FOR EACH ROW EXECUTE FUNCTION prevent_mahsup_tahsilat_update();

-- Tahsilat değişmez alan koruma trigger'ı
CREATE OR REPLACE FUNCTION prevent_tahsilat_immutable_update() RETURNS TRIGGER LANGUAGE plpgsql AS $$
BEGIN
  IF (OLD.id, OLD.yapi_id, OLD.bolum_id, OLD.tahakkuk_id, OLD.odeme_grup_id, OLD.iliskili_tahsilat_id, OLD.idempotency_key,
      OLD.yontem, OLD.mahsup_tipi, OLD.ters_kayit_mi, OLD.fon_turu, OLD.olusturan_kullanici_id, OLD.olusturulma_tarihi)
     IS DISTINCT FROM
     (NEW.id, NEW.yapi_id, NEW.bolum_id, NEW.tahakkuk_id, NEW.odeme_grup_id, NEW.iliskili_tahsilat_id, NEW.idempotency_key,
      NEW.yontem, NEW.mahsup_tipi, NEW.ters_kayit_mi, NEW.fon_turu, NEW.olusturan_kullanici_id, NEW.olusturulma_tarihi) THEN
    RAISE EXCEPTION 'IMMUTABLE_FIELD_UPDATE_FORBIDDEN: tahsilatlar kimlik/yöntem/fon/grup alanları değiştirilemez';
  END IF;
  RETURN NEW;
END;
$$;
CREATE TRIGGER trg_immutable_tahsilat BEFORE UPDATE ON tahsilatlar FOR EACH ROW EXECUTE FUNCTION prevent_tahsilat_immutable_update();

-- Banka hareketi değişmez alan koruma trigger'ı (gonderen_adi/gonderen_iban KVKK anonimleştirme için istisna tutulur)
CREATE OR REPLACE FUNCTION prevent_banka_hareket_immutable_update() RETURNS TRIGGER LANGUAGE plpgsql AS $$
BEGIN
  IF (OLD.id, OLD.banka_hareket_hash, OLD.gun_ici_sira_no, OLD.yapi_id, OLD.cuzdan_id, OLD.tutar_kurus, OLD.islem_tarihi, OLD.olusturulma_tarihi)
     IS DISTINCT FROM
     (NEW.id, NEW.banka_hareket_hash, NEW.gun_ici_sira_no, NEW.yapi_id, NEW.cuzdan_id, NEW.tutar_kurus, NEW.islem_tarihi, NEW.olusturulma_tarihi) THEN
    RAISE EXCEPTION 'IMMUTABLE_FIELD_UPDATE_FORBIDDEN: banka_hareketleri finansal/hash/tarih alanları değiştirilemez';
  END IF;
  RETURN NEW;
END;
$$;
CREATE TRIGGER trg_immutable_banka_hareket BEFORE UPDATE ON banka_hareketleri FOR EACH ROW EXECUTE FUNCTION prevent_banka_hareket_immutable_update();

-- Tahakkuk değişmez alan koruma trigger'ı (kisiBirlestir RPC yalnızca sorumlu_kisi_id güncellemesine izin verir)
CREATE OR REPLACE FUNCTION prevent_tahakkuk_immutable_update() RETURNS TRIGGER LANGUAGE plpgsql AS $$
DECLARE
  allow_kisi_merge BOOLEAN := current_setting('app.kisi_merge_mode', true) = 'true';
BEGIN
  IF (OLD.id, OLD.yapi_id, OLD.karsi_yapi_id, OLD.bolum_id, OLD.kaynak_id, OLD.kaynak_turu, OLD.kaynak_adi, OLD.hedef_id, OLD.hedef_turu, OLD.hedef_adi,
      OLD.sorumluluk_tipi, OLD.alt_butce_id, OLD.karsi_alt_butce_id, OLD.dagitim_modeli, OLD.sablon_id, OLD.donem_anahtari,
      OLD.kistelyevm_sira_no, OLD.kistelyevm_duzeltme_mi, OLD.toplu_islem_id, OLD.faiz_orani, OLD.acilis_devri_mi, OLD.butce_disi_mi,
      OLD.tutar_kurus, OLD.fon_turu, OLD.kategori_kodu, OLD.aciklama, OLD.zamani, OLD.son_odeme, OLD.ters_kayit_mi, OLD.iliskili_tahakkuk_id,
      OLD.olusturan_kullanici_id, OLD.olusturulma_tarihi)
     IS DISTINCT FROM
     (NEW.id, NEW.yapi_id, NEW.karsi_yapi_id, NEW.bolum_id, NEW.kaynak_id, NEW.kaynak_turu, NEW.kaynak_adi, NEW.hedef_id, NEW.hedef_turu, NEW.hedef_adi,
      NEW.sorumluluk_tipi, NEW.alt_butce_id, NEW.karsi_alt_butce_id, NEW.dagitim_modeli, NEW.sablon_id, NEW.donem_anahtari,
      NEW.kistelyevm_sira_no, NEW.kistelyevm_duzeltme_mi, NEW.toplu_islem_id, NEW.faiz_orani, NEW.acilis_devri_mi, NEW.butce_disi_mi,
      NEW.tutar_kurus, NEW.fon_turu, NEW.kategori_kodu, NEW.aciklama, NEW.zamani, NEW.son_odeme, NEW.ters_kayit_mi, NEW.iliskili_tahakkuk_id,
      NEW.olusturan_kullanici_id, NEW.olusturulma_tarihi) THEN
    RAISE EXCEPTION 'IMMUTABLE_FIELD_UPDATE_FORBIDDEN: tahakkuklar kimlik/tutar/taraf/sorumluluk/şablon/bütçe/açıklama alanları değiştirilemez';
  END IF;
  IF OLD.karar_id IS NOT NULL AND OLD.karar_id IS DISTINCT FROM NEW.karar_id THEN
    RAISE EXCEPTION 'IMMUTABLE_FIELD_UPDATE_FORBIDDEN: atanmış karar_id sonradan değiştirilemez';
  END IF;
  IF (OLD.sorumlu_kisi_id IS DISTINCT FROM NEW.sorumlu_kisi_id) AND NOT allow_kisi_merge THEN
    RAISE EXCEPTION 'IMMUTABLE_FIELD_UPDATE_FORBIDDEN: sorumlu_kisi_id yalnızca kisiBirlestir RPC ile güncellenebilir';
  END IF;
  RETURN NEW;
END;
$$;
CREATE TRIGGER trg_immutable_tahakkuk BEFORE UPDATE ON tahakkuklar FOR EACH ROW EXECUTE FUNCTION prevent_tahakkuk_immutable_update();

-- RLS şablonları (tüm finansal ve sistem tablolarında ENABLE ROW LEVEL SECURITY zorunludur)
ALTER TABLE tahakkuklar ENABLE ROW LEVEL SECURITY;
ALTER TABLE idempotency_keys ENABLE ROW LEVEL SECURITY;

-- Sistem tabloları istemciye tamamen kapalı (deny-all; yalnızca service_role erişir)
CREATE POLICY idempotency_deny_all ON idempotency_keys FOR ALL USING (FALSE);

-- Aktif yönetici, organizasyon yöneticisi, sistem yöneticisi ve eski yönetici ([baslangic, bitis) yarı açık dönem aralığı)
CREATE POLICY tahakkuk_select_yonetici ON tahakkuklar FOR SELECT USING (
  app_is_sistem_yoneticisi()
  OR EXISTS (
    SELECT 1 FROM yapilar m
    JOIN organizasyon_yetkileri o ON o.organizasyon_id = m.organizasyon_id
    WHERE m.id = tahakkuklar.yapi_id
      AND o.auth_uid = app_auth_uid()
      AND 'organizasyonYoneticisi' = ANY(o.aktif_roller)
  )
  OR EXISTS (
    SELECT 1 FROM yapi_yetkileri y
    WHERE y.auth_uid = app_auth_uid()
      AND (y.yapi_id = tahakkuklar.yapi_id OR (tahakkuklar.ic_tahakkuk_mi = TRUE AND (tahakkuklar.kaynak_id = y.yapi_id OR tahakkuklar.hedef_id = y.yapi_id)))
      AND (
        y.yonetici_aktif_mi = TRUE
        OR EXISTS (
          SELECT 1 FROM jsonb_to_recordset(y.gorev_donemleri) AS d(baslangic TIMESTAMPTZ, bitis TIMESTAMPTZ)
          WHERE tahakkuklar.olusturulma_tarihi >= d.baslangic
            AND (d.bitis IS NULL OR tahakkuklar.olusturulma_tarihi < d.bitis)
        )
      )
  )
);

-- Malik / kiracı (rol bazlı bolum_yetkileri başlangıç tarihi + ayrılan sorumlu_kisi_id)
CREATE POLICY tahakkuk_select_sakin ON tahakkuklar FOR SELECT USING (
  (tahakkuklar.sorumlu_kisi_id IS NOT NULL AND tahakkuklar.sorumlu_kisi_id = app_kisi_id())
  OR EXISTS (
    SELECT 1 FROM yapi_yetkileri y
    CROSS JOIN LATERAL jsonb_to_recordset(y.bolum_yetkileri) AS b(bolum_id TEXT, rol_tipi TEXT, baslangic TIMESTAMPTZ)
    WHERE y.auth_uid = app_auth_uid()
      AND y.yapi_id = tahakkuklar.yapi_id
      AND b.bolum_id = tahakkuklar.bolum_id
      AND b.rol_tipi = tahakkuklar.sorumluluk_tipi
      AND tahakkuklar.zamani >= b.baslangic
  )
);

-- Tedarikçi & avukat (yalnızca kendi cari kayıtları); avukatın atanan dava tahakkukları ayrıca davaId kontrolü yapan RPC ile açılır; denetci/temsilci/personel satır bazlı erişim alamaz (yalnızca özet RPC)
CREATE POLICY tahakkuk_select_tedarikci ON tahakkuklar FOR SELECT USING (
  EXISTS (
    SELECT 1 FROM yapi_yetkileri y
    WHERE y.auth_uid = app_auth_uid()
      AND y.yapi_id = tahakkuklar.yapi_id
      AND ('tedarikci' = ANY(y.aktif_roller) OR 'avukat' = ANY(y.aktif_roller))
  )
  AND (tahakkuklar.kaynak_id = app_kisi_id() OR tahakkuklar.hedef_id = app_kisi_id())
);
-- Not: avukat rolü tahakkuklara doğrudan RLS yerine davaId atanma kontrolü yapan RPC (`avukatDavaOzetGetir` / `yasalRaporOlustur`) üzerinden salt-okunur erişir.
```

-- Kalan tüm tablolarda RLS zorunlu etkinleştirme (yalnızca service_role veya SELECT politikası)
ALTER TABLE tahsilatlar ENABLE ROW LEVEL SECURITY;
ALTER TABLE faiz_indirimleri ENABLE ROW LEVEL SECURITY;
ALTER TABLE cuzdanlar ENABLE ROW LEVEL SECURITY;
ALTER TABLE cuzdan_transferleri ENABLE ROW LEVEL SECURITY;
ALTER TABLE avans_bakiyeleri ENABLE ROW LEVEL SECURITY;
ALTER TABLE avans_hareketleri ENABLE ROW LEVEL SECURITY;
ALTER TABLE banka_hareketleri ENABLE ROW LEVEL SECURITY;
ALTER TABLE odeme_bildirimleri ENABLE ROW LEVEL SECURITY;
ALTER TABLE odeme_niyetleri ENABLE ROW LEVEL SECURITY;
ALTER TABLE odeme_iade_hareketleri ENABLE ROW LEVEL SECURITY;
ALTER TABLE denetim_kayitlari ENABLE ROW LEVEL SECURITY;
ALTER TABLE mutabakat_uyarilari ENABLE ROW LEVEL SECURITY;
ALTER TABLE sayac_dagitim_donemleri ENABLE ROW LEVEL SECURITY;
ALTER TABLE sayac_okumalari ENABLE ROW LEVEL SECURITY;
ALTER TABLE isletme_projeleri ENABLE ROW LEVEL SECURITY;
ALTER TABLE butceler ENABLE ROW LEVEL SECURITY;
ALTER TABLE alt_butceler ENABLE ROW LEVEL SECURITY;
ALTER TABLE eski_butceler ENABLE ROW LEVEL SECURITY;
ALTER TABLE periyodik_tahakkuk_sablonlari ENABLE ROW LEVEL SECURITY;
ALTER TABLE periyodik_uretim_log ENABLE ROW LEVEL SECURITY;
ALTER TABLE devir_teslim_tutanaklari ENABLE ROW LEVEL SECURITY;
ALTER TABLE yapi_yetkileri ENABLE ROW LEVEL SECURITY;
ALTER TABLE organizasyon_yetkileri ENABLE ROW LEVEL SECURITY;
ALTER TABLE sistem_yoneticileri ENABLE ROW LEVEL SECURITY;
ALTER TABLE kvkk_talepleri ENABLE ROW LEVEL SECURITY;
ALTER TABLE organizasyon_sms_bakiyeleri ENABLE ROW LEVEL SECURITY;
ALTER TABLE sms_kontor_hareketleri ENABLE ROW LEVEL SECURITY;
ALTER TABLE yapi_pos_yapilandirmalari ENABLE ROW LEVEL SECURITY;
ALTER TABLE cron_calisma_log ENABLE ROW LEVEL SECURITY;
ALTER TABLE banka_ekstre_sablonlari ENABLE ROW LEVEL SECURITY;
ALTER TABLE kisi_birlestirme_log ENABLE ROW LEVEL SECURITY;
ALTER TABLE denetim_serhleri ENABLE ROW LEVEL SECURITY;
CREATE TRIGGER trg_no_delete_denetim_serhi BEFORE DELETE ON denetim_serhleri FOR EACH ROW EXECUTE FUNCTION prevent_delete();
CREATE TRIGGER trg_no_update_denetim_serhi BEFORE UPDATE ON denetim_serhleri FOR EACH ROW EXECUTE FUNCTION prevent_update();

-- Sistem / iç tablolar (istemciye tamamen kapalı; yalnızca service_role erişir)
CREATE POLICY periyodik_log_deny_all ON periyodik_uretim_log FOR ALL USING (FALSE);
CREATE POLICY cron_log_deny_all ON cron_calisma_log FOR ALL USING (FALSE);
CREATE POLICY kisi_birlestirme_log_deny_all ON kisi_birlestirme_log FOR ALL USING (FALSE);
CREATE POLICY sistem_yoneticileri_select_self ON sistem_yoneticileri FOR SELECT USING (auth_uid = app_auth_uid() OR app_is_sistem_yoneticisi());

-- Denetim kayıtları (eski yönetici kendi dönemi + kaynak_olusturulma_tarihi kendi dönemine düşen sonraki düzeltmeleri correlated JOIN olmadan salt-okunur görür)
CREATE INDEX idx_denetim_yapi_dokuman ON denetim_kayitlari (yapi_id, dokuman_id);
CREATE INDEX idx_denetim_yapi_kaynak_ts ON denetim_kayitlari (yapi_id, kaynak_olusturulma_tarihi DESC);
CREATE POLICY denetim_select_yonetici ON denetim_kayitlari FOR SELECT USING (
  app_is_sistem_yoneticisi()
  OR EXISTS (
    SELECT 1 FROM yapilar m
    JOIN organizasyon_yetkileri o ON o.organizasyon_id = m.organizasyon_id
    WHERE m.id = denetim_kayitlari.yapi_id
      AND o.auth_uid = app_auth_uid()
      AND 'organizasyonYoneticisi' = ANY(o.aktif_roller)
  )
  OR EXISTS (
    SELECT 1 FROM yapi_yetkileri y
    WHERE y.auth_uid = app_auth_uid()
      AND y.yapi_id = denetim_kayitlari.yapi_id
      AND (
        y.yonetici_aktif_mi = TRUE
        OR EXISTS (
          SELECT 1 FROM jsonb_to_recordset(y.gorev_donemleri) AS d(baslangic TIMESTAMPTZ, bitis TIMESTAMPTZ)
          WHERE (denetim_kayitlari.olusturulma_tarihi >= d.baslangic AND (d.bitis IS NULL OR denetim_kayitlari.olusturulma_tarihi < d.bitis))
             OR (denetim_kayitlari.kaynak_olusturulma_tarihi IS NOT NULL
                 AND denetim_kayitlari.kaynak_olusturulma_tarihi >= d.baslangic
                 AND (d.bitis IS NULL OR denetim_kayitlari.kaynak_olusturulma_tarihi < d.bitis))
        )
      )
  )
);

-- KVKK talepleri ve SMS kontör bakiyesi
CREATE POLICY kvkk_talepleri_select_self ON kvkk_talepleri FOR SELECT USING (auth_uid = app_auth_uid() OR app_is_sistem_yoneticisi());
CREATE POLICY sms_bakiye_select_org ON organizasyon_sms_bakiyeleri FOR SELECT USING (
  app_is_sistem_yoneticisi()
  OR EXISTS (
    SELECT 1 FROM organizasyon_yetkileri o
    WHERE o.organizasyon_id = organizasyon_sms_bakiyeleri.organizasyon_id
      AND o.auth_uid = app_auth_uid()
      AND 'organizasyonYoneticisi' = ANY(o.aktif_roller)
  )
);

-- Yetki projeksiyonları (yalnızca kendi kaydı veya sistem yöneticisi)
CREATE POLICY yapi_yetkileri_select_self ON yapi_yetkileri FOR SELECT USING (auth_uid = app_auth_uid() OR app_is_sistem_yoneticisi());
CREATE POLICY org_yetkileri_select_self ON organizasyon_yetkileri FOR SELECT USING (auth_uid = app_auth_uid() OR app_is_sistem_yoneticisi());

*(Yukarıdaki `tahakkuklar`, `denetim_kayitlari`, `kvkk_talepleri`, `organizasyon_sms_bakiyeleri` ve `yapi_yetkileri` RLS desenine ek olarak kalan tüm tablolar için somut `SELECT` politikaları `supabase/migrations/0001_core_schema.sql` içinde zorunlu tanımlanır ve `pgTAP` ile doğrulanır; `INSERT`/`UPDATE`/`DELETE` yalnızca `SECURITY DEFINER` RPC / `service_role` üzerinden yürütülür):*

```sql
-- Yardımcı RLS fonksiyonları (okunabilirlik ve tek kaynak politika için — aşağıda kullanılan tüm politikalardan ÖNCE tanımlanır)
CREATE OR REPLACE FUNCTION app_is_yapi_yonetici_aktif(p_yapi_id TEXT) RETURNS BOOLEAN LANGUAGE SQL STABLE AS $$
  SELECT app_is_sistem_yoneticisi()
    OR EXISTS (
      SELECT 1 FROM yapilar m
      JOIN organizasyon_yetkileri o ON o.organizasyon_id = m.organizasyon_id
      WHERE m.id = p_yapi_id
        AND o.auth_uid = app_auth_uid()
        AND 'organizasyonYoneticisi' = ANY(o.aktif_roller)
    )
    OR EXISTS (
      SELECT 1 FROM yapi_yetkileri y
      WHERE y.auth_uid = app_auth_uid() AND y.yapi_id = p_yapi_id AND y.yonetici_aktif_mi = TRUE
    );
$$;

CREATE OR REPLACE FUNCTION app_is_yapi_yonetici_donem(p_yapi_id TEXT, p_ts TIMESTAMPTZ) RETURNS BOOLEAN LANGUAGE SQL STABLE AS $$
  SELECT app_is_yapi_yonetici_aktif(p_yapi_id)
    OR EXISTS (
      SELECT 1 FROM yapi_yetkileri y
      CROSS JOIN LATERAL jsonb_to_recordset(y.gorev_donemleri) AS d(baslangic TIMESTAMPTZ, bitis TIMESTAMPTZ)
      WHERE y.auth_uid = app_auth_uid() AND y.yapi_id = p_yapi_id
        AND p_ts >= d.baslangic AND (d.bitis IS NULL OR p_ts < d.bitis)
    );
$$;

CREATE TABLE kisi_ibanlari (
  id TEXT PRIMARY KEY,
  kisi_id TEXT NOT NULL REFERENCES kisiler(id),
  banka_adi TEXT NOT NULL,
  sube_adi TEXT,
  hesap_sahibi TEXT,
  iban_no TEXT NOT NULL,
  varsayilan_mi BOOLEAN NOT NULL DEFAULT FALSE,
  aktif_mi BOOLEAN NOT NULL DEFAULT TRUE,
  olusturulma_tarihi TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
ALTER TABLE kisi_ibanlari ENABLE ROW LEVEL SECURITY;
CREATE POLICY kisi_ibanlari_select ON kisi_ibanlari FOR SELECT USING (
  kisi_id = app_kisi_id()
  OR app_is_sistem_yoneticisi()
  OR EXISTS (
    SELECT 1 FROM kisi_roller r
    WHERE r.kisi_id = kisi_ibanlari.kisi_id
      AND r.aktif_mi = TRUE
      AND r.rol_tipi IN ('tedarikci', 'avukat')
      AND app_is_yapi_yonetici_aktif(r.yapi_id)
  )
);

CREATE OR REPLACE FUNCTION app_is_yapi_yonetici_herhangi(p_yapi_id TEXT) RETURNS BOOLEAN LANGUAGE SQL STABLE AS $$
  SELECT app_is_yapi_yonetici_aktif(p_yapi_id)
    OR EXISTS (
      SELECT 1 FROM yapi_yetkileri y
      WHERE y.auth_uid = app_auth_uid()
        AND y.yapi_id = p_yapi_id
        AND y.gorev_bitis IS NOT NULL
        AND ('yonetici' = ANY(y.gecmis_roller) OR jsonb_array_length(y.gorev_donemleri) > 0)
    );
$$;

-- Salt-okunur üst yapı (topluYapi → alt blok) miras yardımcısı: doğrudan yazma yetkisi vermez
CREATE OR REPLACE FUNCTION app_is_yapi_yonetici_veya_ust_yapi(p_yapi_id TEXT) RETURNS BOOLEAN LANGUAGE SQL STABLE AS $$
  SELECT app_is_yapi_yonetici_aktif(p_yapi_id)
    OR EXISTS (
      SELECT 1 FROM yapilar alt
      WHERE alt.id = p_yapi_id
        AND alt.ust_yapi_id IS NOT NULL
        AND app_is_yapi_yonetici_aktif(alt.ust_yapi_id)
    );
$$;

-- tahsilatlar (aktif/orgYon./sistemYon. veya dönem içi yönetici; sakin: bağlı tahakkuk üzerinden sorumlu_kisi_id/bolum_yetkileri; tedarikçi: kaynak/hedef eşleşmesi)
CREATE POLICY tahsilat_select_yonetici ON tahsilatlar FOR SELECT USING (
  app_is_yapi_yonetici_donem(yapi_id, olusturulma_tarihi)
);
CREATE POLICY tahsilat_select_sakin_ve_tedarikci ON tahsilatlar FOR SELECT USING (
  (tahsilatlar.odeyen_kisi_id IS NOT NULL AND tahsilatlar.odeyen_kisi_id = app_kisi_id())
  OR EXISTS (
    SELECT 1 FROM tahakkuklar t
    WHERE t.id = tahsilatlar.tahakkuk_id
      AND (
        (t.sorumlu_kisi_id IS NOT NULL AND t.sorumlu_kisi_id = app_kisi_id())
        OR (
          (t.kaynak_id = app_kisi_id() OR t.hedef_id = app_kisi_id())
          AND EXISTS (
            SELECT 1 FROM yapi_yetkileri y
            WHERE y.auth_uid = app_auth_uid()
              AND y.yapi_id = t.yapi_id
              AND ('tedarikci' = ANY(y.aktif_roller) OR 'avukat' = ANY(y.aktif_roller))
          )
        )
        OR EXISTS (
          SELECT 1 FROM yapi_yetkileri y
          CROSS JOIN LATERAL jsonb_to_recordset(y.bolum_yetkileri) AS b(bolum_id TEXT, rol_tipi TEXT, baslangic TIMESTAMPTZ)
          WHERE y.auth_uid = app_auth_uid() AND y.yapi_id = t.yapi_id AND b.bolum_id = t.bolum_id AND b.rol_tipi = t.sorumluluk_tipi AND t.zamani >= b.baslangic
        )
      )
  )
);

-- odeme_niyetleri & odeme_iade_hareketleri (sakin kendi ödemesini; aktif/orgYon./sistemYon. veya dönem içi yönetici yapısını görür)
CREATE POLICY odeme_niyet_select ON odeme_niyetleri FOR SELECT USING (
  odeyen_kisi_id = app_kisi_id()
  OR app_is_yapi_yonetici_donem(yapi_id, olusturulma_tarihi)
);
CREATE POLICY odeme_iade_select ON odeme_iade_hareketleri FOR SELECT USING (
  EXISTS (SELECT 1 FROM odeme_niyetleri n WHERE n.id = odeme_iade_hareketleri.odeme_niyet_id)
);

-- odeme_bildirimleri (gönderen kendi bildirimini; aktif/orgYon./sistemYon. veya dönem içi yönetici yapısını görür)
CREATE POLICY odeme_bildirim_select ON odeme_bildirimleri FOR SELECT USING (
  gonderen_kisi_id = app_kisi_id()
  OR app_is_yapi_yonetici_donem(yapi_id, olusturulma_tarihi)
);

-- avans_bakiyeleri & avans_hareketleri (aktör kendi avansını, aktif yönetici/orgYon./sistemYon. kendi yapısını görür; eski yönetici canlı bakiyeyi göremez)
CREATE POLICY avans_bakiye_select ON avans_bakiyeleri FOR SELECT USING (
  aktor_id = app_kisi_id()
  OR app_is_yapi_yonetici_aktif(yapi_id)
);
CREATE POLICY avans_hareket_select ON avans_hareketleri FOR SELECT USING (
  aktor_id = app_kisi_id()
  OR app_is_yapi_yonetici_donem(yapi_id, olusturulma_tarihi)
);

-- cuzdanlar (doğrudan canlı satır okuma yalnızca aktif yönetici/orgYon./sistemYon.; eski yönetici devir_teslim_tutanaklari özetini kullanır)
-- Önemli: denetci ve temsilci cüzdan özetlerine security_invoker view ile değil (RLS'ye takılıp 0 satır döndürür!)
-- yalnızca SECURITY DEFINER `cuzdanOzetGetir(p_yapi_id)` RPC'si üzerinden (temsilci için yapi_id = ANY(blok_idleri) filtresiyle; IBAN/hareket satırı olmadan) erişir.
CREATE POLICY cuzdan_select_yonetici ON cuzdanlar FOR SELECT USING (
  app_is_yapi_yonetici_aktif(yapi_id)
);

-- Kalan tüm tabloların somut SELECT politikaları (INSERT/UPDATE/DELETE yalnızca SECURITY DEFINER RPC / service_role)
CREATE POLICY cuzdan_transfer_select ON cuzdan_transferleri FOR SELECT USING (app_is_yapi_yonetici_donem(yapi_id, olusturulma_tarihi));
CREATE POLICY banka_hareket_select ON banka_hareketleri FOR SELECT USING (app_is_yapi_yonetici_donem(yapi_id, olusturulma_tarihi));
CREATE POLICY banka_sablon_select ON banka_ekstre_sablonlari FOR SELECT USING (app_is_yapi_yonetici_aktif(yapi_id));
CREATE POLICY sayac_donem_select ON sayac_dagitim_donemleri FOR SELECT USING (app_is_yapi_yonetici_donem(yapi_id, olusturulma_tarihi));
CREATE POLICY sayac_okuma_select ON sayac_okumalari FOR SELECT USING (app_is_yapi_yonetici_donem(yapi_id, okuma_tarihi));
CREATE POLICY isletme_projesi_select ON isletme_projeleri FOR SELECT USING (app_is_yapi_yonetici_herhangi(yapi_id));
CREATE POLICY butce_select ON butceler FOR SELECT USING (app_is_yapi_yonetici_aktif(yapi_id));
CREATE POLICY alt_butce_select ON alt_butceler FOR SELECT USING (app_is_yapi_yonetici_aktif(yapi_id));
CREATE POLICY eski_butce_select ON eski_butceler FOR SELECT USING (app_is_yapi_yonetici_herhangi(yapi_id));
CREATE POLICY periyodik_sablon_select ON periyodik_tahakkuk_sablonlari FOR SELECT USING (app_is_yapi_yonetici_herhangi(yapi_id));
CREATE POLICY faiz_indirim_select ON faiz_indirimleri FOR SELECT USING (
  app_is_yapi_yonetici_donem(yapi_id, olusturulma_tarihi)
  OR EXISTS (
    SELECT 1 FROM tahakkuklar t
    WHERE t.id = faiz_indirimleri.tahakkuk_id
      AND (t.sorumlu_kisi_id = app_kisi_id() OR t.kaynak_id = app_kisi_id() OR t.hedef_id = app_kisi_id())
  )
);
CREATE POLICY mutabakat_select ON mutabakat_uyarilari FOR SELECT USING (app_is_yapi_yonetici_aktif(yapi_id));
CREATE POLICY devir_teslim_select ON devir_teslim_tutanaklari FOR SELECT USING (
  app_is_yapi_yonetici_aktif(yapi_id)
  OR devreden_kullanici_id = app_auth_uid()
  OR devralan_kullanici_id = app_auth_uid()
);
CREATE POLICY yapi_pos_select ON yapi_pos_yapilandirmalari FOR SELECT USING (app_is_yapi_yonetici_aktif(yapi_id));
CREATE POLICY denetim_serhi_select ON denetim_serhleri FOR SELECT USING (
  app_is_yapi_yonetici_veya_ust_yapi(yapi_id)
  OR EXISTS (
    SELECT 1 FROM yapi_yetkileri y
    WHERE y.auth_uid = app_auth_uid()
      AND 'denetci' = ANY(y.aktif_roller)
      AND (
        y.yapi_id = denetim_serhleri.yapi_id
        OR EXISTS (SELECT 1 FROM yapilar alt WHERE alt.id = denetim_serhleri.yapi_id AND alt.ust_yapi_id = y.yapi_id)
      )
  )
);
CREATE POLICY sms_hareket_select ON sms_kontor_hareketleri FOR SELECT USING (
  app_is_sistem_yoneticisi()
  OR EXISTS (
    SELECT 1 FROM organizasyon_yetkileri o
    WHERE o.organizasyon_id = sms_kontor_hareketleri.organizasyon_id
      AND o.auth_uid = app_auth_uid()
      AND 'organizasyonYoneticisi' = ANY(o.aktif_roller)
  )
);
```

-- Yeni Eklenen 24 Tablo + bildirim_kuyrugu + ortak_alan_rezervasyonlari İçin RLS Politikaları
ALTER TABLE organizasyonlar ENABLE ROW LEVEL SECURITY;
ALTER TABLE sistem_ayarlar ENABLE ROW LEVEL SECURITY;
ALTER TABLE kisiler ENABLE ROW LEVEL SECURITY;
ALTER TABLE kisi_hassas_veriler ENABLE ROW LEVEL SECURITY;
ALTER TABLE iletisimler ENABLE ROW LEVEL SECURITY;
ALTER TABLE kisi_tanimlayicilar ENABLE ROW LEVEL SECURITY;
ALTER TABLE kullanicilar ENABLE ROW LEVEL SECURITY;
ALTER TABLE kullanici_cihazlari ENABLE ROW LEVEL SECURITY;
ALTER TABLE kisi_davetler ENABLE ROW LEVEL SECURITY;
ALTER TABLE kisi_roller ENABLE ROW LEVEL SECURITY;
ALTER TABLE yapilar ENABLE ROW LEVEL SECURITY;
ALTER TABLE bolumler ENABLE ROW LEVEL SECURITY;
ALTER TABLE gecmis_sakinler ENABLE ROW LEVEL SECURITY;
ALTER TABLE talepler ENABLE ROW LEVEL SECURITY;
ALTER TABLE davalar ENABLE ROW LEVEL SECURITY;
ALTER TABLE kararlar ENABLE ROW LEVEL SECURITY;
ALTER TABLE duyurular ENABLE ROW LEVEL SECURITY;
ALTER TABLE belgeler ENABLE ROW LEVEL SECURITY;
ALTER TABLE genel_kurullar ENABLE ROW LEVEL SECURITY;
ALTER TABLE vekalet_kayitlari ENABLE ROW LEVEL SECURITY;
ALTER TABLE anketler ENABLE ROW LEVEL SECURITY;
ALTER TABLE anket_oylari ENABLE ROW LEVEL SECURITY;
ALTER TABLE guvenlik_kayitlari ENABLE ROW LEVEL SECURITY;
ALTER TABLE bildirim_kuyrugu ENABLE ROW LEVEL SECURITY;
ALTER TABLE ortak_alan_rezervasyonlari ENABLE ROW LEVEL SECURITY;

CREATE POLICY org_select ON organizasyonlar FOR SELECT USING (
  app_is_sistem_yoneticisi()
  OR EXISTS (SELECT 1 FROM organizasyon_yetkileri o WHERE o.organizasyon_id = organizasyonlar.id AND o.auth_uid = app_auth_uid())
);
CREATE POLICY sistem_ayarlar_select_auth ON sistem_ayarlar FOR SELECT USING (app_auth_uid() IS NOT NULL);
CREATE POLICY kisiler_select ON kisiler FOR SELECT USING (
  id = app_kisi_id()
  OR app_is_sistem_yoneticisi()
  OR EXISTS (
    SELECT 1 FROM unnest(kisiler.yetkili_yapi_idleri) AS yp(yapi_id)
    WHERE app_is_yapi_yonetici_aktif(yp.yapi_id)
  )
);
CREATE POLICY kisi_hassas_select_self ON kisi_hassas_veriler FOR SELECT USING (kisi_id = app_kisi_id());
CREATE POLICY iletisimler_select ON iletisimler FOR SELECT USING (
  kisi_id = app_kisi_id()
  OR EXISTS (
    SELECT 1 FROM unnest(iletisimler.yetkili_yapi_idleri) AS yp(yapi_id)
    WHERE app_is_yapi_yonetici_aktif(yp.yapi_id)
  )
);
CREATE POLICY kisi_tanimlayicilar_deny_all ON kisi_tanimlayicilar FOR ALL USING (FALSE);
CREATE POLICY kullanicilar_select_self ON kullanicilar FOR SELECT USING (id = app_auth_uid() OR app_is_sistem_yoneticisi());
CREATE POLICY kullanici_cihazlari_select_self ON kullanici_cihazlari FOR SELECT USING (kullanici_id = app_auth_uid());
CREATE POLICY kisi_davetler_select ON kisi_davetler FOR SELECT USING (
  app_is_sistem_yoneticisi()
  OR davet_eden_kullanici_id = app_auth_uid()
  OR app_is_yapi_yonetici_aktif(yapi_id)
);
CREATE POLICY kisi_roller_select ON kisi_roller FOR SELECT USING (
  kisi_id = app_kisi_id()
  OR app_is_yapi_yonetici_aktif(yapi_id)
);
CREATE POLICY yapilar_select ON yapilar FOR SELECT USING (
  app_is_yapi_yonetici_veya_ust_yapi(id)
  OR app_is_yapi_yonetici_herhangi(id)
  OR EXISTS (SELECT 1 FROM yapi_yetkileri y WHERE y.auth_uid = app_auth_uid() AND y.yapi_id = yapilar.id)
  OR EXISTS (SELECT 1 FROM yapilar b JOIN yapi_yetkileri y ON y.yapi_id = b.id WHERE b.ust_yapi_id = yapilar.id AND y.auth_uid = app_auth_uid() AND 'temsilci' = ANY(y.aktif_roller))
);
-- Not: Site yöneticisi, yöneticisi olmadığı harici blokların iç bölümlerini okuyamaz (`app_is_yapi_yonetici_aktif`).
-- `sakin` (hane halkı) rolü UI'da `/yapi/:id/bolum/:bolumId` ekranından `403` alır; bu SELECT izni yalnızca rezervasyon/talep bağlamında temel bölüm etiketi okuma içindir.
CREATE POLICY bolumler_select ON bolumler FOR SELECT USING (
  app_is_yapi_yonetici_aktif(yapi_id)
  OR EXISTS (SELECT 1 FROM yapi_yetkileri y WHERE y.auth_uid = app_auth_uid() AND y.yapi_id = bolumler.yapi_id AND bolumler.id = ANY(y.bolum_idleri))
);
CREATE POLICY gecmis_sakinler_select ON gecmis_sakinler FOR SELECT USING (app_is_yapi_yonetici_donem(yapi_id, arsivlenme_tarihi));
CREATE POLICY talepler_select ON talepler FOR SELECT USING (
  olusturan_kisi_id = app_kisi_id()
  OR atanan_gorevli_id = app_kisi_id()
  OR app_is_yapi_yonetici_veya_ust_yapi(yapi_id)
  OR EXISTS (SELECT 1 FROM yapi_yetkileri y WHERE y.auth_uid = app_auth_uid() AND talepler.yapi_id = ANY(y.blok_idleri) AND 'temsilci' = ANY(y.aktif_roller) AND talepler.bolum_id IS NULL)
);
CREATE POLICY davalar_select ON davalar FOR SELECT USING (
  app_is_yapi_yonetici_donem(yapi_id, olusturulma_tarihi)
  OR (avukat_kisi_id = app_kisi_id() AND EXISTS (SELECT 1 FROM yapi_yetkileri y WHERE y.auth_uid = app_auth_uid() AND y.yapi_id = davalar.yapi_id AND 'avukat' = ANY(y.aktif_roller)))
  OR EXISTS (SELECT 1 FROM tahakkuklar t WHERE t.dava_id = davalar.id AND t.sorumlu_kisi_id = app_kisi_id())
);
CREATE POLICY kararlar_select ON kararlar FOR SELECT USING (
  app_is_yapi_yonetici_donem(yapi_id, karar_tarihi::TIMESTAMPTZ)
  OR EXISTS (SELECT 1 FROM yapi_yetkileri y WHERE y.auth_uid = app_auth_uid() AND y.yapi_id = kararlar.yapi_id AND ('denetci' = ANY(y.aktif_roller) OR 'temsilci' = ANY(y.aktif_roller) OR 'malik' = ANY(y.aktif_roller)))
  OR EXISTS (SELECT 1 FROM yapilar b JOIN yapi_yetkileri y ON y.yapi_id = b.id WHERE b.ust_yapi_id = kararlar.yapi_id AND y.auth_uid = app_auth_uid() AND 'temsilci' = ANY(y.aktif_roller))
);
CREATE POLICY duyurular_select ON duyurular FOR SELECT USING (
  app_is_yapi_yonetici_donem(yapi_id, yayin_tarihi)
  OR EXISTS (
    SELECT 1 FROM yapi_yetkileri y
    WHERE y.auth_uid = app_auth_uid()
      AND (
        y.yapi_id = duyurular.yapi_id
        OR EXISTS (SELECT 1 FROM yapilar b WHERE b.id = y.yapi_id AND b.ust_yapi_id = duyurular.yapi_id AND 'temsilci' = ANY(y.aktif_roller))
      )
      AND (array_length(duyurular.hedef_bolum_idleri, 1) IS NULL OR duyurular.hedef_bolum_idleri && y.bolum_idleri)
  )
);
CREATE POLICY belgeler_select ON belgeler FOR SELECT USING (
  app_is_yapi_yonetici_donem(yapi_id, olusturulma_tarihi)
  OR tedarikci_kisi_id = app_kisi_id()
  OR (tur IN ('yonetimPlani', 'sigortaPolicesi', 'periyodikRapor', 'sertifika') AND EXISTS (SELECT 1 FROM yapi_yetkileri y WHERE y.auth_uid = app_auth_uid() AND y.yapi_id = belgeler.yapi_id AND 'malik' = ANY(y.aktif_roller)))
);
CREATE POLICY genel_kurullar_select ON genel_kurullar FOR SELECT USING (app_is_yapi_yonetici_aktif(yapi_id));
CREATE POLICY vekalet_kayitlari_select ON vekalet_kayitlari FOR SELECT USING (
  app_is_yapi_yonetici_aktif(yapi_id)
  OR malik_kisi_id = app_kisi_id()
  OR vekil_kisi_id = app_kisi_id()
);
CREATE POLICY anketler_select ON anketler FOR SELECT USING (
  app_is_yapi_yonetici_aktif(yapi_id)
  OR EXISTS (SELECT 1 FROM yapi_yetkileri y WHERE y.auth_uid = app_auth_uid() AND y.yapi_id = anketler.yapi_id AND y.aktif_roller && anketler.hedef_roller)
  OR EXISTS (SELECT 1 FROM yapilar b JOIN yapi_yetkileri y ON y.yapi_id = b.id WHERE b.ust_yapi_id = anketler.yapi_id AND y.auth_uid = app_auth_uid() AND 'temsilci' = ANY(y.aktif_roller) AND 'temsilci' = ANY(anketler.hedef_roller))
);
CREATE POLICY anket_oylari_select ON anket_oylari FOR SELECT USING (
  app_is_yapi_yonetici_aktif(yapi_id)
  OR oy_veren_kisi_id = app_kisi_id()
);
CREATE POLICY guvenlik_kayitlari_select ON guvenlik_kayitlari FOR SELECT USING (
  app_is_yapi_yonetici_aktif(yapi_id)
  OR EXISTS (SELECT 1 FROM yapi_yetkileri y WHERE y.auth_uid = app_auth_uid() AND y.yapi_id = guvenlik_kayitlari.yapi_id AND y.gorev_alanlari && ARRAY['guvenlik', 'danisma'])
);
CREATE POLICY rezervasyonlar_select ON ortak_alan_rezervasyonlari FOR SELECT USING (
  talep_eden_kisi_id = app_kisi_id()
  OR app_is_yapi_yonetici_aktif(yapi_id)
  OR EXISTS (SELECT 1 FROM yapi_yetkileri y WHERE y.auth_uid = app_auth_uid() AND y.yapi_id = ortak_alan_rezervasyonlari.yapi_id AND y.gorev_alanlari && ARRAY['guvenlik', 'danisma'])
);
CREATE POLICY bildirim_kuyrugu_select_self ON bildirim_kuyrugu FOR SELECT USING (
  hedef_kisi_id = app_kisi_id()
  OR app_is_sistem_yoneticisi()
  OR app_is_yapi_yonetici_donem(yapi_id, planlanan_zaman)
);

> **`idempotency_keys` Eşzamanlılık Protokolü:** Her mutasyon RPC'si transaction başında `INSERT INTO idempotency_keys (idempotency_key, actor_uid, yapi_id, rpc_adi, request_hash, sonuc, expires_at) VALUES (...) ON CONFLICT (idempotency_key) DO NOTHING` çalıştırır. Çakışma halinde: (1) `(actor_uid, rpc_adi, request_hash)` üçlüsünden herhangi biri farklıysa `409 IDEMPOTENCY_CAKISMA`; (2) `sonuc IS NOT NULL` ise kaydedilmiş yanıt yeniden çalıştırmadan döndürülür; (3) `sonuc IS NULL` ise (eşzamanlı devam eden ilk istek) `409 IDEMPOTENCY_CAKISMA` + `details.retryAfterSeconds = 2` döndürülür.

---
