-- 0079_komuta_ozeti_alt_birim_rollup.sql
-- app_yapi_komuta_ozeti: Seçili yapı + yetkili alt birimlerin (blok/tesis) toplamını döner.
-- Güvenlik: Harici Yönetim (yonetici_aktif_mi = FALSE) olan izole alt bloklar toplama DAHİL EDİLMEZ.

CREATE OR REPLACE FUNCTION app_yapi_komuta_ozeti(
  p_actor_uid TEXT,
  p_yapi_id TEXT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_yetkili BOOLEAN := FALSE;
  v_is_sistem BOOLEAN := FALSE;
  v_yapi_idleri TEXT[] := ARRAY[p_yapi_id];
  v_alt_idler TEXT[] := '{}';
  v_bugun DATE := (NOW() AT TIME ZONE 'Europe/Istanbul')::DATE;
  v_donem_bas DATE := date_trunc('month', NOW() AT TIME ZONE 'Europe/Istanbul')::DATE;
  v_toplam_tahakkuk BIGINT := 0;
  v_kalan_tahakkuk BIGINT := 0;
  v_tahsil_edilen BIGINT := 0;
  v_tahsilat_yuzde INT := 0;
  v_toplam_bolum INT := 0;
  v_borcsuz_bolum INT := 0;
  v_bekleyen_dekont INT := 0;
  v_acil_talep INT := 0;
  v_acik_talep INT := 0;
  v_y1_30 BIGINT := 0;
  v_y31_60 BIGINT := 0;
  v_y61_90 BIGINT := 0;
  v_y90_plus BIGINT := 0;
  v_butce JSONB := '[]'::JSONB;
  v_surecler JSONB := '[]'::JSONB;
  v_aylik_periyodik_gider BIGINT := 0;
  v_aylik_periyodik_gelir BIGINT := 0;
  v_nakit_akis JSONB := '[]'::JSONB;
  v_kalan_gun INT;
BEGIN
  IF p_actor_uid IS NULL OR btrim(p_actor_uid) = '' THEN
    RAISE EXCEPTION 'OTURUM_GEREKLI';
  END IF;

  SELECT EXISTS (
    SELECT 1 FROM sistem_yoneticileri s
     WHERE s.auth_uid = p_actor_uid AND s.aktif_mi = TRUE
  ) INTO v_is_sistem;

  v_yetkili := v_is_sistem OR EXISTS (
    SELECT 1 FROM yapi_yetkileri yy
     WHERE yy.auth_uid = p_actor_uid
       AND yy.yapi_id = p_yapi_id
       AND (yy.yonetici_aktif_mi = TRUE OR yy.aktif_roller && ARRAY['denetci', 'temsilci'])
  );

  IF NOT v_yetkili THEN
    RAISE EXCEPTION 'YETKI_YOK';
  END IF;

  -- Alt birimler (Harici Yönetim izolasyonu korunarak)
  SELECT COALESCE(array_agg(DISTINCT y.id), '{}')
    INTO v_alt_idler
    FROM yapilar y
   WHERE y.ust_yapi_id = p_yapi_id
     AND y.aktif_mi = TRUE
     AND (
       v_is_sistem
       OR (
         COALESCE((y.ayarlar->>'hariciYonetim')::BOOLEAN, FALSE) = FALSE
         AND EXISTS (
           SELECT 1 FROM yapi_yetkileri yy
            WHERE yy.auth_uid = p_actor_uid
              AND yy.yapi_id = y.id
              AND (yy.yonetici_aktif_mi = TRUE OR yy.aktif_roller && ARRAY['denetci', 'temsilci'])
         )
       )
     );

  v_yapi_idleri := v_yapi_idleri || v_alt_idler;

  -- Bu ay gelir tahakkukları & tahsilat oranı
  SELECT
    COALESCE(SUM(t.tutar_kurus), 0),
    COALESCE(SUM(t.guncel_bakiye_kurus), 0)
    INTO v_toplam_tahakkuk, v_kalan_tahakkuk
    FROM tahakkuklar t
   WHERE t.yapi_id = ANY(v_yapi_idleri)
     AND t.ters_kayit_mi = FALSE
     AND t.ters_kayitla_kapatildi_mi = FALSE
     AND t.hedef_turu = 'bolum'
     AND (t.zamani AT TIME ZONE 'Europe/Istanbul')::DATE >= v_donem_bas;

  v_tahsil_edilen := GREATEST(0, v_toplam_tahakkuk - v_kalan_tahakkuk);
  IF v_toplam_tahakkuk > 0 THEN
    v_tahsilat_yuzde := LEAST(100, ROUND((v_tahsil_edilen::NUMERIC / v_toplam_tahakkuk::NUMERIC) * 100)::INT);
  END IF;

  SELECT COUNT(*)::INT INTO v_toplam_bolum
    FROM bolumler b
   WHERE b.yapi_id = ANY(v_yapi_idleri) AND b.aktif_mi = TRUE;

  SELECT COUNT(*)::INT INTO v_borcsuz_bolum
    FROM bolumler b
   WHERE b.yapi_id = ANY(v_yapi_idleri)
     AND b.aktif_mi = TRUE
     AND b.gecikmis_bakiye_kurus = 0;

  -- Açık işler
  SELECT COUNT(*)::INT INTO v_bekleyen_dekont
    FROM odeme_bildirimleri ob
   WHERE ob.yapi_id = ANY(v_yapi_idleri) AND ob.durum = 'beklemede';

  SELECT
    COUNT(*) FILTER (WHERE tl.durum IN ('acik', 'inceleniyor', 'islemde'))::INT,
    COUNT(*) FILTER (WHERE tl.durum IN ('acik', 'inceleniyor', 'islemde') AND tl.oncelik = 'acil')::INT
    INTO v_acik_talep, v_acil_talep
    FROM talepler tl
   WHERE tl.yapi_id = ANY(v_yapi_idleri);

  -- Alacak yaşlandırma şeridi (1–30 / 31–60 / 61–90 / 90+ gün)
  SELECT
    COALESCE(SUM(t.guncel_bakiye_kurus) FILTER (WHERE (v_bugun - t.son_odeme) BETWEEN 1 AND 30), 0),
    COALESCE(SUM(t.guncel_bakiye_kurus) FILTER (WHERE (v_bugun - t.son_odeme) BETWEEN 31 AND 60), 0),
    COALESCE(SUM(t.guncel_bakiye_kurus) FILTER (WHERE (v_bugun - t.son_odeme) BETWEEN 61 AND 90), 0),
    COALESCE(SUM(t.guncel_bakiye_kurus) FILTER (WHERE (v_bugun - t.son_odeme) > 90), 0)
    INTO v_y1_30, v_y31_60, v_y61_90, v_y90_plus
    FROM tahakkuklar t
   WHERE t.yapi_id = ANY(v_yapi_idleri)
     AND t.aktif_mi = TRUE
     AND t.ters_kayit_mi = FALSE
     AND t.hedef_turu = 'bolum'
     AND t.son_odeme IS NOT NULL
     AND t.son_odeme < v_bugun;

  -- Bütçe vs gerçekleşen (en yüksek 6 gider kalemi)
  SELECT COALESCE(jsonb_agg(r), '[]'::JSONB) INTO v_butce
    FROM (
      SELECT jsonb_build_object(
        'kategori', ab.kategori,
        'planlananKurus', ab.miktar_kurus,
        'gerceklesenKurus', ab.tahakkuk_eden_kurus,
        'yuzde', CASE WHEN ab.miktar_kurus > 0
          THEN ROUND((ab.tahakkuk_eden_kurus::NUMERIC / ab.miktar_kurus::NUMERIC) * 100)::INT
          ELSE 0 END
      ) AS r
      FROM alt_butceler ab
      WHERE ab.yapi_id = ANY(v_yapi_idleri)
        AND ab.tip = 'gider'
      ORDER BY ab.miktar_kurus DESC
      LIMIT 6
    ) t;

  -- Periyodik şablonlardan aylık tahmini gelir/gider & 3 aylık nakit akışı
  SELECT
    COALESCE(SUM(CASE WHEN p.tip = 'gider' THEN
      CASE p.periyot WHEN 'aylik' THEN p.sabit_toplam_tutar_kurus
                     WHEN 'ucAylik' THEN ROUND(p.sabit_toplam_tutar_kurus / 3.0)::BIGINT
                     WHEN 'altiAylik' THEN ROUND(p.sabit_toplam_tutar_kurus / 6.0)::BIGINT
                     ELSE ROUND(p.sabit_toplam_tutar_kurus / 12.0)::BIGINT END
    ELSE 0 END), 0),
    COALESCE(SUM(CASE WHEN p.tip = 'gelir' AND p.sabit_toplam_tutar_kurus IS NOT NULL THEN
      CASE p.periyot WHEN 'aylik' THEN p.sabit_toplam_tutar_kurus
                     WHEN 'ucAylik' THEN ROUND(p.sabit_toplam_tutar_kurus / 3.0)::BIGINT
                     WHEN 'altiAylik' THEN ROUND(p.sabit_toplam_tutar_kurus / 6.0)::BIGINT
                     ELSE ROUND(p.sabit_toplam_tutar_kurus / 12.0)::BIGINT END
    ELSE 0 END), 0)
    INTO v_aylik_periyodik_gider, v_aylik_periyodik_gelir
    FROM periyodik_tahakkuk_sablonlari p
   WHERE p.yapi_id = ANY(v_yapi_idleri) AND p.aktif_mi = TRUE;

  IF v_aylik_periyodik_gelir = 0 AND v_toplam_tahakkuk > 0 THEN
    v_aylik_periyodik_gelir := v_toplam_tahakkuk;
  END IF;

  v_nakit_akis := jsonb_build_array(
    jsonb_build_object(
      'ayEtiketi', to_char(v_donem_bas, 'MM/YYYY'),
      'beklenenGelirKurus', v_aylik_periyodik_gelir,
      'beklenenGiderKurus', v_aylik_periyodik_gider
    ),
    jsonb_build_object(
      'ayEtiketi', to_char(v_donem_bas + INTERVAL '1 month', 'MM/YYYY'),
      'beklenenGelirKurus', v_aylik_periyodik_gelir,
      'beklenenGiderKurus', v_aylik_periyodik_gider
    ),
    jsonb_build_object(
      'ayEtiketi', to_char(v_donem_bas + INTERVAL '2 months', 'MM/YYYY'),
      'beklenenGelirKurus', v_aylik_periyodik_gelir,
      'beklenenGiderKurus', v_aylik_periyodik_gider
    )
  );

  -- Yaklaşan otomatik süreçler (sözleşme/belge + dönem bitişi + periyodik şablonlar, 60 gün)
  SELECT COALESCE(jsonb_agg(r), '[]'::JSONB) INTO v_surecler
    FROM (
      SELECT jsonb_build_object(
        'baslik', bg.baslik,
        'kalanGun', (bg.son_gecerlilik_tarihi - v_bugun)::INT,
        'tur', 'sozlesme',
        'altNot', 'Belge / sözleşme bitiş tarihi: ' || to_char(bg.son_gecerlilik_tarihi, 'DD.MM.YYYY'),
        'degiskenTutarliMi', FALSE
      ) AS r
      FROM belgeler bg
      WHERE bg.yapi_id = ANY(v_yapi_idleri)
        AND bg.son_gecerlilik_tarihi IS NOT NULL
        AND (bg.son_gecerlilik_tarihi - v_bugun) BETWEEN -7 AND 60
      UNION ALL
      SELECT jsonb_build_object(
        'baslik', p.aciklama_sablonu,
        'kalanGun', GREATEST(0, p.tetikleme_gunu - EXTRACT(DAY FROM v_bugun)::INT),
        'tur', CASE WHEN p.tip = 'gelir' THEN 'aidat' ELSE 'gider' END,
        'altNot', 'Periyodik otomatik üretim (' || p.periyot || ')',
        'degiskenTutarliMi', (p.tip = 'gider' AND p.sabit_toplam_tutar_kurus IS NULL)
      ) AS r
      FROM periyodik_tahakkuk_sablonlari p
      WHERE p.yapi_id = ANY(v_yapi_idleri)
        AND p.aktif_mi = TRUE
      LIMIT 8
    ) t;

  SELECT (y.aktif_proje_bitis_tarihi - v_bugun)::INT INTO v_kalan_gun
    FROM yapilar y
   WHERE y.id = p_yapi_id AND y.aktif_proje_bitis_tarihi IS NOT NULL;

  IF v_kalan_gun IS NOT NULL AND v_kalan_gun <= 60 THEN
    v_surecler := v_surecler || jsonb_build_array(
      jsonb_build_object(
        'baslik', 'İşletme projesi dönem bitişi',
        'kalanGun', v_kalan_gun,
        'tur', 'gorev',
        'altNot', 'Yeni dönem işletme projesi ve genel kurul planlayın.',
        'degiskenTutarliMi', FALSE
      )
    );
  END IF;

  RETURN jsonb_build_object(
    'dahilEdilenYapiSayisi', array_length(v_yapi_idleri, 1),
    'tahsilatOrani', jsonb_build_object(
      'tahsilEdilenKurus', v_tahsil_edilen,
      'toplamTahakkukKurus', v_toplam_tahakkuk,
      'yuzde', v_tahsilat_yuzde,
      'borcsuzBolumSayisi', v_borcsuz_bolum,
      'toplamBolumSayisi', v_toplam_bolum
    ),
    'acikIsler', jsonb_build_object(
      'bekleyenDekontSayisi', v_bekleyen_dekont,
      'acilTalepSayisi', v_acil_talep,
      'acikTalepSayisi', v_acik_talep
    ),
    'yaslandirma', jsonb_build_object(
      'gun1_30Kurus', v_y1_30,
      'gun31_60Kurus', v_y31_60,
      'gun61_90Kurus', v_y61_90,
      'gun90PlusKurus', v_y90_plus
    ),
    'butceGerceklesen', v_butce,
    'nakitAkis3Ay', v_nakit_akis,
    'yaklasanSurecler', v_surecler
  );
END;
$$;

REVOKE ALL ON FUNCTION app_yapi_komuta_ozeti(TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_yapi_komuta_ozeti(TEXT, TEXT) TO service_role;
