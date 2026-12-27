-- =============================================================================
-- Bizim Blok — Faz 4: Modüler Büyüme
-- 1) Sayaç Okuma (`sayac_dagitim_donemleri`, `sayac_okumalari`)
-- 2) Genel Kurul & Anket (`genel_kurullar`, `anketler`, `anket_oylari`)
-- 3) Güvenlik, Plaka & Rezervasyon (`guvenlik_kayitlari`, `ortak_alan_rezervasyonlari`)
-- =============================================================================

CREATE TABLE IF NOT EXISTS sayac_dagitim_donemleri (
  id TEXT PRIMARY KEY,
  yapi_id TEXT NOT NULL REFERENCES yapilar(id),
  donem_anahtari TEXT NOT NULL CHECK (donem_anahtari ~ '^\d{4}-(0[1-9]|1[0-2])$'),
  sayac_tipi TEXT NOT NULL DEFAULT 'su' CHECK (sayac_tipi IN ('su', 'dogalgaz', 'elektrik', 'isi')),
  toplam_tutar_kurus BIGINT NOT NULL CHECK (toplam_tutar_kurus > 0),
  durum TEXT NOT NULL DEFAULT 'taslak' CHECK (durum IN ('taslak', 'dagitildi')),
  olusturulma_tarihi TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (yapi_id, donem_anahtari, sayac_tipi)
);

