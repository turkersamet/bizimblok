-- =============================================================================
-- Bizim Blok — Faz 2.1 (Tamamlama): Periyodik Üretim Motoru & Kalan Cron'lar
-- - app_periyodik_ek_uret (tekil dönem + şablon manuel üretim)
-- - app_periyodik_tahakkuk_uret_cron (01:30 TRT / 22:30 UTC)
-- - app_rapor_dosya_temizle_cron (03:30 TRT / 00:30 UTC)
-- - app_retention_temizle_cron (Pazar 04:00 TRT / 01:00 UTC)
-- =============================================================================

-- 1) Tek şablon + dönem için idempotent tahakkuk üretici (`periyodik_uretim_log` UNIQUE korumalı)
CREATE OR REPLACE FUNCTION app_periyodik_ek_uret(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_sablon_id TEXT,
  p_donem_anahtari TEXT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_s RECORD;
  v_bolum RECORD;
  v_bolum_sayisi INT := 0;
  v_pay BIGINT := 0;
  v_kalan BIGINT := 0;
  v_idx INT := 0;
  v_tutar BIGINT;
  v_son_odeme DATE;
  v_yapi_adi TEXT;
  v_uretilen INT := 0;
  v_tahakkuk_id TEXT;
BEGIN
  IF p_donem_anahtari !~ '^\d{4}-(0[1-9]|1[0-2])$' THEN
    RAISE EXCEPTION 'DOSYA_GECERSIZ: dönem YYYY-AA biçiminde olmalıdır';
  END IF;

  IF p_actor_uid <> 'SYSTEM_CRON' AND NOT EXISTS (
    SELECT 1 FROM yapi_yetkileri y
    WHERE y.auth_uid = p_actor_uid AND y.yapi_id = p_yapi_id AND y.yonetici_aktif_mi = TRUE
  ) THEN
    RAISE EXCEPTION 'YETKI_YOK: periyodik tahakkuk üretme yetkiniz yok';
  END IF;

  SELECT * INTO v_s
  FROM periyodik_tahakkuk_sablonlari
  WHERE id = p_sablon_id AND yapi_id = p_yapi_id AND aktif_mi = TRUE
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'KAYIT_BULUNAMADI: aktif şablon bulunamadı';
  END IF;

  -- Idempotency: aynı şablon + dönem için ikinci kez üretme
  IF EXISTS (
    SELECT 1 FROM periyodik_uretim_log
    WHERE sablon_id = v_s.id AND donem_anahtari = p_donem_anahtari
  ) THEN
    RETURN jsonb_build_object(
      'ok', TRUE,
      'zatenUretildi', TRUE,
      'sablonId', v_s.id,
      'donemAnahtari', p_donem_anahtari,
      'uretilenAdet', 0
    );
  END IF;

  SELECT ad INTO v_yapi_adi FROM yapilar WHERE id = p_yapi_id;
  v_son_odeme := (to_date(p_donem_anahtari || '-01', 'YYYY-MM-DD')
    + (LEAST(v_s.tetikleme_gunu, 28) - 1)
    + v_s.son_odeme_musadesi)::DATE;

  IF v_s.tip = 'gelir' AND v_s.sabit_toplam_tutar_kurus IS NOT NULL THEN
    SELECT COUNT(*)::INT INTO v_bolum_sayisi
    FROM bolumler
    WHERE yapi_id = p_yapi_id
      AND silinme_tarihi IS NULL
      AND NOT (id = ANY(COALESCE(v_s.haric_bolum_idleri, '{}'::TEXT[])));

    IF v_bolum_sayisi > 0 THEN
      -- Largest Remainder eşit dağıtım: ilk v_kalan bölüme +1 kuruş
      v_pay := v_s.sabit_toplam_tutar_kurus / v_bolum_sayisi;
      v_kalan := v_s.sabit_toplam_tutar_kurus % v_bolum_sayisi;

      FOR v_bolum IN
        SELECT id, bolum_numarasi, kapi_numarasi, iletisim_kisisi_id
        FROM bolumler
        WHERE yapi_id = p_yapi_id
          AND silinme_tarihi IS NULL
          AND NOT (id = ANY(COALESCE(v_s.haric_bolum_idleri, '{}'::TEXT[])))
        ORDER BY bolum_numarasi ASC
      LOOP
        v_idx := v_idx + 1;
        v_tutar := v_pay + CASE WHEN v_idx <= v_kalan THEN 1 ELSE 0 END;
        v_tahakkuk_id := 'tah_' || gen_random_uuid()::TEXT;

        INSERT INTO tahakkuklar (
          id, yapi_id, bolum_id, kaynak_id, kaynak_turu, kaynak_adi,
          hedef_id, hedef_turu, hedef_adi, tutar_kurus,
          guncel_anapara_kurus, guncel_bakiye_kurus,
          kategori, kategori_kodu, aciklama, fon_turu,
          zamani, son_odeme, aktif_mi,
          sorumlu_kisi_id, sorumluluk_tipi, arama_anahtarlari
        ) VALUES (
          v_tahakkuk_id, p_yapi_id, v_bolum.id,
          p_yapi_id, 'anaYapi', COALESCE(v_yapi_adi, 'Yapı'),
          v_bolum.id, 'bolum', 'Daire ' || COALESCE(NULLIF(v_bolum.kapi_numarasi, ''), v_bolum.bolum_numarasi::TEXT),
          v_tutar, v_tutar, v_tutar,
          v_s.kategori, v_s.kategori_kodu,
          v_s.aciklama_sablonu || ' (' || p_donem_anahtari || ')',
          v_s.fon_turu,
          to_date(p_donem_anahtari || '-01', 'YYYY-MM-DD')::TIMESTAMPTZ,
          v_son_odeme, TRUE,
          v_bolum.iletisim_kisisi_id,
          COALESCE(v_s.varsayilan_sorumluluk_tipi, 'malik'),
          ARRAY[app_turkce_ara_normalize(v_s.aciklama_sablonu || ' ' || p_donem_anahtari)]
        );
        v_uretilen := v_uretilen + 1;
      END LOOP;
    END IF;
  END IF;

  INSERT INTO periyodik_uretim_log (id, sablon_id, yapi_id, donem_anahtari, uretilen_adet)
  VALUES ('pul_' || gen_random_uuid()::TEXT, v_s.id, p_yapi_id, p_donem_anahtari, v_uretilen);

  UPDATE periyodik_tahakkuk_sablonlari
    SET son_uretilen_donem = p_donem_anahtari,
        guncellenme_tarihi = NOW()
  WHERE id = v_s.id;

  RETURN jsonb_build_object(
    'ok', TRUE,
    'zatenUretildi', FALSE,
    'sablonId', v_s.id,
    'donemAnahtari', p_donem_anahtari,
    'uretilenAdet', v_uretilen
  );
END;
$$;

-- 2) Günlük otomatik periyodik tahakkuk üretim cron'u (`01:30 TRT` / `22:30 UTC`)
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
  v_res JSONB;
  v_toplam INT := 0;
