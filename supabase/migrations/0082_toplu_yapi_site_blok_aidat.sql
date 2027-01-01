-- =============================================================================
-- Bizim Blok — Migration 0082: Toplu Yapı (Site -> Blok) Aidat & Harici Blok Özeti
-- 1) `app_periyodik_ek_uret`: Site (`tip = 'toplu'`) ise tutarı yönetilen + harici
--    tüm aktif alt bloklara (`ust_yapi_id = p_yapi_id`) Largest Remainder ile dağıtır.
-- 2) `app_toplu_borclandirma_olustur`: Site ise tüm aktif alt bloklara (harici dahil)
--    site payı tahakkuku (`hedef_turu = 'blok'`, `karsi_yapi_id = blok.id`) yazar.
-- 3) `app_harici_blok_site_ozeti`: Harici bloğun iç bölümlerini/sakinlerini/defterini
--    kesinlikle açmadan yalnızca Site <-> Blok aidat/tahsilat cari özetini döndürür.
-- 4) `app_site_blok_gecikmis_alacak_hesapla`: Site yöneticisine, her alt bloktan
--    (harici dahil) olan gecikmiş SİTE AİDATI alacağını (blok içi borç hariç) döndürür.
-- =============================================================================

-- 1) Periyodik Ek Üret (Site -> Blok + Apartman/Blok -> Bölüm)
CREATE OR REPLACE FUNCTION app_periyodik_ek_uret(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_sablon_id TEXT,
  p_donem_anahtari TEXT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_s RECORD;
  v_yapi RECORD;
  v_bolum RECORD;
  v_blok RECORD;
  v_blok_sayisi INT := 0;
  v_bolum_sayisi INT := 0;
  v_pay BIGINT := 0;
  v_kalan BIGINT := 0;
  v_idx INT := 0;
  v_tutar BIGINT;
  v_son_odeme DATE;
  v_uretilen INT := 0;
  v_tahakkuk_id TEXT;
BEGIN
  IF p_donem_anahtari !~ '^\d{4}-(0[1-9]|1[0-2])$' THEN
    RAISE EXCEPTION 'DOSYA_GECERSIZ: dönem YYYY-AA biçiminde olmalıdır';
  END IF;

  IF p_actor_uid <> 'SYSTEM_CRON' AND NOT EXISTS (
    SELECT 1 FROM yapi_yetkileri y
    WHERE y.auth_uid = p_actor_uid AND y.yapi_id = p_yapi_id AND y.yonetici_aktif_mi = TRUE
  ) THEN
    RAISE EXCEPTION 'YETKI_YOK: periyodik tahakkuk üretme yetkiniz yok';
  END IF;

  SELECT * INTO v_s
  FROM periyodik_tahakkuk_sablonlari
  WHERE id = p_sablon_id AND yapi_id = p_yapi_id AND aktif_mi = TRUE
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'KAYIT_BULUNAMADI: aktif şablon bulunamadı';
  END IF;

  IF EXISTS (
    SELECT 1 FROM periyodik_uretim_log
    WHERE sablon_id = v_s.id AND donem_anahtari = p_donem_anahtari
  ) THEN
    RETURN jsonb_build_object(
      'ok', TRUE,
      'zatenUretildi', TRUE,
      'sablonId', v_s.id,
      'donemAnahtari', p_donem_anahtari,
      'uretilenAdet', 0
    );
  END IF;

  SELECT id, ad, tip INTO v_yapi FROM yapilar WHERE id = p_yapi_id;
  v_son_odeme := (to_date(p_donem_anahtari || '-01', 'YYYY-MM-DD')
    + (LEAST(v_s.tetikleme_gunu, 28) - 1)
    + v_s.son_odeme_musadesi)::DATE;

  IF v_s.tip = 'gelir' AND v_s.sabit_toplam_tutar_kurus IS NOT NULL THEN
    -- Alt blok sayısı (toplu yapıda harici dahil tüm bloklar site aidatı öder)
    SELECT COUNT(*)::INT INTO v_blok_sayisi
    FROM yapilar
    WHERE ust_yapi_id = p_yapi_id AND silinme_tarihi IS NULL;

    IF v_yapi.tip = 'toplu' AND v_blok_sayisi > 0 THEN
      v_pay := v_s.sabit_toplam_tutar_kurus / v_blok_sayisi;
      v_kalan := v_s.sabit_toplam_tutar_kurus % v_blok_sayisi;

      FOR v_blok IN
        SELECT id, ad, iletisim_kisisi_id
        FROM yapilar
        WHERE ust_yapi_id = p_yapi_id AND silinme_tarihi IS NULL
        ORDER BY ad ASC
      LOOP
        v_idx := v_idx + 1;
        v_tutar := v_pay + CASE WHEN v_idx <= v_kalan THEN 1 ELSE 0 END;
        v_tahakkuk_id := 'tah_' || gen_random_uuid()::TEXT;

        INSERT INTO tahakkuklar (
          id, yapi_id, karsi_yapi_id, bolum_id,
          kaynak_id, kaynak_turu, kaynak_adi,
          hedef_id, hedef_turu, hedef_adi,
          tutar_kurus, guncel_anapara_kurus, guncel_bakiye_kurus,
          kategori, kategori_kodu, aciklama, fon_turu,
          zamani, son_odeme, aktif_mi,
          sorumlu_kisi_id, sorumluluk_tipi, arama_anahtarlari
        ) VALUES (
          v_tahakkuk_id, p_yapi_id, v_blok.id, NULL,
          p_yapi_id, 'topluYapi', COALESCE(v_yapi.ad, 'Site'),
          v_blok.id, 'blok', v_blok.ad,
          v_tutar, v_tutar, v_tutar,
          v_s.kategori, v_s.kategori_kodu,
          v_s.aciklama_sablonu || ' (' || p_donem_anahtari || ')',
          v_s.fon_turu,
          to_date(p_donem_anahtari || '-01', 'YYYY-MM-DD')::TIMESTAMPTZ,
          v_son_odeme, TRUE,
          v_blok.iletisim_kisisi_id, 'yapi',
          ARRAY[app_turkce_ara_normalize(v_s.aciklama_sablonu || ' ' || v_blok.ad || ' ' || p_donem_anahtari)]
        );
        v_uretilen := v_uretilen + 1;
      END LOOP;
    ELSE
      SELECT COUNT(*)::INT INTO v_bolum_sayisi
      FROM bolumler
      WHERE yapi_id = p_yapi_id
        AND silinme_tarihi IS NULL
        AND NOT (id = ANY(COALESCE(v_s.haric_bolum_idleri, '{}'::TEXT[])));

      IF v_bolum_sayisi > 0 THEN
        v_pay := v_s.sabit_toplam_tutar_kurus / v_bolum_sayisi;
        v_kalan := v_s.sabit_toplam_tutar_kurus % v_bolum_sayisi;

        FOR v_bolum IN
          SELECT id, bolum_numarasi, kapi_numarasi, iletisim_kisisi_id
          FROM bolumler
          WHERE yapi_id = p_yapi_id
            AND silinme_tarihi IS NULL
            AND NOT (id = ANY(COALESCE(v_s.haric_bolum_idleri, '{}'::TEXT[])))
          ORDER BY bolum_numarasi ASC
        LOOP
          v_idx := v_idx + 1;
          v_tutar := v_pay + CASE WHEN v_idx <= v_kalan THEN 1 ELSE 0 END;
          v_tahakkuk_id := 'tah_' || gen_random_uuid()::TEXT;

          INSERT INTO tahakkuklar (
            id, yapi_id, bolum_id, kaynak_id, kaynak_turu, kaynak_adi,
            hedef_id, hedef_turu, hedef_adi, tutar_kurus,
            guncel_anapara_kurus, guncel_bakiye_kurus,
            kategori, kategori_kodu, aciklama, fon_turu,
            zamani, son_odeme, aktif_mi,
            sorumlu_kisi_id, sorumluluk_tipi, arama_anahtarlari
          ) VALUES (
            v_tahakkuk_id, p_yapi_id, v_bolum.id,
            p_yapi_id, 'anaYapi', COALESCE(v_yapi.ad, 'Yapı'),
            v_bolum.id, 'bolum', 'Daire ' || COALESCE(NULLIF(v_bolum.kapi_numarasi, ''), v_bolum.bolum_numarasi::TEXT),
            v_tutar, v_tutar, v_tutar,
            v_s.kategori, v_s.kategori_kodu,
            v_s.aciklama_sablonu || ' (' || p_donem_anahtari || ')',
            v_s.fon_turu,
            to_date(p_donem_anahtari || '-01', 'YYYY-MM-DD')::TIMESTAMPTZ,
            v_son_odeme, TRUE,
            v_bolum.iletisim_kisisi_id,
            COALESCE(v_s.varsayilan_sorumluluk_tipi, 'malik'),
            ARRAY[app_turkce_ara_normalize(v_s.aciklama_sablonu || ' ' || p_donem_anahtari)]
          );
          v_uretilen := v_uretilen + 1;
        END LOOP;
      END IF;
    END IF;
  END IF;

  INSERT INTO periyodik_uretim_log (id, sablon_id, yapi_id, donem_anahtari, uretilen_adet)
  VALUES ('pul_' || gen_random_uuid()::TEXT, v_s.id, p_yapi_id, p_donem_anahtari, v_uretilen);

  UPDATE periyodik_tahakkuk_sablonlari
    SET son_uretilen_donem = p_donem_anahtari,
        guncellenme_tarihi = NOW()
  WHERE id = v_s.id;

  RETURN jsonb_build_object(
    'ok', TRUE,
    'zatenUretildi', FALSE,
    'sablonId', v_s.id,
    'donemAnahtari', p_donem_anahtari,
    'uretilenAdet', v_uretilen
  );
END;
$$;

-- 2) Toplu Borçlandırma (Site -> Bloklar + Apartman/Blok -> Bölümler)
CREATE OR REPLACE FUNCTION app_toplu_borclandirma_olustur(
  p_idempotency_key TEXT,
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_toplam_tutar_kurus BIGINT,
  p_kategori_kodu TEXT DEFAULT 'aidat',
  p_aciklama TEXT DEFAULT 'Toplu Borçlandırma',
  p_son_odeme DATE DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_yapi RECORD;
  v_count INT;
  v_blok_sayisi INT := 0;
  v_base BIGINT;
  v_rem BIGINT;
  v_idx INT := 0;
  v_b RECORD;
  v_blok RECORD;
  v_tutar BIGINT;
  v_toplu_id TEXT := 'tpl_' || gen_random_uuid()::TEXT;
  v_request_hash TEXT;
  v_existing RECORD;
  v_sonuc JSONB;
  v_aciklama TEXT := COALESCE(NULLIF(btrim(COALESCE(p_aciklama, '')), ''), 'Toplu Borçlandırma');
  v_kategori TEXT := COALESCE(NULLIF(btrim(COALESCE(p_kategori_kodu, '')), ''), 'aidat');
  v_son_odeme DATE := COALESCE(p_son_odeme, (NOW() AT TIME ZONE 'Europe/Istanbul')::DATE + 15);
  v_uretilen INT := 0;
  v_hedef_tip TEXT := 'bolum';
BEGIN
  IF p_toplam_tutar_kurus IS NULL OR p_toplam_tutar_kurus <= 0 THEN
    RAISE EXCEPTION 'DOSYA_GECERSIZ: toplam tutar pozitif olmalıdır';
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM yapi_yetkileri y
    WHERE y.auth_uid = p_actor_uid AND y.yapi_id = p_yapi_id AND y.yonetici_aktif_mi = TRUE
  ) THEN
    RAISE EXCEPTION 'YETKI_YOK: toplu borçlandırma yetkiniz yok';
  END IF;

  v_request_hash := encode(
    sha256(convert_to(
      jsonb_build_object(
        'yapiId', p_yapi_id,
        'toplamTutarKurus', p_toplam_tutar_kurus,
        'kategoriKodu', v_kategori,
        'aciklama', v_aciklama,
        'sonOdeme', v_son_odeme
      )::TEXT,
      'UTF8'
    )),
    'hex'
  );

  INSERT INTO idempotency_keys (idempotency_key, actor_uid, yapi_id, rpc_adi, request_hash, expires_at)
  VALUES (p_idempotency_key, p_actor_uid, p_yapi_id, 'topluBorclandirmaOlustur', v_request_hash, NOW() + INTERVAL '90 days')
  ON CONFLICT (idempotency_key) DO NOTHING;

  IF NOT FOUND THEN
    SELECT actor_uid, rpc_adi, request_hash, sonuc INTO v_existing
    FROM idempotency_keys WHERE idempotency_key = p_idempotency_key;
    IF v_existing.actor_uid <> p_actor_uid OR v_existing.rpc_adi <> 'topluBorclandirmaOlustur' OR v_existing.request_hash <> v_request_hash THEN
      RAISE EXCEPTION 'IDEMPOTENCY_CAKISMA: idempotencyKey farklı istekle kullanılmış';
    END IF;
    IF v_existing.sonuc IS NOT NULL THEN RETURN v_existing.sonuc; END IF;
    RAISE EXCEPTION 'IDEMPOTENCY_CAKISMA: istek halen işleniyor';
  END IF;

  SELECT * INTO v_yapi FROM yapilar WHERE id = p_yapi_id;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'KAYIT_BULUNAMADI: yapı bulunamadı';
  END IF;

  SELECT COUNT(*)::INT INTO v_blok_sayisi
  FROM yapilar
  WHERE ust_yapi_id = p_yapi_id AND silinme_tarihi IS NULL;

  IF v_yapi.tip = 'toplu' AND v_blok_sayisi > 0 THEN
    v_hedef_tip := 'blok';
    v_base := p_toplam_tutar_kurus / v_blok_sayisi;
    v_rem := p_toplam_tutar_kurus % v_blok_sayisi;

    FOR v_blok IN
      SELECT id, ad, iletisim_kisisi_id
      FROM yapilar
      WHERE ust_yapi_id = p_yapi_id AND silinme_tarihi IS NULL
      ORDER BY ad ASC
    LOOP
      v_idx := v_idx + 1;
      v_tutar := v_base + CASE WHEN v_idx <= v_rem THEN 1 ELSE 0 END;
      IF v_tutar > 0 THEN
        INSERT INTO tahakkuklar (
          id, yapi_id, karsi_yapi_id, bolum_id,
          kaynak_id, kaynak_turu, kaynak_adi,
          hedef_id, hedef_turu, hedef_adi,
          sorumlu_kisi_id, sorumluluk_tipi,
          tutar_kurus, fon_turu, kategori, kategori_kodu, dagitim_modeli,
          aciklama, zamani, son_odeme, toplu_islem_id, yonetici_id,
          guncel_anapara_kurus, guncel_bakiye_kurus, aktif_mi, arama_anahtarlari
        ) VALUES (
          'thk_' || gen_random_uuid()::TEXT, p_yapi_id, v_blok.id, NULL,
          p_yapi_id, 'topluYapi', v_yapi.ad,
          v_blok.id, 'blok', v_blok.ad,
          v_blok.iletisim_kisisi_id, 'yapi',
          v_tutar, 'isletme', v_kategori, v_kategori, 'esit',
          v_aciklama, NOW(), v_son_odeme, v_toplu_id, p_actor_uid,
          v_tutar, v_tutar, TRUE,
          ARRAY[app_turkce_ara_normalize(v_aciklama || ' ' || v_blok.ad || ' ' || v_kategori)]
        );
        v_uretilen := v_uretilen + 1;
      END IF;
    END LOOP;
  ELSE
    SELECT COUNT(*)::INT INTO v_count
    FROM bolumler
    WHERE yapi_id = p_yapi_id AND silinme_tarihi IS NULL;

    IF v_count = 0 THEN
      RAISE EXCEPTION 'KAYIT_BULUNAMADI: yapıda borçlandırılacak bölüm veya blok yok';
    END IF;

    v_base := p_toplam_tutar_kurus / v_count;
    v_rem := p_toplam_tutar_kurus % v_count;

    FOR v_b IN
      SELECT id, bolum_numarasi, kapi_numarasi, iletisim_kisisi_id
      FROM bolumler
      WHERE yapi_id = p_yapi_id AND silinme_tarihi IS NULL
      ORDER BY bolum_numarasi ASC
    LOOP
      v_idx := v_idx + 1;
      v_tutar := v_base + CASE WHEN v_idx <= v_rem THEN 1 ELSE 0 END;
      IF v_tutar > 0 THEN
        INSERT INTO tahakkuklar (
          id, yapi_id, bolum_id,
          kaynak_id, kaynak_turu, kaynak_adi,
          hedef_id, hedef_turu, hedef_adi,
          sorumlu_kisi_id, sorumluluk_tipi,
          tutar_kurus, fon_turu, kategori, kategori_kodu, dagitim_modeli,
          aciklama, zamani, son_odeme, toplu_islem_id, yonetici_id,
          guncel_anapara_kurus, guncel_bakiye_kurus, aktif_mi, arama_anahtarlari
        ) VALUES (
          'thk_' || gen_random_uuid()::TEXT, p_yapi_id, v_b.id,
          p_yapi_id,
          CASE WHEN v_yapi.tip = 'toplu' THEN 'topluYapi' ELSE 'anaYapi' END,
          v_yapi.ad,
          v_b.id,
          'bolum',
          'Daire ' || COALESCE(NULLIF(v_b.kapi_numarasi, ''), v_b.bolum_numarasi::TEXT),
          v_b.iletisim_kisisi_id,
          'malik',
          v_tutar, 'isletme', v_kategori, v_kategori, 'esit',
          v_aciklama, NOW(), v_son_odeme, v_toplu_id, p_actor_uid,
          v_tutar, v_tutar, TRUE,
          ARRAY[app_turkce_ara_normalize(v_aciklama || ' ' || v_kategori)]
        );
        v_uretilen := v_uretilen + 1;
      END IF;
    END LOOP;
  END IF;

  INSERT INTO denetim_kayitlari (
    id, yapi_id, koleksiyon, dokuman_id, islem_tipi, yapan_kullanici_id, yeni_ozet, kaynak_olusturulma_tarihi
  ) VALUES (
    'den_' || gen_random_uuid()::TEXT, p_yapi_id, 'tahakkuklar', v_toplu_id,
    'create', p_actor_uid,
    mask_sensitive_fields(jsonb_build_object(
      'topluIslemId', v_toplu_id, 'yapiId', p_yapi_id,
      'toplamTutarKurus', p_toplam_tutar_kurus, 'uretilenAdet', v_uretilen,
      'hedefTip', v_hedef_tip, 'kategoriKodu', v_kategori
    )),
    NOW()
  );

  v_sonuc := jsonb_build_object(
    'ok', TRUE,
    'topluIslemId', v_toplu_id,
    'uretilenAdet', v_uretilen,
    'hedefTip', v_hedef_tip
  );
  UPDATE idempotency_keys SET sonuc = v_sonuc WHERE idempotency_key = p_idempotency_key;
  RETURN v_sonuc;