CREATE TABLE IF NOT EXISTS anketler (
  id TEXT PRIMARY KEY,
  yapi_id TEXT NOT NULL REFERENCES yapilar(id),
  baslik TEXT NOT NULL,
  secenekler TEXT[] NOT NULL,
  aktif_mi BOOLEAN NOT NULL DEFAULT TRUE,
  olusturulma_tarihi TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS anket_oylari (
  id TEXT PRIMARY KEY,
  anket_id TEXT NOT NULL REFERENCES anketler(id),
  kisi_id TEXT NOT NULL REFERENCES kisiler(id),
  secenek_index INT NOT NULL CHECK (secenek_index >= 0),
  olusturulma_tarihi TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (anket_id, kisi_id)
);

CREATE TABLE IF NOT EXISTS guvenlik_kayitlari (
  id TEXT PRIMARY KEY,
  yapi_id TEXT NOT NULL REFERENCES yapilar(id),
  ziyaretci_adi TEXT NOT NULL,
  plaka TEXT,
  giris_zamani TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  cikis_zamani TIMESTAMPTZ
);

CREATE TABLE IF NOT EXISTS ortak_alan_rezervasyonlari (
  id TEXT PRIMARY KEY,
  yapi_id TEXT NOT NULL REFERENCES yapilar(id),
  alan_adi TEXT NOT NULL,
  kisi_id TEXT NOT NULL REFERENCES kisiler(id),
  baslangic TIMESTAMPTZ NOT NULL,
  bitis TIMESTAMPTZ NOT NULL,
  durum TEXT NOT NULL DEFAULT 'onayBekliyor'
    CHECK (durum IN ('onayBekliyor', 'onaylandi', 'reddedildi', 'iptalEdildi')),
  olusturulma_tarihi TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  CHECK (bitis > baslangic)
);

ALTER TABLE sayac_dagitim_donemleri ENABLE ROW LEVEL SECURITY;
ALTER TABLE anketler ENABLE ROW LEVEL SECURITY;
ALTER TABLE anket_oylari ENABLE ROW LEVEL SECURITY;
ALTER TABLE guvenlik_kayitlari ENABLE ROW LEVEL SECURITY;
ALTER TABLE ortak_alan_rezervasyonlari ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS sayac_dagitim_donemleri_select ON sayac_dagitim_donemleri;
CREATE POLICY sayac_dagitim_donemleri_select ON sayac_dagitim_donemleri
  FOR SELECT USING (app_is_yapi_yonetici_aktif(yapi_id));

DROP POLICY IF EXISTS anketler_select ON anketler;
CREATE POLICY anketler_select ON anketler
  FOR SELECT USING (app_auth_uid() IS NOT NULL);

DROP POLICY IF EXISTS anket_oylari_select ON anket_oylari;
CREATE POLICY anket_oylari_select ON anket_oylari
  FOR SELECT USING (kisi_id = app_kisi_id());

DROP POLICY IF EXISTS guvenlik_kayitlari_select ON guvenlik_kayitlari;
CREATE POLICY guvenlik_kayitlari_select ON guvenlik_kayitlari
  FOR SELECT USING (app_is_yapi_yonetici_aktif(yapi_id));

DROP POLICY IF EXISTS ortak_alan_rezervasyonlari_select ON ortak_alan_rezervasyonlari;
CREATE POLICY ortak_alan_rezervasyonlari_select ON ortak_alan_rezervasyonlari
  FOR SELECT USING (app_is_yapi_yonetici_aktif(yapi_id) OR kisi_id = app_kisi_id());

-- RPC: Ziyaretçi giriş kaydı & çıkış
CREATE OR REPLACE FUNCTION app_guvenlik_kaydi_olustur(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_ziyaretci_adi TEXT,
  p_plaka TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_id TEXT := 'gv_' || gen_random_uuid()::TEXT;
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM yapi_yetkileri y
    WHERE y.auth_uid = p_actor_uid AND y.yapi_id = p_yapi_id AND y.yonetici_aktif_mi = TRUE
  ) THEN
    RAISE EXCEPTION 'YETKI_YOK: güvenlik kaydı ekleme yetkiniz yok';
  END IF;

  INSERT INTO guvenlik_kayitlari (id, yapi_id, ziyaretci_adi, plaka)
  VALUES (v_id, p_yapi_id, btrim(p_ziyaretci_adi), NULLIF(upper(regexp_replace(COALESCE(p_plaka, ''), '[\s-]+', '', 'g')), ''));

  RETURN jsonb_build_object('ok', TRUE, 'kayitId', v_id);
END;
$$;

CREATE OR REPLACE FUNCTION app_guvenlik_cikis_yap(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_kayit_id TEXT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM yapi_yetkileri y
    WHERE y.auth_uid = p_actor_uid AND y.yapi_id = p_yapi_id AND y.yonetici_aktif_mi = TRUE
  ) THEN
    RAISE EXCEPTION 'YETKI_YOK: çıkış işaretleme yetkiniz yok';
  END IF;

  UPDATE guvenlik_kayitlari SET cikis_zamani = NOW()
  WHERE id = p_kayit_id AND yapi_id = p_yapi_id AND cikis_zamani IS NULL;

  RETURN jsonb_build_object('ok', TRUE, 'kayitId', p_kayit_id);
END;
$$;

-- RPC: Anket oluştur & oy ver
CREATE OR REPLACE FUNCTION app_anket_olustur(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_baslik TEXT,
  p_secenekler TEXT[]
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_id TEXT := 'ank_' || gen_random_uuid()::TEXT;
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM yapi_yetkileri y
    WHERE y.auth_uid = p_actor_uid AND y.yapi_id = p_yapi_id AND y.yonetici_aktif_mi = TRUE
  ) THEN
    RAISE EXCEPTION 'YETKI_YOK: anket oluşturma yetkiniz yok';
  END IF;

  INSERT INTO anketler (id, yapi_id, baslik, secenekler, aktif_mi)
  VALUES (v_id, p_yapi_id, btrim(p_baslik), p_secenekler, TRUE);

  RETURN jsonb_build_object('ok', TRUE, 'anketId', v_id);
END;
$$;

CREATE OR REPLACE FUNCTION app_anket_oy_ver(
  p_actor_uid TEXT,
  p_anket_id TEXT,
  p_secenek_index INT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_kisi_id TEXT;
  v_id TEXT := 'oy_' || gen_random_uuid()::TEXT;
BEGIN
  SELECT kisi_id INTO v_kisi_id FROM kullanicilar WHERE id = p_actor_uid;
  IF v_kisi_id IS NULL THEN
    RAISE EXCEPTION 'KIMLIK_DOGRULANMADI: kişi kaydı bulunamadı';
  END IF;

  INSERT INTO anket_oylari (id, anket_id, kisi_id, secenek_index)
  VALUES (v_id, p_anket_id, v_kisi_id, p_secenek_index)
  ON CONFLICT (anket_id, kisi_id) DO UPDATE
    SET secenek_index = EXCLUDED.secenek_index;

  RETURN jsonb_build_object('ok', TRUE, 'oyId', v_id);
END;
$$;

REVOKE ALL ON FUNCTION app_guvenlik_kaydi_olustur(TEXT, TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION app_guvenlik_cikis_yap(TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION app_anket_olustur(TEXT, TEXT, TEXT, TEXT[]) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION app_anket_oy_ver(TEXT, TEXT, INT) FROM PUBLIC, anon, authenticated;

GRANT EXECUTE ON FUNCTION app_guvenlik_kaydi_olustur(TEXT, TEXT, TEXT, TEXT) TO service_role;
GRANT EXECUTE ON FUNCTION app_guvenlik_cikis_yap(TEXT, TEXT, TEXT) TO service_role;
GRANT EXECUTE ON FUNCTION app_anket_olustur(TEXT, TEXT, TEXT, TEXT[]) TO service_role;
GRANT EXECUTE ON FUNCTION app_anket_oy_ver(TEXT, TEXT, INT) TO service_role;
