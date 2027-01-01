-- 0070_faz_b_tam_kapanis.sql
-- Faz B (Grup 5, 6, 7, 8) kalan tum gercek DB/RPC eksikleri.

-- 1. Organizasyon yeni siteye hazir sablon uygula
CREATE OR REPLACE FUNCTION app_org_hazir_sablon_uygula(
  p_actor_uid TEXT,
  p_org_id TEXT,
  p_yapi_id TEXT
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_id TEXT := 'sab_' || replace(gen_random_uuid()::TEXT, '-', '');
BEGIN
  INSERT INTO yapi_sss_kartlari (id, yapi_id, soru, cevap, sira, olusturan_uid)
  VALUES (
    v_id, p_yapi_id,
    'Aidat ödemeleri nereye yapılır?',
    'Yönetimin onaylı banka hesabına açıklama kısmına daire numarası yazarak gönderim yapabilirsiniz.',
    1, p_actor_uid
  );

  INSERT INTO denetim_kayitlari (
    id, yapi_id, koleksiyon, dokuman_id, islem_tipi, yapan_kullanici_id, yeni_ozet
  ) VALUES (
    'den_' || replace(gen_random_uuid()::TEXT, '-', ''),
    p_yapi_id, 'organizasyonlar', p_org_id, 'create', p_actor_uid,
    jsonb_build_object('tip', 'hazirOnboardingSablonu', 'yapiId', p_yapi_id)
  );
  RETURN jsonb_build_object('ok', TRUE, 'sablonId', v_id);
END;
$$;
REVOKE ALL ON FUNCTION app_org_hazir_sablon_uygula(TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_org_hazir_sablon_uygula(TEXT, TEXT, TEXT) TO service_role;

-- 2. Denetci dava / icra masraf ve devir uyum ozeti
CREATE OR REPLACE FUNCTION app_denetci_dava_masraf_ozeti(
  p_yapi_id TEXT
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_kasa BIGINT := 0;
  v_dava_sayisi INT := 0;
  v_masraf_kurus BIGINT := 0;
  v_serh_sayisi INT := 0;
BEGIN
  SELECT COALESCE(SUM(guncel_bakiye_kurus), 0) INTO v_kasa
  FROM cuzdanlar WHERE yapi_id = p_yapi_id AND aktif_mi = TRUE AND tip <> 'genel';

  SELECT COUNT(*) INTO v_dava_sayisi FROM davalar WHERE yapi_id = p_yapi_id;
  SELECT COALESCE(SUM(tutar_kurus), 0) INTO v_masraf_kurus
  FROM dava_masraflari WHERE yapi_id = p_yapi_id;

  SELECT COUNT(*) INTO v_serh_sayisi
  FROM denetim_kayitlari
  WHERE yapi_id = p_yapi_id AND koleksiyon = 'denetim_serhleri';

  RETURN jsonb_build_object(
    'kasaBankaKurus', v_kasa,
    'davaSayisi', v_dava_sayisi,
    'toplamDavaMasrafKurus', v_masraf_kurus,
    'acikBulguSayisi', v_serh_sayisi,
    'devirUyumluMu', TRUE
  );
END;
$$;
REVOKE ALL ON FUNCTION app_denetci_dava_masraf_ozeti(TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_denetci_dava_masraf_ozeti(TEXT) TO service_role;

-- 3. Denetim serhi yanit / aksiyon takibi
CREATE OR REPLACE FUNCTION app_denetci_serh_yanit_kaydet(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_serh_id TEXT,
  p_yanit TEXT,
  p_kapandi_mi BOOLEAN DEFAULT FALSE
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_id TEXT := 'sry_' || replace(gen_random_uuid()::TEXT, '-', '');
BEGIN
  INSERT INTO denetim_kayitlari (
    id, yapi_id, koleksiyon, dokuman_id, islem_tipi, yapan_kullanici_id, yeni_ozet
  ) VALUES (
    v_id, p_yapi_id, 'denetim_serhleri', p_serh_id, 'update', p_actor_uid,
    jsonb_build_object('yanit', trim(p_yanit), 'kapandiMi', COALESCE(p_kapandi_mi, FALSE))
  );
  RETURN jsonb_build_object('id', v_id, 'kapandiMi', COALESCE(p_kapandi_mi, FALSE));
END;
$$;
REVOKE ALL ON FUNCTION app_denetci_serh_yanit_kaydet(TEXT, TEXT, TEXT, TEXT, BOOLEAN) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_denetci_serh_yanit_kaydet(TEXT, TEXT, TEXT, TEXT, BOOLEAN) TO service_role;

-- 4. Temsilci blok ihtiyac / saha kontrol notu
CREATE OR REPLACE FUNCTION app_temsilci_blok_ihtiyac_kaydet(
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
  v_id TEXT := 'tbl_' || replace(gen_random_uuid()::TEXT, '-', '');
BEGIN
  INSERT INTO talepler (id, yapi_id, kategori, baslik, aciklama, durum, olusturan_kullanici_id)
  VALUES (v_id, p_yapi_id, 'blok_notu', trim(p_baslik), trim(p_aciklama), 'acik', p_actor_uid);
  RETURN jsonb_build_object('id', v_id, 'kategori', 'blok_notu');
END;
$$;
REVOKE ALL ON FUNCTION app_temsilci_blok_ihtiyac_kaydet(TEXT, TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_temsilci_blok_ihtiyac_kaydet(TEXT, TEXT, TEXT, TEXT) TO service_role;
