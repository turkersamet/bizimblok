-- =============================================================================
-- Bizim Blok — Grup 3 Tam Kapsam: Temsilci Bildirimi, Oy, Delil Paketi,
--              Statü Geçişi ve Ortak Tesis Erişim Kuralı
-- Kaynak: docs/09-use-cases.md §3 (tüm uç senaryolar dahil)
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 1. Blok Temsilcisini / Yöneticisini Üst Site Temsilciler Kuruluna Bildir
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION app_harici_blok_temsilci_bildir(
  p_actor_uid TEXT,
  p_blok_id TEXT,
  p_temsilci_adi TEXT,
  p_karar_no TEXT DEFAULT NULL,
  p_not TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_blok RECORD;
  v_kisi_id TEXT;
  v_log_id TEXT := 'dnt_' || gen_random_uuid()::TEXT;
BEGIN
  IF char_length(btrim(COALESCE(p_temsilci_adi, ''))) < 3 THEN
    RAISE EXCEPTION 'DOSYA_GECERSIZ: temsilci adı en az 3 karakter olmalıdır';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM yapi_yetkileri y
    WHERE y.auth_uid = p_actor_uid AND y.yapi_id = p_blok_id AND y.yonetici_aktif_mi = TRUE
  ) THEN
    RAISE EXCEPTION 'YETKI_YOK: temsilci bildirimi yetkiniz yok';
  END IF;

  SELECT * INTO v_blok FROM yapilar WHERE id = p_blok_id;
  IF NOT FOUND OR v_blok.ust_yapi_id IS NULL THEN
    RAISE EXCEPTION 'GECERSIZ_DURUM_GECISI: bağlı üst site bulunamadı';
  END IF;

  SELECT kisi_id INTO v_kisi_id FROM kullanicilar WHERE id = p_actor_uid;

  INSERT INTO denetim_kayitlari (
    id, yapi_id, koleksiyon, dokuman_id, islem_tipi, yapan_kullanici_id, yeni_ozet
  ) VALUES (
    v_log_id, v_blok.ust_yapi_id, 'yapilar', p_blok_id, 'roleChange', p_actor_uid,
    jsonb_build_object(
      'tip', 'hariciBlokTemsilciBildirimi',
      'blokId', p_blok_id,
      'blokAdi', v_blok.ad,
      'temsilciAdi', btrim(p_temsilci_adi),
      'kararNo', NULLIF(btrim(COALESCE(p_karar_no, '')), ''),
      'not', NULLIF(btrim(COALESCE(p_not, '')), '')
    )
  );

  RETURN jsonb_build_object('ok', TRUE, 'kayitId', v_log_id);
END;
$$;

-- -----------------------------------------------------------------------------
-- 2. Site Genel Kurulu / Temsilciler Kurulunda Blok Ağırlığı ile Oy Kullan
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION app_harici_blok_oy_kullan(
  p_actor_uid TEXT,
  p_blok_id TEXT,
  p_gundem_maddesi TEXT,
  p_oy TEXT,
  p_arsa_payi_agirligi INT DEFAULT 1
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_blok RECORD;
  v_oy TEXT := CASE WHEN p_oy IN ('kabul', 'ret', 'cekimser') THEN p_oy ELSE NULL END;
  v_log_id TEXT := 'dnt_' || gen_random_uuid()::TEXT;
BEGIN
  IF v_oy IS NULL THEN
    RAISE EXCEPTION 'DOSYA_GECERSIZ: oy değeri kabul, ret veya cekimser olmalıdır';
  END IF;
  IF char_length(btrim(COALESCE(p_gundem_maddesi, ''))) < 3 THEN
    RAISE EXCEPTION 'DOSYA_GECERSIZ: gündem maddesi zorunludur';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM yapi_yetkileri y
    WHERE y.auth_uid = p_actor_uid AND y.yapi_id = p_blok_id AND y.yonetici_aktif_mi = TRUE
  ) THEN
    RAISE EXCEPTION 'YETKI_YOK: blok adına oy kullanma yetkiniz yok';
  END IF;

  SELECT * INTO v_blok FROM yapilar WHERE id = p_blok_id;
  IF NOT FOUND OR v_blok.ust_yapi_id IS NULL THEN
    RAISE EXCEPTION 'GECERSIZ_DURUM_GECISI: bağlı üst site bulunamadı';
  END IF;

  INSERT INTO denetim_kayitlari (
    id, yapi_id, koleksiyon, dokuman_id, islem_tipi, yapan_kullanici_id, yeni_ozet
  ) VALUES (
    v_log_id, v_blok.ust_yapi_id, 'genel_kurullar', p_blok_id, 'create', p_actor_uid,
    jsonb_build_object(
      'tip', 'hariciBlokTemsilciOyu',
      'blokId', p_blok_id,
      'blokAdi', v_blok.ad,
      'gundemMaddesi', btrim(p_gundem_maddesi),
      'oy', v_oy,
      'arsaPayiAgirligi', GREATEST(1, COALESCE(p_arsa_payi_agirligi, 1))
    )
  );

  RETURN jsonb_build_object('ok', TRUE, 'kayitId', v_log_id, 'oy', v_oy);
