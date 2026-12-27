-- =============================================================================
-- Bizim Blok — docs/05-api-contracts.md Uyumluluk Migration'ı (Eksik RPC'ler)
-- Kurallar: AGENTS.md P0 (SECURITY DEFINER, REVOKE/GRANT, Audit, RLS)
-- =============================================================================

-- 1) Açılış Devri Tahakkuku (`acilisDevriOlustur`)
CREATE OR REPLACE FUNCTION app_acilis_devri_olustur(
  p_idempotency_key TEXT,
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_bolum_id TEXT,
  p_tutar_kurus BIGINT,
  p_devir_faiz_kurus BIGINT DEFAULT 0,
  p_devir_tarihi DATE DEFAULT CURRENT_DATE,
  p_aciklama TEXT DEFAULT 'Eski dönemden kalan açılış devri'
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_yapi RECORD;
  v_bolum RECORD;
  v_faiz BIGINT := GREATEST(0, COALESCE(p_devir_faiz_kurus, 0));
  v_id TEXT := 'thk_dev_' || gen_random_uuid()::TEXT;
  v_toplam BIGINT;
BEGIN
  IF p_tutar_kurus IS NULL OR p_tutar_kurus <= 0 THEN
    RAISE EXCEPTION 'DOSYA_GECERSIZ: açılış devri tutarı pozitif olmalıdır';
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM yapi_yetkileri y
    WHERE y.auth_uid = p_actor_uid AND y.yapi_id = p_yapi_id AND y.yonetici_aktif_mi = TRUE
  ) THEN
    RAISE EXCEPTION 'YETKI_YOK: açılış devri ekleme yetkiniz yok';
  END IF;
  SELECT * INTO v_yapi FROM yapilar WHERE id = p_yapi_id;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'KAYIT_BULUNAMADI: yapı bulunamadı';
  END IF;

  IF p_bolum_id IS NOT NULL AND btrim(p_bolum_id) <> '' THEN
    SELECT * INTO v_bolum FROM bolumler WHERE id = p_bolum_id AND yapi_id = p_yapi_id;
    IF NOT FOUND THEN
      RAISE EXCEPTION 'KAYIT_BULUNAMADI: bölüm bulunamadı';
    END IF;
  END IF;

  v_toplam := p_tutar_kurus + v_faiz;

  INSERT INTO tahakkuklar (
    id, yapi_id, bolum_id, kaynak_id, kaynak_turu, kaynak_adi,
    hedef_id, hedef_turu, hedef_adi, tutar_kurus, fon_turu,
    kategori, kategori_kodu, aciklama, zamani, son_odeme,
    yonetici_id, guncel_anapara_kurus, faiz_tutar_kurus,
    faiz_guncel_bakiye_kurus, guncel_bakiye_kurus,
    acilis_devri_mi, aktif_mi
  ) VALUES (
    v_id, p_yapi_id, NULLIF(btrim(COALESCE(p_bolum_id, '')), ''),
    COALESCE(NULLIF(btrim(COALESCE(p_bolum_id, '')), ''), p_yapi_id),
    CASE WHEN v_bolum.id IS NOT NULL THEN 'bolum' ELSE CASE WHEN v_yapi.tur = 'site' THEN 'topluYapi' ELSE 'anaYapi' END END,
    CASE WHEN v_bolum.id IS NOT NULL THEN 'Bölüm ' || v_bolum.bolum_numarasi::TEXT ELSE v_yapi.ad END,
    p_yapi_id,
    CASE WHEN v_yapi.tur = 'site' THEN 'topluYapi' ELSE 'anaYapi' END,
    v_yapi.ad,
    p_tutar_kurus, 'isletme', 'Açılış Devri', 'acilisDevri',
    COALESCE(NULLIF(btrim(COALESCE(p_aciklama, '')), ''), 'Eski dönemden kalan açılış devri'),
    COALESCE(p_devir_tarihi, CURRENT_DATE)::TIMESTAMPTZ,
    COALESCE(p_devir_tarihi, CURRENT_DATE),
    p_actor_uid, p_tutar_kurus, v_faiz, v_faiz, v_toplam,
    TRUE, TRUE
  );

  INSERT INTO denetim_kayitlari (
    id, yapi_id, koleksiyon, dokuman_id, islem_tipi,
    yapan_kullanici_id, yeni_ozet, kaynak_olusturulma_tarihi
  ) VALUES (
    'den_' || gen_random_uuid()::TEXT, p_yapi_id, 'tahakkuklar', v_id, 'create',
    p_actor_uid,
    jsonb_build_object('id', v_id, 'acilisDevri', TRUE, 'tutarKurus', p_tutar_kurus, 'faizKurus', v_faiz),
    NOW()
  );

  RETURN jsonb_build_object('ok', TRUE, 'tahakkukId', v_id);
END;
$$;

