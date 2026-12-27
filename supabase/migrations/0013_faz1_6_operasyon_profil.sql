-- =============================================================================
-- Bizim Blok — Faz 1.6: Operasyon (Karar, Duyuru, Belge, Talep) & Profil RPC'leri
-- Kaynak: docs/03-database-schema.md, docs/04-rbac-security.md, docs/05-api-contracts.md
-- =============================================================================

-- 1) Kullanıcı Profil Güncelleme (varsayılan 'Yönetici' adını düzenlemek için)
CREATE OR REPLACE FUNCTION app_profil_guncelle(
  p_actor_uid TEXT,
  p_adi TEXT,
  p_birincil_iletisim TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_kisi_id TEXT;
  v_adi TEXT := btrim(COALESCE(p_adi, ''));
  v_iletisim TEXT := NULLIF(btrim(COALESCE(p_birincil_iletisim, '')), '');
BEGIN
  IF char_length(v_adi) < 2 THEN
    RAISE EXCEPTION 'DOSYA_GECERSIZ: ad soyad en az 2 karakter olmalıdır';
  END IF;

  SELECT kisi_id INTO v_kisi_id FROM kullanicilar WHERE id = p_actor_uid;
  IF v_kisi_id IS NULL THEN
    RAISE EXCEPTION 'KIMLIK_DOGRULANMADI: kullanıcı kişi kaydı bulunamadı';
  END IF;

  UPDATE kisiler
    SET adi = v_adi,
        birincil_iletisim = COALESCE(v_iletisim, birincil_iletisim),
        arama_anahtarlari = ARRAY[app_turkce_ara_normalize(v_adi)]
  WHERE id = v_kisi_id;

  RETURN jsonb_build_object('ok', TRUE, 'kisiId', v_kisi_id, 'adi', v_adi);
END;
$$;

-- 2) Karar Oluşturma
CREATE OR REPLACE FUNCTION app_karar_olustur(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_tur TEXT,
  p_karar_no TEXT,
  p_baslik TEXT,
  p_ozet TEXT,
  p_karar_tarihi DATE DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_id TEXT := 'kr_' || gen_random_uuid()::TEXT;
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM yapi_yetkileri y
    WHERE y.auth_uid = p_actor_uid AND y.yapi_id = p_yapi_id AND y.yonetici_aktif_mi = TRUE
  ) THEN
    RAISE EXCEPTION 'YETKI_YOK: karar ekleme yetkiniz yok';
  END IF;

  INSERT INTO kararlar (id, yapi_id, tur, karar_no, baslik, ozet, karar_tarihi)
  VALUES (
    v_id, p_yapi_id, p_tur, btrim(p_karar_no), btrim(p_baslik), btrim(p_ozet),
    COALESCE(p_karar_tarihi, (NOW() AT TIME ZONE 'Europe/Istanbul')::DATE)
  );

  INSERT INTO denetim_kayitlari (
    id, yapi_id, koleksiyon, dokuman_id, islem_tipi, yapan_kullanici_id, yeni_ozet, kaynak_olusturulma_tarihi
  ) VALUES (
    'den_' || gen_random_uuid()::TEXT, p_yapi_id, 'kararlar', v_id, 'create', p_actor_uid,
    mask_sensitive_fields(jsonb_build_object('id', v_id, 'yapiId', p_yapi_id, 'kararNo', p_karar_no)),
    NOW()
  );

  RETURN jsonb_build_object('ok', TRUE, 'kararId', v_id);
END;
$$;

-- 3) Duyuru Oluşturma
CREATE OR REPLACE FUNCTION app_duyuru_olustur(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_baslik TEXT,
  p_icerik TEXT,
  p_karar_id TEXT DEFAULT NULL,
  p_gecerlilik_bitisi TIMESTAMPTZ DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_id TEXT := 'dy_' || gen_random_uuid()::TEXT;
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM yapi_yetkileri y
    WHERE y.auth_uid = p_actor_uid AND y.yapi_id = p_yapi_id AND y.yonetici_aktif_mi = TRUE
  ) THEN
    RAISE EXCEPTION 'YETKI_YOK: duyuru yayınlama yetkiniz yok';
  END IF;

  INSERT INTO duyurular (
    id, yapi_id, baslik, icerik, karar_id, olusturan_kullanici_id, yayin_tarihi, gecerlilik_bitisi
  ) VALUES (
    v_id, p_yapi_id, btrim(p_baslik), btrim(p_icerik),
    NULLIF(btrim(COALESCE(p_karar_id, '')), ''),
    p_actor_uid, NOW(), p_gecerlilik_bitisi
  );

  INSERT INTO denetim_kayitlari (
    id, yapi_id, koleksiyon, dokuman_id, islem_tipi, yapan_kullanici_id, yeni_ozet, kaynak_olusturulma_tarihi
  ) VALUES (
    'den_' || gen_random_uuid()::TEXT, p_yapi_id, 'duyurular', v_id, 'create', p_actor_uid,
    mask_sensitive_fields(jsonb_build_object('id', v_id, 'yapiId', p_yapi_id)),
    NOW()
  );

  RETURN jsonb_build_object('ok', TRUE, 'duyuruId', v_id);
END;
$$;

