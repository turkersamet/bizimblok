-- =============================================================================
-- Bizim Blok — Faz 2.2: Gece Faiz, Temerrüt & Mutabakat Motoru
-- Kaynak: docs/01-domain-finance.md, docs/08-mvp-roadmap.md
-- =============================================================================

CREATE TABLE IF NOT EXISTS mutabakat_uyarilari (
  id TEXT PRIMARY KEY,
  yapi_id TEXT REFERENCES yapilar(id),
  kontrol_tipi TEXT NOT NULL,
  detay JSONB NOT NULL DEFAULT '{}'::JSONB,
  fark_kurus BIGINT NOT NULL DEFAULT 0,
  durum TEXT NOT NULL DEFAULT 'acik' CHECK (durum IN ('acik', 'inceleniyor', 'cozuldu')),
  cozum_notu TEXT,
  olusturulma_tarihi TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  cozulme_tarihi TIMESTAMPTZ
);

ALTER TABLE mutabakat_uyarilari ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS mutabakat_uyarilari_select ON mutabakat_uyarilari;
CREATE POLICY mutabakat_uyarilari_select ON mutabakat_uyarilari
  FOR SELECT USING (
    app_is_sistem_yoneticisi()
    OR (yapi_id IS NOT NULL AND app_is_yapi_yonetici_aktif(yapi_id))
  );

-- 1) Gece Faiz Hesaplama Cron (`00:00 TRT` / `21:00 UTC`, `LIMIT 500`, `HALF_UP`)
CREATE OR REPLACE FUNCTION app_gece_faiz_hesapla_cron()
RETURNS INT
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_today DATE := (NOW() AT TIME ZONE 'Europe/Istanbul')::DATE;
  v_flag JSONB;
  v_t RECORD;
  v_gun INT;
  v_oran DOUBLE PRECISION;
  v_gunluk_faiz BIGINT;
  v_islenen INT := 0;
BEGIN
  IF NOT pg_try_advisory_lock(hashtext('gece_faiz_hesapla_cron')) THEN
    RETURN 0;
  END IF;

  BEGIN
    SELECT deger INTO v_flag FROM sistem_ayarlar WHERE anahtar = 'faz2OtomasyonAktif';
    IF COALESCE(v_flag::TEXT, 'false') <> 'true' THEN
      INSERT INTO cron_calisma_log (id, gorev_adi, calisma_tarihi, durum, islenen_adet, hata_ozeti, bitis_zamani)
      VALUES (
        'cron_' || gen_random_uuid()::TEXT, 'geceFaizHesaplaCron',
        v_today, 'tamamlandi', 0, 'faz2OtomasyonAktif=false (atlandı)', NOW()
      );
      PERFORM pg_advisory_unlock(hashtext('gece_faiz_hesapla_cron'));
      RETURN 0;
    END IF;

    FOR v_t IN
      SELECT t.id, t.yapi_id, t.guncel_anapara_kurus, t.faiz_guncel_bakiye_kurus,
             t.faiz_guncel_temerrut_bakiye_kurus, t.son_odeme, t.faiz_zamani,
             COALESCE(b.faiz_orani, 5.0) AS aylik_oran
      FROM tahakkuklar t
      LEFT JOIN butceler b ON b.yapi_id = t.yapi_id
      WHERE t.aktif_mi = TRUE
        AND t.ters_kayit_mi = FALSE
        AND t.faiz_durduruldu_mu = FALSE
        AND t.son_odeme IS NOT NULL
        AND t.son_odeme < v_today
        AND (t.faiz_zamani IS NULL OR t.faiz_zamani < v_today)
      ORDER BY t.son_odeme ASC
      LIMIT 500
      FOR UPDATE OF t SKIP LOCKED
    LOOP
      v_gun := GREATEST(0, v_today - COALESCE(v_t.faiz_zamani, v_t.son_odeme));
      v_oran := GREATEST(0.0, LEAST(20.0, v_t.aylik_oran));
      IF v_gun > 0 AND v_t.guncel_anapara_kurus > 0 THEN
        -- HALF_UP günlük basit faiz: anapara * (aylık_oran / 100) * (gun / 30)
        v_gunluk_faiz := FLOOR(
          ((v_t.guncel_anapara_kurus::NUMERIC * (v_oran::NUMERIC / 100.0) * v_gun::NUMERIC) / 30.0) + 0.5
        )::BIGINT;

        UPDATE tahakkuklar
          SET faiz_guncel_bakiye_kurus = v_t.faiz_guncel_bakiye_kurus + v_gunluk_faiz,
              guncel_bakiye_kurus = v_t.guncel_anapara_kurus
                + (v_t.faiz_guncel_bakiye_kurus + v_gunluk_faiz)
                + v_t.faiz_guncel_temerrut_bakiye_kurus,
              faiz_zamani = v_today,
              gecikmeye_dustu_mu = TRUE
        WHERE id = v_t.id;

        v_islenen := v_islenen + 1;
      END IF;
    END LOOP;

    INSERT INTO cron_calisma_log (id, gorev_adi, calisma_tarihi, durum, islenen_adet, bitis_zamani)
    VALUES (
      'cron_' || gen_random_uuid()::TEXT, 'geceFaizHesaplaCron',
      v_today, 'tamamlandi', v_islenen, NOW()
    );
  EXCEPTION WHEN OTHERS THEN
    PERFORM pg_advisory_unlock(hashtext('gece_faiz_hesapla_cron'));
    RAISE;
  END;

  PERFORM pg_advisory_unlock(hashtext('gece_faiz_hesapla_cron'));
  RETURN v_islenen;
