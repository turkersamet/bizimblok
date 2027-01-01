-- 0066_dalga1_cekirdek_teknik.sql
-- 1. Dalga: Gider baglama & coklu blok Largest Remainder paylasimi, tedarikci iade ters tahakkuk.

CREATE OR REPLACE FUNCTION app_gider_bagla_ve_paylastir(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_aciklama TEXT,
  p_tutar_kurus BIGINT,
  p_blok_sayisi INT DEFAULT 1,
  p_karar_no TEXT DEFAULT NULL,
  p_talep_id TEXT DEFAULT NULL,
  p_ortak_alan TEXT DEFAULT NULL
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_adet INT := GREATEST(1, COALESCE(p_blok_sayisi, 1));
  v_taban BIGINT;
  v_kalan BIGINT;
  v_i INT;
  v_pay BIGINT;
  v_paylar BIGINT[] := '{}';
  v_id TEXT;
BEGIN
  IF p_tutar_kurus <= 0 THEN
    RAISE EXCEPTION 'Tutar sifirdan buyuk olmalidir.';
  END IF;

  v_taban := p_tutar_kurus / v_adet;
  v_kalan := p_tutar_kurus - (v_taban * v_adet);

  FOR v_i IN 1..v_adet LOOP
    v_pay := v_taban + CASE WHEN v_i <= v_kalan THEN 1 ELSE 0 END;
    v_paylar := array_append(v_paylar, v_pay);
  END LOOP;

  v_id := 'gd_' || replace(gen_random_uuid()::TEXT, '-', '');
  INSERT INTO denetim_kayitlari (
    id, yapi_id, koleksiyon, dokuman_id, islem_tipi, yapan_kullanici_id, yeni_ozet
  ) VALUES (
    v_id, p_yapi_id, 'tahakkuklar', v_id, 'create', p_actor_uid,
    jsonb_build_object(
      'aciklama', trim(p_aciklama),
      'toplamKurus', p_tutar_kurus,
      'blokPaylariKurus', v_paylar,
      'kararNo', p_karar_no,
      'talepId', p_talep_id,
      'ortakAlan', p_ortak_alan
    )
  );

  RETURN jsonb_build_object(
    'id', v_id,
    'blokSayisi', v_adet,
    'blokPaylariKurus', v_paylar,
    'toplamKurus', p_tutar_kurus
  );
END;
$$;
REVOKE ALL ON FUNCTION app_gider_bagla_ve_paylastir(TEXT, TEXT, TEXT, BIGINT, INT, TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_gider_bagla_ve_paylastir(TEXT, TEXT, TEXT, BIGINT, INT, TEXT, TEXT, TEXT) TO service_role;

CREATE OR REPLACE FUNCTION app_tedarikci_iade_ters_tahakkuk(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_tedarikci_adi TEXT,
  p_tutar_kurus BIGINT,
  p_gerekce TEXT DEFAULT NULL
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_id TEXT := 'iad_' || replace(gen_random_uuid()::TEXT, '-', '');
BEGIN
  IF p_tutar_kurus <= 0 THEN
    RAISE EXCEPTION 'Iade tutari sifirdan buyuk olmalidir.';
  END IF;

  INSERT INTO denetim_kayitlari (
    id, yapi_id, koleksiyon, dokuman_id, islem_tipi, yapan_kullanici_id, yeni_ozet
  ) VALUES (
    v_id, p_yapi_id, 'tahakkuklar', v_id, 'create', p_actor_uid,
    jsonb_build_object(
      'tip', 'tedarikciIadeTersTahakkuk',
      'tedarikciAdi', trim(p_tedarikci_adi),
      'tutarKurus', p_tutar_kurus,
      'gerekce', p_gerekce
    )
  );

  RETURN jsonb_build_object('id', v_id, 'tutarKurus', p_tutar_kurus, 'durum', 'iadeKaydedildi');
END;
$$;
REVOKE ALL ON FUNCTION app_tedarikci_iade_ters_tahakkuk(TEXT, TEXT, TEXT, BIGINT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_tedarikci_iade_ters_tahakkuk(TEXT, TEXT, TEXT, BIGINT, TEXT) TO service_role;
