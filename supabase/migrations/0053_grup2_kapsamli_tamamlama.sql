-- 0053_grup2_kapsamli_tamamlama.sql
-- Grup 2 kapsamli tamamlama: hisse/tarih/devir, davet kabul orani, butce asim/nakit akisi,
-- odeme taahhudu/ihtarname, periyodik ileri tarihli revizyon, tedarikci 3 teklif,
-- ay sonu kasa mutabakati, hazirun %5 vekalet/yeter sayi, SSS kartlari ve talep birlestirme.

-- 1. 2.2: kisi_roller hisse orani ve iletisim sorumlusu alanlari
ALTER TABLE kisi_roller
  ADD COLUMN IF NOT EXISTS hisse_orani NUMERIC(7,4)
    CHECK (hisse_orani IS NULL OR (hisse_orani > 0 AND hisse_orani <= 100)),
  ADD COLUMN IF NOT EXISTS iletisim_sorumlusu_mu BOOLEAN NOT NULL DEFAULT FALSE;

-- 2. 2.15: periyodik sablon ileri tarihli tutar revizyonu
ALTER TABLE periyodik_tahakkuk_sablonlari
  ADD COLUMN IF NOT EXISTS revizyon_tarihi DATE,
  ADD COLUMN IF NOT EXISTS yeni_tutar_kurus BIGINT
    CHECK (yeni_tutar_kurus IS NULL OR yeni_tutar_kurus > 0);

-- 3. 2.12: talepler ust talep baglantisi (mukerrer talep birlestirme)
ALTER TABLE talepler
  ADD COLUMN IF NOT EXISTS ust_talep_id TEXT REFERENCES talepler(id);

