-- 0062_paket_c_personel_guvenlik.sql
-- Paket C: Personel, Kapici, Teknik, Temizlik ve Guvenlik operasyonu (Grup 14).

CREATE TABLE IF NOT EXISTS personel_vardiya_devirleri (
  id TEXT PRIMARY KEY,
  yapi_id TEXT NOT NULL REFERENCES yapilar(id),
  devreden_adi TEXT NOT NULL,
  devralan_adi TEXT,
  acik_olaylar TEXT,
  emanet_ozeti TEXT,
  arizali_ekipman TEXT,
  olusturan_uid TEXT NOT NULL,
  olusturulma_tarihi TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
ALTER TABLE personel_vardiya_devirleri ENABLE ROW LEVEL SECURITY;

CREATE TABLE IF NOT EXISTS kargo_emanet_kayitlari (
  id TEXT PRIMARY KEY,
  yapi_id TEXT NOT NULL REFERENCES yapilar(id),
  hedef_daire TEXT NOT NULL,
  tur TEXT NOT NULL CHECK (tur IN ('kargo', 'emanet', 'kayipEsya')),
  aciklama TEXT NOT NULL,
  teslim_edildi_mi BOOLEAN NOT NULL DEFAULT FALSE,
  olusturan_uid TEXT NOT NULL,
  olusturulma_tarihi TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
ALTER TABLE kargo_emanet_kayitlari ENABLE ROW LEVEL SECURITY;

CREATE TABLE IF NOT EXISTS teknik_olcum_kayitlari (
  id TEXT PRIMARY KEY,
  yapi_id TEXT NOT NULL REFERENCES yapilar(id),
  alan TEXT NOT NULL,
  olcum_tipi TEXT NOT NULL,
  deger TEXT NOT NULL,
  not_metni TEXT,
  olusturan_uid TEXT NOT NULL,
  olusturulma_tarihi TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
ALTER TABLE teknik_olcum_kayitlari ENABLE ROW LEVEL SECURITY;

CREATE TABLE IF NOT EXISTS temizlik_stok_bildirimleri (
  id TEXT PRIMARY KEY,
  yapi_id TEXT NOT NULL REFERENCES yapilar(id),
  malzeme_adi TEXT NOT NULL,
  miktar_notu TEXT,
  durum TEXT NOT NULL DEFAULT 'eksik' CHECK (durum IN ('eksik', 'siparisEdildi', 'teminEdildi')),
  olusturan_uid TEXT NOT NULL,
  olusturulma_tarihi TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
ALTER TABLE temizlik_stok_bildirimleri ENABLE ROW LEVEL SECURITY;

CREATE OR REPLACE FUNCTION app_personel_vardiya_devir_kaydet(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_devreden_adi TEXT,
  p_devralan_adi TEXT DEFAULT NULL,
  p_acik_olaylar TEXT DEFAULT NULL,
  p_emanet_ozeti TEXT DEFAULT NULL,
  p_arizali_ekipman TEXT DEFAULT NULL
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_id TEXT := 'vrd_' || replace(gen_random_uuid()::TEXT, '-', '');
BEGIN
  INSERT INTO personel_vardiya_devirleri (
    id, yapi_id, devreden_adi, devralan_adi, acik_olaylar,
    emanet_ozeti, arizali_ekipman, olusturan_uid
  ) VALUES (
    v_id, p_yapi_id, trim(p_devreden_adi), p_devralan_adi, p_acik_olaylar,
    p_emanet_ozeti, p_arizali_ekipman, p_actor_uid
  );
  RETURN jsonb_build_object('id', v_id);
END;
$$;
REVOKE ALL ON FUNCTION app_personel_vardiya_devir_kaydet(TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_personel_vardiya_devir_kaydet(TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, TEXT) TO service_role;

CREATE OR REPLACE FUNCTION app_kargo_emanet_kaydet(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_hedef_daire TEXT,
  p_tur TEXT,
  p_aciklama TEXT
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_id TEXT := 'krg_' || replace(gen_random_uuid()::TEXT, '-', '');
BEGIN
  INSERT INTO kargo_emanet_kayitlari (id, yapi_id, hedef_daire, tur, aciklama, olusturan_uid)
  VALUES (v_id, p_yapi_id, trim(p_hedef_daire), p_tur, trim(p_aciklama), p_actor_uid);
  RETURN jsonb_build_object('id', v_id);
END;
$$;
REVOKE ALL ON FUNCTION app_kargo_emanet_kaydet(TEXT, TEXT, TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_kargo_emanet_kaydet(TEXT, TEXT, TEXT, TEXT, TEXT) TO service_role;

CREATE OR REPLACE FUNCTION app_teknik_olcum_kaydet(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_alan TEXT,
  p_olcum_tipi TEXT,
  p_deger TEXT,
  p_not_metni TEXT DEFAULT NULL
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_id TEXT := 'tek_' || replace(gen_random_uuid()::TEXT, '-', '');
BEGIN
  INSERT INTO teknik_olcum_kayitlari (id, yapi_id, alan, olcum_tipi, deger, not_metni, olusturan_uid)
  VALUES (v_id, p_yapi_id, trim(p_alan), trim(p_olcum_tipi), trim(p_deger), p_not_metni, p_actor_uid);
  RETURN jsonb_build_object('id', v_id);
END;
$$;
REVOKE ALL ON FUNCTION app_teknik_olcum_kaydet(TEXT, TEXT, TEXT, TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_teknik_olcum_kaydet(TEXT, TEXT, TEXT, TEXT, TEXT, TEXT) TO service_role;

CREATE OR REPLACE FUNCTION app_temizlik_stok_bildir(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_malzeme_adi TEXT,
  p_miktar_notu TEXT DEFAULT NULL
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_id TEXT := 'stk_' || replace(gen_random_uuid()::TEXT, '-', '');
BEGIN
  INSERT INTO temizlik_stok_bildirimleri (id, yapi_id, malzeme_adi, miktar_notu, olusturan_uid)
  VALUES (v_id, p_yapi_id, trim(p_malzeme_adi), p_miktar_notu, p_actor_uid);
  RETURN jsonb_build_object('id', v_id);
END;
$$;
REVOKE ALL ON FUNCTION app_temizlik_stok_bildir(TEXT, TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_temizlik_stok_bildir(TEXT, TEXT, TEXT, TEXT) TO service_role;
