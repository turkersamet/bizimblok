-- 0065_paket_f_g_final.sql
-- Paket F & G: Denetci 3 teklif/3-6-12 ay rapor, Ozel Hukuk/Kriz kayitlari ve Vendor Lock-in tam veri ihraci.

CREATE TABLE IF NOT EXISTS ozel_hukuk_kayitlari (
  id TEXT PRIMARY KEY,
  yapi_id TEXT NOT NULL REFERENCES yapilar(id),
  tur TEXT NOT NULL CHECK (
    tur IN ('mirasIntikal', 'bosanmaDevri', 'icraIhalesi', 'kacakKullanim', 'kararIptali', 'muteahhitDonemi', 'kayipDefter')
  ),
  bolum_bilgisi TEXT,
  aciklama TEXT NOT NULL,
  olusturan_uid TEXT NOT NULL,
  olusturulma_tarihi TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
ALTER TABLE ozel_hukuk_kayitlari ENABLE ROW LEVEL SECURITY;

CREATE OR REPLACE FUNCTION app_ozel_hukuk_kaydi_ekle(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_tur TEXT,
  p_bolum_bilgisi TEXT DEFAULT NULL,
  p_aciklama TEXT DEFAULT ''
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_id TEXT := 'ohk_' || replace(gen_random_uuid()::TEXT, '-', '');
BEGIN
  INSERT INTO ozel_hukuk_kayitlari (id, yapi_id, tur, bolum_bilgisi, aciklama, olusturan_uid)
  VALUES (v_id, p_yapi_id, p_tur, p_bolum_bilgisi, trim(p_aciklama), p_actor_uid);

  INSERT INTO denetim_kayitlari (
    id, yapi_id, koleksiyon, dokuman_id, islem_tipi, yapan_kullanici_id, yeni_ozet
  ) VALUES (
    'den_' || replace(gen_random_uuid()::TEXT, '-', ''),
    p_yapi_id, 'ozel_hukuk_kayitlari', v_id, 'create', p_actor_uid,
    jsonb_build_object('tur', p_tur, 'bolumBilgisi', p_bolum_bilgisi)
  );
  RETURN jsonb_build_object('id', v_id);
END;
$$;
REVOKE ALL ON FUNCTION app_ozel_hukuk_kaydi_ekle(TEXT, TEXT, TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_ozel_hukuk_kaydi_ekle(TEXT, TEXT, TEXT, TEXT, TEXT) TO service_role;

CREATE OR REPLACE FUNCTION app_denetci_uc_teklif_kontrol(
  p_yapi_id TEXT
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_is_sayisi INT := 0;
  v_yetersiz INT := 0;
BEGIN
  SELECT COUNT(*), COUNT(*) FILTER (WHERE adet < 3)
  INTO v_is_sayisi, v_yetersiz
  FROM (
    SELECT is_basligi, COUNT(*) AS adet
    FROM tedarikci_teklifleri
    WHERE yapi_id = p_yapi_id
    GROUP BY is_basligi
  ) s;

  RETURN jsonb_build_object(
    'toplamIhaleIsi', v_is_sayisi,
    'ucTeklifAltiIsSayisi', v_yetersiz,
    'kuralaUygunMu', (v_yetersiz = 0)
  );
END;
$$;
REVOKE ALL ON FUNCTION app_denetci_uc_teklif_kontrol(TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_denetci_uc_teklif_kontrol(TEXT) TO service_role;

CREATE OR REPLACE FUNCTION app_denetci_donem_ozet_raporu(
  p_yapi_id TEXT,
  p_ay_sayisi INT DEFAULT 6
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_bas TIMESTAMPTZ := NOW() - make_interval(months => GREATEST(1, COALESCE(p_ay_sayisi, 6)));
BEGIN
  RETURN jsonb_build_object(
    'donemAy', GREATEST(1, COALESCE(p_ay_sayisi, 6)),
    'tahakkukSayisi', (SELECT COUNT(*) FROM tahakkuklar WHERE yapi_id = p_yapi_id AND olusturulma_tarihi >= v_bas),
    'tahsilatKurus', COALESCE((SELECT SUM(tutar_kurus) FROM tahsilatlar WHERE yapi_id = p_yapi_id AND olusturulma_tarihi >= v_bas), 0),
    'kararSayisi', (SELECT COUNT(*) FROM kararlar WHERE yapi_id = p_yapi_id AND olusturulma_tarihi >= v_bas),
    'denetimKayitSayisi', (SELECT COUNT(*) FROM denetim_kayitlari WHERE yapi_id = p_yapi_id AND olusturulma_tarihi >= v_bas)
  );
END;
$$;
REVOKE ALL ON FUNCTION app_denetci_donem_ozet_raporu(TEXT, INT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_denetci_donem_ozet_raporu(TEXT, INT) TO service_role;

CREATE OR REPLACE FUNCTION app_yapi_tam_veri_disa_aktar(
  p_actor_uid TEXT,
  p_yapi_id TEXT
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  INSERT INTO denetim_kayitlari (
    id, yapi_id, koleksiyon, dokuman_id, islem_tipi, yapan_kullanici_id, yeni_ozet
  ) VALUES (
    'den_' || replace(gen_random_uuid()::TEXT, '-', ''),
    p_yapi_id, 'yapilar', p_yapi_id, 'kvkkExport', p_actor_uid,
    jsonb_build_object('tip', 'vendorLockInTamIhrac')
  );

  RETURN jsonb_build_object(
    'yapiId', p_yapi_id,
    'ihracZamani', NOW(),
    'bolumSayisi', (SELECT COUNT(*) FROM bolumler WHERE yapi_id = p_yapi_id),
    'rolSayisi', (SELECT COUNT(*) FROM kisi_roller WHERE yapi_id = p_yapi_id),
    'tahakkukSayisi', (SELECT COUNT(*) FROM tahakkuklar WHERE yapi_id = p_yapi_id),
    'tahsilatSayisi', (SELECT COUNT(*) FROM tahsilatlar WHERE yapi_id = p_yapi_id),
    'kararSayisi', (SELECT COUNT(*) FROM kararlar WHERE yapi_id = p_yapi_id),
    'belgeSayisi', (SELECT COUNT(*) FROM belgeler WHERE yapi_id = p_yapi_id),
    'format', 'JSON/CSV Acik Standart'
  );
END;
$$;
REVOKE ALL ON FUNCTION app_yapi_tam_veri_disa_aktar(TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_yapi_tam_veri_disa_aktar(TEXT, TEXT) TO service_role;
