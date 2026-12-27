-- =============================================================================
-- Bizim Blok — Faz 3.1: Faiz İndirimi & Mutabakat Çözümü
-- Kaynak: docs/01-domain-finance.md, docs/05-api-contracts.md, docs/08-mvp-roadmap.md
-- =============================================================================

-- 1) Faiz İndirimi Uygulama (`sabitTutar` | `yuzde` | `tamaminiSilVeDurdur`)
CREATE OR REPLACE FUNCTION app_faiz_indirimi_uygula(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_tahakkuk_id TEXT,
  p_tip TEXT,
  p_neden TEXT DEFAULT 'genelKurulAffi',
  p_deger BIGINT DEFAULT 0,
  p_karar_id TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_t RECORD;
  v_silinen_gecikme BIGINT := 0;
  v_id TEXT := 'fi_' || gen_random_uuid()::TEXT;
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM yapi_yetkileri y
    WHERE y.auth_uid = p_actor_uid AND y.yapi_id = p_yapi_id AND y.yonetici_aktif_mi = TRUE
  ) THEN
    RAISE EXCEPTION 'YETKI_YOK: faiz indirimi uygulama yetkiniz yok';
  END IF;

  SELECT * INTO v_t FROM tahakkuklar
  WHERE id = p_tahakkuk_id AND yapi_id = p_yapi_id AND ters_kayit_mi = FALSE
  FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'KAYIT_BULUNAMADI: tahakkuk bulunamadı';
  END IF;

  IF p_tip = 'tamaminiSilVeDurdur' THEN
    v_silinen_gecikme := v_t.faiz_guncel_bakiye_kurus;
  ELSIF p_tip = 'sabitTutar' THEN
    v_silinen_gecikme := LEAST(v_t.faiz_guncel_bakiye_kurus, GREATEST(0, COALESCE(p_deger, 0)));
  ELSIF p_tip = 'yuzde' THEN
    v_silinen_gecikme := FLOOR(
      ((v_t.faiz_guncel_bakiye_kurus::NUMERIC * LEAST(100, GREATEST(0, COALESCE(p_deger, 0)))::NUMERIC) / 100.0) + 0.5
    )::BIGINT;
  ELSE
    RAISE EXCEPTION 'DOSYA_GECERSIZ: geçersiz faiz indirim tipi';
  END IF;

  UPDATE tahakkuklar
    SET faiz_guncel_bakiye_kurus = v_t.faiz_guncel_bakiye_kurus - v_silinen_gecikme,
        faiz_silinen_gecikme_kurus = v_t.faiz_silinen_gecikme_kurus + v_silinen_gecikme,
        guncel_bakiye_kurus = v_t.guncel_anapara_kurus
          + (v_t.faiz_guncel_bakiye_kurus - v_silinen_gecikme)
          + v_t.faiz_guncel_temerrut_bakiye_kurus,
        aktif_mi = (
          v_t.guncel_anapara_kurus
          + (v_t.faiz_guncel_bakiye_kurus - v_silinen_gecikme)
          + v_t.faiz_guncel_temerrut_bakiye_kurus
        ) > 0,
        faiz_durduruldu_mu = CASE WHEN p_tip = 'tamaminiSilVeDurdur' THEN TRUE ELSE faiz_durduruldu_mu END
  WHERE id = v_t.id;

  INSERT INTO faiz_indirimleri (
    id, yapi_id, tahakkuk_id, tip, neden, silinen_gecikme_faiz_kurus,
    silinen_temerrut_faiz_kurus, karar_id, olusturan_kullanici_id
  ) VALUES (
    v_id, p_yapi_id, v_t.id, p_tip, p_neden, v_silinen_gecikme, 0,
    NULLIF(btrim(COALESCE(p_karar_id, '')), ''), p_actor_uid
  );

  INSERT INTO denetim_kayitlari (
    id, yapi_id, koleksiyon, dokuman_id, islem_tipi, yapan_kullanici_id, yeni_ozet, kaynak_olusturulma_tarihi
  ) VALUES (
    'den_' || gen_random_uuid()::TEXT, p_yapi_id, 'faiz_indirimleri', v_id,
    'faizIndirimi', p_actor_uid,
    jsonb_build_object(
      'id', v_id, 'tahakkukId', v_t.id, 'tip', p_tip,
      'neden', p_neden, 'silinenGecikmeKurus', v_silinen_gecikme
    ),
    NOW()
  );

  RETURN jsonb_build_object(
    'ok', TRUE, 'indirimId', v_id, 'silinenGecikmeKurus', v_silinen_gecikme
  );
END;
$$;

-- 2) Mutabakat Uyarısını Çözüldü İşaretle
CREATE OR REPLACE FUNCTION app_mutabakat_cozuldu_isaretle(
  p_actor_uid TEXT,
  p_uyari_id TEXT,
  p_cozum_notu TEXT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_u RECORD;
BEGIN
  SELECT * INTO v_u FROM mutabakat_uyarilari WHERE id = p_uyari_id FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'KAYIT_BULUNAMADI: mutabakat uyarısı bulunamadı';
  END IF;

  IF NOT (
    app_is_sistem_yoneticisi()
    OR (v_u.yapi_id IS NOT NULL AND EXISTS (
      SELECT 1 FROM yapi_yetkileri y
      WHERE y.auth_uid = p_actor_uid AND y.yapi_id = v_u.yapi_id AND y.yonetici_aktif_mi = TRUE
    ))
  ) THEN
    RAISE EXCEPTION 'YETKI_YOK: mutabakat uyarısını kapatma yetkiniz yok';
  END IF;

  UPDATE mutabakat_uyarilari
    SET durum = 'cozuldu',
        cozum_notu = NULLIF(btrim(COALESCE(p_cozum_notu, '')), ''),
        cozulme_tarihi = NOW()
  WHERE id = v_u.id;

  INSERT INTO denetim_kayitlari (
    id, yapi_id, koleksiyon, dokuman_id, islem_tipi, yapan_kullanici_id, yeni_ozet, kaynak_olusturulma_tarihi
  ) VALUES (
    'den_' || gen_random_uuid()::TEXT, v_u.yapi_id, 'mutabakat_uyarilari', v_u.id,
    'manualReconciliation', p_actor_uid,
    jsonb_build_object('id', v_u.id, 'durum', 'cozuldu'),
    v_u.olusturulma_tarihi
  );

  RETURN jsonb_build_object('ok', TRUE, 'uyariId', v_u.id, 'durum', 'cozuldu');
END;
$$;

REVOKE ALL ON FUNCTION app_faiz_indirimi_uygula(TEXT, TEXT, TEXT, TEXT, TEXT, BIGINT, TEXT) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION app_mutabakat_cozuldu_isaretle(TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_faiz_indirimi_uygula(TEXT, TEXT, TEXT, TEXT, TEXT, BIGINT, TEXT) TO service_role;
GRANT EXECUTE ON FUNCTION app_mutabakat_cozuldu_isaretle(TEXT, TEXT, TEXT) TO service_role;
