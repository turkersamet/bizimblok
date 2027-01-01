-- =============================================================================
-- Bizim Blok — Grup 2 (2.1 & 2.15): Ortak Alan/Demirbaş Envanteri,
--              Daire Birleştirme Planı & Yaklaşan Zamanlar Takvimi
-- Kaynak: docs/09-use-cases.md §2.1, §2.15
-- =============================================================================

CREATE OR REPLACE FUNCTION app_demirbas_kaydet(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_alan_adi TEXT,
  p_ad TEXT,
  p_marka_model TEXT DEFAULT NULL,
  p_seri_no TEXT DEFAULT NULL,
  p_garanti_bitis TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_id TEXT := 'dmb_' || gen_random_uuid()::TEXT;
  v_yeni JSONB;
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM yapi_yetkileri y
    WHERE y.auth_uid = p_actor_uid AND y.yapi_id = p_yapi_id AND y.yonetici_aktif_mi = TRUE
  ) THEN
    RAISE EXCEPTION 'YETKI_YOK: demirbaş ekleme yetkiniz yok';
  END IF;

  v_yeni := jsonb_build_object(
    'id', v_id,
    'alanAdi', btrim(COALESCE(p_alan_adi, 'Ortak Alan')),
    'ad', btrim(COALESCE(p_ad, '')),
    'markaModel', NULLIF(btrim(COALESCE(p_marka_model, '')), ''),
    'seriNo', NULLIF(btrim(COALESCE(p_seri_no, '')), ''),
    'garantiBitis', NULLIF(btrim(COALESCE(p_garanti_bitis, '')), ''),
    'eklendi', NOW()
  );

  UPDATE yapilar
    SET ayarlar = jsonb_set(
      COALESCE(ayarlar, '{}'::JSONB),
      '{demirbaslar}',
      COALESCE(ayarlar -> 'demirbaslar', '[]'::JSONB) || jsonb_build_array(v_yeni),
      TRUE
    ),
    guncellenme_tarihi = NOW()
  WHERE id = p_yapi_id;

  RETURN jsonb_build_object('ok', TRUE, 'item', v_yeni);
END;
$$;

CREATE OR REPLACE FUNCTION app_demirbas_listele(
  p_actor_uid TEXT,
  p_yapi_id TEXT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_items JSONB := '[]'::JSONB;
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM yapi_yetkileri y
    WHERE y.auth_uid = p_actor_uid AND y.yapi_id = p_yapi_id
  ) THEN
    RAISE EXCEPTION 'YETKI_YOK: demirbaş listesini görüntüleme yetkiniz yok';
  END IF;

  SELECT COALESCE(ayarlar -> 'demirbaslar', '[]'::JSONB)
    INTO v_items
  FROM yapilar
  WHERE id = p_yapi_id;

  RETURN jsonb_build_object('ok', TRUE, 'items', v_items);
END;
$$;

CREATE OR REPLACE FUNCTION app_bolum_birlestir_plan(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_kaynak_bolum_id TEXT,
  p_hedef_bolum_id TEXT,
  p_not TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_log_id TEXT := 'dnt_' || gen_random_uuid()::TEXT;
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM yapi_yetkileri y
    WHERE y.auth_uid = p_actor_uid AND y.yapi_id = p_yapi_id AND y.yonetici_aktif_mi = TRUE
  ) THEN
    RAISE EXCEPTION 'YETKI_YOK: bölüm yapısı güncelleme yetkiniz yok';
  END IF;

  INSERT INTO denetim_kayitlari (
    id, yapi_id, koleksiyon, dokuman_id, islem_tipi, yapan_kullanici_id, yeni_ozet
  ) VALUES (
    v_log_id, p_yapi_id, 'bolumler', p_hedef_bolum_id, 'update', p_actor_uid,
    jsonb_build_object(
      'tip', 'bolumBirlestirBol',
      'kaynakBolumId', p_kaynak_bolum_id,
      'hedefBolumId', p_hedef_bolum_id,
      'not', NULLIF(btrim(COALESCE(p_not, '')), ''),
      'muhasebeIziKorunduMu', TRUE
    )
  );

  RETURN jsonb_build_object('ok', TRUE, 'kayitId', v_log_id);
END;
$$;

CREATE OR REPLACE FUNCTION app_yaklasan_zamanlar_getir(
  p_actor_uid TEXT,
  p_yapi_id TEXT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_yapi RECORD;
  v_bugun DATE := (NOW() AT TIME ZONE 'Europe/Istanbul')::DATE;
  v_kalan_proje INT := NULL;
  v_yaklasan_fatura INT := 0;
  v_gecmis_fatura INT := 0;
  v_aktif_sablon INT := 0;
  v_demirbas_sayisi INT := 0;
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM yapi_yetkileri y
    WHERE y.auth_uid = p_actor_uid AND y.yapi_id = p_yapi_id
  ) THEN
    RAISE EXCEPTION 'YETKI_YOK: takvim özetini görüntüleme yetkiniz yok';
  END IF;

  SELECT * INTO v_yapi FROM yapilar WHERE id = p_yapi_id;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'KAYIT_BULUNAMADI: yapı bulunamadı';
  END IF;

  IF v_yapi.aktif_proje_bitis_tarihi IS NOT NULL THEN
    v_kalan_proje := (v_yapi.aktif_proje_bitis_tarihi - v_bugun);
  END IF;

  SELECT count(*) INTO v_yaklasan_fatura
  FROM tahakkuklar
  WHERE yapi_id = p_yapi_id
    AND aktif_mi = TRUE
    AND son_odeme BETWEEN v_bugun AND (v_bugun + 30);

  SELECT count(*) INTO v_gecmis_fatura
  FROM tahakkuklar
  WHERE yapi_id = p_yapi_id
    AND aktif_mi = TRUE
    AND son_odeme < v_bugun;

  SELECT count(*) INTO v_aktif_sablon
  FROM periyodik_tahakkuk_sablonlari
  WHERE yapi_id = p_yapi_id AND aktif_mi = TRUE;

  v_demirbas_sayisi := jsonb_array_length(COALESCE(v_yapi.ayarlar -> 'demirbaslar', '[]'::JSONB));

  RETURN jsonb_build_object(
    'ok', TRUE,
    'projeBitisTarihi', v_yapi.aktif_proje_bitis_tarihi,
    'projeKalanGun', v_kalan_proje,
    'yaklasanOdeme30G', v_yaklasan_fatura,
    'vadesiGecenOdeme', v_gecmis_fatura,
    'aktifPeriyodikSablon', v_aktif_sablon,
    'demirbasSayisi', v_demirbas_sayisi
  );
END;
$$;

REVOKE ALL ON FUNCTION app_demirbas_kaydet(TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_demirbas_kaydet(TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, TEXT) TO service_role;

REVOKE ALL ON FUNCTION app_demirbas_listele(TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_demirbas_listele(TEXT, TEXT) TO service_role;

REVOKE ALL ON FUNCTION app_bolum_birlestir_plan(TEXT, TEXT, TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_bolum_birlestir_plan(TEXT, TEXT, TEXT, TEXT, TEXT) TO service_role;

REVOKE ALL ON FUNCTION app_yaklasan_zamanlar_getir(TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_yaklasan_zamanlar_getir(TEXT, TEXT) TO service_role;