END;
$$;

-- 2) Finansal Mutabakat Kontrol Cron (`00:45 TRT` / `21:45 UTC`)
CREATE OR REPLACE FUNCTION app_finansal_mutabakat_kontrol_cron()
RETURNS INT
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_today DATE := (NOW() AT TIME ZONE 'Europe/Istanbul')::DATE;
  v_uyari_sayisi INT := 0;
  v_r RECORD;
BEGIN
  IF NOT pg_try_advisory_lock(hashtext('finansal_mutabakat_kontrol_cron')) THEN
    RETURN 0;
  END IF;

  BEGIN
    -- Değişmez 1: tahakkuk bakiye toplamı
    FOR v_r IN
      SELECT id, yapi_id,
             (guncel_bakiye_kurus - (guncel_anapara_kurus + faiz_guncel_bakiye_kurus + faiz_guncel_temerrut_bakiye_kurus)) AS fark
      FROM tahakkuklar
      WHERE guncel_bakiye_kurus <> (guncel_anapara_kurus + faiz_guncel_bakiye_kurus + faiz_guncel_temerrut_bakiye_kurus)
      LIMIT 100
    LOOP
      INSERT INTO mutabakat_uyarilari (id, yapi_id, kontrol_tipi, detay, fark_kurus)
      VALUES (
        'mut_' || gen_random_uuid()::TEXT, v_r.yapi_id,
        'tahakkuk_bakiye_degismezi',
        jsonb_build_object('tahakkukId', v_r.id),
        v_r.fark
      );
      v_uyari_sayisi := v_uyari_sayisi + 1;
    END LOOP;

    -- Değişmez 2: banka/nakit cüzdan bakiyesi negatif olamaz
    FOR v_r IN
      SELECT id, yapi_id, guncel_bakiye_kurus
      FROM cuzdanlar
      WHERE tip IN ('banka', 'nakit') AND guncel_bakiye_kurus < 0
      LIMIT 100
    LOOP
      INSERT INTO mutabakat_uyarilari (id, yapi_id, kontrol_tipi, detay, fark_kurus)
      VALUES (
        'mut_' || gen_random_uuid()::TEXT, v_r.yapi_id,
        'negatif_kasa_bakiyesi',
        jsonb_build_object('cuzdanId', v_r.id),
        v_r.guncel_bakiye_kurus
      );
      v_uyari_sayisi := v_uyari_sayisi + 1;
    END LOOP;

    INSERT INTO cron_calisma_log (id, gorev_adi, calisma_tarihi, durum, islenen_adet, bitis_zamani)
    VALUES (
      'cron_' || gen_random_uuid()::TEXT, 'finansalMutabakatKontrolCron',
      v_today, 'tamamlandi', v_uyari_sayisi, NOW()
    );
  EXCEPTION WHEN OTHERS THEN
    PERFORM pg_advisory_unlock(hashtext('finansal_mutabakat_kontrol_cron'));
    RAISE;
  END;

  PERFORM pg_advisory_unlock(hashtext('finansal_mutabakat_kontrol_cron'));
  RETURN v_uyari_sayisi;
END;
$$;

DO $$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_extension WHERE extname = 'pg_cron') THEN
    PERFORM cron.schedule('gece-faiz-hesapla', '0 21 * * *', 'SELECT app_gece_faiz_hesapla_cron();');
    PERFORM cron.schedule('finansal-mutabakat-kontrol', '45 21 * * *', 'SELECT app_finansal_mutabakat_kontrol_cron();');
  END IF;
EXCEPTION WHEN OTHERS THEN
  NULL;
END $$;

REVOKE ALL ON FUNCTION app_gece_faiz_hesapla_cron() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION app_finansal_mutabakat_kontrol_cron() FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_gece_faiz_hesapla_cron() TO service_role;
GRANT EXECUTE ON FUNCTION app_finansal_mutabakat_kontrol_cron() TO service_role;
