-- =============================================================================
-- Bizim Blok — Faz 1.1: Temel Dönem Geçişi (`donemKapatVeArsivle`)
-- Sıra: 1) butceler -> eski_butceler  2) eski proje aktif_mi = FALSE
--       3) yeni 1 yıllık proje aktif_mi = TRUE  4) butceler yeni dönem
-- =============================================================================

CREATE OR REPLACE FUNCTION app_donem_kapat_ve_arsivle(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_uyari_onay_mi BOOLEAN DEFAULT FALSE
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_yapi RECORD;
  v_butce RECORD;
  v_eski_proje RECORD;
  v_acik_adet INT := 0;
  v_eski_donem_id TEXT;
  v_yeni_proje_id TEXT := 'ip_' || gen_random_uuid()::TEXT;
  v_yeni_baslangic DATE;
  v_yeni_bitis DATE;
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM yapi_yetkileri y
    WHERE y.auth_uid = p_actor_uid AND y.yapi_id = p_yapi_id AND y.yonetici_aktif_mi = TRUE
  ) THEN
    RAISE EXCEPTION 'YETKI_YOK: dönem kapatma yetkiniz yok';
  END IF;

  SELECT id, ad INTO v_yapi FROM yapilar WHERE id = p_yapi_id FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'KAYIT_BULUNAMADI: yapı bulunamadı';
  END IF;

  SELECT * INTO v_butce FROM butceler WHERE yapi_id = p_yapi_id FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'KAYIT_BULUNAMADI: yapıya ait aktif bütçe bulunamadı';
  END IF;

  SELECT COUNT(*)::INT INTO v_acik_adet
  FROM tahakkuklar
  WHERE yapi_id = p_yapi_id
    AND aktif_mi = TRUE
    AND ters_kayit_mi = FALSE
    AND guncel_bakiye_kurus > 0;

  IF v_acik_adet > 0 AND NOT COALESCE(p_uyari_onay_mi, FALSE) THEN
    RETURN jsonb_build_object(
      'ok', FALSE,
      'uyariVar', TRUE,
      'acikTahakkukAdet', v_acik_adet,
      'eskiDonemBaslangici', v_butce.donem_baslangici,
      'eskiDonemBitisi', v_butce.donem_bitisi
    );
  END IF;

  v_eski_donem_id := to_char(v_butce.donem_baslangici, 'YYYY-MM-DD') || '_' || to_char(v_butce.donem_bitisi, 'YYYY-MM-DD');

  -- 1) Eski bütçeyi arşivle
  INSERT INTO eski_butceler (id, donem_id, yapi_id, butce, arsivleyen_kullanici_id)
  VALUES (
    'eb_' || gen_random_uuid()::TEXT,
    v_eski_donem_id,
    p_yapi_id,
    to_jsonb(v_butce),
    p_actor_uid
  )
  ON CONFLICT (yapi_id, donem_id) DO NOTHING;

  -- 2) Aktif ana işletme projesini pasife al (EXCLUDE gist çakışmasını önler)
  SELECT * INTO v_eski_proje
  FROM isletme_projeleri
  WHERE yapi_id = p_yapi_id AND aktif_mi = TRUE AND ek_mi = FALSE AND silinme_tarihi IS NULL
  ORDER BY donem_bitisi DESC
  LIMIT 1
  FOR UPDATE;

  IF FOUND THEN
    UPDATE isletme_projeleri
      SET aktif_mi = FALSE, guncellenme_tarihi = NOW()
    WHERE id = v_eski_proje.id;
  END IF;

  -- 3) Yeni 1 yıllık işletme projesi oluştur
  v_yeni_baslangic := v_butce.donem_bitisi + INTERVAL '1 day';
  v_yeni_bitis := (v_yeni_baslangic + INTERVAL '1 year' - INTERVAL '1 day')::DATE;

  INSERT INTO isletme_projeleri (
    id, yapi_id, yapi_adi, yonetici_id, kesinlesti_mi, ek_mi, gecici_mi,
    donem_baslangici, donem_bitisi, aidat_gunu, son_odeme_musadesi,
    faiz_orani, yasal_temerrut_faiz_orani, ek_butce_limiti, aktif_mi
  ) VALUES (
    v_yeni_proje_id, p_yapi_id, v_yapi.ad, p_actor_uid, FALSE, FALSE, FALSE,
    v_yeni_baslangic, v_yeni_bitis, v_butce.aidat_gunu, v_butce.son_odeme_musadesi,
    v_butce.faiz_orani, v_butce.yasal_temerrut_faiz_orani, v_butce.ek_butce_limiti, TRUE
  );

  -- 4) Bütçeyi yeni döneme taşı
  UPDATE butceler
    SET donem_baslangici = v_yeni_baslangic,
        donem_bitisi = v_yeni_bitis,
        guncellenme_tarihi = NOW()
  WHERE yapi_id = p_yapi_id;

  -- 5) Denetim izi
  INSERT INTO denetim_kayitlari (
    id, yapi_id, koleksiyon, dokuman_id, islem_tipi, yapan_kullanici_id, yeni_ozet, kaynak_olusturulma_tarihi
  ) VALUES (
    'den_' || gen_random_uuid()::TEXT,
    p_yapi_id,
    'isletme_projeleri',
    v_yeni_proje_id,
    CASE WHEN v_acik_adet > 0 THEN 'donemCloseWithWarning' ELSE 'update' END,
    p_actor_uid,
    jsonb_build_object(
      'eskiDonemId', v_eski_donem_id,
      'yeniProjeId', v_yeni_proje_id,
      'acikTahakkukAdet', v_acik_adet
    ),
    NOW()
  );

  RETURN jsonb_build_object(
    'ok', TRUE,
    'uyariVar', FALSE,
    'eskiDonemId', v_eski_donem_id,
    'yeniProjeId', v_yeni_proje_id,
    'yeniDonemBaslangici', v_yeni_baslangic,
    'yeniDonemBitisi', v_yeni_bitis,
    'acikTahakkukAdet', v_acik_adet
  );
END;
$$;

REVOKE ALL ON FUNCTION app_donem_kapat_ve_arsivle(TEXT, TEXT, BOOLEAN) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_donem_kapat_ve_arsivle(TEXT, TEXT, BOOLEAN) TO service_role;
