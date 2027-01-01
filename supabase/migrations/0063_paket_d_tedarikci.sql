-- 0063_paket_d_tedarikci.sql
-- Paket D: Tedarikci / Bakim Firmasi Portali (Grup 15).

CREATE OR REPLACE FUNCTION app_tedarikci_cari_ekstre(
  p_yapi_id TEXT,
  p_firma_adi TEXT
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_is_toplam BIGINT := 0;
  v_odenen BIGINT := 0;
  v_kalan BIGINT := 0;
  v_sozlesme_adet INT := 0;
  v_teminat BIGINT := 0;
BEGIN
  SELECT
    COALESCE(SUM(tutar_kurus), 0),
    COALESCE(SUM(tutar_kurus - kalan_tutar_kurus), 0),
    COALESCE(SUM(kalan_tutar_kurus), 0)
  INTO v_is_toplam, v_odenen, v_kalan
  FROM tahakkuklar
  WHERE yapi_id = p_yapi_id
    AND tip = 'gider'
    AND (p_firma_adi = '' OR hedef_adi ILIKE '%' || trim(p_firma_adi) || '%');

  SELECT COUNT(*), COALESCE(SUM(teminat_kurus), 0)
  INTO v_sozlesme_adet, v_teminat
  FROM tedarikci_sozlesmeleri
  WHERE yapi_id = p_yapi_id
    AND (p_firma_adi = '' OR firma_adi ILIKE '%' || trim(p_firma_adi) || '%');

  RETURN jsonb_build_object(
    'toplamHakedisKurus', v_is_toplam,
    'odenenKurus', v_odenen,
    'kalanAlacakKurus', v_kalan,
    'aktifSozlesmeSayisi', v_sozlesme_adet,
    'toplamTeminatKurus', v_teminat
  );
END;
$$;
REVOKE ALL ON FUNCTION app_tedarikci_cari_ekstre(TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_tedarikci_cari_ekstre(TEXT, TEXT) TO service_role;

CREATE OR REPLACE FUNCTION app_tedarikci_hatirlatma_gonder(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_firma_adi TEXT,
  p_not TEXT DEFAULT NULL
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_id TEXT := 'tal_' || replace(gen_random_uuid()::TEXT, '-', '');
BEGIN
  INSERT INTO talepler (id, yapi_id, kategori, baslik, aciklama, durum, olusturan_kullanici_id)
  VALUES (
    v_id, p_yapi_id, 'istek',
    'Ödeme Hatırlatması — ' || trim(p_firma_adi),
    COALESCE(NULLIF(trim(p_not), ''), 'Vadesi geçmiş tedarikçi hakediş/fatura ödemesi hakkında nazik hatırlatma.'),
    'acik', p_actor_uid
  );
  RETURN jsonb_build_object('id', v_id, 'durum', 'iletildi');
END;
$$;
REVOKE ALL ON FUNCTION app_tedarikci_hatirlatma_gonder(TEXT, TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_tedarikci_hatirlatma_gonder(TEXT, TEXT, TEXT, TEXT) TO service_role;

CREATE OR REPLACE FUNCTION app_tedarikci_sozlesmeleri_listele(
  p_yapi_id TEXT
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  RETURN COALESCE((
    SELECT jsonb_agg(jsonb_build_object(
      'id', id,
      'firmaAdi', firma_adi,
      'isTanimi', is_tanimi,
      'toplamTutarKurus', toplam_tutar_kurus,
      'teminatKurus', teminat_kurus,
      'stopajOrani', stopaj_orani,
      'bitisTarihi', bitis_tarihi
    ) ORDER BY olusturulma_tarihi DESC)
    FROM tedarikci_sozlesmeleri
    WHERE yapi_id = p_yapi_id
  ), '[]'::JSONB);
END;
$$;
REVOKE ALL ON FUNCTION app_tedarikci_sozlesmeleri_listele(TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_tedarikci_sozlesmeleri_listele(TEXT) TO service_role;
