-- =============================================================================
-- Bizim Blok — Faz 4.4: Çoklu Firma SaaS (`/org/:orgId/*` & `/sistem/organizasyonlar`)
-- =============================================================================

CREATE OR REPLACE FUNCTION app_organizasyon_olustur(
  p_actor_uid TEXT,
  p_ad TEXT,
  p_vergi_dairesi TEXT,
  p_vergi_numarasi TEXT,
  p_paket_kodu TEXT DEFAULT 'standart',
  p_max_yapi_sayisi INT DEFAULT 10,
  p_max_bolum_sayisi INT DEFAULT 500
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_id TEXT := 'org_' || gen_random_uuid()::TEXT;
  v_vkn TEXT := regexp_replace(COALESCE(p_vergi_numarasi, ''), '[^0-9]', '', 'g');
BEGIN
  IF char_length(v_vkn) <> 10 THEN
    RAISE EXCEPTION 'DOSYA_GECERSIZ: vergi numarası 10 haneli olmalıdır';
  END IF;

  INSERT INTO organizasyonlar (
    id, ad, vergi_dairesi, vergi_numarasi, paket_kodu,
    max_yapi_sayisi, max_bolum_sayisi, abonelik_bitis_tarihi, aktif_mi
  ) VALUES (
    v_id, btrim(p_ad), btrim(p_vergi_dairesi), v_vkn,
    COALESCE(NULLIF(btrim(p_paket_kodu), ''), 'standart'),
    GREATEST(1, COALESCE(p_max_yapi_sayisi, 10)),
    GREATEST(1, COALESCE(p_max_bolum_sayisi, 500)),
    NOW() + INTERVAL '1 year',
    TRUE
  );

  INSERT INTO organizasyon_yetkileri (auth_uid, organizasyon_id, aktif_roller)
  VALUES (p_actor_uid, v_id, ARRAY['organizasyonYoneticisi'])
  ON CONFLICT (auth_uid, organizasyon_id) DO NOTHING;

  INSERT INTO denetim_kayitlari (
    id, yapi_id, koleksiyon, dokuman_id, islem_tipi, yapan_kullanici_id, yeni_ozet, kaynak_olusturulma_tarihi
  ) VALUES (
    'den_' || gen_random_uuid()::TEXT, NULL, 'organizasyonlar', v_id,
    'create', p_actor_uid,
    jsonb_build_object('id', v_id, 'paketKodu', p_paket_kodu),
    NOW()
  );

  RETURN jsonb_build_object('ok', TRUE, 'organizasyonId', v_id);
END;
$$;

CREATE OR REPLACE FUNCTION app_abonelik_uzat(
  p_actor_uid TEXT,
  p_organizasyon_id TEXT,
  p_gun_sayisi INT DEFAULT 365
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_yeni_bitis TIMESTAMPTZ;
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM organizasyon_yetkileri
    WHERE auth_uid = p_actor_uid AND organizasyon_id = p_organizasyon_id
  ) AND NOT app_is_sistem_yoneticisi() THEN
    RAISE EXCEPTION 'YETKI_YOK: abonelik uzatma yetkiniz yok';
  END IF;

  UPDATE organizasyonlar
    SET abonelik_bitis_tarihi = GREATEST(abonelik_bitis_tarihi, NOW()) + make_interval(days => GREATEST(1, COALESCE(p_gun_sayisi, 365))),
        guncellenme_tarihi = NOW()
  WHERE id = p_organizasyon_id
  RETURNING abonelik_bitis_tarihi INTO v_yeni_bitis;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'KAYIT_BULUNAMADI: organizasyon bulunamadı';
  END IF;

  RETURN jsonb_build_object('ok', TRUE, 'organizasyonId', p_organizasyon_id, 'yeniBitisTarihi', v_yeni_bitis);
END;
$$;

REVOKE ALL ON FUNCTION app_organizasyon_olustur(TEXT, TEXT, TEXT, TEXT, TEXT, INT, INT) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION app_abonelik_uzat(TEXT, TEXT, INT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_organizasyon_olustur(TEXT, TEXT, TEXT, TEXT, TEXT, INT, INT) TO service_role;
GRANT EXECUTE ON FUNCTION app_abonelik_uzat(TEXT, TEXT, INT) TO service_role;
