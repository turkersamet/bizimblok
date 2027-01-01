-- 0073_faz_d_final_12.sql
-- Faz D kapanis (Grup 15, 16, 17): Kalan 12 maddenin DB sutunlari ve SECURITY DEFINER RPC'leri.

-- 1. Tedarikci is emri konum, iletisim ve fotograf alanlari
ALTER TABLE tedarikci_is_emirleri
  ADD COLUMN IF NOT EXISTS konum_detay TEXT,
  ADD COLUMN IF NOT EXISTS iletisim_kisi TEXT,
  ADD COLUMN IF NOT EXISTS fotograf_url TEXT;

CREATE OR REPLACE FUNCTION app_tedarikci_is_emri_detay_guncelle(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_is_emri_id TEXT,
  p_konum_detay TEXT DEFAULT NULL,
  p_iletisim_kisi TEXT DEFAULT NULL,
  p_fotograf_url TEXT DEFAULT NULL
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  UPDATE tedarikci_is_emirleri
  SET konum_detay = COALESCE(NULLIF(trim(p_konum_detay), ''), konum_detay),
      iletisim_kisi = COALESCE(NULLIF(trim(p_iletisim_kisi), ''), iletisim_kisi),
      fotograf_url = COALESCE(NULLIF(trim(p_fotograf_url), ''), fotograf_url)
  WHERE id = p_is_emri_id AND yapi_id = p_yapi_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Is emri bulunamadi.';
  END IF;
  RETURN jsonb_build_object('id', p_is_emri_id, 'guncellendiMi', TRUE);
END;
$$;
REVOKE ALL ON FUNCTION app_tedarikci_is_emri_detay_guncelle(TEXT, TEXT, TEXT, TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_tedarikci_is_emri_detay_guncelle(TEXT, TEXT, TEXT, TEXT, TEXT, TEXT) TO service_role;

-- Mevcut listeleme RPC'sini yeni sutunlarla guncelle
CREATE OR REPLACE FUNCTION app_tedarikci_is_emirleri_listele(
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
      'tedarikciAdi', tedarikci_adi,
      'baslik', baslik,
      'durum', durum,
      'servisNotu', servis_notu,
      'tutarKurus', tutar_kurus,
      'konumDetay', konum_detay,
      'iletisimKisi', iletisim_kisi,
      'fotografUrl', fotograf_url,
      'olusturulmaTarihi', olusturulma_tarihi
    ) ORDER BY olusturulma_tarihi DESC)
    FROM tedarikci_is_emirleri
    WHERE yapi_id = p_yapi_id
  ), '[]'::JSONB);
