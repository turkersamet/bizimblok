-- =============================================================================
-- Bizim Blok — Grup 4 Tamamlama: Fiziki Belge/Anahtar Teslim & Bildirim Kapatma
-- Kaynak: docs/09-use-cases.md §4 (18/18)
-- =============================================================================

CREATE OR REPLACE FUNCTION app_eski_yonetici_fiziki_teslim_kaydet(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_teslim_kalemleri TEXT[],
  p_not TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_log_id TEXT := 'dnt_' || gen_random_uuid()::TEXT;
  v_kalemler TEXT[] := COALESCE(p_teslim_kalemleri, '{}'::TEXT[]);
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM yapi_yetkileri y
    WHERE y.auth_uid = p_actor_uid AND y.yapi_id = p_yapi_id
  ) THEN
    RAISE EXCEPTION 'YETKI_YOK: bu yapı için fiziki teslim kaydı oluşturma yetkiniz yok';
  END IF;

  INSERT INTO denetim_kayitlari (
    id, yapi_id, koleksiyon, dokuman_id, islem_tipi, yapan_kullanici_id, yeni_ozet
  ) VALUES (
    v_log_id, p_yapi_id, 'devir_teslim_tutanaklari', p_yapi_id, 'devirTeslim', p_actor_uid,
    jsonb_build_object(
      'tip', 'fizikiTeslim',
      'kalemler', v_kalemler,
      'not', NULLIF(btrim(COALESCE(p_not, '')), ''),
      'tarih', NOW()
    )
  );

  RETURN jsonb_build_object(
    'ok', TRUE,
    'kayitId', v_log_id,
    'kalemSayisi', COALESCE(array_length(v_kalemler, 1), 0)
  );
END;
$$;

CREATE OR REPLACE FUNCTION app_eski_yonetici_bildirim_kapat(
  p_actor_uid TEXT,
  p_yapi_id TEXT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_silinen INT := 0;
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM yapi_yetkileri y
    WHERE y.auth_uid = p_actor_uid AND y.yapi_id = p_yapi_id
  ) THEN
    RAISE EXCEPTION 'YETKI_YOK: bu yapı için bildirim tercihi güncelleme yetkiniz yok';
  END IF;

  DELETE FROM kullanici_cihazlari WHERE kullanici_id = p_actor_uid;
  GET DIAGNOSTICS v_silinen = ROW_COUNT;

  INSERT INTO denetim_kayitlari (
    id, yapi_id, koleksiyon, dokuman_id, islem_tipi, yapan_kullanici_id, yeni_ozet
  ) VALUES (
    'dnt_' || gen_random_uuid()::TEXT,
    p_yapi_id, 'kullanici_cihazlari', p_actor_uid, 'update', p_actor_uid,
    jsonb_build_object(
      'tip', 'eskiYoneticiBildirimKapat',
      'temizlenenCihazSayisi', v_silinen
    )
  );

  RETURN jsonb_build_object(
    'ok', TRUE,
    'temizlenenCihazSayisi', v_silinen
  );
END;
$$;

REVOKE ALL ON FUNCTION app_eski_yonetici_fiziki_teslim_kaydet(TEXT, TEXT, TEXT[], TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_eski_yonetici_fiziki_teslim_kaydet(TEXT, TEXT, TEXT[], TEXT) TO service_role;

REVOKE ALL ON FUNCTION app_eski_yonetici_bildirim_kapat(TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_eski_yonetici_bildirim_kapat(TEXT, TEXT) TO service_role;
