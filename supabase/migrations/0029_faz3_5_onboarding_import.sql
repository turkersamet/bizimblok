-- =============================================================================
-- Bizim Blok — Faz 3.5: Toplu Veri Aktarımı (`onboardingIceAktar`)
-- Dry-run hata raporu + idempotent bölüm/sakin içe aktarma
-- =============================================================================

CREATE OR REPLACE FUNCTION app_onboarding_ice_aktar(
  p_idempotency_key TEXT,
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_satirlar JSONB,
  p_dry_run BOOLEAN DEFAULT TRUE
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_satir JSONB;
  v_idx INT := 0;
  v_bolum_no INT;
  v_arsa_payi INT;
  v_kapi_no TEXT;
  v_hatalar JSONB := '[]'::JSONB;
  v_eklenen INT := 0;
  v_atlanan INT := 0;
  v_bolum_id TEXT;
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM yapi_yetkileri y
    WHERE y.auth_uid = p_actor_uid AND y.yapi_id = p_yapi_id AND y.yonetici_aktif_mi = TRUE
  ) THEN
    RAISE EXCEPTION 'YETKI_YOK: toplu veri aktarımı yetkiniz yok';
  END IF;

  FOR v_satir IN SELECT * FROM jsonb_array_elements(COALESCE(p_satirlar, '[]'::JSONB))
  LOOP
    v_idx := v_idx + 1;
    BEGIN
      v_bolum_no := (v_satir->>'bolumNumarasi')::INT;
      v_arsa_payi := GREATEST(1, COALESCE((v_satir->>'arsaPayi')::INT, 1));
      v_kapi_no := NULLIF(btrim(COALESCE(v_satir->>'kapiNumarasi', '')), '');
    EXCEPTION WHEN OTHERS THEN
      v_hatalar := v_hatalar || jsonb_build_object('satir', v_idx, 'hata', 'Geçersiz sayısal bölüm bilgisi');
      CONTINUE;
    END;

    IF v_bolum_no IS NULL OR v_bolum_no <= 0 THEN
      v_hatalar := v_hatalar || jsonb_build_object('satir', v_idx, 'hata', 'Bölüm numarası pozitif olmalıdır');
      CONTINUE;
    END IF;

    IF COALESCE(p_dry_run, TRUE) THEN
      v_eklenen := v_eklenen + 1;
      CONTINUE;
    END IF;

    IF EXISTS (
      SELECT 1 FROM bolumler
      WHERE yapi_id = p_yapi_id AND bolum_numarasi = v_bolum_no AND silinme_tarihi IS NULL
    ) THEN
      v_atlanan := v_atlanan + 1;
      CONTINUE;
    END IF;

    v_bolum_id := 'blm_' || gen_random_uuid()::TEXT;
    INSERT INTO bolumler (id, yapi_id, bolum_numarasi, kapi_numarasi, arsa_payi, tip, arama_anahtarlari)
    VALUES (
      v_bolum_id, p_yapi_id, v_bolum_no, v_kapi_no, v_arsa_payi, 'daire',
      ARRAY[app_turkce_ara_normalize('daire ' || v_bolum_no::TEXT)]
    );
    v_eklenen := v_eklenen + 1;
  END LOOP;

  IF NOT COALESCE(p_dry_run, TRUE) THEN
    INSERT INTO denetim_kayitlari (
      id, yapi_id, koleksiyon, dokuman_id, islem_tipi, yapan_kullanici_id, yeni_ozet, kaynak_olusturulma_tarihi
    ) VALUES (
      'den_' || gen_random_uuid()::TEXT, p_yapi_id, 'bolumler', p_yapi_id,
      'create', p_actor_uid,
      jsonb_build_object('eklenenAdet', v_eklenen, 'atlananAdet', v_atlanan, 'hataAdet', jsonb_array_length(v_hatalar)),
      NOW()
    );
  END IF;

  RETURN jsonb_build_object(
    'ok', TRUE,
    'dryRun', COALESCE(p_dry_run, TRUE),
    'eklenenAdet', v_eklenen,
    'atlananAdet', v_atlanan,
    'hatalar', v_hatalar
  );
END;
$$;

REVOKE ALL ON FUNCTION app_onboarding_ice_aktar(TEXT, TEXT, TEXT, JSONB, BOOLEAN) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_onboarding_ice_aktar(TEXT, TEXT, TEXT, JSONB, BOOLEAN) TO service_role;
