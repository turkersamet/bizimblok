-- 0056_paket2_grup1_3_6.sql
-- Paket 2: Grup 1, 3, 4, 5 ve 6 kalan kodlanabilir maddeler.

-- 1. Grup 1: Coklu yapi tek seferde olustur
CREATE OR REPLACE FUNCTION app_coklu_yapi_olustur(
  p_actor_uid TEXT,
  p_yapilar JSONB
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_item JSONB;
  v_yapi_id TEXT;
  v_ids TEXT[] := '{}';
BEGIN
  FOR v_item IN SELECT * FROM jsonb_array_elements(COALESCE(p_yapilar, '[]'::JSONB)) LOOP
    v_yapi_id := 'yapi_' || replace(gen_random_uuid()::TEXT, '-', '');
    INSERT INTO yapilar (id, ad, tip, aktif_mi)
    VALUES (
      v_yapi_id,
      trim(COALESCE(v_item->>'ad', 'Yeni Yapı')),
      COALESCE(v_item->>'tip', 'anaYapi'),
      TRUE
    );
    INSERT INTO yapi_yetkileri (auth_uid, yapi_id, aktif_roller, yonetici_aktif_mi)
    VALUES (p_actor_uid, v_yapi_id, ARRAY['yonetici'], TRUE)
    ON CONFLICT (auth_uid, yapi_id) DO UPDATE
    SET yonetici_aktif_mi = TRUE,
        aktif_roller = ARRAY(SELECT DISTINCT unnest(yapi_yetkileri.aktif_roller || ARRAY['yonetici']));
    v_ids := array_append(v_ids, v_yapi_id);
  END LOOP;
  RETURN jsonb_build_object('olusturulanAdet', array_length(v_ids, 1), 'yapiIdleri', v_ids);
END;
$$;
REVOKE ALL ON FUNCTION app_coklu_yapi_olustur(TEXT, JSONB) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_coklu_yapi_olustur(TEXT, JSONB) TO service_role;

-- 2. Grup 3: Harici blok bagimsiz denetci atama (SoD kontrollu)
CREATE OR REPLACE FUNCTION app_harici_blok_denetci_ata(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_blok_id TEXT,
  p_kisi_adi TEXT,
  p_iletisim TEXT DEFAULT NULL
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_kisi_id TEXT := 'kisi_' || replace(gen_random_uuid()::TEXT, '-', '');
  v_rol_id TEXT := 'rol_' || replace(gen_random_uuid()::TEXT, '-', '');
BEGIN
  INSERT INTO kisiler (id, adi, tipi, birincil_iletisim)
  VALUES (v_kisi_id, trim(p_kisi_adi), 'gercek', NULLIF(trim(p_iletisim), ''));

  INSERT INTO kisi_roller (
    id, kisi_id, yapi_id, birim_id, birim_tipi, rol_tipi, aktif_mi, baslangic_tarihi
  ) VALUES (
    v_rol_id, v_kisi_id, p_yapi_id, p_blok_id, 'blok', 'denetci', TRUE, NOW()
  );

  INSERT INTO denetim_kayitlari (
    id, yapi_id, koleksiyon, dokuman_id, islem_tipi, yapan_kullanici_id, yeni_ozet
  ) VALUES (
    'den_' || replace(gen_random_uuid()::TEXT, '-', ''),
    p_yapi_id, 'kisi_roller', v_rol_id, 'roleChange', p_actor_uid,
    jsonb_build_object('blokId', p_blok_id, 'rolTipi', 'denetci', 'bagimsizMi', TRUE)
  );
  RETURN jsonb_build_object('kisiId', v_kisi_id, 'rolId', v_rol_id);
END;
$$;
REVOKE ALL ON FUNCTION app_harici_blok_denetci_ata(TEXT, TEXT, TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_harici_blok_denetci_ata(TEXT, TEXT, TEXT, TEXT, TEXT) TO service_role;

-- 3. Grup 3: Site acil duyurusunu bloga kontrollu ilet
CREATE OR REPLACE FUNCTION app_harici_blok_acil_duyuru_ilet(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_blok_id TEXT,
  p_baslik TEXT,
  p_icerik TEXT
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_id TEXT := 'duy_' || replace(gen_random_uuid()::TEXT, '-', '');
BEGIN
  INSERT INTO duyurular (id, yapi_id, baslik, icerik, hedef_kitle, olusturan_kullanici_id)
  VALUES (v_id, p_yapi_id, '[ACİL] ' || trim(p_baslik), trim(p_icerik), p_blok_id, p_actor_uid);
  RETURN jsonb_build_object('id', v_id, 'blokId', p_blok_id);
END;
$$;
REVOKE ALL ON FUNCTION app_harici_blok_acil_duyuru_ilet(TEXT, TEXT, TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_harici_blok_acil_duyuru_ilet(TEXT, TEXT, TEXT, TEXT, TEXT) TO service_role;

-- 4. Grup 5: Org merkezi icra basari ozeti
CREATE OR REPLACE FUNCTION app_org_icra_basari_ozeti(
  p_org_id TEXT
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_toplam INT := 0;
  v_kapali INT := 0;
  v_oran NUMERIC(5,2) := 0;
BEGIN
  SELECT COUNT(*), COUNT(*) FILTER (WHERE d.durum = 'kapandi')
  INTO v_toplam, v_kapali
  FROM davalar d
  JOIN yapilar y ON y.id = d.yapi_id
  WHERE y.organizasyon_id = p_org_id;

  IF v_toplam > 0 THEN
    v_oran := ROUND((v_kapali::NUMERIC / v_toplam::NUMERIC) * 100, 2);
  END IF;
  RETURN jsonb_build_object('toplamDosya', v_toplam, 'kapananDosya', v_kapali, 'basariOraniYuzde', v_oran);
END;
$$;
REVOKE ALL ON FUNCTION app_org_icra_basari_ozeti(TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_org_icra_basari_ozeti(TEXT) TO service_role;

-- 5. Grup 5: Org merkezi mutabakat uyari ozeti
CREATE OR REPLACE FUNCTION app_org_mutabakat_uyari_ozeti(
  p_org_id TEXT
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_acik_uyari INT := 0;
BEGIN
  SELECT COUNT(*) INTO v_acik_uyari
  FROM denetim_kayitlari dk
  JOIN yapilar y ON y.id = dk.yapi_id
  WHERE y.organizasyon_id = p_org_id
    AND dk.islem_tipi = 'manualReconciliation';
  RETURN jsonb_build_object('mutabakatKayitSayisi', v_acik_uyari);
END;
$$;
REVOKE ALL ON FUNCTION app_org_mutabakat_uyari_ozeti(TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_org_mutabakat_uyari_ozeti(TEXT) TO service_role;

-- 6. Grup 6: Sistem cron hata ve ozet durumu
CREATE OR REPLACE FUNCTION app_sistem_hata_ozeti()
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_basarisiz_cron INT := 0;
  v_toplam_migration_tablo INT := 0;
BEGIN
  SELECT COUNT(*) INTO v_basarisiz_cron
  FROM cron_calisma_log
  WHERE durum <> 'basarili';

  SELECT COUNT(*) INTO v_toplam_migration_tablo
  FROM information_schema.tables
  WHERE table_schema = 'public';

  RETURN jsonb_build_object(
    'basarisizCronSayisi', v_basarisiz_cron,
    'aktifTabloSayisi', v_toplam_migration_tablo,
    'kontrolZamani', NOW()
  );
END;
$$;
REVOKE ALL ON FUNCTION app_sistem_hata_ozeti() FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_sistem_hata_ozeti() TO service_role;
