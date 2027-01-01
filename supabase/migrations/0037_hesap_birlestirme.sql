-- =============================================================================
-- Bizim Blok — Grup 1 Tamamlama: Güvenli Çift Hesap Birleştirme RPC'leri
-- Kaynak: docs/09-use-cases.md §1 ("Aynı kullanıcının kazara iki farklı
--         telefon/e-posta ile iki ayrı hesap açması durumunda veri kaybı ve
--         başkalarının kaydına karışma olmadan hesaplarını birleştirebilmesi.")
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 1. Birleştirme Adaylarını Listele (`hesapBirlestirmeAdaylari`)
--    Yalnızca oturum açan kullanıcının kendi birincil iletişim bilgisiyle
--    eşleşen diğer kayıtları maskeli özet olarak döndürür.
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION app_hesap_birlestirme_adaylari(
  p_actor_uid TEXT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_hedef_kisi_id TEXT;
  v_iletisim TEXT;
  v_items JSONB := '[]'::JSONB;
BEGIN
  IF p_actor_uid IS NULL OR btrim(p_actor_uid) = '' THEN
    RAISE EXCEPTION 'KIMLIK_DOGRULANMADI: oturum kimliği gerekli';
  END IF;

  SELECT u.kisi_id, lower(btrim(COALESCE(k.birincil_iletisim, '')))
    INTO v_hedef_kisi_id, v_iletisim
  FROM kullanicilar u
  JOIN kisiler k ON k.id = u.kisi_id
  WHERE u.id = p_actor_uid;

  IF v_hedef_kisi_id IS NULL THEN
    RETURN jsonb_build_object('ok', TRUE, 'items', '[]'::JSONB);
  END IF;

  IF v_iletisim <> '' THEN
    SELECT COALESCE(jsonb_agg(
      jsonb_build_object(
        'kisiId', k.id,
        'adiMaskeli', CASE
          WHEN position(' ' IN btrim(k.adi)) > 0 THEN
            left(split_part(btrim(k.adi), ' ', 1), 2) || '*** ' ||
            left(split_part(btrim(k.adi), ' ', 2), 2) || '***'
          ELSE left(btrim(k.adi), 2) || '***'
        END,
        'iletisimMaskeli', CASE
          WHEN position('@' IN COALESCE(k.birincil_iletisim, '')) > 1 THEN
            left(k.birincil_iletisim, 1) || '***@' ||
            split_part(k.birincil_iletisim, '@', 2)
          ELSE '05** *** ** ' || right(regexp_replace(COALESCE(k.birincil_iletisim, ''), '\D', '', 'g'), 2)
        END,
        'yapiSayisi', COALESCE(array_length(k.yetkili_yapi_idleri, 1), 0),
        'kullaniciVarMi', EXISTS (
          SELECT 1 FROM kullanicilar u2 WHERE u2.kisi_id = k.id AND u2.durum <> 'silindi'
        )
      )
      ORDER BY k.olusturulma_tarihi ASC
    ), '[]'::JSONB)
      INTO v_items
    FROM kisiler k
    WHERE k.id <> v_hedef_kisi_id
      AND k.silinme_tarihi IS NULL
      AND k.birlestirildi_kisi_id IS NULL
      AND lower(btrim(COALESCE(k.birincil_iletisim, ''))) = v_iletisim;
  END IF;

  RETURN jsonb_build_object(
    'ok', TRUE,
    'hedefKisiId', v_hedef_kisi_id,
    'items', v_items
  );
END;
$$;

-- -----------------------------------------------------------------------------
-- 2. Hesap / Kişi Birleştir (`hesapBirlestir`)
--    Deadlock korumalı (`ORDER BY id FOR UPDATE`) ve veri kayıpsız birleştirme.
--    Yalnızca:
--      (a) kaynak kişi aynı doğrulanmış birincil iletişime sahipse, VEYA
--      (b) kaynak kişinin geçerli davet kodu doğrulandıysa
--    birleştirmeye izin verilir; başkasının kaydına karışması engellenir.
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION app_hesap_birlestir(
  p_actor_uid TEXT,
  p_kaynak_kisi_id TEXT,
  p_dogrulama_iletisim TEXT DEFAULT NULL,
  p_davet_kodu TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_hedef_kisi_id TEXT;
  v_hedef RECORD;
  v_kaynak RECORD;
  v_eslesme_ok BOOLEAN := FALSE;
  v_davet_hash TEXT;
  v_yapi_id TEXT;
  v_tasinan_rol INT := 0;
  v_tasinan_tahakkuk INT := 0;
  v_tasinan_tahsilat INT := 0;
BEGIN
  IF p_actor_uid IS NULL OR btrim(p_actor_uid) = '' THEN
    RAISE EXCEPTION 'KIMLIK_DOGRULANMADI: oturum kimliği gerekli';
  END IF;
  IF p_kaynak_kisi_id IS NULL OR btrim(p_kaynak_kisi_id) = '' THEN
    RAISE EXCEPTION 'DOSYA_GECERSIZ: birleştirilecek kayıt kimliği gereklidir';
  END IF;

  SELECT kisi_id INTO v_hedef_kisi_id FROM kullanicilar WHERE id = p_actor_uid;
  IF v_hedef_kisi_id IS NULL THEN
    RAISE EXCEPTION 'KAYIT_BULUNAMADI: aktif kullanıcı profiliniz bulunamadı';
  END IF;
  IF v_hedef_kisi_id = p_kaynak_kisi_id THEN
    RAISE EXCEPTION 'GECERSIZ_DURUM_GECISI: bir hesap kendisiyle birleştirilemez';
  END IF;

  -- Deadlock koruması: her iki kisi satırını deterministic sırayla kilitle
  PERFORM 1 FROM kisiler
  WHERE id IN (v_hedef_kisi_id, p_kaynak_kisi_id)
  ORDER BY id
  FOR UPDATE;

  SELECT * INTO v_hedef FROM kisiler WHERE id = v_hedef_kisi_id;
  SELECT * INTO v_kaynak FROM kisiler WHERE id = p_kaynak_kisi_id;

  IF v_kaynak.id IS NULL OR v_kaynak.silinme_tarihi IS NOT NULL OR v_kaynak.birlestirildi_kisi_id IS NOT NULL THEN
    RAISE EXCEPTION 'KAYIT_BULUNAMADI: birleştirilecek aktif kaynak kayıt bulunamadı';
  END IF;

  -- Güvenlik doğrulaması: aynı birincil iletişim VEYA geçerli davet kodu zorunlu
  IF lower(btrim(COALESCE(v_hedef.birincil_iletisim, ''))) <> ''
     AND lower(btrim(COALESCE(v_hedef.birincil_iletisim, ''))) = lower(btrim(COALESCE(v_kaynak.birincil_iletisim, ''))) THEN
    v_eslesme_ok := TRUE;
  ELSIF p_dogrulama_iletisim IS NOT NULL
        AND lower(btrim(p_dogrulama_iletisim)) <> ''
        AND lower(btrim(p_dogrulama_iletisim)) = lower(btrim(COALESCE(v_kaynak.birincil_iletisim, '')))
        AND lower(btrim(p_dogrulama_iletisim)) = lower(btrim(COALESCE(v_hedef.birincil_iletisim, ''))) THEN
    v_eslesme_ok := TRUE;
  ELSIF p_davet_kodu IS NOT NULL AND char_length(btrim(p_davet_kodu)) >= 6 THEN
    v_davet_hash := encode(sha256(convert_to(upper(btrim(p_davet_kodu)), 'UTF8')), 'hex');
    IF EXISTS (
      SELECT 1 FROM kisi_davetler d
      WHERE d.kisi_id = p_kaynak_kisi_id
        AND d.davet_kodu_hash = v_davet_hash
        AND d.durum = 'bekliyor'
        AND d.son_gecerlilik_tarihi >= NOW()
    ) THEN
      v_eslesme_ok := TRUE;
      UPDATE kisi_davetler
        SET durum = 'kabulEdildi', kabul_tarihi = NOW()
      WHERE kisi_id = p_kaynak_kisi_id AND davet_kodu_hash = v_davet_hash;
    END IF;
  END IF;

  IF NOT v_eslesme_ok THEN
    RAISE EXCEPTION 'YETKI_YOK: Güvenlik nedeniyle yalnızca size ait olduğu doğrulanan (aynı iletişim bilgili veya geçerli davet kodlu) hesaplar birleştirilebilir.';
  END IF;

  -- Referans taşıma (veri kayıpsız)
  UPDATE kisi_roller SET kisi_id = v_hedef_kisi_id WHERE kisi_id = p_kaynak_kisi_id;
  GET DIAGNOSTICS v_tasinan_rol = ROW_COUNT;

  UPDATE kisi_davetler SET kisi_id = v_hedef_kisi_id WHERE kisi_id = p_kaynak_kisi_id;

  UPDATE tahakkuklar SET sorumlu_kisi_id = v_hedef_kisi_id WHERE sorumlu_kisi_id = p_kaynak_kisi_id;
  GET DIAGNOSTICS v_tasinan_tahakkuk = ROW_COUNT;

  UPDATE tahsilatlar SET odeyen_kisi_id = v_hedef_kisi_id WHERE odeyen_kisi_id = p_kaynak_kisi_id;
  GET DIAGNOSTICS v_tasinan_tahsilat = ROW_COUNT;

  UPDATE odeme_bildirimleri SET gonderen_kisi_id = v_hedef_kisi_id WHERE gonderen_kisi_id = p_kaynak_kisi_id;

  -- Yetkili yapı listelerini birleştir
  UPDATE kisiler
    SET yetkili_yapi_idleri = (
      SELECT COALESCE(array_agg(DISTINCT y), '{}'::TEXT[])
      FROM unnest(COALESCE(v_hedef.yetkili_yapi_idleri, '{}'::TEXT[]) || COALESCE(v_kaynak.yetkili_yapi_idleri, '{}'::TEXT[])) AS y
    ),
    guncellenme_tarihi = NOW()
  WHERE id = v_hedef_kisi_id;

  -- Kaynak kişiyi kalıcı silmeden işaretle
  UPDATE kisiler
    SET birlestirildi_kisi_id = v_hedef_kisi_id,
        aktif_mi = FALSE,
        silinme_tarihi = NOW(),
        guncellenme_tarihi = NOW()
  WHERE id = p_kaynak_kisi_id;

  -- Kaynak oturum hesabı varsa pasife al
  UPDATE kullanicilar
    SET durum = 'silindi',
        guncellenme_tarihi = NOW()
  WHERE kisi_id = p_kaynak_kisi_id;

  v_yapi_id := COALESCE(v_kaynak.yetkili_yapi_idleri[1], v_hedef.yetkili_yapi_idleri[1]);

  INSERT INTO denetim_kayitlari (
    id, yapi_id, koleksiyon, dokuman_id, islem_tipi,
    yapan_kullanici_id, eski_ozet, yeni_ozet
  ) VALUES (
    'dnt_' || gen_random_uuid()::TEXT,
    v_yapi_id,
    'kisiler',
    p_kaynak_kisi_id,
    'update',
    p_actor_uid,
    jsonb_build_object('kaynakKisiId', p_kaynak_kisi_id, 'aktifMi', TRUE),
    jsonb_build_object(
      'hedefKisiId', v_hedef_kisi_id,
      'birlestirildiMi', TRUE,
      'tasinanRol', v_tasinan_rol,
      'tasinanTahakkuk', v_tasinan_tahakkuk,
      'tasinanTahsilat', v_tasinan_tahsilat
    )
  );

  RETURN jsonb_build_object(
    'ok', TRUE,
    'hedefKisiId', v_hedef_kisi_id,
    'kaynakKisiId', p_kaynak_kisi_id,
    'tasinanRol', v_tasinan_rol,
    'tasinanTahakkuk', v_tasinan_tahakkuk,
    'tasinanTahsilat', v_tasinan_tahsilat,
    'claimRefreshRequired', TRUE
  );
END;
$$;

REVOKE ALL ON FUNCTION app_hesap_birlestirme_adaylari(TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_hesap_birlestirme_adaylari(TEXT) TO service_role;

REVOKE ALL ON FUNCTION app_hesap_birlestir(TEXT, TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_hesap_birlestir(TEXT, TEXT, TEXT, TEXT) TO service_role;
