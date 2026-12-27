-- =============================================================================
-- Bizim Blok — Bölüme Sakin / Malik / Kiracı Ekleme & Listeleme RPC
-- =============================================================================

CREATE OR REPLACE FUNCTION app_bolum_sakin_ekle(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_bolum_id TEXT,
  p_adi TEXT,
  p_rol_tipi TEXT,
  p_birincil_iletisim TEXT DEFAULT NULL,
  p_tckn TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_adi TEXT := btrim(COALESCE(p_adi, ''));
  v_iletisim TEXT := NULLIF(btrim(COALESCE(p_birincil_iletisim, '')), '');
  v_tckn TEXT := NULLIF(btrim(COALESCE(p_tckn, '')), '');
  v_kisi_id TEXT := 'kisi_' || gen_random_uuid()::TEXT;
  v_rol_id TEXT := 'rol_' || gen_random_uuid()::TEXT;
  v_json_entry JSONB;
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM yapi_yetkileri y
    WHERE y.auth_uid = p_actor_uid AND y.yapi_id = p_yapi_id AND y.yonetici_aktif_mi = TRUE
  ) THEN
    RAISE EXCEPTION 'YETKI_YOK: sakin ekleme yetkiniz yok';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM bolumler b
    WHERE b.id = p_bolum_id AND b.yapi_id = p_yapi_id AND b.silinme_tarihi IS NULL
  ) THEN
    RAISE EXCEPTION 'KAYIT_BULUNAMADI: bölüm bulunamadı';
  END IF;

  IF char_length(v_adi) < 2 THEN
    RAISE EXCEPTION 'DOSYA_GECERSIZ: ad soyad en az 2 karakter olmalıdır';
  END IF;

  IF p_rol_tipi NOT IN ('malik', 'kiraci', 'sakin') THEN
    RAISE EXCEPTION 'DOSYA_GECERSIZ: rol tipi malik, kiraci veya sakin olmalıdır';
  END IF;

  IF v_tckn IS NOT NULL AND v_tckn !~ '^\d{11}$' THEN
    RAISE EXCEPTION 'DOSYA_GECERSIZ: TCKN 11 haneli rakam olmalıdır';
  END IF;

  INSERT INTO kisiler (
    id, tipi, adi, birincil_iletisim, yapi_id, yetkili_yapi_idleri, arama_anahtarlari
  ) VALUES (
    v_kisi_id, 'gercek', v_adi, v_iletisim, p_yapi_id, ARRAY[p_yapi_id],
    app_turkce_ara_normalize(v_adi)
  );

  IF v_tckn IS NOT NULL THEN
    INSERT INTO kisi_hassas_veriler (kisi_id, kimlik_no)
    VALUES (v_kisi_id, v_tckn);
  END IF;

  INSERT INTO kisi_roller (
    id, kisi_id, yapi_id, birim_id, birim_tipi, rol_tipi, aktif_mi, baslangic_tarihi
  ) VALUES (
    v_rol_id, v_kisi_id, p_yapi_id, p_bolum_id, 'bolum', p_rol_tipi, TRUE, NOW()
  );

  v_json_entry := jsonb_build_object(
    'kisi_id', v_kisi_id,
    'adi', v_adi,
    'rol_tipi', p_rol_tipi
  );

  UPDATE bolumler
    SET aktif_malikler = CASE
          WHEN p_rol_tipi = 'malik' THEN aktif_malikler || jsonb_build_array(v_json_entry)
          ELSE aktif_malikler
        END,
        aktif_kiracilar = CASE
          WHEN p_rol_tipi = 'kiraci' THEN aktif_kiracilar || jsonb_build_array(v_json_entry)
          ELSE aktif_kiracilar
        END,
        aktif_hane_halki = CASE
          WHEN p_rol_tipi = 'sakin' THEN aktif_hane_halki || jsonb_build_array(v_json_entry)
          ELSE aktif_hane_halki
        END,
        iletisim_kisisi_id = COALESCE(iletisim_kisisi_id, v_kisi_id),
        iletisim_kisi_adi = COALESCE(iletisim_kisi_adi, v_adi),
        doluluk_durumu = 'dolu',
        guncellenme_tarihi = NOW()
  WHERE id = p_bolum_id;

  INSERT INTO denetim_kayitlari (
    id, yapi_id, koleksiyon, dokuman_id, islem_tipi, yapan_kullanici_id, yeni_ozet, kaynak_olusturulma_tarihi
  ) VALUES (
    'den_' || gen_random_uuid()::TEXT,
    p_yapi_id,
    'bolumler',
    p_bolum_id,
    'update',
    p_actor_uid,
    mask_sensitive_fields(jsonb_build_object(
      'yapiId', p_yapi_id,
      'bolumId', p_bolum_id,
      'islemTipi', 'bolumSakinEkle',
      'tckn', v_tckn,
      'telefon', v_iletisim
    )),
    NOW()
  );

  RETURN jsonb_build_object('ok', TRUE, 'kisiId', v_kisi_id, 'rolId', v_rol_id);
END;
$$;

REVOKE ALL ON FUNCTION app_bolum_sakin_ekle(TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_bolum_sakin_ekle(TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, TEXT) TO service_role;
