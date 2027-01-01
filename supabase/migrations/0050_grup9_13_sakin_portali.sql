-- =============================================================================
-- Bizim Blok — Grup 9–13: Kat Maliki, Kiracı, Ayrılan Malik/Kiracı & Hane Halkı
-- Kaynak: docs/09-use-cases.md §9, §10, §11, §12, §13
-- =============================================================================

CREATE OR REPLACE FUNCTION app_sakin_bakiye_ozeti(
  p_actor_uid TEXT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_kisi_id TEXT;
  v_roller JSONB := '[]'::JSONB;
  v_finans_gorunur BOOLEAN := FALSE;
  v_malik_mi BOOLEAN := FALSE;
  v_kiraci_mi BOOLEAN := FALSE;
  v_arsiv_mi BOOLEAN := FALSE;
  v_toplam_kurus BIGINT := 0;
  v_faiz_kurus BIGINT := 0;
  v_avans_kurus BIGINT := 0;
  v_kiraci_gecikmis_kurus BIGINT := 0;
  v_kalemler JSONB := '[]'::JSONB;
BEGIN
  IF p_actor_uid IS NULL OR btrim(p_actor_uid) = '' THEN
    RAISE EXCEPTION 'KIMLIK_DOGRULANMADI: oturum kimliği gerekli';
  END IF;

  SELECT kisi_id INTO v_kisi_id FROM kullanicilar WHERE id = p_actor_uid;
  IF v_kisi_id IS NULL THEN
    RETURN jsonb_build_object(
      'ok', TRUE, 'finansGorunurMu', FALSE, 'toplamKurus', 0,
      'anaparaKurus', 0, 'faizKurus', 0, 'borcuYokturMu', TRUE, 'items', '[]'::JSONB
    );
  END IF;

  SELECT
    COALESCE(bool_or(r.rol_tipi IN ('malik', 'kiraci', 'yonetici')), FALSE),
    COALESCE(bool_or(r.rol_tipi = 'malik' AND r.aktif_mi = TRUE), FALSE),
    COALESCE(bool_or(r.rol_tipi = 'kiraci' AND r.aktif_mi = TRUE), FALSE),
    (COALESCE(bool_or(r.aktif_mi = TRUE), FALSE) = FALSE AND count(*) > 0),
    COALESCE(jsonb_agg(jsonb_build_object(
      'yapiId', r.yapi_id,
      'birimId', r.birim_id,
      'rolTipi', r.rol_tipi,
      'aktifMi', r.aktif_mi
    )), '[]'::JSONB)
    INTO v_finans_gorunur, v_malik_mi, v_kiraci_mi, v_arsiv_mi, v_roller
  FROM kisi_roller r
  WHERE r.kisi_id = v_kisi_id;

  -- Hane halkı ('sakin') finansal verileri asla göremez.
  IF NOT v_finans_gorunur THEN
    RETURN jsonb_build_object(
      'ok', TRUE,
      'finansGorunurMu', FALSE,
      'arsivMi', v_arsiv_mi,
      'malikMi', FALSE,
      'kiraciMi', FALSE,
      'roller', v_roller,
      'toplamKurus', 0,
      'anaparaKurus', 0,
      'faizKurus', 0,
      'avansKurus', 0,
      'kiraciGecikmisKurus', 0,
      'borcuYokturMu', TRUE,
      'items', '[]'::JSONB
    );
  END IF;

  SELECT COALESCE(SUM(t.tutar_kurus), 0),
         COALESCE(jsonb_agg(jsonb_build_object(
           'id', t.id,
           'yapiId', t.yapi_id,
           'aciklama', t.aciklama,
           'kategori', t.kategori,
           'tutarKurus', t.tutar_kurus,
           'sonOdeme', t.son_odeme,
           'sorumlulukTipi', t.sorumluluk_tipi,
           'aktifMi', t.aktif_mi
         ) ORDER BY t.son_odeme ASC NULLS LAST), '[]'::JSONB)
    INTO v_toplam_kurus, v_kalemler
  FROM tahakkuklar t
  WHERE t.sorumlu_kisi_id = v_kisi_id
    AND t.aktif_mi = TRUE;

  -- Malik için kiracılı dairede gecikmiş tutar özeti (kişisel veri ifşa edilmeden)
  IF v_malik_mi THEN
    SELECT COALESCE(SUM(t.tutar_kurus), 0)
      INTO v_kiraci_gecikmis_kurus
    FROM tahakkuklar t
    JOIN kisi_roller r ON r.birim_id = t.bolum_id AND r.kisi_id = v_kisi_id AND r.rol_tipi = 'malik' AND r.aktif_mi = TRUE
    WHERE t.sorumluluk_tipi = 'kiraci'
      AND t.aktif_mi = TRUE
      AND t.son_odeme < CURRENT_DATE;
  END IF;

  RETURN jsonb_build_object(
    'ok', TRUE,
    'finansGorunurMu', TRUE,
    'arsivMi', v_arsiv_mi,
    'malikMi', v_malik_mi,
    'kiraciMi', v_kiraci_mi,
    'roller', v_roller,
    'toplamKurus', v_toplam_kurus,
    'anaparaKurus', v_toplam_kurus,
    'faizKurus', v_faiz_kurus,
    'avansKurus', v_avans_kurus,
    'kiraciGecikmisKurus', v_kiraci_gecikmis_kurus,
    'borcuYokturMu', (v_toplam_kurus = 0),
    'items', v_kalemler
  );
END;
$$;

CREATE OR REPLACE FUNCTION app_sakin_dayanak_talep_et(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_aciklama TEXT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_kisi_id TEXT;
  v_talep_id TEXT := 'tlp_' || gen_random_uuid()::TEXT;
BEGIN
  IF char_length(btrim(COALESCE(p_aciklama, ''))) < 5 THEN
    RAISE EXCEPTION 'DOSYA_GECERSIZ: talep açıklaması en az 5 karakter olmalıdır';
  END IF;

  SELECT kisi_id INTO v_kisi_id FROM kullanicilar WHERE id = p_actor_uid;
  IF v_kisi_id IS NULL THEN
    RAISE EXCEPTION 'KIMLIK_DOGRULANMADI: profil bulunamadı';
  END IF;

  INSERT INTO talepler (
    id, yapi_id, olusturan_kisi_id, baslik, aciklama, kategori, oncelik, durum
  ) VALUES (
    v_talep_id, p_yapi_id, v_kisi_id, 'Dayanak Belge / İtiraz Talebi',
    btrim(p_aciklama), 'istek', 'normal', 'acik'
  );

  RETURN jsonb_build_object('ok', TRUE, 'talepId', v_talep_id);
END;
$$;

REVOKE ALL ON FUNCTION app_sakin_bakiye_ozeti(TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_sakin_bakiye_ozeti(TEXT) TO service_role;

REVOKE ALL ON FUNCTION app_sakin_dayanak_talep_et(TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_sakin_dayanak_talep_et(TEXT, TEXT, TEXT) TO service_role;
