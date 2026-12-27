-- =============================================================================
-- Bizim Blok — Faz 1.4: Çekirdek Finans Atomik RPC'leri
-- Kaynak: docs/01-domain-finance.md, docs/05-api-contracts.md, docs/08-mvp-roadmap.md
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 1. Cüzdan Oluştur (`cuzdanOlustur`)
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION app_cuzdan_olustur(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_gorunen_ad TEXT,
  p_tip TEXT,
  p_tur TEXT DEFAULT 'varlik',
  p_fon_turu TEXT DEFAULT 'isletme',
  p_acilis_bakiye_kurus BIGINT DEFAULT 0
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_id TEXT := 'cz_' || gen_random_uuid()::TEXT;
  v_yapi RECORD;
BEGIN
  IF NOT app_is_yapi_yonetici_aktif(p_yapi_id) AND NOT EXISTS (
    SELECT 1 FROM yapi_yetkileri y
    WHERE y.auth_uid = p_actor_uid AND y.yapi_id = p_yapi_id AND y.yonetici_aktif_mi = TRUE
  ) THEN
    RAISE EXCEPTION 'YETKI_YOK: cüzdan oluşturma yetkiniz yok';
  END IF;

  SELECT id, ad, tip INTO v_yapi FROM yapilar WHERE id = p_yapi_id;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'KAYIT_BULUNAMADI: yapı bulunamadı';
  END IF;

  IF p_tip = 'genel' THEN
    RAISE EXCEPTION 'DOSYA_GECERSIZ: ikinci genel cüzdan oluşturulamaz';
  END IF;

  INSERT INTO cuzdanlar (
    id, yapi_id, aktor_id, aktor_turu, aktorun_gorunen_adi, gorunen_ad,
    tip, tur, fon_turu, acilis_bakiye_kurus, guncel_bakiye_kurus
  ) VALUES (
    v_id, v_yapi.id, v_yapi.id,
    CASE WHEN v_yapi.tip = 'toplu' THEN 'topluYapi' ELSE 'anaYapi' END,
    v_yapi.ad, btrim(p_gorunen_ad), p_tip, p_tur, p_fon_turu,
    COALESCE(p_acilis_bakiye_kurus, 0), COALESCE(p_acilis_bakiye_kurus, 0)
  );

  RETURN jsonb_build_object('ok', TRUE, 'id', v_id);
END;
$$;

-- -----------------------------------------------------------------------------
-- 2. Tekil Tahakkuk Oluştur (`tahakkukOlustur`)
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION app_tahakkuk_olustur(
  p_idempotency_key TEXT,
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_kaynak_id TEXT,
  p_kaynak_turu TEXT,
  p_kaynak_adi TEXT,
  p_hedef_id TEXT,
  p_hedef_turu TEXT,
  p_hedef_adi TEXT,
  p_tutar_kurus BIGINT,
  p_kategori TEXT,
  p_kategori_kodu TEXT,
  p_aciklama TEXT,
  p_fon_turu TEXT DEFAULT 'isletme',
  p_bolum_id TEXT DEFAULT NULL,
  p_sorumlu_kisi_id TEXT DEFAULT NULL,
  p_sorumluluk_tipi TEXT DEFAULT NULL,
  p_son_odeme DATE DEFAULT NULL,
  p_karar_id TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_id TEXT := 'tah_' || gen_random_uuid()::TEXT;
  v_request_hash TEXT;
  v_existing RECORD;
  v_bugun DATE := (NOW() AT TIME ZONE 'Europe/Istanbul')::DATE;
  v_son_odeme DATE := COALESCE(p_son_odeme, v_bugun + 15);
  v_sonuc JSONB;
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM yapi_yetkileri y
    WHERE y.auth_uid = p_actor_uid AND y.yapi_id = p_yapi_id AND y.yonetici_aktif_mi = TRUE
  ) THEN
    RAISE EXCEPTION 'YETKI_YOK: tahakkuk oluşturma yetkiniz yok';
  END IF;

  IF p_tutar_kurus IS NULL OR p_tutar_kurus <= 0 THEN
    RAISE EXCEPTION 'DOSYA_GECERSIZ: tutar pozitif olmalıdır';
  END IF;

  v_request_hash := encode(
    sha256(convert_to(
      jsonb_build_object(
        'yapiId', p_yapi_id, 'tutarKurus', p_tutar_kurus,
        'kategoriKodu', p_kategori_kodu, 'hedefId', p_hedef_id,
        'aciklama', p_aciklama
      )::TEXT,
      'UTF8'
    )),
    'hex'
  );

  INSERT INTO idempotency_keys (idempotency_key, actor_uid, yapi_id, rpc_adi, request_hash, expires_at)
  VALUES (p_idempotency_key, p_actor_uid, p_yapi_id, 'tahakkukOlustur', v_request_hash, NOW() + INTERVAL '90 days')
  ON CONFLICT (idempotency_key) DO NOTHING;

  IF NOT FOUND THEN
    SELECT actor_uid, rpc_adi, request_hash, sonuc INTO v_existing
    FROM idempotency_keys WHERE idempotency_key = p_idempotency_key;
    IF v_existing.actor_uid <> p_actor_uid OR v_existing.rpc_adi <> 'tahakkukOlustur' OR v_existing.request_hash <> v_request_hash THEN
      RAISE EXCEPTION 'IDEMPOTENCY_CAKISMA: idempotencyKey farklı istekle kullanılmış';
    END IF;
    IF v_existing.sonuc IS NOT NULL THEN RETURN v_existing.sonuc; END IF;
    RAISE EXCEPTION 'IDEMPOTENCY_CAKISMA: istek halen işleniyor';
  END IF;

  INSERT INTO tahakkuklar (
    id, yapi_id, bolum_id, kaynak_id, kaynak_turu, kaynak_adi,
    hedef_id, hedef_turu, hedef_adi, sorumlu_kisi_id, sorumluluk_tipi,
    tutar_kurus, fon_turu, kategori, kategori_kodu, aciklama, karar_id,
    faiz_orani, zamani, son_odeme, arama_anahtarlari,
    guncel_anapara_kurus, guncel_bakiye_kurus, olusturan_kullanici_id, aktif_mi
  ) VALUES (
    v_id, p_yapi_id, p_bolum_id, p_kaynak_id, p_kaynak_turu, p_kaynak_adi,
    p_hedef_id, p_hedef_turu, p_hedef_adi, p_sorumlu_kisi_id, p_sorumluluk_tipi,
    p_tutar_kurus, p_fon_turu, p_kategori, p_kategori_kodu, p_aciklama, p_karar_id,
    0.0, NOW(), v_son_odeme, app_turkce_ara_normalize(p_aciklama || ' ' || p_kategori),
    p_tutar_kurus, p_tutar_kurus, p_actor_uid, TRUE
  );

  INSERT INTO denetim_kayitlari (
    id, yapi_id, koleksiyon, dokuman_id, islem_tipi, yapan_kullanici_id, yeni_ozet, kaynak_olusturulma_tarihi
  ) VALUES (
    'den_' || gen_random_uuid()::TEXT, p_yapi_id, 'tahakkuklar', v_id, 'create', p_actor_uid,
    mask_sensitive_fields(jsonb_build_object(
      'id', v_id, 'yapiId', p_yapi_id, 'tutarKurus', p_tutar_kurus,
      'kategoriKodu', p_kategori_kodu, 'kararId', p_karar_id,
      'kararDurumu', CASE WHEN p_karar_id IS NULL THEN 'onaysiz' ELSE 'bagli' END
    )),
    NOW()
  );

  v_sonuc := jsonb_build_object('ok', TRUE, 'tahakkukId', v_id);
  UPDATE idempotency_keys SET sonuc = v_sonuc WHERE idempotency_key = p_idempotency_key;
  RETURN v_sonuc;
END;
$$;

-- -----------------------------------------------------------------------------
-- 3. Tahsilat Oluştur (`tahsilatOlustur`) — Faz 1: AVANS_DEVRE_DISI
-- -----------------------------------------------------------------------------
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
  v_faz2_aktif BOOLEAN := FALSE;
  v_tahsilat_id TEXT := 'tsh_' || gen_random_uuid()::TEXT;
  v_is_gelir BOOLEAN;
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
    RAISE EXCEPTION 'AVANS_DEVRE_DISI: Fazla ödeme (Avans Havuzu) Faz 2 ile aktifleşecektir; lütfen en fazla açık bakiye kadar giriniz.';
  END IF;

  SELECT * INTO v_cuz FROM cuzdanlar WHERE id = p_cuzdan_id AND yapi_id = p_yapi_id FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'KAYIT_BULUNAMADI: cüzdan bulunamadı';
  END IF;

  SELECT * INTO v_genel_cuz FROM cuzdanlar WHERE yapi_id = p_yapi_id AND tip = 'genel' LIMIT 1;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'KAYIT_BULUNAMADI: genel cüzdan bulunamadı';
  END IF;

  v_is_gelir := (v_tah.kaynak_id = p_yapi_id);

  INSERT INTO tahsilatlar (
    id, idempotency_key, yapi_id, bolum_id, tahakkuk_id,
    kaynak_cuzdan_id, kaynak_cuzdan_adi, hedef_cuzdan_id, hedef_cuzdan_adi,
    tutar_kurus, fon_turu, anaparadan_dusen_kurus, faizden_dusen_kurus,
    yontem, aciklama, dekont_path, olusturan_kullanici_id, zamani, arama_anahtarlari
  ) VALUES (
    v_tahsilat_id, p_idempotency_key, p_yapi_id, v_tah.bolum_id, v_tah.id,
    CASE WHEN v_is_gelir THEN v_genel_cuz.id ELSE v_cuz.id END,
    CASE WHEN v_is_gelir THEN v_genel_cuz.gorunen_ad ELSE v_cuz.gorunen_ad END,
    CASE WHEN v_is_gelir THEN v_cuz.id ELSE v_genel_cuz.id END,
    CASE WHEN v_is_gelir THEN v_cuz.gorunen_ad ELSE v_genel_cuz.gorunen_ad END,
    p_tutar_kurus, v_tah.fon_turu, p_tutar_kurus, 0,
    p_yontem, COALESCE(p_aciklama, v_tah.aciklama), p_dekont_path,
    p_actor_uid, NOW(), app_turkce_ara_normalize(COALESCE(p_aciklama, v_tah.aciklama))
  );

  UPDATE tahakkuklar
    SET guncel_anapara_kurus = guncel_anapara_kurus - p_tutar_kurus,
        guncel_bakiye_kurus = guncel_bakiye_kurus - p_tutar_kurus,
        aktif_mi = ((guncel_bakiye_kurus - p_tutar_kurus) > 0)
  WHERE id = v_tah.id;

  UPDATE cuzdanlar
    SET guncel_bakiye_kurus = guncel_bakiye_kurus + CASE WHEN v_is_gelir THEN p_tutar_kurus ELSE -p_tutar_kurus END
  WHERE id = v_cuz.id;

  v_sonuc := jsonb_build_object(
    'ok', TRUE,
    'tahsilatId', v_tahsilat_id,
    'avansaAktarilanKurus', 0
  );
  UPDATE idempotency_keys SET sonuc = v_sonuc WHERE idempotency_key = p_idempotency_key;
  RETURN v_sonuc;
END;
$$;

-- -----------------------------------------------------------------------------
-- 4. Tek Akış: Gider Kaydet ve Öde (`giderKaydetVeOde`)
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION app_gider_kaydet_ve_ode(
  p_idempotency_key TEXT,
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_karsi_taraf_adi TEXT,
  p_kategori_kodu TEXT,
  p_tutar_kurus BIGINT,
  p_cuzdan_id TEXT,
  p_yontem TEXT DEFAULT 'bankaHavale',
  p_aciklama TEXT DEFAULT ''
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_yapi_adi TEXT;
  v_tah_res JSONB;
  v_tsh_res JSONB;
BEGIN
  SELECT ad INTO v_yapi_adi FROM yapilar WHERE id = p_yapi_id;
  IF NOT FOUND THEN RAISE EXCEPTION 'KAYIT_BULUNAMADI: yapı bulunamadı'; END IF;

  v_tah_res := app_tahakkuk_olustur(
    p_idempotency_key || ':tah',
    p_actor_uid, p_yapi_id,
    'karsi_' || gen_random_uuid()::TEXT, 'kisi', btrim(p_karsi_taraf_adi),
    p_yapi_id, 'anaYapi', v_yapi_adi,
    p_tutar_kurus, p_kategori_kodu, p_kategori_kodu,
    COALESCE(NULLIF(btrim(p_aciklama), ''), p_karsi_taraf_adi || ' gideri')
  );

  v_tsh_res := app_tahsilat_olustur(
    p_idempotency_key || ':tsh',
    p_actor_uid, p_yapi_id,
    v_tah_res ->> 'tahakkukId',
    p_cuzdan_id, p_tutar_kurus, p_yontem,
    COALESCE(NULLIF(btrim(p_aciklama), ''), p_karsi_taraf_adi || ' ödemesi')
  );

  RETURN jsonb_build_object(
    'ok', TRUE,
    'tahakkukId', v_tah_res ->> 'tahakkukId',
    'tahsilatId', v_tsh_res ->> 'tahsilatId'
  );
END;
$$;

-- -----------------------------------------------------------------------------
-- 5. Tek Akış: Gelir Kaydet ve Tahsil Et (`gelirKaydetVeTahsilEt`)
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION app_gelir_kaydet_ve_tahsil_et(
  p_idempotency_key TEXT,
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_karsi_taraf_adi TEXT,
  p_kategori_kodu TEXT,
  p_tutar_kurus BIGINT,
  p_cuzdan_id TEXT,
  p_yontem TEXT DEFAULT 'bankaHavale',
  p_aciklama TEXT DEFAULT ''
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_yapi_adi TEXT;
  v_tah_res JSONB;
  v_tsh_res JSONB;
BEGIN
  SELECT ad INTO v_yapi_adi FROM yapilar WHERE id = p_yapi_id;
  IF NOT FOUND THEN RAISE EXCEPTION 'KAYIT_BULUNAMADI: yapı bulunamadı'; END IF;

  v_tah_res := app_tahakkuk_olustur(
    p_idempotency_key || ':tah',
    p_actor_uid, p_yapi_id,
    p_yapi_id, 'anaYapi', v_yapi_adi,
    'karsi_' || gen_random_uuid()::TEXT, 'kisi', btrim(p_karsi_taraf_adi),
    p_tutar_kurus, p_kategori_kodu, p_kategori_kodu,
    COALESCE(NULLIF(btrim(p_aciklama), ''), p_karsi_taraf_adi || ' geliri')
  );

  v_tsh_res := app_tahsilat_olustur(
    p_idempotency_key || ':tsh',
    p_actor_uid, p_yapi_id,
    v_tah_res ->> 'tahakkukId',
    p_cuzdan_id, p_tutar_kurus, p_yontem,
    COALESCE(NULLIF(btrim(p_aciklama), ''), p_karsi_taraf_adi || ' tahsilatı')
  );

  RETURN jsonb_build_object(
    'ok', TRUE,
    'tahakkukId', v_tah_res ->> 'tahakkukId',
    'tahsilatId', v_tsh_res ->> 'tahsilatId'
  );
END;
$$;

-- -----------------------------------------------------------------------------
-- 6. Ters Kayıt Oluştur (`tersKayitOlustur`) — Append-Only İptal
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION app_ters_kayit_olustur(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_tahakkuk_id TEXT,
  p_aciklama TEXT DEFAULT 'Düzeltme / ters kayıt'
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_tah RECORD;
  v_genel_cuz RECORD;
  v_ters_id TEXT := 'tah_' || gen_random_uuid()::TEXT;
  v_mahsup_id TEXT := 'tsh_' || gen_random_uuid()::TEXT;
  v_kalan BIGINT;
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM yapi_yetkileri y
    WHERE y.auth_uid = p_actor_uid AND y.yapi_id = p_yapi_id AND y.yonetici_aktif_mi = TRUE
  ) THEN
    RAISE EXCEPTION 'YETKI_YOK: ters kayıt yetkiniz yok';
  END IF;

  SELECT * INTO v_tah FROM tahakkuklar WHERE id = p_tahakkuk_id AND yapi_id = p_yapi_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'KAYIT_BULUNAMADI: tahakkuk bulunamadı'; END IF;
  IF v_tah.ters_kayit_mi OR v_tah.ters_kayitla_kapatildi_mi THEN
    RAISE EXCEPTION 'GECERSIZ_DURUM_GECISI: bu kayıt zaten ters kayıt ile kapatılmış';
  END IF;

  v_kalan := v_tah.guncel_bakiye_kurus;
  IF v_kalan <= 0 THEN
    RAISE EXCEPTION 'GECERSIZ_DURUM_GECISI: açık bakiye bulunmuyor';
  END IF;

  SELECT * INTO v_genel_cuz FROM cuzdanlar WHERE yapi_id = p_yapi_id AND tip = 'genel' LIMIT 1;

  -- Ters tahakkuk (karşı yönlü, kapalı)
  INSERT INTO tahakkuklar (
    id, yapi_id, bolum_id, kaynak_id, kaynak_turu, kaynak_adi,
    hedef_id, hedef_turu, hedef_adi, tutar_kurus, fon_turu,
    kategori, kategori_kodu, aciklama, faiz_orani, zamani,
    guncel_anapara_kurus, guncel_bakiye_kurus, ters_kayit_mi,
    iliskili_tahakkuk_id, olusturan_kullanici_id, aktif_mi
  ) VALUES (
    v_ters_id, v_tah.yapi_id, v_tah.bolum_id,
    v_tah.hedef_id, v_tah.hedef_turu, v_tah.hedef_adi,
    v_tah.kaynak_id, v_tah.kaynak_turu, v_tah.kaynak_adi,
    v_kalan, v_tah.fon_turu, 'Ters Kayıt', 'ters_kayit',
    COALESCE(NULLIF(btrim(p_aciklama), ''), 'Ters kayıt: ' || v_tah.aciklama),
    0.0, NOW(), 0, 0, TRUE, v_tah.id, p_actor_uid, FALSE
  );

  -- Mahsup tahsilatı (kalan bakiyeyi sıfırlar)
  INSERT INTO tahsilatlar (
    id, idempotency_key, yapi_id, bolum_id, tahakkuk_id,
    kaynak_cuzdan_id, kaynak_cuzdan_adi, hedef_cuzdan_id, hedef_cuzdan_adi,
    tutar_kurus, fon_turu, anaparadan_dusen_kurus, faizden_dusen_kurus,
    yontem, mahsup_tipi, ters_kayit_mi, aciklama, olusturan_kullanici_id, zamani
  ) VALUES (
    v_mahsup_id, 'ters_' || gen_random_uuid()::TEXT, v_tah.yapi_id, v_tah.bolum_id, v_tah.id,
    v_genel_cuz.id, v_genel_cuz.gorunen_ad, v_genel_cuz.id, v_genel_cuz.gorunen_ad,
    v_kalan, v_tah.fon_turu, v_tah.guncel_anapara_kurus, v_tah.faiz_guncel_bakiye_kurus,
    'mahsup', 'tersKayit', TRUE, p_aciklama, p_actor_uid, NOW()
  );

  UPDATE tahakkuklar
    SET guncel_anapara_kurus = 0,
        guncel_bakiye_kurus = 0,
        faiz_guncel_bakiye_kurus = 0,
        faiz_guncel_temerrut_bakiye_kurus = 0,
        ters_kayitla_kapatildi_mi = TRUE,
        aktif_mi = FALSE
  WHERE id = v_tah.id;

  RETURN jsonb_build_object(
    'ok', TRUE,
    'tersTahakkukId', v_ters_id,
    'mahsupId', v_mahsup_id
  );
END;
$$;

REVOKE ALL ON FUNCTION app_cuzdan_olustur(TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, BIGINT) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION app_tahakkuk_olustur(TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, BIGINT, TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, DATE, TEXT) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION app_tahsilat_olustur(TEXT, TEXT, TEXT, TEXT, TEXT, BIGINT, TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION app_gider_kaydet_ve_ode(TEXT, TEXT, TEXT, TEXT, TEXT, BIGINT, TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION app_gelir_kaydet_ve_tahsil_et(TEXT, TEXT, TEXT, TEXT, TEXT, BIGINT, TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION app_ters_kayit_olustur(TEXT, TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;

GRANT EXECUTE ON FUNCTION app_cuzdan_olustur(TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, BIGINT) TO service_role;
GRANT EXECUTE ON FUNCTION app_tahakkuk_olustur(TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, BIGINT, TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, DATE, TEXT) TO service_role;
GRANT EXECUTE ON FUNCTION app_tahsilat_olustur(TEXT, TEXT, TEXT, TEXT, TEXT, BIGINT, TEXT, TEXT, TEXT) TO service_role;
GRANT EXECUTE ON FUNCTION app_gider_kaydet_ve_ode(TEXT, TEXT, TEXT, TEXT, TEXT, BIGINT, TEXT, TEXT, TEXT) TO service_role;
GRANT EXECUTE ON FUNCTION app_gelir_kaydet_ve_tahsil_et(TEXT, TEXT, TEXT, TEXT, TEXT, BIGINT, TEXT, TEXT, TEXT) TO service_role;
GRANT EXECUTE ON FUNCTION app_ters_kayit_olustur(TEXT, TEXT, TEXT, TEXT) TO service_role;