END;
$$;

-- 3) Site -> Alt Bloklar (harici dahil) SADECE SİTE AİDATI gecikmiş alacak hesabı
--    Harici bloğun iç sakin borçlarını kesinlikle sızdırmaz.
CREATE OR REPLACE FUNCTION app_site_blok_gecikmis_alacak_hesapla(
  p_actor_uid TEXT,
  p_site_id TEXT,
  p_blok_idleri TEXT[]
)
RETURNS TABLE (
  blok_id TEXT,
  gecikmis_alacak_kurus BIGINT
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_today DATE := (NOW() AT TIME ZONE 'Europe/Istanbul')::DATE;
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM yapi_yetkileri y
    WHERE y.auth_uid = p_actor_uid
      AND y.yapi_id = p_site_id
      AND y.yonetici_aktif_mi = TRUE
  ) THEN
    RETURN;
  END IF;

  RETURN QUERY
  SELECT
    b.id AS blok_id,
    COALESCE(SUM(t.guncel_bakiye_kurus), 0)::BIGINT AS gecikmis_alacak_kurus
  FROM unnest(COALESCE(p_blok_idleri, '{}'::TEXT[])) AS req(id)
  JOIN yapilar b
    ON b.id = req.id
   AND b.ust_yapi_id = p_site_id
   AND b.silinme_tarihi IS NULL
  LEFT JOIN tahakkuklar t
    ON t.yapi_id = p_site_id
   AND t.kaynak_id = p_site_id
   AND (t.hedef_id = b.id OR t.karsi_yapi_id = b.id)
   AND t.aktif_mi = TRUE
   AND t.ters_kayit_mi = FALSE
   AND t.ters_kayitla_kapatildi_mi = FALSE
   AND t.guncel_bakiye_kurus > 0
   AND t.son_odeme IS NOT NULL
   AND t.son_odeme < v_today
  GROUP BY b.id;
