-- =============================================================================
-- Bizim Blok — Faz 2.3: Avans Havuzu & Cüzdan/Fon Transferleri
-- Kaynak: docs/01-domain-finance.md, docs/05-api-contracts.md, docs/08-mvp-roadmap.md
-- =============================================================================

CREATE TABLE IF NOT EXISTS avans_bakiyeleri (
  id TEXT PRIMARY KEY,
  yapi_id TEXT NOT NULL REFERENCES yapilar(id),
  aktor_id TEXT NOT NULL,
  bakiye_kurus BIGINT NOT NULL DEFAULT 0 CHECK (bakiye_kurus >= 0),
  guncellenme_tarihi TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (yapi_id, aktor_id)
);

CREATE TABLE IF NOT EXISTS avans_hareketleri (
  id TEXT PRIMARY KEY,
  avans_bakiye_id TEXT NOT NULL REFERENCES avans_bakiyeleri(id),
  yapi_id TEXT NOT NULL REFERENCES yapilar(id),
  tip TEXT NOT NULL CHECK (tip IN ('giris', 'mahsup', 'iade')),
  tutar_kurus BIGINT NOT NULL CHECK (tutar_kurus > 0),
  aciklama TEXT,
  olusturan_kullanici_id TEXT NOT NULL,
  olusturulma_tarihi TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS cuzdan_transferleri (
  id TEXT PRIMARY KEY,
  yapi_id TEXT NOT NULL REFERENCES yapilar(id),
  kaynak_cuzdan_id TEXT NOT NULL REFERENCES cuzdanlar(id),
  hedef_cuzdan_id TEXT NOT NULL REFERENCES cuzdanlar(id),
  tutar_kurus BIGINT NOT NULL CHECK (tutar_kurus > 0),
  transfer_tipi TEXT NOT NULL DEFAULT 'virman' CHECK (transfer_tipi IN ('virman', 'fonTransferi')),
  karar_id TEXT,
  aciklama TEXT,
  olusturan_kullanici_id TEXT NOT NULL,
  olusturulma_tarihi TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  CHECK (kaynak_cuzdan_id <> hedef_cuzdan_id)
);

ALTER TABLE avans_bakiyeleri ENABLE ROW LEVEL SECURITY;
ALTER TABLE avans_hareketleri ENABLE ROW LEVEL SECURITY;
ALTER TABLE cuzdan_transferleri ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS avans_bakiyeleri_select ON avans_bakiyeleri;
CREATE POLICY avans_bakiyeleri_select ON avans_bakiyeleri
  FOR SELECT USING (app_is_yapi_yonetici_aktif(yapi_id) OR aktor_id = app_kisi_id());

DROP POLICY IF EXISTS avans_hareketleri_select ON avans_hareketleri;
CREATE POLICY avans_hareketleri_select ON avans_hareketleri
  FOR SELECT USING (app_is_yapi_yonetici_donem(yapi_id, olusturulma_tarihi));

DROP POLICY IF EXISTS cuzdan_transferleri_select ON cuzdan_transferleri;
CREATE POLICY cuzdan_transferleri_select ON cuzdan_transferleri
  FOR SELECT USING (app_is_yapi_yonetici_aktif(yapi_id));

-- 1) Cüzdanlar / Fonlar arası atomik transfer (`ORDER BY id FOR UPDATE` deadlock korumalı)
CREATE OR REPLACE FUNCTION app_cuzdan_transfer_olustur(
  p_idempotency_key TEXT,
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_kaynak_cuzdan_id TEXT,
  p_hedef_cuzdan_id TEXT,
  p_tutar_kurus BIGINT,
  p_transfer_tipi TEXT DEFAULT 'virman',
  p_aciklama TEXT DEFAULT NULL,
  p_karar_id TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_id TEXT := 'trf_' || gen_random_uuid()::TEXT;
  v_kaynak RECORD;
  v_hedef RECORD;
  v_request_hash TEXT;
  v_existing RECORD;
  v_sonuc JSONB;
BEGIN
  IF p_tutar_kurus IS NULL OR p_tutar_kurus <= 0 THEN
    RAISE EXCEPTION 'DOSYA_GECERSIZ: transfer tutarı pozitif olmalıdır';
  END IF;
  IF p_kaynak_cuzdan_id = p_hedef_cuzdan_id THEN
    RAISE EXCEPTION 'DOSYA_GECERSIZ: kaynak ve hedef cüzdan aynı olamaz';
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM yapi_yetkileri y
    WHERE y.auth_uid = p_actor_uid AND y.yapi_id = p_yapi_id AND y.yonetici_aktif_mi = TRUE
  ) THEN
    RAISE EXCEPTION 'YETKI_YOK: transfer yapma yetkiniz yok';
  END IF;

  v_request_hash := encode(
    sha256(convert_to(
      jsonb_build_object(
        'yapiId', p_yapi_id,
        'kaynak', p_kaynak_cuzdan_id,
        'hedef', p_hedef_cuzdan_id,
        'tutarKurus', p_tutar_kurus
      )::TEXT,
      'UTF8'
    )),
    'hex'
  );

  INSERT INTO idempotency_keys (idempotency_key, actor_uid, yapi_id, rpc_adi, request_hash, expires_at)
  VALUES (p_idempotency_key, p_actor_uid, p_yapi_id, 'cuzdanTransferOlustur', v_request_hash, NOW() + INTERVAL '90 days')
  ON CONFLICT (idempotency_key) DO NOTHING;

  IF NOT FOUND THEN
    SELECT actor_uid, rpc_adi, request_hash, sonuc INTO v_existing
    FROM idempotency_keys WHERE idempotency_key = p_idempotency_key;
    IF v_existing.actor_uid <> p_actor_uid OR v_existing.rpc_adi <> 'cuzdanTransferOlustur' OR v_existing.request_hash <> v_request_hash THEN
      RAISE EXCEPTION 'IDEMPOTENCY_CAKISMA: idempotencyKey farklı istekle kullanılmış';
    END IF;
    IF v_existing.sonuc IS NOT NULL THEN RETURN v_existing.sonuc; END IF;
    RAISE EXCEPTION 'IDEMPOTENCY_CAKISMA: istek halen işleniyor';
  END IF;

  -- Deadlock önlemek için cüzdanları ID sırasıyla kilitle
  PERFORM id FROM cuzdanlar
  WHERE yapi_id = p_yapi_id AND id IN (p_kaynak_cuzdan_id, p_hedef_cuzdan_id)
  ORDER BY id ASC
  FOR UPDATE;

  SELECT * INTO v_kaynak FROM cuzdanlar WHERE id = p_kaynak_cuzdan_id AND yapi_id = p_yapi_id AND aktif_mi = TRUE;
  SELECT * INTO v_hedef FROM cuzdanlar WHERE id = p_hedef_cuzdan_id AND yapi_id = p_yapi_id AND aktif_mi = TRUE;
  IF v_kaynak.id IS NULL OR v_hedef.id IS NULL THEN
    RAISE EXCEPTION 'KAYIT_BULUNAMADI: kaynak veya hedef cüzdan bulunamadı';
  END IF;
  IF v_kaynak.guncel_bakiye_kurus < p_tutar_kurus THEN
    RAISE EXCEPTION 'YETERSIZ_BAKIYE: kaynak cüzdanda yeterli bakiye yok';
  END IF;

  UPDATE cuzdanlar SET guncel_bakiye_kurus = guncel_bakiye_kurus - p_tutar_kurus WHERE id = v_kaynak.id;
  UPDATE cuzdanlar SET guncel_bakiye_kurus = guncel_bakiye_kurus + p_tutar_kurus WHERE id = v_hedef.id;

  INSERT INTO cuzdan_transferleri (
    id, yapi_id, kaynak_cuzdan_id, hedef_cuzdan_id, tutar_kurus,
    transfer_tipi, karar_id, aciklama, olusturan_kullanici_id
  ) VALUES (
    v_id, p_yapi_id, v_kaynak.id, v_hedef.id, p_tutar_kurus,
    p_transfer_tipi, NULLIF(btrim(COALESCE(p_karar_id, '')), ''),
    NULLIF(btrim(COALESCE(p_aciklama, '')), ''), p_actor_uid
  );

  INSERT INTO denetim_kayitlari (
    id, yapi_id, koleksiyon, dokuman_id, islem_tipi, yapan_kullanici_id, yeni_ozet, kaynak_olusturulma_tarihi
  ) VALUES (
    'den_' || gen_random_uuid()::TEXT, p_yapi_id, 'cuzdan_transferleri', v_id,
    'create', p_actor_uid,
    mask_sensitive_fields(jsonb_build_object(
      'id', v_id, 'yapiId', p_yapi_id, 'tutarKurus', p_tutar_kurus, 'transferTipi', p_transfer_tipi
    )),
    NOW()
  );

  v_sonuc := jsonb_build_object('ok', TRUE, 'transferId', v_id);
  UPDATE idempotency_keys SET sonuc = v_sonuc WHERE idempotency_key = p_idempotency_key;
  RETURN v_sonuc;
