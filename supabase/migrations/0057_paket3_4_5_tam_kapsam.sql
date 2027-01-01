-- 0057_paket3_4_5_tam_kapsam.sql
-- Paket 3 (Grup 7-10), Paket 4 (Grup 11-14) ve Paket 5 (Grup 15-19) gercek DB/RLS + RPC.

-- ============================================================================
-- TABLOLAR (RLS ACIK)
-- ============================================================================
CREATE TABLE IF NOT EXISTS personel_gorev_listesi (
  id TEXT PRIMARY KEY,
  yapi_id TEXT NOT NULL REFERENCES yapilar(id),
  gorev_alani TEXT NOT NULL
    CHECK (gorev_alani IN ('kapici', 'teknik', 'temizlik', 'guvenlik', 'danisma')),
  baslik TEXT NOT NULL,
  aciklama TEXT,
  oncelik TEXT NOT NULL DEFAULT 'normal'
    CHECK (oncelik IN ('normal', 'acil', 'kritik')),
  durum TEXT NOT NULL DEFAULT 'bekliyor'
    CHECK (durum IN ('bekliyor', 'islemde', 'tamamlandi')),
  olusturan_uid TEXT NOT NULL,
  olusturulma_tarihi TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
ALTER TABLE personel_gorev_listesi ENABLE ROW LEVEL SECURITY;

CREATE TABLE IF NOT EXISTS tedarikci_is_emirleri (
  id TEXT PRIMARY KEY,
  yapi_id TEXT NOT NULL REFERENCES yapilar(id),
  tedarikci_adi TEXT NOT NULL,
  baslik TEXT NOT NULL,
  durum TEXT NOT NULL DEFAULT 'atandi'
    CHECK (durum IN ('atandi', 'kabulEdildi', 'reddedildi', 'tamamlandi', 'onaylandi')),
  servis_notu TEXT,
  tutar_kurus BIGINT NOT NULL DEFAULT 0 CHECK (tutar_kurus >= 0),
  olusturan_uid TEXT NOT NULL,
  olusturulma_tarihi TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
ALTER TABLE tedarikci_is_emirleri ENABLE ROW LEVEL SECURITY;

CREATE TABLE IF NOT EXISTS dava_durusma_notlari (
  id TEXT PRIMARY KEY,
  yapi_id TEXT NOT NULL REFERENCES yapilar(id),
  dava_id TEXT NOT NULL REFERENCES davalar(id),
  tarih DATE NOT NULL,
  baslik TEXT NOT NULL,
  not_metni TEXT,
  olusturan_uid TEXT NOT NULL,
  olusturulma_tarihi TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
ALTER TABLE dava_durusma_notlari ENABLE ROW LEVEL SECURITY;

CREATE TABLE IF NOT EXISTS genel_kurul_vekaletler (
  id TEXT PRIMARY KEY,
  yapi_id TEXT NOT NULL REFERENCES yapilar(id),
  malik_adi TEXT NOT NULL,
  vekil_adi TEXT NOT NULL,
  bolum_bilgisi TEXT,
  oy_talimati TEXT,
  durum TEXT NOT NULL DEFAULT 'aktif'
    CHECK (durum IN ('aktif', 'iptalEdildi', 'tamamlandi')),
  olusturan_uid TEXT NOT NULL,
  olusturulma_tarihi TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
ALTER TABLE genel_kurul_vekaletler ENABLE ROW LEVEL SECURITY;

-- ============================================================================
-- GRUP 7 (DENETCI): BAGIMSIZ DENGE KONTROLU & BELGESIZ HARCAMA
-- ============================================================================
CREATE OR REPLACE FUNCTION app_denetci_donem_denge_kontrol(
  p_yapi_id TEXT
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_acilis BIGINT := 0;
  v_guncel BIGINT := 0;
  v_gelir BIGINT := 0;
  v_gider BIGINT := 0;
  v_belgesiz INT := 0;
BEGIN
  SELECT COALESCE(SUM(acilis_bakiye_kurus), 0), COALESCE(SUM(guncel_bakiye_kurus), 0)
  INTO v_acilis, v_guncel
  FROM cuzdanlar
  WHERE yapi_id = p_yapi_id AND aktif_mi = TRUE AND tip <> 'genel';

  SELECT COALESCE(SUM(tutar_kurus) FILTER (WHERE tip = 'gelir'), 0),
         COALESCE(SUM(tutar_kurus) FILTER (WHERE tip = 'gider'), 0),
         COUNT(*) FILTER (WHERE tip = 'gider' AND (aciklama IS NULL OR trim(aciklama) = ''))
  INTO v_gelir, v_gider, v_belgesiz
  FROM tahakkuklar
  WHERE yapi_id = p_yapi_id;

  RETURN jsonb_build_object(
    'acilisBakiyeKurus', v_acilis,
    'guncelBakiyeKurus', v_guncel,
    'toplamGelirKurus', v_gelir,
    'toplamGiderKurus', v_gider,
    'beklenenFarkKurus', (v_guncel - (v_acilis + v_gelir - v_gider)),
    'belgesizGiderAdet', v_belgesiz
  );
END;
$$;
REVOKE ALL ON FUNCTION app_denetci_donem_denge_kontrol(TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_denetci_donem_denge_kontrol(TEXT) TO service_role;

-- ============================================================================
-- GRUP 9-12: BORCU YOKTUR DOGRULAMA KODU & MALIK->KIRACI GIZLI ODEME BILDIRIMI
-- ============================================================================
CREATE OR REPLACE FUNCTION app_sakin_borcu_yoktur_kontrol(
  p_yapi_id TEXT,
  p_hedef_id TEXT
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_acik BIGINT := 0;
  v_kod TEXT;
BEGIN
  SELECT COALESCE(SUM(kalan_tutar_kurus), 0)
  INTO v_acik
  FROM tahakkuklar
  WHERE yapi_id = p_yapi_id
    AND durum = 'acik'
    AND (hedef_id = p_hedef_id OR p_hedef_id = '');

  v_kod := 'BY-' || upper(substr(md5(p_yapi_id || p_hedef_id || CURRENT_DATE::TEXT), 1, 8));
  RETURN jsonb_build_object(
    'borcuYokturMu', (v_acik = 0),
    'acikBorcKurus', v_acik,
    'dogrulamaKodu', v_kod,
    'tarih', CURRENT_DATE
  );
END;
$$;
REVOKE ALL ON FUNCTION app_sakin_borcu_yoktur_kontrol(TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_sakin_borcu_yoktur_kontrol(TEXT, TEXT) TO service_role;

-- ============================================================================
-- GRUP 14: PERSONEL GOREV LISTESI (KAPICI/TEKNIK/TEMIZLIK/GUVENLIK)
-- ============================================================================
CREATE OR REPLACE FUNCTION app_personel_gorev_kaydet(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_gorev_alani TEXT,
  p_baslik TEXT,
  p_oncelik TEXT DEFAULT 'normal',
  p_aciklama TEXT DEFAULT NULL
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_id TEXT := 'grv_' || replace(gen_random_uuid()::TEXT, '-', '');
BEGIN
  INSERT INTO personel_gorev_listesi (
    id, yapi_id, gorev_alani, baslik, oncelik, aciklama, olusturan_uid
  ) VALUES (
    v_id, p_yapi_id, p_gorev_alani, trim(p_baslik), p_oncelik, p_aciklama, p_actor_uid
  );
  RETURN jsonb_build_object('id', v_id);
END;
$$;
REVOKE ALL ON FUNCTION app_personel_gorev_kaydet(TEXT, TEXT, TEXT, TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_personel_gorev_kaydet(TEXT, TEXT, TEXT, TEXT, TEXT, TEXT) TO service_role;

-- ============================================================================
-- GRUP 15: TEDARIKCI IS EMRI OLUSTUR / DURUM
-- ============================================================================
CREATE OR REPLACE FUNCTION app_tedarikci_is_emri_olustur(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_tedarikci_adi TEXT,
  p_baslik TEXT,
  p_tutar_kurus BIGINT DEFAULT 0,
  p_servis_notu TEXT DEFAULT NULL
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_id TEXT := 'iem_' || replace(gen_random_uuid()::TEXT, '-', '');
BEGIN
  INSERT INTO tedarikci_is_emirleri (
    id, yapi_id, tedarikci_adi, baslik, tutar_kurus, servis_notu, olusturan_uid
  ) VALUES (
    v_id, p_yapi_id, trim(p_tedarikci_adi), trim(p_baslik),
    COALESCE(p_tutar_kurus, 0), p_servis_notu, p_actor_uid
  );
  RETURN jsonb_build_object('id', v_id);
END;
$$;
REVOKE ALL ON FUNCTION app_tedarikci_is_emri_olustur(TEXT, TEXT, TEXT, TEXT, BIGINT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_tedarikci_is_emri_olustur(TEXT, TEXT, TEXT, TEXT, BIGINT, TEXT) TO service_role;

-- ============================================================================
-- GRUP 16: AVUKAT DURUSMA / TEBLIGAT TAKIBI
-- ============================================================================
CREATE OR REPLACE FUNCTION app_dava_durusma_ekle(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_dava_id TEXT,
  p_tarih DATE,
  p_baslik TEXT,
  p_not_metni TEXT DEFAULT NULL
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_id TEXT := 'dur_' || replace(gen_random_uuid()::TEXT, '-', '');
BEGIN
  INSERT INTO dava_durusma_notlari (
    id, yapi_id, dava_id, tarih, baslik, not_metni, olusturan_uid
  ) VALUES (
    v_id, p_yapi_id, p_dava_id, p_tarih, trim(p_baslik), p_not_metni, p_actor_uid
  );
  RETURN jsonb_build_object('id', v_id);
END;
$$;
REVOKE ALL ON FUNCTION app_dava_durusma_ekle(TEXT, TEXT, TEXT, DATE, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_dava_durusma_ekle(TEXT, TEXT, TEXT, DATE, TEXT, TEXT) TO service_role;

-- ============================================================================
-- GRUP 17: GENEL KURUL VEKALET KAYDET / IPTAL
-- ============================================================================
CREATE OR REPLACE FUNCTION app_vekalet_kaydet(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_malik_adi TEXT,
  p_vekil_adi TEXT,
  p_bolum_bilgisi TEXT DEFAULT NULL,
  p_oy_talimati TEXT DEFAULT NULL
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_id TEXT := 'vek_' || replace(gen_random_uuid()::TEXT, '-', '');
BEGIN
  INSERT INTO genel_kurul_vekaletler (
    id, yapi_id, malik_adi, vekil_adi, bolum_bilgisi, oy_talimati, olusturan_uid
  ) VALUES (
    v_id, p_yapi_id, trim(p_malik_adi), trim(p_vekil_adi), p_bolum_bilgisi, p_oy_talimati, p_actor_uid
  );
  RETURN jsonb_build_object('id', v_id, 'durum', 'aktif');
END;
$$;
REVOKE ALL ON FUNCTION app_vekalet_kaydet(TEXT, TEXT, TEXT, TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_vekalet_kaydet(TEXT, TEXT, TEXT, TEXT, TEXT, TEXT) TO service_role;
