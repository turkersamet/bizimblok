-- =============================================================================
-- Bizim Blok — Migration 0086: İşletme Projesi Kaydetme & Kesinleştirme Senkronu
-- 1) `app_isletme_projesi_kaydet`: Taslak proje kaydedildiğinde `yapilar` üzerindeki
--    `aktif_proje_bitis_tarihi` ve `aktif_proje_gecici_mi = TRUE` alanlarını günceller.
-- 2) `app_isletme_projesi_kesinlestir`: Taslak projeyi kesinleştirir
--    (`kesinlesti_mi = TRUE`, `gecici_mi = FALSE`, `aktif_mi = TRUE`) ve
--    `yapilar.aktif_proje_gecici_mi = FALSE` yapar.
-- =============================================================================

CREATE OR REPLACE FUNCTION app_isletme_projesi_kaydet(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_donem_baslangici DATE,
  p_donem_bitisi DATE,
  p_faiz_orani DOUBLE PRECISION DEFAULT 5.0,
  p_aidat_gunu INT DEFAULT 1,
  p_son_odeme_musadesi INT DEFAULT 5,
  p_detaylar TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_yapi RECORD;
  v_id TEXT := 'prj_' || gen_random_uuid()::TEXT;
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM yapi_yetkileri y
    WHERE y.auth_uid = p_actor_uid AND y.yapi_id = p_yapi_id AND y.yonetici_aktif_mi = TRUE
  ) THEN
    RAISE EXCEPTION 'YETKI_YOK: işletme projesi oluşturma yetkiniz yok';
  END IF;

  IF p_donem_baslangici IS NULL OR p_donem_bitisi IS NULL OR p_donem_bitisi < p_donem_baslangici THEN
    RAISE EXCEPTION 'DOSYA_GECERSIZ: geçerli dönem başlangıç ve bitiş tarihi giriniz';
  END IF;

  SELECT * INTO v_yapi FROM yapilar WHERE id = p_yapi_id;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'KAYIT_BULUNAMADI: yapı bulunamadı';
  END IF;

  INSERT INTO isletme_projeleri (
    id, yapi_id, yapi_adi, yonetici_id, donem_baslangici, donem_bitisi,
    aidat_gunu, son_odeme_musadesi, faiz_orani, detaylar,
    kesinlesti_mi, gecici_mi, aktif_mi
  ) VALUES (
    v_id, p_yapi_id, v_yapi.ad, p_actor_uid, p_donem_baslangici, p_donem_bitisi,
    GREATEST(1, LEAST(31, COALESCE(p_aidat_gunu, 1))),
    GREATEST(0, COALESCE(p_son_odeme_musadesi, 5)),
    GREATEST(0, LEAST(20, COALESCE(p_faiz_orani, 5.0))),
    p_detaylar, FALSE, TRUE, TRUE
  );

  UPDATE yapilar
    SET aktif_proje_bitis_tarihi = p_donem_bitisi,
        aktif_proje_gecici_mi = TRUE
  WHERE id = p_yapi_id;

  INSERT INTO denetim_kayitlari (
    id, yapi_id, koleksiyon, dokuman_id, islem_tipi, yapan_kullanici_id, yeni_ozet, kaynak_olusturulma_tarihi
  ) VALUES (
    'den_' || gen_random_uuid()::TEXT, p_yapi_id, 'isletme_projeleri', v_id,
    'create', p_actor_uid,
    mask_sensitive_fields(jsonb_build_object(
      'id', v_id, 'yapiId', p_yapi_id,
      'donemBaslangici', p_donem_baslangici, 'donemBitisi', p_donem_bitisi,
      'kesinlestiMi', FALSE, 'geciciMi', TRUE
    )),
    NOW()
  );

  RETURN jsonb_build_object('ok', TRUE, 'projeId', v_id, 'kesinlestiMi', FALSE, 'geciciMi', TRUE);
END;
$$;

CREATE OR REPLACE FUNCTION app_isletme_projesi_kesinlestir(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_proje_id TEXT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_proje RECORD;
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM yapi_yetkileri y
    WHERE y.auth_uid = p_actor_uid AND y.yapi_id = p_yapi_id AND y.yonetici_aktif_mi = TRUE
  ) THEN
    RAISE EXCEPTION 'YETKI_YOK: işletme projesi kesinleştirme yetkiniz yok';
  END IF;

  SELECT * INTO v_proje
  FROM isletme_projeleri
  WHERE id = p_proje_id AND yapi_id = p_yapi_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'KAYIT_BULUNAMADI: işletme projesi bulunamadı';
  END IF;

  UPDATE isletme_projeleri
    SET aktif_mi = FALSE
  WHERE yapi_id = p_yapi_id AND id <> p_proje_id AND aktif_mi = TRUE;

  UPDATE isletme_projeleri
    SET kesinlesti_mi = TRUE,
        gecici_mi = FALSE,
        aktif_mi = TRUE
  WHERE id = p_proje_id;

  UPDATE yapilar
    SET aktif_proje_bitis_tarihi = v_proje.donem_bitisi,
        aktif_proje_gecici_mi = FALSE
  WHERE id = p_yapi_id;

  INSERT INTO denetim_kayitlari (
    id, yapi_id, koleksiyon, dokuman_id, islem_tipi, yapan_kullanici_id, yeni_ozet, kaynak_olusturulma_tarihi
  ) VALUES (
    'den_' || gen_random_uuid()::TEXT, p_yapi_id, 'isletme_projeleri', p_proje_id,
    'update', p_actor_uid,
    mask_sensitive_fields(jsonb_build_object(
      'id', p_proje_id, 'yapiId', p_yapi_id,
      'donemBitisi', v_proje.donem_bitisi,
      'kesinlestiMi', TRUE, 'geciciMi', FALSE
    )),
    NOW()
  );

  RETURN jsonb_build_object(
    'ok', TRUE,
    'projeId', p_proje_id,
    'kesinlestiMi', TRUE,
    'donemBitisi', v_proje.donem_bitisi
  );
END;
$$;

REVOKE ALL ON FUNCTION app_isletme_projesi_kaydet(TEXT, TEXT, DATE, DATE, DOUBLE PRECISION, INT, INT, TEXT) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION app_isletme_projesi_kesinlestir(TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_isletme_projesi_kaydet(TEXT, TEXT, DATE, DATE, DOUBLE PRECISION, INT, INT, TEXT) TO service_role;
GRANT EXECUTE ON FUNCTION app_isletme_projesi_kesinlestir(TEXT, TEXT, TEXT) TO service_role;