BEGIN
  FOR v_s IN
    SELECT id, yapi_id
    FROM periyodik_tahakkuk_sablonlari
    WHERE aktif_mi = TRUE
      AND baslangic_donemi <= v_donem
      AND (bitis_donemi IS NULL OR bitis_donemi >= v_donem)
      AND tetikleme_gunu = v_gun
      AND periyot = 'aylik'
  LOOP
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

-- 3) Rapor dosya temizleme cron'u (`03:30 TRT` / `00:30 UTC`)
CREATE OR REPLACE FUNCTION app_rapor_dosya_temizle_cron()
RETURNS INT
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_deleted INT := 0;
BEGIN
  IF EXISTS (
    SELECT 1 FROM information_schema.tables
    WHERE table_schema = 'public' AND table_name = 'rapor_isleri'
  ) THEN
    DELETE FROM rapor_isleri
    WHERE durum IN ('tamamlandi', 'basarisiz')
      AND olusturulma_tarihi < NOW() - INTERVAL '30 days';
    GET DIAGNOSTICS v_deleted = ROW_COUNT;
  END IF;

  INSERT INTO cron_calisma_log (id, gorev_adi, calisma_tarihi, durum, islenen_adet, bitis_zamani)
  VALUES (
    'cron_' || gen_random_uuid()::TEXT, 'raporDosyaTemizleCron',
    (NOW() AT TIME ZONE 'Europe/Istanbul')::DATE, 'tamamlandi', v_deleted, NOW()
  );
  RETURN v_deleted;
END;
$$;

-- 4) Haftalık retention temizleme cron'u (`Pazar 04:00 TRT` / `Pazar 01:00 UTC`)
CREATE OR REPLACE FUNCTION app_retention_temizle_cron()
RETURNS INT
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_deleted INT := 0;
BEGIN
  DELETE FROM cron_calisma_log WHERE baslangic_zamani < NOW() - INTERVAL '90 days';
  GET DIAGNOSTICS v_deleted = ROW_COUNT;

  INSERT INTO cron_calisma_log (id, gorev_adi, calisma_tarihi, durum, islenen_adet, bitis_zamani)
  VALUES (
    'cron_' || gen_random_uuid()::TEXT, 'retentionTemizleCron',
    (NOW() AT TIME ZONE 'Europe/Istanbul')::DATE, 'tamamlandi', v_deleted, NOW()
  );
  RETURN v_deleted;
END;
$$;

DO $$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_extension WHERE extname = 'pg_cron') THEN
    PERFORM cron.schedule('periyodik-tahakkuk-uret', '30 22 * * *', 'SELECT app_periyodik_tahakkuk_uret_cron();');
    PERFORM cron.schedule('rapor-dosya-temizle', '30 0 * * *', 'SELECT app_rapor_dosya_temizle_cron();');
    PERFORM cron.schedule('retention-temizle', '0 1 * * 0', 'SELECT app_retention_temizle_cron();');
  END IF;
EXCEPTION WHEN OTHERS THEN
  NULL;
END $$;

REVOKE ALL ON FUNCTION app_periyodik_ek_uret(TEXT, TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION app_periyodik_tahakkuk_uret_cron() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION app_rapor_dosya_temizle_cron() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION app_retention_temizle_cron() FROM PUBLIC, anon, authenticated;

GRANT EXECUTE ON FUNCTION app_periyodik_ek_uret(TEXT, TEXT, TEXT, TEXT) TO service_role;
GRANT EXECUTE ON FUNCTION app_periyodik_tahakkuk_uret_cron() TO service_role;
GRANT EXECUTE ON FUNCTION app_rapor_dosya_temizle_cron() TO service_role;
GRANT EXECUTE ON FUNCTION app_retention_temizle_cron() TO service_role;
