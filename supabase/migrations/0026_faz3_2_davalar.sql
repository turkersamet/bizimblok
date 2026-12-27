-- =============================================================================
-- Bizim Blok — Faz 3.2: Dava, İcra & Avukat Portalı
-- Kaynak: docs/04-rbac-security.md, docs/05-api-contracts.md, docs/08-mvp-roadmap.md
-- =============================================================================

-- 1) Dava Aç & Tahakkuk Bağla
CREATE OR REPLACE FUNCTION app_dava_ac_ve_tahakkuk_bagla(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_bagli_tahakkuk_idleri TEXT[],
  p_dosya_no TEXT DEFAULT NULL,
  p_mahkeme_adi TEXT DEFAULT NULL,
  p_bolum_id TEXT DEFAULT NULL,
  p_avukat_kisi_id TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_id TEXT := 'dv_' || gen_random_uuid()::TEXT;
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM yapi_yetkileri y
    WHERE y.auth_uid = p_actor_uid AND y.yapi_id = p_yapi_id AND y.yonetici_aktif_mi = TRUE
  ) THEN
    RAISE EXCEPTION 'YETKI_YOK: dava açma yetkiniz yok';
  END IF;

  INSERT INTO davalar (
    id, yapi_id, bolum_id, bagli_tahakkuk_idleri,
    dosya_no, mahkeme_adi, avukat_kisi_id, durum
  ) VALUES (
    v_id, p_yapi_id, NULLIF(btrim(COALESCE(p_bolum_id, '')), ''),
    COALESCE(p_bagli_tahakkuk_idleri, '{}'::TEXT[]),
    NULLIF(btrim(COALESCE(p_dosya_no, '')), ''),
    NULLIF(btrim(COALESCE(p_mahkeme_adi, '')), ''),
    NULLIF(btrim(COALESCE(p_avukat_kisi_id, '')), ''),
    'hazirlik'
  );

  INSERT INTO denetim_kayitlari (
    id, yapi_id, koleksiyon, dokuman_id, islem_tipi, yapan_kullanici_id, yeni_ozet, kaynak_olusturulma_tarihi
  ) VALUES (
    'den_' || gen_random_uuid()::TEXT, p_yapi_id, 'davalar', v_id,
    'create', p_actor_uid,
    jsonb_build_object('id', v_id, 'durum', 'hazirlik'),
    NOW()
  );

  RETURN jsonb_build_object('ok', TRUE, 'davaId', v_id, 'durum', 'hazirlik');
END;
$$;

-- 2) Dava Durum Güncelle / Kapat
CREATE OR REPLACE FUNCTION app_dava_durum_guncelle(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_dava_id TEXT,
  p_durum TEXT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_d RECORD;
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM yapi_yetkileri y
    WHERE y.auth_uid = p_actor_uid AND y.yapi_id = p_yapi_id AND y.yonetici_aktif_mi = TRUE
  ) THEN
    RAISE EXCEPTION 'YETKI_YOK: dava durumu güncelleme yetkiniz yok';
  END IF;

  SELECT * INTO v_d FROM davalar WHERE id = p_dava_id AND yapi_id = p_yapi_id FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'KAYIT_BULUNAMADI: dava kaydı bulunamadı';
  END IF;

  UPDATE davalar SET durum = p_durum WHERE id = v_d.id;

  -- Terminal kapanışta bağlı tahakkukların yasal takip faizi durdurulur
  IF p_durum IN ('reddedildi', 'feragat', 'sulh', 'tahsilEdildi') AND array_length(v_d.bagli_tahakkuk_idleri, 1) > 0 THEN
    UPDATE tahakkuklar
      SET faiz_durduruldu_mu = TRUE
    WHERE yapi_id = p_yapi_id AND id = ANY(v_d.bagli_tahakkuk_idleri);
  END IF;

  INSERT INTO denetim_kayitlari (
    id, yapi_id, koleksiyon, dokuman_id, islem_tipi, yapan_kullanici_id, yeni_ozet, kaynak_olusturulma_tarihi
  ) VALUES (
    'den_' || gen_random_uuid()::TEXT, p_yapi_id, 'davalar', v_d.id,
    'update', p_actor_uid,
    jsonb_build_object('id', v_d.id, 'durum', p_durum),
    NOW()
  );

  RETURN jsonb_build_object('ok', TRUE, 'davaId', v_d.id, 'durum', p_durum);
END;
$$;

REVOKE ALL ON FUNCTION app_dava_ac_ve_tahakkuk_bagla(TEXT, TEXT, TEXT[], TEXT, TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION app_dava_durum_guncelle(TEXT, TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_dava_ac_ve_tahakkuk_bagla(TEXT, TEXT, TEXT[], TEXT, TEXT, TEXT, TEXT) TO service_role;
GRANT EXECUTE ON FUNCTION app_dava_durum_guncelle(TEXT, TEXT, TEXT, TEXT) TO service_role;