END;
$$;

-- -----------------------------------------------------------------------------
-- 3. İhtilaf Durumunda Zaman Damgalı Delil Paketi Dışa Aktar
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION app_harici_blok_delil_paketi(
  p_actor_uid TEXT,
  p_blok_id TEXT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_blok RECORD;
  v_tahakkuklar JSONB := '[]'::JSONB;
  v_itirazlar JSONB := '[]'::JSONB;
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM yapi_yetkileri y
    WHERE y.auth_uid = p_actor_uid AND y.yapi_id = p_blok_id AND y.yonetici_aktif_mi = TRUE
  ) THEN
    RAISE EXCEPTION 'YETKI_YOK: delil paketi alma yetkiniz yok';
  END IF;

  SELECT * INTO v_blok FROM yapilar WHERE id = p_blok_id;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'KAYIT_BULUNAMADI: blok bulunamadı';
  END IF;

  SELECT COALESCE(jsonb_agg(
    jsonb_build_object(
      'id', t.id, 'aciklama', t.aciklama, 'tutarKurus', t.tutar_kurus,
      'sonOdeme', t.son_odeme, 'aktifMi', t.aktif_mi, 'olusturulmaTarihi', t.olusturulma_tarihi
    ) ORDER BY t.olusturulma_tarihi ASC
  ), '[]'::JSONB)
    INTO v_tahakkuklar
  FROM tahakkuklar t
  WHERE (t.karsi_yapi_id = p_blok_id OR t.hedef_id = p_blok_id)
    AND t.yapi_id = COALESCE(v_blok.ust_yapi_id, p_blok_id);

  SELECT COALESCE(jsonb_agg(
    jsonb_build_object(
      'id', d.id, 'tarih', d.olusturulma_tarihi, 'ozet', d.yeni_ozet
    ) ORDER BY d.olusturulma_tarihi ASC
  ), '[]'::JSONB)
    INTO v_itirazlar
  FROM denetim_kayitlari d
  WHERE d.yapi_id = COALESCE(v_blok.ust_yapi_id, p_blok_id)
    AND (d.dokuman_id = p_blok_id OR d.yeni_ozet ->> 'blokId' = p_blok_id);

  RETURN jsonb_build_object(
    'ok', TRUE,
    'blokId', p_blok_id,
    'blokAdi', v_blok.ad,
    'uretildi', NOW(),
    'tahakkuklar', v_tahakkuklar,
    'yazismaVeItirazlar', v_itirazlar
  );
END;
$$;

