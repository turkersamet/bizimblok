-- 0071_faz_c_malik_kiraci_tam.sql
-- Faz C (Grup 9 & 10): Hisse/muafiyet/avans sahipligi ozeti ve uygulama ici yaklasan vade ozeti.

CREATE OR REPLACE FUNCTION app_bolum_hisse_ve_muafiyet_ozeti(
  p_yapi_id TEXT
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  RETURN COALESCE((
    SELECT jsonb_agg(jsonb_build_object(
      'bolumId', b.id,
      'tip', b.tip,
      'kapiNo', b.kapi_numarasi,
      'muafiyetler', COALESCE(b.muafiyetler, ARRAY[]::TEXT[]),
      'hissedarSayisi', (
        SELECT COUNT(*) FROM kisi_roller kr
        WHERE kr.yapi_id = p_yapi_id AND kr.birim_id = b.id AND kr.rol_tipi = 'malik' AND kr.aktif_mi = TRUE
      )
    ) ORDER BY b.kapi_numarasi)
    FROM (
      SELECT id, tip, kapi_numarasi, muafiyetler
      FROM bolumler
      WHERE yapi_id = p_yapi_id
      LIMIT 20
    ) b
  ), '[]'::JSONB);
END;
$$;
REVOKE ALL ON FUNCTION app_bolum_hisse_ve_muafiyet_ozeti(TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_bolum_hisse_ve_muafiyet_ozeti(TEXT) TO service_role;

CREATE OR REPLACE FUNCTION app_sakin_yaklasan_vadeler(
  p_yapi_id TEXT
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_adet INT := 0;
  v_toplam BIGINT := 0;
BEGIN
  SELECT COUNT(*), COALESCE(SUM(kalan_tutar_kurus), 0)
  INTO v_adet, v_toplam
  FROM tahakkuklar
  WHERE yapi_id = p_yapi_id
    AND durum = 'acik'
    AND tip = 'gelir'
    AND vade_tarihi::DATE BETWEEN CURRENT_DATE AND (CURRENT_DATE + 7);

  RETURN jsonb_build_object(
    'yaklasanAdet', v_adet,
    'yaklasanToplamKurus', v_toplam,
    'gunAraligi', 7
  );
END;
$$;
REVOKE ALL ON FUNCTION app_sakin_yaklasan_vadeler(TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_sakin_yaklasan_vadeler(TEXT) TO service_role;
