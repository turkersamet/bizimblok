-- 0058_tam_crud_ekranlari.sql
-- 5 modul icin tam CRUD (listeleme, durum guncelleme, pasifleme/iptal) RPC'leri.

-- ============================================================================
-- 1. PERSONEL GOREV LISTESI
-- ============================================================================
CREATE OR REPLACE FUNCTION app_personel_gorevleri_listele(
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
      'gorevAlani', gorev_alani,
      'baslik', baslik,
      'aciklama', aciklama,
      'oncelik', oncelik,
      'durum', durum,
      'olusturulmaTarihi', olusturulma_tarihi
    ) ORDER BY olusturulma_tarihi DESC)
    FROM personel_gorev_listesi
    WHERE yapi_id = p_yapi_id
  ), '[]'::JSONB);
END;
$$;
REVOKE ALL ON FUNCTION app_personel_gorevleri_listele(TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_personel_gorevleri_listele(TEXT) TO service_role;

CREATE OR REPLACE FUNCTION app_personel_gorev_durum_guncelle(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_gorev_id TEXT,
  p_durum TEXT
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF p_durum NOT IN ('bekliyor', 'islemde', 'tamamlandi') THEN
    RAISE EXCEPTION 'Gecersiz gorev durumu: %', p_durum;
  END IF;
  UPDATE personel_gorev_listesi
  SET durum = p_durum
  WHERE id = p_gorev_id AND yapi_id = p_yapi_id;
  RETURN jsonb_build_object('ok', TRUE, 'durum', p_durum);
END;
$$;
REVOKE ALL ON FUNCTION app_personel_gorev_durum_guncelle(TEXT, TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_personel_gorev_durum_guncelle(TEXT, TEXT, TEXT, TEXT) TO service_role;

-- ============================================================================
-- 2. TEDARIKCI IS EMIRLERI
-- ============================================================================
CREATE OR REPLACE FUNCTION app_tedarikci_is_emirleri_listele(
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
      'tedarikciAdi', tedarikci_adi,
      'baslik', baslik,
      'durum', durum,
      'servisNotu', servis_notu,
      'tutarKurus', tutar_kurus,
      'olusturulmaTarihi', olusturulma_tarihi
    ) ORDER BY olusturulma_tarihi DESC)
    FROM tedarikci_is_emirleri
    WHERE yapi_id = p_yapi_id
  ), '[]'::JSONB);
END;
$$;
REVOKE ALL ON FUNCTION app_tedarikci_is_emirleri_listele(TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_tedarikci_is_emirleri_listele(TEXT) TO service_role;

CREATE OR REPLACE FUNCTION app_tedarikci_is_emri_durum_guncelle(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_is_emri_id TEXT,
  p_durum TEXT,
  p_servis_notu TEXT DEFAULT NULL
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF p_durum NOT IN ('atandi', 'kabulEdildi', 'reddedildi', 'tamamlandi', 'onaylandi') THEN
    RAISE EXCEPTION 'Gecersiz is emri durumu: %', p_durum;
  END IF;
  UPDATE tedarikci_is_emirleri
  SET durum = p_durum,
      servis_notu = COALESCE(NULLIF(trim(p_servis_notu), ''), servis_notu)
  WHERE id = p_is_emri_id AND yapi_id = p_yapi_id;
  RETURN jsonb_build_object('ok', TRUE, 'durum', p_durum);
END;
$$;
REVOKE ALL ON FUNCTION app_tedarikci_is_emri_durum_guncelle(TEXT, TEXT, TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_tedarikci_is_emri_durum_guncelle(TEXT, TEXT, TEXT, TEXT, TEXT) TO service_role;

-- ============================================================================
-- 3. DAVA DURUSMA NOTLARI
-- ============================================================================
CREATE OR REPLACE FUNCTION app_dava_durusmalar_listele(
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
      'davaId', dava_id,
      'tarih', tarih,
      'baslik', baslik,
      'notMetni', not_metni
    ) ORDER BY tarih ASC)
    FROM dava_durusma_notlari
    WHERE yapi_id = p_yapi_id
  ), '[]'::JSONB);
END;
$$;
REVOKE ALL ON FUNCTION app_dava_durusmalar_listele(TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_dava_durusmalar_listele(TEXT) TO service_role;

-- ============================================================================
-- 4. GENEL KURUL VEKALETLER
-- ============================================================================
CREATE OR REPLACE FUNCTION app_vekaletler_listele(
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
      'malikAdi', malik_adi,
      'vekilAdi', vekil_adi,
      'bolumBilgisi', bolum_bilgisi,
      'oyTalimati', oy_talimati,
      'durum', durum
    ) ORDER BY olusturulma_tarihi DESC)
    FROM genel_kurul_vekaletler
    WHERE yapi_id = p_yapi_id
  ), '[]'::JSONB);