-- 2) Cüzdan Güncelleme (`cuzdanGuncelle`) — teknik 'genel' cüzdanı pasiflenemez
CREATE OR REPLACE FUNCTION app_cuzdan_guncelle(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_cuzdan_id TEXT,
  p_gorunen_ad TEXT,
  p_aktif_mi BOOLEAN DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_c RECORD;
  v_ad TEXT := btrim(COALESCE(p_gorunen_ad, ''));
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM yapi_yetkileri y
    WHERE y.auth_uid = p_actor_uid AND y.yapi_id = p_yapi_id AND y.yonetici_aktif_mi = TRUE
  ) THEN
    RAISE EXCEPTION 'YETKI_YOK: cüzdan güncelleme yetkiniz yok';
  END IF;
  SELECT * INTO v_c FROM cuzdanlar WHERE id = p_cuzdan_id AND yapi_id = p_yapi_id FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'KAYIT_BULUNAMADI: cüzdan bulunamadı';
  END IF;
  IF v_c.tip = 'genel' AND COALESCE(p_aktif_mi, TRUE) = FALSE THEN
    RAISE EXCEPTION 'GECERSIZ_DURUM_GECISI: teknik genel cüzdanı pasiflenemez';
  END IF;
  IF char_length(v_ad) < 2 THEN
    v_ad := v_c.gorunen_ad;
  END IF;

  UPDATE cuzdanlar
    SET gorunen_ad = v_ad,
        aktif_mi = COALESCE(p_aktif_mi, aktif_mi)
  WHERE id = p_cuzdan_id;

  INSERT INTO denetim_kayitlari (
    id, yapi_id, koleksiyon, dokuman_id, islem_tipi, yapan_kullanici_id, yeni_ozet, kaynak_olusturulma_tarihi
  ) VALUES (
    'den_' || gen_random_uuid()::TEXT, p_yapi_id, 'cuzdanlar', p_cuzdan_id, 'update',
    p_actor_uid, jsonb_build_object('id', p_cuzdan_id, 'gorunenAd', v_ad, 'aktifMi', COALESCE(p_aktif_mi, v_c.aktif_mi)), NOW()
  );

  RETURN jsonb_build_object('ok', TRUE, 'id', p_cuzdan_id);
END;
$$;

-- 3) Maskeli Cüzdan Özeti (`cuzdanOzetGetir` — 'genel' cüzdanlar gizli)
CREATE OR REPLACE FUNCTION app_cuzdan_ozet_getir(
  p_actor_uid TEXT,
  p_yapi_id TEXT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_toplam BIGINT := 0;
  v_items JSONB := '[]'::JSONB;
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM yapi_yetkileri y
    WHERE y.auth_uid = p_actor_uid AND y.yapi_id = p_yapi_id AND y.yonetici_aktif_mi = TRUE
  ) AND NOT EXISTS (
    SELECT 1 FROM kisi_roller kr
    JOIN kullanicilar ku ON ku.kisi_id = kr.kisi_id
    WHERE ku.id = p_actor_uid AND kr.yapi_id = p_yapi_id AND kr.rol_tipi IN ('denetci', 'temsilci') AND kr.aktif_mi = TRUE
  ) THEN
    RAISE EXCEPTION 'YETKI_YOK: cüzdan özetini görüntüleme yetkiniz yok';
  END IF;

  SELECT COALESCE(SUM(guncel_bakiye_kurus), 0),
         COALESCE(jsonb_agg(jsonb_build_object(
           'id', id, 'gorunenAd', gorunen_ad, 'tip', tip, 'tur', tur,
           'fonTuru', fon_turu, 'guncelBakiyeKurus', guncel_bakiye_kurus, 'aktifMi', aktif_mi
         ) ORDER BY gorunen_ad), '[]'::JSONB)
  INTO v_toplam, v_items
  FROM cuzdanlar
  WHERE yapi_id = p_yapi_id AND tip <> 'genel' AND aktif_mi = TRUE;

  RETURN jsonb_build_object('ok', TRUE, 'toplamKurus', v_toplam, 'items', v_items);
END;
$$;

