-- 0054_grup3_6_acik_maddeler.sql
-- Grup 3, 4, 5 ve 6 acik maddelerini dis API gerektirmeden gercek DB/RPC ile tamamlar.

-- ============================================================================
-- GRUP 3: HARICI BLOK ODEME MUTABAKATI, OZET, OZEL FON, DENETCI & COKLU OZET
-- ============================================================================
CREATE OR REPLACE FUNCTION app_harici_blok_odeme_mutabakat(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_blok_id TEXT,
  p_tutar_kurus BIGINT,
  p_referans_no TEXT,
  p_aciklama TEXT DEFAULT NULL
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_id TEXT := 'hbm_' || replace(gen_random_uuid()::TEXT, '-', '');
BEGIN
  IF p_tutar_kurus <= 0 THEN
    RAISE EXCEPTION 'Odeme tutari sifirdan buyuk olmalidir.';
  END IF;

  INSERT INTO denetim_kayitlari (
    id, yapi_id, koleksiyon, dokuman_id, islem_tipi, yapan_kullanici_id, yeni_ozet
  ) VALUES (
    v_id, p_yapi_id, 'harici_blok_mutabakat', p_blok_id, 'manualReconciliation', p_actor_uid,
    jsonb_build_object(
      'blokId', p_blok_id,
      'tutarKurus', p_tutar_kurus,
      'referansNo', trim(p_referans_no),
      'aciklama', p_aciklama
    )
  );

  RETURN jsonb_build_object('id', v_id, 'durum', 'mutabakatKaydedildi', 'tutarKurus', p_tutar_kurus);
END;
$$;
REVOKE ALL ON FUNCTION app_harici_blok_odeme_mutabakat(TEXT, TEXT, TEXT, BIGINT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_harici_blok_odeme_mutabakat(TEXT, TEXT, TEXT, BIGINT, TEXT, TEXT) TO service_role;

CREATE OR REPLACE FUNCTION app_harici_blok_gider_ozeti(
  p_yapi_id TEXT,
  p_blok_id TEXT
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_toplam_borc BIGINT := 0;
  v_odenen BIGINT := 0;
  v_kalan BIGINT := 0;
BEGIN
  SELECT COALESCE(SUM(tutar_kurus), 0),
         COALESCE(SUM(tutar_kurus - kalan_tutar_kurus), 0),
         COALESCE(SUM(kalan_tutar_kurus), 0)
  INTO v_toplam_borc, v_odenen, v_kalan
  FROM tahakkuklar
  WHERE yapi_id = p_yapi_id
    AND (hedef_id = p_blok_id OR kaynak_id = p_blok_id);

  RETURN jsonb_build_object(
    'blokId', p_blok_id,
    'toplamYansitilanKurus', v_toplam_borc,
    'odenenKurus', v_odenen,
    'kalanKurus', v_kalan
  );
END;
$$;
REVOKE ALL ON FUNCTION app_harici_blok_gider_ozeti(TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_harici_blok_gider_ozeti(TEXT, TEXT) TO service_role;

CREATE OR REPLACE FUNCTION app_harici_blok_ozel_fon_ac(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_blok_id TEXT,
  p_fon_adi TEXT,
  p_acilis_kurus BIGINT DEFAULT 0
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_id TEXT := 'cuz_' || replace(gen_random_uuid()::TEXT, '-', '');
BEGIN
  INSERT INTO cuzdanlar (
    id, yapi_id, aktor_id, aktor_turu, aktorun_gorunen_adi,
    gorunen_ad, tip, tur, fon_turu, acilis_bakiye_kurus, guncel_bakiye_kurus
  ) VALUES (
    v_id, p_yapi_id, p_blok_id, 'blok', p_blok_id,
    trim(p_fon_adi), 'banka', 'varlik', 'demirbas',
    COALESCE(p_acilis_kurus, 0), COALESCE(p_acilis_kurus, 0)
  );

  INSERT INTO denetim_kayitlari (
    id, yapi_id, koleksiyon, dokuman_id, islem_tipi, yapan_kullanici_id, yeni_ozet
  ) VALUES (
    'den_' || replace(gen_random_uuid()::TEXT, '-', ''),
    p_yapi_id, 'cuzdanlar', v_id, 'create', p_actor_uid,
    jsonb_build_object('blokId', p_blok_id, 'fonAdi', p_fon_adi, 'izoleMi', TRUE)
  );

  RETURN jsonb_build_object('cuzdanId', v_id, 'fonAdi', trim(p_fon_adi));
END;
$$;
REVOKE ALL ON FUNCTION app_harici_blok_ozel_fon_ac(TEXT, TEXT, TEXT, TEXT, BIGINT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_harici_blok_ozel_fon_ac(TEXT, TEXT, TEXT, TEXT, BIGINT) TO service_role;

CREATE OR REPLACE FUNCTION app_harici_blok_coklu_ozet(
  p_yapi_id TEXT
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  RETURN COALESCE((
    SELECT jsonb_agg(jsonb_build_object(
      'id', c.aktor_id,
      'fonAdi', c.gorunen_ad,
      'bakiyeKurus', c.guncel_bakiye_kurus,
      'fonTuru', c.fon_turu
    ))
    FROM cuzdanlar c
    WHERE c.yapi_id = p_yapi_id
      AND c.aktor_turu = 'blok'
      AND c.aktif_mi = TRUE
      AND c.tip <> 'genel'
  ), '[]'::JSONB);
END;
$$;
REVOKE ALL ON FUNCTION app_harici_blok_coklu_ozet(TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_harici_blok_coklu_ozet(TEXT) TO service_role;

-- ============================================================================
-- GRUP 4: ESKI YONETICI IBRA PAKETI, TEDARIKCI DEKONT DOGRULA, ILETISIM TEMIZLE
-- ============================================================================
CREATE OR REPLACE FUNCTION app_eski_yonetici_ibra_paketi(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_baslangic TIMESTAMPTZ,
  p_bitis TIMESTAMPTZ
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_tahakkuk_adet INT := 0;
  v_tahsilat_kurus BIGINT := 0;
  v_dava_adet INT := 0;
  v_karar_adet INT := 0;
  v_denetim_adet INT := 0;
BEGIN
  SELECT COUNT(*) INTO v_tahakkuk_adet
  FROM tahakkuklar
  WHERE yapi_id = p_yapi_id
    AND olusturulma_tarihi >= p_baslangic
    AND olusturulma_tarihi < p_bitis;

  SELECT COALESCE(SUM(tutar_kurus), 0) INTO v_tahsilat_kurus
  FROM tahsilatlar
  WHERE yapi_id = p_yapi_id
    AND olusturulma_tarihi >= p_baslangic
    AND olusturulma_tarihi < p_bitis;

  SELECT COUNT(*) INTO v_dava_adet
  FROM davalar
  WHERE yapi_id = p_yapi_id
    AND durum NOT IN ('kapandi', 'iptal');

  SELECT COUNT(*) INTO v_karar_adet
  FROM kararlar
  WHERE yapi_id = p_yapi_id
    AND olusturulma_tarihi >= p_baslangic
    AND olusturulma_tarihi < p_bitis;

  SELECT COUNT(*) INTO v_denetim_adet
  FROM denetim_kayitlari
  WHERE yapi_id = p_yapi_id
    AND olusturulma_tarihi >= p_baslangic
    AND olusturulma_tarihi < p_bitis;

  RETURN jsonb_build_object(
    'donemBaslangic', p_baslangic,
    'donemBitis', p_bitis,
    'tahakkukSayisi', v_tahakkuk_adet,
    'tahsilatToplamKurus', v_tahsilat_kurus,
    'devredilenAcikDavaSayisi', v_dava_adet,
    'kararSayisi', v_karar_adet,
    'maskeliDenetimSayisi', v_denetim_adet,
    'olusturulmaZamani', NOW()
  );
END;
$$;
REVOKE ALL ON FUNCTION app_eski_yonetici_ibra_paketi(TEXT, TEXT, TIMESTAMPTZ, TIMESTAMPTZ) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_eski_yonetici_ibra_paketi(TEXT, TEXT, TIMESTAMPTZ, TIMESTAMPTZ) TO service_role;

CREATE OR REPLACE FUNCTION app_eski_yonetici_tedarikci_dekont_dogrula(
  p_yapi_id TEXT,
  p_arama TEXT,
  p_baslangic TIMESTAMPTZ,
  p_bitis TIMESTAMPTZ
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  RETURN COALESCE((
    SELECT jsonb_agg(jsonb_build_object(
      'id', id,
      'aciklama', aciklama,
      'tutarKurus', tutar_kurus,
      'tarih', olusturulma_tarihi,
      'durum', durum
    ) ORDER BY olusturulma_tarihi DESC)
    FROM tahakkuklar
    WHERE yapi_id = p_yapi_id
      AND tip = 'gider'
      AND olusturulma_tarihi >= p_baslangic
      AND olusturulma_tarihi < p_bitis
      AND (
        aciklama ILIKE '%' || trim(p_arama) || '%'
        OR hedef_adi ILIKE '%' || trim(p_arama) || '%'
      )
  ), '[]'::JSONB);
END;
$$;
REVOKE ALL ON FUNCTION app_eski_yonetici_tedarikci_dekont_dogrula(TEXT, TEXT, TIMESTAMPTZ, TIMESTAMPTZ) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_eski_yonetici_tedarikci_dekont_dogrula(TEXT, TEXT, TIMESTAMPTZ, TIMESTAMPTZ) TO service_role;

CREATE OR REPLACE FUNCTION app_eski_yonetici_iletisim_temizle_onay(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_not TEXT DEFAULT NULL
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_id TEXT := 'den_' || replace(gen_random_uuid()::TEXT, '-', '');
BEGIN
  INSERT INTO denetim_kayitlari (
    id, yapi_id, koleksiyon, dokuman_id, islem_tipi, yapan_kullanici_id, yeni_ozet
  ) VALUES (
    v_id, p_yapi_id, 'devir_teslim', p_actor_uid, 'update', p_actor_uid,
    jsonb_build_object('kisiselIletisimCikarildiMi', TRUE, 'not', p_not)
  );
  RETURN jsonb_build_object('ok', TRUE, 'kayitId', v_id);
END;
$$;
REVOKE ALL ON FUNCTION app_eski_yonetici_iletisim_temizle_onay(TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_eski_yonetici_iletisim_temizle_onay(TEXT, TEXT, TEXT) TO service_role;

-- ============================================================================
-- GRUP 5: ORG SOZLESME SONLANDIRMA, YONETIM UCRETI GELIRI, PORTFOY FILTRE
-- ============================================================================
CREATE OR REPLACE FUNCTION app_org_sozlesme_sonlandir(
  p_actor_uid TEXT,
  p_org_id TEXT,
  p_yapi_id TEXT,
  p_gerekce TEXT DEFAULT NULL
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  UPDATE yapi_yetkileri
  SET yonetici_aktif_mi = FALSE
  WHERE yapi_id = p_yapi_id
    AND auth_uid IN (
      SELECT auth_uid FROM organizasyon_yetkileri WHERE organizasyon_id = p_org_id
    );

  INSERT INTO denetim_kayitlari (
    id, yapi_id, koleksiyon, dokuman_id, islem_tipi, yapan_kullanici_id, yeni_ozet
  ) VALUES (
    'den_' || replace(gen_random_uuid()::TEXT, '-', ''),
    p_yapi_id, 'organizasyonlar', p_org_id, 'devirTeslim', p_actor_uid,
    jsonb_build_object('sozlesmeSonlandiMi', TRUE, 'gerekce', p_gerekce)
  );

  RETURN jsonb_build_object('ok', TRUE, 'yapiId', p_yapi_id, 'erisimKapatildiMi', TRUE);
END;
$$;
REVOKE ALL ON FUNCTION app_org_sozlesme_sonlandir(TEXT, TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_org_sozlesme_sonlandir(TEXT, TEXT, TEXT, TEXT) TO service_role;

CREATE OR REPLACE FUNCTION app_org_yonetim_ucreti_gelir_ozeti(
  p_org_id TEXT
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_site_sayisi INT := 0;
  v_tahakkuk_kurus BIGINT := 0;
  v_odenen_kurus BIGINT := 0;
BEGIN
  SELECT COUNT(*) INTO v_site_sayisi
  FROM yapilar
  WHERE organizasyon_id = p_org_id AND aktif_mi = TRUE;

  SELECT COALESCE(SUM(t.tutar_kurus), 0),
         COALESCE(SUM(t.tutar_kurus - t.kalan_tutar_kurus), 0)
  INTO v_tahakkuk_kurus, v_odenen_kurus
  FROM tahakkuklar t
  JOIN yapilar y ON y.id = t.yapi_id
  WHERE y.organizasyon_id = p_org_id
    AND t.tip = 'gider'
    AND (t.kategori_kodu ILIKE '%yonetim%' OR t.aciklama ILIKE '%yönetim ücreti%' OR t.aciklama ILIKE '%yonetim ucreti%');

  RETURN jsonb_build_object(
    'aktifSiteSayisi', v_site_sayisi,
    'toplamYonetimUcretiTahakkukKurus', v_tahakkuk_kurus,
    'tahsilEdilenKurus', v_odenen_kurus,
    'bekleyenKurus', (v_tahakkuk_kurus - v_odenen_kurus)
  );
END;
$$;
REVOKE ALL ON FUNCTION app_org_yonetim_ucreti_gelir_ozeti(TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_org_yonetim_ucreti_gelir_ozeti(TEXT) TO service_role;

-- ============================================================================
-- GRUP 6: DEPOLAMA/DLQ OZETI, GUVENLIK OLAY KAYDI, MFA POLITIKASI
-- ============================================================================
CREATE OR REPLACE FUNCTION app_sistem_depolama_ve_guvenlik_ozeti()
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_belge_adet INT := 0;
  v_gecici_rapor_adet INT := 0;
  v_dlq_adet INT := 0;
  v_engellenen_olay INT := 0;
BEGIN
  SELECT COUNT(*) INTO v_belge_adet FROM belgeler;
  SELECT COUNT(*) INTO v_gecici_rapor_adet FROM rapor_isleri WHERE durum = 'hazir';
  SELECT COUNT(*) INTO v_dlq_adet FROM bildirim_kuyrugu WHERE durum = 'basarisiz';
  SELECT COUNT(*) INTO v_engellenen_olay
  FROM denetim_kayitlari
  WHERE koleksiyon = 'sistem_guvenlik_olaylari';

  RETURN jsonb_build_object(
    'toplamBelgeSayisi', v_belge_adet,
    'geciciRaporSayisi', v_gecici_rapor_adet,
    'dlqBildirimSayisi', v_dlq_adet,
    'kayitliGuvenlikOlayi', v_engellenen_olay
  );
END;
$$;
REVOKE ALL ON FUNCTION app_sistem_depolama_ve_guvenlik_ozeti() FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_sistem_depolama_ve_guvenlik_ozeti() TO service_role;

CREATE OR REPLACE FUNCTION app_sistem_guvenlik_olay_kaydet(
  p_actor_uid TEXT,
  p_hedef TEXT,
  p_neden TEXT
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_id TEXT := 'sec_' || replace(gen_random_uuid()::TEXT, '-', '');
BEGIN
  INSERT INTO denetim_kayitlari (
    id, yapi_id, koleksiyon, dokuman_id, islem_tipi, yapan_kullanici_id, yeni_ozet
  ) VALUES (
    v_id, NULL, 'sistem_guvenlik_olaylari', trim(p_hedef), 'update', p_actor_uid,
    jsonb_build_object('hedef', trim(p_hedef), 'neden', trim(p_neden), 'engellendiMi', TRUE)
  );
  RETURN jsonb_build_object('id', v_id, 'engellendiMi', TRUE);
END;
$$;
REVOKE ALL ON FUNCTION app_sistem_guvenlik_olay_kaydet(TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_sistem_guvenlik_olay_kaydet(TEXT, TEXT, TEXT) TO service_role;

CREATE OR REPLACE FUNCTION app_sistem_mfa_politika_guncelle(
  p_actor_uid TEXT,
  p_zorunlu_mu BOOLEAN
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  INSERT INTO sistem_ayarlar (id, ayarlar, guncellenme_tarihi)
  VALUES ('varsayilan', jsonb_build_object('mfaZorunluMu', p_zorunlu_mu), NOW())
  ON CONFLICT (id) DO UPDATE
  SET ayarlar = sistem_ayarlar.ayarlar || jsonb_build_object('mfaZorunluMu', p_zorunlu_mu),
      guncellenme_tarihi = NOW();

  INSERT INTO denetim_kayitlari (
    id, yapi_id, koleksiyon, dokuman_id, islem_tipi, yapan_kullanici_id, yeni_ozet
  ) VALUES (
    'den_' || replace(gen_random_uuid()::TEXT, '-', ''),
    NULL, 'sistem_ayarlar', 'varsayilan', 'update', p_actor_uid,
    jsonb_build_object('mfaZorunluMu', p_zorunlu_mu)
  );
  RETURN jsonb_build_object('ok', TRUE, 'mfaZorunluMu', p_zorunlu_mu);
END;
$$;
REVOKE ALL ON FUNCTION app_sistem_mfa_politika_guncelle(TEXT, BOOLEAN) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_sistem_mfa_politika_guncelle(TEXT, BOOLEAN) TO service_role;
