-- =============================================================================
-- Bizim Blok — Faz 4 (Tamamlama): Genel Kurul, Sayaç, Rezervasyon & Plaka Sorgu
-- =============================================================================

CREATE TABLE IF NOT EXISTS genel_kurullar (
  id TEXT PRIMARY KEY,
  yapi_id TEXT NOT NULL REFERENCES yapilar(id),
  baslik TEXT NOT NULL,
  toplanti_tarihi DATE NOT NULL,
  durum TEXT NOT NULL DEFAULT 'planlandi' CHECK (durum IN ('planlandi', 'tamamlandi', 'iptal')),
  olusturulma_tarihi TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

ALTER TABLE genel_kurullar ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS genel_kurullar_select ON genel_kurullar;
CREATE POLICY genel_kurullar_select ON genel_kurullar
  FOR SELECT USING (app_auth_uid() IS NOT NULL);

-- 1) Rezervasyon oluştur & karar ver
CREATE OR REPLACE FUNCTION app_rezervasyon_olustur(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_alan_adi TEXT,
  p_baslangic TIMESTAMPTZ,
  p_bitis TIMESTAMPTZ
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_kisi_id TEXT;
  v_id TEXT := 'rz_' || gen_random_uuid()::TEXT;
BEGIN
  SELECT kisi_id INTO v_kisi_id FROM kullanicilar WHERE id = p_actor_uid;
  IF v_kisi_id IS NULL THEN
    RAISE EXCEPTION 'KIMLIK_DOGRULANMADI: kişi kaydı bulunamadı';
  END IF;
  IF p_bitis <= p_baslangic THEN
    RAISE EXCEPTION 'DOSYA_GECERSIZ: bitiş zamanı başlangıçtan sonra olmalıdır';
  END IF;

  IF EXISTS (
    SELECT 1 FROM ortak_alan_rezervasyonlari
    WHERE yapi_id = p_yapi_id
      AND alan_adi = btrim(p_alan_adi)
      AND durum = 'onaylandi'
      AND tstzrange(baslangic, bitis, '[)') && tstzrange(p_baslangic, p_bitis, '[)')
  ) THEN
    RAISE EXCEPTION 'GECERSIZ_DURUM_GECISI: seçilen zaman aralığı dolu';
  END IF;

  INSERT INTO ortak_alan_rezervasyonlari (id, yapi_id, alan_adi, kisi_id, baslangic, bitis, durum)
  VALUES (v_id, p_yapi_id, btrim(p_alan_adi), v_kisi_id, p_baslangic, p_bitis, 'onayBekliyor');

  RETURN jsonb_build_object('ok', TRUE, 'rezervasyonId', v_id, 'durum', 'onayBekliyor');
END;
$$;

CREATE OR REPLACE FUNCTION app_rezervasyon_karar_ver(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_rezervasyon_id TEXT,
  p_durum TEXT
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
    RAISE EXCEPTION 'YETKI_YOK: rezervasyon kararı verme yetkiniz yok';
  END IF;

  UPDATE ortak_alan_rezervasyonlari SET durum = p_durum
  WHERE id = p_rezervasyon_id AND yapi_id = p_yapi_id;

  INSERT INTO denetim_kayitlari (
    id, yapi_id, koleksiyon, dokuman_id, islem_tipi, yapan_kullanici_id, yeni_ozet, kaynak_olusturulma_tarihi
  ) VALUES (
    'den_' || gen_random_uuid()::TEXT, p_yapi_id, 'ortak_alan_rezervasyonlari', p_rezervasyon_id,
    'reservationDecision', p_actor_uid,
    jsonb_build_object('id', p_rezervasyon_id, 'durum', p_durum),
    NOW()
  );

  RETURN jsonb_build_object('ok', TRUE, 'rezervasyonId', p_rezervasyon_id, 'durum', p_durum);
END;
$$;

-- 2) Sayaç dönemi oluştur
CREATE OR REPLACE FUNCTION app_sayac_donemi_olustur(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_donem_anahtari TEXT,
  p_sayac_tipi TEXT,
  p_toplam_tutar_kurus BIGINT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_id TEXT := 'sd_' || gen_random_uuid()::TEXT;
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM yapi_yetkileri y
    WHERE y.auth_uid = p_actor_uid AND y.yapi_id = p_yapi_id AND y.yonetici_aktif_mi = TRUE
  ) THEN
    RAISE EXCEPTION 'YETKI_YOK: sayaç dönemi ekleme yetkiniz yok';
  END IF;

  INSERT INTO sayac_dagitim_donemleri (id, yapi_id, donem_anahtari, sayac_tipi, toplam_tutar_kurus, durum)
  VALUES (v_id, p_yapi_id, p_donem_anahtari, p_sayac_tipi, p_toplam_tutar_kurus, 'taslak');

  RETURN jsonb_build_object('ok', TRUE, 'donemId', v_id);
END;
$$;

-- 3) Genel kurul oluştur
CREATE OR REPLACE FUNCTION app_genel_kurul_olustur(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_baslik TEXT,
  p_toplanti_tarihi DATE
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_id TEXT := 'gk_' || gen_random_uuid()::TEXT;
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM yapi_yetkileri y
    WHERE y.auth_uid = p_actor_uid AND y.yapi_id = p_yapi_id AND y.yonetici_aktif_mi = TRUE
  ) THEN
    RAISE EXCEPTION 'YETKI_YOK: genel kurul oluşturma yetkiniz yok';
  END IF;

  INSERT INTO genel_kurullar (id, yapi_id, baslik, toplanti_tarihi, durum)
  VALUES (v_id, p_yapi_id, btrim(p_baslik), p_toplanti_tarihi, 'planlandi');

  RETURN jsonb_build_object('ok', TRUE, 'genelKurulId', v_id);