END;
$$;

-- 4) Harici Blok Site <-> Blok Cari Özeti (KVKK izole — iç bölüm/sakin/defter YOK)
CREATE OR REPLACE FUNCTION app_harici_blok_site_ozeti(
  p_actor_uid TEXT,
  p_site_id TEXT,
  p_blok_id TEXT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_today DATE := (NOW() AT TIME ZONE 'Europe/Istanbul')::DATE;
  v_site RECORD;
  v_blok RECORD;
  v_acik BIGINT := 0;
  v_gecikmis BIGINT := 0;
  v_tahsil_edilen BIGINT := 0;
  v_tahakkuklar JSONB := '[]'::JSONB;
  v_cuzdanlar JSONB := '[]'::JSONB;
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM yapi_yetkileri y
    WHERE y.auth_uid = p_actor_uid
      AND y.yapi_id = p_site_id
      AND y.yonetici_aktif_mi = TRUE
  ) THEN
    RAISE EXCEPTION 'YETKI_YOK: site yöneticisi yetkiniz yok';
  END IF;

  SELECT id, ad INTO v_site FROM yapilar WHERE id = p_site_id AND silinme_tarihi IS NULL;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'KAYIT_BULUNAMADI: site bulunamadı';
  END IF;

  SELECT id, ad, toplam_bolum_sayisi, iletisim_kisi_adi
    INTO v_blok
  FROM yapilar
  WHERE id = p_blok_id AND ust_yapi_id = p_site_id AND silinme_tarihi IS NULL;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'KAYIT_BULUNAMADI: bu siteye bağlı blok bulunamadı';
  END IF;

  SELECT
    COALESCE(SUM(t.guncel_bakiye_kurus) FILTER (WHERE t.aktif_mi = TRUE AND t.ters_kayit_mi = FALSE AND t.ters_kayitla_kapatildi_mi = FALSE), 0)::BIGINT,
    COALESCE(SUM(t.guncel_bakiye_kurus) FILTER (WHERE t.aktif_mi = TRUE AND t.ters_kayit_mi = FALSE AND t.ters_kayitla_kapatildi_mi = FALSE AND t.son_odeme IS NOT NULL AND t.son_odeme < v_today), 0)::BIGINT,
    COALESCE(SUM(GREATEST(0, t.tutar_kurus - t.guncel_anapara_kurus)) FILTER (WHERE t.ters_kayit_mi = FALSE AND t.ters_kayitla_kapatildi_mi = FALSE), 0)::BIGINT
  INTO v_acik, v_gecikmis, v_tahsil_edilen
  FROM tahakkuklar t
  WHERE t.yapi_id = p_site_id
    AND t.kaynak_id = p_site_id
    AND (t.hedef_id = p_blok_id OR t.karsi_yapi_id = p_blok_id);

  SELECT COALESCE(jsonb_agg(
    jsonb_build_object(
      'id', t.id,
      'aciklama', t.aciklama,
      'kategori', t.kategori,
      'tutarKurus', t.tutar_kurus,
      'guncelBakiyeKurus', t.guncel_bakiye_kurus,
      'faizGuncelBakiyeKurus', COALESCE(t.faiz_guncel_bakiye_kurus, 0),
      'sonOdeme', t.son_odeme,
      'aktifMi', t.aktif_mi,
      'tersKayitMi', t.ters_kayit_mi,
      'geciktiMi', (t.aktif_mi AND t.guncel_bakiye_kurus > 0 AND t.son_odeme IS NOT NULL AND t.son_odeme < v_today)
    ) ORDER BY COALESCE(t.son_odeme, t.zamani::DATE) DESC, t.id DESC
  ), '[]'::JSONB)
  INTO v_tahakkuklar
  FROM (
    SELECT *
    FROM tahakkuklar t
    WHERE t.yapi_id = p_site_id
      AND t.kaynak_id = p_site_id
      AND (t.hedef_id = p_blok_id OR t.karsi_yapi_id = p_blok_id)
      AND t.ters_kayit_mi = FALSE
    ORDER BY t.aktif_mi DESC, COALESCE(t.son_odeme, t.zamani::DATE) DESC
    LIMIT 20
  ) t;

  SELECT COALESCE(jsonb_agg(
    jsonb_build_object(
      'id', c.id,
      'gorunenAd', c.gorunen_ad,
      'tip', c.tip
    ) ORDER BY c.tip ASC, c.gorunen_ad ASC
  ), '[]'::JSONB)
  INTO v_cuzdanlar
  FROM cuzdanlar c
  WHERE c.yapi_id = p_site_id
    AND c.tip IN ('banka', 'nakit')
    AND c.aktif_mi = TRUE;

  RETURN jsonb_build_object(
    'ok', TRUE,
    'siteId', v_site.id,
    'siteAdi', v_site.ad,
    'blokId', v_blok.id,
    'blokAdi', v_blok.ad,
    'iletisimKisiAdi', v_blok.iletisim_kisi_adi,
    'acikAlacakKurus', v_acik,
    'gecikmisAlacakKurus', v_gecikmis,
    'tahsilEdilenKurus', v_tahsil_edilen,
    'tahakkuklar', v_tahakkuklar,
    'cuzdanlar', v_cuzdanlar
  );
END;
$$;

REVOKE ALL ON FUNCTION app_periyodik_ek_uret(TEXT, TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION app_toplu_borclandirma_olustur(TEXT, TEXT, TEXT, BIGINT, TEXT, TEXT, DATE) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION app_site_blok_gecikmis_alacak_hesapla(TEXT, TEXT, TEXT[]) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION app_harici_blok_site_ozeti(TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;

GRANT EXECUTE ON FUNCTION app_periyodik_ek_uret(TEXT, TEXT, TEXT, TEXT) TO service_role;
GRANT EXECUTE ON FUNCTION app_toplu_borclandirma_olustur(TEXT, TEXT, TEXT, BIGINT, TEXT, TEXT, DATE) TO service_role;
GRANT EXECUTE ON FUNCTION app_site_blok_gecikmis_alacak_hesapla(TEXT, TEXT, TEXT[]) TO service_role;
GRANT EXECUTE ON FUNCTION app_harici_blok_site_ozeti(TEXT, TEXT, TEXT) TO service_role;
