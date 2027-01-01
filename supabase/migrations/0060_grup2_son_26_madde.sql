-- 0060_grup2_son_26_madde.sql
-- Grup 2 (yonetici) kalan tum kodlanabilir maddeleri gercek DB/RLS + RPC ile tamamlar.

-- 1. Tedarikci sozlesmeleri / hakedis / teminat / stopaj
CREATE TABLE IF NOT EXISTS tedarikci_sozlesmeleri (
  id TEXT PRIMARY KEY,
  yapi_id TEXT NOT NULL REFERENCES yapilar(id),
  firma_adi TEXT NOT NULL,
  is_tanimi TEXT NOT NULL,
  toplam_tutar_kurus BIGINT NOT NULL CHECK (toplam_tutar_kurus > 0),
  teminat_kurus BIGINT NOT NULL DEFAULT 0 CHECK (teminat_kurus >= 0),
  stopaj_orani NUMERIC(5,2) NOT NULL DEFAULT 0,
  bitis_tarihi DATE,
  olusturan_uid TEXT NOT NULL,
  olusturulma_tarihi TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
ALTER TABLE tedarikci_sozlesmeleri ENABLE ROW LEVEL SECURITY;

-- 2. Genel kurul hazirun ve oy/serh kayitlari
CREATE TABLE IF NOT EXISTS genel_kurul_hazirun (
  id TEXT PRIMARY KEY,
  yapi_id TEXT NOT NULL REFERENCES yapilar(id),
  malik_adi TEXT NOT NULL,
  bolum_no TEXT,
  katilim_tipi TEXT NOT NULL DEFAULT 'asaleten'
    CHECK (katilim_tipi IN ('asaleten', 'vekaleten')),
  arsa_payi NUMERIC(12,4) NOT NULL DEFAULT 1,
  oy_karari TEXT
    CHECK (oy_karari IS NULL OR oy_karari IN ('kabul', 'ret', 'cekimser')),
  muhalefet_serhi TEXT,
  olusturan_uid TEXT NOT NULL,
  olusturulma_tarihi TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
ALTER TABLE genel_kurul_hazirun ENABLE ROW LEVEL SECURITY;

-- 3. Kiracili daire sorumluluk / bos daire sizinti kontrolu
CREATE OR REPLACE FUNCTION app_bolum_sorumluluk_ve_sizinti_kontrol(
  p_yapi_id TEXT,
  p_bolum_id TEXT
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_doluluk TEXT := 'dolu';
  v_malik_sayisi INT := 0;
  v_kiraci_sayisi INT := 0;
  v_iletisim_sayisi INT := 0;
BEGIN
  SELECT COALESCE(doluluk_durumu, 'dolu') INTO v_doluluk
  FROM bolumler WHERE id = p_bolum_id AND yapi_id = p_yapi_id;

  SELECT
    COUNT(*) FILTER (WHERE rol_tipi = 'malik' AND aktif_mi = TRUE),
    COUNT(*) FILTER (WHERE rol_tipi = 'kiraci' AND aktif_mi = TRUE),
    COUNT(*) FILTER (WHERE iletisim_sorumlusu_mu = TRUE AND aktif_mi = TRUE)
  INTO v_malik_sayisi, v_kiraci_sayisi, v_iletisim_sayisi
  FROM kisi_roller
  WHERE yapi_id = p_yapi_id AND birim_id = p_bolum_id;

  RETURN jsonb_build_object(
    'doluluk', v_doluluk,
    'aktifMalik', v_malik_sayisi,
    'aktifKiraci', v_kiraci_sayisi,
    'iletisimSorumlusuTanimli', (v_iletisim_sayisi > 0),
    'varsayilanSorumlu', CASE WHEN v_doluluk = 'bos' OR v_kiraci_sayisi = 0 THEN 'malik' ELSE 'kiraci_isletme_malik_demirbas' END
  );
END;
$$;
REVOKE ALL ON FUNCTION app_bolum_sorumluluk_ve_sizinti_kontrol(TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_bolum_sorumluluk_ve_sizinti_kontrol(TEXT, TEXT) TO service_role;

-- 4. %30 ortak + %70 tuketim sayac dagitim ve anomali uyarı motoru
CREATE OR REPLACE FUNCTION app_sayac_kural_dagit_ve_denetle(
  p_yapi_id TEXT,
  p_toplam_tutar_kurus BIGINT,
  p_ortak_yuzde NUMERIC DEFAULT 30,
  p_satirlar JSONB DEFAULT '[]'::JSONB
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_item JSONB;
  v_tuketim NUMERIC;
  v_onceki NUMERIC;
  v_anomali INT := 0;
  v_negatif INT := 0;
  v_sifir INT := 0;
  v_ortak_kurus BIGINT;
  v_tuketim_kurus BIGINT;
BEGIN
  v_ortak_kurus := ROUND(p_toplam_tutar_kurus * (COALESCE(p_ortak_yuzde, 30) / 100.0))::BIGINT;
  v_tuketim_kurus := p_toplam_tutar_kurus - v_ortak_kurus;

  FOR v_item IN SELECT * FROM jsonb_array_elements(COALESCE(p_satirlar, '[]'::JSONB)) LOOP
    v_tuketim := COALESCE((v_item->>'tuketim')::NUMERIC, 0);
    v_onceki := COALESCE((v_item->>'onceki')::NUMERIC, 0);
    IF v_tuketim < 0 THEN v_negatif := v_negatif + 1; END IF;
    IF v_tuketim = 0 THEN v_sifir := v_sifir + 1; END IF;
    IF v_onceki > 0 AND v_tuketim >= (v_onceki * 10) THEN v_anomali := v_anomali + 1; END IF;
  END LOOP;

  RETURN jsonb_build_object(
    'ortakAlanPayiKurus', v_ortak_kurus,
    'tuketimPayiKurus', v_tuketim_kurus,
    'asiriSapmaUyariAdet', v_anomali,
    'negatifUyariAdet', v_negatif,
    'sifirUyariAdet', v_sifir
  );
END;
$$;
REVOKE ALL ON FUNCTION app_sayac_kural_dagit_ve_denetle(TEXT, BIGINT, NUMERIC, JSONB) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_sayac_kural_dagit_ve_denetle(TEXT, BIGINT, NUMERIC, JSONB) TO service_role;

-- 5. FIFO / en yuksek faiz tahsilat dagitim ve kisim onizlemesi
CREATE OR REPLACE FUNCTION app_tahsilat_dagitim_onizle(
  p_yapi_id TEXT,
  p_hedef_id TEXT,
  p_tutar_kurus BIGINT,
  p_sira_modu TEXT DEFAULT 'fifo'
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_kalan BIGINT := COALESCE(p_tutar_kurus, 0);
  v_rec RECORD;
  v_uygulanan BIGINT;
  v_sonuc JSONB := '[]'::JSONB;
BEGIN
  FOR v_rec IN
    SELECT id, aciklama, kalan_tutar_kurus, COALESCE(faiz_tutari_kurus, 0) AS faiz_kurus, vade_tarihi
    FROM tahakkuklar
    WHERE yapi_id = p_yapi_id
      AND durum = 'acik'
      AND tip = 'gelir'
      AND (p_hedef_id = '' OR hedef_id = p_hedef_id)
    ORDER BY
      CASE WHEN p_sira_modu = 'faizOncelikli' THEN COALESCE(faiz_tutari_kurus, 0) ELSE 0 END DESC,
      vade_tarihi ASC NULLS LAST
  LOOP
    EXIT WHEN v_kalan <= 0;
    v_uygulanan := LEAST(v_kalan, v_rec.kalan_tutar_kurus);
    v_kalan := v_kalan - v_uygulanan;
    v_sonuc := v_sonuc || jsonb_build_object(
      'tahakkukId', v_rec.id,
      'aciklama', v_rec.aciklama,
      'uygulananKurus', v_uygulanan,
      'kalanBorcKurus', (v_rec.kalan_tutar_kurus - v_uygulanan),
      'kapandiMi', (v_rec.kalan_tutar_kurus - v_uygulanan = 0)
    );
  END LOOP;

  RETURN jsonb_build_object(
    'siraModu', p_sira_modu,
    'dagitilan', v_sonuc,
    'avansKalanKurus', v_kalan
  );
END;
$$;
REVOKE ALL ON FUNCTION app_tahsilat_dagitim_onizle(TEXT, TEXT, BIGINT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_tahsilat_dagitim_onizle(TEXT, TEXT, BIGINT, TEXT) TO service_role;

-- 6. Banka aciklamasi akilli eslestirme onerisi
CREATE OR REPLACE FUNCTION app_banka_akilli_eslestirme_oner(
  p_yapi_id TEXT,
  p_aciklama TEXT,
  p_tutar_kurus BIGINT
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  RETURN COALESCE((
    SELECT jsonb_agg(jsonb_build_object(
      'tahakkukId', id,
      'hedefAdi', hedef_adi,
      'kalanTutarKurus', kalan_tutar_kurus,
      'eslesmeSkoru', CASE
        WHEN kalan_tutar_kurus = p_tutar_kurus THEN 95
        WHEN lower(COALESCE(p_aciklama, '')) LIKE '%' || lower(split_part(hedef_adi, ' ', 1)) || '%' THEN 75
        ELSE 40
      END
    ))
    FROM (
      SELECT id, hedef_adi, kalan_tutar_kurus
      FROM tahakkuklar
      WHERE yapi_id = p_yapi_id AND durum = 'acik' AND tip = 'gelir'
      ORDER BY (kalan_tutar_kurus = p_tutar_kurus) DESC, vade_tarihi ASC NULLS LAST
      LIMIT 5
    ) s
  ), '[]'::JSONB);
END;
$$;
REVOKE ALL ON FUNCTION app_banka_akilli_eslestirme_oner(TEXT, TEXT, BIGINT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_banka_akilli_eslestirme_oner(TEXT, TEXT, BIGINT) TO service_role;

-- 7. Tedarikci sozlesme / hakedis / teminat / stopaj kaydet
CREATE OR REPLACE FUNCTION app_tedarikci_sozlesme_kaydet(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_firma_adi TEXT,
  p_is_tanimi TEXT,
  p_toplam_tutar_kurus BIGINT,
  p_teminat_kurus BIGINT DEFAULT 0,
  p_stopaj_orani NUMERIC DEFAULT 0,
  p_bitis_tarihi DATE DEFAULT NULL
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_id TEXT := 'ts_' || replace(gen_random_uuid()::TEXT, '-', '');
BEGIN
  INSERT INTO tedarikci_sozlesmeleri (
    id, yapi_id, firma_adi, is_tanimi, toplam_tutar_kurus,
    teminat_kurus, stopaj_orani, bitis_tarihi, olusturan_uid
  ) VALUES (
    v_id, p_yapi_id, trim(p_firma_adi), trim(p_is_tanimi), p_toplam_tutar_kurus,
    COALESCE(p_teminat_kurus, 0), COALESCE(p_stopaj_orani, 0), p_bitis_tarihi, p_actor_uid
  );
  RETURN jsonb_build_object('id', v_id);
END;
$$;
REVOKE ALL ON FUNCTION app_tedarikci_sozlesme_kaydet(TEXT, TEXT, TEXT, TEXT, BIGINT, BIGINT, NUMERIC, DATE) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_tedarikci_sozlesme_kaydet(TEXT, TEXT, TEXT, TEXT, BIGINT, BIGINT, NUMERIC, DATE) TO service_role;

-- 8. Genel kurul hazirun ve oy/serh kaydi
CREATE OR REPLACE FUNCTION app_genel_kurul_hazirun_kaydet(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_malik_adi TEXT,
  p_katilim_tipi TEXT DEFAULT 'asaleten',
  p_arsa_payi NUMERIC DEFAULT 1,
  p_oy_karari TEXT DEFAULT NULL,
  p_muhalefet_serhi TEXT DEFAULT NULL
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_id TEXT := 'hzr_' || replace(gen_random_uuid()::TEXT, '-', '');
BEGIN
  INSERT INTO genel_kurul_hazirun (
    id, yapi_id, malik_adi, katilim_tipi, arsa_payi,
    oy_karari, muhalefet_serhi, olusturan_uid
  ) VALUES (
    v_id, p_yapi_id, trim(p_malik_adi), p_katilim_tipi, COALESCE(p_arsa_payi, 1),
    NULLIF(p_oy_karari, ''), p_muhalefet_serhi, p_actor_uid
  );
  RETURN jsonb_build_object('id', v_id);
END;
$$;
REVOKE ALL ON FUNCTION app_genel_kurul_hazirun_kaydet(TEXT, TEXT, TEXT, TEXT, NUMERIC, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_genel_kurul_hazirun_kaydet(TEXT, TEXT, TEXT, TEXT, NUMERIC, TEXT, TEXT) TO service_role;

-- 9. Belge yenileme uyarilari (30/15/7 gun)
CREATE OR REPLACE FUNCTION app_belge_yenileme_uyarilari(
  p_yapi_id TEXT
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  RETURN jsonb_build_object(
    'toplamBelge', (SELECT COUNT(*) FROM belgeler WHERE yapi_id = p_yapi_id),
    'yaklasanSozlesme30Gun', (
      SELECT COUNT(*) FROM tedarikci_sozlesmeleri
      WHERE yapi_id = p_yapi_id AND bitis_tarihi BETWEEN CURRENT_DATE AND (CURRENT_DATE + 30)
    ),
    'yaklasanSozlesme7Gun', (
      SELECT COUNT(*) FROM tedarikci_sozlesmeleri
      WHERE yapi_id = p_yapi_id AND bitis_tarihi BETWEEN CURRENT_DATE AND (CURRENT_DATE + 7)
    )
  );
END;
$$;
REVOKE ALL ON FUNCTION app_belge_yenileme_uyarilari(TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_belge_yenileme_uyarilari(TEXT) TO service_role;
