-- =============================================================================
-- Bizim Blok — Faz 2.4: Banka Ekstresi İçe Aktarma & Akıllı Eşleştirme
-- Kaynak: docs/05-api-contracts.md, docs/06-ui-screens-ux.md, docs/08-mvp-roadmap.md
-- =============================================================================

CREATE TABLE IF NOT EXISTS banka_ekstre_sablonlari (
  id TEXT PRIMARY KEY,
  banka_adi TEXT NOT NULL UNIQUE,
  ayirici TEXT NOT NULL DEFAULT ';',
  tarih_kolonu INT NOT NULL DEFAULT 0,
  tutar_kolonu INT NOT NULL DEFAULT 1,
  aciklama_kolonu INT NOT NULL DEFAULT 2,
  gonderen_kolonu INT,
  kodlama TEXT NOT NULL DEFAULT 'UTF-8'
);

INSERT INTO banka_ekstre_sablonlari (id, banka_adi, ayirici, tarih_kolonu, tutar_kolonu, aciklama_kolonu, gonderen_kolonu, kodlama)
VALUES
  ('bs_ziraat', 'Ziraat Bankası', ';', 0, 1, 2, NULL, 'Windows-1254'),
  ('bs_garanti', 'Garanti BBVA', ';', 0, 1, 2, NULL, 'UTF-8'),
  ('bs_isbank', 'İş Bankası', ';', 0, 1, 2, NULL, 'Windows-1254'),
  ('bs_yapikredi', 'Yapı Kredi', ';', 0, 1, 2, NULL, 'UTF-8'),
  ('bs_vakifbank', 'VakıfBank', ';', 0, 1, 2, NULL, 'Windows-1254'),
  ('bs_akbank', 'Akbank', ';', 0, 1, 2, NULL, 'UTF-8')
ON CONFLICT (id) DO NOTHING;

CREATE TABLE IF NOT EXISTS banka_hareketleri (
  id TEXT PRIMARY KEY,
  yapi_id TEXT NOT NULL REFERENCES yapilar(id),
  cuzdan_id TEXT NOT NULL REFERENCES cuzdanlar(id),
  islem_tarihi DATE NOT NULL,
  gun_ici_sira_no INT NOT NULL DEFAULT 1,
  satir_hash TEXT NOT NULL,
  tutar_kurus BIGINT NOT NULL,
  aciklama TEXT NOT NULL,
  gonderen_adi TEXT,
  durum TEXT NOT NULL DEFAULT 'beklemede'
    CHECK (durum IN ('beklemede', 'onerildi', 'eslesti', 'yokSayildi')),
  eslesen_tahakkuk_id TEXT REFERENCES tahakkuklar(id),
  olusturulma_tarihi TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (yapi_id, cuzdan_id, satir_hash)
);

ALTER TABLE banka_ekstre_sablonlari ENABLE ROW LEVEL SECURITY;
ALTER TABLE banka_hareketleri ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS banka_ekstre_sablonlari_select ON banka_ekstre_sablonlari;
CREATE POLICY banka_ekstre_sablonlari_select ON banka_ekstre_sablonlari
  FOR SELECT USING (app_auth_uid() IS NOT NULL);

DROP POLICY IF EXISTS banka_hareketleri_select ON banka_hareketleri;
CREATE POLICY banka_hareketleri_select ON banka_hareketleri
  FOR SELECT USING (app_is_yapi_yonetici_aktif(yapi_id));

