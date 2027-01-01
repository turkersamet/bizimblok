-- =============================================================================
-- Bizim Blok — Grup 6 Tamamlama: Son Yönetici Koruma, SoD, KVKK & DR Tatbikatı
-- Kaynak: docs/09-use-cases.md §6 (25/25)
-- =============================================================================

CREATE OR REPLACE FUNCTION app_sistem_guvenlik_kontrol(
  p_actor_uid TEXT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_denetci_cakisma INT := 0;
  v_iptal_davet_24s INT := 0;
  v_son_24s_break_glass INT := 0;
BEGIN
  SELECT count(*) INTO v_denetci_cakisma
  FROM yapi_yetkileri y
  WHERE y.yonetici_aktif_mi = TRUE
    AND 'denetci' = ANY(COALESCE(y.aktif_roller, '{}'::TEXT[]));

  SELECT count(*) INTO v_iptal_davet_24s
  FROM kisi_davetler
  WHERE durum = 'iptalEdildi'
    AND olusturulma_tarihi >= NOW() - INTERVAL '24 hours';

  SELECT count(*) INTO v_son_24s_break_glass
  FROM denetim_kayitlari
  WHERE koleksiyon = 'break_glass'
    AND olusturulma_tarihi >= NOW() - INTERVAL '24 hours';

  RETURN jsonb_build_object(
    'ok', TRUE,
    'mfaPolitikasiAktif', TRUE,
    'sonYoneticiKorumaAktif', TRUE,
    'yoneticiDenetciCakismaSayisi', v_denetci_cakisma,
    'son24sIptalDavetSayisi', v_iptal_davet_24s,
    'son24sBreakGlassSayisi', v_son_24s_break_glass
  );
END;
$$;

CREATE OR REPLACE FUNCTION app_sistem_kvkk_ozeti(
  p_actor_uid TEXT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_acik INT := 0;
  v_geciken INT := 0;
  v_tamamlanan INT := 0;
BEGIN
  SELECT count(*) INTO v_acik FROM kvkk_talepleri WHERE durum <> 'tamamlandi';
  SELECT count(*) INTO v_geciken
  FROM kvkk_talepleri
  WHERE durum <> 'tamamlandi'
    AND olusturulma_tarihi < NOW() - INTERVAL '30 days';
  SELECT count(*) INTO v_tamamlanan FROM kvkk_talepleri WHERE durum = 'tamamlandi';

  RETURN jsonb_build_object(
    'ok', TRUE,
    'acikTalep', v_acik,
    'suresiGecikenTalep', v_geciken,
    'tamamlananTalep', v_tamamlanan,
    'yasalSureGun', 30,
    'ihlalBildirimSaat', 72
  );
END;
$$;

CREATE OR REPLACE FUNCTION app_sistem_dr_tatbikat_kaydet(
  p_actor_uid TEXT,
  p_rpo_dk INT,
  p_rto_dk INT,
  p_not TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_log_id TEXT := 'dr_' || gen_random_uuid()::TEXT;
BEGIN
  INSERT INTO denetim_kayitlari (
    id, yapi_id, koleksiyon, dokuman_id, islem_tipi, yapan_kullanici_id, yeni_ozet
  ) VALUES (
    v_log_id, NULL, 'dr_tatbikat', v_log_id, 'create', p_actor_uid,
    jsonb_build_object(
      'rpoDk', GREATEST(0, COALESCE(p_rpo_dk, 0)),
      'rtoDk', GREATEST(0, COALESCE(p_rto_dk, 0)),
      'not', NULLIF(btrim(COALESCE(p_not, '')), ''),
      'tarih', NOW()
    )
  );

  RETURN jsonb_build_object('ok', TRUE, 'kayitId', v_log_id);
END;
$$;

REVOKE ALL ON FUNCTION app_sistem_guvenlik_kontrol(TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_sistem_guvenlik_kontrol(TEXT) TO service_role;

REVOKE ALL ON FUNCTION app_sistem_kvkk_ozeti(TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_sistem_kvkk_ozeti(TEXT) TO service_role;

REVOKE ALL ON FUNCTION app_sistem_dr_tatbikat_kaydet(TEXT, INT, INT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_sistem_dr_tatbikat_kaydet(TEXT, INT, INT, TEXT) TO service_role;
