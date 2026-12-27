# 04 — RBAC, Güvenlik, RLS Politikaları ve KVKK

> **Tek Güvenlik Katmanı:** Tüm iş verisi Supabase PostgreSQL'de olduğu için yetkilendirme yalnızca **PostgreSQL Row Level Security (RLS)** ve `SECURITY DEFINER` RPC / Edge Function katmanlarında uygulanır. İstemci doğrudan `INSERT`/`UPDATE`/`DELETE` yapamaz.

> **Site ↔ Harici Yönetilen Blok İzolasyonu:** Site (`topluYapi`) yöneticisi, `yapi_yetkileri.yonetici_aktif_mi = TRUE` olmadığı alt blokların **iç bölümlerini (`bolumler`), sakinlerini ve blok defterlerini okuyamaz**. Bu bloklar Site altında yalnızca cari/aidat (`ic_tahakkuk_mi = TRUE`) düzeyinde takip edilir (`bolumler_select` → `app_is_yapi_yonetici_aktif(yapi_id)`).

---

## 1. Yetki Projeksiyonu & Yardımcı Fonksiyonlar

`kisi_roller` tek kaynaktır (SSOT). Aynı PostgreSQL transaction içinde `yapi_yetkileri` tablosu (veya `VIEW` / trigger projeksiyonu) güncel tutulur:

```sql
CREATE TABLE yapi_yetkileri (
  auth_uid TEXT NOT NULL,
  yapi_id TEXT NOT NULL REFERENCES yapilar(id),
  aktif_roller TEXT[] NOT NULL DEFAULT '{}',
  gecmis_roller TEXT[] NOT NULL DEFAULT '{}',
  bolum_idleri TEXT[] NOT NULL DEFAULT '{}',
  bolum_yetkileri JSONB NOT NULL DEFAULT '[]'::JSONB, -- [{"bolum_id":"...","rol_tipi":"malik|kiraci","baslangic":"ISO8601"}]
  blok_idleri TEXT[] NOT NULL DEFAULT '{}',
  gecmis_blok_idleri TEXT[] NOT NULL DEFAULT '{}',
  gorev_alanlari TEXT[] NOT NULL DEFAULT '{}', -- personel birleşimi: 'guvenlik' | 'teknik' | 'temizlik' | 'danisma'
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
  organizasyon_id TEXT NOT NULL REFERENCES organizasyonlar(id),
  aktif_roller TEXT[] NOT NULL DEFAULT '{}',
  guncellenme_tarihi TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  PRIMARY KEY (auth_uid, organizasyon_id)
);

CREATE OR REPLACE FUNCTION app_is_yapi_yonetici_aktif(p_yapi_id TEXT) RETURNS BOOLEAN LANGUAGE SQL STABLE AS $$
  SELECT app_is_sistem_yoneticisi()
    OR EXISTS (
      SELECT 1 FROM yapilar p
      JOIN organizasyon_yetkileri o ON o.organizasyon_id = p.organizasyon_id
      WHERE p.id = p_yapi_id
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
```

---

## 2. Rol Kapsamı ve Görevler Ayrılığı (SoD)

- **`sistemYoneticisi` (Break-Glass Sınırı):** Sistem geneli (`mutabakat_uyarilari`, `smsKontorYukle`, `abonelikUzat`, POS onayları, `cron_calisma_log`) yetkilidir. Müşteri yapılarındaki veri değişiklikleri yalnızca gerekçe + süre sınırlı **break-glass** onayıyla (`denetim_kayitlari`na düşülerek) yapılır.
- **`organizasyonYoneticisi`:** Bağlı yapıların tüm ekranlarına yetkilidir; doğrudan yapı mutasyonu yaptığında `denetim_kayitlari.yeni_ozet.orgYoneticiMudahalesi = true` yazılır.
- **`yonetici` (aktif):** Yetkili `yapi_id` altında tam erişim. `topluYapi` yöneticisi alt `blok`lara salt-okunur özet ve `icTahakkuk` erişimi miras alır; alt blokta aktif yönetici yoksa `icTahakkukTahsilatBaslat` yetkisini (audit iziyle) üstlenebilir.
- **`eski yönetici`:** `gorev_donemleri` içindeki yarı açık `[baslangic, bitis)` aralıklarında salt-okunur; canlı `cuzdanlar` ve `avans_bakiyeleri` kapalıdır (`devir_teslim_tutanaklari` ve `eski_butceler` kullanılır). `denetim_kayitlari`nda maskeli export yapabilir; canlı kasa bakiyesi audit özetlerine yazılmaz.
- **`denetci` (KMK m. 41 Bağımsız Denetçi):** `denetciOzetGetir` + maskeli `denetciHareketGetir` + `cuzdanOzetGetir` (`SECURITY DEFINER`) + `denetimSerhiEkle` + `denetimKarariEkle` (`denetimKurulu`). Bireysel sakin borç/kimlik verisi kapalıdır (`403`).
- **`temsilci` (KMK Blok Temsilcisi):** Yalnızca `birim_tipi == 'blok'` için atanır (`anaYapi`/`topluYapi` yasak). `blok_idleri` kapsamında `temsilciBlokOzetGetir`, `cuzdanOzetGetir` (`yapi_id = ANY(blok_idleri)`), blok ortak alan talepleri (SO), `blokNotuEkle` ve Temsilciler Kurulu oyu.
- **`malik`:** Kendi bölüm/sorumlu borçları + `malikKiraciGecikmisOzetGetir` (kişisel veri gizli) + `malikKiraciBorcuOde` (`odeyen_kisi_id = malik.kisi_id`; fazla ödeme varsayılan `malik` avansına).
- **`kiraci`:** Kendi `kiraci` sorumluluğundaki borçlar, ödeme, talep ve öncelikli ortak alan rezervasyonu.
- **`ayrılan malik` / `ayrılan kiraci`:** `sorumlu_kisi_id = app_kisi_id()` ile eski dönem borçları (SO + ödeme + ekstre PDF + `dayanakKararTalepEt`).
- **`sakin` (hane halkı):** Finansal tablolar kapalı; talep, duyuru, anket ve bağlı olduğu aktif malik/kiracı varsa rezervasyon talebi.
- **`personel`:** `gorev_alanlari` dizisine göre: `teknik`/`temizlik` → atanan talep `islemde → cozuldu`; `guvenlik`/`danisma` → `guvenlik_kayitlari`, `plakaSorgula` (`limit 5`, `30 / dk`, maskeli + audit) ve rezervasyon onay/ret.
- **`tedarikci` & `avukat`:** `tedarikci` atanan talepler, sözleşmeler ve kendi cari `tahakkuk`/`tahsilat`ları; `avukat` atanan `davalar`, icra dökümü ve kendi vekalet ücreti/masraf cari `tahakkuk`/`tahsilat`ları.