-- 4) Bütçe / İşletme Projesi Güncelle (`butceGuncelle` & `isletmeProjesiKaydet`)
CREATE OR REPLACE FUNCTION app_butce_guncelle(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_proje_id TEXT,
  p_faiz_orani DOUBLE PRECISION DEFAULT NULL,
  p_aidat_gunu INT DEFAULT NULL,
  p_son_odeme_musadesi INT DEFAULT NULL,
  p_ek_butce_limiti DOUBLE PRECISION DEFAULT NULL,
  p_detaylar TEXT DEFAULT NULL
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
    RAISE EXCEPTION 'YETKI_YOK: bütçe güncelleme yetkiniz yok';
  END IF;

  UPDATE isletme_projeleri
    SET faiz_orani = COALESCE(p_faiz_orani, faiz_orani),
        aidat_gunu = COALESCE(p_aidat_gunu, aidat_gunu),
        son_odeme_musadesi = COALESCE(p_son_odeme_musadesi, son_odeme_musadesi),
        ek_butce_limiti = COALESCE(p_ek_butce_limiti, ek_butce_limiti),
        detaylar = COALESCE(p_detaylar, detaylar)
  WHERE id = p_proje_id AND yapi_id = p_yapi_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'KAYIT_BULUNAMADI: işletme projesi bulunamadı';
  END IF;

  INSERT INTO denetim_kayitlari (
    id, yapi_id, koleksiyon, dokuman_id, islem_tipi, yapan_kullanici_id, yeni_ozet, kaynak_olusturulma_tarihi
  ) VALUES (
    'den_' || gen_random_uuid()::TEXT, p_yapi_id, 'isletme_projeleri', p_proje_id, 'update',
    p_actor_uid, jsonb_build_object('id', p_proje_id, 'faizOrani', p_faiz_orani, 'aidatGunu', p_aidat_gunu), NOW()
  );

  RETURN jsonb_build_object('ok', TRUE, 'id', p_proje_id);
END;
$$;

CREATE OR REPLACE FUNCTION app_isletme_projesi_kaydet(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_donem_baslangici DATE,
  p_donem_bitisi DATE,
  p_faiz_orani DOUBLE PRECISION DEFAULT 5.0,
  p_aidat_gunu INT DEFAULT 1,
  p_son_odeme_musadesi INT DEFAULT 5,
  p_detaylar TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_yapi RECORD;
  v_id TEXT := 'prj_' || gen_random_uuid()::TEXT;
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM yapi_yetkileri y
    WHERE y.auth_uid = p_actor_uid AND y.yapi_id = p_yapi_id AND y.yonetici_aktif_mi = TRUE
  ) THEN
    RAISE EXCEPTION 'YETKI_YOK: işletme projesi oluşturma yetkiniz yok';
  END IF;
  SELECT * INTO v_yapi FROM yapilar WHERE id = p_yapi_id;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'KAYIT_BULUNAMADI: yapı bulunamadı';
  END IF;

  INSERT INTO isletme_projeleri (
    id, yapi_id, yapi_adi, yonetici_id, donem_baslangici, donem_bitisi,
    aidat_gunu, son_odeme_musadesi, faiz_orani, detaylar, kesinlesti_mi, gecici_mi
  ) VALUES (
    v_id, p_yapi_id, v_yapi.ad, p_actor_uid, p_donem_baslangici, p_donem_bitisi,
    GREATEST(1, LEAST(31, COALESCE(p_aidat_gunu, 1))),
    GREATEST(0, COALESCE(p_son_odeme_musadesi, 5)),
    GREATEST(0, LEAST(20, COALESCE(p_faiz_orani, 5.0))),
    p_detaylar, FALSE, TRUE
  );

  RETURN jsonb_build_object('ok', TRUE, 'projeId', v_id, 'kesinlestiMi', FALSE);
END;
$$;

-- 5) Toplu Borçlandırma (`topluBorclandirmaOlustur` — Largest Remainder)
CREATE OR REPLACE FUNCTION app_toplu_borclandirma_olustur(
  p_idempotency_key TEXT,
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_toplam_tutar_kurus BIGINT,
  p_kategori_kodu TEXT DEFAULT 'aidat',
  p_aciklama TEXT DEFAULT 'Toplu Borçlandırma',
  p_son_odeme DATE DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_yapi RECORD;
  v_count INT;
  v_base BIGINT;
  v_rem BIGINT;
  v_idx INT := 0;
  v_b RECORD;
  v_tutar BIGINT;
  v_toplu_id TEXT := 'tpl_' || gen_random_uuid()::TEXT;
BEGIN
  IF p_toplam_tutar_kurus IS NULL OR p_toplam_tutar_kurus <= 0 THEN
    RAISE EXCEPTION 'DOSYA_GECERSIZ: toplam tutar pozitif olmalıdır';
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM yapi_yetkileri y
    WHERE y.auth_uid = p_actor_uid AND y.yapi_id = p_yapi_id AND y.yonetici_aktif_mi = TRUE
  ) THEN
    RAISE EXCEPTION 'YETKI_YOK: toplu borçlandırma yetkiniz yok';
  END IF;
  SELECT * INTO v_yapi FROM yapilar WHERE id = p_yapi_id;
  SELECT COUNT(*) INTO v_count FROM bolumler WHERE yapi_id = p_yapi_id;
  IF v_count = 0 THEN
    RAISE EXCEPTION 'KAYIT_BULUNAMADI: yapıda borçlandırılacak bölüm yok';
  END IF;

  v_base := p_toplam_tutar_kurus / v_count;
  v_rem := p_toplam_tutar_kurus % v_count;

  FOR v_b IN SELECT * FROM bolumler WHERE yapi_id = p_yapi_id ORDER BY bolum_numarasi ASC LOOP
    v_idx := v_idx + 1;
    v_tutar := v_base + CASE WHEN v_idx <= v_rem THEN 1 ELSE 0 END;
    IF v_tutar > 0 THEN
      INSERT INTO tahakkuklar (
        id, yapi_id, bolum_id, kaynak_id, kaynak_turu, kaynak_adi,
        hedef_id, hedef_turu, hedef_adi, tutar_kurus, fon_turu,
        kategori, kategori_kodu, dagitim_modeli, aciklama, zamani, son_odeme,
        toplu_islem_id, yonetici_id, guncel_anapara_kurus, guncel_bakiye_kurus, aktif_mi
      ) VALUES (
        'thk_' || gen_random_uuid()::TEXT, p_yapi_id, v_b.id,
        v_b.id, 'bolum', 'Bölüm ' || v_b.bolum_numarasi::TEXT,
        p_yapi_id, CASE WHEN v_yapi.tur = 'site' THEN 'topluYapi' ELSE 'anaYapi' END, v_yapi.ad,
        v_tutar, 'isletme', COALESCE(p_kategori_kodu, 'aidat'), COALESCE(p_kategori_kodu, 'aidat'),
        'esit', COALESCE(p_aciklama, 'Toplu Borçlandırma'), NOW(), COALESCE(p_son_odeme, CURRENT_DATE + 15),
        v_toplu_id, p_actor_uid, v_tutar, v_tutar, TRUE
      );
    END IF;
  END LOOP;

  RETURN jsonb_build_object('ok', TRUE, 'topluIslemId', v_toplu_id, 'uretilenAdet', v_count);
