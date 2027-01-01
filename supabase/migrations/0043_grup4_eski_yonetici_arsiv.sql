-- =============================================================================
-- Bizim Blok — Grup 4: Eski Yönetici Salt-Okunur Dönem Arşivi RPC'si
-- Kaynak: docs/09-use-cases.md §4, docs/10-ideal-ui-architecture.md §5.3
-- Güvenlik: Canlı kasa/banka bakiyesi, güncel avans havuzu ve yeni sakin
--           verilerini KESİNLİKLE döndürmez; yalnızca [baslangic, bitis) görev
--           dönemine ait kayıtları salt-okunur ve maskeli olarak verir.
-- =============================================================================

CREATE OR REPLACE FUNCTION app_eski_yonetici_donem_ozeti(
  p_actor_uid TEXT,
  p_yapi_id TEXT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_yetki RECORD;
  v_donemler JSONB;
  v_donem RECORD;
  v_tahakkuk_adet INT := 0;
  v_tahsilat_adet INT := 0;
  v_denetim_adet INT := 0;
  v_dava_adet INT := 0;
  v_cooling_off BOOLEAN := FALSE;
  v_tahakkuk_ozet JSONB := '[]'::JSONB;
  v_denetim_ozet JSONB := '[]'::JSONB;
BEGIN
  SELECT * INTO v_yetki
  FROM yapi_yetkileri
  WHERE auth_uid = p_actor_uid AND yapi_id = p_yapi_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'YETKI_YOK: bu yapıya ait görev dönemi kaydınız bulunamadı';
  END IF;

  v_donemler := COALESCE(v_yetki.gorev_donemleri, '[]'::JSONB);
  v_cooling_off := (NOT v_yetki.yonetici_aktif_mi) AND ('denetci' = ANY(COALESCE(v_yetki.aktif_roller, '{}'::TEXT[])));

  FOR v_donem IN
    SELECT
      (d ->> 'baslangic')::TIMESTAMPTZ AS baslangic,
      NULLIF(d ->> 'bitis', '')::TIMESTAMPTZ AS bitis
    FROM jsonb_array_elements(v_donemler) AS d
  LOOP
    SELECT count(*) INTO v_tahakkuk_adet
    FROM tahakkuklar t
    WHERE t.yapi_id = p_yapi_id
      AND t.olusturulma_tarihi >= v_donem.baslangic
      AND (v_donem.bitis IS NULL OR t.olusturulma_tarihi < v_donem.bitis);

    SELECT count(*) INTO v_tahsilat_adet
    FROM tahsilatlar s
    WHERE s.yapi_id = p_yapi_id
      AND s.olusturulma_tarihi >= v_donem.baslangic
      AND (v_donem.bitis IS NULL OR s.olusturulma_tarihi < v_donem.bitis);

    SELECT count(*) INTO v_denetim_adet
    FROM denetim_kayitlari l
    WHERE l.yapi_id = p_yapi_id
      AND l.olusturulma_tarihi >= v_donem.baslangic
      AND (v_donem.bitis IS NULL OR l.olusturulma_tarihi < v_donem.bitis);

    SELECT count(*) INTO v_dava_adet
    FROM davalar dv
    WHERE dv.yapi_id = p_yapi_id
      AND dv.olusturulma_tarihi >= v_donem.baslangic
      AND (v_donem.bitis IS NULL OR dv.olusturulma_tarihi < v_donem.bitis);

    SELECT COALESCE(jsonb_agg(sub), '[]'::JSONB) INTO v_tahakkuk_ozet
    FROM (
      SELECT t.id, t.aciklama, t.tutar_kurus AS "tutarKurus",
             t.aktif_mi AS "acikMi", t.olusturulma_tarihi AS "dogumTarihi"
      FROM tahakkuklar t
      WHERE t.yapi_id = p_yapi_id
        AND t.olusturulma_tarihi >= v_donem.baslangic
        AND (v_donem.bitis IS NULL OR t.olusturulma_tarihi < v_donem.bitis)
      ORDER BY t.olusturulma_tarihi DESC
      LIMIT 25
    ) sub;

    SELECT COALESCE(jsonb_agg(sub), '[]'::JSONB) INTO v_denetim_ozet
    FROM (
      SELECT l.id, l.islem_tipi AS "islemTipi", l.koleksiyon,
             l.olusturulma_tarihi AS "tarih",
             mask_sensitive_fields(COALESCE(l.yeni_ozet, '{}'::JSONB)) AS "ozet"
      FROM denetim_kayitlari l
      WHERE l.yapi_id = p_yapi_id
        AND l.olusturulma_tarihi >= v_donem.baslangic
        AND (v_donem.bitis IS NULL OR l.olusturulma_tarihi < v_donem.bitis)
      ORDER BY l.olusturulma_tarihi DESC
      LIMIT 25
    ) sub;
  END LOOP;

  RETURN jsonb_build_object(
    'ok', TRUE,
    'saltOkunurMu', TRUE,
    'yoneticiAktifMi', v_yetki.yonetici_aktif_mi,
    'coolingOffUyarisi', v_cooling_off,
    'canliBakiyeGosterilirMi', FALSE,
    'gorevDonemleri', v_donemler,
    'tahakkukAdet', v_tahakkuk_adet,
    'tahsilatAdet', v_tahsilat_adet,
    'denetimAdet', v_denetim_adet,
    'davaAdet', v_dava_adet,
    'tahakkukOzet', v_tahakkuk_ozet,
    'denetimOzet', v_denetim_ozet
  );
END;
$$;

REVOKE ALL ON FUNCTION app_eski_yonetici_donem_ozeti(TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_eski_yonetici_donem_ozeti(TEXT, TEXT) TO service_role;
