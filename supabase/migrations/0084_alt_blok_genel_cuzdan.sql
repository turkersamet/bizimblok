-- =============================================================================
-- Bizim Blok — Migration 0084: Eksik Teknik `genel` Cüzdan Backfill & Koruma
-- Hızlı kurulumda `tip = 'genel'` cüzdanı yalnızca üst yapı için açıldığından
-- alt bloklarda `app_tahsilat_olustur` çağrısı `KAYIT_BULUNAMADI: genel cüzdan
-- bulunamadı` hatası veriyordu.
-- 1) Eksik tüm aktif yapı ve alt bloklar için `tip = 'genel'` cüzdanını açar.
-- 2) `app_tahsilat_olustur` içinde eksikse otomatik oluşturur.
-- =============================================================================

-- 1) Backfill: `tip = 'genel'` cüzdanı olmayan tüm yapılar/bloklar için oluştur
INSERT INTO cuzdanlar (
  id, yapi_id, aktor_id, aktor_turu, aktorun_gorunen_adi,
  gorunen_ad, tip, tur, fon_turu, acilis_bakiye_kurus, guncel_bakiye_kurus, aktif_mi
)
SELECT
  'cz_' || gen_random_uuid()::TEXT,
  y.id,
  y.id,
  CASE WHEN y.tip = 'toplu' THEN 'topluYapi' ELSE 'anaYapi' END,
  y.ad,
  'Genel',
  'genel',
  'varlik',
  'isletme',
  0,
  0,
  TRUE
FROM yapilar y
WHERE y.silinme_tarihi IS NULL
  AND NOT EXISTS (
    SELECT 1 FROM cuzdanlar c
    WHERE c.yapi_id = y.id AND c.tip = 'genel'
  );

