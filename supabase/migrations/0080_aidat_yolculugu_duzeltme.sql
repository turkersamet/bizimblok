-- =============================================================================
-- Bizim Blok — Migration 0036: Aidat Yolculuğu Uçtan Uca Düzeltmeleri
-- 1) Toplu borçlandırma gelir yönü düzeltmesi (kaynak=yapı, hedef=bölüm) +
--    idempotency + sorumlu kişi ataması
-- 2) Tahsilatta faiz öncelikli düşüm (gecikme faizi -> temerrüt -> anapara) ve
--    Faz 2 aktifken fazla ödemeyi avans havuzuna aktarma
-- 3) Ödeme bildirimi onayında / yönetici otomatik onayında FIFO tahakkuk
--    mahsubu + gerçek tahsilat satırı + fazla tutarın avansa aktarılması
-- 4) Periyodik cron'da aylik + ucAylik + yillik şablon desteği
-- =============================================================================

-- 1) Önceden ters yönle açılmış toplu aidat kayıtlarını düzelt (varsa)
UPDATE tahakkuklar t
SET kaynak_id = t.hedef_id,
    kaynak_turu = t.hedef_turu,
    kaynak_adi = t.hedef_adi,
    hedef_id = t.kaynak_id,
    hedef_turu = t.kaynak_turu,
    hedef_adi = t.kaynak_adi
WHERE t.kaynak_turu = 'bolum'
  AND t.hedef_id = t.yapi_id
  AND t.kategori_kodu = 'aidat'
  AND t.ters_kayit_mi = FALSE;

