-- 0067_dalga2_kurumsal_denetim.sql
-- 2. Dalga: Organizasyon filtre/toplu rapor, denetci karar defteri kontrol, temsilci oyu, devir QR ozeti.

CREATE OR REPLACE FUNCTION app_org_portfoy_filtreli_listele(
  p_org_id TEXT,
  p_arama TEXT DEFAULT ''
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  RETURN COALESCE((
    SELECT jsonb_agg(jsonb_build_object(
      'id', id,
      'ad', ad,
      'tip', tip,
      'aktifMi', aktif_mi
    ) ORDER BY ad)
    FROM yapilar
    WHERE (p_org_id = '' OR organizasyon_id = p_org_id)
      AND (trim(COALESCE(p_arama, '')) = '' OR ad ILIKE '%' || trim(p_arama) || '%')
  ), '[]'::JSONB);
END;
$$;
REVOKE ALL ON FUNCTION app_org_portfoy_filtreli_listele(TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_org_portfoy_filtreli_listele(TEXT, TEXT) TO service_role;

CREATE OR REPLACE FUNCTION app_org_toplu_rapor_ozeti(
  p_org_id TEXT
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_site INT := 0;
  v_kasa BIGINT := 0;
  v_acik_alacak BIGINT := 0;
  v_acik_talep INT := 0;
BEGIN
  SELECT COUNT(*) INTO v_site
  FROM yapilar WHERE organizasyon_id = p_org_id AND aktif_mi = TRUE;

  SELECT COALESCE(SUM(c.guncel_bakiye_kurus), 0) INTO v_kasa
  FROM cuzdanlar c JOIN yapilar y ON y.id = c.yapi_id
  WHERE y.organizasyon_id = p_org_id AND c.aktif_mi = TRUE AND c.tip <> 'genel';

  SELECT COALESCE(SUM(t.kalan_tutar_kurus), 0) INTO v_acik_alacak
  FROM tahakkuklar t JOIN yapilar y ON y.id = t.yapi_id
  WHERE y.organizasyon_id = p_org_id AND t.durum = 'acik' AND t.tip = 'gelir';

  SELECT COUNT(*) INTO v_acik_talep
  FROM talepler tl JOIN yapilar y ON y.id = tl.yapi_id
  WHERE y.organizasyon_id = p_org_id AND tl.durum IN ('acik', 'inceleniyor', 'islemde');

  RETURN jsonb_build_object(
    'aktifSiteSayisi', v_site,
    'toplamKasaBankaKurus', v_kasa,
    'toplamAcikAlacakKurus', v_acik_alacak,
    'acikTalepSayisi', v_acik_talep,
    'raporZamani', NOW()
  );
END;
$$;
REVOKE ALL ON FUNCTION app_org_toplu_rapor_ozeti(TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_org_toplu_rapor_ozeti(TEXT) TO service_role;

CREATE OR REPLACE FUNCTION app_denetci_karar_defteri_kontrol(
  p_yapi_id TEXT
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  RETURN jsonb_build_object(
    'toplamKarar', (SELECT COUNT(*) FROM kararlar WHERE yapi_id = p_yapi_id),
    'genelKurulSayisi', (SELECT COUNT(*) FROM genel_kurul_hazirun WHERE yapi_id = p_yapi_id),
    'vekaletSayisi', (SELECT COUNT(*) FROM genel_kurul_vekaletler WHERE yapi_id = p_yapi_id)
  );
END;
$$;
REVOKE ALL ON FUNCTION app_denetci_karar_defteri_kontrol(TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_denetci_karar_defteri_kontrol(TEXT) TO service_role;

CREATE OR REPLACE FUNCTION app_temsilci_kurul_oyu_kaydet(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_gundem TEXT,
  p_oy TEXT
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_id TEXT := 'toy_' || replace(gen_random_uuid()::TEXT, '-', '');
BEGIN
  INSERT INTO denetim_kayitlari (
    id, yapi_id, koleksiyon, dokuman_id, islem_tipi, yapan_kullanici_id, yeni_ozet
  ) VALUES (
    v_id, p_yapi_id, 'temsilciler_kurulu_oylama', v_id, 'create', p_actor_uid,
    jsonb_build_object('gundem', trim(p_gundem), 'oy', p_oy)
  );
  RETURN jsonb_build_object('id', v_id, 'oy', p_oy);
END;
$$;
REVOKE ALL ON FUNCTION app_temsilci_kurul_oyu_kaydet(TEXT, TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_temsilci_kurul_oyu_kaydet(TEXT, TEXT, TEXT, TEXT) TO service_role;

CREATE OR REPLACE FUNCTION app_devir_teslim_qr_ozeti(
  p_yapi_id TEXT
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_kasa BIGINT := 0;
  v_alacak BIGINT := 0;
  v_dava INT := 0;
  v_kod TEXT;
BEGIN
  SELECT COALESCE(SUM(guncel_bakiye_kurus), 0) INTO v_kasa
  FROM cuzdanlar WHERE yapi_id = p_yapi_id AND aktif_mi = TRUE AND tip <> 'genel';

  SELECT COALESCE(SUM(kalan_tutar_kurus), 0) INTO v_alacak
  FROM tahakkuklar WHERE yapi_id = p_yapi_id AND durum = 'acik' AND tip = 'gelir';

  SELECT COUNT(*) INTO v_dava
  FROM davalar WHERE yapi_id = p_yapi_id AND durum NOT IN ('kapandi', 'iptal');

  v_kod := 'DT-' || upper(substr(md5(p_yapi_id || v_kasa::TEXT || CURRENT_DATE::TEXT), 1, 8));
  RETURN jsonb_build_object(
    'dogrulamaKodu', v_kod,
    'kasaBankaKurus', v_kasa,
    'acikAlacakKurus', v_alacak,
    'acikDavaSayisi', v_dava,
    'tarih', CURRENT_DATE
  );
END;
$$;
REVOKE ALL ON FUNCTION app_devir_teslim_qr_ozeti(TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_devir_teslim_qr_ozeti(TEXT) TO service_role;