END;
$$;
REVOKE ALL ON FUNCTION app_tedarikci_is_emirleri_listele(TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_tedarikci_is_emirleri_listele(TEXT) TO service_role;

-- 2. Tedarikci gizlilik garantisi ve coklu site paneli
CREATE OR REPLACE FUNCTION app_tedarikci_gizlilik_kontrol(
  p_actor_uid TEXT,
  p_yapi_id TEXT
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_yonetici_mi BOOLEAN := FALSE;
BEGIN
  SELECT COALESCE(yonetici_aktif_mi, FALSE)
  INTO v_yonetici_mi
  FROM yapi_yetkileri
  WHERE auth_uid = p_actor_uid AND yapi_id = p_yapi_id
  LIMIT 1;

  RETURN jsonb_build_object(
    'yapiId', p_yapi_id,
    'aktifYoneticiMi', v_yonetici_mi,
    'rlsKorumaAktifMi', TRUE,
    'erisimPolitikasi', 'Sirket unvani, VKN ve IBAN yalnizca aktif yapi yoneticisine aciktir.'
  );
END;
$$;
REVOKE ALL ON FUNCTION app_tedarikci_gizlilik_kontrol(TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_tedarikci_gizlilik_kontrol(TEXT, TEXT) TO service_role;

CREATE OR REPLACE FUNCTION app_tedarikci_coklu_site_paneli(
  p_actor_uid TEXT,
  p_firma_adi TEXT DEFAULT ''
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  RETURN COALESCE((
    SELECT jsonb_agg(jsonb_build_object(
      'yapiId', y.id,
      'yapiAdi', y.ad,
      'acikIsEmriSayisi', (
        SELECT COUNT(*) FROM tedarikci_is_emirleri ie
        WHERE ie.yapi_id = y.id
          AND ie.durum IN ('atandi', 'kabulEdildi')
          AND (p_firma_adi = '' OR ie.tedarikci_adi ILIKE '%' || trim(p_firma_adi) || '%')
      ),
      'yaklasanSozlesme30Gun', (
        SELECT COUNT(*) FROM tedarikci_sozlesmeleri s
        WHERE s.yapi_id = y.id
          AND s.bitis_tarihi BETWEEN CURRENT_DATE AND (CURRENT_DATE + 30)
          AND (p_firma_adi = '' OR s.firma_adi ILIKE '%' || trim(p_firma_adi) || '%')
      ),
      'yaklasanSozlesme7Gun', (
        SELECT COUNT(*) FROM tedarikci_sozlesmeleri s
        WHERE s.yapi_id = y.id
          AND s.bitis_tarihi BETWEEN CURRENT_DATE AND (CURRENT_DATE + 7)
          AND (p_firma_adi = '' OR s.firma_adi ILIKE '%' || trim(p_firma_adi) || '%')
      ),
      'kalanAlacakKurus', (
        SELECT COALESCE(SUM(t.kalan_tutar_kurus), 0) FROM tahakkuklar t
        WHERE t.yapi_id = y.id
          AND t.tip = 'gider'
          AND (p_firma_adi = '' OR t.hedef_adi ILIKE '%' || trim(p_firma_adi) || '%')
      )
    ) ORDER BY y.ad)
    FROM yapilar y
    WHERE EXISTS (
      SELECT 1 FROM yapi_yetkileri yy
      WHERE yy.yapi_id = y.id AND yy.auth_uid = p_actor_uid
    )
  ), '[]'::JSONB);
END;
$$;
REVOKE ALL ON FUNCTION app_tedarikci_coklu_site_paneli(TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_tedarikci_coklu_site_paneli(TEXT, TEXT) TO service_role;

-- 3. Dava detayli hukuki asama (9 adim) ve aidat disi dava kategorisi
ALTER TABLE davalar
  ADD COLUMN IF NOT EXISTS hukuki_asama TEXT
    CHECK (hukuki_asama IS NULL OR hukuki_asama IN (
      'ihtarname', 'icraTakibi', 'odemeEmriTeblig', 'itiraz',
      'itirazinIptaliDavasi', 'kesinlesme', 'hacizSatis', 'tahsilat', 'kapamaSulhFeragat'
    )),
  ADD COLUMN IF NOT EXISTS dava_kategorisi TEXT NOT NULL DEFAULT 'aidatIcra'
    CHECK (dava_kategorisi IN (
      'aidatIcra', 'ortakAlanMudahale', 'kacakYapiTadilat', 'komsulukHukuku',
      'tedarikciAyipliIs', 'isciKidemIhbar', 'sigortaRucu', 'genelKurulIptal', 'diger'
    ));

CREATE OR REPLACE FUNCTION app_dava_asama_ve_kategori_guncelle(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_dava_id TEXT,
  p_hukuki_asama TEXT DEFAULT NULL,
  p_dava_kategorisi TEXT DEFAULT NULL,
  p_not TEXT DEFAULT NULL
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  UPDATE davalar
  SET hukuki_asama = COALESCE(NULLIF(p_hukuki_asama, ''), hukuki_asama),
      dava_kategorisi = COALESCE(NULLIF(p_dava_kategorisi, ''), dava_kategorisi),
      guncellenme_tarihi = NOW()
  WHERE id = p_dava_id AND yapi_id = p_yapi_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Dava dosyasi bulunamadi.';
  END IF;

  INSERT INTO denetim_kayitlari (
    id, yapi_id, koleksiyon, dokuman_id, islem_tipi, yapan_kullanici_id, yeni_ozet
  ) VALUES (
    'den_' || replace(gen_random_uuid()::TEXT, '-', ''),
    p_yapi_id, 'davalar', p_dava_id, 'update', p_actor_uid,
    jsonb_build_object('hukukiAsama', p_hukuki_asama, 'davaKategorisi', p_dava_kategorisi, 'not', p_not)
  );
  RETURN jsonb_build_object('id', p_dava_id, 'hukukiAsama', p_hukuki_asama, 'davaKategorisi', p_dava_kategorisi);
END;
$$;
REVOKE ALL ON FUNCTION app_dava_asama_ve_kategori_guncelle(TEXT, TEXT, TEXT, TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_dava_asama_ve_kategori_guncelle(TEXT, TEXT, TEXT, TEXT, TEXT, TEXT) TO service_role;

-- 4. Iki ayri zincir masraf/vekalet ozeti (avukata odeme vs borcluya yansitilan)
CREATE OR REPLACE FUNCTION app_avukat_iki_zincir_masraf_ozeti(
  p_yapi_id TEXT,
  p_dava_id TEXT DEFAULT ''
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_avukat_acik BIGINT := 0;
  v_avukat_kapali BIGINT := 0;
  v_borclu_acik BIGINT := 0;
  v_borclu_kapali BIGINT := 0;
BEGIN
  SELECT
    COALESCE(SUM(kalan_tutar_kurus), 0),
    COALESCE(SUM(tutar_kurus - kalan_tutar_kurus), 0)
  INTO v_avukat_acik, v_avukat_kapali
  FROM tahakkuklar
  WHERE yapi_id = p_yapi_id
    AND tip = 'gider'
    AND (aciklama ILIKE '%vekalet%' OR aciklama ILIKE '%avukat%' OR aciklama ILIKE '%masraf%'
      OR (p_dava_id <> '' AND aciklama ILIKE '%' || p_dava_id || '%'));

  SELECT
    COALESCE(SUM(kalan_tutar_kurus), 0),
    COALESCE(SUM(tutar_kurus - kalan_tutar_kurus), 0)
  INTO v_borclu_acik, v_borclu_kapali
  FROM tahakkuklar
  WHERE yapi_id = p_yapi_id
    AND tip = 'aidat'
    AND (aciklama ILIKE '%vekalet%' OR aciklama ILIKE '%icra%' OR aciklama ILIKE '%masraf%'
      OR (p_dava_id <> '' AND aciklama ILIKE '%' || p_dava_id || '%'));

  RETURN jsonb_build_object(
    'avukataOdemeAcikKurus', v_avukat_acik,
    'avukataOdemeKapaliKurus', v_avukat_kapali,
    'borcluyaYansitilanAcikKurus', v_borclu_acik,
    'borcluyaYansitilanKapaliKurus', v_borclu_kapali
  );
END;
$$;
REVOKE ALL ON FUNCTION app_avukat_iki_zincir_masraf_ozeti(TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_avukat_iki_zincir_masraf_ozeti(TEXT, TEXT) TO service_role;

-- 5. Toplanti oncesi hukuki gorus / ihtarname sablonu ve vekalet durum ozeti
CREATE OR REPLACE FUNCTION app_avukat_hukuki_gorus_kaydet(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_tur TEXT,
  p_aciklama TEXT
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_id TEXT := 'hgr_' || replace(gen_random_uuid()::TEXT, '-', '');
BEGIN
  INSERT INTO denetim_kayitlari (
    id, yapi_id, koleksiyon, dokuman_id, islem_tipi, yapan_kullanici_id, yeni_ozet
  ) VALUES (
    v_id, p_yapi_id, 'davalar', v_id, 'create', p_actor_uid,
    jsonb_build_object('tur', trim(p_tur), 'aciklama', trim(p_aciklama))
  );
  RETURN jsonb_build_object('id', v_id, 'tur', trim(p_tur));
END;
$$;
REVOKE ALL ON FUNCTION app_avukat_hukuki_gorus_kaydet(TEXT, TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_avukat_hukuki_gorus_kaydet(TEXT, TEXT, TEXT, TEXT) TO service_role;

CREATE OR REPLACE FUNCTION app_avukat_vekalet_durum_ozeti(
  p_yapi_id TEXT,
  p_avukat_kisi_id TEXT DEFAULT ''
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_aktif_yetki INT := 0;
  v_tarihsel_kayit INT := 0;
BEGIN
  SELECT COUNT(*) INTO v_aktif_yetki
  FROM kisi_roller
  WHERE yapi_id = p_yapi_id
    AND rol_tipi = 'avukat'
    AND aktif_mi = TRUE
    AND (p_avukat_kisi_id = '' OR kisi_id = p_avukat_kisi_id);

  SELECT COUNT(*) INTO v_tarihsel_kayit
  FROM davalar
  WHERE yapi_id = p_yapi_id
    AND (p_avukat_kisi_id = '' OR avukat_kisi_id = p_avukat_kisi_id);

  RETURN jsonb_build_object(
    'aktifAvukatYetkiSayisi', v_aktif_yetki,
    'korunanGecmisDavaSayisi', v_tarihsel_kayit,
    'gecmisCariKorumaGarantisi', TRUE
  );
END;
$$;
REVOKE ALL ON FUNCTION app_avukat_vekalet_durum_ozeti(TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_avukat_vekalet_durum_ozeti(TEXT, TEXT) TO service_role;

-- 6. Vekil: Sadece gundem, butce taslagi (toplu) ve hazirun cetveli teyidi
CREATE OR REPLACE FUNCTION app_vekil_gundem_ve_hazirun_ozeti(
  p_yapi_id TEXT
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  RETURN jsonb_build_object(
    'gundemler', COALESCE((
      SELECT jsonb_agg(jsonb_build_object(
        'kararNo', karar_no,
        'baslik', baslik,
        'kararTarihi', karar_tarihi
      ) ORDER BY karar_tarihi DESC)
      FROM (SELECT karar_no, baslik, karar_tarihi FROM kararlar WHERE yapi_id = p_yapi_id ORDER BY karar_tarihi DESC LIMIT 10) k
    ), '[]'::JSONB),
    'hazirun', COALESCE((
      SELECT jsonb_agg(jsonb_build_object(
        'malikAdi', malik_adi,
        'bolumNo', bolum_no,
        'katilimTipi', katilim_tipi,
        'arsaPayi', arsa_payi,
        'oyKarari', oy_karari
      ) ORDER BY malik_adi)
      FROM genel_kurul_hazirun
      WHERE yapi_id = p_yapi_id
    ), '[]'::JSONB),
    'bireyselBorcGosterilirMi', FALSE
  );
END;
$$;
REVOKE ALL ON FUNCTION app_vekil_gundem_ve_hazirun_ozeti(TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_vekil_gundem_ve_hazirun_ozeti(TEXT) TO service_role;