-- 2) Toplu Borçlandırma (`topluBorclandirmaOlustur` — Largest Remainder, doğru gelir yönü)
CREATE OR REPLACE FUNCTION app_toplu_borclandirma_olustur(
  p_idempotency_key TEXT,
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_toplam_tutar_kurus BIGINT,
  p_kategori_kodu TEXT DEFAULT 'aidat',
  p_aciklama TEXT DEFAULT 'Toplu Borçlandırma',
  p_son_odeme DATE DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_yapi RECORD;
  v_count INT;
  v_base BIGINT;
  v_rem BIGINT;
  v_idx INT := 0;
  v_b RECORD;
  v_tutar BIGINT;
  v_toplu_id TEXT := 'tpl_' || gen_random_uuid()::TEXT;
  v_request_hash TEXT;
  v_existing RECORD;
  v_sonuc JSONB;
  v_aciklama TEXT := COALESCE(NULLIF(btrim(COALESCE(p_aciklama, '')), ''), 'Toplu Borçlandırma');
  v_kategori TEXT := COALESCE(NULLIF(btrim(COALESCE(p_kategori_kodu, '')), ''), 'aidat');
  v_son_odeme DATE := COALESCE(p_son_odeme, (NOW() AT TIME ZONE 'Europe/Istanbul')::DATE + 15);
  v_uretilen INT := 0;
BEGIN
  IF p_toplam_tutar_kurus IS NULL OR p_toplam_tutar_kurus <= 0 THEN
    RAISE EXCEPTION 'DOSYA_GECERSIZ: toplam tutar pozitif olmalıdır';
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM yapi_yetkileri y
    WHERE y.auth_uid = p_actor_uid AND y.yapi_id = p_yapi_id AND y.yonetici_aktif_mi = TRUE
  ) THEN
    RAISE EXCEPTION 'YETKI_YOK: toplu borçlandırma yetkiniz yok';
  END IF;

  v_request_hash := encode(
    sha256(convert_to(
      jsonb_build_object(
        'yapiId', p_yapi_id,
        'toplamTutarKurus', p_toplam_tutar_kurus,
        'kategoriKodu', v_kategori,
        'aciklama', v_aciklama,
        'sonOdeme', v_son_odeme
      )::TEXT,
      'UTF8'
    )),
    'hex'
  );

  INSERT INTO idempotency_keys (idempotency_key, actor_uid, yapi_id, rpc_adi, request_hash, expires_at)
  VALUES (p_idempotency_key, p_actor_uid, p_yapi_id, 'topluBorclandirmaOlustur', v_request_hash, NOW() + INTERVAL '90 days')
  ON CONFLICT (idempotency_key) DO NOTHING;

  IF NOT FOUND THEN
    SELECT actor_uid, rpc_adi, request_hash, sonuc INTO v_existing
    FROM idempotency_keys WHERE idempotency_key = p_idempotency_key;
    IF v_existing.actor_uid <> p_actor_uid OR v_existing.rpc_adi <> 'topluBorclandirmaOlustur' OR v_existing.request_hash <> v_request_hash THEN
      RAISE EXCEPTION 'IDEMPOTENCY_CAKISMA: idempotencyKey farklı istekle kullanılmış';
    END IF;
    IF v_existing.sonuc IS NOT NULL THEN RETURN v_existing.sonuc; END IF;
    RAISE EXCEPTION 'IDEMPOTENCY_CAKISMA: istek halen işleniyor';
  END IF;

  SELECT * INTO v_yapi FROM yapilar WHERE id = p_yapi_id;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'KAYIT_BULUNAMADI: yapı bulunamadı';
  END IF;

  SELECT COUNT(*)::INT INTO v_count
  FROM bolumler
  WHERE yapi_id = p_yapi_id AND silinme_tarihi IS NULL;

  IF v_count = 0 THEN
    RAISE EXCEPTION 'KAYIT_BULUNAMADI: yapıda borçlandırılacak bölüm yok';
  END IF;

  v_base := p_toplam_tutar_kurus / v_count;
  v_rem := p_toplam_tutar_kurus % v_count;

  FOR v_b IN
    SELECT id, bolum_numarasi, kapi_numarasi, iletisim_kisisi_id
    FROM bolumler
    WHERE yapi_id = p_yapi_id AND silinme_tarihi IS NULL
    ORDER BY bolum_numarasi ASC
  LOOP
    v_idx := v_idx + 1;
    v_tutar := v_base + CASE WHEN v_idx <= v_rem THEN 1 ELSE 0 END;
    IF v_tutar > 0 THEN
      INSERT INTO tahakkuklar (
        id, yapi_id, bolum_id,
        kaynak_id, kaynak_turu, kaynak_adi,
        hedef_id, hedef_turu, hedef_adi,
        sorumlu_kisi_id, sorumluluk_tipi,
        tutar_kurus, fon_turu, kategori, kategori_kodu, dagitim_modeli,
        aciklama, zamani, son_odeme, toplu_islem_id, yonetici_id,
        guncel_anapara_kurus, guncel_bakiye_kurus, aktif_mi, arama_anahtarlari
      ) VALUES (
        'thk_' || gen_random_uuid()::TEXT, p_yapi_id, v_b.id,
        p_yapi_id,
        CASE WHEN v_yapi.tip = 'toplu' THEN 'topluYapi' ELSE 'anaYapi' END,
        v_yapi.ad,
        v_b.id,
        'bolum',
        'Daire ' || COALESCE(NULLIF(v_b.kapi_numarasi, ''), v_b.bolum_numarasi::TEXT),
        v_b.iletisim_kisisi_id,
        'malik',
        v_tutar, 'isletme', v_kategori, v_kategori, 'esit',
        v_aciklama, NOW(), v_son_odeme, v_toplu_id, p_actor_uid,
        v_tutar, v_tutar, TRUE,
        ARRAY[app_turkce_ara_normalize(v_aciklama || ' ' || v_kategori)]
      );
      v_uretilen := v_uretilen + 1;
    END IF;
  END LOOP;

  INSERT INTO denetim_kayitlari (
    id, yapi_id, koleksiyon, dokuman_id, islem_tipi, yapan_kullanici_id, yeni_ozet, kaynak_olusturulma_tarihi
  ) VALUES (
    'den_' || gen_random_uuid()::TEXT, p_yapi_id, 'tahakkuklar', v_toplu_id,
    'create', p_actor_uid,
    mask_sensitive_fields(jsonb_build_object(
      'topluIslemId', v_toplu_id, 'yapiId', p_yapi_id,
      'toplamTutarKurus', p_toplam_tutar_kurus, 'uretilenAdet', v_uretilen,
      'kategoriKodu', v_kategori
    )),
    NOW()
  );

  v_sonuc := jsonb_build_object(
    'ok', TRUE,
    'topluIslemId', v_toplu_id,
    'uretilenAdet', v_uretilen
  );
  UPDATE idempotency_keys SET sonuc = v_sonuc WHERE idempotency_key = p_idempotency_key;
  RETURN v_sonuc;
END;
$$;

