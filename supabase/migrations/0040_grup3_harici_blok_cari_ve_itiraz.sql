-- =============================================================================
-- Bizim Blok — Grup 3: Harici Yönetilen Blok Cari, İtiraz/Şerh & Siteye Talep İletme
-- Kaynak: docs/09-use-cases.md §3
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 1. Harici Blok Üst Site Ortak Gider Carisi (`hariciBlokCariOzet`)
--    Yalnızca bloğun kendi aktif yöneticisi erişebilir; üst sitenin diğer
--    bloklarının iç verilerini asla açmaz.
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION app_harici_blok_cari_ozet(
  p_actor_uid TEXT,
  p_blok_id TEXT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_blok RECORD;
  v_ust_ad TEXT;
  v_toplam_acik BIGINT := 0;
  v_items JSONB := '[]'::JSONB;
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM yapi_yetkileri y
    WHERE y.auth_uid = p_actor_uid AND y.yapi_id = p_blok_id AND y.yonetici_aktif_mi = TRUE
  ) THEN
    RAISE EXCEPTION 'YETKI_YOK: bu bloğun cari özetini görüntüleme yetkiniz yok';
  END IF;

  SELECT * INTO v_blok FROM yapilar WHERE id = p_blok_id;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'KAYIT_BULUNAMADI: blok bulunamadı';
  END IF;

  IF v_blok.ust_yapi_id IS NOT NULL THEN
    SELECT ad INTO v_ust_ad FROM yapilar WHERE id = v_blok.ust_yapi_id;
  END IF;

  SELECT COALESCE(SUM(CASE WHEN t.durum = 'acik' OR t.aktif_mi = TRUE THEN t.tutar_kurus ELSE 0 END), 0),
         COALESCE(jsonb_agg(
           jsonb_build_object(
             'id', t.id,
             'aciklama', t.aciklama,
             'kategori', t.kategori,
             'tutarKurus', t.tutar_kurus,
             'sonOdeme', t.son_odeme,
             'aktifMi', t.aktif_mi,
             'kaynakAdi', t.kaynak_adi,
             'hedefAdi', t.hedef_adi
           )
           ORDER BY t.olusturulma_tarihi DESC
         ), '[]'::JSONB)
    INTO v_toplam_acik, v_items
  FROM tahakkuklar t
  WHERE (t.karsi_yapi_id = p_blok_id OR t.hedef_id = p_blok_id)
    AND t.yapi_id = COALESCE(v_blok.ust_yapi_id, p_blok_id);

  RETURN jsonb_build_object(
    'ok', TRUE,
    'blokId', p_blok_id,
    'ustYapiId', v_blok.ust_yapi_id,
    'ustYapiAdi', v_ust_ad,
    'toplamAcikKurus', v_toplam_acik,
    'items', v_items
  );
END;
$$;

-- -----------------------------------------------------------------------------
-- 2. Harici Blok Ortak Gider / Faiz İtiraz & Şerh (`hariciBlokItirazEt`)
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION app_harici_blok_itiraz_et(
  p_actor_uid TEXT,
  p_blok_id TEXT,
  p_tahakkuk_id TEXT,
  p_gerekce TEXT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_blok RECORD;
  v_gerekce TEXT := btrim(COALESCE(p_gerekce, ''));
  v_log_id TEXT := 'dnt_' || gen_random_uuid()::TEXT;
BEGIN
  IF char_length(v_gerekce) < 5 THEN
    RAISE EXCEPTION 'DOSYA_GECERSIZ: itiraz/şerh gerekçesi en az 5 karakter olmalıdır';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM yapi_yetkileri y
    WHERE y.auth_uid = p_actor_uid AND y.yapi_id = p_blok_id AND y.yonetici_aktif_mi = TRUE
  ) THEN
    RAISE EXCEPTION 'YETKI_YOK: itiraz yetkiniz yok';
  END IF;

  SELECT * INTO v_blok FROM yapilar WHERE id = p_blok_id;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'KAYIT_BULUNAMADI: blok bulunamadı';
  END IF;

  INSERT INTO denetim_kayitlari (
    id, yapi_id, koleksiyon, dokuman_id, islem_tipi,
    yapan_kullanici_id, yeni_ozet
  ) VALUES (
    v_log_id,
    COALESCE(v_blok.ust_yapi_id, p_blok_id),
    'tahakkuklar',
    p_tahakkuk_id,
    'update',
    p_actor_uid,
    jsonb_build_object(
      'tip', 'hariciBlokItiraz',
      'blokId', p_blok_id,
      'gerekce', v_gerekce
    )
  );

  RETURN jsonb_build_object(
    'ok', TRUE,
    'kayitId', v_log_id,
    'durum', 'itirazKaydedildi'
  );