-- 2) `app_tahsilat_olustur`: eksik `genel` cüzdanı varsa otomatik oluştur (savunma katmanı)
CREATE OR REPLACE FUNCTION app_tahsilat_olustur(
  p_idempotency_key TEXT,
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_tahakkuk_id TEXT,
  p_cuzdan_id TEXT,
  p_tutar_kurus BIGINT,
  p_yontem TEXT DEFAULT 'bankaHavale',
  p_aciklama TEXT DEFAULT NULL,
  p_dekont_path TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_tah RECORD;
  v_cuz RECORD;
  v_genel_cuz RECORD;
  v_yapi RECORD;
  v_faz2_aktif BOOLEAN := FALSE;
  v_tahsilat_id TEXT := 'tsh_' || gen_random_uuid()::TEXT;
  v_is_gelir BOOLEAN;
  v_kalan BIGINT;
  v_faiz_dus BIGINT := 0;
  v_temerrut_dus BIGINT := 0;
  v_anapara_dus BIGINT := 0;
  v_avansa_aktarilan BIGINT := 0;
  v_uygulanan BIGINT := 0;
  v_aktor_id TEXT;
  v_avans_id TEXT;
  v_request_hash TEXT;
  v_existing RECORD;
  v_sonuc JSONB;
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM yapi_yetkileri y
    WHERE y.auth_uid = p_actor_uid AND y.yapi_id = p_yapi_id AND y.yonetici_aktif_mi = TRUE
  ) THEN
    RAISE EXCEPTION 'YETKI_YOK: tahsilat oluşturma yetkiniz yok';
  END IF;

  IF p_tutar_kurus IS NULL OR p_tutar_kurus <= 0 THEN
    RAISE EXCEPTION 'DOSYA_GECERSIZ: tahsilat tutarı pozitif olmalıdır';
  END IF;

  v_request_hash := encode(
    sha256(convert_to(
      jsonb_build_object(
        'tahakkukId', p_tahakkuk_id, 'cuzdanId', p_cuzdan_id,
        'tutarKurus', p_tutar_kurus, 'yontem', p_yontem
      )::TEXT,
      'UTF8'
    )),
    'hex'
  );

  INSERT INTO idempotency_keys (idempotency_key, actor_uid, yapi_id, rpc_adi, request_hash, expires_at)
  VALUES (p_idempotency_key, p_actor_uid, p_yapi_id, 'tahsilatOlustur', v_request_hash, NOW() + INTERVAL '90 days')
  ON CONFLICT (idempotency_key) DO NOTHING;

  IF NOT FOUND THEN
    SELECT actor_uid, rpc_adi, request_hash, sonuc INTO v_existing
    FROM idempotency_keys WHERE idempotency_key = p_idempotency_key;
    IF v_existing.actor_uid <> p_actor_uid OR v_existing.rpc_adi <> 'tahsilatOlustur' OR v_existing.request_hash <> v_request_hash THEN
      RAISE EXCEPTION 'IDEMPOTENCY_CAKISMA: idempotencyKey farklı istekle kullanılmış';
    END IF;
    IF v_existing.sonuc IS NOT NULL THEN RETURN v_existing.sonuc; END IF;
    RAISE EXCEPTION 'IDEMPOTENCY_CAKISMA: istek halen işleniyor';
  END IF;

  SELECT * INTO v_tah FROM tahakkuklar WHERE id = p_tahakkuk_id AND yapi_id = p_yapi_id FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'KAYIT_BULUNAMADI: tahakkuk bulunamadı';
  END IF;
  IF NOT v_tah.aktif_mi OR v_tah.guncel_bakiye_kurus = 0 THEN
    RAISE EXCEPTION 'GECERSIZ_DURUM_GECISI: bu kayıt zaten tamamen kapatılmış';
  END IF;

  SELECT COALESCE((deger)::BOOLEAN, FALSE) INTO v_faz2_aktif
  FROM sistem_ayarlar WHERE anahtar = 'faz2OtomasyonAktif';

  IF NOT COALESCE(v_faz2_aktif, FALSE) AND p_tutar_kurus > v_tah.guncel_bakiye_kurus THEN
    RAISE EXCEPTION 'AVANS_DEVRE_DISI: Fazla ödeme (Avans Havuzu) aktif değil; lütfen en fazla açık bakiye kadar giriniz.';
  END IF;

  SELECT * INTO v_cuz FROM cuzdanlar WHERE id = p_cuzdan_id AND yapi_id = p_yapi_id FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'KAYIT_BULUNAMADI: cüzdan bulunamadı';
  END IF;

  SELECT * INTO v_genel_cuz FROM cuzdanlar WHERE yapi_id = p_yapi_id AND tip = 'genel' LIMIT 1;
  IF NOT FOUND THEN
    SELECT id, ad, tip INTO v_yapi FROM yapilar WHERE id = p_yapi_id;
    IF NOT FOUND THEN
      RAISE EXCEPTION 'KAYIT_BULUNAMADI: yapı bulunamadı';
    END IF;
    INSERT INTO cuzdanlar (
      id, yapi_id, aktor_id, aktor_turu, aktorun_gorunen_adi,
      gorunen_ad, tip, tur, fon_turu, acilis_bakiye_kurus, guncel_bakiye_kurus, aktif_mi
    ) VALUES (
      'cz_' || gen_random_uuid()::TEXT,
      v_yapi.id,
      v_yapi.id,
      CASE WHEN v_yapi.tip = 'toplu' THEN 'topluYapi' ELSE 'anaYapi' END,
      v_yapi.ad,
      'Genel',
      'genel',
      'varlik',
      'isletme',
      0,
      0,
      TRUE
    )
    RETURNING * INTO v_genel_cuz;
  END IF;

  v_is_gelir := (v_tah.kaynak_id = p_yapi_id);

  -- KMK sırası: Önce gecikme faizi -> temerrüt faizi -> anapara
  v_kalan := p_tutar_kurus;
  v_faiz_dus := LEAST(COALESCE(v_tah.faiz_guncel_bakiye_kurus, 0), v_kalan);
  v_kalan := v_kalan - v_faiz_dus;

  v_temerrut_dus := LEAST(COALESCE(v_tah.faiz_guncel_temerrut_bakiye_kurus, 0), v_kalan);
  v_kalan := v_kalan - v_temerrut_dus;

  v_anapara_dus := LEAST(COALESCE(v_tah.guncel_anapara_kurus, 0), v_kalan);
  v_kalan := v_kalan - v_anapara_dus;

  v_uygulanan := v_faiz_dus + v_temerrut_dus + v_anapara_dus;
  v_avansa_aktarilan := v_kalan;

  INSERT INTO tahsilatlar (
    id, idempotency_key, yapi_id, bolum_id, tahakkuk_id,
    kaynak_cuzdan_id, kaynak_cuzdan_adi, hedef_cuzdan_id, hedef_cuzdan_adi,
    tutar_kurus, fon_turu,
    anaparadan_dusen_kurus, faizden_dusen_kurus, temerrut_faizden_dusen_kurus, avansa_aktarilan_kurus,
    yontem, aciklama, dekont_path, olusturan_kullanici_id, zamani, arama_anahtarlari
  ) VALUES (
    v_tahsilat_id, p_idempotency_key, p_yapi_id, v_tah.bolum_id, v_tah.id,
    CASE WHEN v_is_gelir THEN v_genel_cuz.id ELSE v_cuz.id END,
    CASE WHEN v_is_gelir THEN v_genel_cuz.gorunen_ad ELSE v_cuz.gorunen_ad END,
    CASE WHEN v_is_gelir THEN v_cuz.id ELSE v_genel_cuz.id END,
    CASE WHEN v_is_gelir THEN v_cuz.gorunen_ad ELSE v_genel_cuz.gorunen_ad END,
    p_tutar_kurus, v_tah.fon_turu,
    v_anapara_dus, v_faiz_dus, v_temerrut_dus, v_avansa_aktarilan,
    p_yontem, COALESCE(p_aciklama, v_tah.aciklama), p_dekont_path,
    p_actor_uid, NOW(),
    ARRAY[app_turkce_ara_normalize(COALESCE(p_aciklama, v_tah.aciklama))]
  );

  UPDATE tahakkuklar
    SET faiz_guncel_bakiye_kurus = GREATEST(0, COALESCE(faiz_guncel_bakiye_kurus, 0) - v_faiz_dus),
        faiz_guncel_temerrut_bakiye_kurus = GREATEST(0, COALESCE(faiz_guncel_temerrut_bakiye_kurus, 0) - v_temerrut_dus),
        guncel_anapara_kurus = GREATEST(0, COALESCE(guncel_anapara_kurus, 0) - v_anapara_dus),
        guncel_bakiye_kurus = GREATEST(0, COALESCE(guncel_bakiye_kurus, 0) - v_uygulanan),
        aktif_mi = (GREATEST(0, COALESCE(guncel_bakiye_kurus, 0) - v_uygulanan) > 0)
  WHERE id = v_tah.id;

  UPDATE cuzdanlar
    SET guncel_bakiye_kurus = guncel_bakiye_kurus + CASE WHEN v_is_gelir THEN p_tutar_kurus ELSE -p_tutar_kurus END
  WHERE id = v_cuz.id;

  IF v_avansa_aktarilan > 0 THEN
    v_aktor_id := COALESCE(v_tah.sorumlu_kisi_id, v_tah.bolum_id, v_tah.hedef_id);
    INSERT INTO avans_bakiyeleri (id, yapi_id, aktor_id, bakiye_kurus)
    VALUES ('avb_' || gen_random_uuid()::TEXT, p_yapi_id, v_aktor_id, v_avansa_aktarilan)
    ON CONFLICT (yapi_id, aktor_id) DO UPDATE
      SET bakiye_kurus = avans_bakiyeleri.bakiye_kurus + EXCLUDED.bakiye_kurus,
          guncellenme_tarihi = NOW()
    RETURNING id INTO v_avans_id;

    INSERT INTO avans_hareketleri (
      id, avans_bakiye_id, yapi_id, tip, tutar_kurus, aciklama, olusturan_kullanici_id
    ) VALUES (
      'avh_' || gen_random_uuid()::TEXT, v_avans_id, p_yapi_id, 'giris',
      v_avansa_aktarilan, 'Fazla ödeme aktarımı (' || v_tah.id || ')', p_actor_uid
    );
  END IF;

  v_sonuc := jsonb_build_object(
    'ok', TRUE,
    'tahsilatId', v_tahsilat_id,
    'faizdenDusenKurus', v_faiz_dus,
    'temerruttenDusenKurus', v_temerrut_dus,
    'anaparadanDusenKurus', v_anapara_dus,
    'avansaAktarilanKurus', v_avansa_aktarilan
  );
  UPDATE idempotency_keys SET sonuc = v_sonuc WHERE idempotency_key = p_idempotency_key;
  RETURN v_sonuc;
END;
$$;

REVOKE ALL ON FUNCTION app_tahsilat_olustur(TEXT, TEXT, TEXT, TEXT, TEXT, BIGINT, TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_tahsilat_olustur(TEXT, TEXT, TEXT, TEXT, TEXT, BIGINT, TEXT, TEXT, TEXT) TO service_role;