-- 3) Tahsilat Oluştur (`tahsilatOlustur`) — Faiz -> Temerrüt -> Anapara + Avans Fazlası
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
    RAISE EXCEPTION 'KAYIT_BULUNAMADI: genel cüzdan bulunamadı';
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

  -- Fazla ödeme varsa avans havuzuna aktar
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

-- 4) Yardımcı: Ödeme Bildiriminden FIFO Tahakkuk Mahsubu + Tahsilat Satırı
-- NOT: Hedef cüzdan bakiyesi çağıran fonksiyon tarafından TEK SEFER artırılır.
CREATE OR REPLACE FUNCTION app_odeme_bildirimi_fifo_mahsup(
  p_actor_uid TEXT,
  p_bildirim_id TEXT,
  p_yapi_id TEXT,
  p_bolum_id TEXT,
  p_gonderen_kisi_id TEXT,
  p_hedef_cuzdan_id TEXT,
  p_tutar_kurus BIGINT,
  p_dekont_path TEXT DEFAULT NULL,
  p_aciklama TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_kalan BIGINT := p_tutar_kurus;
  v_genel_cuz RECORD;
  v_hedef_cuz RECORD;
  v_tah RECORD;
  v_tahsilat_sayisi INT := 0;
  v_mahsup_toplam BIGINT := 0;
  v_uygulanan BIGINT;
  v_faiz_dus BIGINT;
  v_temerrut_dus BIGINT;
  v_anapara_dus BIGINT;
  v_aktor_id TEXT;
  v_avans_id TEXT;
BEGIN
  IF p_tutar_kurus IS NULL OR p_tutar_kurus <= 0 THEN
    RETURN jsonb_build_object('tahsilatSayisi', 0, 'mahsupToplamKurus', 0, 'avansaAktarilanKurus', 0);
  END IF;

  SELECT id, gorunen_ad INTO v_genel_cuz FROM cuzdanlar WHERE yapi_id = p_yapi_id AND tip = 'genel' LIMIT 1;
  SELECT id, gorunen_ad INTO v_hedef_cuz FROM cuzdanlar WHERE id = p_hedef_cuzdan_id AND yapi_id = p_yapi_id;

  IF v_genel_cuz.id IS NULL OR v_hedef_cuz.id IS NULL THEN
    RETURN jsonb_build_object('tahsilatSayisi', 0, 'mahsupToplamKurus', 0, 'avansaAktarilanKurus', 0);
  END IF;

  IF NULLIF(btrim(COALESCE(p_bolum_id, '')), '') IS NOT NULL THEN
    FOR v_tah IN
      SELECT *
      FROM tahakkuklar
      WHERE yapi_id = p_yapi_id
        AND bolum_id = p_bolum_id
        AND kaynak_id = p_yapi_id
        AND aktif_mi = TRUE
        AND ters_kayit_mi = FALSE
        AND guncel_bakiye_kurus > 0
      ORDER BY COALESCE(son_odeme, zamani::DATE) ASC, id ASC
      FOR UPDATE
    LOOP
      EXIT WHEN v_kalan <= 0;

      v_faiz_dus := LEAST(COALESCE(v_tah.faiz_guncel_bakiye_kurus, 0), v_kalan);
      v_kalan := v_kalan - v_faiz_dus;

      v_temerrut_dus := LEAST(COALESCE(v_tah.faiz_guncel_temerrut_bakiye_kurus, 0), v_kalan);
      v_kalan := v_kalan - v_temerrut_dus;

      v_anapara_dus := LEAST(COALESCE(v_tah.guncel_anapara_kurus, 0), v_kalan);
      v_kalan := v_kalan - v_anapara_dus;

      v_uygulanan := v_faiz_dus + v_temerrut_dus + v_anapara_dus;
      CONTINUE WHEN v_uygulanan <= 0;

      INSERT INTO tahsilatlar (
        id, idempotency_key, yapi_id, bolum_id, tahakkuk_id, odeme_grup_id,
        kaynak_cuzdan_id, kaynak_cuzdan_adi, hedef_cuzdan_id, hedef_cuzdan_adi,
        tutar_kurus, fon_turu,
        anaparadan_dusen_kurus, faizden_dusen_kurus, temerrut_faizden_dusen_kurus, avansa_aktarilan_kurus,
        yontem, aciklama, dekont_path, olusturan_kullanici_id, zamani, arama_anahtarlari
      ) VALUES (
        'tsh_' || gen_random_uuid()::TEXT,
        'ob_' || p_bildirim_id || ':' || v_tah.id,
        p_yapi_id, v_tah.bolum_id, v_tah.id, p_bildirim_id,
        v_genel_cuz.id, v_genel_cuz.gorunen_ad,
        v_hedef_cuz.id, v_hedef_cuz.gorunen_ad,
        v_uygulanan, v_tah.fon_turu,
        v_anapara_dus, v_faiz_dus, v_temerrut_dus, 0,
        'bankaHavale',
        COALESCE(NULLIF(btrim(COALESCE(p_aciklama, '')), ''), 'Ödeme bildirimi mahsubu: ' || v_tah.aciklama),
        p_dekont_path, p_actor_uid, NOW(),
        ARRAY[app_turkce_ara_normalize(COALESCE(p_aciklama, v_tah.aciklama))]
      );

      UPDATE tahakkuklar
        SET faiz_guncel_bakiye_kurus = GREATEST(0, COALESCE(faiz_guncel_bakiye_kurus, 0) - v_faiz_dus),
            faiz_guncel_temerrut_bakiye_kurus = GREATEST(0, COALESCE(faiz_guncel_temerrut_bakiye_kurus, 0) - v_temerrut_dus),
            guncel_anapara_kurus = GREATEST(0, COALESCE(guncel_anapara_kurus, 0) - v_anapara_dus),
            guncel_bakiye_kurus = GREATEST(0, COALESCE(guncel_bakiye_kurus, 0) - v_uygulanan),
            aktif_mi = (GREATEST(0, COALESCE(guncel_bakiye_kurus, 0) - v_uygulanan) > 0)
      WHERE id = v_tah.id;

      v_tahsilat_sayisi := v_tahsilat_sayisi + 1;
      v_mahsup_toplam := v_mahsup_toplam + v_uygulanan;
    END LOOP;
  END IF;

  -- Açık borçtan fazla kalan tutarı avans havuzuna aktar
  IF v_kalan > 0 AND (NULLIF(btrim(COALESCE(p_bolum_id, '')), '') IS NOT NULL OR p_gonderen_kisi_id IS NOT NULL) THEN
    v_aktor_id := COALESCE(p_gonderen_kisi_id, p_bolum_id);
    INSERT INTO avans_bakiyeleri (id, yapi_id, aktor_id, bakiye_kurus)
    VALUES ('avb_' || gen_random_uuid()::TEXT, p_yapi_id, v_aktor_id, v_kalan)
    ON CONFLICT (yapi_id, aktor_id) DO UPDATE
      SET bakiye_kurus = avans_bakiyeleri.bakiye_kurus + EXCLUDED.bakiye_kurus,
          guncellenme_tarihi = NOW()
    RETURNING id INTO v_avans_id;

    INSERT INTO avans_hareketleri (
      id, avans_bakiye_id, yapi_id, tip, tutar_kurus, aciklama, olusturan_kullanici_id
    ) VALUES (
      'avh_' || gen_random_uuid()::TEXT, v_avans_id, p_yapi_id, 'giris',
      v_kalan, 'Ödeme bildirimi fazlası (' || p_bildirim_id || ')', p_actor_uid
    );
  END IF;

  RETURN jsonb_build_object(
    'tahsilatSayisi', v_tahsilat_sayisi,
    'mahsupToplamKurus', v_mahsup_toplam,
    'avansaAktarilanKurus', v_kalan
  );
END;
$$;

-- 5) Ödeme Bildirimi Oluştur (yönetici otomatik onayında FIFO mahsup yapar)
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
  v_mahsup JSONB := '{}'::JSONB;
  v_islem_tarihi DATE := COALESCE(p_islem_tarihi, (NOW() AT TIME ZONE 'Europe/Istanbul')::DATE);
  v_bolum_id TEXT := NULLIF(btrim(COALESCE(p_bolum_id, '')), '');
  v_dekont_path TEXT := NULLIF(btrim(COALESCE(p_dekont_path, '')), '');
  v_aciklama TEXT := NULLIF(btrim(COALESCE(p_aciklama, '')), '');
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

  IF v_yonetici_mi THEN
    v_durum := 'onaylandi';
  END IF;

  INSERT INTO odeme_bildirimleri (
    id, yapi_id, bolum_id, gonderen_kisi_id, tutar_kurus,
    hedef_cuzdan_id, dekont_path, aciklama, durum, islem_tarihi,
    degerlendiren_kullanici_id, degerlendirilme_tarihi
  ) VALUES (
    v_id, p_yapi_id, v_bolum_id, v_kisi_id, p_tutar_kurus,
    v_hedef_cuzdan_id, v_dekont_path, v_aciklama,
    v_durum, v_islem_tarihi,
    CASE WHEN v_yonetici_mi THEN p_actor_uid ELSE NULL END,
    CASE WHEN v_yonetici_mi THEN NOW() ELSE NULL END
  );

  IF v_yonetici_mi THEN
    UPDATE cuzdanlar
      SET guncel_bakiye_kurus = guncel_bakiye_kurus + p_tutar_kurus
    WHERE id = v_hedef_cuzdan_id;

    v_mahsup := app_odeme_bildirimi_fifo_mahsup(
      p_actor_uid, v_id, p_yapi_id, v_bolum_id, v_kisi_id,
      v_hedef_cuzdan_id, p_tutar_kurus, v_dekont_path, v_aciklama
    );

    INSERT INTO denetim_kayitlari (
      id, yapi_id, koleksiyon, dokuman_id, islem_tipi, yapan_kullanici_id, yeni_ozet, kaynak_olusturulma_tarihi
    ) VALUES (
      'den_' || gen_random_uuid()::TEXT, p_yapi_id, 'odeme_bildirimleri', v_id,
      'create', p_actor_uid,
      mask_sensitive_fields(jsonb_build_object(
        'id', v_id, 'yapiId', p_yapi_id, 'bolumId', v_bolum_id,
        'tutarKurus', p_tutar_kurus, 'durum', v_durum,
        'otomatikOnay', TRUE, 'mahsup', v_mahsup
      )),
      NOW()
    );
  END IF;

  v_sonuc := jsonb_build_object(
    'ok', TRUE,
    'bildirimId', v_id,
    'durum', v_durum,
    'hedefCuzdanId', v_hedef_cuzdan_id,
    'otomatikOnaylandi', v_yonetici_mi,
    'mahsup', v_mahsup
  );
  UPDATE idempotency_keys SET sonuc = v_sonuc WHERE idempotency_key = p_idempotency_key;
  RETURN v_sonuc;
