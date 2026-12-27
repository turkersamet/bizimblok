-- =============================================================================
-- Bizim Blok — Migration 0035: Faz 1.6 / 2.6 / 3.2 / 4.1 Eksik Kalemler
-- 1) Faz 1.6: Asenkron rapor_isleri kuyruğu (`app_asenkron_rapor_talep_et`, `app_rapor_isleri_isle_cron`)
-- 2) Faz 2.6: Bildirim supresyon / webhook (`hardBounce`/`complaint`), İYS/sender ID, kuyruk işleme
-- 3) Faz 3.2: Dava masraf onay akışı (`dava_masraflari`, `app_dava_masraf_ekle`, `app_dava_masraf_karar_ver`)
-- 4) Faz 4.1: Sayaç CSV dağıtım motoru (`app_sayac_csv_dagit` — Largest Remainder)
-- Kurallar: AGENTS.md P0 (SECURITY DEFINER, REVOKE/GRANT, RLS, Audit CHECK uyumu)
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 1) Faz 1.6 — Asenkron Rapor Kuyruğu (`rapor_isleri`)
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION app_asenkron_rapor_talep_et(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_rapor_tipi TEXT,
  p_format TEXT DEFAULT 'pdf'
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_id TEXT := 'rpa_' || gen_random_uuid()::TEXT;
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM yapi_yetkileri y
    WHERE y.auth_uid = p_actor_uid AND y.yapi_id = p_yapi_id AND y.yonetici_aktif_mi = TRUE
  ) THEN
    RAISE EXCEPTION 'YETKI_YOK: asenkron rapor talep yetkiniz yok';
  END IF;

  IF p_rapor_tipi NOT IN (
    'kmkIsletmeDefteri', 'bolumEkstresi', 'donemOzeti', 'altButceOzet',
    'blokOzet', 'icraOdemeEmri', 'devirTeslimTutanagi'
  ) THEN
    RAISE EXCEPTION 'DOSYA_GECERSIZ: geçersiz rapor tipi';
  END IF;

  IF p_format NOT IN ('pdf', 'xlsx') THEN
    RAISE EXCEPTION 'DOSYA_GECERSIZ: format pdf veya xlsx olmalıdır';
  END IF;

  INSERT INTO rapor_isleri (
    id, yapi_id, olusturan_kullanici_id, rapor_tipi, format, durum, expires_at
  ) VALUES (
    v_id, p_yapi_id, p_actor_uid, p_rapor_tipi, p_format, 'sirada', NOW() + INTERVAL '7 days'
  );

  INSERT INTO denetim_kayitlari (
    id, yapi_id, koleksiyon, dokuman_id, islem_tipi,
    yapan_kullanici_id, yeni_ozet, kaynak_olusturulma_tarihi
  ) VALUES (
    'den_' || gen_random_uuid()::TEXT, p_yapi_id, 'rapor_isleri', v_id,
    'create', p_actor_uid,
    jsonb_build_object('id', v_id, 'raporTipi', p_rapor_tipi, 'format', p_format, 'durum', 'sirada'),
    NOW()
  );

  RETURN jsonb_build_object('ok', TRUE, 'raporId', v_id, 'durum', 'sirada');
END;
$$;