END;
$$;

-- 2) Avans İade RPC
CREATE OR REPLACE FUNCTION app_avans_iade_et(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_avans_bakiye_id TEXT,
  p_tutar_kurus BIGINT,
  p_aciklama TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_a RECORD;
  v_har_id TEXT := 'avh_' || gen_random_uuid()::TEXT;
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM yapi_yetkileri y
    WHERE y.auth_uid = p_actor_uid AND y.yapi_id = p_yapi_id AND y.yonetici_aktif_mi = TRUE
  ) THEN
    RAISE EXCEPTION 'YETKI_YOK: avans iadesi yapma yetkiniz yok';
  END IF;

  SELECT * INTO v_a FROM avans_bakiyeleri
  WHERE id = p_avans_bakiye_id AND yapi_id = p_yapi_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'KAYIT_BULUNAMADI: avans bakiyesi bulunamadı';
  END IF;
  IF p_tutar_kurus IS NULL OR p_tutar_kurus <= 0 OR v_a.bakiye_kurus < p_tutar_kurus THEN
    RAISE EXCEPTION 'YETERSIZ_BAKIYE: iade tutarı avans bakiyesini aşıyor';
  END IF;

  UPDATE avans_bakiyeleri
    SET bakiye_kurus = bakiye_kurus - p_tutar_kurus,
        guncellenme_tarihi = NOW()
  WHERE id = v_a.id;

  INSERT INTO avans_hareketleri (id, avans_bakiye_id, yapi_id, tip, tutar_kurus, aciklama, olusturan_kullanici_id)
  VALUES (v_har_id, v_a.id, p_yapi_id, 'iade', p_tutar_kurus, p_aciklama, p_actor_uid);

  RETURN jsonb_build_object('ok', TRUE, 'hareketId', v_har_id);
END;
$$;

REVOKE ALL ON FUNCTION app_cuzdan_transfer_olustur(TEXT, TEXT, TEXT, TEXT, TEXT, BIGINT, TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION app_avans_iade_et(TEXT, TEXT, TEXT, BIGINT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_cuzdan_transfer_olustur(TEXT, TEXT, TEXT, TEXT, TEXT, BIGINT, TEXT, TEXT, TEXT) TO service_role;
GRANT EXECUTE ON FUNCTION app_avans_iade_et(TEXT, TEXT, TEXT, BIGINT, TEXT) TO service_role;
