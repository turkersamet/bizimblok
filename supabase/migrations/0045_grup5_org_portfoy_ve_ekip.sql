-- =============================================================================
-- Bizim Blok — Grup 5: Profesyonel Yönetim Firması Portföy Özeti & Müdahale İzi
-- Kaynak: docs/09-use-cases.md §5, docs/10-ideal-ui-architecture.md §5.3 & §8
-- =============================================================================

CREATE OR REPLACE FUNCTION app_org_portfoy_ozet(
  p_actor_uid TEXT,
  p_organizasyon_id TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_toplam_yapi INT := 0;
  v_toplam_bolum INT := 0;
  v_toplam_gecikmis BIGINT := 0;
  v_toplam_acik_talep INT := 0;
  v_kritik_yapi INT := 0;
  v_yapilar JSONB := '[]'::JSONB;
BEGIN
  IF p_actor_uid IS NULL OR btrim(p_actor_uid) = '' THEN
    RAISE EXCEPTION 'KIMLIK_DOGRULANMADI: oturum kimliği gerekli';
  END IF;

  SELECT
    count(*),
    COALESCE(SUM(y.toplam_bolum_sayisi), 0),
    COALESCE(SUM(y.gecikmis_alacak_kurus), 0),
    COALESCE(SUM(y.acik_talep_sayisi), 0),
    count(*) FILTER (
      WHERE y.gecikmis_alacak_kurus > 0 OR y.acik_talep_sayisi >= 3
    ),
    COALESCE(jsonb_agg(
      jsonb_build_object(
        'id', y.id,
        'ad', y.ad,
        'tur', y.tur,
        'toplamBolum', y.toplam_bolum_sayisi,
        'gecikmisAlacakKurus', y.gecikmis_alacak_kurus,
        'acikTalepSayisi', y.acik_talep_sayisi,
        'projeBitisTarihi', y.aktif_proje_bitis_tarihi,
        'saglik', CASE
          WHEN y.acik_talep_sayisi >= 3 OR y.gecikmis_alacak_kurus > 5000000 THEN 'kritik'
          WHEN y.acik_talep_sayisi > 0 OR y.gecikmis_alacak_kurus > 0 THEN 'dikkat'
          ELSE 'iyi'
        END
      )
      ORDER BY y.acik_talep_sayisi DESC, y.gecikmis_alacak_kurus DESC
    ), '[]'::JSONB)
    INTO v_toplam_yapi, v_toplam_bolum, v_toplam_gecikmis, v_toplam_acik_talep, v_kritik_yapi, v_yapilar
  FROM yapilar y
  JOIN yapi_yetkileri yy ON yy.yapi_id = y.id
  WHERE yy.auth_uid = p_actor_uid
    AND yy.yonetici_aktif_mi = TRUE
    AND y.silinme_tarihi IS NULL;

  RETURN jsonb_build_object(
    'ok', TRUE,
    'organizasyonId', p_organizasyon_id,
    'toplamYapi', v_toplam_yapi,
    'toplamBolum', v_toplam_bolum,
    'toplamGecikmisKurus', v_toplam_gecikmis,
    'toplamAcikTalep', v_toplam_acik_talep,
    'kritikYapiSayisi', v_kritik_yapi,
    'yapilar', v_yapilar
  );
END;
$$;

CREATE OR REPLACE FUNCTION app_org_mudahale_kaydet(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_aciklama TEXT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_log_id TEXT := 'dnt_' || gen_random_uuid()::TEXT;
  v_aciklama TEXT := btrim(COALESCE(p_aciklama, ''));
BEGIN
  IF char_length(v_aciklama) < 5 THEN
    RAISE EXCEPTION 'DOSYA_GECERSIZ: müdahale gerekçesi en az 5 karakter olmalıdır';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM yapi_yetkileri y
    WHERE y.auth_uid = p_actor_uid AND y.yapi_id = p_yapi_id AND y.yonetici_aktif_mi = TRUE
  ) THEN
    RAISE EXCEPTION 'YETKI_YOK: bu yapı için organizasyon yöneticisi müdahalesi yetkiniz yok';
  END IF;

  INSERT INTO denetim_kayitlari (
    id, yapi_id, koleksiyon, dokuman_id, islem_tipi, yapan_kullanici_id, yeni_ozet
  ) VALUES (
    v_log_id, p_yapi_id, 'yapilar', p_yapi_id, 'update', p_actor_uid,
    jsonb_build_object(
      'orgYoneticiMudahalesi', TRUE,
      'aciklama', v_aciklama,
      'tarih', NOW()
    )
  );

  RETURN jsonb_build_object('ok', TRUE, 'kayitId', v_log_id);
END;
$$;

REVOKE ALL ON FUNCTION app_org_portfoy_ozet(TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_org_portfoy_ozet(TEXT, TEXT) TO service_role;

REVOKE ALL ON FUNCTION app_org_mudahale_kaydet(TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_org_mudahale_kaydet(TEXT, TEXT, TEXT) TO service_role;