### SoD ve Çıkar Çatışması Kuralları
1. Aynı `yapi_id` ve bağlı `ust_yapi_id`/alt `blok` hiyerarşisinde **`yonetici` + `denetci` birlikte bulunamaz** (`GECERSIZ_DURUM_GECISI`).
2. **`organizasyonYoneticisi` / `sistemYoneticisi` + `denetci` birlikte bulunamaz:** Bağlı olduğu organizasyondaki hiçbir yapıda `organizasyonYoneticisi` `denetci` olarak atanamaz (ve tersi). **`sistemYoneticisi`** müşteri yapılarında `denetci` olarak atanamaz (`GECERSIZ_DURUM_GECISI`); sistem yöneticisi oluşturulduğunda `/hesap/*` ve `/bildirimler` uyumluluğu için otomatik temel `kisiler` kaydı açılır.
3. **Cooling-Off (Tek Kural):** `gecmis_roller` içinde `yonetici` olan kullanıcı `denetci` olarak atanabilir **yalnızca kendi `gorev_donemleri` aralığı hariç tutularak** (`denetciOzetGetir` / `denetciHareketGetir` ilgili dönem için `403 YETKI_YOK` döndürür ve UI'da uyarı bandı gösterilir).
4. **Çıkar Çatışması (`kendiIslemiMi` — İkinci Onay Yok, Şeffaflık Esası):** `yonetici` aynı yapıda `malik`/`kiraci`, `tedarikci` veya `avukat` ise kendi bölümü/carisi/davasına ait işlemler **ikinci onay gerekmeden** yürütülür; `denetim_kayitlari.yeni_ozet` içine **`"kendiIslemiMi": true`** yazılır ve yapıda varsa `orgYon.`/`denetci`ye otomatik bildirim düşer. `denetci` aynı yapıda `tedarikci`/`avukat` ise kendi cari/dava satırları `denetciHareketGetir`'de otomatik hariç tutulur.
5. **Çoklu Yönetici & Break-Glass Koruması:** Bir `yonetici` başka bir aktif `yonetici`yi tek başına görevden alamaz (`orgYon.`, genel kurul `kararId` veya `devir-teslim` gerekir). `organizasyonYoneticisi` doğrudan yönettiği yapıyı yeni yöneticiye devrederken `devreden_kullanici_id` olur. Son aktif `sistemYoneticisi` kendini pasifleyemez (`409 SON_SISTEM_YONETICISI`); break-glass açıldığında ilgili yapı yöneticisine şeffaflık bildirimi gider.
6. **`topluYapi` `denetci` Kalıtımı:** `topluYapi` denetçisi alt `blok`ların salt-okunur `denetciOzetGetir` ve `cuzdanOzetGetir` özetlerini miras alır.
7. **`malikKiraciBorcuOde` Gizlilik & Bildirim:** Malik kiracının borcunu ödediğinde kiracıya *"Bölümünüzün {donem} borcu malik tarafından ödenmiştir"* bildirimi gider; malikin ödeme kanalı, dekontu ve kişisel verisi kiracıya gizli kalır.

---

## 3. Çekirdek RLS Politikaları

- **Sistem tabloları (`idempotency_keys`, `periyodik_uretim_log`, `cron_calisma_log`, `kisi_birlestirme_log`):** `FOR ALL USING (FALSE)` (yalnızca `service_role`).
- **`tahakkuklar`:** `app_is_yapi_yonetici_donem(yapi_id, olusturulma_tarihi)` **OR** iç tahakkuk karşı yapı **OR** sakin (`sorumlu_kisi_id = app_kisi_id()` veya `bolum_yetkileri`) **OR** `tedarikci`/`avukat` kendi carisi (`kaynak_id = app_kisi_id() OR hedef_id = app_kisi_id()`).
- **`tahsilatlar`:** `app_is_yapi_yonetici_donem(yapi_id, olusturulma_tarihi)` **OR** `odeyen_kisi_id = app_kisi_id()` **OR** bağlı tahakkuk üzerinden sakin / `tedarikci` / `avukat`.
- **`odeme_niyetleri`, `odeme_bildirimleri`, `avans_hareketleri`:** İlgili kişi (`odeyen_kisi_id`/`gonderen_kisi_id`/`aktor_id = app_kisi_id()`) **OR** `app_is_yapi_yonetici_donem(yapi_id, olusturulma_tarihi)`.
- **`cuzdanlar`, `avans_bakiyeleri`, `butceler`, `alt_butceler`, `mutabakat_uyarilari`:** `app_is_yapi_yonetici_aktif(yapi_id)` *(eski yönetici canlı bakiye göremez; `denetci`/`temsilci` yalnızca `SECURITY DEFINER` `cuzdanOzetGetir` RPC kullanır).*
- **`denetim_kayitlari`:** `app_is_yapi_yonetici_aktif(yapi_id)` **OR** `olusturulma_tarihi` / `kaynak_olusturulma_tarihi` kendi `gorev_donemleri` `[baslangic, bitis)` aralığında olan eski yönetici (correlated JOIN yok).
- **`kisi_ibanlari` (Global IBAN Gizliliği):** `kisiler.ibanlari` doğrudan başka yapı yöneticilerine açılmaz; yalnızca `kisi_id = app_kisi_id()` **OR** kişinin o yapıda aktif `tedarikci`/`avukat` rolü bulunduğu aktif yöneticiler (`app_is_yapi_yonetici_aktif(yapi_id)`) tarafından `kisi_ibanlari` / `kisiOzetGetir` üzerinden okunur.
- **`kisi_hassas_veriler`:** Doğrudan istemci okuması yalnızca `kisi_id = app_kisi_id()`; yönetici TCKN okuması yalnızca `denetim_kayitlari`na `'tcknRead'` düşen RPC ile.

---

## 4. Tam Rol × Ekran Erişim Matrisi

*(**Tam** = okuma + yazma, **SO** = salt-okunur, **Özet** = kişi/bölüm detayı olmadan toplu özet, **Kendi** = yalnızca kendi kayıtları, **403** = kapalı.)*

| Ekran | `rolsüz` | `sistemYon.` | `orgYon.` | `yonetici` | `eski yön.` | `denetci` | `temsilci` | `malik` | `kiraci` | `ayr. malik` | `ayr. kiracı` | `sakin` | `personel` | `tedarikci` | `avukat` |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| `/giris`, `/kayit`, `/sifre-sifirla` | Tam | SO (yönl.) | SO (yönl.) | SO (yönl.) | SO (yönl.) | SO (yönl.) | SO (yönl.) | SO (yönl.) | SO (yönl.) | SO (yönl.) | SO (yönl.) | SO (yönl.) | SO (yönl.) | SO (yönl.) | SO (yönl.) |
| `/baslangic`, `/davet-sahiplen` | Tam | SO | SO | SO | SO | SO | SO | SO | SO | SO | SO | SO | SO | SO | SO |
| `/yapilar`, `/yapi/:id` | 403 | SO (audit) | Tam (org) | Tam | SO (dönem) | Özet | Özet (blok) | 403 | 403 | 403 | 403 | 403 | 403 | 403 | 403 |
| `/yapilar/yeni` | Tam (ilk; e-posta/tel doğr.) | SO (break-glass) | Tam (org) | Tam | 403 | 403 | 403 | 403 | 403 | 403 | 403 | 403 | 403 | 403 | 403 |
| `/yapi/:id/bolum/:bolumId` | 403 | SO (audit) | Tam (org) | Tam | SO (dönem) | 403 | 403 | Kendi (SO) | Kendi (SO) | 403 | 403 | 403 *(RLS: yalnızca etiket/rez. bağlamı)* | 403 | 403 | 403 |
| `/yapi/:id/ayarlar`, `/sanal-pos`, `/kurulum`, `/davetler`, `/kvkk`, `/onboarding-import` | 403 | SO (break-glass) | Tam (org) | Tam | 403 | 403 | 403 | 403 | 403 | 403 | 403 | 403 | 403 | 403 | 403 |
| `/yapi/:id/devir-teslim` | 403 | SO (audit) | Tam (org) | Tam | SO + Onay/İtiraz | 403 | 403 | 403 | 403 | 403 | 403 | 403 | 403 | 403 | 403 |
| `/yapi/:id/finans`, `/tahakkuklar/:id`, `/tahsilatlar`, `/tahsilatlar/:id`, `/butce`, `/beklenen`, `/gecikmis-*` | 403 | SO (audit) | Tam (org) | Tam | SO (dönem) | Maskeli (`denetciHareketGetir`) | 403 | 403 | 403 | 403 | 403 | 403 | 403 | 403 | Dava/cari SO |
| `/yapi/:id/ozet-rapor` | 403 | SO (audit) | SO | SO | SO (dönem) | Özet + Şerh | Özet (blok) | 403 | 403 | 403 | 403 | 403 | 403 | 403 | 403 |
| `/yapi/:id/avans-havuzu`, `/ic-tahakkuklar` | 403 | SO (audit) | Tam (org) | Tam | SO (dönem) | 403 | 403 | 403 | 403 | 403 | 403 | 403 | 403 | 403 | 403 |
| `/yapi/:id/cuzdanlar`, `/:cuzdanId` | 403 | SO (audit) | Tam (org) | Tam | 403 | Özet (`cuzdanOzetGetir`) | Özet (blok) | 403 | 403 | 403 | 403 | 403 | 403 | 403 | 403 |
| `/yapi/:id/isletme-projeleri*`, `/periyodik-sablonlar`, `/sayac-okuma` | 403 | SO (audit) | Tam (org) | Tam | SO (dönem) | Özet | Özet (blok) | 403 | 403 | 403 | 403 | 403 | 403 | 403 | 403 |
| `/yapi/:id/banka-eslestirme`, `/odeme-bildirimleri` | 403 | SO (audit) | Tam (org) | Tam | SO (dönem) | Maskeli (`denetciHareketGetir`) | 403 | 403 | 403 | 403 | 403 | 403 | 403 | 403 | 403 |
| `/yapi/:id/raporlar` | 403 | SO (audit) | Tam (org) | Tam | SO (dönem/arşiv) | Özet PDF/XLS | Özet (blok) | 403 | 403 | 403 | 403 | 403 | 403 | 403 | İcra dökümü |
| `/yapi/:id/denetim-kayitlari` | 403 | SO (audit) | SO + Export | SO + Export | SO + Export | SO + Şerh | 403 | 403 | 403 | 403 | 403 | 403 | 403 | 403 | 403 |
| `/yapi/:id/talepler*` | 403 | SO (audit) | Tam (org) | Tam | 403 | 403 | Blok (SO + ortak alan `talepOlustur`) + Not | Kendi | Kendi | 403 | 403 | Kendi | Atanan (`gorevAlanlari`) + ortak alan `talepOlustur` | 403 | 403 |
| `/yapi/:id/davalar*` | 403 | SO (audit) | Tam (org) | Tam | SO (dönem) | 403 | 403 | 403 | 403 | 403 | 403 | 403 | 403 | 403 | Atanan (`avukatDavaGuncelle`) |
| `/yapi/:id/kararlar*`, `/belgeler`, `/duyurular*` | 403 | SO (audit) | Tam (org) | Tam | SO (dönem) | SO + Ekle (`denetimKurulu`) | SO (blok) | Redirect → `/sakin/*` *(belge: tür kısıtlı)* | Redirect → `/sakin/*` | 403 | 403 | Redirect → `/sakin/duyurular` | Duyuru SO | İlgili belge | İlgili karar |
| `/yapi/:id/genel-kurul`, `/anketler` | 403 | SO (audit) | Tam (org) | Tam | 403 | Özet (anonim) | Kurul Oy + Anonim | Oy | Anket (hedefse) | 403 | 403 | Anket (hedefse) | 403 | 403 | 403 |
| `/yapi/:id/guvenlik` | 403 | 403 | Tam (org) | Tam | 403 | 403 | 403 | 403 | 403 | 403 | 403 | 403 | `guvenlik`/`danisma` | 403 | 403 |
| `/yapi/:id/rezervasyon` | 403 | 403 | Tam (org) | Tam | 403 | 403 | 403 | Kendi (`aktifKiracilar.isEmpty`) | Kendi (öncelikli) | 403 | 403 | Kendi (bağlısı aktifse) | Onay/Ret (`guvenlik`/`danisma`) | 403 | 403 |
| `/kisiler`, `/kisi/:kisiId` | 403 | SO (audit) | Tam (org) | Tam | SO (maskeli) | 403 | 403 | Kendi | Kendi | Kendi | Kendi | Kendi | `plakaSorgula` | Kendi özet | Kendi özet |
| `/sakin/bakiye`, `/sakin/odeme`, `/sakin/odeme/sonuc` | 403 | 403 | 403 | 403 | 403 | 403 | 403 | Kendi (Tam + kiracı öde + dava özeti SO) | Kendi (Tam + dava özeti SO) | Kendi (SO + Öde + dava özeti) | Kendi (SO + Öde + dava özeti) | 403 | 403 | 403 | 403 |
| `/sakin/talepler`, `/duyurular`, `/rezervasyon` | 403 | 403 | 403 | 403 | 403 | 403 | 403 | Kendi (rez.: boşsa) | Kendi (öncelikli) | 403 | 403 | Kendi (bağlısı aktifse) | 403 | 403 | 403 |
| `/sakin/kararlar`, `/belgeler`, `/anketler` | 403 | 403 | 403 | 403 | 403 | 403 | 403 | SO / Oy | Anket (hedefse) | 403 | 403 | Anket (hedefse) | 403 | 403 | 403 |
| `/tedarikci*` | 403 | 403 | 403 | 403 | 403 | 403 | 403 | 403 | 403 | 403 | 403 | 403 | 403 | Kendi (Tam) | 403 |
| `/avukat` | 403 | 403 | 403 | 403 | 403 | 403 | 403 | 403 | 403 | 403 | 403 | 403 | 403 | 403 | Kendi (Atanan davalar & cari) |
| `/hesap/*`, `/bildirimler` | Tam | Tam | Tam | Tam | Tam | Tam | Tam | Tam | Tam | Tam | Tam | Tam | Tam | Tam | Tam |
| `/yapi/:id/bildirimler`, `/yapi/:id/bildirim-sablonlari` | 403 | SO (audit) | Tam (org) | Tam | SO (dönem; şablon 403) | 403 | 403 | 403 | 403 | 403 | 403 | 403 | 403 | 403 | 403 |
| `/yapi/:id/raporlar/asenkron` | 403 | SO (audit) | Tam (org) | Tam | SO (dönem) | Özet | Özet (blok) | 403 | 403 | 403 | 403 | 403 | 403 | 403 | İcra dökümü |
| `/org/:orgId/*` | 403 | SO (audit) | Tam (kendi org) | 403 | 403 | 403 | 403 | 403 | 403 | 403 | 403 | 403 | 403 | 403 | 403 |
| `/sistem/*`, `/sistem/kvkk` | 403 | Tam | 403 (`organizasyonlar` kendi SO) | 403 | 403 | 403 | 403 | 403 | 403 | 403 | 403 | 403 | 403 | 403 | 403 |
| `/yasal/*`, `/destek`, `/hata/*`, `/bakim`, `/guncelleme-gerekli` | SO | SO (`/bakim` bypass) | SO | SO | SO | SO | SO | SO | SO | SO | SO | SO | SO | SO | SO |

*(Not: Dışarıdan atanan yapı rolsüz `vekil` portalı v1.1+ Faz 4 kapsamındadır; v1.0'da korumalı rotalarda `/hata/403` görür. Görev süresi bitmiş `eski denetci`, `eski temsilci` ve `eski avukat` tüm yapı ekranlarında `403` alır — yalnızca `eski yönetici` görev dönemi aralığında salt-okunur erişime sahiptir. `malik` için `belgeler` yalnızca `yonetimPlani`, `sigortaPolicesi`, `periyodikRapor`, `sertifika` türlerinde açıktır.)*

---

## 5. Oturum, Rate-Limit, PII Maskeleme & KVKK

- **Oturum & MFA Sunucu Zorlaması:** `sistemYoneticisi` ve `organizasyonYoneticisi` için **MFA (TOTP) zorunlu** olup mutasyon Edge Function'ları JWT'de `firebase.sign_in_second_factor = 'totp'` claim'ini sunucuda doğrular; parola min `10` karakter; web idle timeout `30 dk`; `tumCihazlardanCikisYap` → `revokeRefreshTokens`. Firebase App Check ve CORS allowlist aktiftir.
- **Break-Glass Onayı (`sistemYoneticisi`):** Müşteri verisi üzerinde müdahale gerektiğinde `/sistem/destek` üzerinden gerekçe + max `60 dk` süre sınırlı break-glass oturumu başlatılır; kalan süre üst bantta görünür, manuel sonlandırılabilir veya süre bitince otomatik kapanır ve tüm adımlar `denetim_kayitlari`na düşer.
- **Claim Hydration:** `yapiOlustur` ve `davetDogrulaVeSahiplen` yanıtı `claimRefreshRequired: true` döndürür; `kisiId` claim'i eksikse istemci tek seferlik `getIdToken(true)` çalıştırır.
- **Rate-Limit Uygulama Katmanı:** Upstash Redis / Supabase PG sliding-window tablosu üzerinden uygulanır; aşımda `429 RATE_LIMIT_ASILDI` ve `Retry-After` (saniye) header'ı döner. Limitler: Auth/OTP (`5 / 15 dk`), Davet SMS (`3 / saat / numara`, `20 / saat / yönetici`), Finansal yazma (`30 / dk`), `plakaSorgula` (`30 / dk`), `kvkkVeriDisaAktar` (`1 / 24 sa`), Rapor export (`10 / saat`), Dosya yükleme (`20 / 10 dk`).
- **Dosya Yükleme Magic-Byte Kontrolü & Storage Kuralları:** `storage.rules` doğrudan istemci okumasını kapatır (`allow read: if false`), yazma yalnızca `dekontlar/{yapiId}/{uid}/{fileName}` (`≤ 5 MB`, `PDF/PNG/JPEG/WEBP`) yoluna açıktır. Yükleme sonrası Edge Function (`odemeBildirimiOlustur`, `dekontUrlGetir`) ilk `16 byte` imzasını doğrular (`PDF: %PDF`, `PNG: 89 50 4E 47`, `JPEG: FF D8 FF`, `WEBP: RIFF....WEBP`) ve `15 dk` (`900 sn`) süreli GCS V4 signed URL üretir (`FIREBASE_SERVICE_ACCOUNT_JSON` secret'ı ile); uzantı/MIME tek başına yeterli değildir.
- **PII Maskeleme (`maskSensitiveFields(jsonb)` Allowlist):** Kara liste değil **alan bazlı allowlist** (`id`, `yapiId`, `bolumId`, `tutarKurus`, `farkKurus`, `durum`, `kategoriKodu`, `kararId`, `kararDurumu`, `kendiIslemiMi`, `orgYoneticiMudahalesi`, `yontem`, `fonTuru`, `zamani`, `sonOdeme`, `islemTipi` vb.). Allowlist dışı alanlar filtrelenir; özel maskelenenler: `tckn` → `***********`, `ibanNo` → ilk 4 + son 4 hane, `telefon` → `05** *** ** 67`, `eposta` → `a***@d***.com`, `acikAdres`/`dekontPath` → `[MASKED]`. İç içe JSON nesne/dizileri özyinelemeli taranır. `tahsilatDuzelt` / `faizIndirimiUygula` audit özetlerine canlı `cuzdan.guncel_bakiye_kurus` **yazılmaz**.
- **KVKK (Madde 9 & Silme/Export):**
  - AB bölgesi (`eu-central-1` / `europe-west3`), DPA / Standart Sözleşme ve sürüm takipli `aydinlatmaVersiyonu` + `acikRizaVersiyonu`.
  - **Borçlu Kullanıcı Kuralı:** Dava açılmamış açık borç hesap silmeyi **bloke etmez**; `tahakkuklar`/`tahsilatlar` 10 yıl yasal saklama kapsamında korunur, iletişim kanalları kapatılır ve auth hesabı (başka aktif bağ yoksa) silinir.
  - **Dekont Saklama Ayrımı:** Onaylı `tahsilatlar` ve aktif `davalar` dekontları **10 yıl yasal saklama kapsamında** korunur; yalnızca `reddedildi` / tahsilata dönüşmemiş `odeme_bildirimleri.dekont_path` dosyaları DB + Storage'dan silinir.
  - Çoklu yapıda aktif dava/sözleşme varsa `hukukiSaklama: true` ile `kisi_hassas_veriler` izole tutulur ve `admin.auth().deleteUser(uid)` yalnızca tüm bağlar kapandığında çalışır.
  - App Store / Google Play gereği re-auth'lu uygulama içi hesap silme.

<!-- LOSSLESS_REFERENCE_START -->

---

> **Kayıpsız Tam RBAC, Yetki Matrisi, SoD, KVKK & Erişim Matrisi:** Aşağıdaki bölümler orijinal şartnameden eksiksiz aktarılmıştır.

## Tam Referans — Yetki Matrisi Dart Modeli (`GorevDonemi`, `YapiYetkiKaydi`)

### YETKİ MATRİSİ (`YapiYetkiKaydi`)

Supabase PostgreSQL **`yapi_yetkileri`** tablosu, **`kisi_roller`** tablosuyla aynı ACID transaction içinde senkronize tutulur (ayrı DB koleksiyonu veya Firebase Custom Claim şişmesi yoktur; token'da yalnızca `kisiId` tutulur).

```dart
@freezed
class GorevDonemi with _$GorevDonemi {
  const factory GorevDonemi({
    @TimestampConverter() required DateTime baslangic,
    @OptionalTimestampConverter() DateTime? bitis, // Null ise görev devam ediyor
  }) = _GorevDonemi;

  factory GorevDonemi.fromJson(Map<String, dynamic> json) => _$GorevDonemiFromJson(json);
}

@freezed
class YapiYetkiKaydi with _$YapiYetkiKaydi {
  const factory YapiYetkiKaydi({
    @Default(1) int schemaVersion,
    required String authUid,
    required String yapiId,
    @Default([]) List<RolTipi> aktifRoller, // İlgili yapıda ŞU AN aktif olan roller (örn. eski yönetici aynı zamanda malik ise malik burada kalır, yonetici çıkarılır)
    @Default([]) List<RolTipi> gecmisRoller, // Görevi bitmiş tarihsel roller (örn. eski yonetici)
    @Default([]) List<String> bolumIdleri, // Sakin/malik/kiracı için yalnızca AKTİF yetkili olduğu bölüm id'leri (ayrılınca çıkarılır; geçmiş borçlar yalnızca sorumlu_kisi_id ile görünür)
    @Default([]) List<Map<String, dynamic>> bolumYetkileri, // PostgreSQL JSONB ile birebir snake_case anahtarlar: [{'bolum_id': ..., 'rol_tipi': 'malik'|'kiraci', 'baslangic': ISO8601}] — çoklu rolde gorevBaslangic çakışmasını önler
    @Default([]) List<String> blokIdleri, // temsilci rolü için şu an yetkili olduğu blok id'leri (toplu yapı izolasyonu)
    @Default([]) List<String> gecmisBlokIdleri, // temsilci bloğu değiştiğinde tarihsel iz için korunur
    @Default([]) List<String> gorevAlanlari, // personel rolü için aktif görev alanları birleşimi ('guvenlik' | 'teknik' | 'temizlik' | 'danisma') — Supabase RLS ve RPC tarafından doğrudan okunur
    @Default(true) bool yoneticiAktifMi, // Yönetici yazma yetkisinin hızlı özeti (yönetici ayrıldığında false yapılır; aktif malik/kiracı rollerini etkilemez)
    @TimestampConverter() required DateTime gorevBaslangic, // Aktif/son görev dönemi başlangıcı (hızlı özet)
    @OptionalTimestampConverter() DateTime? gorevBitis, // Null ise yönetici görevi devam ediyor; doluysa yalnızca gorevDonemleri aralıkları salt-okunur
    @Default([]) List<GorevDonemi> gorevDonemleri, // Aynı yöneticinin birden fazla dönemde seçilmesi halinde önceki dönemlerin korunmasını sağlar
    @Default({}) Map<String, List<GorevDonemi>> rolGorevDonemleri, // denetci/temsilci/tedarikci gibi diğer rollerin tarihsel görev aralıkları (yönetici gorevDonemleri'nden ayrı izlenir)
    @TimestampConverter() required DateTime guncellenmeTarihi,
  }) = _YapiYetkiKaydi;

  factory YapiYetkiKaydi.fromJson(Map<String, dynamic> json) => _$YapiYetkiKaydiFromJson(json);
}
```

## Tam Referans — RLS, Append-Only, SoD & Çoklu Rol İlkeleri

## SUPABASE (POSTGRESQL) RLS VE APPEND-ONLY İLKELERİ

1. **Append-Only SQL Trigger:** `tahakkuklar`, `tahsilatlar`, `avans_hareketleri`, `denetim_kayitlari` ve `mutabakat_uyarilari` tablolarında `DELETE` her koşulda trigger ile reddedilir; `tahakkuklar` tutar/taraf alanları `UPDATE` edilemez (bakiye/faiz/aktiflik yalnızca RPC ile güncellenir).
2. **İstemci Yazma Yasağı:** Finansal tablolara istemciden doğrudan `INSERT`/`UPDATE`/`DELETE` izni verilmez; tüm mutasyonlar `SECURITY DEFINER` RPC veya service-role Edge Function üzerinden çalışır.
3. **Satır Bazlı İzolasyon (RLS) ve `yapi_yetkileri` Projeksiyonu:** Supabase Edge Functions (`set_config('app.auth_uid', $1, true)`) ve Third-Party Firebase JWT doğrudan okumaları (`auth.jwt() ->> 'sub'`) ortak **`app_auth_uid()`** / **`app_kisi_id()`** SQL fonksiyonları üzerinden aynı RLS politikasını çalıştırır (transaction-yerel bağlam PgBouncer/Supavisor transaction pooling altında oturum sızıntısını kesin olarak önler). Supabase `yapi_yetkileri` kayıtları `rolSenkronizeEt` + outbox ile Supabase **`yapi_yetkileri`** tablosuna (`gorev_donemleri JSONB` dahil) ve **`organizasyon_yetkileri`** tablosuna projekte edilir. RLS politikaları `EXISTS (SELECT 1 FROM yapi_yetkileri y WHERE y.auth_uid = app_auth_uid() AND y.yapi_id = ...)` üzerinden aşağıdaki kapsamı uygular:
   - Aktif yönetici: yetkili `yapi_id` altındaki tüm kayıtları (ve `ic_tahakkuk_mi = true` ise `kaynak_id` / `hedef_id` eşleşen karşı yapı tahakkuklarını) görür. **`topluYapi` Kalıtımı:** Bir `topluYapi` yöneticisi altındaki `blok`lar için ek `KisiRol` atanmadan **salt-okunur özet ve `icTahakkuk` erişimini** miras alır; alt blok içinde doğrudan yazma işlemi açık blok ataması veya `organizasyonYoneticisi` yetkisi gerektirir.
   - Eski yönetici: işlemsel tablolarda (`tahakkuklar`, `tahsilatlar`, `banka_hareketleri`, `odeme_bildirimleri`, `odeme_niyetleri`, `avans_hareketleri`, `sayac_okumalari`, `cuzdan_transferleri`) yalnızca **`gorev_donemleri` içindeki herhangi bir yarı açık `[baslangic, bitis)` aralığına** (`olusturulma_tarihi >= baslangic AND olusturulma_tarihi < bitis`) düşen kayıtları salt-okunur görür (devir anındaki milisaniyede iki yönetici çakışması önlenir). `denetim_kayitlari`nda ise kendi dönemindeki kayıtların yanında, yeni yöneticinin o dönemdeki bir kayda (ör. `tahsilatDuzelt`, `faizIndirimiUygula`) yaptığı düzeltmelerin (`dokuman_id` eşleşen) audit izini salt-okunur görür. **Canlı bakiye sızıntısını önlemek için** görevden ayrılmış eski yönetici `cuzdanlar` ve `avans_bakiyeleri` tablolarının güncel canlı satırlarını okuyamaz; bunun yerine kendi görev dönemine ait `devir_teslim_tutanaklari.cuzdan_bakiyeleri_ozet_kurus` ve `eski_butceler` kayıtlarını salt-okunur görür. *(Eski yönetici aynı zamanda aktif `malik` ise kendi bölümünün malik hakları `aktifRoller` üzerinden korunur.)*
   - **Kiracı (`kiraci`):** Aktif kiracı: `bolum_id = ANY(bolum_idleri)` **ve** (`sorumlu_kisi_id = kisi_id` veya (`sorumluluk_tipi = 'kiraci'` ve `zamani >= gorev_baslangic`)). Ayrılan kiracının `bolum_id` değeri `bolum_idleri`nden çıkarılır; yalnızca kendi dönemine ait **`sorumlu_kisi_id = kisi_id`** kayıtlarını salt-okunur görebilir (yeni sakinin borcunu göremez).
   - **Malik (`malik`):** Aktif malik (hisseli malikler dahil): `bolum_id = ANY(bolum_idleri)` **ve** (`sorumlu_kisi_id = kisi_id` veya (`sorumluluk_tipi = 'malik'` ve `zamani >= gorev_baslangic`)). **KMK Müteselsil Sorumluluk Özeti & Ödeme:** Kiraya verdiği bölümde `kiraci` sorumluluğundaki gecikmiş borçlardan müteselsil sorumlu olduğu için `malik`, `malikKiraciGecikmisOzetGetir` RPC’si üzerinden kiracının **yalnızca gecikmiş tutar/vade durum özetini** (kiracı kişisel verisi ve ödeme kanalı detayları gizli) salt-okunur görebilir; `malikKiraciBorcuOde` ile ödeme yaptığında oluşan `Tahsilat`/`OdemeNiyeti` üzerinde `odeyen_kisi_id = malik.kisiId` set edilir (böylece malik kendi makbuzunu/tahsilatını RLS üzerinden okuyabilir) ve fazla ödeme (`avansaAktarilanKurus`) varsayılan olarak açıkça *"Kiracı avansına aktar"* seçilmedikçe **ödeyen `malik`'in** `AvansBakiye` havuzuna işlenir. Ayrılan malikin `bolum_id` değeri `bolum_idleri`nden çıkarılır; yalnızca `sorumlu_kisi_id = kisi_id` kayıtlarını görür. Backend `sorumluluk_tipi == 'malik'` tahakkuklarında `Bolum.iletisimKisisiId` (kiracı olabilir) yerine `Bolum.varsayilanBorcSorumluMalikId` (veya tek aktif malik) seçer. **Hisseli Fazla Ödeme (`AvansBakiye`) Kuralı:** Ortak maliklerden biri borcu fazla öderse artan tutar varsayılan olarak `aktor_id = tahakkuk.sorumlu_kisi_id` havuzuna işlenir (formda açıkça *"Ödeyen malik avansına aktar"* seçilmedikçe).
   - **Hane Halkı (`sakin`):** Finansal tablolara erişimi varsayılan olarak kapalıdır (yalnızca talep/duyuru/anket ekranları).
   - **Yapı Sorumluluğu (`SorumlulukTipi.yapi`):** Yalnızca aktif/dönem içi `yonetici` ve `organizasyonYoneticisi` satır bazlı görebilir; `temsilci`, sakin/kiracı/malik ekranlarında tekil satırlar değil yalnızca `butceler`/`alt_butceler` üzerinden gelir-gider kalemi bazında **toplu özetler** paylaşılır.
   - **`denetci` (KMK m. 41 Bağımsız Denetim) vs `temsilci` (KMK Blok Temsilcisi):** İki rol **birbirinden farklıdır**:
     - **`denetci` (Yapı Denetçisi):** Sakin kişisel verileri (ad/tel/TCKN/IBAN) maskelenmiş olarak yapı genelinde **`denetciOzetGetir`** ile bütçe/bakiye toplamlarını ve **`denetciHareketGetir`** RPC’si ile **gider tahakkuklarını, banka hareket/virmanlarını, ters kayıtları, faiz aflarını ve maskeli `denetim_kayitlari`nı** salt-okunur denetleyebilir. Bireysel sakin borç/kimlik satırları kapalıdır.
     - **`temsilci` (Blok Temsilcisi):** Atandığı blok (`blokIdleri`) kapsamında **`temsilciBlokOzetGetir`** ile blok finansal özetini görür, blok ortak alan **`talepler`ini** salt-okunur takip eder, **Temsilciler Kurulunda** oy kullanır ve yöneticiye blok notu/geri bildirimi iletir. Bireysel sakin borç veya kişisel verileri kapalıdır.
   - **`tedarikci` (Kendi Cari Kapsamı) ve `avukat` (Atanan Dava + Kendi Cari Kapsamı):** Yönetici davet bağlantısı gönderene kadar pasif cari kart olarak tutulurlar. `tedarikci` kayıt sonrası yalnızca **kendisine atanmış işleri (`talepler`), kendi `tahakkuklar`ını ve kendisine yapılan `tahsilatlar`ı** `(kaynak_id = app_kisi_id() OR hedef_id = app_kisi_id())` koşuluyla ve **`'tedarikci' = ANY(y.aktif_roller)`** şartıyla salt-okunur görür; atanan işi fotoğraflı ve açıklamalı olarak **`cozuldu`** durumuna çekebilir. `avukat` kayıt sonrası yalnızca **kendisine atanmış `davalar`ı**, bu davalara bağlı `tahakkuklar`/icra dökümlerini ve **kendi vekalet ücreti/masraf cari `tahakkuklar`/`tahsilatlar`ını** (`'avukat' = ANY(y.aktif_roller)` ve `(kaynak_id = app_kisi_id() OR hedef_id = app_kisi_id())`) salt-okunur görebilir. **`personel`** rolünün Supabase finansal tablolarına erişimi tamamen kapalıdır (**deny-all**).
   - **Görevler Ayrılığı (SoD) ve Çoklu Rol Kısıtı:**
     - Aynı `yapiId` **ve bağlı `ustYapiId`/alt `blok` hiyerarşisi** genelinde aynı kullanıcının `aktifRoller` listesinde **`yonetici` ve `denetci` birlikte bulunamaz** (`rolSenkronizeEt` `GECERSIZ_DURUM_GECISI` ile reddeder). **Aynı şekilde `organizasyonYoneticisi`** rolüne sahip kullanıcı, bağlı olduğu organizasyondaki hiçbir yapıda `denetci` olarak atanamaz (ve tersi: `rolSenkronizeEt` / `organizasyon_yetkileri` atamasında `GECERSIZ_DURUM_GECISI`).
     - **Geçmiş Dönem Denetim Kısıtı (Cooling-Off — Tek Kural):** `gecmisRoller` içinde `yonetici` olan kullanıcı `denetci` olarak atanabilir; ancak `denetciOzetGetir` ve `denetciHareketGetir` RPC'leri kendi `gorev_donemleri` aralığına düşen dönem/kayıtları otomatik hariç tutar (`403 YETKI_YOK`) ve UI'da uyarı bandı gösterilir.
     - **Çıkar Çatışması (`kendiIslemiMi` — İkinci Onay Yok):** `yonetici` aynı zamanda `malik`/`kiraci`, **`tedarikci`** veya **`avukat`** ise kendi bölümü/carisi/davasına ait işlemler **ikinci onay aranmadan** kaydedilir; `denetim_kayitlari.yeni_ozet` içine **`"kendiIslemiMi": true`** yazılır ve yapıda varsa `orgYon.`/`denetci`ye bildirim düşer. **`denetci`** aynı yapıda `tedarikci` veya `avukat` ise kendi cari/dava satırları `denetciHareketGetir`'de otomatik hariç tutulur.
     - **Global `Kisi.ibanlari` Gizliliği:** Aynı kişi bir sitede `tedarikci`/`avukat`, başka bir sitede `malik` olduğunda `ibanlari` bilgisi yalnızca o kişinin aktif `tedarikci`/`avukat` rolü veya açık ödeme gereksinimi bulunan yapılardaki yetkililere açıktır; diğer yapı yöneticilerine sunucuda maskelenir/gizlenir.
   - **Sistem Tabloları (`bildirim_kuyrugu`, `idempotency_keys`):** RLS aktiftir ve tüm istemci rollerine **tamamen kapalıdır (deny-all)**; yalnızca `service_role` erişebilir.
   - **`sistemYoneticisi` (Break-Glass Sınırı):** Edge Function/JWT oturumunda global **`sistem_yoneticileri`** tablosu (`app_is_sistem_yoneticisi()`) üzerinden `mutabakat_uyarilari` inceleme/çözme, `bildirimYenidenDene`, `smsKontorYukle`, `abonelikUzat` ve POS onayları doğrudan yetkilidir. **Müşteri yapılarındaki veri değişiklikleri** (devir, ayar, finansal kayıt) varsayılan olarak kapalıdır ve yalnızca gerekçe + süre sınırlı **break-glass** onayıyla (`denetim_kayitlari`na düşülerek) yapılabilir.
   - **`organizasyonYoneticisi`:** `organizasyon_yetkileri` (`app.organizasyon_id` veya `EXISTS`) üzerinden bağlı tüm yapıların özetlerine ve devir/atama işlemlerine yetkilidir. Bir yapıya `yonetici` atamadan doğrudan finansal/operasyonel mutasyon yaptığında `denetim_kayitlari.yeni_ozet` içine **`"orgYoneticiMudahalesi": true`** bayrağı yazılır.
   - `denetci`, `temsilci`, `personel`, `tedarikci`: aşağıdaki Supabase PostgreSQL erişim kapsamıyla birebir aynı kurala tabidir.

## Tam Referans — Yedekleme, Felaket Kurtarma & KVKK Silme Politikası

## YEDEKLEME, FELAKET KURTARMA VE KVKK SİLME POLİTİKASI

- **Yedekleme ve Kurtarma:** **Supabase (PostgreSQL)** tarafında Point-in-Time Recovery (PITR) ve günlük şifreli `pg_dump` arşivi; **Firebase Storage** dosyaları için ayrı bölgede KMS şifreli yedek alınır.
- **KVKK Yurt Dışı Veri Aktarımı ve Rıza Versiyonlaması (Madde 9):** Supabase ve Firebase barındırma bölgeleri yurt dışındaysa canlıya alım öncesinde veri işleyen sözleşmeleri (DPA), KVKK **Standart Sözleşme** bildirimi ve kullanıcı bazlı sürüm takipli onay kayıtları (`Kullanici.aydinlatmaVersiyonu`, `acikRizaVersiyonu`, `hukukiOnayTarihi`) zorunludur; aydınlatma veya rıza metni güncellendiğinde kullanıcıdan yeniden onay alınır.
- **KVKK “Verilerimi Sil” Talebi Politikası:** Bir kişi verilerinin silinmesini talep ettiğinde Supabase Edge Functions (`kvkkVeriSilmeIsle`) aşağıdaki kuralları atomik olarak uygular ve `denetim_kayitlari`na `'kvkkErase'` kaydı düşer:
  1. **Resmi Saklama:** KMK, TTK, vergi ve hukuk gereği resmi olarak tutulması zorunlu tüm kayıtlarda (`tahakkuklar`, `tahsilatlar`, `kararlar`, `davalar`, `devir_teslim_tutanaklari`) kişi verisi korunmaya devam eder.
  2. **İletişim Kanallarının Kapatılması:** Kişiye bağlı tüm `iletisimler` kayıtları `aktifMi: false` yapılır, denormalize `Kisi.birincilIletisim`, aktif `Sakin.birincilIletisim` ve **`gecmis_sakinler` alt koleksiyonundaki gömülü `sakin.birincilIletisim`** alanları temizlenir, `kisi_tanimlayicilar` pasife çekilip serbest bırakılır, `KullaniciTercihleri` tüm bildirim kanallarında (`push`, `sms`, `eposta`) kapatılır ve `kullanicilar/{uid}/cihazlar` altındaki tüm FCM tokenları silinir; kişiye yeni bildirim/SMS/e-posta gönderilemez.
  3. **Hassas Verilerin Temizlenmesi ve Hukuki Saklama (Legal Hold):** Silme öncesi kişinin **tüm yetkili olduğu yapılarda (`yetkiliYapiIdleri`)** taraf olduğu aktif bir icra/dava (`aktifDavaVarMi`) veya devam eden sözleşme/rol bağı (`tedarikci` vb.) kontrol edilir; herhangi bir yapıda aktif dava varsa `kisi_hassas_veriler` (TCKN) dava kapanana kadar `hukukiSaklama: true` ile izole tutulur ve başka bir yapıda aktif hesabı/sözleşmesi varsa `admin.auth().deleteUser(uid)` **yalnızca o yapıdaki bağlar sonlandığında** çalıştırılır. **Dekont Saklama Ayrımı:** Onaylanmış `tahsilatlar` ve aktif `davalar`a bağlı `dekontPath` dosyaları **10 yıl yasal saklama kapsamında** korunur (yalnızca yetkili yönetici/dava/KVKK talebiyle erişilir); tahsilata dönüşmemiş veya `reddedildi` durumundaki `odeme_bildirimleri.dekontPath` dosyaları ise hem veritabanından (`dekont_path = NULL`) hem Firebase Storage'dan kalıcı olarak silinir. Aktif dava yoksa ve resmi saklama zorunluluğu bulunmayan tüm hassas bilgiler (`kisi_hassas_veriler`, `Kisi.fotoPath`, `Kisi.adresi`, `Kisi.ibanlari`, `Kisi.aramaAnahtarlari`, `kisi_davetler.hedefNormalizeDeger`, `bildirim_kuyrugu.icerik` ve resmi zorunluluk dışındaki `banka_hareketleri.gonderenAdi`/`gonderenIban` alanları) kalıcı olarak kaldırılır veya anonimleştirilir (`banka_hareketleri` bu alanlar için KVKK güncelleme istisnasına sahiptir); `denetim_kayitlari` içindeki `eskiOzet`/`yeniOzet` alanları **yazım anında allowlist tabanlı `maskSensitiveFields(jsonb)`** filtresinden geçirilerek ham TCKN/telefon/e-posta/IBAN/adres/`dekontPath` içermeyecek şekilde tutulur; `Kullanici.durum` değeri `silindi` yapılır ve **yeniden kayıt olabilmeyi engellememek için (çoklu yapı engeli yoksa) `admin.auth().deleteUser(uid)` çalıştırılır** (yasal/denetim kaydı `kvkk_talepleri` ve `denetim_kayitlari`nda kalır). **App Store / Google Play** gereği uygulama içi hesap silme akışı yeniden doğrulama (re-auth) ile sunulur.
  4. **KVKK Veri Dışa Aktarma (`kvkkVeriDisaAktar`):** `/hesap/profil` üzerinden re-auth + `24 saatte 1` rate-limit (`kvkk_talepleri` tablosundan denetlenir) ile kullanıcının kendi kişisel ve finansal verileri **JSON** formatında paketlenir, kısa ömürlü imzalı indirme bağlantısıyla sunulur ve işlem `denetim_kayitlari`na `'kvkkExport'` olarak yazılır. Silme/export işlemlerinin asenkron durumu için tek kaynak (SSOT) Supabase `kvkk_talepleri` tablosudur.

## Tam Referans — Genişletilmiş Rol × Ekran Erişim Matrisi

## TAM ROL × EKRAN ERİŞİM MATRİSİ

*(Kısaltmalar: **Tam** = okuma + yetkili yazma, **SO** = salt-okunur, **Özet** = kişi/bölüm detayı olmadan toplu özet, **Kendi** = yalnızca kendi kayıtları, **403** = erişim kapalı.)*

| Ekran | `rolsüz` | `sistemYon.` | `orgYon.` | `yonetici` (aktif) | `eski yönetici` | `denetci` | `temsilci` | `malik` | `kiraci` | `ayrılan malik` | `ayrılan kiraci` | `sakin` | `personel` | `tedarikci` | `avukat` |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| `/baslangic`, `/davet-sahiplen` | Tam | SO | SO | SO | SO | SO | SO | SO | SO | SO | SO | SO | SO | SO | SO |
| `/yapilar`, `/yapi/:id` | 403 | SO (audit) | Tam (org) | Tam | SO (dönem) | Özet | Özet (blok) | 403 | 403 | 403 | 403 | 403 | 403 | 403 | 403 |
| `/yapi/:id/bolum/:bolumId` *(gecmis_sakinler sekmesi dahil)* | 403 | SO (audit) | Tam (org) | Tam | SO (dönem) | **403** | **403** | Kendi (SO) | Kendi (SO) | 403 | 403 | 403 | 403 | 403 | 403 |
| `/yapi/:id/ayarlar`, `/yapi/:id/ayarlar/sanal-pos`, `/yapi/:id/kurulum`, `/yapi/:id/davetler`, `/yapi/:id/kvkk`, `/onboarding-import` | 403 | SO (audit; break-glass) | Tam (org) | Tam | 403 | 403 | 403 | 403 | 403 | 403 | 403 | 403 | 403 | 403 | 403 |
| `/yapi/:id/devir-teslim` | 403 | SO (audit) | Tam (org) | Tam | SO + Onay/İtiraz (ilgili) | 403 | 403 | 403 | 403 | 403 | 403 | 403 | 403 | 403 | 403 |
| `/yapi/:id/finans`, `/tahakkuklar/:tahakkukId`, `/tahsilatlar`, `/tahsilatlar/:tahsilatId`, `/butce`, `/beklenen`, `/gecikmis-*` | 403 | SO (audit) | Tam (org) | Tam | SO (dönem) | **Özet / Maskeli (`denetciHareketGetir`: gider, ters kayıt, faiz affı)** | **403** | 403 | 403 | 403 | 403 | 403 | 403 | 403 | Atanan dava borçları (SO) |
| `/yapi/:id/ozet-rapor` | 403 | SO (audit) | SO | SO | SO (dönem) | **Özet + Şerh** | **Özet (blok)** | 403 | 403 | 403 | 403 | 403 | 403 | 403 | 403 |
| `/yapi/:id/avans-havuzu`, `/ic-tahakkuklar` | 403 | SO (audit) | Tam (org) | Tam (`icTahakkukTahsilatBaslat`) | SO (dönem; canlı avans kapalı) | 403 | 403 | 403 | 403 | 403 | 403 | 403 | 403 | 403 | 403 |
| `/yapi/:id/cuzdanlar`, `/yapi/:id/cuzdanlar/:cuzdanId` | 403 | SO (audit) | Tam (org) | Tam | **403 (devir özeti kullanılır)** | Özet (`cuzdanOzetGetir`) | Özet (`cuzdanOzetGetir`, yalnızca `yapiId == blokId` alt yapı cüzdanları; `ustYapi` gizli) | 403 | 403 | 403 | 403 | 403 | 403 | 403 | 403 |
| `/yapi/:id/isletme-projeleri`, `/isletme-projeleri/yeni`, `/:projeId`, `/periyodik-sablonlar`, `/sayac-okuma` | 403 | SO (audit) | Tam (org) | Tam | SO (dönem) | Özet (toplam / `sayacOzetGetir`) | Özet (blok / `sayacOzetGetir`) | 403 | 403 | 403 | 403 | 403 | 403 | 403 | 403 |
| `/yapi/:id/banka-eslestirme`, `/odeme-bildirimleri` | 403 | SO (audit) | Tam (org) | Tam | SO (dönem) | **Maskeli gider/virman (`denetciHareketGetir`)** | **403** | 403 | 403 | 403 | 403 | 403 | 403 | 403 | 403 |
| `/yapi/:id/raporlar` | 403 | SO (audit) | Tam (org) | Tam | SO (dönem/arşiv; canlı `cuzdanlar` hariç) | Özet PDF/XLS | Özet PDF/XLS (blok) | 403 | 403 | 403 | 403 | 403 | 403 | 403 | İcra dökümü (atanan) |
| `/yapi/:id/denetim-kayitlari` | 403 | SO (audit) | SO + Export (maskeli CSV/PDF) | SO + Export (maskeli CSV/PDF) | SO + Export (dönem+düz., maskeli) | **SO + Şerh (`denetimSerhiEkle`)** | **403** | 403 | 403 | 403 | 403 | 403 | 403 | 403 | 403 |
| `/yapi/:id/talepler`, `/yapi/:id/talepler/:talepId` | 403 | SO (audit) | Tam (org) | Tam | 403 | 403 | **Blok ortak alan (SO) + `blokNotuEkle`** | Kendi (oluştur) | Kendi (oluştur) | 403 | 403 | Kendi (oluştur) | Atanan (`teknik`/`temizlik`: `cozuldu`; `guvenlik`/`danisma`: okuma + `mazeretNotu` iade) | 403 | 403 |
| `/yapi/:id/davalar`, `/yapi/:id/davalar/:davaId` | 403 | SO (audit) | Tam (org) | Tam | SO (dönem) | 403 | 403 | 403 | 403 | 403 | 403 | 403 | 403 | 403 | **Atanan (`avukatDavaGuncelle` + döküm; icra masrafı yönetici onaylı)** |
| `/yapi/:id/kararlar`, `/:kararId`, `/belgeler`, `/duyurular`, `/:duyuruId` | 403 | SO (audit) | Tam (org) | Tam | SO (dönem) | SO (`denetimKarariEkle` PDF) | SO (blok + kurul) | Redirect → `/sakin/*` | Redirect → `/sakin/*` | 403 | 403 | Redirect → `/sakin/duyurular` | Duyuru SO | İlgili belge | İlgili karar özeti |
| `/yapi/:id/genel-kurul`, `/anketler` | 403 | SO (audit) | Tam (org) | Tam | 403 | **Özet (anonim nisap/karar)** | **Temsilciler Kurulu (Oy) + Anonim** | Oy (malik/hedef) | Anket (hedefse) | 403 | 403 | Anket (hedefse) | 403 | 403 | 403 |
| `/yapi/:id/guvenlik` | 403 | 403 | Tam (org) | Tam | 403 | 403 | 403 | 403 | 403 | 403 | 403 | 403 | Yazma + `plakaSorgula` (`guvenlik`/`danisma`) | 403 | 403 |
| `/yapi/:id/rezervasyon` | 403 | 403 | Tam (org) | Tam | 403 | 403 | 403 | Kendi (`aktifKiracilar.isEmpty` ise) | Kendi (öncelikli) | 403 | 403 | Kendi (bağlı olduğu malik/kiracı aktifse) | Onay/Ret (`guvenlik`/`danisma`) | 403 | 403 |
| `/kisiler`, `/kisi/:kisiId` | 403 | SO (audit) | Tam (org) | Tam | SO (hassas kapalı) | **403** | **403** | Kendi | Kendi | Kendi | Kendi | Kendi | `plakaSorgula` (`guvenlik`/`danisma`) | Kendi özet | Kendi özet |
| `/sakin/bakiye`, `/sakin/odeme` | 403 | 403 | 403 | 403 | 403 | 403 | 403 | Kendi (Tam + kiracı borcu öde) | Kendi (Tam) | **Kendi (SO+Ödeme+Ekstre)** | **Kendi (SO+Ödeme+Ekstre)** | 403 | 403 | 403 | 403 |
| `/sakin/talepler`, `/duyurular`, `/rezervasyon` | 403 | 403 | 403 | 403 | 403 | 403 | 403 | Kendi (rez.: `aktifKiracilar.isEmpty` ise) | Kendi (rez.: öncelikli) | 403 | 403 | Kendi (rez.: bağlı olduğu malik/kiracı aktifse) | 403 | 403 | 403 |
| `/sakin/kararlar`, `/belgeler`, `/anketler` | 403 | 403 | 403 | 403 | 403 | 403 | 403 | SO / Oy | Duyuru/Anket (hedefse); yönetim planı 403 | 403 | 403 | Anket (hedefse); Karar/Belge 403 | 403 | 403 | 403 |
| `/sakin/odeme/sonuc` | 403 | 403 | 403 | 403 | 403 | 403 | 403 | Kendi (SO) | Kendi (SO) | Kendi (SO) | Kendi (SO) | 403 | 403 | 403 | 403 |
| `/tedarikci`, `/isler/:talepId`, `/odemeler`, `/belgeler` | 403 | 403 | 403 | 403 | 403 | 403 | 403 | 403 | 403 | 403 | 403 | 403 | 403 | **Kendi (Tam)** | 403 |
| `/yapi/:id/bildirimler`, `/yapi/:id/bildirim-sablonlari` | 403 | SO (audit) | Tam (org) | Tam | SO (dönem; şablon 403) | 403 | 403 | 403 | 403 | 403 | 403 | 403 | 403 | 403 | 403 |
| `/hesap/profil`, `/hesap/ibanlar`, `/hesap/guvenlik`, `/hesap/kvkk-silme`, `/hesap/kvkk-disa-aktar`, `/bildirimler` | **Tam** | Tam | Tam | Tam | Tam | Tam | Tam | Tam | Tam | Tam | Tam | Tam | Tam | Tam | Tam |
| `/org/:orgId/panel`, `/org/:orgId/yoneticiler`, `/org/:orgId/sms-kontor`, `/org/:orgId/kvkk`, `/org/:orgId/raporlar`, `/org/:orgId/ayarlar` | 403 | SO (audit) | **Tam (kendi org)** | 403 | 403 | 403 | 403 | 403 | 403 | 403 | 403 | 403 | 403 | 403 | 403 |
| `/yapilar/yeni` | **Tam (ilk yapı; e-posta/tel doğr.)** | SO (break-glass) | Tam (org) | Tam (limit dahilinde) | 403 | 403 | 403 | 403 | 403 | 403 | 403 | 403 | 403 | 403 | 403 |
| `/yasal/*`, `/destek` | **SO** | SO | SO | SO | SO | SO | SO | SO | SO | SO | SO | SO | SO | SO | SO |
| `/hata/403`, `/hata/404`, `/bakim` | SO | SO (`/bakim` bypass) | SO | SO | SO | SO | SO | SO | SO | SO | SO | SO | SO | SO | SO |
| `/sistem/mutabakat-uyarilari`, `/sistem/dlq`, `/sistem/bildirim-kuyrugu`, `/sistem/cron-log`, `/sistem/pos-onaylari`, `/sistem/abonelikler`, `/sistem/kvkk`, `/sistem/ayarlar`, `/sistem/yoneticiler`, `/sistem/destek` | 403 | **Tam** | 403 | 403 | 403 | 403 | 403 | 403 | 403 | 403 | 403 | 403 | 403 | 403 | 403 |
| `/sistem/organizasyonlar`, `/:orgId/sms-kontor` | 403 | **Tam** | **Kendi (SO/atama)** | 403 | 403 | 403 | 403 | 403 | 403 | 403 | 403 | 403 | 403 | 403 | 403 |

*(Not: Dışarıdan atanan ve yapı rolü bulunmayan `vekil` için portal hesabı v1.1+ kapsamındadır; v1.0'da oturum açan yapı rolsüz vekil korumalı rotalarda `/hata/403` görür.)*
