-- =============================================================================
-- Bizim Blok — Migration 0081: Yapı Kartları Canlı Gecikmiş Alacak Hesabı
-- - `app_yapilar_gecikmis_alacak_hesapla`: Verilen yapı ID'leri için (ve site
--   ise yalnızca aktörün aktif yönetici olduğu alt blokları kapsayacak şekilde,
--   Harici Yönetim izolasyonu korunarak) vadesi geçmiş açık gelir tahakkuk
--   toplamını (`guncel_bakiye_kurus`) canlı döndürür.
-- - `yapilar.gecikmis_alacak_kurus` kolonunu mevcut verilerle backfill eder.
-- =============================================================================

CREATE OR REPLACE FUNCTION app_yapilar_gecikmis_alacak_hesapla(
  p_actor_uid TEXT,
  p_yapi_idleri TEXT[]
)
RETURNS TABLE (
  yapi_id TEXT,
  gecikmis_alacak_kurus BIGINT
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_today DATE := (NOW() AT TIME ZONE 'Europe/Istanbul')::DATE;
BEGIN
  IF p_yapi_idleri IS NULL OR array_length(p_yapi_idleri, 1) IS NULL THEN
    RETURN;
  END IF;

  RETURN QUERY
  WITH hedef_yapilar AS (
    SELECT unnest(p_yapi_idleri) AS kok_yapi_id
  ),
  kapsam AS (
    -- Kendisi (aktörün erişim/yönetici yetkisi varsa)
    SELECT h.kok_yapi_id, h.kok_yapi_id AS alt_yapi_id
    FROM hedef_yapilar h
    JOIN yapi_yetkileri y
      ON y.yapi_id = h.kok_yapi_id
     AND y.auth_uid = p_actor_uid
     AND y.yonetici_aktif_mi = TRUE
    UNION
    -- Alt bloklar (yalnızca Harici Yönetim OLMAYAN, aktörün aktif yönetici olduğu bloklar)
    SELECT h.kok_yapi_id, b.id AS alt_yapi_id
    FROM hedef_yapilar h
    JOIN yapilar b
      ON b.ust_yapi_id = h.kok_yapi_id
     AND b.silinme_tarihi IS NULL
    JOIN yapi_yetkileri y
      ON y.yapi_id = b.id
     AND y.auth_uid = p_actor_uid
     AND y.yonetici_aktif_mi = TRUE
  )
  SELECT
    h.kok_yapi_id AS yapi_id,
    COALESCE(SUM(t.guncel_bakiye_kurus), 0)::BIGINT AS gecikmis_alacak_kurus
  FROM hedef_yapilar h
  LEFT JOIN kapsam k
    ON k.kok_yapi_id = h.kok_yapi_id
  LEFT JOIN tahakkuklar t
    ON t.yapi_id = k.alt_yapi_id
   AND t.kaynak_id = t.yapi_id
   AND t.aktif_mi = TRUE
   AND t.ters_kayit_mi = FALSE
   AND t.ters_kayitla_kapatildi_mi = FALSE
   AND t.guncel_bakiye_kurus > 0
   AND t.son_odeme IS NOT NULL
   AND t.son_odeme < v_today
  GROUP BY h.kok_yapi_id;
END;
$$;

-- Tek seferlik backfill (yapilar.gecikmis_alacak_kurus başlangıç eşitlemesi)
WITH ozet AS (
  SELECT
    t.yapi_id,
    COALESCE(SUM(t.guncel_bakiye_kurus), 0)::BIGINT AS toplam
  FROM tahakkuklar t
  WHERE t.kaynak_id = t.yapi_id
    AND t.aktif_mi = TRUE
    AND t.ters_kayit_mi = FALSE
    AND t.ters_kayitla_kapatildi_mi = FALSE
    AND t.guncel_bakiye_kurus > 0
    AND t.son_odeme IS NOT NULL
    AND t.son_odeme < (NOW() AT TIME ZONE 'Europe/Istanbul')::DATE
  GROUP BY t.yapi_id
)
UPDATE yapilar y
SET gecikmis_alacak_kurus = COALESCE(o.toplam, 0)
FROM ozet o
WHERE y.id = o.yapi_id;

REVOKE ALL ON FUNCTION app_yapilar_gecikmis_alacak_hesapla(TEXT, TEXT[]) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_yapilar_gecikmis_alacak_hesapla(TEXT, TEXT[]) TO service_role;
