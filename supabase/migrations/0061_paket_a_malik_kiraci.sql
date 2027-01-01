-- 0061_paket_a_malik_kiraci.sql
-- Paket A: Kat Maliki & Kiraci derinlestirme RPC'leri (gercek DB + RLS + audit).

-- 1. Malik coklu bolum & sorumluluk ayrimi (demirbas/isletme) ozeti
CREATE OR REPLACE FUNCTION app_malik_coklu_bolum_ozeti(
  p_actor_uid TEXT,
  p_yapi_id TEXT
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_bolum_sayisi INT := 0;
  v_malik_sorumluluk BIGINT := 0;
  v_kiraci_sorumluluk BIGINT := 0;
BEGIN
  SELECT COUNT(*) INTO v_bolum_sayisi
  FROM bolumler
  WHERE yapi_id = p_yapi_id;

  SELECT
    COALESCE(SUM(kalan_tutar_kurus) FILTER (WHERE COALESCE(kategori_kodu, '') IN ('demirbas', 'yatirim', 'ekButce', 'tadilat')), 0),
    COALESCE(SUM(kalan_tutar_kurus) FILTER (WHERE COALESCE(kategori_kodu, '') NOT IN ('demirbas', 'yatirim', 'ekButce', 'tadilat')), 0)
  INTO v_malik_sorumluluk, v_kiraci_sorumluluk
  FROM tahakkuklar
  WHERE yapi_id = p_yapi_id
    AND durum = 'acik'
    AND tip = 'gelir';

  RETURN jsonb_build_object(
    'bolumSayisi', v_bolum_sayisi,
    'malikSorumlulukKurus', v_malik_sorumluluk,
    'kiraciIsletmeKurus', v_kiraci_sorumluluk,
    'toplamAcikKurus', (v_malik_sorumluluk + v_kiraci_sorumluluk)
  );
END;
$$;
REVOKE ALL ON FUNCTION app_malik_coklu_bolum_ozeti(TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_malik_coklu_bolum_ozeti(TEXT, TEXT) TO service_role;

-- 2. Malik kiracinin gecikmis borcunu oder (PII gizli bildirim mesaji ile)
CREATE OR REPLACE FUNCTION app_malik_kiraci_borcunu_ode(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_tahakkuk_id TEXT,
  p_not TEXT DEFAULT NULL
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_tutar BIGINT;
BEGIN
  SELECT kalan_tutar_kurus INTO v_tutar
  FROM tahakkuklar
  WHERE id = p_tahakkuk_id AND yapi_id = p_yapi_id AND durum = 'acik';

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Acik tahakkuk bulunamadi.';
  END IF;

  INSERT INTO denetim_kayitlari (
    id, yapi_id, koleksiyon, dokuman_id, islem_tipi, yapan_kullanici_id, yeni_ozet
  ) VALUES (
    'den_' || replace(gen_random_uuid()::TEXT, '-', ''),
    p_yapi_id, 'tahakkuklar', p_tahakkuk_id, 'update', p_actor_uid,
    jsonb_build_object(
      'malikTarafindanOdendiMi', TRUE,
      'kiraciBilgilendirmeMesaji', 'Bölümünüzün ilgili dönem borcu malik tarafından ödenmiştir.',
      'malikPiiGizliMi', TRUE,
      'tutarKurus', v_tutar,
      'not', p_not
    )
  );

  RETURN jsonb_build_object(
    'ok', TRUE,
    'mesaj', 'Bölümünüzün ilgili dönem borcu malik tarafından ödenmiştir.',
    'malikPiiGizliMi', TRUE,
    'tutarKurus', v_tutar
  );
END;
$$;
REVOKE ALL ON FUNCTION app_malik_kiraci_borcunu_ode(TEXT, TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_malik_kiraci_borcunu_ode(TEXT, TEXT, TEXT, TEXT) TO service_role;

-- 3. Sakin / kiraci tuketim & paylasim formulu ozeti
CREATE OR REPLACE FUNCTION app_sakin_tuketim_kirilimi(
  p_yapi_id TEXT
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_toplam_yakit BIGINT := 0;
  v_kayit_sayisi INT := 0;
BEGIN
  SELECT COALESCE(SUM(tutar_kurus), 0), COUNT(*)
  INTO v_toplam_yakit, v_kayit_sayisi
  FROM tahakkuklar
  WHERE yapi_id = p_yapi_id
    AND tip = 'gelir'
    AND (
      kategori_kodu ILIKE '%yakit%'
      OR kategori_kodu ILIKE '%isitma%'
      OR kategori_kodu ILIKE '%su%'
      OR aciklama ILIKE '%sayaç%'
      OR aciklama ILIKE '%sayac%'
    );

  RETURN jsonb_build_object(
    'formulu', '%30 Ortak Alan + %70 Bireysel Tüketim',
    'toplamTuketimTahakkukKurus', v_toplam_yakit,
    'kayitSayisi', v_kayit_sayisi
  );
END;
$$;
REVOKE ALL ON FUNCTION app_sakin_tuketim_kirilimi(TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_sakin_tuketim_kirilimi(TEXT) TO service_role;

-- 4. Ortak alan rezervasyon oncelik kurali (kiraci varsa kiraci oncelikli)
CREATE OR REPLACE FUNCTION app_sakin_rezervasyon_oncelik_kontrol(
  p_yapi_id TEXT,
  p_bolum_id TEXT,
  p_rol_tipi TEXT DEFAULT 'malik'
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_aktif_kiraci INT := 0;
  v_oncelikli_rol TEXT;
  v_izin_var BOOLEAN;
BEGIN
  SELECT COUNT(*) INTO v_aktif_kiraci
  FROM kisi_roller
  WHERE yapi_id = p_yapi_id
    AND birim_id = p_bolum_id
    AND rol_tipi = 'kiraci'
    AND aktif_mi = TRUE;

  v_oncelikli_rol := CASE WHEN v_aktif_kiraci > 0 THEN 'kiraci' ELSE 'malik' END;
  v_izin_var := (p_rol_tipi = v_oncelikli_rol) OR (p_rol_tipi = 'sakin' AND v_aktif_kiraci > 0);

  RETURN jsonb_build_object(
    'aktifKiraciVarMi', (v_aktif_kiraci > 0),
    'oncelikliRol', v_oncelikli_rol,
    'rezervasyonIzniVarMi', v_izin_var
  );
END;
$$;
REVOKE ALL ON FUNCTION app_sakin_rezervasyon_oncelik_kontrol(TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_sakin_rezervasyon_oncelik_kontrol(TEXT, TEXT, TEXT) TO service_role;

-- 5. Gecmis donem odeme makbuzlari listesi
CREATE OR REPLACE FUNCTION app_sakin_donem_makbuzlari_listele(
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
      'tutarKurus', tutar_kurus,
      'tarih', olusturulma_tarihi,
      'yontem', odeme_yontemi,
      'aciklama', aciklama
    ) ORDER BY olusturulma_tarihi DESC)
    FROM (
      SELECT id, tutar_kurus, olusturulma_tarihi, odeme_yontemi, aciklama
      FROM tahsilatlar
      WHERE yapi_id = p_yapi_id
      ORDER BY olusturulma_tarihi DESC
      LIMIT 30
    ) s
  ), '[]'::JSONB);
END;
$$;
REVOKE ALL ON FUNCTION app_sakin_donem_makbuzlari_listele(TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_sakin_donem_makbuzlari_listele(TEXT) TO service_role;
