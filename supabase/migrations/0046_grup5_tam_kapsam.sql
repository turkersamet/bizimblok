-- =============================================================================
-- Bizim Blok — Grup 5 Tam Kapsam: Ekip Devir, Sözleşme, Merkezi Şablon,
--              Anlaşmalı Tedarikçi, 6 Aylık Denetim Paketi & Performans
-- Kaynak: docs/09-use-cases.md §5 (25/25)
-- =============================================================================

-- 1. Saha Yöneticisi Toplu Devir
CREATE OR REPLACE FUNCTION app_org_ekip_devret(
  p_actor_uid TEXT,
  p_kaynak_auth_uid TEXT,
  p_hedef_auth_uid TEXT,
  p_yapi_idleri TEXT[] DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_adet INT := 0;
BEGIN
  IF btrim(COALESCE(p_kaynak_auth_uid, '')) = '' OR btrim(COALESCE(p_hedef_auth_uid, '')) = '' THEN
    RAISE EXCEPTION 'DOSYA_GECERSIZ: kaynak ve hedef kullanıcı kimliği zorunludur';
  END IF;

  INSERT INTO yapi_yetkileri (auth_uid, yapi_id, aktif_roller, yonetici_aktif_mi, gorev_baslangic, gorev_donemleri)
  SELECT p_hedef_auth_uid, y.yapi_id, ARRAY['yonetici'], TRUE, NOW(),
         jsonb_build_array(jsonb_build_object('baslangic', NOW(), 'bitis', NULL))
  FROM yapi_yetkileri y
  WHERE y.auth_uid = p_kaynak_auth_uid
    AND y.yonetici_aktif_mi = TRUE
    AND (p_yapi_idleri IS NULL OR array_length(p_yapi_idleri, 1) IS NULL OR y.yapi_id = ANY(p_yapi_idleri))
  ON CONFLICT (auth_uid, yapi_id) DO UPDATE
    SET yonetici_aktif_mi = TRUE,
        aktif_roller = CASE WHEN 'yonetici' = ANY(yapi_yetkileri.aktif_roller) THEN yapi_yetkileri.aktif_roller ELSE array_append(yapi_yetkileri.aktif_roller, 'yonetici') END;

  UPDATE yapi_yetkileri
    SET yonetici_aktif_mi = FALSE
  WHERE auth_uid = p_kaynak_auth_uid
    AND yonetici_aktif_mi = TRUE
    AND (p_yapi_idleri IS NULL OR array_length(p_yapi_idleri, 1) IS NULL OR yapi_id = ANY(p_yapi_idleri));
  GET DIAGNOSTICS v_adet = ROW_COUNT;

  INSERT INTO denetim_kayitlari (
    id, yapi_id, koleksiyon, dokuman_id, islem_tipi, yapan_kullanici_id, yeni_ozet
  ) VALUES (
    'dnt_' || gen_random_uuid()::TEXT, NULL, 'yapi_yetkileri', p_kaynak_auth_uid, 'roleChange', p_actor_uid,
    jsonb_build_object('tip', 'orgEkipDevret', 'hedefAuthUid', p_hedef_auth_uid, 'devredilenYapiSayisi', v_adet)
  );

  RETURN jsonb_build_object('ok', TRUE, 'devredilenYapiSayisi', v_adet);
END;
$$;

-- 2. Yönetim Sözleşmesi & Hizmet Bedeli Kaydet
CREATE OR REPLACE FUNCTION app_org_sozlesme_kaydet(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_baslangic TEXT,
  p_bitis TEXT,
  p_hizmet_bedeli_kurus BIGINT DEFAULT 0,
  p_not TEXT DEFAULT NULL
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
    RAISE EXCEPTION 'YETKI_YOK: sözleşme kaydetme yetkiniz yok';
  END IF;

  UPDATE yapilar
    SET ayarlar = jsonb_set(
      COALESCE(ayarlar, '{}'::JSONB),
      '{yonetimSozlesmesi}',
      jsonb_build_object(
        'baslangic', btrim(COALESCE(p_baslangic, '')),
        'bitis', btrim(COALESCE(p_bitis, '')),
        'hizmetBedeliKurus', GREATEST(0, COALESCE(p_hizmet_bedeli_kurus, 0)),
        'not', NULLIF(btrim(COALESCE(p_not, '')), ''),
        'guncellendi', NOW()
      ),
      TRUE
    ),
    guncellenme_tarihi = NOW()
  WHERE id = p_yapi_id;

  RETURN jsonb_build_object('ok', TRUE);
END;
$$;

-- 3. Merkezi Standart Şablon Kaydet
CREATE OR REPLACE FUNCTION app_org_standart_sablon_kaydet(
  p_actor_uid TEXT,
  p_organizasyon_id TEXT,
  p_tip TEXT,
  p_baslik TEXT,
  p_icerik TEXT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_log_id TEXT := 'dnt_' || gen_random_uuid()::TEXT;
BEGIN
  IF char_length(btrim(COALESCE(p_baslik, ''))) < 3 THEN
    RAISE EXCEPTION 'DOSYA_GECERSIZ: şablon başlığı en az 3 karakter olmalıdır';
  END IF;

  INSERT INTO denetim_kayitlari (
    id, yapi_id, koleksiyon, dokuman_id, islem_tipi, yapan_kullanici_id, yeni_ozet
  ) VALUES (
    v_log_id, NULL, 'organizasyonlar', p_organizasyon_id, 'create', p_actor_uid,
    jsonb_build_object(
      'tip', 'orgStandartSablon',
      'sablonTipi', COALESCE(NULLIF(btrim(p_tip), ''), 'duyuru'),
      'baslik', btrim(p_baslik),
      'icerik', btrim(COALESCE(p_icerik, ''))
    )
  );

  RETURN jsonb_build_object('ok', TRUE, 'kayitId', v_log_id);
END;
$$;

-- 4. Merkezi Anlaşmalı Tedarikçi Kaydet
CREATE OR REPLACE FUNCTION app_org_merkezi_tedarikci_kaydet(
  p_actor_uid TEXT,
  p_organizasyon_id TEXT,
  p_firma_adi TEXT,
  p_kategori TEXT,
  p_iletisim TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_log_id TEXT := 'dnt_' || gen_random_uuid()::TEXT;
BEGIN
  IF char_length(btrim(COALESCE(p_firma_adi, ''))) < 2 THEN
    RAISE EXCEPTION 'DOSYA_GECERSIZ: tedarikçi firma adı zorunludur';
  END IF;

  INSERT INTO denetim_kayitlari (
    id, yapi_id, koleksiyon, dokuman_id, islem_tipi, yapan_kullanici_id, yeni_ozet
  ) VALUES (
    v_log_id, NULL, 'organizasyonlar', p_organizasyon_id, 'create', p_actor_uid,
    jsonb_build_object(
      'tip', 'orgMerkeziTedarikci',
      'firmaAdi', btrim(p_firma_adi),
      'kategori', COALESCE(NULLIF(btrim(p_kategori), ''), 'genel'),
      'iletisim', NULLIF(btrim(COALESCE(p_iletisim, '')), '')
    )
  );

  RETURN jsonb_build_object('ok', TRUE, 'kayitId', v_log_id);
END;
$$;

-- 5. 6 Aylık Site Denetim Paketi (Maskeli)
CREATE OR REPLACE FUNCTION app_org_site_denetim_raporu(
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
  v_adet INT := 0;
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM yapi_yetkileri y
    WHERE y.auth_uid = p_actor_uid AND y.yapi_id = p_yapi_id AND y.yonetici_aktif_mi = TRUE
  ) THEN
    RAISE EXCEPTION 'YETKI_YOK: site denetim raporuna erişim yetkiniz yok';
  END IF;

  SELECT count(*), COALESCE(jsonb_agg(sub), '[]'::JSONB)
    INTO v_adet, v_items
  FROM (
    SELECT d.id, d.islem_tipi AS "islemTipi", d.koleksiyon,
           d.olusturulma_tarihi AS "tarih",
           mask_sensitive_fields(COALESCE(d.yeni_ozet, '{}'::JSONB)) AS "ozet"
    FROM denetim_kayitlari d
    WHERE d.yapi_id = p_yapi_id
      AND d.olusturulma_tarihi >= NOW() - INTERVAL '6 months'
    ORDER BY d.olusturulma_tarihi DESC
    LIMIT 100
  ) sub;

  RETURN jsonb_build_object('ok', TRUE, 'yapiId', p_yapi_id, 'adet', v_adet, 'items', v_items);
END;
$$;

-- 6. Saha Performans Özeti
CREATE OR REPLACE FUNCTION app_org_personel_performans_ozeti(
  p_actor_uid TEXT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_acik INT := 0;
  v_cozulen INT := 0;
  v_bekleyen_dekont INT := 0;
BEGIN
  SELECT count(*) INTO v_acik
  FROM talepler t
  JOIN yapi_yetkileri yy ON yy.yapi_id = t.yapi_id
  WHERE yy.auth_uid = p_actor_uid AND yy.yonetici_aktif_mi = TRUE
    AND t.durum IN ('acik', 'inceleniyor', 'islemde');

  SELECT count(*) INTO v_cozulen
  FROM talepler t
  JOIN yapi_yetkileri yy ON yy.yapi_id = t.yapi_id
  WHERE yy.auth_uid = p_actor_uid AND yy.yonetici_aktif_mi = TRUE
    AND t.durum IN ('cozuldu', 'kapatildi');

  SELECT count(*) INTO v_bekleyen_dekont
  FROM odeme_bildirimleri ob
  JOIN yapi_yetkileri yy ON yy.yapi_id = ob.yapi_id
  WHERE yy.auth_uid = p_actor_uid AND yy.yonetici_aktif_mi = TRUE
    AND ob.durum = 'beklemede';

  RETURN jsonb_build_object(
    'ok', TRUE,
    'acikTalep', v_acik,
    'cozulenTalep', v_cozulen,
    'bekleyenDekont', v_bekleyen_dekont,
    'cozumOraniYuzde', CASE WHEN (v_acik + v_cozulen) = 0 THEN 100 ELSE round((v_cozulen::NUMERIC / (v_acik + v_cozulen)::NUMERIC) * 100) END
  );
END;
$$;

REVOKE ALL ON FUNCTION app_org_ekip_devret(TEXT, TEXT, TEXT, TEXT[]) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_org_ekip_devret(TEXT, TEXT, TEXT, TEXT[]) TO service_role;

REVOKE ALL ON FUNCTION app_org_sozlesme_kaydet(TEXT, TEXT, TEXT, TEXT, BIGINT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_org_sozlesme_kaydet(TEXT, TEXT, TEXT, TEXT, BIGINT, TEXT) TO service_role;

REVOKE ALL ON FUNCTION app_org_standart_sablon_kaydet(TEXT, TEXT, TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_org_standart_sablon_kaydet(TEXT, TEXT, TEXT, TEXT, TEXT) TO service_role;

REVOKE ALL ON FUNCTION app_org_merkezi_tedarikci_kaydet(TEXT, TEXT, TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_org_merkezi_tedarikci_kaydet(TEXT, TEXT, TEXT, TEXT, TEXT) TO service_role;

REVOKE ALL ON FUNCTION app_org_site_denetim_raporu(TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_org_site_denetim_raporu(TEXT, TEXT) TO service_role;

REVOKE ALL ON FUNCTION app_org_personel_performans_ozeti(TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_org_personel_performans_ozeti(TEXT) TO service_role;
