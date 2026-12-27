-- =============================================================================
-- Bizim Blok — Faz 1.5: Dekontlu Ödeme Bildirimi & Yönetici Onay/Ret RPC'leri
-- Kaynak: docs/01-domain-finance.md, docs/05-api-contracts.md, docs/08-mvp-roadmap.md
-- =============================================================================

CREATE OR REPLACE FUNCTION app_odeme_bildirimi_olustur(
  p_idempotency_key TEXT,
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_tutar_kurus BIGINT,
  p_islem_tarihi DATE DEFAULT NULL,
  p_bolum_id TEXT DEFAULT NULL,
  p_dekont_path TEXT DEFAULT NULL,
  p_aciklama TEXT DEFAULT NULL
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
  v_request_hash TEXT;
  v_existing RECORD;
  v_sonuc JSONB;
BEGIN
  IF p_tutar_kurus IS NULL OR p_tutar_kurus <= 0 THEN
    RAISE EXCEPTION 'DOSYA_GECERSIZ: ödeme tutarı pozitif olmalıdır';
  END IF;

  SELECT kisi_id INTO v_kisi_id FROM kullanicilar WHERE id = p_actor_uid;
  IF v_kisi_id IS NULL THEN
    RAISE EXCEPTION 'KIMLIK_DOGRULANMADI: kullanıcı kişi kaydı bulunamadı';
  END IF;

  v_request_hash := encode(
    sha256(convert_to(
      jsonb_build_object(
        'yapiId', p_yapi_id, 'tutarKurus', p_tutar_kurus,
        'bolumId', p_bolum_id, 'dekontPath', p_dekont_path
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

  -- Hedef cüzdan sunucuda otomatik seçilir (banka öncelikli, yoksa nakit)
  SELECT id INTO v_hedef_cuzdan_id
  FROM cuzdanlar
  WHERE yapi_id = p_yapi_id AND tip IN ('banka', 'nakit') AND aktif_mi = TRUE
  ORDER BY CASE WHEN tip = 'banka' THEN 0 ELSE 1 END
  LIMIT 1;

  IF v_hedef_cuzdan_id IS NULL THEN
    RAISE EXCEPTION 'KAYIT_BULUNAMADI: yapıya ait aktif kasa/banka cüzdanı bulunamadı';
  END IF;

  INSERT INTO odeme_bildirimleri (
    id, yapi_id, bolum_id, gonderen_kisi_id, tutar_kurus,
    hedef_cuzdan_id, dekont_path, aciklama, durum, islem_tarihi
  ) VALUES (
    v_id, p_yapi_id, p_bolum_id, v_kisi_id, p_tutar_kurus,
    v_hedef_cuzdan_id, NULLIF(btrim(COALESCE(p_dekont_path, '')), ''),
    NULLIF(btrim(COALESCE(p_aciklama, '')), ''),
    'beklemede',
    COALESCE(p_islem_tarihi, (NOW() AT TIME ZONE 'Europe/Istanbul')::DATE)
  );

  v_sonuc := jsonb_build_object('ok', TRUE, 'bildirimId', v_id, 'durum', 'beklemede');
  UPDATE idempotency_keys SET sonuc = v_sonuc WHERE idempotency_key = p_idempotency_key;
  RETURN v_sonuc;
END;
$$;

CREATE OR REPLACE FUNCTION app_odeme_bildirimi_onayla(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_bildirim_id TEXT,
  p_onayla_mi BOOLEAN,
  p_ret_nedeni TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_b RECORD;
  v_yeni_durum TEXT := CASE WHEN p_onayla_mi THEN 'onaylandi' ELSE 'reddedildi' END;
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM yapi_yetkileri y
    WHERE y.auth_uid = p_actor_uid AND y.yapi_id = p_yapi_id AND y.yonetici_aktif_mi = TRUE
  ) THEN
    RAISE EXCEPTION 'YETKI_YOK: ödeme bildirimi değerlendirme yetkiniz yok';
  END IF;

  SELECT * INTO v_b
  FROM odeme_bildirimleri
  WHERE id = p_bildirim_id AND yapi_id = p_yapi_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'KAYIT_BULUNAMADI: ödeme bildirimi bulunamadı';
  END IF;

  IF v_b.durum <> 'beklemede' THEN
    RAISE EXCEPTION 'GECERSIZ_DURUM_GECISI: bu bildirim zaten değerlendirilmiş';
  END IF;

  IF NOT p_onayla_mi AND btrim(COALESCE(p_ret_nedeni, '')) = '' THEN
    RAISE EXCEPTION 'DOSYA_GECERSIZ: ret nedeni zorunludur';
  END IF;

  UPDATE odeme_bildirimleri
    SET durum = v_yeni_durum,
        ret_nedeni = CASE WHEN p_onayla_mi THEN NULL ELSE btrim(p_ret_nedeni) END,
        degerlendiren_kullanici_id = p_actor_uid,
        degerlendirilme_tarihi = NOW()
  WHERE id = v_b.id;

  -- Onaylandığında gerçek banka/kasa cüzdanına bakiye işlenir
  IF p_onayla_mi THEN
    UPDATE cuzdanlar
      SET guncel_bakiye_kurus = guncel_bakiye_kurus + v_b.tutar_kurus
    WHERE id = v_b.hedef_cuzdan_id;
  END IF;

  INSERT INTO denetim_kayitlari (
    id, yapi_id, koleksiyon, dokuman_id, islem_tipi, yapan_kullanici_id, yeni_ozet, kaynak_olusturulma_tarihi
  ) VALUES (
    'den_' || gen_random_uuid()::TEXT, p_yapi_id, 'odeme_bildirimleri', v_b.id,
    'update', p_actor_uid,
    mask_sensitive_fields(jsonb_build_object(
      'id', v_b.id, 'yapiId', p_yapi_id, 'tutarKurus', v_b.tutar_kurus, 'durum', v_yeni_durum
    )),
    v_b.olusturulma_tarihi
  );

  RETURN jsonb_build_object('ok', TRUE, 'bildirimId', v_b.id, 'durum', v_yeni_durum);
END;
$$;

REVOKE ALL ON FUNCTION app_odeme_bildirimi_olustur(TEXT, TEXT, TEXT, BIGINT, DATE, TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION app_odeme_bildirimi_onayla(TEXT, TEXT, TEXT, BOOLEAN, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_odeme_bildirimi_olustur(TEXT, TEXT, TEXT, BIGINT, DATE, TEXT, TEXT, TEXT) TO service_role;
GRANT EXECUTE ON FUNCTION app_odeme_bildirimi_onayla(TEXT, TEXT, TEXT, BOOLEAN, TEXT) TO service_role;
