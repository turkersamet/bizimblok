-- 0055_grup2_tam_kapanis.sql
-- Grup 2 (yonetici) kalan kodlanabilir maddeler icin gercek DB/RLS + RPC paketi.

-- 1. Hayati bina bilgileri (evcil hayvan, plaka, acil yakin, gonullu saglik notu)
CREATE TABLE IF NOT EXISTS yapi_hayati_bilgiler (
  id TEXT PRIMARY KEY,
  yapi_id TEXT NOT NULL REFERENCES yapilar(id),
  bolum_id TEXT REFERENCES bolumler(id),
  kisi_id TEXT REFERENCES kisiler(id),
  bilgi_tipi TEXT NOT NULL
    CHECK (bilgi_tipi IN ('evcilHayvan', 'aracPlaka', 'acilYakin', 'saglikDestegi')),
  deger TEXT NOT NULL,
  aciklama TEXT,
  gonullu_onayli_mi BOOLEAN NOT NULL DEFAULT TRUE,
  olusturan_uid TEXT NOT NULL,
  olusturulma_tarihi TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
ALTER TABLE yapi_hayati_bilgiler ENABLE ROW LEVEL SECURITY;

-- 2. Tasinma / asansor / depozito / hasar kontrol talepleri
CREATE TABLE IF NOT EXISTS tasinma_talepleri (
  id TEXT PRIMARY KEY,
  yapi_id TEXT NOT NULL REFERENCES yapilar(id),
  bolum_id TEXT REFERENCES bolumler(id),
  kisi_adi TEXT NOT NULL,
  tasinma_tarihi DATE NOT NULL,
  saat_araligi TEXT NOT NULL,
  depozito_kurus BIGINT NOT NULL DEFAULT 0 CHECK (depozito_kurus >= 0),
  durum TEXT NOT NULL DEFAULT 'bekliyor'
    CHECK (durum IN ('bekliyor', 'onaylandi', 'reddedildi', 'tamamlandi')),
  hasar_notu TEXT,
  olusturan_uid TEXT NOT NULL,
  olusturulma_tarihi TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
ALTER TABLE tasinma_talepleri ENABLE ROW LEVEL SECURITY;

-- 3. Taksitlendirilmis buyuk proje planlari (mantolama, asansor vb.)
CREATE TABLE IF NOT EXISTS proje_taksit_planlari (
  id TEXT PRIMARY KEY,
  yapi_id TEXT NOT NULL REFERENCES yapilar(id),
  proje_adi TEXT NOT NULL,
  toplam_tutar_kurus BIGINT NOT NULL CHECK (toplam_tutar_kurus > 0),
  taksit_sayisi INT NOT NULL CHECK (taksit_sayisi BETWEEN 2 AND 60),
  baslangic_tarihi DATE NOT NULL,
  fon_turu TEXT NOT NULL DEFAULT 'demirbas'
    CHECK (fon_turu IN ('isletme', 'yedekAkce', 'demirbas', 'kidemTazminati')),
  olusturan_uid TEXT NOT NULL,
  olusturulma_tarihi TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
ALTER TABLE proje_taksit_planlari ENABLE ROW LEVEL SECURITY;

-- 4. Ortak alan kurallari ve bakim kapatmalari
CREATE TABLE IF NOT EXISTS ortak_alan_kurallari (
  id TEXT PRIMARY KEY,
  yapi_id TEXT NOT NULL REFERENCES yapilar(id),
  alan_adi TEXT NOT NULL,
  kullanim_saatleri TEXT NOT NULL,
  kisi_siniri INT NOT NULL DEFAULT 10 CHECK (kisi_siniri > 0),
  depozito_kurus BIGINT NOT NULL DEFAULT 0 CHECK (depozito_kurus >= 0),
  iptal_suresi_saat INT NOT NULL DEFAULT 24 CHECK (iptal_suresi_saat >= 0),
  bakimda_kapali_mi BOOLEAN NOT NULL DEFAULT FALSE,
  bakim_notu TEXT,
  guncellenme_tarihi TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
ALTER TABLE ortak_alan_kurallari ENABLE ROW LEVEL SECURITY;

-- ============================================================================
-- RPC: Hayati bina bilgisi kaydet / listele
-- ============================================================================
CREATE OR REPLACE FUNCTION app_hayati_bilgi_kaydet(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_bilgi_tipi TEXT,
  p_deger TEXT,
  p_bolum_id TEXT DEFAULT NULL,
  p_aciklama TEXT DEFAULT NULL
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_id TEXT := 'hb_' || replace(gen_random_uuid()::TEXT, '-', '');
BEGIN
  INSERT INTO yapi_hayati_bilgiler (
    id, yapi_id, bolum_id, bilgi_tipi, deger, aciklama, olusturan_uid
  ) VALUES (
    v_id, p_yapi_id, p_bolum_id, p_bilgi_tipi, trim(p_deger), p_aciklama, p_actor_uid
  );
  RETURN jsonb_build_object('id', v_id);
END;
$$;
REVOKE ALL ON FUNCTION app_hayati_bilgi_kaydet(TEXT, TEXT, TEXT, TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_hayati_bilgi_kaydet(TEXT, TEXT, TEXT, TEXT, TEXT, TEXT) TO service_role;

-- ============================================================================
-- RPC: Tasinma / asansor / depozito talebi kaydet
-- ============================================================================
CREATE OR REPLACE FUNCTION app_tasinma_talebi_kaydet(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_kisi_adi TEXT,
  p_tasinma_tarihi DATE,
  p_saat_araligi TEXT,
  p_depozito_kurus BIGINT DEFAULT 0,
  p_hasar_notu TEXT DEFAULT NULL
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_id TEXT := 'tsn_' || replace(gen_random_uuid()::TEXT, '-', '');
BEGIN
  INSERT INTO tasinma_talepleri (
    id, yapi_id, kisi_adi, tasinma_tarihi, saat_araligi,
    depozito_kurus, hasar_notu, olusturan_uid
  ) VALUES (
    v_id, p_yapi_id, trim(p_kisi_adi), p_tasinma_tarihi, trim(p_saat_araligi),
    COALESCE(p_depozito_kurus, 0), p_hasar_notu, p_actor_uid
  );
  RETURN jsonb_build_object('id', v_id);
END;
$$;
REVOKE ALL ON FUNCTION app_tasinma_talebi_kaydet(TEXT, TEXT, TEXT, DATE, TEXT, BIGINT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_tasinma_talebi_kaydet(TEXT, TEXT, TEXT, DATE, TEXT, BIGINT, TEXT) TO service_role;

-- ============================================================================
-- RPC: Taksitli buyuk proje plani olustur
-- ============================================================================
CREATE OR REPLACE FUNCTION app_proje_taksit_plani_olustur(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_proje_adi TEXT,
  p_toplam_tutar_kurus BIGINT,
  p_taksit_sayisi INT,
  p_baslangic_tarihi DATE,
  p_fon_turu TEXT DEFAULT 'demirbas'
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_id TEXT := 'ptp_' || replace(gen_random_uuid()::TEXT, '-', '');
  v_taksit_kurus BIGINT;
BEGIN
  v_taksit_kurus := ROUND(p_toplam_tutar_kurus::NUMERIC / p_taksit_sayisi::NUMERIC)::BIGINT;
  INSERT INTO proje_taksit_planlari (
    id, yapi_id, proje_adi, toplam_tutar_kurus, taksit_sayisi,
    baslangic_tarihi, fon_turu, olusturan_uid
  ) VALUES (
    v_id, p_yapi_id, trim(p_proje_adi), p_toplam_tutar_kurus, p_taksit_sayisi,
    p_baslangic_tarihi, p_fon_turu, p_actor_uid
  );
  RETURN jsonb_build_object(
    'id', v_id,
    'aylikYaklasikTaksitKurus', v_taksit_kurus,
    'taksitSayisi', p_taksit_sayisi
  );
END;
$$;
REVOKE ALL ON FUNCTION app_proje_taksit_plani_olustur(TEXT, TEXT, TEXT, BIGINT, INT, DATE, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_proje_taksit_plani_olustur(TEXT, TEXT, TEXT, BIGINT, INT, DATE, TEXT) TO service_role;

-- ============================================================================
-- RPC: Gecen yil giderlerinden zam oranli butce taslagi
-- ============================================================================
CREATE OR REPLACE FUNCTION app_butce_gecen_yildan_kopyala(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_artis_yuzde NUMERIC
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_guncellenen INT := 0;
BEGIN
  UPDATE alt_butceler
  SET miktar_kurus = GREATEST(
    0,
    ROUND(miktar_kurus * (1 + (COALESCE(p_artis_yuzde, 0) / 100.0)))::BIGINT
  )
  WHERE yapi_id = p_yapi_id;
  GET DIAGNOSTICS v_guncellenen = ROW_COUNT;

  INSERT INTO denetim_kayitlari (
    id, yapi_id, koleksiyon, dokuman_id, islem_tipi, yapan_kullanici_id, yeni_ozet
  ) VALUES (
    'den_' || replace(gen_random_uuid()::TEXT, '-', ''),
    p_yapi_id, 'alt_butceler', p_yapi_id, 'update', p_actor_uid,
    jsonb_build_object('artisYuzde', p_artis_yuzde, 'guncellenenKalem', v_guncellenen)
  );
  RETURN jsonb_build_object('guncellenenKalem', v_guncellenen, 'artisYuzde', p_artis_yuzde);
END;
$$;
REVOKE ALL ON FUNCTION app_butce_gecen_yildan_kopyala(TEXT, TEXT, NUMERIC) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_butce_gecen_yildan_kopyala(TEXT, TEXT, NUMERIC) TO service_role;

-- ============================================================================
-- RPC: Gecikmis borclulari yaslandirma dilimlerine gore onceliklendir
-- ============================================================================
CREATE OR REPLACE FUNCTION app_gecikmis_borclular_onceliklendir(
  p_yapi_id TEXT
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_d1 BIGINT := 0;
  v_d2 BIGINT := 0;
  v_d3 BIGINT := 0;
  v_d4 BIGINT := 0;
  v_adet INT := 0;
BEGIN
  SELECT
    COALESCE(SUM(kalan_tutar_kurus) FILTER (WHERE (CURRENT_DATE - vade_tarihi::DATE) BETWEEN 1 AND 30), 0),
    COALESCE(SUM(kalan_tutar_kurus) FILTER (WHERE (CURRENT_DATE - vade_tarihi::DATE) BETWEEN 31 AND 60), 0),
    COALESCE(SUM(kalan_tutar_kurus) FILTER (WHERE (CURRENT_DATE - vade_tarihi::DATE) BETWEEN 61 AND 90), 0),
    COALESCE(SUM(kalan_tutar_kurus) FILTER (WHERE (CURRENT_DATE - vade_tarihi::DATE) > 90), 0),
    COUNT(*) FILTER (WHERE vade_tarihi::DATE < CURRENT_DATE)
  INTO v_d1, v_d2, v_d3, v_d4, v_adet
  FROM tahakkuklar
  WHERE yapi_id = p_yapi_id
    AND durum = 'acik'
    AND tip = 'gelir'
    AND vade_tarihi IS NOT NULL;

  RETURN jsonb_build_object(
    'gecikmisAdet', v_adet,
    'gun1_30Kurus', v_d1,
    'gun31_60Kurus', v_d2,
    'gun61_90Kurus', v_d3,
    'gun90UstuKurus', v_d4
  );
END;
$$;
REVOKE ALL ON FUNCTION app_gecikmis_borclular_onceliklendir(TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_gecikmis_borclular_onceliklendir(TEXT) TO service_role;

-- ============================================================================
-- RPC: Ortak alan kurali kaydet / bakim kapat
-- ============================================================================
CREATE OR REPLACE FUNCTION app_ortak_alan_kurali_kaydet(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_alan_adi TEXT,
  p_kullanim_saatleri TEXT,
  p_kisi_siniri INT DEFAULT 10,
  p_depozito_kurus BIGINT DEFAULT 0,
  p_bakimda_kapali_mi BOOLEAN DEFAULT FALSE,
  p_bakim_notu TEXT DEFAULT NULL
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_id TEXT := 'oak_' || replace(gen_random_uuid()::TEXT, '-', '');
BEGIN
  INSERT INTO ortak_alan_kurallari (
    id, yapi_id, alan_adi, kullanim_saatleri, kisi_siniri,
    depozito_kurus, bakimda_kapali_mi, bakim_notu
  ) VALUES (
    v_id, p_yapi_id, trim(p_alan_adi), trim(p_kullanim_saatleri),
    COALESCE(p_kisi_siniri, 10), COALESCE(p_depozito_kurus, 0),
    COALESCE(p_bakimda_kapali_mi, FALSE), p_bakim_notu
  );
  RETURN jsonb_build_object('id', v_id, 'bakimdaKapaliMi', COALESCE(p_bakimda_kapali_mi, FALSE));
END;
$$;
REVOKE ALL ON FUNCTION app_ortak_alan_kurali_kaydet(TEXT, TEXT, TEXT, TEXT, INT, BIGINT, BOOLEAN, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_ortak_alan_kurali_kaydet(TEXT, TEXT, TEXT, TEXT, INT, BIGINT, BOOLEAN, TEXT) TO service_role;

-- ============================================================================
-- RPC: Yatirimci malik coklu bolum toplam ozeti
-- ============================================================================
CREATE OR REPLACE FUNCTION app_kisi_yatirimci_ozet(
  p_yapi_id TEXT,
  p_kisi_id TEXT
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_bolum_sayisi INT := 0;
  v_acik_borc BIGINT := 0;
BEGIN
  SELECT COUNT(DISTINCT birim_id) INTO v_bolum_sayisi
  FROM kisi_roller
  WHERE yapi_id = p_yapi_id
    AND kisi_id = p_kisi_id
    AND birim_tipi = 'bolum'
    AND aktif_mi = TRUE;

  SELECT COALESCE(SUM(kalan_tutar_kurus), 0) INTO v_acik_borc
  FROM tahakkuklar
  WHERE yapi_id = p_yapi_id
    AND hedef_id = p_kisi_id
    AND durum = 'acik';

  RETURN jsonb_build_object(
    'bolumSayisi', v_bolum_sayisi,
    'toplamAcikBorcKurus', v_acik_borc
  );
END;
$$;
REVOKE ALL ON FUNCTION app_kisi_yatirimci_ozet(TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_kisi_yatirimci_ozet(TEXT, TEXT) TO service_role;

-- ============================================================================
-- RPC: Mukerrer tedarikci faturasi kontrolu
-- ============================================================================
CREATE OR REPLACE FUNCTION app_tedarikci_fatura_mukerrer_kontrol(
  p_yapi_id TEXT,
  p_hedef_adi TEXT,
  p_tutar_kurus BIGINT
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_adet INT := 0;
BEGIN
  SELECT COUNT(*) INTO v_adet
  FROM tahakkuklar
  WHERE yapi_id = p_yapi_id
    AND tip = 'gider'
    AND tutar_kurus = p_tutar_kurus
    AND lower(hedef_adi) = lower(trim(p_hedef_adi));

  RETURN jsonb_build_object('mukerrerVarMi', (v_adet > 0), 'eslesenAdet', v_adet);
END;
$$;
REVOKE ALL ON FUNCTION app_tedarikci_fatura_mukerrer_kontrol(TEXT, TEXT, BIGINT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_tedarikci_fatura_mukerrer_kontrol(TEXT, TEXT, BIGINT) TO service_role;

-- ============================================================================
-- RPC: Hedefli duyuru olustur (tum / blok / malik / kiraci / borclu)
-- ============================================================================
CREATE OR REPLACE FUNCTION app_duyuru_hedefli_olustur(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_baslik TEXT,
  p_icerik TEXT,
  p_hedef_kitle TEXT DEFAULT 'tum'
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_id TEXT := 'duy_' || replace(gen_random_uuid()::TEXT, '-', '');
BEGIN
  INSERT INTO duyurular (id, yapi_id, baslik, icerik, hedef_kitle, olusturan_kullanici_id)
  VALUES (v_id, p_yapi_id, trim(p_baslik), trim(p_icerik), p_hedef_kitle, p_actor_uid);
  RETURN jsonb_build_object('id', v_id, 'hedefKitle', p_hedef_kitle);
END;
$$;
REVOKE ALL ON FUNCTION app_duyuru_hedefli_olustur(TEXT, TEXT, TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_duyuru_hedefli_olustur(TEXT, TEXT, TEXT, TEXT, TEXT) TO service_role;
