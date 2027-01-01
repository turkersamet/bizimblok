-- Faz 1: İdeal Arayüz Kabuğu — Bağlam Özeti, Global Hızlı Arama ve Bildirim Merkezi RPC'leri

-- 1. Kullanıcının tüm yapı/rol bağlam özeti (Top Bar bağlam değiştirici & rol bazlı sol menü)
CREATE OR REPLACE FUNCTION app_kullanici_baglam_ozeti(
  p_actor_uid TEXT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_kisi_id TEXT;
  v_kisi_adi TEXT;
  v_sistem_yon BOOLEAN := FALSE;
  v_org_sayisi INT := 0;
  v_yapilar JSONB := '[]'::JSONB;
  v_okunmamis INT := 0;
BEGIN
  IF p_actor_uid IS NULL OR btrim(p_actor_uid) = '' THEN
    RAISE EXCEPTION 'OTURUM_GEREKLI';
  END IF;

  SELECT u.kisi_id, k.adi
    INTO v_kisi_id, v_kisi_adi
    FROM kullanicilar u
    LEFT JOIN kisiler k ON k.id = u.kisi_id
   WHERE u.id = p_actor_uid
   LIMIT 1;

  SELECT EXISTS (
    SELECT 1 FROM sistem_yoneticileri s
     WHERE s.auth_uid = p_actor_uid AND s.aktif_mi = TRUE
  ) INTO v_sistem_yon;

  SELECT COUNT(*)::INT INTO v_org_sayisi
    FROM organizasyon_yetkileri oy
   WHERE oy.auth_uid = p_actor_uid;

  SELECT COALESCE(jsonb_agg(
    jsonb_build_object(
      'yapiId', y.id,
      'ad', y.ad,
      'tur', y.tur,
      'tip', y.tip,
      'ustYapiId', y.ust_yapi_id,
      'hariciYonetimMi', COALESCE((y.ayarlar->>'hariciYonetim')::BOOLEAN, FALSE),
      'yoneticiAktifMi', yy.yonetici_aktif_mi,
      'aktifRoller', yy.aktif_roller,
      'gecmisRoller', yy.gecmis_roller,
      'bolumIdleri', yy.bolum_idleri,
      'blokIdleri', yy.blok_idleri,
      'gorevAlanlari', yy.gorev_alanlari
    ) ORDER BY y.ad ASC
  ), '[]'::JSONB)
    INTO v_yapilar
    FROM yapi_yetkileri yy
    JOIN yapilar y ON y.id = yy.yapi_id AND y.aktif_mi = TRUE
   WHERE yy.auth_uid = p_actor_uid;

  IF v_kisi_id IS NOT NULL THEN
    SELECT COUNT(*)::INT INTO v_okunmamis
      FROM bildirim_kuyrugu b
     WHERE b.hedef_kisi_id = v_kisi_id
       AND b.okundu_mu = FALSE
       AND b.durum IN ('sirada', 'gonderildi');
  END IF;

  RETURN jsonb_build_object(
    'kisiId', v_kisi_id,
    'kisiAdi', COALESCE(v_kisi_adi, ''),
    'isSistemYoneticisi', v_sistem_yon,
    'organizasyonSayisi', v_org_sayisi,
    'okunmamisBildirimSayisi', v_okunmamis,
    'yapilar', v_yapilar
  );
END;
$$;

REVOKE ALL ON FUNCTION app_kullanici_baglam_ozeti(TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_kullanici_baglam_ozeti(TEXT) TO service_role;

-- 2. Türkçe karakter duyarsız, rol ve Harici Yönetim izoleli global hızlı arama
CREATE OR REPLACE FUNCTION app_global_arama(
  p_actor_uid TEXT,
  p_sorgu TEXT,
  p_yapi_id TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_norm TEXT;
  v_plaka_norm TEXT;
  v_kisi_id TEXT;
  v_sistem_yon BOOLEAN := FALSE;
  v_sonuclar JSONB := '[]'::JSONB;
  v_tmp JSONB;
  v_plaka_bulundu_yapi TEXT;
BEGIN
  IF p_actor_uid IS NULL OR btrim(p_actor_uid) = '' THEN
    RAISE EXCEPTION 'OTURUM_GEREKLI';
  END IF;

  v_norm := app_turkce_ara_normalize(COALESCE(p_sorgu, ''));
  v_plaka_norm := regexp_replace(upper(COALESCE(p_sorgu, '')), '[^A-Z0-9]', '', 'g');

  IF char_length(v_norm) < 2 THEN
    RETURN jsonb_build_object('items', '[]'::JSONB);
  END IF;

  SELECT u.kisi_id INTO v_kisi_id
    FROM kullanicilar u
   WHERE u.id = p_actor_uid
   LIMIT 1;

  SELECT EXISTS (
    SELECT 1 FROM sistem_yoneticileri s
     WHERE s.auth_uid = p_actor_uid AND s.aktif_mi = TRUE
  ) INTO v_sistem_yon;

  -- Yapılar
  SELECT COALESCE(jsonb_agg(r), '[]'::JSONB) INTO v_tmp
    FROM (
      SELECT jsonb_build_object(
        'tur', 'yapi',
        'id', y.id,
        'yapiId', y.id,
        'baslik', y.ad,
        'altBaslik', CASE y.tur WHEN 'site' THEN 'Site' WHEN 'blok' THEN 'Blok' WHEN 'tesis' THEN 'Tesis' ELSE 'Apartman' END,
        'route', '/yapi/' || y.id
      ) AS r
      FROM yapilar y
      WHERE y.aktif_mi = TRUE
        AND (p_yapi_id IS NULL OR y.id = p_yapi_id)
        AND (v_sistem_yon OR EXISTS (
          SELECT 1 FROM yapi_yetkileri yy WHERE yy.auth_uid = p_actor_uid AND yy.yapi_id = y.id
        ))
        AND app_turkce_ara_normalize(y.ad) LIKE '%' || v_norm || '%'
      ORDER BY y.ad ASC
      LIMIT 8
    ) t;
  v_sonuclar := v_sonuclar || v_tmp;

  -- Bölümler (Harici Yönetim izolasyonu: yalnızca yöneticisi/yetkilisi veya kendi bölümü)
  SELECT COALESCE(jsonb_agg(r), '[]'::JSONB) INTO v_tmp
    FROM (
      SELECT jsonb_build_object(
        'tur', 'bolum',
        'id', b.id,
        'yapiId', b.yapi_id,
        'baslik', y.ad || ' - ' || COALESCE(b.kapi_numarasi, 'Daire ' || b.bolum_numarasi::TEXT),
        'altBaslik', COALESCE(b.iletisim_kisi_adi, 'Sakin atanmamış'),
        'route', '/yapi/' || b.yapi_id || '/bolum/' || b.id
      ) AS r
      FROM bolumler b
      JOIN yapilar y ON y.id = b.yapi_id AND y.aktif_mi = TRUE
      LEFT JOIN yapi_yetkileri yy ON yy.auth_uid = p_actor_uid AND yy.yapi_id = b.yapi_id
      WHERE b.aktif_mi = TRUE
        AND (p_yapi_id IS NULL OR b.yapi_id = p_yapi_id)
        AND (
          v_sistem_yon
          OR COALESCE(yy.yonetici_aktif_mi, FALSE) = TRUE
          OR (yy.aktif_roller && ARRAY['denetci', 'temsilci', 'personel'])
          OR (b.id = ANY(COALESCE(yy.bolum_idleri, '{}')))
        )
        AND (
          app_turkce_ara_normalize(COALESCE(b.kapi_numarasi, '') || ' daire ' || b.bolum_numarasi::TEXT) LIKE '%' || v_norm || '%'
          OR app_turkce_ara_normalize(COALESCE(b.iletisim_kisi_adi, '')) LIKE '%' || v_norm || '%'
          OR app_turkce_ara_normalize(y.ad) LIKE '%' || v_norm || '%'
        )
      ORDER BY b.bolum_numarasi ASC
      LIMIT 10
    ) t;
  v_sonuclar := v_sonuclar || v_tmp;

  -- Plaka Sorgu (Yalnızca yönetici veya güvenlik/danışma personeli; denetim izi zorunlu)
  IF char_length(v_plaka_norm) >= 3 THEN
    SELECT b.yapi_id INTO v_plaka_bulundu_yapi
      FROM bolumler b
      LEFT JOIN yapi_yetkileri yy ON yy.auth_uid = p_actor_uid AND yy.yapi_id = b.yapi_id
      WHERE b.aktif_mi = TRUE
        AND (p_yapi_id IS NULL OR b.yapi_id = p_yapi_id)
        AND (
          v_sistem_yon
          OR COALESCE(yy.yonetici_aktif_mi, FALSE) = TRUE
          OR (yy.gorev_alanlari && ARRAY['guvenlik', 'danisma'])
        )
        AND EXISTS (
          SELECT 1 FROM unnest(b.plaka_bilgileri) p
           WHERE regexp_replace(upper(p), '[^A-Z0-9]', '', 'g') LIKE '%' || v_plaka_norm || '%'
        )
      LIMIT 1;

    IF v_plaka_bulundu_yapi IS NOT NULL THEN
      SELECT COALESCE(jsonb_agg(r), '[]'::JSONB) INTO v_tmp
        FROM (
          SELECT jsonb_build_object(
            'tur', 'plaka',
            'id', b.id,
            'yapiId', b.yapi_id,
            'baslik', 'Plaka: ' || array_to_string(b.plaka_bilgileri, ', '),
            'altBaslik', y.ad || ' - Daire ' || b.bolum_numarasi::TEXT,
            'route', '/yapi/' || b.yapi_id || '/bolum/' || b.id
          ) AS r
          FROM bolumler b
          JOIN yapilar y ON y.id = b.yapi_id AND y.aktif_mi = TRUE
          LEFT JOIN yapi_yetkileri yy ON yy.auth_uid = p_actor_uid AND yy.yapi_id = b.yapi_id
          WHERE b.aktif_mi = TRUE
            AND (p_yapi_id IS NULL OR b.yapi_id = p_yapi_id)
            AND (
              v_sistem_yon
              OR COALESCE(yy.yonetici_aktif_mi, FALSE) = TRUE
              OR (yy.gorev_alanlari && ARRAY['guvenlik', 'danisma'])
            )
            AND EXISTS (
              SELECT 1 FROM unnest(b.plaka_bilgileri) p
               WHERE regexp_replace(upper(p), '[^A-Z0-9]', '', 'g') LIKE '%' || v_plaka_norm || '%'
            )
          LIMIT 6
        ) t;
      v_sonuclar := v_sonuclar || v_tmp;

      INSERT INTO denetim_kayitlari (
        id, yapi_id, koleksiyon, dokuman_id, islem_tipi, yapan_kullanici_id, yeni_ozet
      ) VALUES (
        'dnt_' || md5(random()::TEXT || clock_timestamp()::TEXT),
        v_plaka_bulundu_yapi,
        'bolumler',
        'global_arama',
        'plakaRead',
        p_actor_uid,
        jsonb_build_object('sorguUzunluk', char_length(v_plaka_norm))
      );
    END IF;
  END IF;

  -- Kişiler (Yalnızca yönetici, denetçi, avukat veya sistem yöneticisi)
  SELECT COALESCE(jsonb_agg(r), '[]'::JSONB) INTO v_tmp
    FROM (
      SELECT DISTINCT ON (k.id) jsonb_build_object(
        'tur', 'kisi',
        'id', k.id,
        'yapiId', COALESCE(k.yapi_id, ''),
        'baslik', k.adi,
        'altBaslik', COALESCE(k.birincil_iletisim, 'Kişi kaydı'),
        'route', '/kisi/' || k.id
      ) AS r
      FROM kisiler k
      JOIN kisi_roller kr ON kr.kisi_id = k.id AND kr.aktif_mi = TRUE
      LEFT JOIN yapi_yetkileri yy ON yy.auth_uid = p_actor_uid AND yy.yapi_id = kr.yapi_id
      WHERE k.aktif_mi = TRUE
        AND (p_yapi_id IS NULL OR kr.yapi_id = p_yapi_id)
        AND (
          v_sistem_yon
          OR COALESCE(yy.yonetici_aktif_mi, FALSE) = TRUE
          OR (yy.aktif_roller && ARRAY['denetci', 'avukat'])
        )
        AND (
          app_turkce_ara_normalize(k.adi) LIKE '%' || v_norm || '%'
          OR COALESCE(k.birincil_iletisim, '') LIKE '%' || regexp_replace(p_sorgu, '[^0-9]', '', 'g') || '%'
             AND char_length(regexp_replace(p_sorgu, '[^0-9]', '', 'g')) >= 4
        )
      ORDER BY k.id, k.adi ASC
      LIMIT 8
    ) t;
  v_sonuclar := v_sonuclar || v_tmp;

  -- Tahakkuklar (Yönetici, denetçi veya kullanıcının kendi bölümü/sorumluluğu)
  SELECT COALESCE(jsonb_agg(r), '[]'::JSONB) INTO v_tmp
    FROM (
      SELECT jsonb_build_object(
        'tur', 'tahakkuk',
        'id', th.id,
        'yapiId', th.yapi_id,
        'baslik', th.aciklama,
        'altBaslik', th.hedef_adi || ' • ' || CASE WHEN th.aktif_mi THEN 'Açık' ELSE 'Kapalı' END,
        'route', '/yapi/' || th.yapi_id || '/tahakkuklar/' || th.id
      ) AS r
      FROM tahakkuklar th
      LEFT JOIN yapi_yetkileri yy ON yy.auth_uid = p_actor_uid AND yy.yapi_id = th.yapi_id
      WHERE (p_yapi_id IS NULL OR th.yapi_id = p_yapi_id)
        AND (
          v_sistem_yon
          OR COALESCE(yy.yonetici_aktif_mi, FALSE) = TRUE
          OR (yy.aktif_roller && ARRAY['denetci'])
          OR (th.bolum_id IS NOT NULL AND th.bolum_id = ANY(COALESCE(yy.bolum_idleri, '{}')))
          OR (v_kisi_id IS NOT NULL AND th.sorumlu_kisi_id = v_kisi_id)
        )
        AND (
          app_turkce_ara_normalize(th.aciklama) LIKE '%' || v_norm || '%'
          OR app_turkce_ara_normalize(th.hedef_adi) LIKE '%' || v_norm || '%'
          OR app_turkce_ara_normalize(th.kategori) LIKE '%' || v_norm || '%'
        )
      ORDER BY th.zamani DESC
      LIMIT 8
    ) t;
  v_sonuclar := v_sonuclar || v_tmp;

  -- Talepler
  SELECT COALESCE(jsonb_agg(r), '[]'::JSONB) INTO v_tmp
    FROM (
      SELECT jsonb_build_object(
        'tur', 'talep',
        'id', tl.id,
        'yapiId', tl.yapi_id,
        'baslik', tl.baslik,
        'altBaslik', tl.kategori || ' • ' || tl.durum,
        'route', '/yapi/' || tl.yapi_id || '/operasyon'
      ) AS r
      FROM talepler tl
      LEFT JOIN yapi_yetkileri yy ON yy.auth_uid = p_actor_uid AND yy.yapi_id = tl.yapi_id
      WHERE (p_yapi_id IS NULL OR tl.yapi_id = p_yapi_id)
        AND (
          v_sistem_yon
          OR COALESCE(yy.yonetici_aktif_mi, FALSE) = TRUE
          OR (yy.aktif_roller && ARRAY['denetci', 'temsilci', 'personel'])
          OR (v_kisi_id IS NOT NULL AND tl.olusturan_kisi_id = v_kisi_id)
        )
        AND (
          app_turkce_ara_normalize(tl.baslik) LIKE '%' || v_norm || '%'
          OR app_turkce_ara_normalize(tl.aciklama) LIKE '%' || v_norm || '%'
        )
      ORDER BY tl.olusturulma_tarihi DESC
      LIMIT 6
    ) t;
  v_sonuclar := v_sonuclar || v_tmp;

  -- Belgeler
  SELECT COALESCE(jsonb_agg(r), '[]'::JSONB) INTO v_tmp
    FROM (
      SELECT jsonb_build_object(
        'tur', 'belge',
        'id', bg.id,
        'yapiId', bg.yapi_id,
        'baslik', bg.baslik,
        'altBaslik', bg.tur,
        'route', '/yapi/' || bg.yapi_id || '/operasyon'
      ) AS r
      FROM belgeler bg
      JOIN yapi_yetkileri yy ON yy.auth_uid = p_actor_uid AND yy.yapi_id = bg.yapi_id
      WHERE (p_yapi_id IS NULL OR bg.yapi_id = p_yapi_id)
        AND (
          app_turkce_ara_normalize(bg.baslik) LIKE '%' || v_norm || '%'
          OR app_turkce_ara_normalize(COALESCE(bg.aciklama, '')) LIKE '%' || v_norm || '%'
        )
      ORDER BY bg.olusturulma_tarihi DESC
      LIMIT 6
    ) t;
  v_sonuclar := v_sonuclar || v_tmp;

  RETURN jsonb_build_object('items', v_sonuclar);
END;
$$;

REVOKE ALL ON FUNCTION app_global_arama(TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_global_arama(TEXT, TEXT, TEXT) TO service_role;

-- 3. Bildirim merkezi listeleme (kategori filtreli + okunmamış sayısı)
CREATE OR REPLACE FUNCTION app_bildirim_merkezi_listele(
  p_actor_uid TEXT,
  p_kategori TEXT DEFAULT NULL,
  p_limit INT DEFAULT 40
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_kisi_id TEXT;
  v_okunmamis INT := 0;
  v_items JSONB := '[]'::JSONB;
  v_limit INT := GREATEST(1, LEAST(COALESCE(p_limit, 40), 100));
BEGIN
  IF p_actor_uid IS NULL OR btrim(p_actor_uid) = '' THEN
    RAISE EXCEPTION 'OTURUM_GEREKLI';
  END IF;

  SELECT u.kisi_id INTO v_kisi_id
    FROM kullanicilar u
   WHERE u.id = p_actor_uid
   LIMIT 1;

  IF v_kisi_id IS NULL THEN
    RETURN jsonb_build_object('okunmamisSayisi', 0, 'items', '[]'::JSONB);
  END IF;

  SELECT COUNT(*)::INT INTO v_okunmamis
    FROM bildirim_kuyrugu b
   WHERE b.hedef_kisi_id = v_kisi_id
     AND b.okundu_mu = FALSE
     AND b.durum IN ('sirada', 'gonderildi');

  SELECT COALESCE(jsonb_agg(r), '[]'::JSONB) INTO v_items
    FROM (
      SELECT jsonb_build_object(
        'id', b.id,
        'yapiId', b.yapi_id,
        'olay', b.olay,
        'kategori', CASE
          WHEN b.olay ILIKE '%acil%' OR b.olay ILIKE '%gecik%' OR b.olay ILIKE '%dava%' OR b.olay ILIKE '%icra%' THEN 'acil'
          WHEN b.olay ILIKE '%odeme%' OR b.olay ILIKE '%tahakkuk%' OR b.olay ILIKE '%tahsilat%' OR b.olay ILIKE '%aidat%' OR b.olay ILIKE '%dekont%' THEN 'finans'
          WHEN b.olay ILIKE '%talep%' OR b.olay ILIKE '%ariza%' OR b.olay ILIKE '%rezervasyon%' THEN 'talep'
          ELSE 'sistem'
        END,
        'baslik', b.baslik,
        'icerik', b.icerik,
        'referansId', b.referans_id,
        'okunduMu', b.okundu_mu,
        'zaman', b.planlanan_zaman
      ) AS r
      FROM bildirim_kuyrugu b
      WHERE b.hedef_kisi_id = v_kisi_id
        AND b.durum IN ('sirada', 'gonderildi')
        AND (
          p_kategori IS NULL OR btrim(p_kategori) = '' OR p_kategori = 'tumu'
          OR (CASE
            WHEN b.olay ILIKE '%acil%' OR b.olay ILIKE '%gecik%' OR b.olay ILIKE '%dava%' OR b.olay ILIKE '%icra%' THEN 'acil'
            WHEN b.olay ILIKE '%odeme%' OR b.olay ILIKE '%tahakkuk%' OR b.olay ILIKE '%tahsilat%' OR b.olay ILIKE '%aidat%' OR b.olay ILIKE '%dekont%' THEN 'finans'
            WHEN b.olay ILIKE '%talep%' OR b.olay ILIKE '%ariza%' OR b.olay ILIKE '%rezervasyon%' THEN 'talep'
            ELSE 'sistem'
          END) = p_kategori
        )
      ORDER BY b.planlanan_zaman DESC
      LIMIT v_limit
    ) t;

  RETURN jsonb_build_object(
    'okunmamisSayisi', v_okunmamis,
    'items', v_items
  );
END;
$$;

REVOKE ALL ON FUNCTION app_bildirim_merkezi_listele(TEXT, TEXT, INT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_bildirim_merkezi_listele(TEXT, TEXT, INT) TO service_role;

-- 4. Bildirim okundu işaretleme (tekil veya tümü)
CREATE OR REPLACE FUNCTION app_bildirim_okundu_isaretle(
  p_actor_uid TEXT,
  p_bildirim_id TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_kisi_id TEXT;
  v_guncellenen INT := 0;
BEGIN
  IF p_actor_uid IS NULL OR btrim(p_actor_uid) = '' THEN
    RAISE EXCEPTION 'OTURUM_GEREKLI';
  END IF;

  SELECT u.kisi_id INTO v_kisi_id
    FROM kullanicilar u
   WHERE u.id = p_actor_uid
   LIMIT 1;

  IF v_kisi_id IS NULL THEN
    RETURN jsonb_build_object('guncellenen', 0);
  END IF;

  IF p_bildirim_id IS NOT NULL AND btrim(p_bildirim_id) <> '' THEN
    UPDATE bildirim_kuyrugu
       SET okundu_mu = TRUE, okunma_tarihi = NOW()
     WHERE id = p_bildirim_id
       AND hedef_kisi_id = v_kisi_id
       AND okundu_mu = FALSE;
    GET DIAGNOSTICS v_guncellenen = ROW_COUNT;
  ELSE
    UPDATE bildirim_kuyrugu
       SET okundu_mu = TRUE, okunma_tarihi = NOW()
     WHERE hedef_kisi_id = v_kisi_id
       AND okundu_mu = FALSE;
    GET DIAGNOSTICS v_guncellenen = ROW_COUNT;
  END IF;

  RETURN jsonb_build_object('guncellenen', v_guncellenen);
END;
$$;

REVOKE ALL ON FUNCTION app_bildirim_okundu_isaretle(TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_bildirim_okundu_isaretle(TEXT, TEXT) TO service_role;