END;
$$;

-- 6) Toplu Ters Kayıt (`topluTersKayitOlustur`)
CREATE OR REPLACE FUNCTION app_toplu_ters_kayit_olustur(
  p_idempotency_key TEXT,
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_toplu_islem_id TEXT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_adet INT := 0;
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM yapi_yetkileri y
    WHERE y.auth_uid = p_actor_uid AND y.yapi_id = p_yapi_id AND y.yonetici_aktif_mi = TRUE
  ) THEN
    RAISE EXCEPTION 'YETKI_YOK: toplu ters kayıt yetkiniz yok';
  END IF;

  UPDATE tahakkuklar
    SET guncel_anapara_kurus = 0,
        faiz_guncel_bakiye_kurus = 0,
        faiz_guncel_temerrut_bakiye_kurus = 0,
        guncel_bakiye_kurus = 0,
        aktif_mi = FALSE,
        aciklama = aciklama || ' [Ters Kayıt]'
  WHERE yapi_id = p_yapi_id
    AND toplu_islem_id = p_toplu_islem_id
    AND aktif_mi = TRUE;
  GET DIAGNOSTICS v_adet = ROW_COUNT;

  INSERT INTO denetim_kayitlari (
    id, yapi_id, koleksiyon, dokuman_id, islem_tipi, yapan_kullanici_id, yeni_ozet, kaynak_olusturulma_tarihi
  ) VALUES (
    'den_' || gen_random_uuid()::TEXT, p_yapi_id, 'tahakkuklar', p_toplu_islem_id, 'update',
    p_actor_uid, jsonb_build_object('topluIslemId', p_toplu_islem_id, 'iptalEdilenAdet', v_adet), NOW()
  );

  RETURN jsonb_build_object('ok', TRUE, 'topluIslemId', p_toplu_islem_id, 'iptalEdilenAdet', v_adet);
END;
$$;

-- 7) Blok Oluştur & Blok Özeti (`blokOlustur`, `blokOzet`, `temsilciBlokOzetGetir`, `blokNotuEkle`)
CREATE OR REPLACE FUNCTION app_blok_olustur(
  p_actor_uid TEXT,
  p_ust_yapi_id TEXT,
  p_ad TEXT,
  p_arsa_alani DOUBLE PRECISION DEFAULT 500,
  p_harici_yonetim_mi BOOLEAN DEFAULT FALSE
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_id TEXT := 'blok_' || gen_random_uuid()::TEXT;
  v_ad TEXT := btrim(COALESCE(p_ad, ''));
BEGIN
  IF char_length(v_ad) < 1 THEN
    RAISE EXCEPTION 'DOSYA_GECERSIZ: blok adı gerekli';
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM yapi_yetkileri y
    WHERE y.auth_uid = p_actor_uid AND y.yapi_id = p_ust_yapi_id AND y.yonetici_aktif_mi = TRUE
  ) THEN
    RAISE EXCEPTION 'YETKI_YOK: blok ekleme yetkiniz yok';
  END IF;

  INSERT INTO yapilar (id, ad, tip, tur, ust_yapi_id, arsa_alani, arama_anahtarlari)
  VALUES (v_id, v_ad, 'alt', 'site', p_ust_yapi_id, GREATEST(1, COALESCE(p_arsa_alani, 500)), ARRAY[app_turkce_ara_normalize(v_ad)]);

  IF NOT COALESCE(p_harici_yonetim_mi, FALSE) THEN
    INSERT INTO yapi_yetkileri (yapi_id, auth_uid, yonetici_aktif_mi)
    VALUES (v_id, p_actor_uid, TRUE)
    ON CONFLICT (yapi_id, auth_uid) DO UPDATE SET yonetici_aktif_mi = TRUE;
  END IF;

  RETURN jsonb_build_object('ok', TRUE, 'id', v_id, 'ad', v_ad);
END;
$$;

