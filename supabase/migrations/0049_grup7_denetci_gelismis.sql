-- =============================================================================
-- Bizim Blok — Grup 7: Bağımsız Denetçi / Denetim Kurulu (KMK m. 41)
-- Kaynak: docs/09-use-cases.md §7 (22/22)
-- =============================================================================

CREATE OR REPLACE FUNCTION app_denetci_supheli_islemler(
  p_actor_uid TEXT,
  p_yapi_id TEXT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_yetki RECORD;
  v_cooling_off BOOLEAN := FALSE;
  v_kendi_islemi_adet INT := 0;
  v_org_mudahale_adet INT := 0;
  v_duzeltme_adet INT := 0;
  v_items JSONB := '[]'::JSONB;
BEGIN
  SELECT * INTO v_yetki
  FROM yapi_yetkileri
  WHERE auth_uid = p_actor_uid AND yapi_id = p_yapi_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'YETKI_YOK: bu yapı için denetim yetkiniz yok';
  END IF;

  v_cooling_off := (jsonb_array_length(COALESCE(v_yetki.gorev_donemleri, '[]'::JSONB)) > 0)
                   AND ('denetci' = ANY(COALESCE(v_yetki.aktif_roller, '{}'::TEXT[])));

  SELECT count(*) INTO v_kendi_islemi_adet
  FROM denetim_kayitlari
  WHERE yapi_id = p_yapi_id
    AND (yeni_ozet ->> 'kendiIslemiMi') = 'true';

  SELECT count(*) INTO v_org_mudahale_adet
  FROM denetim_kayitlari
  WHERE yapi_id = p_yapi_id
    AND (yeni_ozet ->> 'orgYoneticiMudahalesi') = 'true';

  SELECT count(*) INTO v_duzeltme_adet
  FROM denetim_kayitlari
  WHERE yapi_id = p_yapi_id
    AND islem_tipi IN ('faizIndirimi', 'delete', 'devirTeslim', 'manualReconciliation');

  SELECT COALESCE(jsonb_agg(sub), '[]'::JSONB) INTO v_items
  FROM (
    SELECT id, islem_tipi AS "islemTipi", koleksiyon, olusturulma_tarihi AS "tarih",
           mask_sensitive_fields(COALESCE(yeni_ozet, '{}'::JSONB)) AS "ozet"
    FROM denetim_kayitlari
    WHERE yapi_id = p_yapi_id
      AND (
        islem_tipi IN ('faizIndirimi', 'delete', 'devirTeslim', 'manualReconciliation')
        OR (yeni_ozet ->> 'kendiIslemiMi') = 'true'
        OR (yeni_ozet ->> 'orgYoneticiMudahalesi') = 'true'
      )
    ORDER BY olusturulma_tarihi DESC
    LIMIT 30
  ) sub;

  RETURN jsonb_build_object(
    'ok', TRUE,
    'genelCuzdanHaricMi', TRUE,
    'coolingOffUyarisi', v_cooling_off,
    'kendiIslemiAdet', v_kendi_islemi_adet,
    'orgMudahaleAdet', v_org_mudahale_adet,
    'duzeltmeAdet', v_duzeltme_adet,
    'items', v_items
  );
END;
$$;

CREATE OR REPLACE FUNCTION app_denetci_karar_kaydet(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_karar_tipi TEXT,
  p_aciklama TEXT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_tip TEXT := CASE
    WHEN p_karar_tipi IN ('ibraOnerisi', 'sartliIbra', 'usulsuzlukTespiti', 'olaganustuKurulCagrisi') THEN p_karar_tipi
    ELSE 'sartliIbra'
  END;
  v_log_id TEXT := 'dkr_' || gen_random_uuid()::TEXT;
BEGIN
  IF char_length(btrim(COALESCE(p_aciklama, ''))) < 5 THEN
    RAISE EXCEPTION 'DOSYA_GECERSIZ: karar açıklaması en az 5 karakter olmalıdır';
  END IF;

  INSERT INTO denetim_kayitlari (
    id, yapi_id, koleksiyon, dokuman_id, islem_tipi, yapan_kullanici_id, yeni_ozet
  ) VALUES (
    v_log_id, p_yapi_id, 'denetim_kurulu', v_log_id, 'create', p_actor_uid,
    jsonb_build_object(
      'tip', 'denetimKuruluKarari',
      'kararTipi', v_tip,
      'aciklama', btrim(p_aciklama),
      'tarih', NOW()
    )
  );

  RETURN jsonb_build_object('ok', TRUE, 'kararId', v_log_id, 'kararTipi', v_tip);
END;
$$;

REVOKE ALL ON FUNCTION app_denetci_supheli_islemler(TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_denetci_supheli_islemler(TEXT, TEXT) TO service_role;

REVOKE ALL ON FUNCTION app_denetci_karar_kaydet(TEXT, TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_denetci_karar_kaydet(TEXT, TEXT, TEXT, TEXT) TO service_role;
