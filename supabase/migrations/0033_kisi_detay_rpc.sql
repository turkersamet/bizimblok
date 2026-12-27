-- =============================================================================
-- Bizim Blok — Kişi Detay ve Güncelleme RPC'leri
-- Kurallar: AGENTS.md P0 (RLS / Harici Yönetim izolasyonu / REVOKE+GRANT / Audit)
-- =============================================================================

CREATE OR REPLACE FUNCTION app_kisi_detay_getir(
  p_actor_uid TEXT,
  p_kisi_id TEXT,
  p_yapi_id TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_actor_kisi_id TEXT;
  v_is_self BOOLEAN := FALSE;
  v_kisi RECORD;
  v_roller JSONB := '[]'::JSONB;
  v_yetkili_yapi_sayisi INT := 0;
BEGIN
  IF p_actor_uid IS NULL OR btrim(p_actor_uid) = '' THEN
    RAISE EXCEPTION 'KIMLIK_DOGRULANMADI: oturum kimliği gerekli';
  END IF;

  SELECT kisi_id INTO v_actor_kisi_id FROM kullanicilar WHERE id = p_actor_uid;
  v_is_self := (v_actor_kisi_id IS NOT NULL AND v_actor_kisi_id = p_kisi_id);

  SELECT COUNT(*) INTO v_yetkili_yapi_sayisi
  FROM kisi_roller kr
  JOIN yapi_yetkileri yy
    ON yy.yapi_id = kr.yapi_id
   AND yy.auth_uid = p_actor_uid
   AND yy.yonetici_aktif_mi = TRUE
  WHERE kr.kisi_id = p_kisi_id
    AND (p_yapi_id IS NULL OR btrim(p_yapi_id) = '' OR kr.yapi_id = p_yapi_id);

  IF NOT v_is_self AND v_yetkili_yapi_sayisi = 0 AND NOT EXISTS (
    SELECT 1 FROM kisiler k
    JOIN yapi_yetkileri yy
      ON yy.yapi_id = k.yapi_id
     AND yy.auth_uid = p_actor_uid
     AND yy.yonetici_aktif_mi = TRUE
    WHERE k.id = p_kisi_id
      AND (p_yapi_id IS NULL OR btrim(p_yapi_id) = '' OR k.yapi_id = p_yapi_id)
  ) THEN
    RAISE EXCEPTION 'YETKI_YOK: bu kişinin detaylarını görüntüleme yetkiniz yok';
  END IF;

  SELECT * INTO v_kisi FROM kisiler WHERE id = p_kisi_id;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'KAYIT_BULUNAMADI: kişi kaydı bulunamadı';
  END IF;

  -- Roller yalnızca aktörün aktif yönetici olduğu yapılardan (veya kişinin kendisiyse kendi rolleri) döner.
  SELECT COALESCE(
    jsonb_agg(
      jsonb_build_object(
        'id', kr.id,
        'yapiId', kr.yapi_id,
        'yapiAdi', y.ad,
        'birimId', kr.birim_id,
        'birimTipi', kr.birim_tipi,
        'rolTipi', kr.rol_tipi,
        'gorevAlani', kr.gorev_alani,
        'kurulUyesiMi', kr.kurul_uyesi_mi,
        'aktifMi', kr.aktif_mi
      )
      ORDER BY kr.aktif_mi DESC, y.ad ASC, kr.rol_tipi ASC
    ),
    '[]'::JSONB
  ) INTO v_roller
  FROM kisi_roller kr
  JOIN yapilar y ON y.id = kr.yapi_id
  WHERE kr.kisi_id = p_kisi_id
    AND (
      v_is_self
      OR EXISTS (
        SELECT 1 FROM yapi_yetkileri yy
        WHERE yy.yapi_id = kr.yapi_id
          AND yy.auth_uid = p_actor_uid
          AND yy.yonetici_aktif_mi = TRUE
      )
    );

  RETURN jsonb_build_object(
    'ok', TRUE,
    'kisi', jsonb_build_object(
      'id', v_kisi.id,
      'tipi', v_kisi.tipi,
      'adi', v_kisi.adi,
      'resmiAdi', v_kisi.resmi_adi,
      'birincilIletisim', v_kisi.birincil_iletisim,
      'vergiDairesi', v_kisi.vergi_dairesi,
      'vergiNumarasi', v_kisi.vergi_numarasi,
      'aktifMi', v_kisi.aktif_mi,
      'ibanSayisi', jsonb_array_length(COALESCE(v_kisi.ibanlari, '[]'::JSONB)),
      'yapiId', v_kisi.yapi_id,
      'olusturulmaTarihi', v_kisi.olusturulma_tarihi
    ),
    'roller', v_roller,
    'duzenleyebilirMi', (v_is_self OR v_yetkili_yapi_sayisi > 0 OR EXISTS (
      SELECT 1 FROM kisiler k
      JOIN yapi_yetkileri yy
        ON yy.yapi_id = k.yapi_id
       AND yy.auth_uid = p_actor_uid
       AND yy.yonetici_aktif_mi = TRUE
      WHERE k.id = p_kisi_id
    ))
  );
END;
$$;

CREATE OR REPLACE FUNCTION app_kisi_guncelle(
  p_actor_uid TEXT,
  p_kisi_id TEXT,
  p_adi TEXT,
  p_birincil_iletisim TEXT DEFAULT NULL,
  p_vergi_dairesi TEXT DEFAULT NULL,
  p_vergi_numarasi TEXT DEFAULT NULL,
  p_aktif_mi BOOLEAN DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_actor_kisi_id TEXT;
  v_is_self BOOLEAN := FALSE;
  v_kisi RECORD;
  v_yeni_ad TEXT := btrim(COALESCE(p_adi, ''));
  v_yapi_id TEXT;
  v_vkn TEXT := NULLIF(btrim(COALESCE(p_vergi_numarasi, '')), '');
  v_vd TEXT := NULLIF(btrim(COALESCE(p_vergi_dairesi, '')), '');
  v_iletisim TEXT := NULLIF(btrim(COALESCE(p_birincil_iletisim, '')), '');
BEGIN
  IF char_length(v_yeni_ad) < 2 THEN
    RAISE EXCEPTION 'DOSYA_GECERSIZ: kişi adı en az 2 karakter olmalıdır';
  END IF;

  IF v_vkn IS NOT NULL AND char_length(v_vkn) <> 10 THEN
    RAISE EXCEPTION 'DOSYA_GECERSIZ: vergi numarası 10 hane olmalıdır';
  END IF;

  SELECT kisi_id INTO v_actor_kisi_id FROM kullanicilar WHERE id = p_actor_uid;
  v_is_self := (v_actor_kisi_id IS NOT NULL AND v_actor_kisi_id = p_kisi_id);

  SELECT * INTO v_kisi FROM kisiler WHERE id = p_kisi_id FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'KAYIT_BULUNAMADI: kişi kaydı bulunamadı';
  END IF;

  SELECT kr.yapi_id INTO v_yapi_id
  FROM kisi_roller kr
  JOIN yapi_yetkileri yy
    ON yy.yapi_id = kr.yapi_id
   AND yy.auth_uid = p_actor_uid
   AND yy.yonetici_aktif_mi = TRUE
  WHERE kr.kisi_id = p_kisi_id
  LIMIT 1;

  IF v_yapi_id IS NULL AND v_kisi.yapi_id IS NOT NULL AND EXISTS (
    SELECT 1 FROM yapi_yetkileri yy
    WHERE yy.yapi_id = v_kisi.yapi_id
      AND yy.auth_uid = p_actor_uid
      AND yy.yonetici_aktif_mi = TRUE
  ) THEN
    v_yapi_id := v_kisi.yapi_id;
  END IF;

  IF NOT v_is_self AND v_yapi_id IS NULL THEN
    RAISE EXCEPTION 'YETKI_YOK: bu kişiyi güncelleme yetkiniz yok';
  END IF;

  UPDATE kisiler
    SET adi = v_yeni_ad,
        birincil_iletisim = COALESCE(v_iletisim, birincil_iletisim),
        vergi_dairesi = v_vd,
        vergi_numarasi = v_vkn,
        aktif_mi = COALESCE(p_aktif_mi, aktif_mi),
        arama_anahtarlari = ARRAY[app_turkce_ara_normalize(v_yeni_ad)],
        guncellenme_tarihi = NOW()
  WHERE id = p_kisi_id;

  INSERT INTO denetim_kayitlari (
    id, yapi_id, koleksiyon, dokuman_id, islem_tipi,
    yapan_kullanici_id, eski_ozet, yeni_ozet, kaynak_olusturulma_tarihi
  ) VALUES (
    'den_' || gen_random_uuid()::TEXT,
    v_yapi_id,
    'kisiler',
    p_kisi_id,
    'update',
    p_actor_uid,
    mask_sensitive_fields(jsonb_build_object('adi', v_kisi.adi, 'aktifMi', v_kisi.aktif_mi, 'iletisim', v_kisi.birincil_iletisim)),
    mask_sensitive_fields(jsonb_build_object('adi', v_yeni_ad, 'aktifMi', COALESCE(p_aktif_mi, v_kisi.aktif_mi), 'iletisim', COALESCE(v_iletisim, v_kisi.birincil_iletisim))),
    NOW()
  );

  RETURN jsonb_build_object('ok', TRUE, 'kisiId', p_kisi_id);
END;
$$;

REVOKE ALL ON FUNCTION app_kisi_detay_getir(TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION app_kisi_guncelle(TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, BOOLEAN) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_kisi_detay_getir(TEXT, TEXT, TEXT) TO service_role;
GRANT EXECUTE ON FUNCTION app_kisi_guncelle(TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, BOOLEAN) TO service_role;
