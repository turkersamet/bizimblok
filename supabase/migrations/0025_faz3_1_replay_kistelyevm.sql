-- =============================================================================
-- Bizim Blok — Faz 3.1 (Tamamlama): `tahsilatDuzelt` (Replay) & `kistelyevmDuzelt`
-- =============================================================================

-- 1) Kontrollü tahsilat düzeltme (`>50` olayda `REPLAY_LIMIT_ASILDI`)
CREATE OR REPLACE FUNCTION app_tahsilat_duzelt(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_tahsilat_id TEXT,
  p_grup_modu TEXT DEFAULT 'tekilSatir',
  p_yeni_aciklama TEXT DEFAULT NULL,
  p_yeni_dekont_path TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_tsh RECORD;
  v_olay_sayisi INT := 0;
  v_replay_gerekli BOOLEAN := FALSE;
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM yapi_yetkileri y
    WHERE y.auth_uid = p_actor_uid AND y.yapi_id = p_yapi_id AND y.yonetici_aktif_mi = TRUE
  ) THEN
    RAISE EXCEPTION 'YETKI_YOK: tahsilat düzeltme yetkiniz yok';
  END IF;

  SELECT * INTO v_tsh FROM tahsilatlar
  WHERE id = p_tahsilat_id AND yapi_id = p_yapi_id
  FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'KAYIT_BULUNAMADI: tahsilat kaydı bulunamadı';
  END IF;

  -- Yalnızca açıklama veya dekontPath değişimi replay tetiklemez
  IF p_grup_modu <> 'tekilSatir' THEN
    v_replay_gerekli := TRUE;
  END IF;

  IF v_replay_gerekli THEN
    SELECT COUNT(*)::INT INTO v_olay_sayisi
    FROM tahsilatlar
    WHERE yapi_id = p_yapi_id AND tahakkuk_id = v_tsh.tahakkuk_id;

    IF v_olay_sayisi > 50 THEN
      RAISE EXCEPTION 'REPLAY_LIMIT_ASILDI: 50 olay sınırı aşıldı, manuel mutabakat gerekir';
    END IF;
  END IF;

  UPDATE tahsilatlar
    SET aciklama = COALESCE(NULLIF(btrim(COALESCE(p_yeni_aciklama, '')), ''), aciklama),
        dekont_path = COALESCE(NULLIF(btrim(COALESCE(p_yeni_dekont_path, '')), ''), dekont_path),
        duzeltildi_mi = TRUE
  WHERE id = v_tsh.id;

  -- Audit özetine canlı cüzdan bakiyesi KESİNLİKLE yazılmaz
  INSERT INTO denetim_kayitlari (
    id, yapi_id, koleksiyon, dokuman_id, islem_tipi, yapan_kullanici_id, yeni_ozet, kaynak_olusturulma_tarihi
  ) VALUES (
    'den_' || gen_random_uuid()::TEXT, p_yapi_id, 'tahsilatlar', v_tsh.id,
    'update', p_actor_uid,
    mask_sensitive_fields(jsonb_build_object(
      'id', v_tsh.id, 'yapiId', p_yapi_id, 'grupModu', p_grup_modu, 'replayGerekli', v_replay_gerekli
    )),
    v_tsh.olusturulma_tarihi
  );

  RETURN jsonb_build_object(
    'ok', TRUE, 'tahsilatId', v_tsh.id, 'duzeltildiMi', TRUE, 'replayCalistiMi', v_replay_gerekli
  );
END;
$$;

-- 2) Kıstelyevm (gün bazlı paylaştırma — sabit 30 gün, `HALF_UP`)
CREATE OR REPLACE FUNCTION app_kistelyevm_duzelt(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_tahakkuk_id TEXT,
  p_gun_sayisi INT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_t RECORD;
  v_yeni_anapara BIGINT;
  v_fark BIGINT;
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM yapi_yetkileri y
    WHERE y.auth_uid = p_actor_uid AND y.yapi_id = p_yapi_id AND y.yonetici_aktif_mi = TRUE
  ) THEN
    RAISE EXCEPTION 'YETKI_YOK: kıstelyevm düzeltme yetkiniz yok';
  END IF;

  IF p_gun_sayisi IS NULL OR p_gun_sayisi < 1 OR p_gun_sayisi > 30 THEN
    RAISE EXCEPTION 'DOSYA_GECERSIZ: gün sayısı 1 ile 30 arasında olmalıdır';
  END IF;

  SELECT * INTO v_t FROM tahakkuklar
  WHERE id = p_tahakkuk_id AND yapi_id = p_yapi_id AND aktif_mi = TRUE AND ters_kayit_mi = FALSE
  FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'KAYIT_BULUNAMADI: aktif tahakkuk bulunamadı';
  END IF;

  -- Sabit 30 gün + HALF_UP yuvarlama
  v_yeni_anapara := FLOOR(((v_t.tutar_kurus::NUMERIC * p_gun_sayisi::NUMERIC) / 30.0) + 0.5)::BIGINT;
  v_yeni_anapara := LEAST(v_yeni_anapara, v_t.guncel_anapara_kurus);
  v_fark := v_t.guncel_anapara_kurus - v_yeni_anapara;

  UPDATE tahakkuklar
    SET guncel_anapara_kurus = v_yeni_anapara,
        guncel_bakiye_kurus = v_yeni_anapara + v_t.faiz_guncel_bakiye_kurus + v_t.faiz_guncel_temerrut_bakiye_kurus,
        aktif_mi = (v_yeni_anapara + v_t.faiz_guncel_bakiye_kurus + v_t.faiz_guncel_temerrut_bakiye_kurus) > 0,
        kistelyevm_duzeltme_mi = TRUE
  WHERE id = v_t.id;

  INSERT INTO denetim_kayitlari (
    id, yapi_id, koleksiyon, dokuman_id, islem_tipi, yapan_kullanici_id, yeni_ozet, kaynak_olusturulma_tarihi
  ) VALUES (
    'den_' || gen_random_uuid()::TEXT, p_yapi_id, 'tahakkuklar', v_t.id,
    'update', p_actor_uid,
    jsonb_build_object(
      'id', v_t.id, 'gunSayisi', p_gun_sayisi, 'farkKurus', v_fark, 'kistelyevm', TRUE
    ),
    v_t.olusturulma_tarihi
  );

  RETURN jsonb_build_object(
    'ok', TRUE, 'tahakkukId', v_t.id, 'yeniAnaparaKurus', v_yeni_anapara, 'farkKurus', v_fark
  );
END;
$$;

REVOKE ALL ON FUNCTION app_tahsilat_duzelt(TEXT, TEXT, TEXT, TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION app_kistelyevm_duzelt(TEXT, TEXT, TEXT, INT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_tahsilat_duzelt(TEXT, TEXT, TEXT, TEXT, TEXT, TEXT) TO service_role;
GRANT EXECUTE ON FUNCTION app_kistelyevm_duzelt(TEXT, TEXT, TEXT, INT) TO service_role;