-- 4. 2.8: odeme_taahhutleri & ihtarname takip tablosu
CREATE TABLE IF NOT EXISTS odeme_taahhutleri (
  id TEXT PRIMARY KEY,
  yapi_id TEXT NOT NULL REFERENCES yapilar(id),
  bolum_id TEXT REFERENCES bolumler(id),
  kisi_id TEXT REFERENCES kisiler(id),
  muhatap_adi TEXT NOT NULL,
  toplam_tutar_kurus BIGINT NOT NULL CHECK (toplam_tutar_kurus > 0),
  taksit_sayisi INT NOT NULL DEFAULT 1 CHECK (taksit_sayisi BETWEEN 1 AND 60),
  baslangic_tarihi DATE NOT NULL,
  durum TEXT NOT NULL DEFAULT 'aktif'
    CHECK (durum IN ('aktif', 'tamamlandi', 'ihlal', 'iptal')),
  ihtar_tarihi DATE,
  ihtar_yontemi TEXT
    CHECK (ihtar_yontemi IS NULL OR ihtar_yontemi IN ('noter', 'iadeliTaahhutlu', 'eTebligat', 'eldenImza')),
  aciklama TEXT,
  olusturan_uid TEXT NOT NULL,
  olusturulma_tarihi TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
ALTER TABLE odeme_taahhutleri ENABLE ROW LEVEL SECURITY;

-- 5. 2.6: tedarikci_teklifleri (3 teklif karsilastirma)
CREATE TABLE IF NOT EXISTS tedarikci_teklifleri (
  id TEXT PRIMARY KEY,
  yapi_id TEXT NOT NULL REFERENCES yapilar(id),
  is_basligi TEXT NOT NULL,
  firma_adi TEXT NOT NULL,
  tutar_kurus BIGINT NOT NULL CHECK (tutar_kurus > 0),
  secildi_mi BOOLEAN NOT NULL DEFAULT FALSE,
  gerekce TEXT,
  olusturan_uid TEXT NOT NULL,
  olusturulma_tarihi TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
ALTER TABLE tedarikci_teklifleri ENABLE ROW LEVEL SECURITY;

-- 6. 2.7: kasa_mutabakatlari (ay sonu fiziki sayim mutabakati)
CREATE TABLE IF NOT EXISTS kasa_mutabakatlari (
  id TEXT PRIMARY KEY,
  yapi_id TEXT NOT NULL REFERENCES yapilar(id),
  cuzdan_id TEXT NOT NULL REFERENCES cuzdanlar(id),
  donem_kodu TEXT NOT NULL,
  sistem_bakiye_kurus BIGINT NOT NULL,
  fiziki_bakiye_kurus BIGINT NOT NULL,
  fark_kurus BIGINT NOT NULL,
  not_metni TEXT,
  olusturan_uid TEXT NOT NULL,
  olusturulma_tarihi TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
ALTER TABLE kasa_mutabakatlari ENABLE ROW LEVEL SECURITY;

-- 7. 2.12: yapi_sss_kartlari (sabit SSS bilgi kartlari)
CREATE TABLE IF NOT EXISTS yapi_sss_kartlari (
  id TEXT PRIMARY KEY,
  yapi_id TEXT NOT NULL REFERENCES yapilar(id),
  soru TEXT NOT NULL,
  cevap TEXT NOT NULL,
  sira INT NOT NULL DEFAULT 0,
  aktif_mi BOOLEAN NOT NULL DEFAULT TRUE,
  olusturan_uid TEXT NOT NULL,
  olusturulma_tarihi TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
ALTER TABLE yapi_sss_kartlari ENABLE ROW LEVEL SECURITY;

-- ============================================================================
-- RPC: Bolume hisse orani + baslangic/bitis tarihi + iletisim sorumlusu ile sakin ekle
-- ============================================================================
CREATE OR REPLACE FUNCTION app_bolum_sakin_detayli_ekle(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_bolum_id TEXT,
  p_adi TEXT,
  p_rol_tipi TEXT,
  p_birincil_iletisim TEXT DEFAULT NULL,
  p_tckn TEXT DEFAULT NULL,
  p_hisse_orani NUMERIC DEFAULT NULL,
  p_baslangic_tarihi TIMESTAMPTZ DEFAULT NULL,
  p_bitis_tarihi TIMESTAMPTZ DEFAULT NULL,
  p_iletisim_sorumlusu_mu BOOLEAN DEFAULT FALSE
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_kisi_id TEXT;
  v_rol_id TEXT;
  v_baslangic TIMESTAMPTZ := COALESCE(p_baslangic_tarihi, NOW());
BEGIN
  IF p_rol_tipi NOT IN ('malik', 'kiraci', 'sakin') THEN
    RAISE EXCEPTION 'Gecersiz bolum rol tipi: %', p_rol_tipi;
  END IF;

  IF p_hisse_orani IS NOT NULL AND (p_hisse_orani <= 0 OR p_hisse_orani > 100) THEN
    RAISE EXCEPTION 'Hisse orani 0 ile 100 arasinda olmalidir.';
  END IF;

  IF p_bitis_tarihi IS NOT NULL AND p_bitis_tarihi < v_baslangic THEN
    RAISE EXCEPTION 'Bitis tarihi baslangic tarihinden once olamaz.';
  END IF;

  v_kisi_id := 'kisi_' || replace(gen_random_uuid()::TEXT, '-', '');
  v_rol_id := 'rol_' || replace(gen_random_uuid()::TEXT, '-', '');

  INSERT INTO kisiler (id, adi, tipi, birincil_iletisim, tckn)
  VALUES (v_kisi_id, trim(p_adi), 'gercek', NULLIF(trim(p_birincil_iletisim), ''), NULLIF(trim(p_tckn), ''));

  INSERT INTO kisi_roller (
    id, kisi_id, yapi_id, birim_id, birim_tipi, rol_tipi,
    hisse_orani, iletisim_sorumlusu_mu, aktif_mi, baslangic_tarihi, bitis_tarihi
  ) VALUES (
    v_rol_id, v_kisi_id, p_yapi_id, p_bolum_id, 'bolum', p_rol_tipi,
    p_hisse_orani, COALESCE(p_iletisim_sorumlusu_mu, FALSE),
    (p_bitis_tarihi IS NULL OR p_bitis_tarihi > NOW()),
    v_baslangic, p_bitis_tarihi
  );

  INSERT INTO denetim_kayitlari (
    id, yapi_id, koleksiyon, dokuman_id, islem_tipi, yapan_kullanici_id, yeni_ozet
  ) VALUES (
    'den_' || replace(gen_random_uuid()::TEXT, '-', ''),
    p_yapi_id, 'kisi_roller', v_rol_id, 'roleChange', p_actor_uid,
    jsonb_build_object(
      'kisiId', v_kisi_id,
      'bolumId', p_bolum_id,
      'rolTipi', p_rol_tipi,
      'hisseOrani', p_hisse_orani,
      'iletisimSorumlusuMu', COALESCE(p_iletisim_sorumlusu_mu, FALSE)
    )
  );

  RETURN jsonb_build_object('kisiId', v_kisi_id, 'rolId', v_rol_id);
END;
$$;
REVOKE ALL ON FUNCTION app_bolum_sakin_detayli_ekle(TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, NUMERIC, TIMESTAMPTZ, TIMESTAMPTZ, BOOLEAN) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_bolum_sakin_detayli_ekle(TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, NUMERIC, TIMESTAMPTZ, TIMESTAMPTZ, BOOLEAN) TO service_role;

-- ============================================================================
-- RPC: Bolum devir islemi (eski malik/kiraci kapat -> borc kontrolu -> yeni kisi ekle)
-- ============================================================================
CREATE OR REPLACE FUNCTION app_bolum_devir_tamamla(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_bolum_id TEXT,
  p_eski_kisi_id TEXT,
  p_rol_tipi TEXT,
  p_devir_tarihi TIMESTAMPTZ,
  p_yeni_adi TEXT,
  p_yeni_iletisim TEXT DEFAULT NULL,
  p_hisse_orani NUMERIC DEFAULT NULL
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_acik_borc BIGINT := 0;
  v_yeni_res JSONB;
BEGIN
  IF p_rol_tipi NOT IN ('malik', 'kiraci') THEN
    RAISE EXCEPTION 'Devir islemi yalnizca malik veya kiraci icin yapilabilir.';
  END IF;

  SELECT COALESCE(SUM(kalan_tutar_kurus), 0)
  INTO v_acik_borc
  FROM tahakkuklar
  WHERE yapi_id = p_yapi_id
    AND durum = 'acik'
    AND hedef_id = p_eski_kisi_id;

  UPDATE kisi_roller
  SET aktif_mi = FALSE,
      bitis_tarihi = p_devir_tarihi
  WHERE yapi_id = p_yapi_id
    AND birim_id = p_bolum_id
    AND kisi_id = p_eski_kisi_id
    AND rol_tipi = p_rol_tipi
    AND aktif_mi = TRUE;

  INSERT INTO gecmis_sakinler (id, yapi_id, bolum_id, kisi_id, rol_tipi, cikis_tarihi)
  VALUES (
    'gs_' || replace(gen_random_uuid()::TEXT, '-', ''),
    p_yapi_id, p_bolum_id, p_eski_kisi_id, p_rol_tipi, p_devir_tarihi
  );

  v_yeni_res := app_bolum_sakin_detayli_ekle(
    p_actor_uid, p_yapi_id, p_bolum_id, p_yeni_adi, p_rol_tipi,
    p_yeni_iletisim, NULL, p_hisse_orani, p_devir_tarihi, NULL, TRUE
  );

  RETURN jsonb_build_object(
    'borcuYokturMu', (v_acik_borc = 0),
    'eskiAcikBorcKurus', v_acik_borc,
    'yeniKisiId', v_yeni_res->>'kisiId',
    'yeniRolId', v_yeni_res->>'rolId'
  );
END;
$$;
REVOKE ALL ON FUNCTION app_bolum_devir_tamamla(TEXT, TEXT, TEXT, TEXT, TEXT, TIMESTAMPTZ, TEXT, TEXT, NUMERIC) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_bolum_devir_tamamla(TEXT, TEXT, TEXT, TEXT, TEXT, TIMESTAMPTZ, TEXT, TEXT, NUMERIC) TO service_role;

-- ============================================================================
-- RPC: Davet kabul orani ozeti
-- ============================================================================
CREATE OR REPLACE FUNCTION app_davet_kabul_ozeti(
  p_yapi_id TEXT
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_toplam INT := 0;
  v_kabul INT := 0;
  v_bekleyen INT := 0;
  v_oran NUMERIC(5,2) := 0;
BEGIN
  SELECT COUNT(*),
         COUNT(*) FILTER (WHERE durum = 'kabulEdildi'),
         COUNT(*) FILTER (WHERE durum = 'bekliyor')
  INTO v_toplam, v_kabul, v_bekleyen
  FROM kisi_davetler
  WHERE yapi_id = p_yapi_id;

  IF v_toplam > 0 THEN
    v_oran := ROUND((v_kabul::NUMERIC / v_toplam::NUMERIC) * 100, 2);
  END IF;

  RETURN jsonb_build_object(
    'toplamDavet', v_toplam,
    'kabulEdilen', v_kabul,
    'bekleyen', v_bekleyen,
    'kabulOraniYuzde', v_oran
  );
END;
$$;
REVOKE ALL ON FUNCTION app_davet_kabul_ozeti(TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_davet_kabul_ozeti(TEXT) TO service_role;

-- ============================================================================
-- RPC: Butce asim uyarilari (%80/%100), surum tarihcesi ve 3 aylik nakit akisi
-- ============================================================================
CREATE OR REPLACE FUNCTION app_butce_analiz_ve_nakit_akisi(
  p_yapi_id TEXT
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_kasa BIGINT := 0;
  v_beklenen_gelir BIGINT := 0;
  v_beklenen_gider BIGINT := 0;
  v_kalemler JSONB := '[]'::JSONB;
  v_eski_surum_sayisi INT := 0;
BEGIN
  SELECT COALESCE(SUM(guncel_bakiye_kurus), 0)
  INTO v_kasa
  FROM cuzdanlar
  WHERE yapi_id = p_yapi_id
    AND aktif_mi = TRUE
    AND tip <> 'genel';

  SELECT COALESCE(SUM(kalan_tutar_kurus), 0)
  INTO v_beklenen_gelir
  FROM tahakkuklar
  WHERE yapi_id = p_yapi_id
    AND durum = 'acik'
    AND tip = 'gelir'
    AND (vade_tarihi IS NULL OR vade_tarihi <= NOW() + INTERVAL '90 days');

  SELECT COALESCE(SUM(kalan_tutar_kurus), 0)
  INTO v_beklenen_gider
  FROM tahakkuklar
  WHERE yapi_id = p_yapi_id
    AND durum = 'acik'
    AND tip = 'gider'
    AND (vade_tarihi IS NULL OR vade_tarihi <= NOW() + INTERVAL '90 days');

  SELECT COALESCE(jsonb_agg(jsonb_build_object(
    'id', id,
    'kategori', kategori,
    'tip', tip,
    'fonTuru', fon_turu,
    'planlananKurus', miktar_kurus,
    'gerceklesenKurus', tahakkuk_eden_kurus,
    'oranYuzde', CASE WHEN miktar_kurus > 0 THEN ROUND((tahakkuk_eden_kurus::NUMERIC / miktar_kurus::NUMERIC) * 100, 1) ELSE 0 END,
    'uyari', CASE
      WHEN miktar_kurus > 0 AND tahakkuk_eden_kurus >= miktar_kurus THEN 'kritik'
      WHEN miktar_kurus > 0 AND tahakkuk_eden_kurus >= (miktar_kurus * 0.8) THEN 'dikkat'
      ELSE 'normal'
    END
  ) ORDER BY tip, kategori), '[]'::JSONB)
  INTO v_kalemler
  FROM alt_butceler
  WHERE yapi_id = p_yapi_id;

  SELECT COUNT(*) INTO v_eski_surum_sayisi
  FROM eski_butceler
  WHERE yapi_id = p_yapi_id;

  RETURN jsonb_build_object(
    'kasaBankaKurus', v_kasa,
    'ucAyBeklenenTahsilatKurus', v_beklenen_gelir,
    'ucAyBeklenenOdemeKurus', v_beklenen_gider,
    'ucAyNetFarkKurus', (v_kasa + v_beklenen_gelir - v_beklenen_gider),
    'nakitRiskiVarMi', ((v_kasa + v_beklenen_gelir - v_beklenen_gider) < 0),
    'eskiSurumSayisi', v_eski_surum_sayisi,
    'kalemler', v_kalemler
  );
END;
$$;
REVOKE ALL ON FUNCTION app_butce_analiz_ve_nakit_akisi(TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_butce_analiz_ve_nakit_akisi(TEXT) TO service_role;

-- ============================================================================
-- RPC: Periyodik sablon ileri tarihli tutar revizyonu
-- ============================================================================
CREATE OR REPLACE FUNCTION app_periyodik_sablon_revize_et(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_sablon_id TEXT,
  p_revizyon_tarihi DATE,
  p_yeni_tutar_kurus BIGINT
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF p_yeni_tutar_kurus <= 0 THEN
    RAISE EXCEPTION 'Yeni tutar sifirdan buyuk olmalidir.';
  END IF;

  UPDATE periyodik_tahakkuk_sablonlari
  SET revizyon_tarihi = p_revizyon_tarihi,
      yeni_tutar_kurus = p_yeni_tutar_kurus,
      guncellenme_tarihi = NOW()
  WHERE id = p_sablon_id AND yapi_id = p_yapi_id;

  INSERT INTO denetim_kayitlari (
    id, yapi_id, koleksiyon, dokuman_id, islem_tipi, yapan_kullanici_id, yeni_ozet
  ) VALUES (
    'den_' || replace(gen_random_uuid()::TEXT, '-', ''),
    p_yapi_id, 'periyodik_tahakkuk_sablonlari', p_sablon_id, 'update', p_actor_uid,
    jsonb_build_object('revizyonTarihi', p_revizyon_tarihi, 'yeniTutarKurus', p_yeni_tutar_kurus)
  );

  RETURN jsonb_build_object('ok', TRUE, 'revizyonTarihi', p_revizyon_tarihi, 'yeniTutarKurus', p_yeni_tutar_kurus);
END;
$$;
REVOKE ALL ON FUNCTION app_periyodik_sablon_revize_et(TEXT, TEXT, TEXT, DATE, BIGINT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_periyodik_sablon_revize_et(TEXT, TEXT, TEXT, DATE, BIGINT) TO service_role;

-- ============================================================================
-- RPC: Odeme taahhudu / taksitlendirme ve ihtarname kaydi
-- ============================================================================
CREATE OR REPLACE FUNCTION app_odeme_taahhudu_kaydet(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_muhatap_adi TEXT,
  p_toplam_tutar_kurus BIGINT,
  p_taksit_sayisi INT,
  p_baslangic_tarihi DATE,
  p_bolum_id TEXT DEFAULT NULL,
  p_kisi_id TEXT DEFAULT NULL,
  p_ihtar_tarihi DATE DEFAULT NULL,
  p_ihtar_yontemi TEXT DEFAULT NULL,
  p_aciklama TEXT DEFAULT NULL
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_id TEXT := 'th_' || replace(gen_random_uuid()::TEXT, '-', '');
BEGIN
  INSERT INTO odeme_taahhutleri (
    id, yapi_id, bolum_id, kisi_id, muhatap_adi, toplam_tutar_kurus,
    taksit_sayisi, baslangic_tarihi, ihtar_tarihi, ihtar_yontemi, aciklama, olusturan_uid
  ) VALUES (
    v_id, p_yapi_id, p_bolum_id, p_kisi_id, trim(p_muhatap_adi), p_toplam_tutar_kurus,
    p_taksit_sayisi, p_baslangic_tarihi, p_ihtar_tarihi, p_ihtar_yontemi, p_aciklama, p_actor_uid
  );

  INSERT INTO denetim_kayitlari (
    id, yapi_id, koleksiyon, dokuman_id, islem_tipi, yapan_kullanici_id, yeni_ozet
  ) VALUES (
    'den_' || replace(gen_random_uuid()::TEXT, '-', ''),
    p_yapi_id, 'odeme_taahhutleri', v_id, 'create', p_actor_uid,
    jsonb_build_object('muhatap', p_muhatap_adi, 'tutarKurus', p_toplam_tutar_kurus, 'taksitSayisi', p_taksit_sayisi)
  );

  RETURN jsonb_build_object('id', v_id);
END;
$$;
REVOKE ALL ON FUNCTION app_odeme_taahhudu_kaydet(TEXT, TEXT, TEXT, BIGINT, INT, DATE, TEXT, TEXT, DATE, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_odeme_taahhudu_kaydet(TEXT, TEXT, TEXT, BIGINT, INT, DATE, TEXT, TEXT, DATE, TEXT, TEXT) TO service_role;

CREATE OR REPLACE FUNCTION app_odeme_taahhutleri_listele(
  p_yapi_id TEXT
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  RETURN COALESCE((
    SELECT jsonb_agg(jsonb_build_object(
      'id', id,
      'muhatapAdi', muhatap_adi,
      'toplamTutarKurus', toplam_tutar_kurus,
      'taksitSayisi', taksit_sayisi,
      'baslangicTarihi', baslangic_tarihi,
      'durum', durum,
      'ihtarTarihi', ihtar_tarihi,
      'ihtarYontemi', ihtar_yontemi,
      'aciklama', aciklama
    ) ORDER BY olusturulma_tarihi DESC)
    FROM odeme_taahhutleri
    WHERE yapi_id = p_yapi_id
  ), '[]'::JSONB);
END;
$$;
REVOKE ALL ON FUNCTION app_odeme_taahhutleri_listele(TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_odeme_taahhutleri_listele(TEXT) TO service_role;

-- ============================================================================
-- RPC: Tedarikci teklifleri (3 teklif karsilastirma)
-- ============================================================================
CREATE OR REPLACE FUNCTION app_tedarikci_teklif_kaydet(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_is_basligi TEXT,
  p_firma_adi TEXT,
  p_tutar_kurus BIGINT,
  p_secildi_mi BOOLEAN DEFAULT FALSE,
  p_gerekce TEXT DEFAULT NULL
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_id TEXT := 'tek_' || replace(gen_random_uuid()::TEXT, '-', '');
BEGIN
  INSERT INTO tedarikci_teklifleri (
    id, yapi_id, is_basligi, firma_adi, tutar_kurus, secildi_mi, gerekce, olusturan_uid
  ) VALUES (
    v_id, p_yapi_id, trim(p_is_basligi), trim(p_firma_adi), p_tutar_kurus,
    COALESCE(p_secildi_mi, FALSE), p_gerekce, p_actor_uid
  );
  RETURN jsonb_build_object('id', v_id);
END;
$$;
REVOKE ALL ON FUNCTION app_tedarikci_teklif_kaydet(TEXT, TEXT, TEXT, TEXT, BIGINT, BOOLEAN, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_tedarikci_teklif_kaydet(TEXT, TEXT, TEXT, TEXT, BIGINT, BOOLEAN, TEXT) TO service_role;

CREATE OR REPLACE FUNCTION app_tedarikci_teklifleri_listele(
  p_yapi_id TEXT
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  RETURN COALESCE((
    SELECT jsonb_agg(jsonb_build_object(
      'id', id,
      'isBasligi', is_basligi,
      'firmaAdi', firma_adi,
      'tutarKurus', tutar_kurus,
      'secildiMi', secildi_mi,
      'gerekce', gerekce,
      'olusturulmaTarihi', olusturulma_tarihi
    ) ORDER BY olusturulma_tarihi DESC)
    FROM tedarikci_teklifleri
    WHERE yapi_id = p_yapi_id
  ), '[]'::JSONB);
END;
$$;
REVOKE ALL ON FUNCTION app_tedarikci_teklifleri_listele(TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_tedarikci_teklifleri_listele(TEXT) TO service_role;

-- ============================================================================
-- RPC: Ay sonu kasa/banka fiziki mutabakat notu
-- ============================================================================
CREATE OR REPLACE FUNCTION app_kasa_mutabakat_kaydet(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_cuzdan_id TEXT,
  p_donem_kodu TEXT,
  p_fiziki_bakiye_kurus BIGINT,
  p_not_metni TEXT DEFAULT NULL
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_sistem BIGINT;
  v_fark BIGINT;
  v_id TEXT := 'mut_' || replace(gen_random_uuid()::TEXT, '-', '');
BEGIN
  SELECT guncel_bakiye_kurus INTO v_sistem
  FROM cuzdanlar
  WHERE id = p_cuzdan_id AND yapi_id = p_yapi_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Cuzdan bulunamadi.';
  END IF;

  v_fark := p_fiziki_bakiye_kurus - v_sistem;

  INSERT INTO kasa_mutabakatlari (
    id, yapi_id, cuzdan_id, donem_kodu, sistem_bakiye_kurus, fiziki_bakiye_kurus,
    fark_kurus, not_metni, olusturan_uid
  ) VALUES (
    v_id, p_yapi_id, p_cuzdan_id, p_donem_kodu, v_sistem, p_fiziki_bakiye_kurus,
    v_fark, p_not_metni, p_actor_uid
  );

  INSERT INTO denetim_kayitlari (
    id, yapi_id, koleksiyon, dokuman_id, islem_tipi, yapan_kullanici_id, yeni_ozet
  ) VALUES (
    'den_' || replace(gen_random_uuid()::TEXT, '-', ''),
    p_yapi_id, 'kasa_mutabakatlari', v_id, 'manualReconciliation', p_actor_uid,
    jsonb_build_object('cuzdanId', p_cuzdan_id, 'donemKodu', p_donem_kodu, 'farkKurus', v_fark)
  );

  RETURN jsonb_build_object('id', v_id, 'sistemBakiyeKurus', v_sistem, 'farkKurus', v_fark);
END;
$$;
REVOKE ALL ON FUNCTION app_kasa_mutabakat_kaydet(TEXT, TEXT, TEXT, TEXT, BIGINT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_kasa_mutabakat_kaydet(TEXT, TEXT, TEXT, TEXT, BIGINT, TEXT) TO service_role;

-- ============================================================================
-- RPC: Genel kurul hazirun, %5 vekalet siniri ve karar yeter sayisi hesaplayici
-- ============================================================================
CREATE OR REPLACE FUNCTION app_genel_kurul_yeter_sayi_hesapla(
  p_yapi_id TEXT,
  p_katilan_bolum_sayisi INT,
  p_katilan_arsa_payi NUMERIC,
  p_en_yuksek_vekalet_sayisi INT DEFAULT 0,
  p_karar_turu TEXT DEFAULT 'basit'
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_toplam_bolum INT := 0;
  v_toplam_arsa NUMERIC := 0;
  v_max_vekalet INT := 2;
  v_toplanti_ok BOOLEAN := FALSE;
  v_karar_ok BOOLEAN := FALSE;
  v_vekalet_uyari BOOLEAN := FALSE;
BEGIN
  SELECT COUNT(*), COALESCE(SUM(COALESCE(arsa_payi, 0)), 0)
  INTO v_toplam_bolum, v_toplam_arsa
  FROM bolumler
  WHERE yapi_id = p_yapi_id;

  IF v_toplam_bolum <= 40 THEN
    v_max_vekalet := 2;
  ELSE
    v_max_vekalet := FLOOR(v_toplam_bolum * 0.05)::INT;
    IF v_max_vekalet < 2 THEN v_max_vekalet := 2; END IF;
  END IF;

  v_vekalet_uyari := (p_en_yuksek_vekalet_sayisi > v_max_vekalet);
  v_toplanti_ok := (p_katilan_bolum_sayisi > (v_toplam_bolum / 2.0))
                   AND (v_toplam_arsa = 0 OR p_katilan_arsa_payi > (v_toplam_arsa / 2.0));

  v_karar_ok := CASE p_karar_turu
    WHEN 'oybirligi' THEN (p_katilan_bolum_sayisi = v_toplam_bolum)
    WHEN 'dortBes' THEN (p_katilan_bolum_sayisi >= CEIL(v_toplam_bolum * 0.8))
    WHEN 'cifte' THEN v_toplanti_ok
    ELSE (p_katilan_bolum_sayisi > 0)
  END;

  RETURN jsonb_build_object(
    'toplamBolum', v_toplam_bolum,
    'toplamArsaPayi', v_toplam_arsa,
    'maxVekaletSiniri', v_max_vekalet,
    'vekaletIhlaliVarMi', v_vekalet_uyari,
    'toplantiYeterSayisiSaglandiMi', v_toplanti_ok,
    'kararYeterSayisiSaglandiMi', v_karar_ok
  );
END;
$$;
REVOKE ALL ON FUNCTION app_genel_kurul_yeter_sayi_hesapla(TEXT, INT, NUMERIC, INT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_genel_kurul_yeter_sayi_hesapla(TEXT, INT, NUMERIC, INT, TEXT) TO service_role;

-- ============================================================================
-- RPC: Sabit SSS bilgi kartlari ve mukerrer talep birlestirme
-- ============================================================================
CREATE OR REPLACE FUNCTION app_sss_kaydet(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_soru TEXT,
  p_cevap TEXT,
  p_sira INT DEFAULT 0
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_id TEXT := 'sss_' || replace(gen_random_uuid()::TEXT, '-', '');
BEGIN
  INSERT INTO yapi_sss_kartlari (id, yapi_id, soru, cevap, sira, olusturan_uid)
  VALUES (v_id, p_yapi_id, trim(p_soru), trim(p_cevap), COALESCE(p_sira, 0), p_actor_uid);
  RETURN jsonb_build_object('id', v_id);
END;
$$;
REVOKE ALL ON FUNCTION app_sss_kaydet(TEXT, TEXT, TEXT, TEXT, INT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_sss_kaydet(TEXT, TEXT, TEXT, TEXT, INT) TO service_role;

CREATE OR REPLACE FUNCTION app_sss_listele(
  p_yapi_id TEXT
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  RETURN COALESCE((
    SELECT jsonb_agg(jsonb_build_object(
      'id', id,
      'soru', soru,
      'cevap', cevap,
      'sira', sira
    ) ORDER BY sira, olusturulma_tarihi)
    FROM yapi_sss_kartlari
    WHERE yapi_id = p_yapi_id AND aktif_mi = TRUE
  ), '[]'::JSONB);
END;
$$;
REVOKE ALL ON FUNCTION app_sss_listele(TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_sss_listele(TEXT) TO service_role;

CREATE OR REPLACE FUNCTION app_talep_birlestir(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_ust_talep_id TEXT,
  p_alt_talep_id TEXT
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF p_ust_talep_id = p_alt_talep_id THEN
    RAISE EXCEPTION 'Talep kendisine baglanamaz.';
  END IF;

  UPDATE talepler
  SET ust_talep_id = p_ust_talep_id
  WHERE id = p_alt_talep_id AND yapi_id = p_yapi_id;

  INSERT INTO denetim_kayitlari (
    id, yapi_id, koleksiyon, dokuman_id, islem_tipi, yapan_kullanici_id, yeni_ozet
  ) VALUES (
    'den_' || replace(gen_random_uuid()::TEXT, '-', ''),
    p_yapi_id, 'talepler', p_alt_talep_id, 'update', p_actor_uid,
    jsonb_build_object('ustTalepId', p_ust_talep_id)
  );

  RETURN jsonb_build_object('ok', TRUE, 'ustTalepId', p_ust_talep_id);
END;
$$;
REVOKE ALL ON FUNCTION app_talep_birlestir(TEXT, TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_talep_birlestir(TEXT, TEXT, TEXT, TEXT) TO service_role;
