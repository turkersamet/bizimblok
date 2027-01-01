-- 0059_grup1_2_tam_kapanis.sql
-- Grup 1 ve Grup 2 kalan gercek DB/RLS + RPC ihtiyaclari.

-- 1. Personel izin / rapor / mesai / kidem takip tablosu
CREATE TABLE IF NOT EXISTS personel_izin_kayitlari (
  id TEXT PRIMARY KEY,
  yapi_id TEXT NOT NULL REFERENCES yapilar(id),
  personel_adi TEXT NOT NULL,
  tur TEXT NOT NULL CHECK (tur IN ('yillikIzin', 'rapor', 'bayramMesai', 'kidemKarsilik')),
  baslangic_tarihi DATE NOT NULL,
  bitis_tarihi DATE,
  tutar_kurus BIGINT NOT NULL DEFAULT 0 CHECK (tutar_kurus >= 0),
  aciklama TEXT,
  olusturan_uid TEXT NOT NULL,
  olusturulma_tarihi TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
ALTER TABLE personel_izin_kayitlari ENABLE ROW LEVEL SECURITY;

-- 2. Ek butce / yedek akce kullanimi karar ve gerekce kaydi
CREATE OR REPLACE FUNCTION app_ek_butce_kaydet(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_karar_no TEXT,
  p_tutar_kurus BIGINT,
  p_gerekce TEXT,
  p_fon_turu TEXT DEFAULT 'yedekAkce'
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_id TEXT := 'ekb_' || replace(gen_random_uuid()::TEXT, '-', '');
BEGIN
  IF p_tutar_kurus <= 0 THEN
    RAISE EXCEPTION 'Ek butce tutari sifirdan buyuk olmalidir.';
  END IF;

  INSERT INTO isletme_projeleri (
    id, yapi_id, yapi_adi, yonetici_id, karar_id, kesinlesti_mi, ek_mi,
    donem_baslangici, donem_bitisi, detaylar, aktif_mi
  ) VALUES (
    v_id, p_yapi_id, p_yapi_id, p_actor_uid, NULLIF(trim(p_karar_no), ''), TRUE, TRUE,
    CURRENT_DATE, (CURRENT_DATE + INTERVAL '1 year')::DATE,
    trim(p_gerekce) || ' | Fon: ' || p_fon_turu || ' | TutarKurus: ' || p_tutar_kurus::TEXT,
    TRUE
  );

  INSERT INTO denetim_kayitlari (
    id, yapi_id, koleksiyon, dokuman_id, islem_tipi, yapan_kullanici_id, yeni_ozet
  ) VALUES (
    'den_' || replace(gen_random_uuid()::TEXT, '-', ''),
    p_yapi_id, 'isletme_projeleri', v_id, 'create', p_actor_uid,
    jsonb_build_object('kararNo', p_karar_no, 'tutarKurus', p_tutar_kurus, 'fonTuru', p_fon_turu, 'gerekce', p_gerekce)
  );
  RETURN jsonb_build_object('id', v_id, 'kararNo', p_karar_no, 'tutarKurus', p_tutar_kurus);
END;
$$;
REVOKE ALL ON FUNCTION app_ek_butce_kaydet(TEXT, TEXT, TEXT, BIGINT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_ek_butce_kaydet(TEXT, TEXT, TEXT, BIGINT, TEXT, TEXT) TO service_role;

-- 3. Fon ayrimi ozeti (isletme / yedekAkce / demirbas / kidemTazminati)
CREATE OR REPLACE FUNCTION app_fon_ayrim_ozeti(
  p_yapi_id TEXT
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  RETURN jsonb_build_object(
    'isletmeKurus', COALESCE((SELECT SUM(guncel_bakiye_kurus) FROM cuzdanlar WHERE yapi_id = p_yapi_id AND aktif_mi = TRUE AND tip <> 'genel' AND fon_turu = 'isletme'), 0),
    'yedekAkceKurus', COALESCE((SELECT SUM(guncel_bakiye_kurus) FROM cuzdanlar WHERE yapi_id = p_yapi_id AND aktif_mi = TRUE AND tip <> 'genel' AND fon_turu = 'yedekAkce'), 0),
    'demirbasKurus', COALESCE((SELECT SUM(guncel_bakiye_kurus) FROM cuzdanlar WHERE yapi_id = p_yapi_id AND aktif_mi = TRUE AND tip <> 'genel' AND fon_turu = 'demirbas'), 0),
    'kidemTazminatiKurus', COALESCE((SELECT SUM(guncel_bakiye_kurus) FROM cuzdanlar WHERE yapi_id = p_yapi_id AND aktif_mi = TRUE AND tip <> 'genel' AND fon_turu = 'kidemTazminati'), 0)
  );
END;
$$;
REVOKE ALL ON FUNCTION app_fon_ayrim_ozeti(TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_fon_ayrim_ozeti(TEXT) TO service_role;

-- 4. Gecikmis ve yaklasan tedarikci faturalari ozeti
CREATE OR REPLACE FUNCTION app_gecikmis_tedarikci_faturalari(
  p_yapi_id TEXT
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_gecikmis BIGINT := 0;
  v_gecikmis_adet INT := 0;
  v_yaklasan BIGINT := 0;
  v_yaklasan_adet INT := 0;
BEGIN
  SELECT
    COALESCE(SUM(kalan_tutar_kurus) FILTER (WHERE vade_tarihi::DATE < CURRENT_DATE), 0),
    COUNT(*) FILTER (WHERE vade_tarihi::DATE < CURRENT_DATE),
    COALESCE(SUM(kalan_tutar_kurus) FILTER (WHERE vade_tarihi::DATE BETWEEN CURRENT_DATE AND (CURRENT_DATE + 7)), 0),
    COUNT(*) FILTER (WHERE vade_tarihi::DATE BETWEEN CURRENT_DATE AND (CURRENT_DATE + 7))
  INTO v_gecikmis, v_gecikmis_adet, v_yaklasan, v_yaklasan_adet
  FROM tahakkuklar
  WHERE yapi_id = p_yapi_id
    AND tip = 'gider'
    AND durum = 'acik'
    AND vade_tarihi IS NOT NULL;

  RETURN jsonb_build_object(
    'gecikmisTutarKurus', v_gecikmis,
    'gecikmisAdet', v_gecikmis_adet,
    'yaklasan7GunTutarKurus', v_yaklasan,
    'yaklasan7GunAdet', v_yaklasan_adet
  );
END;
$$;
REVOKE ALL ON FUNCTION app_gecikmis_tedarikci_faturalari(TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_gecikmis_tedarikci_faturalari(TEXT) TO service_role;

-- 5. Resmi kurum / denetci inceleme paketi ozeti
CREATE OR REPLACE FUNCTION app_resmi_inceleme_paketi(
  p_yapi_id TEXT,
  p_baslangic DATE,
  p_bitis DATE
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  RETURN jsonb_build_object(
    'baslangic', p_baslangic,
    'bitis', p_bitis,
    'tahakkukSayisi', (SELECT COUNT(*) FROM tahakkuklar WHERE yapi_id = p_yapi_id AND olusturulma_tarihi::DATE BETWEEN p_baslangic AND p_bitis),
    'tahsilatSayisi', (SELECT COUNT(*) FROM tahsilatlar WHERE yapi_id = p_yapi_id AND olusturulma_tarihi::DATE BETWEEN p_baslangic AND p_bitis),
    'kararSayisi', (SELECT COUNT(*) FROM kararlar WHERE yapi_id = p_yapi_id AND olusturulma_tarihi::DATE BETWEEN p_baslangic AND p_bitis),
    'belgeSayisi', (SELECT COUNT(*) FROM belgeler WHERE yapi_id = p_yapi_id AND olusturulma_tarihi::DATE BETWEEN p_baslangic AND p_bitis),
    'denetimSayisi', (SELECT COUNT(*) FROM denetim_kayitlari WHERE yapi_id = p_yapi_id AND olusturulma_tarihi::DATE BETWEEN p_baslangic AND p_bitis)
  );
END;
$$;
REVOKE ALL ON FUNCTION app_resmi_inceleme_paketi(TEXT, DATE, DATE) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_resmi_inceleme_paketi(TEXT, DATE, DATE) TO service_role;

-- 6. Personel izin / rapor / kidem kaydet & listele
CREATE OR REPLACE FUNCTION app_personel_izin_kaydet(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_personel_adi TEXT,
  p_tur TEXT,
  p_baslangic DATE,
  p_bitis DATE DEFAULT NULL,
  p_tutar_kurus BIGINT DEFAULT 0,
  p_aciklama TEXT DEFAULT NULL
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_id TEXT := 'izn_' || replace(gen_random_uuid()::TEXT, '-', '');
BEGIN
  INSERT INTO personel_izin_kayitlari (
    id, yapi_id, personel_adi, tur, baslangic_tarihi, bitis_tarihi,
    tutar_kurus, aciklama, olusturan_uid
  ) VALUES (
    v_id, p_yapi_id, trim(p_personel_adi), p_tur, p_baslangic, p_bitis,
    COALESCE(p_tutar_kurus, 0), p_aciklama, p_actor_uid
  );
  RETURN jsonb_build_object('id', v_id);
END;
$$;
REVOKE ALL ON FUNCTION app_personel_izin_kaydet(TEXT, TEXT, TEXT, TEXT, DATE, DATE, BIGINT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_personel_izin_kaydet(TEXT, TEXT, TEXT, TEXT, DATE, DATE, BIGINT, TEXT) TO service_role;

-- 7. Telefon degisikliginde eski bekleyen davetleri iptal edip guncelle
CREATE OR REPLACE FUNCTION app_telefon_guncelle_davet_iptal(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_kisi_id TEXT,
  p_yeni_telefon TEXT
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_iptal INT := 0;
BEGIN
  UPDATE kisi_davetler
  SET durum = 'iptalEdildi'
  WHERE yapi_id = p_yapi_id
    AND kisi_id = p_kisi_id
    AND durum = 'bekliyor';
  GET DIAGNOSTICS v_iptal = ROW_COUNT;

  UPDATE kisiler
  SET birincil_iletisim = trim(p_yeni_telefon)
  WHERE id = p_kisi_id;

  INSERT INTO denetim_kayitlari (
    id, yapi_id, koleksiyon, dokuman_id, islem_tipi, yapan_kullanici_id, yeni_ozet
  ) VALUES (
    'den_' || replace(gen_random_uuid()::TEXT, '-', ''),
    p_yapi_id, 'kisiler', p_kisi_id, 'update', p_actor_uid,
    jsonb_build_object('iptalEdilenDavet', v_iptal)
  );
  RETURN jsonb_build_object('ok', TRUE, 'iptalEdilenDavet', v_iptal);
END;
$$;
REVOKE ALL ON FUNCTION app_telefon_guncelle_davet_iptal(TEXT, TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_telefon_guncelle_davet_iptal(TEXT, TEXT, TEXT, TEXT) TO service_role;