END;
$$;

-- 6) Ödeme Bildirimi Onayla / Reddet (onaylandığında FIFO tahakkuk mahsubu yapar)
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
  v_mahsup JSONB := '{}'::JSONB;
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

  IF p_onayla_mi THEN
    UPDATE cuzdanlar
      SET guncel_bakiye_kurus = guncel_bakiye_kurus + v_b.tutar_kurus
    WHERE id = v_b.hedef_cuzdan_id;

    v_mahsup := app_odeme_bildirimi_fifo_mahsup(
      p_actor_uid, v_b.id, p_yapi_id, v_b.bolum_id, v_b.gonderen_kisi_id,
      v_b.hedef_cuzdan_id, v_b.tutar_kurus, v_b.dekont_path, v_b.aciklama
    );
  END IF;

  INSERT INTO denetim_kayitlari (
    id, yapi_id, koleksiyon, dokuman_id, islem_tipi, yapan_kullanici_id, yeni_ozet, kaynak_olusturulma_tarihi
  ) VALUES (
    'den_' || gen_random_uuid()::TEXT, p_yapi_id, 'odeme_bildirimleri', v_b.id,
    'update', p_actor_uid,
    mask_sensitive_fields(jsonb_build_object(
      'id', v_b.id, 'yapiId', p_yapi_id, 'tutarKurus', v_b.tutar_kurus,
      'durum', v_yeni_durum, 'mahsup', v_mahsup
    )),
    v_b.olusturulma_tarihi
  );

  RETURN jsonb_build_object(
    'ok', TRUE,
    'bildirimId', v_b.id,
    'durum', v_yeni_durum,
    'mahsup', v_mahsup
  );
