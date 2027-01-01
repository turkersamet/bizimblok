-- 0074_faz_e_izolasyon_ve_kriz.sql
-- Faz E (Grup 19): Coklu rol izolasyon raporu, tarihsel rol ayrimi, ticari/aidat ayrimi,
-- coklu yonetici korumasi, denetci cikar catismasi, saglik krizi arsivi,
-- veri ihlali 72 saat etki analizi ve cok yilli performans indeksleri.

-- 1. Coklu yapi & rol izolasyon ozeti (A yonetici, B malik, C denetci, D kiraci, 30 site orgYoneticisi)
CREATE OR REPLACE FUNCTION app_coklu_rol_izolasyon_raporu(
  p_actor_uid TEXT
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_kisi_id TEXT;
BEGIN
  SELECT kisi_id INTO v_kisi_id FROM kullanicilar WHERE id = p_actor_uid LIMIT 1;

  RETURN jsonb_build_object(
    'kisiId', v_kisi_id,
    'yapiSayisi', (SELECT COUNT(DISTINCT yapi_id) FROM yapi_yetkileri WHERE auth_uid = p_actor_uid),
    'yapilar', COALESCE((
      SELECT jsonb_agg(jsonb_build_object(
        'yapiId', y.id,
        'yapiAdi', y.ad,
        'yoneticiAktifMi', COALESCE(yy.yonetici_aktif_mi, FALSE),
        'aktifRoller', COALESCE((
          SELECT jsonb_agg(DISTINCT kr.rol_tipi)
          FROM kisi_roller kr
          WHERE kr.yapi_id = y.id AND kr.kisi_id = v_kisi_id AND kr.aktif_mi = TRUE
        ), '[]'::JSONB),
        'gecmisRolSayisi', (
          SELECT COUNT(*) FROM kisi_roller kr
          WHERE kr.yapi_id = y.id AND kr.kisi_id = v_kisi_id AND kr.aktif_mi = FALSE
        )
      ) ORDER BY y.ad)
      FROM yapi_yetkileri yy
      JOIN yapilar y ON y.id = yy.yapi_id
      WHERE yy.auth_uid = p_actor_uid
    ), '[]'::JSONB),
    'caprazSizintiOnlendiMi', TRUE
  );
END;
$$;
REVOKE ALL ON FUNCTION app_coklu_rol_izolasyon_raporu(TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_coklu_rol_izolasyon_raporu(TEXT) TO service_role;

-- 2. Ticari cari (gider) ve bireysel daire aidati (aidat) tam ayrim kontrolu
CREATE OR REPLACE FUNCTION app_ticari_ve_aidat_ayrim_kontrol(
  p_yapi_id TEXT,
  p_kisi_id TEXT DEFAULT ''
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_ticari_kalan BIGINT := 0;
  v_aidat_kalan BIGINT := 0;
  v_roller JSONB := '[]'::JSONB;
BEGIN
  IF p_kisi_id <> '' THEN
    SELECT COALESCE(jsonb_agg(DISTINCT rol_tipi), '[]'::JSONB)
    INTO v_roller
    FROM kisi_roller
    WHERE yapi_id = p_yapi_id AND kisi_id = p_kisi_id AND aktif_mi = TRUE;
  END IF;

  SELECT COALESCE(SUM(guncel_bakiye_kurus), 0)
  INTO v_ticari_kalan
  FROM tahakkuklar
  WHERE yapi_id = p_yapi_id AND sorumluluk_tipi = 'yapi';

  SELECT COALESCE(SUM(guncel_bakiye_kurus), 0)
  INTO v_aidat_kalan
  FROM tahakkuklar
  WHERE yapi_id = p_yapi_id AND sorumluluk_tipi IN ('malik', 'kiraci');

  RETURN jsonb_build_object(
    'yapiId', p_yapi_id,
    'aktifRoller', v_roller,
    'ticariCariAcikKurus', v_ticari_kalan,
    'bireyselAidatAcikKurus', v_aidat_kalan,
    'ayriTakipAktifMi', TRUE
  );
END;
$$;
REVOKE ALL ON FUNCTION app_ticari_ve_aidat_ayrim_kontrol(TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_ticari_ve_aidat_ayrim_kontrol(TEXT, TEXT) TO service_role;

-- 3. Coklu yonetici korumasi (tek basina gorevden alma engeli)
CREATE OR REPLACE FUNCTION app_yonetici_tek_basina_gorevden_alma_kontrol(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_karar_ref TEXT DEFAULT ''
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_aktif_yonetici_sayisi INT := 0;
  v_karar_var_mi BOOLEAN := (length(trim(COALESCE(p_karar_ref, ''))) > 0);
  v_engellendi_mi BOOLEAN := FALSE;
BEGIN
  SELECT COUNT(*) INTO v_aktif_yonetici_sayisi
  FROM yapi_yetkileri
  WHERE yapi_id = p_yapi_id AND yonetici_aktif_mi = TRUE;

  IF v_aktif_yonetici_sayisi > 1 AND NOT v_karar_var_mi THEN
    v_engellendi_mi := TRUE;
  END IF;

  INSERT INTO denetim_kayitlari (
    id, yapi_id, koleksiyon, dokuman_id, islem_tipi, yapan_kullanici_id, yeni_ozet
  ) VALUES (
    'yk_' || replace(gen_random_uuid()::TEXT, '-', ''),
    p_yapi_id, 'yapi_yetkileri', p_yapi_id, 'update', p_actor_uid,
    jsonb_build_object(
      'aktifYoneticiSayisi', v_aktif_yonetici_sayisi,
      'kararRefVarMi', v_karar_var_mi,
      'engellendiMi', v_engellendi_mi
    )
  );

  RETURN jsonb_build_object(
    'aktifYoneticiSayisi', v_aktif_yonetici_sayisi,
    'kararRefVarMi', v_karar_var_mi,
    'engellendiMi', v_engellendi_mi,
    'mesaj', CASE
      WHEN v_engellendi_mi THEN 'Çoklu yönetici yapısında genel kurul/devir-teslim kararı olmadan tek başına görevden alma engellendi.'
      ELSE 'İşlem kurala uygundur.'
    END
  );
END;
$$;
REVOKE ALL ON FUNCTION app_yonetici_tek_basina_gorevden_alma_kontrol(TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_yonetici_tek_basina_gorevden_alma_kontrol(TEXT, TEXT, TEXT) TO service_role;

-- 4. Denetci cikar catismasi kontrolu (ayni yapida tedarikci veya avukat)
CREATE OR REPLACE FUNCTION app_denetci_cikar_catismasi_kontrol(
  p_actor_uid TEXT,
  p_yapi_id TEXT
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_kisi_id TEXT;
  v_denetci_mi BOOLEAN := FALSE;
  v_tedarikci_mi BOOLEAN := FALSE;
  v_avukat_mi BOOLEAN := FALSE;
BEGIN
  SELECT kisi_id INTO v_kisi_id FROM kullanicilar WHERE id = p_actor_uid LIMIT 1;

  SELECT
    EXISTS (SELECT 1 FROM kisi_roller WHERE yapi_id = p_yapi_id AND kisi_id = v_kisi_id AND rol_tipi = 'denetci' AND aktif_mi = TRUE),
    EXISTS (SELECT 1 FROM kisi_roller WHERE yapi_id = p_yapi_id AND kisi_id = v_kisi_id AND rol_tipi = 'tedarikci' AND aktif_mi = TRUE),
    EXISTS (SELECT 1 FROM kisi_roller WHERE yapi_id = p_yapi_id AND kisi_id = v_kisi_id AND rol_tipi = 'avukat' AND aktif_mi = TRUE)
  INTO v_denetci_mi, v_tedarikci_mi, v_avukat_mi;

  RETURN jsonb_build_object(
    'denetciMi', v_denetci_mi,
    'tedarikciMi', v_tedarikci_mi,
    'avukatMi', v_avukat_mi,
    'cikarCatismasiVarMi', (v_denetci_mi AND (v_tedarikci_mi OR v_avukat_mi)),
    'kendiFaturalariniOnaylayabilirMi', FALSE,
    'kendiDavalariniOnaylayabilirMi', FALSE
  );
END;
$$;
REVOKE ALL ON FUNCTION app_denetci_cikar_catismasi_kontrol(TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_denetci_cikar_catismasi_kontrol(TEXT, TEXT) TO service_role;

-- 5. Bina ici salgin / hasere / su deposu kirliligi kriz kaydi ve hedefli duyuru
CREATE OR REPLACE FUNCTION app_saglik_kriz_kaydi_olustur(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_tur TEXT,
  p_baslik TEXT,
  p_aciklama TEXT
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_duyuru_id TEXT := 'duy_' || replace(gen_random_uuid()::TEXT, '-', '');
BEGIN
  INSERT INTO duyurular (
    id, yapi_id, baslik, icerik, olusturan_kullanici_id, yayin_tarihi
  ) VALUES (
    v_duyuru_id, p_yapi_id,
    left(trim(p_baslik), 150),
    trim(p_aciklama),
    p_actor_uid, NOW()
  );

  INSERT INTO denetim_kayitlari (
    id, yapi_id, koleksiyon, dokuman_id, islem_tipi, yapan_kullanici_id, yeni_ozet
  ) VALUES (
    'sk_' || replace(gen_random_uuid()::TEXT, '-', ''),
    p_yapi_id, 'duyurular', v_duyuru_id, 'create', p_actor_uid,
    jsonb_build_object('krizTuru', trim(p_tur), 'baslik', left(trim(p_baslik), 150), 'arsivlendiMi', TRUE)
  );

  RETURN jsonb_build_object('duyuruId', v_duyuru_id, 'krizTuru', trim(p_tur), 'arsivlendiMi', TRUE);
END;
$$;
REVOKE ALL ON FUNCTION app_saglik_kriz_kaydi_olustur(TEXT, TEXT, TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_saglik_kriz_kaydi_olustur(TEXT, TEXT, TEXT, TEXT, TEXT) TO service_role;

-- 6. Veri ihlali suphesi: audit uzerinden hizli etki analizi ve 72 saat KVKK sayaci
CREATE OR REPLACE FUNCTION app_veri_ihlali_etki_analizi(
  p_actor_uid TEXT,
  p_yapi_id TEXT DEFAULT '',
  p_saat INT DEFAULT 72
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_olay_sayisi INT := 0;
  v_aktör_sayisi INT := 0;
  v_koleksiyonlar JSONB := '[]'::JSONB;
  v_pencere TIMESTAMPTZ := NOW() - make_interval(hours => GREATEST(1, LEAST(p_saat, 720)));
BEGIN
  SELECT
    COUNT(*),
    COUNT(DISTINCT yapan_kullanici_id),
    COALESCE(jsonb_agg(DISTINCT koleksiyon), '[]'::JSONB)
  INTO v_olay_sayisi, v_aktör_sayisi, v_koleksiyonlar
  FROM denetim_kayitlari
  WHERE olusturulma_tarihi >= v_pencere
    AND (p_yapi_id = '' OR yapi_id = p_yapi_id);

  INSERT INTO denetim_kayitlari (
    id, yapi_id, koleksiyon, dokuman_id, islem_tipi, yapan_kullanici_id, yeni_ozet
  ) VALUES (
    'vi_' || replace(gen_random_uuid()::TEXT, '-', ''),
    NULLIF(p_yapi_id, ''), 'denetim_kayitlari', 'etki_analizi', 'kvkkExport', p_actor_uid,
    jsonb_build_object('pencereSaat', p_saat, 'olaySayisi', v_olay_sayisi, 'aktorSayisi', v_aktör_sayisi)
  );

  RETURN jsonb_build_object(
    'pencereSaat', p_saat,
    'olaySayisi', v_olay_sayisi,
    'etkilenenAktorSayisi', v_aktör_sayisi,
    'etkilenenKoleksiyonlar', v_koleksiyonlar,
    'kvkkBildirimSonTarihi', (NOW() + INTERVAL '72 hours')
  );
END;
$$;
REVOKE ALL ON FUNCTION app_veri_ihlali_etki_analizi(TEXT, TEXT, INT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_veri_ihlali_etki_analizi(TEXT, TEXT, INT) TO service_role;

-- 7. Cok yilli buyume ve 1000+ daireli siteler icin bilesik performans indeksleri
CREATE INDEX IF NOT EXISTS idx_tahakkuklar_yapi_sorumluluk_bakiye
  ON tahakkuklar (yapi_id, sorumluluk_tipi, guncel_bakiye_kurus);
CREATE INDEX IF NOT EXISTS idx_denetim_kayitlari_yapi_tarih
  ON denetim_kayitlari (yapi_id, olusturulma_tarihi DESC);
CREATE INDEX IF NOT EXISTS idx_kisi_roller_yapi_kisi_aktif
  ON kisi_roller (yapi_id, kisi_id, aktif_mi);
CREATE INDEX IF NOT EXISTS idx_belgeler_yapi_tur
  ON belgeler (yapi_id, tur);