CREATE OR REPLACE FUNCTION app_blok_ozet_getir(
  p_actor_uid TEXT,
  p_yapi_id TEXT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_blok_sayisi INT := 0;
  v_bolum_sayisi INT := 0;
BEGIN
  SELECT COUNT(*) INTO v_blok_sayisi FROM yapilar WHERE ust_yapi_id = p_yapi_id;
  SELECT COUNT(*) INTO v_bolum_sayisi
  FROM bolumler b
  WHERE b.yapi_id = p_yapi_id OR b.yapi_id IN (SELECT id FROM yapilar WHERE ust_yapi_id = p_yapi_id);

  RETURN jsonb_build_object('ok', TRUE, 'yapiId', p_yapi_id, 'blokSayisi', v_blok_sayisi, 'bolumSayisi', v_bolum_sayisi);
END;
$$;

CREATE OR REPLACE FUNCTION app_blok_notu_ekle(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_not_metni TEXT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_id TEXT := 'not_' || gen_random_uuid()::TEXT;
BEGIN
  IF char_length(btrim(COALESCE(p_not_metni, ''))) < 3 THEN
    RAISE EXCEPTION 'DOSYA_GECERSIZ: not metni en az 3 karakter olmalıdır';
  END IF;
  INSERT INTO denetim_kayitlari (
    id, yapi_id, koleksiyon, dokuman_id, islem_tipi, yapan_kullanici_id, yeni_ozet, kaynak_olusturulma_tarihi
  ) VALUES (
    'den_' || gen_random_uuid()::TEXT, p_yapi_id, 'blok_notlari', v_id, 'create',
    p_actor_uid, jsonb_build_object('notId', v_id, 'metin', btrim(p_not_metni)), NOW()
  );
  RETURN jsonb_build_object('ok', TRUE, 'notId', v_id);
END;
$$;

-- 8) Dava Yardımcı RPC'leri (`davaKapat`, `davayaTahakkukEkle`, `avukatDavaOneriKararVer`, `avukatDavaOzetGetir`)
CREATE OR REPLACE FUNCTION app_dava_kapat(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_dava_id TEXT,
  p_durum TEXT DEFAULT 'sonuclandi'
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF p_durum NOT IN ('sonuclandi', 'tahsilEdildi', 'reddedildi', 'feragat', 'sulh') THEN
    RAISE EXCEPTION 'GECERSIZ_DURUM_GECISI: terminal kapanış durumu geçersiz';
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM yapi_yetkileri y
    WHERE y.auth_uid = p_actor_uid AND y.yapi_id = p_yapi_id AND y.yonetici_aktif_mi = TRUE
  ) THEN
    RAISE EXCEPTION 'YETKI_YOK: dava kapatma yetkiniz yok';
  END IF;

  UPDATE davalar SET durum = p_durum WHERE id = p_dava_id AND yapi_id = p_yapi_id;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'KAYIT_BULUNAMADI: dava bulunamadı';
  END IF;

  UPDATE tahakkuklar
    SET faiz_durduruldu_mu = TRUE, yasal_takip_bitis_tarihi = CURRENT_DATE
  WHERE dava_id = p_dava_id;

  RETURN jsonb_build_object('ok', TRUE, 'davaId', p_dava_id, 'durum', p_durum);
END;
$$;

CREATE OR REPLACE FUNCTION app_davaya_tahakkuk_ekle(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_dava_id TEXT,
  p_tahakkuk_id TEXT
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
    RAISE EXCEPTION 'YETKI_YOK: davaya borç bağlama yetkiniz yok';
  END IF;

  UPDATE davalar
    SET bagli_tahakkuk_idleri = ARRAY(SELECT DISTINCT unnest(bagli_tahakkuk_idleri || ARRAY[p_tahakkuk_id]))
  WHERE id = p_dava_id AND yapi_id = p_yapi_id;
  UPDATE tahakkuklar SET dava_id = p_dava_id WHERE id = p_tahakkuk_id AND yapi_id = p_yapi_id;

  RETURN jsonb_build_object('ok', TRUE, 'davaId', p_dava_id, 'tahakkukId', p_tahakkuk_id);
END;
$$;

CREATE OR REPLACE FUNCTION app_avukat_dava_oneri_karar_ver(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_dava_id TEXT,
  p_onayla_mi BOOLEAN,
  p_aciklama TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_d RECORD;
  v_yeni_durum TEXT;
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM yapi_yetkileri y
    WHERE y.auth_uid = p_actor_uid AND y.yapi_id = p_yapi_id AND y.yonetici_aktif_mi = TRUE
  ) THEN
    RAISE EXCEPTION 'YETKI_YOK: dava önerisi onaylama yetkiniz yok';
  END IF;
  SELECT * INTO v_d FROM davalar WHERE id = p_dava_id AND yapi_id = p_yapi_id FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'KAYIT_BULUNAMADI: dava bulunamadı';
  END IF;
  IF v_d.onerilen_durum IS NULL THEN
    RAISE EXCEPTION 'GECERSIZ_DURUM_GECISI: bekleyen avukat önerisi yok';
  END IF;

  v_yeni_durum := CASE WHEN p_onayla_mi THEN v_d.onerilen_durum ELSE v_d.durum END;
  UPDATE davalar
    SET durum = v_yeni_durum,
        onerilen_durum = NULL,
        onerilen_durum_aciklama = NULLIF(btrim(COALESCE(p_aciklama, '')), '')
  WHERE id = p_dava_id;

  RETURN jsonb_build_object('ok', TRUE, 'davaId', p_dava_id, 'durum', v_yeni_durum);
END;
$$;

CREATE OR REPLACE FUNCTION app_avukat_dava_ozet_getir(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_dava_id TEXT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_d RECORD;
  v_tahakkuklar JSONB := '[]'::JSONB;
BEGIN
  SELECT * INTO v_d FROM davalar WHERE id = p_dava_id AND yapi_id = p_yapi_id;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'KAYIT_BULUNAMADI: dava bulunamadı';
  END IF;

  SELECT COALESCE(jsonb_agg(jsonb_build_object(
    'id', id, 'aciklama', aciklama, 'tutarKurus', tutar_kurus, 'guncelBakiyeKurus', guncel_bakiye_kurus
  )), '[]'::JSONB) INTO v_tahakkuklar
  FROM tahakkuklar
  WHERE id = ANY(v_d.bagli_tahakkuk_idleri);

  RETURN jsonb_build_object(
    'ok', TRUE,
    'dava', jsonb_build_object('id', v_d.id, 'dosyaNo', v_d.dosya_no, 'mahkemeAdi', v_d.mahkeme_adi, 'durum', v_d.durum, 'onerilenDurum', v_d.onerilen_durum),
    'tahakkukOzetleri', v_tahakkuklar
  );
END;
$$;

-- 9) Cihaz & Oturum (`cihazKaydet`, `tumCihazlardanCikisYap`)
CREATE OR REPLACE FUNCTION app_cihaz_kaydet(
  p_actor_uid TEXT,
  p_cihaz_id TEXT,
  p_fcm_token TEXT,
  p_platform TEXT DEFAULT 'web',
  p_cihaz_modeli TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  INSERT INTO kullanici_cihazlari (kullanici_id, cihaz_id, fcm_token, platform, cihaz_modeli, son_guncelleme_tarihi)
  VALUES (p_actor_uid, p_cihaz_id, p_fcm_token, p_platform, p_cihaz_modeli, NOW())
  ON CONFLICT (kullanici_id, cihaz_id) DO UPDATE
    SET fcm_token = EXCLUDED.fcm_token,
        platform = EXCLUDED.platform,
        cihaz_modeli = EXCLUDED.cihaz_modeli,
        son_guncelleme_tarihi = NOW();
  RETURN jsonb_build_object('ok', TRUE, 'cihazId', p_cihaz_id);
END;
$$;

CREATE OR REPLACE FUNCTION app_tum_cihazlardan_cikis_yap(
  p_actor_uid TEXT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_silinen INT := 0;
BEGIN
  DELETE FROM kullanici_cihazlari WHERE kullanici_id = p_actor_uid;
  GET DIAGNOSTICS v_silinen = ROW_COUNT;
  RETURN jsonb_build_object('ok', TRUE, 'silinenCihazSayisi', v_silinen);
END;
$$;

-- 10) Özetler & Bakım (`denetciHareketGetir`, `genelKurulOzetGetir`, `sayacOzetGetir`, `odemeNiyetiDurumKontrolCron`, `iletisimGuncelle`, `abonelikYenilemeTalepEt`, `tahsilatManuelMutabakatOnayla`, `malikKiraciGecikmisOzetGetir`, `dayanakKararTalepEt`)
CREATE OR REPLACE FUNCTION app_denetci_hareket_getir(
  p_actor_uid TEXT,
  p_yapi_id TEXT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_items JSONB := '[]'::JSONB;
BEGIN
  SELECT COALESCE(jsonb_agg(jsonb_build_object(
    'id', id, 'tutarKurus', tutar_kurus, 'yontem', yontem, 'fonTuru', fon_turu, 'tarih', zamani
  ) ORDER BY zamani DESC), '[]'::JSONB) INTO v_items
  FROM (SELECT * FROM tahsilatlar WHERE yapi_id = p_yapi_id ORDER BY zamani DESC LIMIT 50) t;
  RETURN jsonb_build_object('ok', TRUE, 'items', v_items);
END;
$$;

CREATE OR REPLACE FUNCTION app_genel_kurul_ozet_getir(p_actor_uid TEXT, p_yapi_id TEXT)
RETURNS JSONB LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE v_gk INT := 0; v_ank INT := 0;
BEGIN
  SELECT COUNT(*) INTO v_gk FROM genel_kurullar WHERE yapi_id = p_yapi_id;
  SELECT COUNT(*) INTO v_ank FROM anketler WHERE yapi_id = p_yapi_id;
  RETURN jsonb_build_object('ok', TRUE, 'genelKurulSayisi', v_gk, 'anketSayisi', v_ank);
END;
$$;

CREATE OR REPLACE FUNCTION app_sayac_ozet_getir(p_actor_uid TEXT, p_yapi_id TEXT)
RETURNS JSONB LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE v_adet INT := 0;
BEGIN
  SELECT COUNT(*) INTO v_adet FROM sayac_dagitim_donemleri WHERE yapi_id = p_yapi_id;
  RETURN jsonb_build_object('ok', TRUE, 'donemSayisi', v_adet);
END;
$$;

CREATE OR REPLACE FUNCTION app_odeme_niyeti_durum_kontrol_cron()
RETURNS JSONB LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE v_adet INT := 0;
BEGIN
  UPDATE odeme_niyetleri
    SET durum = 'zamanAsimi', guncellenme_tarihi = NOW()
  WHERE durum IN ('baslatildi', 'isleniyor')
    AND olusturulma_tarihi < NOW() - INTERVAL '15 minutes';
  GET DIAGNOSTICS v_adet = ROW_COUNT;
  RETURN jsonb_build_object('ok', TRUE, 'zamanAsimiAdet', v_adet);
END;
$$;

CREATE OR REPLACE FUNCTION app_iletisim_guncelle(p_actor_uid TEXT, p_kisi_id TEXT, p_birincil_iletisim TEXT)
RETURNS JSONB LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
BEGIN
  UPDATE kisiler SET birincil_iletisim = btrim(p_birincil_iletisim), guncellenme_tarihi = NOW() WHERE id = p_kisi_id;
  RETURN jsonb_build_object('ok', TRUE, 'kisiId', p_kisi_id);
END;
$$;

CREATE OR REPLACE FUNCTION app_abonelik_yenileme_talep_et(p_actor_uid TEXT, p_organizasyon_id TEXT, p_aciklama TEXT DEFAULT NULL)
RETURNS JSONB LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE v_id TEXT := 'tal_' || gen_random_uuid()::TEXT;
BEGIN
  INSERT INTO denetim_kayitlari (id, koleksiyon, dokuman_id, islem_tipi, yapan_kullanici_id, yeni_ozet, kaynak_olusturulma_tarihi)
  VALUES ('den_' || gen_random_uuid()::TEXT, 'organizasyonlar', p_organizasyon_id, 'update', p_actor_uid,
    jsonb_build_object('talepId', v_id, 'tip', 'abonelikYenileme', 'aciklama', COALESCE(p_aciklama, '')), NOW());
  RETURN jsonb_build_object('ok', TRUE, 'talepId', v_id, 'durum', 'beklemede');
END;
$$;

CREATE OR REPLACE FUNCTION app_tahsilat_manuel_mutabakat_onayla(p_actor_uid TEXT, p_yapi_id TEXT, p_tahsilat_id TEXT, p_aciklama TEXT DEFAULT NULL)
RETURNS JSONB LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE v_id TEXT := 'den_' || gen_random_uuid()::TEXT;
BEGIN
  INSERT INTO denetim_kayitlari (id, yapi_id, koleksiyon, dokuman_id, islem_tipi, yapan_kullanici_id, yeni_ozet, kaynak_olusturulma_tarihi)
  VALUES (v_id, p_yapi_id, 'tahsilatlar', p_tahsilat_id, 'manualReconciliation', p_actor_uid,
    jsonb_build_object('tahsilatId', p_tahsilat_id, 'aciklama', COALESCE(p_aciklama, '')), NOW());
  RETURN jsonb_build_object('ok', TRUE, 'denetimId', v_id);
END;
$$;

CREATE OR REPLACE FUNCTION app_malik_kiraci_gecikmis_ozet_getir(p_actor_uid TEXT, p_yapi_id TEXT, p_bolum_id TEXT)
RETURNS JSONB LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE v_toplam BIGINT := 0; v_adet INT := 0;
BEGIN
  SELECT COALESCE(SUM(guncel_bakiye_kurus), 0), COUNT(*)
  INTO v_toplam, v_adet
  FROM tahakkuklar
  WHERE yapi_id = p_yapi_id AND bolum_id = p_bolum_id AND aktif_mi = TRUE AND son_odeme < CURRENT_DATE;
  RETURN jsonb_build_object('ok', TRUE, 'gecikmisToplamKurus', v_toplam, 'gecikmisAdet', v_adet);
END;
$$;

CREATE OR REPLACE FUNCTION app_dayanak_karar_talep_et(p_actor_uid TEXT, p_yapi_id TEXT, p_tahakkuk_id TEXT, p_aciklama TEXT DEFAULT NULL)
RETURNS JSONB LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE v_id TEXT := 'bld_' || gen_random_uuid()::TEXT;
BEGIN
  INSERT INTO denetim_kayitlari (id, yapi_id, koleksiyon, dokuman_id, islem_tipi, yapan_kullanici_id, yeni_ozet, kaynak_olusturulma_tarihi)
  VALUES ('den_' || gen_random_uuid()::TEXT, p_yapi_id, 'tahakkuklar', p_tahakkuk_id, 'create', p_actor_uid,
    jsonb_build_object('bildirimId', v_id, 'tip', 'dayanakKararTalebi', 'aciklama', COALESCE(p_aciklama, '')), NOW());
  RETURN jsonb_build_object('ok', TRUE, 'bildirimId', v_id);
END;
$$;

REVOKE ALL ON FUNCTION app_acilis_devri_olustur(TEXT, TEXT, TEXT, TEXT, BIGINT, BIGINT, DATE, TEXT) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION app_cuzdan_guncelle(TEXT, TEXT, TEXT, TEXT, BOOLEAN) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION app_cuzdan_ozet_getir(TEXT, TEXT) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION app_butce_guncelle(TEXT, TEXT, TEXT, DOUBLE PRECISION, INT, INT, DOUBLE PRECISION, TEXT) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION app_isletme_projesi_kaydet(TEXT, TEXT, DATE, DATE, DOUBLE PRECISION, INT, INT, TEXT) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION app_toplu_borclandirma_olustur(TEXT, TEXT, TEXT, BIGINT, TEXT, TEXT, DATE) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION app_toplu_ters_kayit_olustur(TEXT, TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION app_blok_olustur(TEXT, TEXT, TEXT, DOUBLE PRECISION, BOOLEAN) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION app_blok_ozet_getir(TEXT, TEXT) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION app_blok_notu_ekle(TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION app_dava_kapat(TEXT, TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION app_davaya_tahakkuk_ekle(TEXT, TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION app_avukat_dava_oneri_karar_ver(TEXT, TEXT, TEXT, BOOLEAN, TEXT) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION app_avukat_dava_ozet_getir(TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION app_cihaz_kaydet(TEXT, TEXT, TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION app_tum_cihazlardan_cikis_yap(TEXT) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION app_denetci_hareket_getir(TEXT, TEXT) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION app_genel_kurul_ozet_getir(TEXT, TEXT) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION app_sayac_ozet_getir(TEXT, TEXT) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION app_odeme_niyeti_durum_kontrol_cron() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION app_iletisim_guncelle(TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION app_abonelik_yenileme_talep_et(TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION app_tahsilat_manuel_mutabakat_onayla(TEXT, TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION app_malik_kiraci_gecikmis_ozet_getir(TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION app_dayanak_karar_talep_et(TEXT, TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;

GRANT EXECUTE ON FUNCTION app_acilis_devri_olustur(TEXT, TEXT, TEXT, TEXT, BIGINT, BIGINT, DATE, TEXT) TO service_role;
GRANT EXECUTE ON FUNCTION app_cuzdan_guncelle(TEXT, TEXT, TEXT, TEXT, BOOLEAN) TO service_role;
GRANT EXECUTE ON FUNCTION app_cuzdan_ozet_getir(TEXT, TEXT) TO service_role;
GRANT EXECUTE ON FUNCTION app_butce_guncelle(TEXT, TEXT, TEXT, DOUBLE PRECISION, INT, INT, DOUBLE PRECISION, TEXT) TO service_role;
GRANT EXECUTE ON FUNCTION app_isletme_projesi_kaydet(TEXT, TEXT, DATE, DATE, DOUBLE PRECISION, INT, INT, TEXT) TO service_role;
GRANT EXECUTE ON FUNCTION app_toplu_borclandirma_olustur(TEXT, TEXT, TEXT, BIGINT, TEXT, TEXT, DATE) TO service_role;
GRANT EXECUTE ON FUNCTION app_toplu_ters_kayit_olustur(TEXT, TEXT, TEXT, TEXT) TO service_role;
GRANT EXECUTE ON FUNCTION app_blok_olustur(TEXT, TEXT, TEXT, DOUBLE PRECISION, BOOLEAN) TO service_role;
GRANT EXECUTE ON FUNCTION app_blok_ozet_getir(TEXT, TEXT) TO service_role;
GRANT EXECUTE ON FUNCTION app_blok_notu_ekle(TEXT, TEXT, TEXT) TO service_role;
GRANT EXECUTE ON FUNCTION app_dava_kapat(TEXT, TEXT, TEXT, TEXT) TO service_role;
GRANT EXECUTE ON FUNCTION app_davaya_tahakkuk_ekle(TEXT, TEXT, TEXT, TEXT) TO service_role;
GRANT EXECUTE ON FUNCTION app_avukat_dava_oneri_karar_ver(TEXT, TEXT, TEXT, BOOLEAN, TEXT) TO service_role;
GRANT EXECUTE ON FUNCTION app_avukat_dava_ozet_getir(TEXT, TEXT, TEXT) TO service_role;
GRANT EXECUTE ON FUNCTION app_cihaz_kaydet(TEXT, TEXT, TEXT, TEXT, TEXT) TO service_role;
GRANT EXECUTE ON FUNCTION app_tum_cihazlardan_cikis_yap(TEXT) TO service_role;
GRANT EXECUTE ON FUNCTION app_denetci_hareket_getir(TEXT, TEXT) TO service_role;
GRANT EXECUTE ON FUNCTION app_genel_kurul_ozet_getir(TEXT, TEXT) TO service_role;
GRANT EXECUTE ON FUNCTION app_sayac_ozet_getir(TEXT, TEXT) TO service_role;
GRANT EXECUTE ON FUNCTION app_odeme_niyeti_durum_kontrol_cron() TO service_role;
GRANT EXECUTE ON FUNCTION app_iletisim_guncelle(TEXT, TEXT, TEXT) TO service_role;
GRANT EXECUTE ON FUNCTION app_abonelik_yenileme_talep_et(TEXT, TEXT, TEXT) TO service_role;
GRANT EXECUTE ON FUNCTION app_tahsilat_manuel_mutabakat_onayla(TEXT, TEXT, TEXT, TEXT) TO service_role;
GRANT EXECUTE ON FUNCTION app_malik_kiraci_gecikmis_ozet_getir(TEXT, TEXT, TEXT) TO service_role;
GRANT EXECUTE ON FUNCTION app_dayanak_karar_talep_et(TEXT, TEXT, TEXT, TEXT) TO service_role;
