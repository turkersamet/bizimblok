-- =============================================================================
-- Bizim Blok — Ödeme Bildirimi İyileştirme:
-- 1) Yönetici (onay mercii) eklediğinde otomatik onaylanır ve cüzdana işlenir.
-- 2) Hedef cüzdan seçimi (opsiyonel; verilmezse banka -> nakit varsayılan).
-- =============================================================================

CREATE OR REPLACE FUNCTION app_odeme_bildirimi_olustur(
  p_idempotency_key TEXT,
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_tutar_kurus BIGINT,
  p_islem_tarihi DATE DEFAULT NULL,
  p_bolum_id TEXT DEFAULT NULL,
  p_dekont_path TEXT DEFAULT NULL,
  p_aciklama TEXT DEFAULT NULL,
  p_hedef_cuzdan_id TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_id TEXT := 'ob_' || gen_random_uuid()::TEXT;
  v_kisi_id TEXT;
  v_hedef_cuzdan_id TEXT;
  v_yonetici_mi BOOLEAN := FALSE;
  v_durum TEXT := 'beklemede';
  v_request_hash TEXT;
  v_existing RECORD;
  v_sonuc JSONB;
  v_islem_tarihi DATE := COALESCE(p_islem_tarihi, (NOW() AT TIME ZONE 'Europe/Istanbul')::DATE);
BEGIN
  IF p_tutar_kurus IS NULL OR p_tutar_kurus <= 0 THEN
    RAISE EXCEPTION 'DOSYA_GECERSIZ: ödeme tutarı pozitif olmalıdır';
  END IF;

  SELECT kisi_id INTO v_kisi_id FROM kullanicilar WHERE id = p_actor_uid;
  IF v_kisi_id IS NULL THEN
    RAISE EXCEPTION 'KIMLIK_DOGRULANMADI: kullanıcı kişi kaydı bulunamadı';
  END IF;

  SELECT COALESCE(y.yonetici_aktif_mi, FALSE) INTO v_yonetici_mi
  FROM yapi_yetkileri y
  WHERE y.auth_uid = p_actor_uid AND y.yapi_id = p_yapi_id;
  v_yonetici_mi := COALESCE(v_yonetici_mi, FALSE);

  v_request_hash := encode(
    sha256(convert_to(
      jsonb_build_object(
        'yapiId', p_yapi_id,
        'tutarKurus', p_tutar_kurus,
        'bolumId', p_bolum_id,
        'dekontPath', p_dekont_path,
        'hedefCuzdanId', p_hedef_cuzdan_id
      )::TEXT,
      'UTF8'
    )),
    'hex'
  );

  INSERT INTO idempotency_keys (idempotency_key, actor_uid, yapi_id, rpc_adi, request_hash, expires_at)
  VALUES (p_idempotency_key, p_actor_uid, p_yapi_id, 'odemeBildirimiOlustur', v_request_hash, NOW() + INTERVAL '90 days')
  ON CONFLICT (idempotency_key) DO NOTHING;

  IF NOT FOUND THEN
    SELECT actor_uid, rpc_adi, request_hash, sonuc INTO v_existing
    FROM idempotency_keys WHERE idempotency_key = p_idempotency_key;
    IF v_existing.actor_uid <> p_actor_uid OR v_existing.rpc_adi <> 'odemeBildirimiOlustur' OR v_existing.request_hash <> v_request_hash THEN
      RAISE EXCEPTION 'IDEMPOTENCY_CAKISMA: idempotencyKey farklı istekle kullanılmış';
    END IF;
    IF v_existing.sonuc IS NOT NULL THEN RETURN v_existing.sonuc; END IF;
    RAISE EXCEPTION 'IDEMPOTENCY_CAKISMA: istek halen işleniyor';
  END IF;

  -- Hedef cüzdan: açıkça gönderildiyse doğrula; yoksa banka -> nakit seç.
  IF NULLIF(btrim(COALESCE(p_hedef_cuzdan_id, '')), '') IS NOT NULL THEN
    SELECT id INTO v_hedef_cuzdan_id
    FROM cuzdanlar
    WHERE id = p_hedef_cuzdan_id
      AND yapi_id = p_yapi_id
      AND tip IN ('banka', 'nakit')
      AND aktif_mi = TRUE;
    IF v_hedef_cuzdan_id IS NULL THEN
      RAISE EXCEPTION 'KAYIT_BULUNAMADI: seçilen hedef cüzdan bu yapıya ait değil veya aktif değil';
    END IF;
  ELSE
    SELECT id INTO v_hedef_cuzdan_id
    FROM cuzdanlar
    WHERE yapi_id = p_yapi_id AND tip IN ('banka', 'nakit') AND aktif_mi = TRUE
    ORDER BY CASE WHEN tip = 'banka' THEN 0 ELSE 1 END
    LIMIT 1;
  END IF;

  IF v_hedef_cuzdan_id IS NULL THEN
    RAISE EXCEPTION 'KAYIT_BULUNAMADI: yapıya ait aktif kasa/banka cüzdanı bulunamadı';
  END IF;

  -- Yönetici (onay mercii) eklediğinde tekrar onay gerekmez; doğrudan onaylanır.
  IF v_yonetici_mi THEN
    v_durum := 'onaylandi';
  END IF;

  INSERT INTO odeme_bildirimleri (
    id, yapi_id, bolum_id, gonderen_kisi_id, tutar_kurus,
    hedef_cuzdan_id, dekont_path, aciklama, durum, islem_tarihi,
    degerlendiren_kullanici_id, degerlendirilme_tarihi
  ) VALUES (
    v_id, p_yapi_id, NULLIF(btrim(COALESCE(p_bolum_id, '')), ''), v_kisi_id, p_tutar_kurus,
    v_hedef_cuzdan_id, NULLIF(btrim(COALESCE(p_dekont_path, '')), ''),
    NULLIF(btrim(COALESCE(p_aciklama, '')), ''),
    v_durum,
    v_islem_tarihi,
    CASE WHEN v_yonetici_mi THEN p_actor_uid ELSE NULL END,
    CASE WHEN v_yonetici_mi THEN NOW() ELSE NULL END
  );

  IF v_yonetici_mi THEN
    UPDATE cuzdanlar
      SET guncel_bakiye_kurus = guncel_bakiye_kurus + p_tutar_kurus
    WHERE id = v_hedef_cuzdan_id;

    INSERT INTO denetim_kayitlari (
      id, yapi_id, koleksiyon, dokuman_id, islem_tipi, yapan_kullanici_id, yeni_ozet, kaynak_olusturulma_tarihi
    ) VALUES (
      'den_' || gen_random_uuid()::TEXT, p_yapi_id, 'odeme_bildirimleri', v_id,
      'insert', p_actor_uid,
      mask_sensitive_fields(jsonb_build_object(
        'id', v_id,
        'yapiId', p_yapi_id,
        'bolumId', NULLIF(btrim(COALESCE(p_bolum_id, '')), ''),
        'tutarKurus', p_tutar_kurus,
        'durum', v_durum,
        'otomatikOnay', TRUE
      )),
      NOW()
    );
  END IF;

  v_sonuc := jsonb_build_object(
    'ok', TRUE,
    'bildirimId', v_id,
    'durum', v_durum,
    'hedefCuzdanId', v_hedef_cuzdan_id,
    'otomatikOnaylandi', v_yonetici_mi
  );
  UPDATE idempotency_keys SET sonuc = v_sonuc WHERE idempotency_key = p_idempotency_key;
  RETURN v_sonuc;
END;
$$;

-- Eski 8-parametreli overload varsa kaldırmadan önce yeni 9-parametreli imzayı yetkilendir.
DROP FUNCTION IF EXISTS app_odeme_bildirimi_olustur(TEXT, TEXT, TEXT, BIGINT, DATE, TEXT, TEXT, TEXT);
REVOKE ALL ON FUNCTION app_odeme_bildirimi_olustur(TEXT, TEXT, TEXT, BIGINT, DATE, TEXT, TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_odeme_bildirimi_olustur(TEXT, TEXT, TEXT, BIGINT, DATE, TEXT, TEXT, TEXT, TEXT) TO service_role;
