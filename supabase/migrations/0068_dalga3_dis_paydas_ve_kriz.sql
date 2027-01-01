-- 0068_dalga3_dis_paydas_ve_kriz.sql
-- 3. Dalga: Dis denetim/SMMM/eksper paketi, teknik ariza tarihcesi ve afet/acil durum kaydi.

CREATE OR REPLACE FUNCTION app_dis_denetim_paketi(
  p_yapi_id TEXT,
  p_tur TEXT DEFAULT 'smmm'
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_kod TEXT := 'DD-' || upper(substr(md5(p_yapi_id || p_tur || CURRENT_DATE::TEXT), 1, 8));
BEGIN
  RETURN jsonb_build_object(
    'tur', p_tur,
    'dogrulamaKodu', v_kod,
    'tarih', CURRENT_DATE,
    'belgeSayisi', (SELECT COUNT(*) FROM belgeler WHERE yapi_id = p_yapi_id),
    'kararSayisi', (SELECT COUNT(*) FROM kararlar WHERE yapi_id = p_yapi_id),
    'tahakkukSayisi', (SELECT COUNT(*) FROM tahakkuklar WHERE yapi_id = p_yapi_id),
    'personelIzinSayisi', (SELECT COUNT(*) FROM personel_izin_kayitlari WHERE yapi_id = p_yapi_id)
  );
END;
$$;
REVOKE ALL ON FUNCTION app_dis_denetim_paketi(TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_dis_denetim_paketi(TEXT, TEXT) TO service_role;

CREATE OR REPLACE FUNCTION app_teknik_ariza_tarihcesi(
  p_yapi_id TEXT
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  RETURN COALESCE((
    SELECT jsonb_agg(jsonb_build_object(
      'id', id,
      'baslik', baslik,
      'durum', durum,
      'tarih', olusturulma_tarihi
    ) ORDER BY olusturulma_tarihi DESC)
    FROM (
      SELECT id, baslik, durum, olusturulma_tarihi
      FROM talepler
      WHERE yapi_id = p_yapi_id
      ORDER BY olusturulma_tarihi DESC
      LIMIT 30
    ) s
  ), '[]'::JSONB);
END;
$$;
REVOKE ALL ON FUNCTION app_teknik_ariza_tarihcesi(TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_teknik_ariza_tarihcesi(TEXT) TO service_role;

CREATE OR REPLACE FUNCTION app_afet_acil_durum_kaydi(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_baslik TEXT,
  p_aciklama TEXT
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_duy_id TEXT := 'duy_' || replace(gen_random_uuid()::TEXT, '-', '');
  v_tal_id TEXT := 'tal_' || replace(gen_random_uuid()::TEXT, '-', '');
BEGIN
  INSERT INTO duyurular (id, yapi_id, baslik, icerik, hedef_kitle, olusturan_kullanici_id)
  VALUES (v_duy_id, p_yapi_id, '[ACİL DURUM] ' || trim(p_baslik), trim(p_aciklama), 'tum', p_actor_uid);

  INSERT INTO talepler (id, yapi_id, kategori, baslik, aciklama, durum, olusturan_kullanici_id)
  VALUES (v_tal_id, p_yapi_id, 'ariza', '[ACİL] ' || trim(p_baslik), trim(p_aciklama), 'acik', p_actor_uid);

  INSERT INTO denetim_kayitlari (
    id, yapi_id, koleksiyon, dokuman_id, islem_tipi, yapan_kullanici_id, yeni_ozet
  ) VALUES (
    'den_' || replace(gen_random_uuid()::TEXT, '-', ''),
    p_yapi_id, 'duyurular', v_duy_id, 'create', p_actor_uid,
    jsonb_build_object('tip', 'afetAcilDurum', 'baslik', p_baslik)
  );
  RETURN jsonb_build_object('duyuruId', v_duy_id, 'talepId', v_tal_id);
END;
$$;
REVOKE ALL ON FUNCTION app_afet_acil_durum_kaydi(TEXT, TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_afet_acil_durum_kaydi(TEXT, TEXT, TEXT, TEXT) TO service_role;
