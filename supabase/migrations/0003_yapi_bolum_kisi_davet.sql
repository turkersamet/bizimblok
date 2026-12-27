-- =============================================================================
-- Bizim Blok — Faz 1.3: Yapı, Bölüm, Blok, Kişi, İletişim, Davet & Ayarlar RPC'leri
-- Kaynak: docs/02-domain-units-people.md, docs/04-rbac-security.md, docs/05-api-contracts.md
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 1. Yapı Oluştur (`yapiOlustur`)
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION app_yapi_olustur(
  p_actor_uid TEXT,
  p_ad TEXT,
  p_tip TEXT,
  p_tur TEXT,
  p_arsa_alani DOUBLE PRECISION,
  p_ust_yapi_id TEXT DEFAULT NULL,
  p_vergi_numarasi TEXT DEFAULT NULL,
  p_vergi_dairesi TEXT DEFAULT NULL,
  p_kisi_id TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_ad TEXT := btrim(COALESCE(p_ad, ''));
  v_yapi_id TEXT := 'yapi_' || gen_random_uuid()::TEXT;
  v_kisi_id TEXT;
  v_benzer_var_mi BOOLEAN := FALSE;
  v_uyari TEXT := NULL;
BEGIN
  IF p_actor_uid IS NULL OR btrim(p_actor_uid) = '' THEN
    RAISE EXCEPTION 'KIMLIK_DOGRULANMADI: oturum kimliği gerekli';
  END IF;
  IF char_length(v_ad) < 2 OR char_length(v_ad) > 120 THEN
    RAISE EXCEPTION 'DOSYA_GECERSIZ: yapı adı 2-120 karakter olmalıdır';
  END IF;
  IF p_arsa_alani IS NULL OR p_arsa_alani <= 0 THEN
    RAISE EXCEPTION 'DOSYA_GECERSIZ: arsa alanı pozitif olmalıdır';
  END IF;

  IF p_vergi_numarasi IS NOT NULL AND btrim(p_vergi_numarasi) <> '' THEN
    SELECT EXISTS (
      SELECT 1 FROM yapilar
      WHERE vergi_numarasi = btrim(p_vergi_numarasi) AND silinme_tarihi IS NULL
    ) INTO v_benzer_var_mi;
    IF v_benzer_var_mi THEN
      v_uyari := 'Benzer bir yapı zaten mevcut (aynı vergi numarası).';
    END IF;
  END IF;

  SELECT kisi_id INTO v_kisi_id FROM kullanicilar WHERE id = p_actor_uid;
  IF v_kisi_id IS NULL THEN
    v_kisi_id := COALESCE(NULLIF(btrim(p_kisi_id), ''), 'kisi_' || gen_random_uuid()::TEXT);
    INSERT INTO kisiler (id, tipi, adi, yetkili_yapi_idleri, arama_anahtarlari)
    VALUES (v_kisi_id, 'gercek', 'Yönetici', ARRAY[v_yapi_id], ARRAY['yonetici'])
    ON CONFLICT (id) DO NOTHING;

    INSERT INTO kullanicilar (id, kisi_id, ana_tanimlayici, durum)
    VALUES (p_actor_uid, v_kisi_id, p_actor_uid, 'aktif')
    ON CONFLICT (id) DO NOTHING;
  ELSE
    UPDATE kisiler
      SET yetkili_yapi_idleri = array_append(yetkili_yapi_idleri, v_yapi_id)
    WHERE id = v_kisi_id AND NOT (v_yapi_id = ANY(yetkili_yapi_idleri));
  END IF;

  INSERT INTO yapilar (
    id, ad, tip, tur, ust_yapi_id, yonetici_id, arsa_alani,
    vergi_numarasi, vergi_dairesi, arama_anahtarlari, kurulus_tarihi
  ) VALUES (
    v_yapi_id, v_ad, p_tip, p_tur, p_ust_yapi_id, p_actor_uid, p_arsa_alani,
    NULLIF(btrim(COALESCE(p_vergi_numarasi, '')), ''),
    NULLIF(btrim(COALESCE(p_vergi_dairesi, '')), ''),
    app_turkce_ara_normalize(v_ad), NOW()
  );

  IF p_tur = 'blok' AND p_ust_yapi_id IS NOT NULL THEN
    UPDATE yapilar SET blok_sayisi = blok_sayisi + 1 WHERE id = p_ust_yapi_id;
  END IF;

  INSERT INTO kisi_roller (
    id, kisi_id, yapi_id, birim_id, birim_tipi, rol_tipi, aktif_mi, baslangic_tarihi
  ) VALUES (
    'rol_' || gen_random_uuid()::TEXT,
    v_kisi_id, v_yapi_id, v_yapi_id,
    CASE WHEN p_tip = 'toplu' THEN 'topluYapi' WHEN p_tur = 'blok' THEN 'blok' ELSE 'anaYapi' END,
    'yonetici', TRUE, NOW()
  );

  INSERT INTO yapi_yetkileri (
    auth_uid, yapi_id, aktif_roller, yonetici_aktif_mi, gorev_baslangic, gorev_donemleri
  ) VALUES (
    p_actor_uid, v_yapi_id, ARRAY['yonetici'], TRUE, NOW(),
    jsonb_build_array(jsonb_build_object('baslangic', NOW(), 'bitis', NULL))
  );

  RETURN jsonb_build_object(
    'ok', TRUE,
    'id', v_yapi_id,
    'claimRefreshRequired', TRUE,
    'uyari', v_uyari
  );
END;
$$;

-- -----------------------------------------------------------------------------
-- 2. Bölüm Oluştur (`bolumOlustur`)
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION app_bolum_olustur(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_bolum_numarasi INT,
  p_arsa_payi INT,
  p_tip TEXT DEFAULT 'daire',
  p_kapi_numarasi TEXT DEFAULT NULL,
  p_kat INT DEFAULT NULL,
  p_alan_net DOUBLE PRECISION DEFAULT NULL,
  p_aidat_bedeli_kurus BIGINT DEFAULT 0
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_bolum_id TEXT := 'bol_' || gen_random_uuid()::TEXT;
  v_yapi_ust_id TEXT;
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM yapi_yetkileri y
    WHERE y.auth_uid = p_actor_uid AND y.yapi_id = p_yapi_id AND y.yonetici_aktif_mi = TRUE
  ) THEN
    RAISE EXCEPTION 'YETKI_YOK: bölüm oluşturma yetkiniz yok';
  END IF;

  INSERT INTO bolumler (
    id, yapi_id, bolum_numarasi, arsa_payi, tip, kapi_numarasi, kat, alan_net,
    aidat_bedeli_kurus, arama_anahtarlari
  ) VALUES (
    v_bolum_id, p_yapi_id, p_bolum_numarasi, p_arsa_payi, p_tip,
    p_kapi_numarasi, p_kat, p_alan_net, COALESCE(p_aidat_bedeli_kurus, 0),
    ARRAY[p_tip, p_bolum_numarasi::TEXT]
  );

  UPDATE yapilar SET toplam_bolum_sayisi = toplam_bolum_sayisi + 1 WHERE id = p_yapi_id
  RETURNING ust_yapi_id INTO v_yapi_ust_id;

  IF v_yapi_ust_id IS NOT NULL THEN
    UPDATE yapilar SET toplam_bolum_sayisi = toplam_bolum_sayisi + 1 WHERE id = v_yapi_ust_id;
  END IF;

  RETURN jsonb_build_object('ok', TRUE, 'id', v_bolum_id);
END;
$$;

-- -----------------------------------------------------------------------------
-- 3. Kişi Oluştur / Güncelle (`kisiOlustur`, `kisiGuncelle`) & İletişim (`iletisimGuncelle`)
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION app_kisi_olustur(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_tipi TEXT,
  p_adi TEXT,
  p_birincil_iletisim TEXT DEFAULT NULL,
  p_tckn TEXT DEFAULT NULL,
  p_resmi_adi TEXT DEFAULT NULL,
  p_vergi_numarasi TEXT DEFAULT NULL,
  p_vergi_dairesi TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_kisi_id TEXT := 'kisi_' || gen_random_uuid()::TEXT;
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM yapi_yetkileri y
    WHERE y.auth_uid = p_actor_uid AND y.yapi_id = p_yapi_id AND y.yonetici_aktif_mi = TRUE
  ) THEN
    RAISE EXCEPTION 'YETKI_YOK: kişi oluşturma yetkiniz yok';
  END IF;

  INSERT INTO kisiler (
    id, tipi, adi, resmi_adi, vergi_numarasi, vergi_dairesi,
    birincil_iletisim, yapi_id, yetkili_yapi_idleri, arama_anahtarlari
  ) VALUES (
    v_kisi_id, p_tipi, btrim(p_adi), p_resmi_adi, p_vergi_numarasi, p_vergi_dairesi,
    p_birincil_iletisim, p_yapi_id, ARRAY[p_yapi_id],
    app_turkce_ara_normalize(COALESCE(p_adi, '') || ' ' || COALESCE(p_resmi_adi, ''))
  );

  IF p_tckn IS NOT NULL AND btrim(p_tckn) <> '' THEN
    INSERT INTO kisi_hassas_veriler (kisi_id, kimlik_no)
    VALUES (v_kisi_id, btrim(p_tckn));
  END IF;

  RETURN jsonb_build_object('ok', TRUE, 'kisiId', v_kisi_id);
END;
$$;

-- -----------------------------------------------------------------------------
-- 4. Kişi Özet Getir (`kisiOzetGetir`) — Eski Yönetici Sunucu Taraflı PII Maskeleme
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION app_kisi_ozet_getir(
  p_actor_uid TEXT,
  p_yapi_id TEXT
)
RETURNS JSONB
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_aktif_yonetici BOOLEAN := FALSE;
  v_eski_yonetici BOOLEAN := FALSE;
  v_items JSONB;
BEGIN
  SELECT
    COALESCE(y.yonetici_aktif_mi, FALSE),
    (COALESCE(y.yonetici_aktif_mi, FALSE) = FALSE AND y.gorev_bitis IS NOT NULL AND 'yonetici' = ANY(y.gecmis_roller))
    INTO v_aktif_yonetici, v_eski_yonetici
  FROM yapi_yetkileri y
  WHERE y.auth_uid = p_actor_uid AND y.yapi_id = p_yapi_id;

  IF NOT COALESCE(v_aktif_yonetici, FALSE) AND NOT COALESCE(v_eski_yonetici, FALSE) THEN
    RAISE EXCEPTION 'YETKI_YOK: kişi özetlerini görüntüleme yetkiniz yok';
  END IF;

  SELECT COALESCE(jsonb_agg(
    jsonb_build_object(
      'id', k.id,
      'tipi', k.tipi,
      'adi', k.adi,
      'birincilIletisim', CASE
        WHEN v_aktif_yonetici THEN k.birincil_iletisim
        WHEN k.birincil_iletisim IS NULL THEN NULL
        WHEN position('@' in k.birincil_iletisim) > 1 THEN
          left(k.birincil_iletisim, 1) || '***@' ||
          left(split_part(k.birincil_iletisim, '@', 2), 1) || '***.' ||
          reverse(split_part(reverse(k.birincil_iletisim), '.', 1))
        ELSE '05** *** ** ' || right(regexp_replace(k.birincil_iletisim, '\D', '', 'g'), 2)
      END,
      'ibanlari', CASE WHEN v_aktif_yonetici THEN k.ibanlari ELSE '[]'::JSONB END,
      'maskeliMi', (NOT v_aktif_yonetici)
    )
    ORDER BY k.adi ASC
  ), '[]'::JSONB)
    INTO v_items
  FROM kisiler k
  WHERE p_yapi_id = ANY(k.yetkili_yapi_idleri) AND k.silinme_tarihi IS NULL;

  RETURN jsonb_build_object('ok', TRUE, 'items', v_items, 'nextCursor', NULL, 'hasMore', FALSE);
END;
$$;

-- -----------------------------------------------------------------------------
-- 5. Davet Oluştur & Doğrula/Sahiplen (`davetOlustur`, `davetDogrulaVeSahiplen`)
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION app_davet_olustur(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_kisi_id TEXT,
  p_hedef_tip TEXT,
  p_hedef_deger TEXT,
  p_davet_kodu TEXT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_davet_id TEXT := 'dvt_' || gen_random_uuid()::TEXT;
  v_hash TEXT;
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM yapi_yetkileri y
    WHERE y.auth_uid = p_actor_uid AND y.yapi_id = p_yapi_id AND y.yonetici_aktif_mi = TRUE
  ) THEN
    RAISE EXCEPTION 'YETKI_YOK: davet oluşturma yetkiniz yok';
  END IF;

  IF p_davet_kodu IS NULL OR char_length(btrim(p_davet_kodu)) < 6 THEN
    RAISE EXCEPTION 'DOSYA_GECERSIZ: davet kodu en az 6 karakter olmalıdır';
  END IF;

  v_hash := encode(sha256(convert_to(upper(btrim(p_davet_kodu)), 'UTF8')), 'hex');

  INSERT INTO kisi_davetler (
    id, yapi_id, kisi_id, davet_eden_kullanici_id, hedef_tip,
    hedef_normalize_deger, davet_kodu_hash, son_gecerlilik_tarihi
  ) VALUES (
    v_davet_id, p_yapi_id, p_kisi_id, p_actor_uid, p_hedef_tip,
    lower(btrim(p_hedef_deger)), v_hash, NOW() + INTERVAL '7 days'
  );

  RETURN jsonb_build_object('ok', TRUE, 'davetId', v_davet_id);
END;
$$;

CREATE OR REPLACE FUNCTION app_davet_dogrula_ve_sahiplen(
  p_actor_uid TEXT,
  p_davet_kodu TEXT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_hash TEXT := encode(sha256(convert_to(upper(btrim(COALESCE(p_davet_kodu, ''))), 'UTF8')), 'hex');
  v_davet RECORD;
BEGIN
  IF p_actor_uid IS NULL OR btrim(p_actor_uid) = '' THEN
    RAISE EXCEPTION 'KIMLIK_DOGRULANMADI: oturum kimliği gerekli';
  END IF;

  SELECT * INTO v_davet
  FROM kisi_davetler
  WHERE davet_kodu_hash = v_hash
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'KAYIT_BULUNAMADI: geçersiz davet kodu';
  END IF;

  IF v_davet.durum <> 'bekliyor' OR v_davet.son_gecerlilik_tarihi < NOW() THEN
    RAISE EXCEPTION 'GECERSIZ_DURUM_GECISI: davet kodu geçersiz veya süresi dolmuş';
  END IF;

  IF v_davet.deneme_sayisi >= v_davet.max_deneme_sayisi THEN
    UPDATE kisi_davetler SET durum = 'iptalEdildi' WHERE id = v_davet.id;
    RAISE EXCEPTION 'RATE_LIMIT_ASILDI: davet deneme limiti aşıldı';
  END IF;

  UPDATE kisi_davetler
    SET durum = 'kabulEdildi',
        kabul_tarihi = NOW(),
        deneme_sayisi = deneme_sayisi + 1
  WHERE id = v_davet.id;

  INSERT INTO kullanicilar (id, kisi_id, ana_tanimlayici, durum)
  VALUES (p_actor_uid, v_davet.kisi_id, p_actor_uid, 'aktif')
  ON CONFLICT (id) DO NOTHING;

  RETURN jsonb_build_object(
    'ok', TRUE,
    'authClaimOk', TRUE,
    'claimRefreshRequired', TRUE,
    'yapiId', v_davet.yapi_id,
    'kisiId', v_davet.kisi_id
  );
END;
$$;

-- -----------------------------------------------------------------------------
-- 6. Yapı Ayarları Güncelle (`yapiAyarlariGuncelle`)
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION app_yapi_ayarlari_guncelle(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_ayarlar JSONB DEFAULT NULL,
  p_vergi_numarasi TEXT DEFAULT NULL,
  p_vergi_dairesi TEXT DEFAULT NULL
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
    RAISE EXCEPTION 'YETKI_YOK: yapı ayarlarını güncelleme yetkiniz yok';
  END IF;

  UPDATE yapilar
    SET ayarlar = COALESCE(p_ayarlar, ayarlar),
        vergi_numarasi = COALESCE(NULLIF(btrim(p_vergi_numarasi), ''), vergi_numarasi),
        vergi_dairesi = COALESCE(NULLIF(btrim(p_vergi_dairesi), ''), vergi_dairesi),
        guncellenme_tarihi = NOW()
  WHERE id = p_yapi_id;

  RETURN jsonb_build_object('ok', TRUE);
END;
$$;

-- Yetki kısıtlama (yalnızca service_role)
REVOKE ALL ON FUNCTION app_yapi_olustur(TEXT, TEXT, TEXT, TEXT, DOUBLE PRECISION, TEXT, TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION app_bolum_olustur(TEXT, TEXT, INT, INT, TEXT, TEXT, INT, DOUBLE PRECISION, BIGINT) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION app_kisi_olustur(TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION app_kisi_ozet_getir(TEXT, TEXT) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION app_davet_olustur(TEXT, TEXT, TEXT, TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION app_davet_dogrula_ve_sahiplen(TEXT, TEXT) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION app_yapi_ayarlari_guncelle(TEXT, TEXT, JSONB, TEXT, TEXT) FROM PUBLIC, anon, authenticated;

GRANT EXECUTE ON FUNCTION app_yapi_olustur(TEXT, TEXT, TEXT, TEXT, DOUBLE PRECISION, TEXT, TEXT, TEXT, TEXT) TO service_role;
GRANT EXECUTE ON FUNCTION app_bolum_olustur(TEXT, TEXT, INT, INT, TEXT, TEXT, INT, DOUBLE PRECISION, BIGINT) TO service_role;
GRANT EXECUTE ON FUNCTION app_kisi_olustur(TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, TEXT) TO service_role;
GRANT EXECUTE ON FUNCTION app_kisi_ozet_getir(TEXT, TEXT) TO service_role;
GRANT EXECUTE ON FUNCTION app_davet_olustur(TEXT, TEXT, TEXT, TEXT, TEXT, TEXT) TO service_role;
GRANT EXECUTE ON FUNCTION app_davet_dogrula_ve_sahiplen(TEXT, TEXT) TO service_role;
GRANT EXECUTE ON FUNCTION app_yapi_ayarlari_guncelle(TEXT, TEXT, JSONB, TEXT, TEXT) TO service_role;