END;
$$;
REVOKE ALL ON FUNCTION app_vekaletler_listele(TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_vekaletler_listele(TEXT) TO service_role;

CREATE OR REPLACE FUNCTION app_vekalet_iptal_et(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_vekalet_id TEXT
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  UPDATE genel_kurul_vekaletler
  SET durum = 'iptalEdildi'
  WHERE id = p_vekalet_id AND yapi_id = p_yapi_id;
  RETURN jsonb_build_object('ok', TRUE, 'durum', 'iptalEdildi');
END;
$$;
REVOKE ALL ON FUNCTION app_vekalet_iptal_et(TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_vekalet_iptal_et(TEXT, TEXT, TEXT) TO service_role;

-- ============================================================================
-- 5. HAYATI BILGILER, TASINMA TALEPLERI & ORTAK ALAN KURALLARI
-- ============================================================================
CREATE OR REPLACE FUNCTION app_hayati_bilgiler_listele(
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
      'bilgiTipi', bilgi_tipi,
      'deger', deger,
      'aciklama', aciklama
    ) ORDER BY olusturulma_tarihi DESC)
    FROM yapi_hayati_bilgiler
    WHERE yapi_id = p_yapi_id
  ), '[]'::JSONB);
END;
$$;
REVOKE ALL ON FUNCTION app_hayati_bilgiler_listele(TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_hayati_bilgiler_listele(TEXT) TO service_role;

CREATE OR REPLACE FUNCTION app_tasinma_talepleri_listele(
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
      'kisiAdi', kisi_adi,
      'tasinmaTarihi', tasinma_tarihi,
      'saatAraligi', saat_araligi,
      'depozitoKurus', depozito_kurus,
      'durum', durum,
      'hasarNotu', hasar_notu
    ) ORDER BY tasinma_tarihi DESC)
    FROM tasinma_talepleri
    WHERE yapi_id = p_yapi_id
  ), '[]'::JSONB);
END;
$$;
REVOKE ALL ON FUNCTION app_tasinma_talepleri_listele(TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_tasinma_talepleri_listele(TEXT) TO service_role;

CREATE OR REPLACE FUNCTION app_tasinma_durum_guncelle(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_talep_id TEXT,
  p_durum TEXT,
  p_hasar_notu TEXT DEFAULT NULL
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF p_durum NOT IN ('bekliyor', 'onaylandi', 'reddedildi', 'tamamlandi') THEN
    RAISE EXCEPTION 'Gecersiz tasinma durumu: %', p_durum;
  END IF;
  UPDATE tasinma_talepleri
  SET durum = p_durum,
      hasar_notu = COALESCE(NULLIF(trim(p_hasar_notu), ''), hasar_notu)
  WHERE id = p_talep_id AND yapi_id = p_yapi_id;
  RETURN jsonb_build_object('ok', TRUE, 'durum', p_durum);
END;
$$;
REVOKE ALL ON FUNCTION app_tasinma_durum_guncelle(TEXT, TEXT, TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_tasinma_durum_guncelle(TEXT, TEXT, TEXT, TEXT, TEXT) TO service_role;

CREATE OR REPLACE FUNCTION app_ortak_alan_kurallari_listele(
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
      'alanAdi', alan_adi,
      'kullanimSaatleri', kullanim_saatleri,
      'kisiSiniri', kisi_siniri,
      'depozitoKurus', depozito_kurus,
      'bakimdaKapaliMi', bakimda_kapali_mi,
      'bakimNotu', bakim_notu
    ) ORDER BY alan_adi)
    FROM ortak_alan_kurallari
    WHERE yapi_id = p_yapi_id
  ), '[]'::JSONB);
END;
$$;
REVOKE ALL ON FUNCTION app_ortak_alan_kurallari_listele(TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_ortak_alan_kurallari_listele(TEXT) TO service_role;

CREATE OR REPLACE FUNCTION app_ortak_alan_bakim_degistir(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_kural_id TEXT,
  p_bakimda_kapali_mi BOOLEAN
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  UPDATE ortak_alan_kurallari
  SET bakimda_kapali_mi = p_bakimda_kapali_mi,
      guncellenme_tarihi = NOW()
  WHERE id = p_kural_id AND yapi_id = p_yapi_id;
  RETURN jsonb_build_object('ok', TRUE, 'bakimdaKapaliMi', p_bakimda_kapali_mi);
END;
$$;
REVOKE ALL ON FUNCTION app_ortak_alan_bakim_degistir(TEXT, TEXT, TEXT, BOOLEAN) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_ortak_alan_bakim_degistir(TEXT, TEXT, TEXT, BOOLEAN) TO service_role;
