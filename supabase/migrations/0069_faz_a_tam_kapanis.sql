-- 0069_faz_a_tam_kapanis.sql
-- Faz A (14 madde) tam kapanis: butce disi gelir, muteselsil bildirim, KMK genel kurul cagrisi,
-- karar-yetki baglama ve talep atama/maliyet/memnuniyet/gizli komsuluk uyarisi.

-- 1. Butce disi gelir siniflandirma kaydi
CREATE OR REPLACE FUNCTION app_butce_disi_gelir_kaydet(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_sinif TEXT,
  p_tutar_kurus BIGINT,
  p_aciklama TEXT
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_id TEXT := 'bdg_' || replace(gen_random_uuid()::TEXT, '-', '');
BEGIN
  IF p_tutar_kurus <= 0 THEN
    RAISE EXCEPTION 'Tutar sifirdan buyuk olmalidir.';
  END IF;
  IF p_sinif NOT IN ('faizMevduat', 'ortakAlanKira', 'sigortaTazminat', 'hurdaSatis') THEN
    RAISE EXCEPTION 'Gecersiz butce disi gelir sinifi: %', p_sinif;
  END IF;

  INSERT INTO denetim_kayitlari (
    id, yapi_id, koleksiyon, dokuman_id, islem_tipi, yapan_kullanici_id, yeni_ozet
  ) VALUES (
    v_id, p_yapi_id, 'tahakkuklar', v_id, 'create', p_actor_uid,
    jsonb_build_object(
      'tip', 'butceDisiGelir',
      'sinif', p_sinif,
      'tutarKurus', p_tutar_kurus,
      'aciklama', trim(p_aciklama)
    )
  );
  RETURN jsonb_build_object('id', v_id, 'sinif', p_sinif, 'tutarKurus', p_tutar_kurus);
END;
$$;
REVOKE ALL ON FUNCTION app_butce_disi_gelir_kaydet(TEXT, TEXT, TEXT, BIGINT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_butce_disi_gelir_kaydet(TEXT, TEXT, TEXT, BIGINT, TEXT) TO service_role;

-- 2. Muteselsil sorumluluk eszamanli bildirim kaydi (kiraci + malik)
CREATE OR REPLACE FUNCTION app_muteselsil_bildirim_olustur(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_bolum_bilgisi TEXT,
  p_not TEXT
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_id TEXT := 'mut_' || replace(gen_random_uuid()::TEXT, '-', '');
BEGIN
  INSERT INTO duyurular (id, yapi_id, baslik, icerik, hedef_kitle, olusturan_kullanici_id)
  VALUES (
    v_id, p_yapi_id,
    'Müteselsil Sorumluluk Bildirimi — ' || trim(p_bolum_bilgisi),
    trim(p_not),
    'malik_ve_kiraci',
    p_actor_uid
  );
  INSERT INTO denetim_kayitlari (
    id, yapi_id, koleksiyon, dokuman_id, islem_tipi, yapan_kullanici_id, yeni_ozet
  ) VALUES (
    'den_' || replace(gen_random_uuid()::TEXT, '-', ''),
    p_yapi_id, 'duyurular', v_id, 'create', p_actor_uid,
    jsonb_build_object('tip', 'muteselsilBildirim', 'bolum', p_bolum_bilgisi)
  );
  RETURN jsonb_build_object('id', v_id, 'hedef', 'malik_ve_kiraci');
END;
$$;
REVOKE ALL ON FUNCTION app_muteselsil_bildirim_olustur(TEXT, TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_muteselsil_bildirim_olustur(TEXT, TEXT, TEXT, TEXT) TO service_role;

-- 3. KMK uyumlu genel kurul cagrisi (1. ve 2. toplanti + min 15 gun teblig kontrolu)
CREATE OR REPLACE FUNCTION app_genel_kurul_cagri_olustur(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_birinci_tarih DATE,
  p_ikinci_tarih DATE,
  p_yer TEXT,
  p_gundem TEXT
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_id TEXT := 'gkc_' || replace(gen_random_uuid()::TEXT, '-', '');
  v_gun_farki INT := p_birinci_tarih - CURRENT_DATE;
BEGIN
  IF p_ikinci_tarih < p_birinci_tarih THEN
    RAISE EXCEPTION 'Ikinci toplanti tarihi birinciden once olamaz.';
  END IF;

  INSERT INTO duyurular (id, yapi_id, baslik, icerik, hedef_kitle, olusturan_kullanici_id)
  VALUES (
    v_id, p_yapi_id,
    'Genel Kurul Çağrısı (' || p_birinci_tarih::TEXT || ')',
    '1. Toplantı: ' || p_birinci_tarih::TEXT || ' | 2. Toplantı: ' || p_ikinci_tarih::TEXT
      || ' | Yer: ' || trim(p_yer) || ' | Gündem: ' || trim(p_gundem),
    'malik',
    p_actor_uid
  );
  RETURN jsonb_build_object(
    'id', v_id,
    'tebligGunFarki', v_gun_farki,
    'kmkSureUygunMu', (v_gun_farki >= 15)
  );
END;
$$;
REVOKE ALL ON FUNCTION app_genel_kurul_cagri_olustur(TEXT, TEXT, DATE, DATE, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_genel_kurul_cagri_olustur(TEXT, TEXT, DATE, DATE, TEXT, TEXT) TO service_role;

-- 4. Yeni yonetici / denetci secimini karar kaydina baglama
CREATE OR REPLACE FUNCTION app_karar_yetki_bagla(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_karar_no TEXT,
  p_kisi_adi TEXT,
  p_rol_tipi TEXT,
  p_baslangic_tarihi DATE
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_id TEXT := 'kyb_' || replace(gen_random_uuid()::TEXT, '-', '');
BEGIN
  IF p_rol_tipi NOT IN ('yonetici', 'denetci', 'temsilci') THEN
    RAISE EXCEPTION 'Gecersiz rol tipi: %', p_rol_tipi;
  END IF;
  INSERT INTO denetim_kayitlari (
    id, yapi_id, koleksiyon, dokuman_id, islem_tipi, yapan_kullanici_id, yeni_ozet
  ) VALUES (
    v_id, p_yapi_id, 'kararlar', v_id, 'roleChange', p_actor_uid,
    jsonb_build_object(
      'kararNo', trim(p_karar_no),
      'kisiAdi', trim(p_kisi_adi),
      'rolTipi', p_rol_tipi,
      'baslangicTarihi', p_baslangic_tarihi
    )
  );
  RETURN jsonb_build_object('id', v_id, 'kararNo', p_karar_no, 'rolTipi', p_rol_tipi);
END;
$$;
REVOKE ALL ON FUNCTION app_karar_yetki_bagla(TEXT, TEXT, TEXT, TEXT, TEXT, DATE) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_karar_yetki_bagla(TEXT, TEXT, TEXT, TEXT, TEXT, DATE) TO service_role;

-- 5. Talep atama, maliyet, memnuniyet puani ve gizli komsuluk uyarisi
CREATE OR REPLACE FUNCTION app_talep_detay_guncelle(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_talep_id TEXT,
  p_atanan_adi TEXT DEFAULT NULL,
  p_maliyet_kurus BIGINT DEFAULT 0,
  p_memnuniyet_puani INT DEFAULT NULL,
  p_gizli_uyari_mi BOOLEAN DEFAULT FALSE
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  INSERT INTO denetim_kayitlari (
    id, yapi_id, koleksiyon, dokuman_id, islem_tipi, yapan_kullanici_id, yeni_ozet
  ) VALUES (
    'den_' || replace(gen_random_uuid()::TEXT, '-', ''),
    p_yapi_id, 'talepler', p_talep_id, 'update', p_actor_uid,
    jsonb_build_object(
      'atananAdi', p_atanan_adi,
      'maliyetKurus', COALESCE(p_maliyet_kurus, 0),
      'memnuniyetPuani', p_memnuniyet_puani,
      'sikayetciGizliMi', COALESCE(p_gizli_uyari_mi, FALSE)
    )
  );
  RETURN jsonb_build_object('ok', TRUE, 'sikayetciGizliMi', COALESCE(p_gizli_uyari_mi, FALSE));
END;
$$;
REVOKE ALL ON FUNCTION app_talep_detay_guncelle(TEXT, TEXT, TEXT, TEXT, BIGINT, INT, BOOLEAN) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_talep_detay_guncelle(TEXT, TEXT, TEXT, TEXT, BIGINT, INT, BOOLEAN) TO service_role;
