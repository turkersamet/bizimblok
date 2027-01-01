-- =============================================================================
-- Bizim Blok — Grup 1: Davet Önizleme, Davet Reddetme ve Yönetici KVKK Onay RPC
-- Kaynak: docs/09-use-cases.md §1, docs/10-ideal-ui-architecture.md §2.4 & §5.1
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 1. Davet Kodu Önizleme (`davetKoduSorgula`)
--    Kullanıcının daveti kabul etmeden önce doğru yapı/rol için gelip gelmediğini
--    maskeli/güvenli biçimde görmesini sağlar.
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION app_davet_kodu_sorgula(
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
  v_yapi_ad TEXT;
  v_kisi_ad TEXT;
  v_roller JSONB;
  v_durum_kod TEXT;
BEGIN
  IF p_davet_kodu IS NULL OR char_length(btrim(p_davet_kodu)) < 6 THEN
    RAISE EXCEPTION 'DOSYA_GECERSIZ: davet kodu en az 6 karakter olmalıdır';
  END IF;

  SELECT * INTO v_davet
  FROM kisi_davetler
  WHERE davet_kodu_hash = v_hash;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'KAYIT_BULUNAMADI: Bu davet kodu sistemde bulunamadı. Lütfen yöneticinizden kodu kontrol etmesini isteyin.';
  END IF;

  SELECT ad INTO v_yapi_ad FROM yapilar WHERE id = v_davet.yapi_id;
  SELECT adi INTO v_kisi_ad FROM kisiler WHERE id = v_davet.kisi_id;

  SELECT COALESCE(jsonb_agg(DISTINCT r.rol_tipi), '[]'::JSONB)
    INTO v_roller
  FROM kisi_roller r
  WHERE r.kisi_id = v_davet.kisi_id
    AND r.yapi_id = v_davet.yapi_id
    AND r.aktif_mi = TRUE;

  IF v_davet.durum = 'kabulEdildi' THEN
    v_durum_kod := 'kullanildi';
  ELSIF v_davet.durum = 'iptalEdildi' THEN
    v_durum_kod := 'iptalEdildi';
  ELSIF v_davet.durum = 'zamaniDoldu' OR v_davet.son_gecerlilik_tarihi < NOW() THEN
    v_durum_kod := 'suresiDoldu';
  ELSIF v_davet.deneme_sayisi >= v_davet.max_deneme_sayisi THEN
    v_durum_kod := 'limitAsildi';
  ELSE
    v_durum_kod := 'gecerli';
  END IF;

  RETURN jsonb_build_object(
    'ok', TRUE,
    'durum', v_durum_kod,
    'yapiAdi', COALESCE(v_yapi_ad, 'Bilinmeyen Yapı'),
    'kisiMaskeliAdi', CASE
      WHEN v_kisi_ad IS NULL OR char_length(btrim(v_kisi_ad)) = 0 THEN '***'
      WHEN position(' ' IN btrim(v_kisi_ad)) > 0 THEN
        left(split_part(btrim(v_kisi_ad), ' ', 1), 2) || '*** ' ||
        left(split_part(btrim(v_kisi_ad), ' ', 2), 2) || '***'
      ELSE left(btrim(v_kisi_ad), 2) || '***'
    END,
    'roller', v_roller,
    'sonGecerlilikTarihi', v_davet.son_gecerlilik_tarihi
  );
END;
$$;

-- -----------------------------------------------------------------------------
-- 2. Davet Reddet (`davetReddet`)
--    Yanlış daireye veya yanlış kişiye gönderilmiş daveti reddeder ve
--    denetim kaydına işler.
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION app_davet_reddet(
  p_actor_uid TEXT,
  p_davet_kodu TEXT,
  p_gerekce TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_hash TEXT := encode(sha256(convert_to(upper(btrim(COALESCE(p_davet_kodu, ''))), 'UTF8')), 'hex');
  v_davet RECORD;
  v_gerekce TEXT := NULLIF(btrim(COALESCE(p_gerekce, '')), '');
BEGIN
  IF p_davet_kodu IS NULL OR char_length(btrim(p_davet_kodu)) < 6 THEN
    RAISE EXCEPTION 'DOSYA_GECERSIZ: davet kodu en az 6 karakter olmalıdır';
  END IF;

  SELECT * INTO v_davet
  FROM kisi_davetler
  WHERE davet_kodu_hash = v_hash
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'KAYIT_BULUNAMADI: geçersiz davet kodu';
  END IF;

  IF v_davet.durum <> 'bekliyor' THEN
    RAISE EXCEPTION 'GECERSIZ_DURUM_GECISI: bu davet zaten sonuçlandırılmış';
  END IF;

  UPDATE kisi_davetler
    SET durum = 'iptalEdildi',
        deneme_sayisi = deneme_sayisi + 1
  WHERE id = v_davet.id;

  INSERT INTO denetim_kayitlari (
    id, yapi_id, koleksiyon, dokuman_id, islem_tipi,
    yapan_kullanici_id, eski_ozet, yeni_ozet
  ) VALUES (
    'dnt_' || gen_random_uuid()::TEXT,
    v_davet.yapi_id,
    'kisi_davetler',
    v_davet.id,
    'update',
    COALESCE(NULLIF(btrim(p_actor_uid), ''), 'anonim_davetli'),
    jsonb_build_object('durum', 'bekliyor'),
    jsonb_build_object(
      'durum', 'iptalEdildi',
      'reddedenTaraf', 'davetli',
      'gerekce', COALESCE(v_gerekce, 'Yanlış kişi / daire bildirimi')
    )
  );

  RETURN jsonb_build_object(
    'ok', TRUE,
    'davetId', v_davet.id,
    'durum', 'iptalEdildi'
  );
END;
$$;

-- -----------------------------------------------------------------------------
-- 3. `app_davet_dogrula_ve_sahiplen` iyileştirmesi
--    Daha açıklayıcı Türkçe durum hataları + denetim kaydı + mevcut kişi bağlama.
-- -----------------------------------------------------------------------------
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
  v_existing_kisi_id TEXT;
BEGIN
  IF p_actor_uid IS NULL OR btrim(p_actor_uid) = '' THEN
    RAISE EXCEPTION 'KIMLIK_DOGRULANMADI: oturum kimliği gerekli';
  END IF;

  SELECT * INTO v_davet
  FROM kisi_davetler
  WHERE davet_kodu_hash = v_hash
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'KAYIT_BULUNAMADI: Davet kodu bulunamadı. Yöneticinizden kontrol etmesini isteyin.';
  END IF;

  IF v_davet.durum = 'kabulEdildi' THEN
    RAISE EXCEPTION 'GECERSIZ_DURUM_GECISI: Bu davet kodu daha önce kullanılmış. Yöneticinizden yeni davet isteyin.';
  END IF;

  IF v_davet.durum = 'iptalEdildi' THEN
    RAISE EXCEPTION 'GECERSIZ_DURUM_GECISI: Bu davet kodu iptal edilmiş. Yöneticinizden yeni davet isteyin.';
  END IF;

  IF v_davet.durum = 'zamaniDoldu' OR v_davet.son_gecerlilik_tarihi < NOW() THEN
    UPDATE kisi_davetler SET durum = 'zamaniDoldu' WHERE id = v_davet.id;
    RAISE EXCEPTION 'GECERSIZ_DURUM_GECISI: Bu davet kodunun süresi dolmuş. Yöneticinizden yeni davet isteyin.';
  END IF;

  IF v_davet.deneme_sayisi >= v_davet.max_deneme_sayisi THEN
    UPDATE kisi_davetler SET durum = 'iptalEdildi' WHERE id = v_davet.id;
    RAISE EXCEPTION 'RATE_LIMIT_ASILDI: Davet deneme limiti aşıldı. Güvenlik nedeniyle kod iptal edildi.';
  END IF;

  UPDATE kisi_davetler
    SET durum = 'kabulEdildi',
        kabul_tarihi = NOW(),
        deneme_sayisi = deneme_sayisi + 1
  WHERE id = v_davet.id;

  -- Aynı kullanıcının başka bir yapıda/dairede mevcut kaydı varsa çakışma üretmeden koru.
  SELECT kisi_id INTO v_existing_kisi_id
  FROM kullanicilar
  WHERE id = p_actor_uid;

  IF v_existing_kisi_id IS NULL THEN
    INSERT INTO kullanicilar (id, kisi_id, ana_tanimlayici, durum, kvkk_onaylandi_mi, kullanim_kosullari_onaylandi_mi, hukuki_onay_tarihi)
    VALUES (p_actor_uid, v_davet.kisi_id, p_actor_uid, 'aktif', TRUE, TRUE, NOW())
    ON CONFLICT (id) DO NOTHING;
  ELSE
    UPDATE kisiler
      SET yetkili_yapi_idleri = CASE
        WHEN v_davet.yapi_id = ANY(yetkili_yapi_idleri) THEN yetkili_yapi_idleri
        ELSE array_append(yetkili_yapi_idleri, v_davet.yapi_id)
      END
    WHERE id = v_existing_kisi_id;
  END IF;

  INSERT INTO denetim_kayitlari (
    id, yapi_id, koleksiyon, dokuman_id, islem_tipi,
    yapan_kullanici_id, eski_ozet, yeni_ozet
  ) VALUES (
    'dnt_' || gen_random_uuid()::TEXT,
    v_davet.yapi_id,
    'kisi_davetler',
    v_davet.id,
    'update',
    p_actor_uid,
    jsonb_build_object('durum', 'bekliyor'),
    jsonb_build_object('durum', 'kabulEdildi', 'kisiId', v_davet.kisi_id)
  );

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
-- 4. Yönetici Kayıt KVKK & Pazarlama Tercihi Kaydı (`kvkkOnayKaydet`)
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION app_kvkk_onay_kaydet(
  p_actor_uid TEXT,
  p_aydinlatma_versiyonu TEXT,
  p_kullanim_versiyonu TEXT,
  p_pazarlama_izni BOOLEAN DEFAULT FALSE,
  p_hesap_tipi TEXT DEFAULT 'bireysel',
  p_ad_soyad TEXT DEFAULT NULL,
  p_iletisim TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_kisi_id TEXT;
  v_hesap_tipi TEXT := CASE WHEN p_hesap_tipi = 'profesyonel' THEN 'profesyonel' ELSE 'bireysel' END;
  v_ad TEXT := COALESCE(NULLIF(btrim(p_ad_soyad), ''), 'Yönetici');
  v_iletisim TEXT := NULLIF(btrim(COALESCE(p_iletisim, '')), '');
BEGIN
  IF p_actor_uid IS NULL OR btrim(p_actor_uid) = '' THEN
    RAISE EXCEPTION 'KIMLIK_DOGRULANMADI: oturum kimliği gerekli';
  END IF;
  IF p_aydinlatma_versiyonu IS NULL OR btrim(p_aydinlatma_versiyonu) = '' THEN
    RAISE EXCEPTION 'DOSYA_GECERSIZ: KVKK aydınlatma onayı zorunludur';
  END IF;
  IF p_kullanim_versiyonu IS NULL OR btrim(p_kullanim_versiyonu) = '' THEN
    RAISE EXCEPTION 'DOSYA_GECERSIZ: kullanım koşulları onayı zorunludur';
  END IF;

  SELECT kisi_id INTO v_kisi_id FROM kullanicilar WHERE id = p_actor_uid;

  IF v_kisi_id IS NULL THEN
    v_kisi_id := 'kisi_' || gen_random_uuid()::TEXT;
    INSERT INTO kisiler (id, tipi, adi, birincil_iletisim, yetkili_yapi_idleri, arama_anahtarlari)
    VALUES (
      v_kisi_id,
      CASE WHEN v_hesap_tipi = 'profesyonel' THEN 'tuzel' ELSE 'gercek' END,
      v_ad,
      v_iletisim,
      '{}'::TEXT[],
      app_turkce_ara_normalize(v_ad)
    );

    INSERT INTO kullanicilar (
      id, kisi_id, ana_tanimlayici, durum,
      kvkk_onaylandi_mi, kullanim_kosullari_onaylandi_mi,
      aydinlatma_versiyonu, acik_riza_versiyonu, hukuki_onay_tarihi,
      tercihler
    ) VALUES (
      p_actor_uid, v_kisi_id, COALESCE(v_iletisim, p_actor_uid), 'aktif',
      TRUE, TRUE,
      btrim(p_aydinlatma_versiyonu), btrim(p_kullanim_versiyonu), NOW(),
      jsonb_build_object(
        'pazarlamaIzni', COALESCE(p_pazarlama_izni, FALSE),
        'hesapTipi', v_hesap_tipi
      )
    );
  ELSE
    UPDATE kullanicilar
      SET durum = CASE WHEN durum = 'onayBekliyor' THEN 'aktif' ELSE durum END,
          kvkk_onaylandi_mi = TRUE,
          kullanim_kosullari_onaylandi_mi = TRUE,
          aydinlatma_versiyonu = btrim(p_aydinlatma_versiyonu),
          acik_riza_versiyonu = btrim(p_kullanim_versiyonu),
          hukuki_onay_tarihi = NOW(),
          tercihler = COALESCE(tercihler, '{}'::JSONB) || jsonb_build_object(
            'pazarlamaIzni', COALESCE(p_pazarlama_izni, FALSE),
            'hesapTipi', v_hesap_tipi
          ),
          guncellenme_tarihi = NOW()
    WHERE id = p_actor_uid;
  END IF;

  RETURN jsonb_build_object(
    'ok', TRUE,
    'kisiId', v_kisi_id,
    'hesapTipi', v_hesap_tipi,
    'pazarlamaIzni', COALESCE(p_pazarlama_izni, FALSE)
  );
END;
$$;

-- Güvenlik: Tüm yeni ve güncellenen RPC'ler yalnızca service_role tarafından çağrılır.
REVOKE ALL ON FUNCTION app_davet_kodu_sorgula(TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_davet_kodu_sorgula(TEXT, TEXT) TO service_role;

REVOKE ALL ON FUNCTION app_davet_reddet(TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_davet_reddet(TEXT, TEXT, TEXT) TO service_role;

REVOKE ALL ON FUNCTION app_davet_dogrula_ve_sahiplen(TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_davet_dogrula_ve_sahiplen(TEXT, TEXT) TO service_role;

REVOKE ALL ON FUNCTION app_kvkk_onay_kaydet(TEXT, TEXT, TEXT, BOOLEAN, TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_kvkk_onay_kaydet(TEXT, TEXT, TEXT, BOOLEAN, TEXT, TEXT, TEXT) TO service_role;
