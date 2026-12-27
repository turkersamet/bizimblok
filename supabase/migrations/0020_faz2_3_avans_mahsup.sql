-- =============================================================================
-- Bizim Blok — Faz 2.3 Tamamlama: `app_avans_mahsup_uygula`
-- =============================================================================

CREATE OR REPLACE FUNCTION app_avans_mahsup_uygula(
  p_idempotency_key TEXT,
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_avans_bakiye_id TEXT,
  p_tahakkuk_id TEXT,
  p_tutar_kurus BIGINT,
  p_aciklama TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_a RECORD;
  v_t RECORD;
  v_har_id TEXT := 'avh_' || gen_random_uuid()::TEXT;
  v_anapara_dus BIGINT := 0;
  v_faiz_dus BIGINT := 0;
  v_kalan BIGINT := 0;
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM yapi_yetkileri y
    WHERE y.auth_uid = p_actor_uid AND y.yapi_id = p_yapi_id AND y.yonetici_aktif_mi = TRUE
  ) THEN
    RAISE EXCEPTION 'YETKI_YOK: avans mahsup yetkiniz yok';
  END IF;

  SELECT * INTO v_a FROM avans_bakiyeleri
  WHERE id = p_avans_bakiye_id AND yapi_id = p_yapi_id
  FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'KAYIT_BULUNAMADI: avans bakiyesi bulunamadı';
  END IF;

  SELECT * INTO v_t FROM tahakkuklar
  WHERE id = p_tahakkuk_id AND yapi_id = p_yapi_id AND aktif_mi = TRUE AND ters_kayit_mi = FALSE
  FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'KAYIT_BULUNAMADI: aktif tahakkuk bulunamadı';
  END IF;

  IF p_tutar_kurus IS NULL OR p_tutar_kurus <= 0 THEN
    RAISE EXCEPTION 'DOSYA_GECERSIZ: mahsup tutarı pozitif olmalıdır';
  END IF;
  IF v_a.bakiye_kurus < p_tutar_kurus THEN
    RAISE EXCEPTION 'YETERSIZ_BAKIYE: avans bakiyesi yetersiz';
  END IF;
  IF v_t.guncel_bakiye_kurus < p_tutar_kurus THEN
    RAISE EXCEPTION 'DOSYA_GECERSIZ: mahsup tutarı açık borç tutarını aşıyor';
  END IF;

  -- Önce faizden, kalanı anaparadan düşülür
  v_faiz_dus := LEAST(v_t.faiz_guncel_bakiye_kurus, p_tutar_kurus);
  v_kalan := p_tutar_kurus - v_faiz_dus;
  v_anapara_dus := LEAST(v_t.guncel_anapara_kurus, v_kalan);

  UPDATE avans_bakiyeleri
    SET bakiye_kurus = bakiye_kurus - p_tutar_kurus,
        guncellenme_tarihi = NOW()
  WHERE id = v_a.id;

  UPDATE tahakkuklar
    SET faiz_guncel_bakiye_kurus = faiz_guncel_bakiye_kurus - v_faiz_dus,
        guncel_anapara_kurus = guncel_anapara_kurus - v_anapara_dus,
        guncel_bakiye_kurus = guncel_bakiye_kurus - (v_faiz_dus + v_anapara_dus),
        aktif_mi = (guncel_bakiye_kurus - (v_faiz_dus + v_anapara_dus)) > 0
  WHERE id = v_t.id;

  INSERT INTO avans_hareketleri (id, avans_bakiye_id, yapi_id, tip, tutar_kurus, aciklama, olusturan_kullanici_id)
  VALUES (v_har_id, v_a.id, p_yapi_id, 'mahsup', p_tutar_kurus, p_aciklama, p_actor_uid);

  INSERT INTO denetim_kayitlari (
    id, yapi_id, koleksiyon, dokuman_id, islem_tipi, yapan_kullanici_id, yeni_ozet, kaynak_olusturulma_tarihi
  ) VALUES (
    'den_' || gen_random_uuid()::TEXT, p_yapi_id, 'avans_hareketleri', v_har_id,
    'create', p_actor_uid,
    jsonb_build_object('id', v_har_id, 'tahakkukId', v_t.id, 'tutarKurus', p_tutar_kurus, 'tip', 'mahsup'),
    NOW()
  );

  RETURN jsonb_build_object('ok', TRUE, 'hareketId', v_har_id, 'mahsupEdilenKurus', v_faiz_dus + v_anapara_dus);
END;
$$;

REVOKE ALL ON FUNCTION app_avans_mahsup_uygula(TEXT, TEXT, TEXT, TEXT, TEXT, BIGINT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_avans_mahsup_uygula(TEXT, TEXT, TEXT, TEXT, TEXT, BIGINT, TEXT) TO service_role;