-- 4) Belge Oluşturma
CREATE OR REPLACE FUNCTION app_belge_olustur(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_tur TEXT,
  p_baslik TEXT,
  p_dosya_path TEXT,
  p_aciklama TEXT DEFAULT NULL,
  p_son_gecerlilik_tarihi DATE DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_id TEXT := 'blg_' || gen_random_uuid()::TEXT;
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM yapi_yetkileri y
    WHERE y.auth_uid = p_actor_uid AND y.yapi_id = p_yapi_id AND y.yonetici_aktif_mi = TRUE
  ) THEN
    RAISE EXCEPTION 'YETKI_YOK: belge ekleme yetkiniz yok';
  END IF;

  INSERT INTO belgeler (id, yapi_id, tur, baslik, aciklama, dosya_path, son_gecerlilik_tarihi)
  VALUES (
    v_id, p_yapi_id, p_tur, btrim(p_baslik),
    NULLIF(btrim(COALESCE(p_aciklama, '')), ''),
    btrim(p_dosya_path), p_son_gecerlilik_tarihi
  );

  INSERT INTO denetim_kayitlari (
    id, yapi_id, koleksiyon, dokuman_id, islem_tipi, yapan_kullanici_id, yeni_ozet, kaynak_olusturulma_tarihi
  ) VALUES (
    'den_' || gen_random_uuid()::TEXT, p_yapi_id, 'belgeler', v_id, 'create', p_actor_uid,
    mask_sensitive_fields(jsonb_build_object('id', v_id, 'yapiId', p_yapi_id)),
    NOW()
  );

  RETURN jsonb_build_object('ok', TRUE, 'belgeId', v_id);
END;
$$;

-- 5) Talep Oluşturma
CREATE OR REPLACE FUNCTION app_talep_olustur(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_baslik TEXT,
  p_aciklama TEXT,
  p_kategori TEXT DEFAULT 'ariza',
  p_oncelik TEXT DEFAULT 'normal',
  p_bolum_id TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_id TEXT := 'tlp_' || gen_random_uuid()::TEXT;
  v_kisi_id TEXT;
BEGIN
  SELECT kisi_id INTO v_kisi_id FROM kullanicilar WHERE id = p_actor_uid;
  IF v_kisi_id IS NULL THEN
    RAISE EXCEPTION 'KIMLIK_DOGRULANMADI: kullanıcı kişi kaydı bulunamadı';
  END IF;

  INSERT INTO talepler (
    id, yapi_id, bolum_id, olusturan_kisi_id, baslik, aciklama, kategori, oncelik, durum
  ) VALUES (
    v_id, p_yapi_id, NULLIF(btrim(COALESCE(p_bolum_id, '')), ''), v_kisi_id,
    btrim(p_baslik), btrim(p_aciklama), p_kategori, p_oncelik, 'acik'
  );

  RETURN jsonb_build_object('ok', TRUE, 'talepId', v_id, 'durum', 'acik');
END;
$$;

-- 6) Talep Durum Güncelleme
CREATE OR REPLACE FUNCTION app_talep_durum_guncelle(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_talep_id TEXT,
  p_durum TEXT,
  p_yanit_metni TEXT DEFAULT NULL,
  p_mazeret_notu TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_t RECORD;
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM yapi_yetkileri y
    WHERE y.auth_uid = p_actor_uid AND y.yapi_id = p_yapi_id AND y.yonetici_aktif_mi = TRUE
  ) THEN
    RAISE EXCEPTION 'YETKI_YOK: talep durumu güncelleme yetkiniz yok';
  END IF;

  SELECT * INTO v_t FROM talepler WHERE id = p_talep_id AND yapi_id = p_yapi_id FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'KAYIT_BULUNAMADI: talep bulunamadı';
  END IF;

  UPDATE talepler
    SET durum = p_durum,
        yanit_metni = COALESCE(NULLIF(btrim(COALESCE(p_yanit_metni, '')), ''), yanit_metni),
        yanit_tarihi = CASE WHEN NULLIF(btrim(COALESCE(p_yanit_metni, '')), '') IS NOT NULL THEN NOW() ELSE yanit_tarihi END,
        mazeret_notu = COALESCE(NULLIF(btrim(COALESCE(p_mazeret_notu, '')), ''), mazeret_notu)
  WHERE id = v_t.id;

  INSERT INTO denetim_kayitlari (
    id, yapi_id, koleksiyon, dokuman_id, islem_tipi, yapan_kullanici_id, yeni_ozet, kaynak_olusturulma_tarihi
  ) VALUES (
    'den_' || gen_random_uuid()::TEXT, p_yapi_id, 'talepler', v_t.id, 'update', p_actor_uid,
    mask_sensitive_fields(jsonb_build_object('id', v_t.id, 'yapiId', p_yapi_id, 'durum', p_durum)),
    v_t.olusturulma_tarihi
  );

  RETURN jsonb_build_object('ok', TRUE, 'talepId', v_t.id, 'durum', p_durum);
END;
$$;

REVOKE ALL ON FUNCTION app_profil_guncelle(TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION app_karar_olustur(TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, DATE) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION app_duyuru_olustur(TEXT, TEXT, TEXT, TEXT, TEXT, TIMESTAMPTZ) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION app_belge_olustur(TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, DATE) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION app_talep_olustur(TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION app_talep_durum_guncelle(TEXT, TEXT, TEXT, TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;

GRANT EXECUTE ON FUNCTION app_profil_guncelle(TEXT, TEXT, TEXT) TO service_role;
GRANT EXECUTE ON FUNCTION app_karar_olustur(TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, DATE) TO service_role;
GRANT EXECUTE ON FUNCTION app_duyuru_olustur(TEXT, TEXT, TEXT, TEXT, TEXT, TIMESTAMPTZ) TO service_role;
GRANT EXECUTE ON FUNCTION app_belge_olustur(TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, DATE) TO service_role;
GRANT EXECUTE ON FUNCTION app_talep_olustur(TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, TEXT) TO service_role;
GRANT EXECUTE ON FUNCTION app_talep_durum_guncelle(TEXT, TEXT, TEXT, TEXT, TEXT, TEXT) TO service_role;