END;
$$;

-- 7) Periyodik Tahakkuk Cron — aylik + ucAylik + yillik desteği
CREATE OR REPLACE FUNCTION app_periyodik_tahakkuk_uret_cron()
RETURNS INT
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_today DATE := (NOW() AT TIME ZONE 'Europe/Istanbul')::DATE;
  v_donem TEXT := to_char(v_today, 'YYYY-MM');
  v_gun INT := EXTRACT(DAY FROM v_today)::INT;
  v_s RECORD;
  v_bas_yil INT;
  v_bas_ay INT;
  v_ay_fark INT;
  v_calissin BOOLEAN;
  v_res JSONB;
  v_toplam INT := 0;
BEGIN
  FOR v_s IN
    SELECT id, yapi_id, periyot, baslangic_donemi
    FROM periyodik_tahakkuk_sablonlari
    WHERE aktif_mi = TRUE
      AND baslangic_donemi <= v_donem
      AND (bitis_donemi IS NULL OR bitis_donemi >= v_donem)
      AND tetikleme_gunu = v_gun
      AND periyot IN ('aylik', 'ucAylik', 'yillik')
  LOOP
    v_bas_yil := split_part(v_s.baslangic_donemi, '-', 1)::INT;
    v_bas_ay := split_part(v_s.baslangic_donemi, '-', 2)::INT;
    v_ay_fark := ((EXTRACT(YEAR FROM v_today)::INT - v_bas_yil) * 12)
               + (EXTRACT(MONTH FROM v_today)::INT - v_bas_ay);

    v_calissin := CASE v_s.periyot
      WHEN 'aylik' THEN TRUE
      WHEN 'ucAylik' THEN (v_ay_fark >= 0 AND v_ay_fark % 3 = 0)
      WHEN 'yillik' THEN (v_ay_fark >= 0 AND v_ay_fark % 12 = 0)
      ELSE FALSE
    END;

    CONTINUE WHEN NOT v_calissin;

    BEGIN
      v_res := app_periyodik_ek_uret('SYSTEM_CRON', v_s.yapi_id, v_s.id, v_donem);
      v_toplam := v_toplam + COALESCE((v_res->>'uretilenAdet')::INT, 0);
    EXCEPTION WHEN OTHERS THEN
      INSERT INTO cron_calisma_log (id, gorev_adi, calisma_tarihi, yapi_id, durum, islenen_adet, hata_ozeti, bitis_zamani)
      VALUES (
        'cron_' || gen_random_uuid()::TEXT, 'periyodikTahakkukUretCron',
        v_today, v_s.yapi_id, 'basarisiz', 0, SQLERRM, NOW()
      );
    END;
  END LOOP;

  INSERT INTO cron_calisma_log (id, gorev_adi, calisma_tarihi, durum, islenen_adet, bitis_zamani)
  VALUES (
    'cron_' || gen_random_uuid()::TEXT, 'periyodikTahakkukUretCron',
    v_today, 'tamamlandi', v_toplam, NOW()
  );
  RETURN v_toplam;