-- 1) Banka ekstresi içe aktarma (Formula Injection nötralizasyonu + hash dedupe)
CREATE OR REPLACE FUNCTION app_banka_ekstresi_ice_aktar(
  p_idempotency_key TEXT,
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_cuzdan_id TEXT,
  p_satirlar JSONB
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_satir JSONB;
  v_tarih DATE;
  v_tutar BIGINT;
  v_aciklama TEXT;
  v_gonderen TEXT;
  v_sira INT := 0;
  v_hash TEXT;
  v_eklenen INT := 0;
  v_atlanan INT := 0;
  v_sonuc JSONB;
  v_existing RECORD;
  v_req_hash TEXT;
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM yapi_yetkileri y
    WHERE y.auth_uid = p_actor_uid AND y.yapi_id = p_yapi_id AND y.yonetici_aktif_mi = TRUE
  ) THEN
    RAISE EXCEPTION 'YETKI_YOK: banka ekstresi içe aktarma yetkiniz yok';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM cuzdanlar
    WHERE id = p_cuzdan_id AND yapi_id = p_yapi_id AND tip = 'banka' AND aktif_mi = TRUE
  ) THEN
    RAISE EXCEPTION 'KAYIT_BULUNAMADI: geçerli bir aktif banka cüzdanı bulunamadı';
  END IF;

  v_req_hash := encode(sha256(convert_to(p_yapi_id || '|' || p_cuzdan_id || '|' || COALESCE(p_satirlar::TEXT, '[]'), 'UTF8')), 'hex');
  INSERT INTO idempotency_keys (idempotency_key, actor_uid, yapi_id, rpc_adi, request_hash, expires_at)
  VALUES (p_idempotency_key, p_actor_uid, p_yapi_id, 'bankaEkstresiIceAktar', v_req_hash, NOW() + INTERVAL '90 days')
  ON CONFLICT (idempotency_key) DO NOTHING;

  IF NOT FOUND THEN
    SELECT actor_uid, rpc_adi, request_hash, sonuc INTO v_existing
    FROM idempotency_keys WHERE idempotency_key = p_idempotency_key;
    IF v_existing.actor_uid <> p_actor_uid OR v_existing.rpc_adi <> 'bankaEkstresiIceAktar' OR v_existing.request_hash <> v_req_hash THEN
      RAISE EXCEPTION 'IDEMPOTENCY_CAKISMA: idempotencyKey farklı istekle kullanılmış';
    END IF;
    IF v_existing.sonuc IS NOT NULL THEN RETURN v_existing.sonuc; END IF;
    RAISE EXCEPTION 'IDEMPOTENCY_CAKISMA: istek halen işleniyor';
  END IF;

  FOR v_satir IN SELECT * FROM jsonb_array_elements(COALESCE(p_satirlar, '[]'::JSONB))
  LOOP
    v_sira := v_sira + 1;
    v_tarih := COALESCE((v_satir->>'islemTarihi')::DATE, (NOW() AT TIME ZONE 'Europe/Istanbul')::DATE);
    v_tutar := COALESCE((v_satir->>'tutarKurus')::BIGINT, 0);
    v_aciklama := btrim(COALESCE(v_satir->>'aciklama', 'Banka hareketi'));
    -- Formula Injection nötralizasyonu
    IF v_aciklama ~ '^[=+\-@\t\r]' THEN
      v_aciklama := '''' || v_aciklama;
    END IF;
    v_gonderen := NULLIF(btrim(COALESCE(v_satir->>'gonderenAdi', '')), '');

    IF v_tutar = 0 THEN
      v_atlanan := v_atlanan + 1;
      CONTINUE;
    END IF;

    v_hash := encode(
      sha256(convert_to(v_tarih::TEXT || '|' || v_tutar::TEXT || '|' || v_aciklama || '|' || v_sira::TEXT, 'UTF8')),
      'hex'
    );

    INSERT INTO banka_hareketleri (
      id, yapi_id, cuzdan_id, islem_tarihi, gun_ici_sira_no,
      satir_hash, tutar_kurus, aciklama, gonderen_adi, durum
    ) VALUES (
      'bh_' || gen_random_uuid()::TEXT, p_yapi_id, p_cuzdan_id, v_tarih, v_sira,
      v_hash, v_tutar, v_aciklama, v_gonderen, 'beklemede'
    )
    ON CONFLICT (yapi_id, cuzdan_id, satir_hash) DO NOTHING;

    IF FOUND THEN
      v_eklenen := v_eklenen + 1;
    ELSE
      v_atlanan := v_atlanan + 1;
    END IF;
  END LOOP;

  INSERT INTO denetim_kayitlari (
    id, yapi_id, koleksiyon, dokuman_id, islem_tipi, yapan_kullanici_id, yeni_ozet, kaynak_olusturulma_tarihi
  ) VALUES (
    'den_' || gen_random_uuid()::TEXT, p_yapi_id, 'banka_hareketleri', p_cuzdan_id,
    'create', p_actor_uid,
    jsonb_build_object('eklenenAdet', v_eklenen, 'atlananAdet', v_atlanan),
    NOW()
  );

  v_sonuc := jsonb_build_object('ok', TRUE, 'eklenenAdet', v_eklenen, 'atlananAdet', v_atlanan);
  UPDATE idempotency_keys SET sonuc = v_sonuc WHERE idempotency_key = p_idempotency_key;
  RETURN v_sonuc;
END;
$$;

-- 2) Banka hareketi eşleştirme onayı (`ORDER BY id FOR UPDATE`)
CREATE OR REPLACE FUNCTION app_banka_eslestirme_onayla(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_hareket_id TEXT,
  p_tahakkuk_id TEXT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_h RECORD;
  v_t RECORD;
  v_odeme BIGINT;
  v_faiz_dus BIGINT;
  v_anapara_dus BIGINT;
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM yapi_yetkileri y
    WHERE y.auth_uid = p_actor_uid AND y.yapi_id = p_yapi_id AND y.yonetici_aktif_mi = TRUE
  ) THEN
    RAISE EXCEPTION 'YETKI_YOK: banka eşleştirme yetkiniz yok';
  END IF;

  SELECT * INTO v_h FROM banka_hareketleri
  WHERE id = p_hareket_id AND yapi_id = p_yapi_id
  FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'KAYIT_BULUNAMADI: banka hareketi bulunamadı';
  END IF;
  IF v_h.durum NOT IN ('beklemede', 'onerildi') THEN
    RAISE EXCEPTION 'GECERSIZ_DURUM_GECISI: bu hareket zaten işlenmiş';
  END IF;

  SELECT * INTO v_t FROM tahakkuklar
  WHERE id = p_tahakkuk_id AND yapi_id = p_yapi_id AND aktif_mi = TRUE AND ters_kayit_mi = FALSE
  FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'KAYIT_BULUNAMADI: aktif tahakkuk bulunamadı';
  END IF;

  v_odeme := LEAST(ABS(v_h.tutar_kurus), v_t.guncel_bakiye_kurus);
  v_faiz_dus := LEAST(v_t.faiz_guncel_bakiye_kurus, v_odeme);
  v_anapara_dus := LEAST(v_t.guncel_anapara_kurus, v_odeme - v_faiz_dus);

  UPDATE tahakkuklar
    SET faiz_guncel_bakiye_kurus = faiz_guncel_bakiye_kurus - v_faiz_dus,
        guncel_anapara_kurus = guncel_anapara_kurus - v_anapara_dus,
        guncel_bakiye_kurus = guncel_bakiye_kurus - (v_faiz_dus + v_anapara_dus),
        aktif_mi = (guncel_bakiye_kurus - (v_faiz_dus + v_anapara_dus)) > 0
  WHERE id = v_t.id;

  IF v_h.tutar_kurus > 0 THEN
    UPDATE cuzdanlar SET guncel_bakiye_kurus = guncel_bakiye_kurus + v_odeme WHERE id = v_h.cuzdan_id;
  END IF;

  UPDATE banka_hareketleri
    SET durum = 'eslesti',
        eslesen_tahakkuk_id = v_t.id
  WHERE id = v_h.id;

  INSERT INTO denetim_kayitlari (
    id, yapi_id, koleksiyon, dokuman_id, islem_tipi, yapan_kullanici_id, yeni_ozet, kaynak_olusturulma_tarihi
  ) VALUES (
    'den_' || gen_random_uuid()::TEXT, p_yapi_id, 'banka_hareketleri', v_h.id,
    'update', p_actor_uid,
    jsonb_build_object('id', v_h.id, 'tahakkukId', v_t.id, 'durum', 'eslesti', 'tutarKurus', v_odeme),
    v_h.olusturulma_tarihi
  );

  RETURN jsonb_build_object('ok', TRUE, 'hareketId', v_h.id, 'durum', 'eslesti', 'eslesenTutarKurus', v_odeme);
END;
$$;

-- 3) Banka hareketini yok say
CREATE OR REPLACE FUNCTION app_banka_hareketi_yok_say(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_hareket_id TEXT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_h RECORD;
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM yapi_yetkileri y
    WHERE y.auth_uid = p_actor_uid AND y.yapi_id = p_yapi_id AND y.yonetici_aktif_mi = TRUE
  ) THEN
    RAISE EXCEPTION 'YETKI_YOK: banka hareketini yok sayma yetkiniz yok';
  END IF;

  SELECT * INTO v_h FROM banka_hareketleri
  WHERE id = p_hareket_id AND yapi_id = p_yapi_id
  FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'KAYIT_BULUNAMADI: banka hareketi bulunamadı';
  END IF;
  IF v_h.durum NOT IN ('beklemede', 'onerildi') THEN
    RAISE EXCEPTION 'GECERSIZ_DURUM_GECISI: bu hareket zaten işlenmiş';
  END IF;

  UPDATE banka_hareketleri SET durum = 'yokSayildi' WHERE id = v_h.id;

  RETURN jsonb_build_object('ok', TRUE, 'hareketId', v_h.id, 'durum', 'yokSayildi');
END;
$$;

REVOKE ALL ON FUNCTION app_banka_ekstresi_ice_aktar(TEXT, TEXT, TEXT, TEXT, JSONB) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION app_banka_eslestirme_onayla(TEXT, TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION app_banka_hareketi_yok_say(TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;

GRANT EXECUTE ON FUNCTION app_banka_ekstresi_ice_aktar(TEXT, TEXT, TEXT, TEXT, JSONB) TO service_role;
GRANT EXECUTE ON FUNCTION app_banka_eslestirme_onayla(TEXT, TEXT, TEXT, TEXT) TO service_role;
GRANT EXECUTE ON FUNCTION app_banka_hareketi_yok_say(TEXT, TEXT, TEXT) TO service_role;