END;
$$;

-- -----------------------------------------------------------------------------
-- 3. Ortak Altyapı Arızasını Üst Site Yönetimine İlet (`hariciBlokSiteyeTalepIlet`)
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION app_harici_blok_siteye_talep_ilet(
  p_actor_uid TEXT,
  p_blok_id TEXT,
  p_baslik TEXT,
  p_aciklama TEXT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_blok RECORD;
  v_kisi_id TEXT;
  v_talep_id TEXT := 'tlp_' || gen_random_uuid()::TEXT;
  v_baslik TEXT := btrim(COALESCE(p_baslik, ''));
  v_aciklama TEXT := btrim(COALESCE(p_aciklama, ''));
BEGIN
  IF char_length(v_baslik) < 3 OR char_length(v_baslik) > 120 THEN
    RAISE EXCEPTION 'DOSYA_GECERSIZ: başlık 3-120 karakter olmalıdır';
  END IF;
  IF char_length(v_aciklama) < 5 OR char_length(v_aciklama) > 1000 THEN
    RAISE EXCEPTION 'DOSYA_GECERSIZ: açıklama 5-1000 karakter olmalıdır';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM yapi_yetkileri y
    WHERE y.auth_uid = p_actor_uid AND y.yapi_id = p_blok_id AND y.yonetici_aktif_mi = TRUE
  ) THEN
    RAISE EXCEPTION 'YETKI_YOK: site yönetimine talep iletme yetkiniz yok';
  END IF;

  SELECT * INTO v_blok FROM yapilar WHERE id = p_blok_id;
  IF NOT FOUND OR v_blok.ust_yapi_id IS NULL THEN
    RAISE EXCEPTION 'GECERSIZ_DURUM_GECISI: bu yapının bağlı olduğu bir üst site yok';
  END IF;

  SELECT kisi_id INTO v_kisi_id FROM kullanicilar WHERE id = p_actor_uid;
  IF v_kisi_id IS NULL THEN
    RAISE EXCEPTION 'KAYIT_BULUNAMADI: kullanıcı kişi profili bulunamadı';
  END IF;

  INSERT INTO talepler (
    id, yapi_id, olusturan_kisi_id, baslik, aciklama, kategori, oncelik, durum
  ) VALUES (
    v_talep_id,
    v_blok.ust_yapi_id,
    v_kisi_id,
    left('[' || v_blok.ad || '] ' || v_baslik, 120),
    v_aciklama,
    'ariza',
    'yuksek',
    'acik'
  );

  RETURN jsonb_build_object(
    'ok', TRUE,
    'talepId', v_talep_id,
    'ustYapiId', v_blok.ust_yapi_id
  );
END;
$$;

REVOKE ALL ON FUNCTION app_harici_blok_cari_ozet(TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_harici_blok_cari_ozet(TEXT, TEXT) TO service_role;

REVOKE ALL ON FUNCTION app_harici_blok_itiraz_et(TEXT, TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_harici_blok_itiraz_et(TEXT, TEXT, TEXT, TEXT) TO service_role;

REVOKE ALL ON FUNCTION app_harici_blok_siteye_talep_ilet(TEXT, TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_harici_blok_siteye_talep_ilet(TEXT, TEXT, TEXT, TEXT) TO service_role;
