-- =============================================================================
-- Bizim Blok — Grup 2 (2.1 & 2.2): Bölüm Envanter, Eklenti, Muafiyet & Rol Bitirme
-- Kaynak: docs/09-use-cases.md §2.1, §2.2
-- =============================================================================

ALTER TABLE bolumler
  ADD COLUMN IF NOT EXISTS eklentiler JSONB NOT NULL DEFAULT '{}'::JSONB,
  ADD COLUMN IF NOT EXISTS muafiyetler TEXT[] NOT NULL DEFAULT '{}';

-- -----------------------------------------------------------------------------
-- 1. Bölüm Detay Getir (`bolumDetayGetir`)
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION app_bolum_detay_getir(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_bolum_id TEXT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_b RECORD;
  v_toplam_pay INT := 0;
  v_payda INT := NULL;
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM yapi_yetkileri y
    WHERE y.auth_uid = p_actor_uid AND y.yapi_id = p_yapi_id
  ) THEN
    RAISE EXCEPTION 'YETKI_YOK: bu bölümü görüntüleme yetkiniz yok';
  END IF;

  SELECT * INTO v_b
  FROM bolumler
  WHERE id = p_bolum_id AND yapi_id = p_yapi_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'KAYIT_BULUNAMADI: bölüm bulunamadı';
  END IF;

  SELECT COALESCE(SUM(arsa_payi), 0), MAX(arsa_payda)
    INTO v_toplam_pay, v_payda
  FROM bolumler
  WHERE yapi_id = p_yapi_id AND aktif_mi = TRUE;

  RETURN jsonb_build_object(
    'ok', TRUE,
    'id', v_b.id,
    'yapiId', v_b.yapi_id,
    'bolumNumarasi', v_b.bolum_numarasi,
    'kapiNumarasi', v_b.kapi_numarasi,
    'tasinmazNo', v_b.tasinmaz_no,
    'arsaPayi', v_b.arsa_payi,
    'arsaPayda', v_b.arsa_payda,
    'yapiArsaPayiToplam', v_toplam_pay,
    'yapiArsaPayda', v_payda,
    'arsaPayiUyarisi', (v_payda IS NOT NULL AND v_toplam_pay <> v_payda),
    'tip', v_b.tip,
    'kat', v_b.kat,
    'alanNet', v_b.alan_net,
    'alanBrut', v_b.alan_brut,
    'odaSayisi', v_b.oda_sayisi,
    'dolulukDurumu', v_b.doluluk_durumu,
    'aidatBedeliKurus', v_b.aidat_bedeli_kurus,
    'plakaBilgileri', v_b.plaka_bilgileri,
    'eklentiler', COALESCE(v_b.eklentiler, '{}'::JSONB),
    'muafiyetler', COALESCE(v_b.muafiyetler, '{}'::TEXT[])
  );
END;
$$;

-- -----------------------------------------------------------------------------
-- 2. Bölüm Güncelle (`bolumGuncelle`)
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION app_bolum_guncelle(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_bolum_id TEXT,
  p_tip TEXT DEFAULT NULL,
  p_kapi_numarasi TEXT DEFAULT NULL,
  p_tasinmaz_no TEXT DEFAULT NULL,
  p_kat INT DEFAULT NULL,
  p_alan_net DOUBLE PRECISION DEFAULT NULL,
  p_alan_brut DOUBLE PRECISION DEFAULT NULL,
  p_oda_sayisi TEXT DEFAULT NULL,
  p_arsa_payi INT DEFAULT NULL,
  p_arsa_payda INT DEFAULT NULL,
  p_doluluk_durumu TEXT DEFAULT NULL,
  p_aidat_bedeli_kurus BIGINT DEFAULT NULL,
  p_plaka_bilgileri TEXT[] DEFAULT NULL,
  p_eklentiler JSONB DEFAULT NULL,
  p_muafiyetler TEXT[] DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_b RECORD;
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM yapi_yetkileri y
    WHERE y.auth_uid = p_actor_uid AND y.yapi_id = p_yapi_id AND y.yonetici_aktif_mi = TRUE
  ) THEN
    RAISE EXCEPTION 'YETKI_YOK: bölüm güncelleme yetkiniz yok';
  END IF;

  SELECT * INTO v_b
  FROM bolumler
  WHERE id = p_bolum_id AND yapi_id = p_yapi_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'KAYIT_BULUNAMADI: bölüm bulunamadı';
  END IF;

  UPDATE bolumler SET
    tip = CASE WHEN p_tip IN ('daire', 'isYeri', 'ticariOrtakAlan') THEN p_tip ELSE tip END,
    kapi_numarasi = COALESCE(NULLIF(btrim(p_kapi_numarasi), ''), kapi_numarasi),
    tasinmaz_no = COALESCE(NULLIF(btrim(p_tasinmaz_no), ''), tasinmaz_no),
    kat = COALESCE(p_kat, kat),
    alan_net = COALESCE(p_alan_net, alan_net),
    alan_brut = COALESCE(p_alan_brut, alan_brut),
    oda_sayisi = COALESCE(NULLIF(btrim(p_oda_sayisi), ''), oda_sayisi),
    arsa_payi = CASE WHEN p_arsa_payi IS NOT NULL AND p_arsa_payi > 0 THEN p_arsa_payi ELSE arsa_payi END,
    arsa_payda = CASE WHEN p_arsa_payda IS NOT NULL AND p_arsa_payda > 0 THEN p_arsa_payda ELSE arsa_payda END,
    doluluk_durumu = CASE WHEN p_doluluk_durumu IN ('dolu', 'bos', 'tadilatta') THEN p_doluluk_durumu ELSE doluluk_durumu END,
    aidat_bedeli_kurus = CASE WHEN p_aidat_bedeli_kurus IS NOT NULL AND p_aidat_bedeli_kurus >= 0 THEN p_aidat_bedeli_kurus ELSE aidat_bedeli_kurus END,
    plaka_bilgileri = COALESCE(p_plaka_bilgileri, plaka_bilgileri),
    eklentiler = COALESCE(p_eklentiler, eklentiler),
    muafiyetler = COALESCE(p_muafiyetler, muafiyetler),
    guncellenme_tarihi = NOW()
  WHERE id = p_bolum_id;

  INSERT INTO denetim_kayitlari (
    id, yapi_id, koleksiyon, dokuman_id, islem_tipi, yapan_kullanici_id, eski_ozet, yeni_ozet
  ) VALUES (
    'dnt_' || gen_random_uuid()::TEXT,
    p_yapi_id, 'bolumler', p_bolum_id, 'update', p_actor_uid,
    jsonb_build_object('tip', v_b.tip, 'arsaPayi', v_b.arsa_payi, 'dolulukDurumu', v_b.doluluk_durumu),
    jsonb_build_object('tip', COALESCE(p_tip, v_b.tip), 'arsaPayi', COALESCE(p_arsa_payi, v_b.arsa_payi), 'dolulukDurumu', COALESCE(p_doluluk_durumu, v_b.doluluk_durumu))
  );

  RETURN jsonb_build_object('ok', TRUE, 'id', p_bolum_id);