END;
$$;

-- Güvenlik: Tüm RPC'ler yalnızca service_role tarafından çalıştırılabilir.
REVOKE ALL ON FUNCTION app_toplu_borclandirma_olustur(TEXT, TEXT, TEXT, BIGINT, TEXT, TEXT, DATE) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION app_tahsilat_olustur(TEXT, TEXT, TEXT, TEXT, TEXT, BIGINT, TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION app_odeme_bildirimi_fifo_mahsup(TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, BIGINT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION app_odeme_bildirimi_olustur(TEXT, TEXT, TEXT, BIGINT, DATE, TEXT, TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION app_odeme_bildirimi_onayla(TEXT, TEXT, TEXT, BOOLEAN, TEXT) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION app_periyodik_tahakkuk_uret_cron() FROM PUBLIC, anon, authenticated;

GRANT EXECUTE ON FUNCTION app_toplu_borclandirma_olustur(TEXT, TEXT, TEXT, BIGINT, TEXT, TEXT, DATE) TO service_role;
GRANT EXECUTE ON FUNCTION app_tahsilat_olustur(TEXT, TEXT, TEXT, TEXT, TEXT, BIGINT, TEXT, TEXT, TEXT) TO service_role;
GRANT EXECUTE ON FUNCTION app_odeme_bildirimi_fifo_mahsup(TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, BIGINT, TEXT, TEXT) TO service_role;
GRANT EXECUTE ON FUNCTION app_odeme_bildirimi_olustur(TEXT, TEXT, TEXT, BIGINT, DATE, TEXT, TEXT, TEXT, TEXT) TO service_role;
GRANT EXECUTE ON FUNCTION app_odeme_bildirimi_onayla(TEXT, TEXT, TEXT, BOOLEAN, TEXT) TO service_role;
GRANT EXECUTE ON FUNCTION app_periyodik_tahakkuk_uret_cron() TO service_role;