-- -----------------------------------------------------------------------------
-- 4. Harici Blok Statü Geçişi Talebi (Harici ↔ Site Yönetimli)
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION app_harici_blok_statu_gecis(
  p_actor_uid TEXT,
  p_blok_id TEXT,
  p_yeni_statu TEXT,
  p_gecis_tarihi TEXT,
  p_karar_no TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_blok RECORD;
  v_statu TEXT := CASE WHEN p_yeni_statu IN ('harici', 'siteYonetimli') THEN p_yeni_statu ELSE NULL END;
  v_log_id TEXT := 'dnt_' || gen_random_uuid()::TEXT;
BEGIN
  IF v_statu IS NULL THEN
    RAISE EXCEPTION 'DOSYA_GECERSIZ: yeni statü harici veya siteYonetimli olmalıdır';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM yapi_yetkileri y
    WHERE y.auth_uid = p_actor_uid AND y.yapi_id = p_blok_id AND y.yonetici_aktif_mi = TRUE
  ) THEN
    RAISE EXCEPTION 'YETKI_YOK: statü geçiş talebi yetkiniz yok';
  END IF;

  SELECT * INTO v_blok FROM yapilar WHERE id = p_blok_id;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'KAYIT_BULUNAMADI: blok bulunamadı';
  END IF;

  UPDATE yapilar
    SET ayarlar = jsonb_set(
      COALESCE(ayarlar, '{}'::JSONB),
      '{statuGecisPlani}',
      jsonb_build_object(
        'yeniStatu', v_statu,
        'gecisTarihi', btrim(COALESCE(p_gecis_tarihi, '')),
        'kararNo', NULLIF(btrim(COALESCE(p_karar_no, '')), ''),
        'talepTarihi', NOW()
      ),
      TRUE
    ),
    guncellenme_tarihi = NOW()
  WHERE id = p_blok_id;

  INSERT INTO denetim_kayitlari (
    id, yapi_id, koleksiyon, dokuman_id, islem_tipi, yapan_kullanici_id, yeni_ozet
  ) VALUES (
    v_log_id, COALESCE(v_blok.ust_yapi_id, p_blok_id), 'yapilar', p_blok_id, 'roleChange', p_actor_uid,
    jsonb_build_object('tip', 'statuGecisPlani', 'blokId', p_blok_id, 'yeniStatu', v_statu, 'gecisTarihi', p_gecis_tarihi)
  );

  RETURN jsonb_build_object('ok', TRUE, 'kayitId', v_log_id, 'yeniStatu', v_statu);
END;
$$;

-- -----------------------------------------------------------------------------
-- 5. Ortak Tesis Erişim & Katkı Payı Kuralı Kaydet
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION app_harici_blok_tesis_kurali_kaydet(
  p_actor_uid TEXT,
  p_blok_id TEXT,
  p_kural_metni TEXT,
  p_aylik_katki_kurus BIGINT DEFAULT 0
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM yapi_yetkileri y
    WHERE y.auth_uid = p_actor_uid AND y.yapi_id = p_blok_id AND y.yonetici_aktif_mi = TRUE
  ) THEN
    RAISE EXCEPTION 'YETKI_YOK: ortak tesis kuralı güncelleme yetkiniz yok';
  END IF;

  UPDATE yapilar
    SET ayarlar = jsonb_set(
      COALESCE(ayarlar, '{}'::JSONB),
      '{ortakTesisKurali}',
      jsonb_build_object(
        'kural', btrim(COALESCE(p_kural_metni, '')),
        'aylikKatkiKurus', GREATEST(0, COALESCE(p_aylik_katki_kurus, 0)),
        'guncellendi', NOW()
      ),
      TRUE
    ),
    guncellenme_tarihi = NOW()
  WHERE id = p_blok_id;

  RETURN jsonb_build_object('ok', TRUE);
END;
$$;

REVOKE ALL ON FUNCTION app_harici_blok_temsilci_bildir(TEXT, TEXT, TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_harici_blok_temsilci_bildir(TEXT, TEXT, TEXT, TEXT, TEXT) TO service_role;

REVOKE ALL ON FUNCTION app_harici_blok_oy_kullan(TEXT, TEXT, TEXT, TEXT, INT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_harici_blok_oy_kullan(TEXT, TEXT, TEXT, TEXT, INT) TO service_role;

REVOKE ALL ON FUNCTION app_harici_blok_delil_paketi(TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_harici_blok_delil_paketi(TEXT, TEXT) TO service_role;

REVOKE ALL ON FUNCTION app_harici_blok_statu_gecis(TEXT, TEXT, TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_harici_blok_statu_gecis(TEXT, TEXT, TEXT, TEXT, TEXT) TO service_role;

REVOKE ALL ON FUNCTION app_harici_blok_tesis_kurali_kaydet(TEXT, TEXT, TEXT, BIGINT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_harici_blok_tesis_kurali_kaydet(TEXT, TEXT, TEXT, BIGINT) TO service_role;