END;
$$;

-- -----------------------------------------------------------------------------
-- 3. Rol Bitir / Sakin Çıkış (`rolBitir`)
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION app_rol_bitir(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_kisi_id TEXT,
  p_bolum_id TEXT,
  p_rol_tipi TEXT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_adet INT := 0;
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM yapi_yetkileri y
    WHERE y.auth_uid = p_actor_uid AND y.yapi_id = p_yapi_id AND y.yonetici_aktif_mi = TRUE
  ) THEN
    RAISE EXCEPTION 'YETKI_YOK: rol sonlandırma yetkiniz yok';
  END IF;

  UPDATE kisi_roller
    SET aktif_mi = FALSE,
        bitis_tarihi = NOW(),
        guncellenme_tarihi = NOW()
  WHERE yapi_id = p_yapi_id
    AND kisi_id = p_kisi_id
    AND birim_id = p_bolum_id
    AND rol_tipi = p_rol_tipi
    AND aktif_mi = TRUE;
  GET DIAGNOSTICS v_adet = ROW_COUNT;

  IF v_adet = 0 THEN
    RAISE EXCEPTION 'KAYIT_BULUNAMADI: aktif rol kaydı bulunamadı';
  END IF;

  INSERT INTO denetim_kayitlari (
    id, yapi_id, koleksiyon, dokuman_id, islem_tipi, yapan_kullanici_id, eski_ozet, yeni_ozet
  ) VALUES (
    'dnt_' || gen_random_uuid()::TEXT,
    p_yapi_id, 'kisi_roller', p_bolum_id, 'roleChange', p_actor_uid,
    jsonb_build_object('kisiId', p_kisi_id, 'rolTipi', p_rol_tipi, 'aktifMi', TRUE),
    jsonb_build_object('kisiId', p_kisi_id, 'rolTipi', p_rol_tipi, 'aktifMi', FALSE, 'bitisTarihi', NOW())
  );

  RETURN jsonb_build_object('ok', TRUE, 'kapatilanAdet', v_adet);
END;
$$;

REVOKE ALL ON FUNCTION app_bolum_detay_getir(TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_bolum_detay_getir(TEXT, TEXT, TEXT) TO service_role;

REVOKE ALL ON FUNCTION app_bolum_guncelle(TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, INT, DOUBLE PRECISION, DOUBLE PRECISION, TEXT, INT, INT, TEXT, BIGINT, TEXT[], JSONB, TEXT[]) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_bolum_guncelle(TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, INT, DOUBLE PRECISION, DOUBLE PRECISION, TEXT, INT, INT, TEXT, BIGINT, TEXT[], JSONB, TEXT[]) TO service_role;

REVOKE ALL ON FUNCTION app_rol_bitir(TEXT, TEXT, TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_rol_bitir(TEXT, TEXT, TEXT, TEXT, TEXT) TO service_role;
