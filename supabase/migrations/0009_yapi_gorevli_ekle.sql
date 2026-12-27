-- =============================================================================
-- Bizim Blok — Yapı / Blok Düzeyinde Temsilci, Denetçi, Yönetici, Personel,
-- Tedarikçi ve Avukat Ekleme RPC
-- =============================================================================

CREATE OR REPLACE FUNCTION app_yapi_gorevli_ekle(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_adi TEXT,
  p_rol_tipi TEXT,
  p_gorev_alani TEXT DEFAULT NULL,
  p_birincil_iletisim TEXT DEFAULT NULL,
  p_tckn TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_yapi RECORD;
  v_adi TEXT := btrim(COALESCE(p_adi, ''));
  v_iletisim TEXT := NULLIF(btrim(COALESCE(p_birincil_iletisim, '')), '');
  v_tckn TEXT := NULLIF(btrim(COALESCE(p_tckn, '')), '');
  v_kisi_id TEXT := 'kisi_' || gen_random_uuid()::TEXT;
  v_rol_id TEXT := 'rol_' || gen_random_uuid()::TEXT;
  v_birim_tipi TEXT;
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM yapi_yetkileri y
    WHERE y.auth_uid = p_actor_uid AND y.yapi_id = p_yapi_id AND y.yonetici_aktif_mi = TRUE
  ) THEN
    RAISE EXCEPTION 'YETKI_YOK: görevli/kurul ekleme yetkiniz yok';
  END IF;

  SELECT id, tip, tur INTO v_yapi FROM yapilar WHERE id = p_yapi_id AND silinme_tarihi IS NULL;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'KAYIT_BULUNAMADI: yapı veya blok bulunamadı';
  END IF;

  IF char_length(v_adi) < 2 THEN
    RAISE EXCEPTION 'DOSYA_GECERSIZ: ad soyad en az 2 karakter olmalıdır';
  END IF;

  IF p_rol_tipi NOT IN ('yonetici', 'denetci', 'temsilci', 'personel', 'tedarikci', 'avukat') THEN
    RAISE EXCEPTION 'DOSYA_GECERSIZ: geçersiz rol tipi';
  END IF;

  IF p_rol_tipi = 'temsilci' AND v_yapi.tur <> 'blok' THEN
    RAISE EXCEPTION 'DOSYA_GECERSIZ: temsilci rolü yalnızca blok türünde yapılara atanabilir';
  END IF;

  IF p_rol_tipi = 'personel' AND COALESCE(p_gorev_alani, '') NOT IN ('guvenlik', 'teknik', 'temizlik', 'danisma') THEN
    RAISE EXCEPTION 'DOSYA_GECERSIZ: personel için görev alanı seçilmelidir';
  END IF;

  IF v_tckn IS NOT NULL AND v_tckn !~ '^\d{11}$' THEN
    RAISE EXCEPTION 'DOSYA_GECERSIZ: TCKN 11 haneli rakam olmalıdır';
  END IF;

  v_birim_tipi := CASE
    WHEN v_yapi.tip = 'toplu' THEN 'topluYapi'
    WHEN v_yapi.tur = 'blok' THEN 'blok'
    ELSE 'anaYapi'
  END;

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
    id, kisi_id, yapi_id, birim_id, birim_tipi, rol_tipi, gorev_alani, aktif_mi, baslangic_tarihi
  ) VALUES (
    v_rol_id, v_kisi_id, p_yapi_id, p_yapi_id, v_birim_tipi, p_rol_tipi,
    CASE WHEN p_rol_tipi = 'personel' THEN p_gorev_alani ELSE NULL END,
    TRUE, NOW()
  );

  UPDATE yapilar
    SET temsilci_idleri = CASE
          WHEN p_rol_tipi = 'temsilci' THEN array_append(temsilci_idleri, v_kisi_id)
          ELSE temsilci_idleri
        END,
        denetci_idleri = CASE
          WHEN p_rol_tipi = 'denetci' THEN array_append(denetci_idleri, v_kisi_id)
          ELSE denetci_idleri
        END,
        gorevli_idleri = CASE
          WHEN p_rol_tipi IN ('personel', 'tedarikci', 'avukat') THEN array_append(gorevli_idleri, v_kisi_id)
          ELSE gorevli_idleri
        END,
        guncellenme_tarihi = NOW()
  WHERE id = p_yapi_id;

  INSERT INTO denetim_kayitlari (
    id, yapi_id, koleksiyon, dokuman_id, islem_tipi, yapan_kullanici_id, yeni_ozet, kaynak_olusturulma_tarihi
  ) VALUES (
    'den_' || gen_random_uuid()::TEXT,
    p_yapi_id,
    'kisi_roller',
    v_rol_id,
    'roleChange',
    p_actor_uid,
    mask_sensitive_fields(jsonb_build_object(
      'yapiId', p_yapi_id,
      'islemTipi', 'yapiGorevliEkle',
      'tckn', v_tckn,
      'telefon', v_iletisim
    )),
    NOW()
  );

  RETURN jsonb_build_object('ok', TRUE, 'kisiId', v_kisi_id, 'rolId', v_rol_id);
END;
$$;

REVOKE ALL ON FUNCTION app_yapi_gorevli_ekle(TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_yapi_gorevli_ekle(TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, TEXT) TO service_role;
