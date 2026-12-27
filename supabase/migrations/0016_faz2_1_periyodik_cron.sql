-- =============================================================================
-- Bizim Blok — Faz 2.1: Periyodik Tahakkuk Motoru & Temel `pg_cron`
-- Kaynak: docs/08-mvp-roadmap.md, docs/05-api-contracts.md
-- =============================================================================

CREATE TABLE IF NOT EXISTS periyodik_uretim_log (
  id TEXT PRIMARY KEY,
  sablon_id TEXT NOT NULL REFERENCES periyodik_tahakkuk_sablonlari(id),
  yapi_id TEXT NOT NULL REFERENCES yapilar(id),
  donem_anahtari TEXT NOT NULL,
  uretilen_adet INT NOT NULL DEFAULT 0,
  olusturulma_tarihi TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (sablon_id, donem_anahtari)
);

ALTER TABLE periyodik_uretim_log ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS periyodik_uretim_log_deny_all ON periyodik_uretim_log;
CREATE POLICY periyodik_uretim_log_deny_all ON periyodik_uretim_log FOR ALL USING (FALSE);

-- 1) Periyodik Şablon Kaydetme RPC
CREATE OR REPLACE FUNCTION app_periyodik_sablon_kaydet(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_tip TEXT,
  p_kategori TEXT,
  p_kategori_kodu TEXT,
  p_aciklama_sablonu TEXT,
  p_periyot TEXT,
  p_baslangic_donemi TEXT,
  p_tetikleme_gunu INT,
  p_sabit_toplam_tutar_kurus BIGINT,
  p_fon_turu TEXT DEFAULT 'isletme',
  p_dagitim_modeli TEXT DEFAULT 'esit',
  p_sorumluluk_tipi TEXT DEFAULT 'malik',
  p_son_odeme_musadesi INT DEFAULT 5,
  p_aktif_mi BOOLEAN DEFAULT TRUE
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_id TEXT := 'ps_' || gen_random_uuid()::TEXT;
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM yapi_yetkileri y
    WHERE y.auth_uid = p_actor_uid AND y.yapi_id = p_yapi_id AND y.yonetici_aktif_mi = TRUE
  ) THEN
    RAISE EXCEPTION 'YETKI_YOK: periyodik şablon ekleme yetkiniz yok';
  END IF;

  INSERT INTO periyodik_tahakkuk_sablonlari (
    id, yapi_id, yonetici_id, tip, fon_turu, kategori, kategori_kodu,
    aciklama_sablonu, periyot, baslangic_donemi, tetikleme_gunu,
    son_odeme_musadesi, dagitim_modeli, varsayilan_sorumluluk_tipi,
    sabit_toplam_tutar_kurus, aktif_mi
  ) VALUES (
    v_id, p_yapi_id, p_actor_uid, p_tip, p_fon_turu, btrim(p_kategori), btrim(p_kategori_kodu),
    btrim(p_aciklama_sablonu), p_periyot, p_baslangic_donemi, p_tetikleme_gunu,
    p_son_odeme_musadesi,
    CASE WHEN p_tip = 'gelir' THEN p_dagitim_modeli ELSE NULL END,
    CASE WHEN p_tip = 'gelir' THEN p_sorumluluk_tipi ELSE NULL END,
    p_sabit_toplam_tutar_kurus, COALESCE(p_aktif_mi, TRUE)
  );

  INSERT INTO denetim_kayitlari (
    id, yapi_id, koleksiyon, dokuman_id, islem_tipi, yapan_kullanici_id, yeni_ozet, kaynak_olusturulma_tarihi
  ) VALUES (
    'den_' || gen_random_uuid()::TEXT, p_yapi_id, 'periyodik_tahakkuk_sablonlari', v_id,
    'create', p_actor_uid,
    mask_sensitive_fields(jsonb_build_object(
      'id', v_id, 'yapiId', p_yapi_id, 'tip', p_tip,
      'periyot', p_periyot, 'tutarKurus', p_sabit_toplam_tutar_kurus
    )),
    NOW()
  );

  RETURN jsonb_build_object('ok', TRUE, 'sablonId', v_id);
END;
$$;

-- 2) Temel bakım cron fonksiyonları (`cron_calisma_log` izli)
CREATE OR REPLACE FUNCTION app_idempotency_keys_temizle_cron()
RETURNS INT
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_deleted INT := 0;
BEGIN
  DELETE FROM idempotency_keys WHERE expires_at < NOW();
  GET DIAGNOSTICS v_deleted = ROW_COUNT;

  INSERT INTO cron_calisma_log (id, gorev_adi, calisma_tarihi, durum, islenen_adet, bitis_zamani)
  VALUES (
    'cron_' || gen_random_uuid()::TEXT,
    'idempotencyKeysTemizleCron',
    (NOW() AT TIME ZONE 'Europe/Istanbul')::DATE,
    'tamamlandi',
    v_deleted,
    NOW()
  );
  RETURN v_deleted;
END;
$$;

CREATE OR REPLACE FUNCTION app_davet_sure_dolum_cron()
RETURNS INT
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_updated INT := 0;
BEGIN
  UPDATE kisi_davetler
    SET durum = 'zamaniDoldu'
  WHERE durum = 'bekliyor' AND gecerlilik_bitisi < NOW();
  GET DIAGNOSTICS v_updated = ROW_COUNT;

  INSERT INTO cron_calisma_log (id, gorev_adi, calisma_tarihi, durum, islenen_adet, bitis_zamani)
  VALUES (
    'cron_' || gen_random_uuid()::TEXT,
    'davetSureDolumCron',
    (NOW() AT TIME ZONE 'Europe/Istanbul')::DATE,
    'tamamlandi',
    v_updated,
    NOW()
  );
  RETURN v_updated;
END;
$$;

-- `pg_cron` etkinse günlük bakım görevlerini zamanla (UTC+3 TRT karşılığı).
DO $$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_extension WHERE extname = 'pg_cron') THEN
    PERFORM cron.schedule('idempotency-keys-temizle', '0 0 * * *', 'SELECT app_idempotency_keys_temizle_cron();');
    PERFORM cron.schedule('davet-sure-dolum', '0 * * * *', 'SELECT app_davet_sure_dolum_cron();');
  END IF;
EXCEPTION WHEN OTHERS THEN
  NULL;
END $$;

REVOKE ALL ON FUNCTION app_periyodik_sablon_kaydet(TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, INT, BIGINT, TEXT, TEXT, TEXT, INT, BOOLEAN) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION app_idempotency_keys_temizle_cron() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION app_davet_sure_dolum_cron() FROM PUBLIC, anon, authenticated;

GRANT EXECUTE ON FUNCTION app_periyodik_sablon_kaydet(TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, INT, BIGINT, TEXT, TEXT, TEXT, INT, BOOLEAN) TO service_role;
GRANT EXECUTE ON FUNCTION app_idempotency_keys_temizle_cron() TO service_role;
GRANT EXECUTE ON FUNCTION app_davet_sure_dolum_cron() TO service_role;
