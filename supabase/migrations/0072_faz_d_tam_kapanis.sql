-- 0072_faz_d_tam_kapanis.sql
-- Faz D (Grup 14, 15, 16, 17): Avukat icra mutabakat, tedarikci ek is teklifi,
-- guvenlik onayli misafir ve vekil oy/serh ayri satir ozeti.

CREATE OR REPLACE FUNCTION app_avukat_icra_mutabakat_kaydet(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_dava_id TEXT,
  p_tutar_kurus BIGINT,
  p_aciklama TEXT DEFAULT NULL
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_id TEXT := 'icm_' || replace(gen_random_uuid()::TEXT, '-', '');
BEGIN
  IF p_tutar_kurus <= 0 THEN
    RAISE EXCEPTION 'Mutabakat tutari sifirdan buyuk olmalidir.';
  END IF;
  INSERT INTO denetim_kayitlari (
    id, yapi_id, koleksiyon, dokuman_id, islem_tipi, yapan_kullanici_id, yeni_ozet
  ) VALUES (
    v_id, p_yapi_id, 'davalar', p_dava_id, 'manualReconciliation', p_actor_uid,
    jsonb_build_object('tutarKurus', p_tutar_kurus, 'ciftTahsilatOnlendi', TRUE, 'aciklama', p_aciklama)
  );
  RETURN jsonb_build_object('id', v_id, 'tutarKurus', p_tutar_kurus, 'durum', 'mutabik');
END;
$$;
REVOKE ALL ON FUNCTION app_avukat_icra_mutabakat_kaydet(TEXT, TEXT, TEXT, BIGINT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_avukat_icra_mutabakat_kaydet(TEXT, TEXT, TEXT, BIGINT, TEXT) TO service_role;

CREATE OR REPLACE FUNCTION app_tedarikci_ek_is_teklif_sun(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_is_emri_id TEXT,
  p_ek_tutar_kurus BIGINT,
  p_gerekce TEXT
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_id TEXT := 'ekis_' || replace(gen_random_uuid()::TEXT, '-', '');
BEGIN
  INSERT INTO denetim_kayitlari (
    id, yapi_id, koleksiyon, dokuman_id, islem_tipi, yapan_kullanici_id, yeni_ozet
  ) VALUES (
    v_id, p_yapi_id, 'tedarikci_is_emirleri', p_is_emri_id, 'create', p_actor_uid,
    jsonb_build_object('ekTutarKurus', p_ek_tutar_kurus, 'gerekce', trim(p_gerekce), 'onayBekliyorMu', TRUE)
  );
  RETURN jsonb_build_object('id', v_id, 'onayBekliyorMu', TRUE);
END;
$$;
REVOKE ALL ON FUNCTION app_tedarikci_ek_is_teklif_sun(TEXT, TEXT, TEXT, BIGINT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_tedarikci_ek_is_teklif_sun(TEXT, TEXT, TEXT, BIGINT, TEXT) TO service_role;

CREATE OR REPLACE FUNCTION app_guvenlik_onayli_misafir_kaydet(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_daire TEXT,
  p_misafir_adi TEXT,
  p_plaka TEXT DEFAULT NULL
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_id TEXT := 'mis_' || replace(gen_random_uuid()::TEXT, '-', '');
BEGIN
  INSERT INTO denetim_kayitlari (
    id, yapi_id, koleksiyon, dokuman_id, islem_tipi, yapan_kullanici_id, yeni_ozet
  ) VALUES (
    v_id, p_yapi_id, 'guvenlik_kayitlari', v_id, 'create', p_actor_uid,
    jsonb_build_object('daire', trim(p_daire), 'misafirAdi', trim(p_misafir_adi), 'plaka', p_plaka, 'oncedenOnayliMi', TRUE)
  );
  RETURN jsonb_build_object('id', v_id, 'oncedenOnayliMi', TRUE);
END;
$$;
REVOKE ALL ON FUNCTION app_guvenlik_onayli_misafir_kaydet(TEXT, TEXT, TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_guvenlik_onayli_misafir_kaydet(TEXT, TEXT, TEXT, TEXT, TEXT) TO service_role;

CREATE OR REPLACE FUNCTION app_vekil_oy_serh_ozeti(
  p_yapi_id TEXT
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  RETURN jsonb_build_object(
    'toplamHazirun', (SELECT COUNT(*) FROM genel_kurul_hazirun WHERE yapi_id = p_yapi_id),
    'asaletenOy', (SELECT COUNT(*) FROM genel_kurul_hazirun WHERE yapi_id = p_yapi_id AND katilim_tipi = 'asaleten'),
    'vekaletenOy', (SELECT COUNT(*) FROM genel_kurul_hazirun WHERE yapi_id = p_yapi_id AND katilim_tipi = 'vekaleten'),
    'serhSayisi', (SELECT COUNT(*) FROM genel_kurul_hazirun WHERE yapi_id = p_yapi_id AND muhalefet_serhi IS NOT NULL AND trim(muhalefet_serhi) <> '')
  );
END;
$$;
REVOKE ALL ON FUNCTION app_vekil_oy_serh_ozeti(TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_vekil_oy_serh_ozeti(TEXT) TO service_role;