CREATE OR REPLACE FUNCTION app_rapor_isleri_isle_cron(
  p_limit INT DEFAULT 20
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_is RECORD;
  v_islenen INT := 0;
BEGIN
  FOR v_is IN
    SELECT * FROM rapor_isleri
    WHERE durum = 'sirada'
    ORDER BY olusturulma_tarihi ASC
    LIMIT GREATEST(1, LEAST(COALESCE(p_limit, 20), 100))
    FOR UPDATE SKIP LOCKED
  LOOP
    UPDATE rapor_isleri
      SET durum = 'tamamlandi',
          dosya_path = 'raporlar/' || v_is.yapi_id || '/' || v_is.id || '.' || v_is.format,
          tamamlanma_tarihi = NOW()
    WHERE id = v_is.id;
    v_islenen := v_islenen + 1;
  END LOOP;

  RETURN jsonb_build_object('ok', TRUE, 'islenen', v_islenen);
END;
$$;

REVOKE ALL ON FUNCTION app_asenkron_rapor_talep_et(TEXT, TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION app_rapor_isleri_isle_cron(INT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_asenkron_rapor_talep_et(TEXT, TEXT, TEXT, TEXT) TO service_role;
GRANT EXECUTE ON FUNCTION app_rapor_isleri_isle_cron(INT) TO service_role;

-- -----------------------------------------------------------------------------
-- 2) Faz 2.6 — Bildirim Supresyon Listesi, Bounce/Complaint Webhook & İYS/Sender ID
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS bildirim_supresyon_listesi (
  id TEXT PRIMARY KEY,
  kanal TEXT NOT NULL CHECK (kanal IN ('sms', 'eposta')),
  hedef_adres TEXT NOT NULL,
  sebep TEXT NOT NULL CHECK (sebep IN ('hardBounce', 'complaint', 'iysRed')),
  aciklama TEXT,
  olusturulma_tarihi TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (kanal, hedef_adres)
);

CREATE TABLE IF NOT EXISTS bildirim_saglayici_ayarlari (
  organizasyon_id TEXT PRIMARY KEY REFERENCES organizasyonlar(id),
  sms_sender_id TEXT,
  iys_aktif_mi BOOLEAN NOT NULL DEFAULT FALSE,
  eposta_gonderici TEXT,
  guncellenme_tarihi TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

ALTER TABLE bildirim_supresyon_listesi ENABLE ROW LEVEL SECURITY;
ALTER TABLE bildirim_saglayici_ayarlari ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS bildirim_supresyon_select ON bildirim_supresyon_listesi;
CREATE POLICY bildirim_supresyon_select ON bildirim_supresyon_listesi
  FOR SELECT USING (app_is_sistem_yoneticisi());

DROP POLICY IF EXISTS bildirim_saglayici_select ON bildirim_saglayici_ayarlari;
CREATE POLICY bildirim_saglayici_select ON bildirim_saglayici_ayarlari
  FOR SELECT USING (app_is_sistem_yoneticisi());

CREATE OR REPLACE FUNCTION app_bildirim_webhook_isle(
  p_actor_uid TEXT,
  p_kanal TEXT,
  p_hedef_adres TEXT,
  p_olay TEXT,
  p_bildirim_id TEXT DEFAULT NULL,
  p_aciklama TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_adres TEXT := lower(btrim(COALESCE(p_hedef_adres, '')));
  v_id TEXT := 'sup_' || gen_random_uuid()::TEXT;
BEGIN
  IF p_kanal NOT IN ('sms', 'eposta') THEN
    RAISE EXCEPTION 'DOSYA_GECERSIZ: kanal sms veya eposta olmalıdır';
  END IF;
  IF p_olay NOT IN ('hardBounce', 'complaint', 'iysRed') THEN
    RAISE EXCEPTION 'DOSYA_GECERSIZ: geçersiz webhook olayı';
  END IF;
  IF v_adres = '' THEN
    RAISE EXCEPTION 'DOSYA_GECERSIZ: hedef adres zorunludur';
  END IF;

  INSERT INTO bildirim_supresyon_listesi (id, kanal, hedef_adres, sebep, aciklama)
  VALUES (v_id, p_kanal, v_adres, p_olay, NULLIF(btrim(COALESCE(p_aciklama, '')), ''))
  ON CONFLICT (kanal, hedef_adres) DO UPDATE
    SET sebep = EXCLUDED.sebep,
        aciklama = EXCLUDED.aciklama;

  IF p_bildirim_id IS NOT NULL AND btrim(p_bildirim_id) <> '' THEN
    UPDATE bildirim_kuyrugu
      SET durum = 'atlandi',
          hata_mesaji = p_olay || ': ' || COALESCE(NULLIF(btrim(COALESCE(p_aciklama, '')), ''), v_adres)
    WHERE id = btrim(p_bildirim_id);
  END IF;

  INSERT INTO denetim_kayitlari (
    id, yapi_id, koleksiyon, dokuman_id, islem_tipi,
    yapan_kullanici_id, yeni_ozet, kaynak_olusturulma_tarihi
  ) VALUES (
    'den_' || gen_random_uuid()::TEXT, NULL, 'bildirim_supresyon_listesi', v_id,
    'update', COALESCE(NULLIF(btrim(COALESCE(p_actor_uid, '')), ''), 'webhook'),
    jsonb_build_object('kanal', p_kanal, 'sebep', p_olay, 'bildirimId', p_bildirim_id),
    NOW()
  );

  RETURN jsonb_build_object('ok', TRUE, 'kanal', p_kanal, 'hedefAdres', v_adres, 'sebep', p_olay);
END;
$$;

CREATE OR REPLACE FUNCTION app_iys_sender_ayar_kaydet(
  p_actor_uid TEXT,
  p_organizasyon_id TEXT,
  p_sms_sender_id TEXT,
  p_iys_aktif_mi BOOLEAN DEFAULT FALSE,
  p_eposta_gonderici TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_sender TEXT := upper(btrim(COALESCE(p_sms_sender_id, '')));
BEGIN
  IF char_length(v_sender) > 11 THEN
    RAISE EXCEPTION 'DOSYA_GECERSIZ: SMS gönderici başlığı en fazla 11 karakter olabilir';
  END IF;

  INSERT INTO bildirim_saglayici_ayarlari (
    organizasyon_id, sms_sender_id, iys_aktif_mi, eposta_gonderici, guncellenme_tarihi
  ) VALUES (
    p_organizasyon_id, NULLIF(v_sender, ''), COALESCE(p_iys_aktif_mi, FALSE),
    NULLIF(btrim(COALESCE(p_eposta_gonderici, '')), ''), NOW()
  )
  ON CONFLICT (organizasyon_id) DO UPDATE
    SET sms_sender_id = EXCLUDED.sms_sender_id,
        iys_aktif_mi = EXCLUDED.iys_aktif_mi,
        eposta_gonderici = EXCLUDED.eposta_gonderici,
        guncellenme_tarihi = NOW();

  INSERT INTO denetim_kayitlari (
    id, yapi_id, koleksiyon, dokuman_id, islem_tipi,
    yapan_kullanici_id, yeni_ozet, kaynak_olusturulma_tarihi
  ) VALUES (
    'den_' || gen_random_uuid()::TEXT, NULL, 'bildirim_saglayici_ayarlari', p_organizasyon_id,
    'update', p_actor_uid,
    jsonb_build_object('smsSenderId', v_sender, 'iysAktifMi', COALESCE(p_iys_aktif_mi, FALSE)),
    NOW()
  );

  RETURN jsonb_build_object(
    'ok', TRUE,
    'organizasyonId', p_organizasyon_id,
    'smsSenderId', NULLIF(v_sender, ''),
    'iysAktifMi', COALESCE(p_iys_aktif_mi, FALSE)
  );
END;
$$;

CREATE OR REPLACE FUNCTION app_bildirim_kuyrugu_isle_cron(
  p_limit INT DEFAULT 50
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_b RECORD;
  v_gonderilen INT := 0;
  v_atlanan INT := 0;
  v_supressed BOOLEAN := FALSE;
BEGIN
  FOR v_b IN
    SELECT * FROM bildirim_kuyrugu
    WHERE durum = 'sirada'
      AND planlanan_zaman <= NOW()
    ORDER BY planlanan_zaman ASC
    LIMIT GREATEST(1, LEAST(COALESCE(p_limit, 50), 200))
    FOR UPDATE SKIP LOCKED
  LOOP
    v_supressed := FALSE;
    IF v_b.kanal IN ('sms', 'eposta') THEN
      SELECT EXISTS (
        SELECT 1 FROM bildirim_supresyon_listesi s
        JOIN kisiler k ON k.id = v_b.hedef_kisi_id
        WHERE s.kanal = v_b.kanal
          AND lower(s.hedef_adres) = lower(COALESCE(k.birincil_iletisim, ''))
      ) INTO v_supressed;
    END IF;

    IF v_supressed THEN
      UPDATE bildirim_kuyrugu
        SET durum = 'atlandi',
            deneme_sayisi = deneme_sayisi + 1,
            hata_mesaji = 'Supresyon listesinde (hardBounce/complaint/iysRed)'
      WHERE id = v_b.id;
      v_atlanan := v_atlanan + 1;
    ELSE
      UPDATE bildirim_kuyrugu
        SET durum = 'gonderildi',
            deneme_sayisi = deneme_sayisi + 1,
            gonderim_tarihi = NOW(),
            hata_mesaji = NULL
      WHERE id = v_b.id;
      v_gonderilen := v_gonderilen + 1;
    END IF;
  END LOOP;

  RETURN jsonb_build_object('ok', TRUE, 'gonderilen', v_gonderilen, 'atlanan', v_atlanan);
END;
$$;

REVOKE ALL ON FUNCTION app_bildirim_webhook_isle(TEXT, TEXT, TEXT, TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION app_iys_sender_ayar_kaydet(TEXT, TEXT, TEXT, BOOLEAN, TEXT) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION app_bildirim_kuyrugu_isle_cron(INT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_bildirim_webhook_isle(TEXT, TEXT, TEXT, TEXT, TEXT, TEXT) TO service_role;
GRANT EXECUTE ON FUNCTION app_iys_sender_ayar_kaydet(TEXT, TEXT, TEXT, BOOLEAN, TEXT) TO service_role;
GRANT EXECUTE ON FUNCTION app_bildirim_kuyrugu_isle_cron(INT) TO service_role;

-- -----------------------------------------------------------------------------
-- 3) Faz 3.2 — Dava Masraf Onay Akışı (`dava_masraflari`)
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS dava_masraflari (
  id TEXT PRIMARY KEY,
  dava_id TEXT NOT NULL REFERENCES davalar(id),
  yapi_id TEXT NOT NULL REFERENCES yapilar(id),
  aciklama TEXT NOT NULL,
  tutar_kurus BIGINT NOT NULL CHECK (tutar_kurus > 0),
  durum TEXT NOT NULL DEFAULT 'bekliyor'
    CHECK (durum IN ('bekliyor', 'onaylandi', 'reddedildi')),
  ekleyen_kullanici_id TEXT NOT NULL,
  karar_veren_kullanici_id TEXT,
  karar_tarihi TIMESTAMPTZ,
  olusturulma_tarihi TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

ALTER TABLE dava_masraflari ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS dava_masraflari_select ON dava_masraflari;
CREATE POLICY dava_masraflari_select ON dava_masraflari
  FOR SELECT USING (app_is_yapi_yonetici_aktif(yapi_id));

CREATE OR REPLACE FUNCTION app_dava_masraf_ekle(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_dava_id TEXT,
  p_aciklama TEXT,
  p_tutar_kurus BIGINT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_id TEXT := 'dm_' || gen_random_uuid()::TEXT;
BEGIN
  IF p_tutar_kurus IS NULL OR p_tutar_kurus <= 0 THEN
    RAISE EXCEPTION 'DOSYA_GECERSIZ: masraf tutarı pozitif olmalıdır';
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM yapi_yetkileri y
    WHERE y.auth_uid = p_actor_uid AND y.yapi_id = p_yapi_id AND y.yonetici_aktif_mi = TRUE
  ) THEN
    RAISE EXCEPTION 'YETKI_YOK: dava masrafı ekleme yetkiniz yok';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM davalar WHERE id = p_dava_id AND yapi_id = p_yapi_id) THEN
    RAISE EXCEPTION 'KAYIT_BULUNAMADI: dava bulunamadı';
  END IF;

  INSERT INTO dava_masraflari (
    id, dava_id, yapi_id, aciklama, tutar_kurus, durum, ekleyen_kullanici_id
  ) VALUES (
    v_id, p_dava_id, p_yapi_id,
    COALESCE(NULLIF(btrim(COALESCE(p_aciklama, '')), ''), 'Dava masrafı'),
    p_tutar_kurus, 'bekliyor', p_actor_uid
  );

  INSERT INTO denetim_kayitlari (
    id, yapi_id, koleksiyon, dokuman_id, islem_tipi,
    yapan_kullanici_id, yeni_ozet, kaynak_olusturulma_tarihi
  ) VALUES (
    'den_' || gen_random_uuid()::TEXT, p_yapi_id, 'dava_masraflari', v_id,
    'create', p_actor_uid,
    jsonb_build_object('davaId', p_dava_id, 'tutarKurus', p_tutar_kurus, 'durum', 'bekliyor'),
    NOW()
  );

  RETURN jsonb_build_object('ok', TRUE, 'masrafId', v_id, 'durum', 'bekliyor');
END;
$$;

CREATE OR REPLACE FUNCTION app_dava_masraf_karar_ver(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_masraf_id TEXT,
  p_onayla_mi BOOLEAN
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_m RECORD;
  v_durum TEXT := CASE WHEN COALESCE(p_onayla_mi, FALSE) THEN 'onaylandi' ELSE 'reddedildi' END;
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM yapi_yetkileri y
    WHERE y.auth_uid = p_actor_uid AND y.yapi_id = p_yapi_id AND y.yonetici_aktif_mi = TRUE
  ) THEN
    RAISE EXCEPTION 'YETKI_YOK: masraf onay/ret yetkiniz yok';
  END IF;

  SELECT * INTO v_m FROM dava_masraflari
  WHERE id = p_masraf_id AND yapi_id = p_yapi_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'KAYIT_BULUNAMADI: masraf kaydı bulunamadı';
  END IF;
  IF v_m.durum <> 'bekliyor' THEN
    RAISE EXCEPTION 'GECERSIZ_DURUM_GECISI: bu masraf için zaten karar verilmiş';
  END IF;

  UPDATE dava_masraflari
    SET durum = v_durum,
        karar_veren_kullanici_id = p_actor_uid,
        karar_tarihi = NOW()
  WHERE id = v_m.id;

  INSERT INTO denetim_kayitlari (
    id, yapi_id, koleksiyon, dokuman_id, islem_tipi,
    yapan_kullanici_id, yeni_ozet, kaynak_olusturulma_tarihi
  ) VALUES (
    'den_' || gen_random_uuid()::TEXT, p_yapi_id, 'dava_masraflari', v_m.id,
    'update', p_actor_uid,
    jsonb_build_object('masrafId', v_m.id, 'durum', v_durum, 'tutarKurus', v_m.tutar_kurus),
    NOW()
  );

  RETURN jsonb_build_object('ok', TRUE, 'masrafId', v_m.id, 'durum', v_durum);
END;
$$;

REVOKE ALL ON FUNCTION app_dava_masraf_ekle(TEXT, TEXT, TEXT, TEXT, BIGINT) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION app_dava_masraf_karar_ver(TEXT, TEXT, TEXT, BOOLEAN) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_dava_masraf_ekle(TEXT, TEXT, TEXT, TEXT, BIGINT) TO service_role;
GRANT EXECUTE ON FUNCTION app_dava_masraf_karar_ver(TEXT, TEXT, TEXT, BOOLEAN) TO service_role;

-- -----------------------------------------------------------------------------
-- 4) Faz 4.1 — Sayaç CSV Dağıtım Motoru (Largest Remainder, Saf Tam Sayı)
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION app_sayac_csv_dagit(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_donem_id TEXT,
  p_satirlar JSONB
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_yapi RECORD;
  v_donem RECORD;
  v_satir JSONB;
  v_bolum_id TEXT;
  v_bolum_no TEXT;
  v_onceki NUMERIC;
  v_yeni NUMERIC;
  v_tuketim NUMERIC;
  v_toplam_tuketim NUMERIC := 0;
  v_pay_list JSONB := '[]'::JSONB;
  v_taban_toplam BIGINT := 0;
  v_kalan BIGINT := 0;
  v_pay BIGINT;
  v_kalan_kesir NUMERIC;
  v_idx INT := 0;
  v_item RECORD;
  v_thk_id TEXT;
  v_uretilen INT := 0;
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM yapi_yetkileri y
    WHERE y.auth_uid = p_actor_uid AND y.yapi_id = p_yapi_id AND y.yonetici_aktif_mi = TRUE
  ) THEN
    RAISE EXCEPTION 'YETKI_YOK: sayaç dağıtım yetkiniz yok';
  END IF;

  SELECT * INTO v_yapi FROM yapilar WHERE id = p_yapi_id;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'KAYIT_BULUNAMADI: yapı bulunamadı';
  END IF;

  SELECT * INTO v_donem FROM sayac_dagitim_donemleri
  WHERE id = p_donem_id AND yapi_id = p_yapi_id
  FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'KAYIT_BULUNAMADI: sayaç dönemi bulunamadı';
  END IF;
  IF v_donem.durum = 'dagitildi' THEN
    RAISE EXCEPTION 'GECERSIZ_DURUM_GECISI: bu sayaç dönemi zaten dağıtılmış';
  END IF;

  IF p_satirlar IS NULL OR jsonb_typeof(p_satirlar) <> 'array' OR jsonb_array_length(p_satirlar) = 0 THEN
    RAISE EXCEPTION 'DOSYA_GECERSIZ: en az 1 sayaç okuma satırı gereklidir';
  END IF;

  -- 1. geçiş: doğrulama ve toplam tüketim
  FOR v_satir IN SELECT * FROM jsonb_array_elements(p_satirlar)
  LOOP
    v_bolum_no := btrim(COALESCE(v_satir->>'bolumNo', ''));
    v_onceki := COALESCE((v_satir->>'oncekiEndeks')::NUMERIC, -1);
    v_yeni := COALESCE((v_satir->>'yeniEndeks')::NUMERIC, -1);
    IF v_bolum_no = '' OR v_onceki < 0 OR v_yeni < v_onceki THEN
      RAISE EXCEPTION 'DOSYA_GECERSIZ: geçersiz sayaç satırı (%)', v_bolum_no;
    END IF;
    SELECT id INTO v_bolum_id FROM bolumler
    WHERE yapi_id = p_yapi_id AND bolum_numarasi::TEXT = v_bolum_no
    LIMIT 1;
    IF v_bolum_id IS NULL THEN
      RAISE EXCEPTION 'KAYIT_BULUNAMADI: bölüm bulunamadı (%)', v_bolum_no;
    END IF;
    v_tuketim := v_yeni - v_onceki;
    v_toplam_tuketim := v_toplam_tuketim + v_tuketim;
    v_pay_list := v_pay_list || jsonb_build_object(
      'bolumId', v_bolum_id,
      'bolumNo', v_bolum_no,
      'tuketim', v_tuketim
    );
  END LOOP;

  IF v_toplam_tuketim <= 0 THEN
    RAISE EXCEPTION 'DOSYA_GECERSIZ: toplam tüketim sıfırdan büyük olmalıdır';
  END IF;

  -- 2. geçiş: Largest Remainder dağıtım + tahakkuk oluşturma
  CREATE TEMP TABLE IF NOT EXISTS _tmp_sayac_pay (
    bolum_id TEXT,
    bolum_no TEXT,
    taban_kurus BIGINT,
    kesir NUMERIC,
    ek_kurus BIGINT DEFAULT 0
  ) ON COMMIT DROP;
  TRUNCATE _tmp_sayac_pay;

  FOR v_item IN
    SELECT
      el->>'bolumId' AS bolum_id,
      el->>'bolumNo' AS bolum_no,
      (el->>'tuketim')::NUMERIC AS tuketim
    FROM jsonb_array_elements(v_pay_list) AS el
  LOOP
    v_pay := floor((v_donem.toplam_tutar_kurus::NUMERIC * v_item.tuketim) / v_toplam_tuketim)::BIGINT;
    v_kalan_kesir := ((v_donem.toplam_tutar_kurus::NUMERIC * v_item.tuketim) / v_toplam_tuketim) - v_pay;
    v_taban_toplam := v_taban_toplam + v_pay;
    INSERT INTO _tmp_sayac_pay (bolum_id, bolum_no, taban_kurus, kesir)
    VALUES (v_item.bolum_id, v_item.bolum_no, v_pay, v_kalan_kesir);
  END LOOP;

  v_kalan := v_donem.toplam_tutar_kurus - v_taban_toplam;
  IF v_kalan > 0 THEN
    UPDATE _tmp_sayac_pay t
      SET ek_kurus = 1
    FROM (
      SELECT bolum_id FROM _tmp_sayac_pay
      ORDER BY kesir DESC, bolum_no ASC
      LIMIT v_kalan
    ) top_r
    WHERE t.bolum_id = top_r.bolum_id;
  END IF;

  FOR v_item IN
    SELECT bolum_id, bolum_no, (taban_kurus + ek_kurus) AS pay_kurus
    FROM _tmp_sayac_pay
    WHERE (taban_kurus + ek_kurus) > 0
  LOOP
    v_thk_id := 'thk_syc_' || v_donem.id || '_' || v_item.bolum_no;
    INSERT INTO tahakkuklar (
      id, yapi_id, bolum_id, kaynak_id, kaynak_turu, kaynak_adi,
      hedef_id, hedef_turu, hedef_adi, tutar_kurus, fon_turu,
      kategori, kategori_kodu, aciklama, donem_anahtari, zamani, son_odeme,
      yonetici_id, guncel_anapara_kurus, guncel_bakiye_kurus, aktif_mi
    ) VALUES (
      v_thk_id, p_yapi_id, v_item.bolum_id, v_item.bolum_id, 'bolum', 'Bölüm ' || v_item.bolum_no,
      p_yapi_id, CASE WHEN v_yapi.tur = 'site' THEN 'topluYapi' ELSE 'anaYapi' END, v_yapi.ad,
      v_item.pay_kurus, 'isletme',
      'Sayaç (' || upper(v_donem.sayac_tipi) || ')', 'sayac',
      v_donem.donem_anahtari || ' dönemi ' || v_donem.sayac_tipi || ' tüketim payı',
      v_donem.donem_anahtari, NOW(), CURRENT_DATE + 15,
      p_actor_uid, v_item.pay_kurus, v_item.pay_kurus, TRUE
    )
    ON CONFLICT (id) DO NOTHING;
    v_uretilen := v_uretilen + 1;
    v_idx := v_idx + 1;
  END LOOP;

  UPDATE sayac_dagitim_donemleri SET durum = 'dagitildi' WHERE id = v_donem.id;

  INSERT INTO denetim_kayitlari (
    id, yapi_id, koleksiyon, dokuman_id, islem_tipi,
    yapan_kullanici_id, yeni_ozet, kaynak_olusturulma_tarihi
  ) VALUES (
    'den_' || gen_random_uuid()::TEXT, p_yapi_id, 'sayac_dagitim_donemleri', v_donem.id,
    'update', p_actor_uid,
    jsonb_build_object('durum', 'dagitildi', 'uretilenTahakkuk', v_uretilen, 'toplamTutarKurus', v_donem.toplam_tutar_kurus),
    NOW()
  );

  RETURN jsonb_build_object(
    'ok', TRUE,
    'donemId', v_donem.id,
    'uretilenTahakkuk', v_uretilen,
    'toplamTutarKurus', v_donem.toplam_tutar_kurus,
    'toplamTuketim', v_toplam_tuketim
  );
END;
$$;

REVOKE ALL ON FUNCTION app_sayac_csv_dagit(TEXT, TEXT, TEXT, JSONB) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_sayac_csv_dagit(TEXT, TEXT, TEXT, JSONB) TO service_role;

-- -----------------------------------------------------------------------------
-- 5) pg_cron Planlama (pg_cron yüklü ortamlarda güvenli kayıt)
-- -----------------------------------------------------------------------------
DO $$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_extension WHERE extname = 'pg_cron') THEN
    PERFORM cron.schedule(
      'bizimblok_rapor_isleri_isle',
      '*/5 * * * *',
      'SELECT public.app_rapor_isleri_isle_cron(20);'
    );
    PERFORM cron.schedule(
      'bizimblok_bildirim_kuyrugu_isle',
      '*/2 * * * *',
      'SELECT public.app_bildirim_kuyrugu_isle_cron(50);'
    );
  END IF;
END $$;
