-- 0064_paket_e_avukat_vekil.sql
-- Paket E: Avukat & Genel Kurul Vekili Portali (Grup 16 & 17).

CREATE OR REPLACE FUNCTION app_avukat_muteselsil_ve_hissedar_ozeti(
  p_yapi_id TEXT,
  p_bolum_id TEXT DEFAULT ''
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_malik_sayisi INT := 0;
  v_kiraci_sayisi INT := 0;
  v_gecmis_sayisi INT := 0;
BEGIN
  SELECT
    COUNT(*) FILTER (WHERE rol_tipi = 'malik' AND aktif_mi = TRUE),
    COUNT(*) FILTER (WHERE rol_tipi = 'kiraci' AND aktif_mi = TRUE)
  INTO v_malik_sayisi, v_kiraci_sayisi
  FROM kisi_roller
  WHERE yapi_id = p_yapi_id
    AND (p_bolum_id = '' OR birim_id = p_bolum_id);

  SELECT COUNT(*) INTO v_gecmis_sayisi
  FROM gecmis_sakinler
  WHERE yapi_id = p_yapi_id
    AND (p_bolum_id = '' OR bolum_id = p_bolum_id);

  RETURN jsonb_build_object(
    'aktifMalikSayisi', v_malik_sayisi,
    'aktifKiraciSayisi', v_kiraci_sayisi,
    'muteselsilSorumlulukVarMi', (v_malik_sayisi > 0 AND v_kiraci_sayisi > 0),
    'gecmisDevirSayisi', v_gecmis_sayisi
  );
END;
$$;
REVOKE ALL ON FUNCTION app_avukat_muteselsil_ve_hissedar_ozeti(TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_avukat_muteselsil_ve_hissedar_ozeti(TEXT, TEXT) TO service_role;

CREATE OR REPLACE FUNCTION app_avukat_coklu_site_ozeti(
  p_actor_uid TEXT
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  RETURN jsonb_build_object(
    'toplamAcikDava', (SELECT COUNT(*) FROM davalar WHERE durum NOT IN ('kapandi', 'iptal')),
    'toplamKapaliDava', (SELECT COUNT(*) FROM davalar WHERE durum = 'kapandi')
  );
END;
$$;
REVOKE ALL ON FUNCTION app_avukat_coklu_site_ozeti(TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_avukat_coklu_site_ozeti(TEXT) TO service_role;

CREATE OR REPLACE FUNCTION app_vekil_tutanak_dogrulama_ozeti(
  p_yapi_id TEXT
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_kod TEXT;
BEGIN
  v_kod := 'GK-' || upper(substr(md5(p_yapi_id || CURRENT_DATE::TEXT), 1, 8));
  RETURN jsonb_build_object(
    'dogrulamaKodu', v_kod,
    'kararSayisi', (SELECT COUNT(*) FROM kararlar WHERE yapi_id = p_yapi_id),
    'tarih', CURRENT_DATE
  );
END;
$$;
REVOKE ALL ON FUNCTION app_vekil_tutanak_dogrulama_ozeti(TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_vekil_tutanak_dogrulama_ozeti(TEXT) TO service_role;
