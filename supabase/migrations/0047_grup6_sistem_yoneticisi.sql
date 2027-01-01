-- =============================================================================
-- Bizim Blok — Grup 6: Platform / Sistem Yöneticisi Kontrol Merkezi & Break-Glass
-- Kaynak: docs/09-use-cases.md §6, docs/10-ideal-ui-architecture.md §5.3
-- =============================================================================

CREATE OR REPLACE FUNCTION app_sistem_genel_ozet(
  p_actor_uid TEXT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_org INT := 0;
  v_yapi INT := 0;
  v_bolum INT := 0;
  v_kullanici INT := 0;
  v_acik_mutabakat INT := 0;
  v_bekleyen_bildirim INT := 0;
  v_kvkk_acik INT := 0;
BEGIN
  SELECT count(*) INTO v_org FROM organizasyonlar WHERE aktif_mi = TRUE;
  SELECT count(*) INTO v_yapi FROM yapilar WHERE silinme_tarihi IS NULL;
  SELECT count(*) INTO v_bolum FROM bolumler WHERE aktif_mi = TRUE;
  SELECT count(*) INTO v_kullanici FROM kullanicilar WHERE durum <> 'silindi';
  SELECT count(*) INTO v_acik_mutabakat FROM mutabakat_uyarilari WHERE durum <> 'cozuldu';
  SELECT count(*) INTO v_bekleyen_bildirim FROM bildirim_kuyrugu WHERE durum IN ('beklemede', 'hata', 'dlq');
  SELECT count(*) INTO v_kvkk_acik FROM kvkk_talepleri WHERE durum <> 'tamamlandi';

  RETURN jsonb_build_object(
    'ok', TRUE,
    'organizasyonSayisi', v_org,
    'aktifYapiSayisi', v_yapi,
    'aktifBolumSayisi', v_bolum,
    'aktifKullaniciSayisi', v_kullanici,
    'acikMutabakatUyarisi', v_acik_mutabakat,
    'bekleyenBildirim', v_bekleyen_bildirim,
    'acikKvkkTalebi', v_kvkk_acik
  );
END;
$$;

CREATE OR REPLACE FUNCTION app_sistem_ayar_guncelle(
  p_actor_uid TEXT,
  p_anahtar TEXT,
  p_deger JSONB
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_anahtar TEXT := btrim(COALESCE(p_anahtar, ''));
BEGIN
  IF v_anahtar = '' THEN
    RAISE EXCEPTION 'DOSYA_GECERSIZ: ayar anahtarı zorunludur';
  END IF;

  INSERT INTO sistem_ayarlar (anahtar, deger, guncellenme_tarihi)
  VALUES (v_anahtar, p_deger, NOW())
  ON CONFLICT (anahtar) DO UPDATE
    SET deger = EXCLUDED.deger,
        guncellenme_tarihi = NOW();

  INSERT INTO denetim_kayitlari (
    id, yapi_id, koleksiyon, dokuman_id, islem_tipi, yapan_kullanici_id, yeni_ozet
  ) VALUES (
    'dnt_' || gen_random_uuid()::TEXT, NULL, 'sistem_ayarlar', v_anahtar, 'update', p_actor_uid,
    jsonb_build_object('anahtar', v_anahtar, 'deger', p_deger)
  );

  RETURN jsonb_build_object('ok', TRUE, 'anahtar', v_anahtar, 'deger', p_deger);
END;
$$;

CREATE OR REPLACE FUNCTION app_sistem_break_glass_baslat(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_gerekce TEXT,
  p_sure_dk INT DEFAULT 30
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_sure INT := GREATEST(5, LEAST(COALESCE(p_sure_dk, 30), 60));
  v_oturum_id TEXT := 'bg_' || gen_random_uuid()::TEXT;
  v_bitis TIMESTAMPTZ := NOW() + make_interval(mins => v_sure);
BEGIN
  IF char_length(btrim(COALESCE(p_gerekce, ''))) < 10 THEN
    RAISE EXCEPTION 'DOSYA_GECERSIZ: break-glass gerekçesi en az 10 karakter olmalıdır';
  END IF;

  INSERT INTO denetim_kayitlari (
    id, yapi_id, koleksiyon, dokuman_id, islem_tipi, yapan_kullanici_id, yeni_ozet
  ) VALUES (
    v_oturum_id, NULLIF(btrim(COALESCE(p_yapi_id, '')), ''), 'break_glass', v_oturum_id,
    'create', p_actor_uid,
    jsonb_build_object(
      'tip', 'breakGlassAcildi',
      'gerekce', btrim(p_gerekce),
      'sureDk', v_sure,
      'bitisZamani', v_bitis
    )
  );

  RETURN jsonb_build_object(
    'ok', TRUE,
    'oturumId', v_oturum_id,
    'sureDk', v_sure,
    'bitisZamani', v_bitis
  );
END;
$$;

CREATE OR REPLACE FUNCTION app_sistem_break_glass_kapat(
  p_actor_uid TEXT,
  p_oturum_id TEXT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  INSERT INTO denetim_kayitlari (
    id, yapi_id, koleksiyon, dokuman_id, islem_tipi, yapan_kullanici_id, yeni_ozet
  ) VALUES (
    'dnt_' || gen_random_uuid()::TEXT, NULL, 'break_glass', p_oturum_id,
    'update', p_actor_uid,
    jsonb_build_object('tip', 'breakGlassKapatildi', 'kapanisZamani', NOW())
  );

  RETURN jsonb_build_object('ok', TRUE, 'oturumId', p_oturum_id);
END;
$$;

REVOKE ALL ON FUNCTION app_sistem_genel_ozet(TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_sistem_genel_ozet(TEXT) TO service_role;

REVOKE ALL ON FUNCTION app_sistem_ayar_guncelle(TEXT, TEXT, JSONB) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_sistem_ayar_guncelle(TEXT, TEXT, JSONB) TO service_role;

REVOKE ALL ON FUNCTION app_sistem_break_glass_baslat(TEXT, TEXT, TEXT, INT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_sistem_break_glass_baslat(TEXT, TEXT, TEXT, INT) TO service_role;

REVOKE ALL ON FUNCTION app_sistem_break_glass_kapat(TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_sistem_break_glass_kapat(TEXT, TEXT) TO service_role;