END;
$$;

-- 4) Plaka sorgula (limit 5 + `plakaRead` audit log)
CREATE OR REPLACE FUNCTION app_plaka_sorgula(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_plaka TEXT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_norm TEXT := upper(regexp_replace(COALESCE(p_plaka, ''), '[\s-]+', '', 'g'));
  v_items JSONB;
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM yapi_yetkileri y
    WHERE y.auth_uid = p_actor_uid AND y.yapi_id = p_yapi_id
      AND (y.yonetici_aktif_mi = TRUE OR 'personel' = ANY(y.aktif_roller))
  ) THEN
    RAISE EXCEPTION 'YETKI_YOK: plaka sorgulama yetkiniz yok';
  END IF;

  SELECT COALESCE(jsonb_agg(jsonb_build_object(
    'id', id, 'ziyaretciAdi', ziyaretci_adi, 'plaka', plaka, 'girisZamani', giris_zamani
  )), '[]'::JSONB) INTO v_items
  FROM (
    SELECT id, ziyaretci_adi, plaka, giris_zamani
    FROM guvenlik_kayitlari
    WHERE yapi_id = p_yapi_id AND plaka ILIKE '%' || v_norm || '%'
    ORDER BY giris_zamani DESC
    LIMIT 5
  ) sub;

  INSERT INTO denetim_kayitlari (
    id, yapi_id, koleksiyon, dokuman_id, islem_tipi, yapan_kullanici_id, yeni_ozet, kaynak_olusturulma_tarihi
  ) VALUES (
    'den_' || gen_random_uuid()::TEXT, p_yapi_id, 'guvenlik_kayitlari', v_norm,
    'plakaRead', p_actor_uid,
    jsonb_build_object('sorgu', v_norm),
    NOW()
  );

  RETURN jsonb_build_object('ok', TRUE, 'items', v_items);
END;
$$;

REVOKE ALL ON FUNCTION app_rezervasyon_olustur(TEXT, TEXT, TEXT, TIMESTAMPTZ, TIMESTAMPTZ) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION app_rezervasyon_karar_ver(TEXT, TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION app_sayac_donemi_olustur(TEXT, TEXT, TEXT, TEXT, BIGINT) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION app_genel_kurul_olustur(TEXT, TEXT, TEXT, DATE) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION app_plaka_sorgula(TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;

GRANT EXECUTE ON FUNCTION app_rezervasyon_olustur(TEXT, TEXT, TEXT, TIMESTAMPTZ, TIMESTAMPTZ) TO service_role;
GRANT EXECUTE ON FUNCTION app_rezervasyon_karar_ver(TEXT, TEXT, TEXT, TEXT) TO service_role;
GRANT EXECUTE ON FUNCTION app_sayac_donemi_olustur(TEXT, TEXT, TEXT, TEXT, BIGINT) TO service_role;
GRANT EXECUTE ON FUNCTION app_genel_kurul_olustur(TEXT, TEXT, TEXT, DATE) TO service_role;
GRANT EXECUTE ON FUNCTION app_plaka_sorgula(TEXT, TEXT, TEXT) TO service_role;
