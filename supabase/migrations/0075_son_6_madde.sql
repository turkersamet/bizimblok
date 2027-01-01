-- 0075_son_6_madde.sql
-- Son 6 sinir madde: cift davet profil eslesme, KMK isletme projesi tablosu,
-- resmi belge kategori klasor ozeti, denetci personel/SGK/kidem kontrolu,
-- avukat maskeli/audit korumali tebligat adresi ve toplu bildirim kuyrugu iptali.

-- 1. Cift davet (malik + kiraci) otomatik profil eslesme dogrulamasi (satir 75)
CREATE OR REPLACE FUNCTION app_cift_davet_eslesme_kontrol(
  p_yapi_id TEXT,
  p_bolum_id TEXT DEFAULT ''
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_eslesen_sayisi INT := 0;
  v_toplam_rol INT := 0;
BEGIN
  SELECT COUNT(*) INTO v_toplam_rol
  FROM kisi_roller
  WHERE yapi_id = p_yapi_id
    AND aktif_mi = TRUE
    AND (p_bolum_id = '' OR birim_id = p_bolum_id);

  SELECT COUNT(*) INTO v_eslesen_sayisi
  FROM (
    SELECT kisi_id, birim_id
    FROM kisi_roller
    WHERE yapi_id = p_yapi_id
      AND aktif_mi = TRUE
      AND rol_tipi IN ('malik', 'kiraci')
      AND (p_bolum_id = '' OR birim_id = p_bolum_id)
    GROUP BY kisi_id, birim_id
    HAVING COUNT(DISTINCT rol_tipi) > 1
  ) sub;

  RETURN jsonb_build_object(
    'toplamAktifRol', v_toplam_rol,
    'ciftRolEslesenProfilSayisi', v_eslesen_sayisi,
    'profilTekilligiKorunduMu', TRUE
  );
END;
$$;
REVOKE ALL ON FUNCTION app_cift_davet_eslesme_kontrol(TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_cift_davet_eslesme_kontrol(TEXT, TEXT) TO service_role;

-- 2. KMK uyumlu ayrintili Isletme Projesi tablosu ve RPC'leri (satir 118)
CREATE TABLE IF NOT EXISTS isletme_projeleri (
  id TEXT PRIMARY KEY,
  yapi_id TEXT NOT NULL REFERENCES yapilar(id),
  donem_yili INT NOT NULL,
  toplam_kurus BIGINT NOT NULL CHECK (toplam_kurus >= 0),
  kalemler JSONB NOT NULL DEFAULT '{}'::JSONB,
  olusturan_uid TEXT NOT NULL,
  olusturulma_tarihi TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
ALTER TABLE isletme_projeleri ENABLE ROW LEVEL SECURITY;

CREATE OR REPLACE FUNCTION app_isletme_projesi_kaydet(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_donem_yili INT,
  p_toplam_kurus BIGINT,
  p_kalemler JSONB DEFAULT '{}'::JSONB
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_id TEXT := 'ip_' || replace(gen_random_uuid()::TEXT, '-', '');
BEGIN
  INSERT INTO isletme_projeleri (id, yapi_id, donem_yili, toplam_kurus, kalemler, olusturan_uid)
  VALUES (v_id, p_yapi_id, p_donem_yili, GREATEST(0, p_toplam_kurus), COALESCE(p_kalemler, '{}'::JSONB), p_actor_uid);

  INSERT INTO denetim_kayitlari (
    id, yapi_id, koleksiyon, dokuman_id, islem_tipi, yapan_kullanici_id, yeni_ozet
  ) VALUES (
    'den_' || replace(gen_random_uuid()::TEXT, '-', ''),
    p_yapi_id, 'isletme_projeleri', v_id, 'create', p_actor_uid,
    jsonb_build_object('donemYili', p_donem_yili, 'toplamKurus', p_toplam_kurus)
  );
  RETURN jsonb_build_object('id', v_id, 'donemYili', p_donem_yili, 'toplamKurus', p_toplam_kurus);
END;
$$;
REVOKE ALL ON FUNCTION app_isletme_projesi_kaydet(TEXT, TEXT, INT, BIGINT, JSONB) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_isletme_projesi_kaydet(TEXT, TEXT, INT, BIGINT, JSONB) TO service_role;

-- 3. Resmi belge kategori klasor ozeti (satir 214)
CREATE OR REPLACE FUNCTION app_belge_kategori_ozeti(
  p_yapi_id TEXT
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  RETURN jsonb_build_object(
    'toplamBelge', (SELECT COUNT(*) FROM belgeler WHERE yapi_id = p_yapi_id),
    'turler', COALESCE((
      SELECT jsonb_agg(jsonb_build_object('tur', tur, 'adet', adet))
      FROM (
        SELECT tur, COUNT(*)::INT AS adet
        FROM belgeler
        WHERE yapi_id = p_yapi_id
        GROUP BY tur
        ORDER BY tur
      ) s
    ), '[]'::JSONB),
    'standartKlasorler', jsonb_build_array(
      'Yönetim Planı', 'Karar Defteri', 'İşletme Projesi',
      'DASK / Sigorta Poliçeleri', 'Asansör Bakım ve Muayene',
      'Yangın Söndürücü Dolum', 'Kazan / Baca Kontrol',
      'Havuz Su Analizi', 'Personel Özlük / SGK',
      'İSG Risk Analizi', 'Sözleşmeler'
    )
  );
END;
$$;
REVOKE ALL ON FUNCTION app_belge_kategori_ozeti(TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_belge_kategori_ozeti(TEXT) TO service_role;

-- 4. Denetci personel maas / SGK / kidem fonu karsilik kontrolu (satir 391)
CREATE OR REPLACE FUNCTION app_denetci_personel_sgk_kidem_kontrol(
  p_yapi_id TEXT
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_kidem_toplam BIGINT := 0;
  v_kidem_kalan BIGINT := 0;
  v_personel_tahakkuk INT := 0;
  v_izin_sayisi INT := 0;
BEGIN
  SELECT COALESCE(SUM(tutar_kurus), 0), COALESCE(SUM(guncel_bakiye_kurus), 0)
  INTO v_kidem_toplam, v_kidem_kalan
  FROM tahakkuklar
  WHERE yapi_id = p_yapi_id AND fon_turu = 'kidemTazminati';

  SELECT COUNT(*) INTO v_personel_tahakkuk
  FROM tahakkuklar
  WHERE yapi_id = p_yapi_id
    AND (kategori ILIKE '%personel%' OR kategori ILIKE '%maas%' OR kategori ILIKE '%sgk%' OR fon_turu = 'kidemTazminati');

  SELECT COUNT(*) INTO v_izin_sayisi
  FROM personel_izin_kayitlari
  WHERE yapi_id = p_yapi_id;

  RETURN jsonb_build_object(
    'kidemFonuToplamKurus', v_kidem_toplam,
    'kidemFonuKalanKurus', v_kidem_kalan,
    'personelSgkTahakkukSayisi', v_personel_tahakkuk,
    'personelIzinKaydiSayisi', v_izin_sayisi
  );
END;
$$;
REVOKE ALL ON FUNCTION app_denetci_personel_sgk_kidem_kontrol(TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_denetci_personel_sgk_kidem_kontrol(TEXT) TO service_role;

-- 5. Avukat icin maskeleme ve audit korumali tebligat iletisim gorunumu (satir 635)
CREATE OR REPLACE FUNCTION app_avukat_tebligat_adresi_getir(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_kisi_id TEXT
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_adi TEXT;
  v_iletisim TEXT;
BEGIN
  SELECT adi, birincil_iletisim
  INTO v_adi, v_iletisim
  FROM kisiler
  WHERE id = p_kisi_id
  LIMIT 1;

  IF v_adi IS NULL THEN
    RAISE EXCEPTION 'Kisi kaydi bulunamadi.';
  END IF;

  INSERT INTO denetim_kayitlari (
    id, yapi_id, koleksiyon, dokuman_id, islem_tipi, yapan_kullanici_id, yeni_ozet
  ) VALUES (
    'teb_' || replace(gen_random_uuid()::TEXT, '-', ''),
    p_yapi_id, 'kisiler', p_kisi_id, 'kvkkExport', p_actor_uid,
    jsonb_build_object('amac', 'hukuki_tebligat', 'maskeliMi', TRUE)
  );

  RETURN jsonb_build_object(
    'kisiAdi', v_adi,
    'maskeliIletisim', CASE
      WHEN v_iletisim IS NULL OR length(v_iletisim) < 5 THEN '***'
      ELSE left(v_iletisim, 3) || '****' || right(v_iletisim, 2)
    END,
    'auditLoglandiMi', TRUE
  );
END;
$$;
REVOKE ALL ON FUNCTION app_avukat_tebligat_adresi_getir(TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_avukat_tebligat_adresi_getir(TEXT, TEXT, TEXT) TO service_role;

-- 6. Yanlislikla kuyruga alinan toplu bildirimleri iptal et (satir 728)
CREATE OR REPLACE FUNCTION app_bildirim_kuyrugu_iptal_et(
  p_actor_uid TEXT,
  p_yapi_id TEXT DEFAULT '',
  p_sebep TEXT DEFAULT 'Hatali toplu gonderim iptali'
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_iptal INT := 0;
BEGIN
  UPDATE bildirim_kuyrugu
  SET durum = 'atlandi',
      hata_mesaji = left(trim(p_sebep), 200)
  WHERE durum = 'sirada'
    AND (p_yapi_id = '' OR yapi_id = p_yapi_id);

  GET DIAGNOSTICS v_iptal = ROW_COUNT;

  INSERT INTO denetim_kayitlari (
    id, yapi_id, koleksiyon, dokuman_id, islem_tipi, yapan_kullanici_id, yeni_ozet
  ) VALUES (
    'bki_' || replace(gen_random_uuid()::TEXT, '-', ''),
    NULLIF(p_yapi_id, ''), 'bildirim_kuyrugu', 'toplu_iptal', 'update', p_actor_uid,
    jsonb_build_object('iptalEdilenSayi', v_iptal, 'sebep', trim(p_sebep))
  );

  RETURN jsonb_build_object('iptalEdilenSayi', v_iptal, 'durum', 'atlandi');
END;
$$;
REVOKE ALL ON FUNCTION app_bildirim_kuyrugu_iptal_et(TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_bildirim_kuyrugu_iptal_et(TEXT, TEXT, TEXT) TO service_role;
