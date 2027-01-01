-- =============================================================================
-- Bizim Blok — Grup 1 Tamamlama: Kalıcı Tema Tercihi & Telefon Güncelleme RPC
-- Kaynak: docs/09-use-cases.md §1
-- =============================================================================

CREATE OR REPLACE FUNCTION app_tema_tercihi_kaydet(
  p_actor_uid TEXT,
  p_tema TEXT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_tema TEXT := CASE
    WHEN p_tema IN ('system', 'light', 'dark') THEN p_tema
    ELSE 'system'
  END;
BEGIN
  IF p_actor_uid IS NULL OR btrim(p_actor_uid) = '' THEN
    RAISE EXCEPTION 'KIMLIK_DOGRULANMADI: oturum kimliği gerekli';
  END IF;

  UPDATE kullanicilar
    SET tercihler = COALESCE(tercihler, '{}'::JSONB) || jsonb_build_object('temaTercihi', v_tema),
        guncellenme_tarihi = NOW()
  WHERE id = p_actor_uid;

  RETURN jsonb_build_object('ok', TRUE, 'temaTercihi', v_tema);
END;
$$;

CREATE OR REPLACE FUNCTION app_tema_tercihi_getir(
  p_actor_uid TEXT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_tema TEXT;
BEGIN
  SELECT COALESCE(tercihler ->> 'temaTercihi', 'system')
    INTO v_tema
  FROM kullanicilar
  WHERE id = p_actor_uid;

  RETURN jsonb_build_object('ok', TRUE, 'temaTercihi', COALESCE(v_tema, 'system'));
END;
$$;

CREATE OR REPLACE FUNCTION app_telefon_degistir(
  p_actor_uid TEXT,
  p_yeni_telefon_e164 TEXT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_kisi_id TEXT;
  v_tel TEXT := regexp_replace(btrim(COALESCE(p_yeni_telefon_e164, '')), '\s+', '', 'g');
  v_eski TEXT;
BEGIN
  IF p_actor_uid IS NULL OR btrim(p_actor_uid) = '' THEN
    RAISE EXCEPTION 'KIMLIK_DOGRULANMADI: oturum kimliği gerekli';
  END IF;
  IF v_tel !~ '^\+[1-9][0-9]{7,14}$' THEN
    RAISE EXCEPTION 'DOSYA_GECERSIZ: geçerli bir uluslararası telefon numarası (+90...) girin';
  END IF;

  SELECT u.kisi_id, k.birincil_iletisim
    INTO v_kisi_id, v_eski
  FROM kullanicilar u
  JOIN kisiler k ON k.id = u.kisi_id
  WHERE u.id = p_actor_uid;

  IF v_kisi_id IS NULL THEN
    RAISE EXCEPTION 'KAYIT_BULUNAMADI: kullanıcı profili bulunamadı';
  END IF;

  UPDATE kisiler
    SET birincil_iletisim = v_tel,
        guncellenme_tarihi = NOW()
  WHERE id = v_kisi_id;

  INSERT INTO denetim_kayitlari (
    id, yapi_id, koleksiyon, dokuman_id, islem_tipi, yapan_kullanici_id, eski_ozet, yeni_ozet
  ) VALUES (
    'dnt_' || gen_random_uuid()::TEXT, NULL, 'kisiler', v_kisi_id, 'update', p_actor_uid,
    mask_sensitive_fields(jsonb_build_object('telefon', v_eski)),
    mask_sensitive_fields(jsonb_build_object('telefon', v_tel, 'tip', 'telefonDegistir'))
  );

  RETURN jsonb_build_object('ok', TRUE, 'birincilIletisim', v_tel);
END;
$$;

REVOKE ALL ON FUNCTION app_tema_tercihi_kaydet(TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_tema_tercihi_kaydet(TEXT, TEXT) TO service_role;

REVOKE ALL ON FUNCTION app_tema_tercihi_getir(TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_tema_tercihi_getir(TEXT) TO service_role;

REVOKE ALL ON FUNCTION app_telefon_degistir(TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_telefon_degistir(TEXT, TEXT) TO service_role;
