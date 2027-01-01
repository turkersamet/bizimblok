-- 0078_rol_bazli_paneller.sql
-- Her rol için izole, actor_uid tabanlı panel özet RPC'leri (docs/12-rol-bazli-panel-mimarisi.md).
-- Güvenlik: SECURITY DEFINER SET search_path = public + REVOKE ALL / GRANT service_role.

-- 1. Sakin / Malik / Kiracı Panel Özeti
CREATE OR REPLACE FUNCTION app_sakin_panel_ozeti(
  p_actor_uid TEXT
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_kisi_id TEXT;
  v_yapi_idleri TEXT[] := '{}';
  v_bolum_idleri TEXT[] := '{}';
  v_finans_yetkili BOOLEAN := FALSE;
  v_bolumler JSONB := '[]'::JSONB;
  v_tahakkuklar JSONB := '[]'::JSONB;
  v_tahsilatlar JSONB := '[]'::JSONB;
  v_duyurular JSONB := '[]'::JSONB;
  v_talepler JSONB := '[]'::JSONB;
  v_hane_bilgileri JSONB := '[]'::JSONB;
  v_anketler JSONB := '[]'::JSONB;
BEGIN
  IF p_actor_uid IS NULL OR btrim(p_actor_uid) = '' THEN
    RAISE EXCEPTION 'OTURUM_GEREKLI';
  END IF;

  SELECT u.kisi_id INTO v_kisi_id
  FROM kullanicilar u
  WHERE u.id = p_actor_uid
  LIMIT 1;

  SELECT
    COALESCE(array_agg(DISTINCT yy.yapi_id), '{}'),
    COALESCE(array_agg(DISTINCT b_id) FILTER (WHERE b_id IS NOT NULL), '{}'),
    COALESCE(bool_or(yy.aktif_roller && ARRAY['malik', 'kiraci']), FALSE)
  INTO v_yapi_idleri, v_bolum_idleri, v_finans_yetkili
  FROM yapi_yetkileri yy
  LEFT JOIN LATERAL unnest(yy.bolum_idleri) AS b_id ON TRUE
  WHERE yy.auth_uid = p_actor_uid
    AND (yy.aktif_roller && ARRAY['malik', 'kiraci', 'sakin']);

  IF array_length(v_bolum_idleri, 1) IS NULL THEN
    RETURN jsonb_build_object(
      'finansYetkiliMi', v_finans_yetkili,
      'bolumler', '[]'::JSONB,
      'tahakkuklar', '[]'::JSONB,
      'tahsilatlar', '[]'::JSONB,
      'duyurular', '[]'::JSONB,
      'talepler', '[]'::JSONB,
      'haneBilgileri', '[]'::JSONB,
      'anketler', '[]'::JSONB
    );
  END IF;

  SELECT COALESCE(jsonb_agg(r), '[]'::JSONB) INTO v_bolumler
  FROM (
    SELECT jsonb_build_object(
      'id', b.id,
      'yapiId', b.yapi_id,
      'yapiAdi', y.ad,
      'ustYapiAdi', py.ad,
      'kapiNumarasi', COALESCE(b.kapi_numarasi, 'Daire ' || b.bolum_numarasi::TEXT),
      'tip', b.tip,
      'dolulukDurumu', b.doluluk_durumu,
      'plakaBilgileri', b.plaka_bilgileri,
      'gecikmisBakiyeKurus', CASE WHEN v_finans_yetkili THEN b.gecikmis_bakiye_kurus ELSE 0 END
    ) AS r
    FROM bolumler b
    JOIN yapilar y ON y.id = b.yapi_id
    LEFT JOIN yapilar py ON py.id = y.ust_yapi_id
    WHERE b.id = ANY(v_bolum_idleri)
      AND b.aktif_mi = TRUE
    ORDER BY y.ad, b.bolum_numarasi
  ) t;

  IF v_finans_yetkili THEN
    SELECT COALESCE(jsonb_agg(r), '[]'::JSONB) INTO v_tahakkuklar
    FROM (
      SELECT jsonb_build_object(
        'id', th.id,
        'yapiId', th.yapi_id,
        'bolumId', th.bolum_id,
        'bolumAdi', th.hedef_adi,
        'aciklama', th.aciklama,
        'kategori', th.kategori,
        'tutarKurus', th.tutar_kurus,
        'guncelBakiyeKurus', th.guncel_bakiye_kurus,
        'gecikmeyeDustuMu', th.gecikmeye_dustu_mu,
        'sonOdeme', th.son_odeme,
        'sorumlulukTipi', th.sorumluluk_tipi,
        'aktifMi', th.aktif_mi
      ) AS r
      FROM tahakkuklar th
      WHERE th.bolum_id = ANY(v_bolum_idleri)
        AND th.ters_kayit_mi = FALSE
        AND th.ters_kayitla_kapatildi_mi = FALSE
      ORDER BY th.aktif_mi DESC, th.son_odeme ASC NULLS LAST
      LIMIT 40
    ) t;

    SELECT COALESCE(jsonb_agg(r), '[]'::JSONB) INTO v_tahsilatlar
    FROM (
      SELECT jsonb_build_object(
        'id', ts.id,
        'yapiId', ts.yapi_id,
        'bolumId', ts.bolum_id,
        'tutarKurus', ts.tutar_kurus,
        'yontem', ts.yontem,
        'aciklama', COALESCE(ts.aciklama, ''),
        'zamani', ts.zamani
      ) AS r
      FROM tahsilatlar ts
      WHERE ts.bolum_id = ANY(v_bolum_idleri)
        AND ts.ters_kayit_mi = FALSE
      ORDER BY ts.zamani DESC
      LIMIT 25
    ) t;
  END IF;

  SELECT COALESCE(jsonb_agg(r), '[]'::JSONB) INTO v_duyurular
  FROM (
    SELECT jsonb_build_object(
      'id', d.id,
      'yapiId', d.yapi_id,
      'baslik', d.baslik,
      'icerik', d.icerik,
      'yayinTarihi', d.yayin_tarihi
    ) AS r
    FROM duyurular d
    WHERE d.yapi_id = ANY(v_yapi_idleri)
      AND (
        array_length(d.hedef_bolum_idleri, 1) IS NULL
        OR d.hedef_bolum_idleri && v_bolum_idleri
      )
    ORDER BY d.yayin_tarihi DESC
    LIMIT 15
  ) t;

  SELECT COALESCE(jsonb_agg(r), '[]'::JSONB) INTO v_talepler
  FROM (
    SELECT jsonb_build_object(
      'id', tl.id,
      'yapiId', tl.yapi_id,
      'bolumId', tl.bolum_id,
      'baslik', tl.baslik,
      'aciklama', tl.aciklama,
      'kategori', tl.kategori,
      'oncelik', tl.oncelik,
      'durum', tl.durum,
      'yanitMetni', tl.yanit_metni,
      'olusturulmaTarihi', tl.olusturulma_tarihi
    ) AS r
    FROM talepler tl
    WHERE tl.bolum_id = ANY(v_bolum_idleri)
       OR (v_kisi_id IS NOT NULL AND tl.olusturan_kisi_id = v_kisi_id)
    ORDER BY tl.olusturulma_tarihi DESC
    LIMIT 20
  ) t;

  SELECT COALESCE(jsonb_agg(r), '[]'::JSONB) INTO v_hane_bilgileri
  FROM (
    SELECT jsonb_build_object(
      'id', hb.id,
      'bolumId', hb.bolum_id,
      'bilgiTipi', hb.bilgi_tipi,
      'deger', hb.deger,
      'aciklama', COALESCE(hb.aciklama, '')
    ) AS r
    FROM yapi_hayati_bilgiler hb
    WHERE hb.bolum_id = ANY(v_bolum_idleri)
    ORDER BY hb.olusturulma_tarihi DESC
  ) t;

  SELECT COALESCE(jsonb_agg(r), '[]'::JSONB) INTO v_anketler
  FROM (
    SELECT jsonb_build_object(
      'id', a.id,
      'yapiId', a.yapi_id,
      'baslik', a.baslik,
      'secenekler', a.secenekler,
      'aktifMi', a.aktif_mi
    ) AS r
    FROM anketler a
    WHERE a.yapi_id = ANY(v_yapi_idleri)
      AND a.aktif_mi = TRUE
    ORDER BY a.olusturulma_tarihi DESC
    LIMIT 10
  ) t;

  RETURN jsonb_build_object(
    'finansYetkiliMi', v_finans_yetkili,
    'bolumler', v_bolumler,
    'tahakkuklar', v_tahakkuklar,
    'tahsilatlar', v_tahsilatlar,
    'duyurular', v_duyurular,
    'talepler', v_talepler,
    'haneBilgileri', v_hane_bilgileri,
    'anketler', v_anketler
  );
END;
$$;
REVOKE ALL ON FUNCTION app_sakin_panel_ozeti(TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_sakin_panel_ozeti(TEXT) TO service_role;

-- 2. Avukat / Vekil Dosyalarım (Yapı listesi olmadan, yalnızca atanmış dosyalar)
CREATE OR REPLACE FUNCTION app_avukat_dosyalarim_getir(
  p_actor_uid TEXT
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_kisi_id TEXT;
  v_dava_idleri TEXT[] := '{}';
  v_yapi_idleri TEXT[] := '{}';
  v_davalar JSONB := '[]'::JSONB;
  v_masraflar JSONB := '[]'::JSONB;
  v_notlar JSONB := '[]'::JSONB;
  v_ozel_hukuk JSONB := '[]'::JSONB;
BEGIN
  IF p_actor_uid IS NULL OR btrim(p_actor_uid) = '' THEN
    RAISE EXCEPTION 'OTURUM_GEREKLI';
  END IF;

  SELECT u.kisi_id INTO v_kisi_id
  FROM kullanicilar u
  WHERE u.id = p_actor_uid
  LIMIT 1;

  IF v_kisi_id IS NULL THEN
    RETURN jsonb_build_object(
      'davalar', '[]'::JSONB,
      'masraflar', '[]'::JSONB,
      'durusmaNotlari', '[]'::JSONB,
      'ozelHukukKayitlari', '[]'::JSONB
    );
  END IF;

  SELECT
    COALESCE(array_agg(DISTINCT d.id), '{}'),
    COALESCE(array_agg(DISTINCT d.yapi_id), '{}')
  INTO v_dava_idleri, v_yapi_idleri
  FROM davalar d
  WHERE d.avukat_kisi_id = v_kisi_id;

  SELECT COALESCE(jsonb_agg(r), '[]'::JSONB) INTO v_davalar
  FROM (
    SELECT jsonb_build_object(
      'id', d.id,
      'yapiId', d.yapi_id,
      'dosyaNo', COALESCE(d.dosya_no, 'Dosya No Yok'),
      'mahkemeAdi', COALESCE(d.mahkeme_adi, ''),
      'durum', d.durum,
      'hukukiAsama', d.hukuki_asama,
      'davaKategorisi', d.dava_kategorisi,
      'onerilenDurum', d.onerilen_durum,
      'onerilenMasrafKurus', d.onerilen_masraf_kurus,
      'baslangicTarihi', d.baslangic_tarihi,
      'aciklama', COALESCE(d.aciklama, '')
    ) AS r
    FROM davalar d
    WHERE d.avukat_kisi_id = v_kisi_id
    ORDER BY d.baslangic_tarihi DESC
  ) t;

  IF array_length(v_dava_idleri, 1) IS NOT NULL THEN
    SELECT COALESCE(jsonb_agg(r), '[]'::JSONB) INTO v_masraflar
    FROM (
      SELECT jsonb_build_object(
        'id', m.id,
        'davaId', m.dava_id,
        'aciklama', m.aciklama,
        'tutarKurus', m.tutar_kurus,
        'durum', m.durum
      ) AS r
      FROM dava_masraflari m
      WHERE m.dava_id = ANY(v_dava_idleri)
      ORDER BY m.olusturulma_tarihi DESC
    ) t;

    SELECT COALESCE(jsonb_agg(r), '[]'::JSONB) INTO v_notlar
    FROM (
      SELECT jsonb_build_object(
        'id', n.id,
        'davaId', n.dava_id,
        'tarih', n.tarih,
        'baslik', n.baslik,
        'notMetni', COALESCE(n.not_metni, '')
      ) AS r
      FROM dava_durusma_notlari n
      WHERE n.dava_id = ANY(v_dava_idleri)
      ORDER BY n.tarih DESC
    ) t;
  END IF;

  IF array_length(v_yapi_idleri, 1) IS NOT NULL THEN
    SELECT COALESCE(jsonb_agg(r), '[]'::JSONB) INTO v_ozel_hukuk
    FROM (
      SELECT jsonb_build_object(
        'id', o.id,
        'tur', o.tur,
        'bolumBilgisi', COALESCE(o.bolum_bilgisi, ''),
        'aciklama', o.aciklama
      ) AS r
      FROM ozel_hukuk_kayitlari o
      WHERE o.yapi_id = ANY(v_yapi_idleri)
      ORDER BY o.olusturulma_tarihi DESC
      LIMIT 25
    ) t;
  END IF;

  RETURN jsonb_build_object(
    'davalar', v_davalar,
    'masraflar', v_masraflar,
    'durusmaNotlari', v_notlar,
    'ozelHukukKayitlari', v_ozel_hukuk
  );
END;
$$;
REVOKE ALL ON FUNCTION app_avukat_dosyalarim_getir(TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_avukat_dosyalarim_getir(TEXT) TO service_role;

-- 3. Tedarikçi İşlerim (Yapı listesi olmadan, yalnızca kendisine atanan işler)
CREATE OR REPLACE FUNCTION app_tedarikci_islerim_getir(
  p_actor_uid TEXT
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_kisi_id TEXT;
  v_kisi_adi TEXT;
  v_is_emirleri JSONB := '[]'::JSONB;
  v_teklifler JSONB := '[]'::JSONB;
  v_sozlesmeler JSONB := '[]'::JSONB;
  v_ibanlar JSONB := '[]'::JSONB;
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

  IF v_kisi_adi IS NULL OR btrim(v_kisi_adi) = '' THEN
    RETURN jsonb_build_object(
      'isEmirleri', '[]'::JSONB,
      'teklifler', '[]'::JSONB,
      'sozlesmeler', '[]'::JSONB,
      'ibanlar', '[]'::JSONB
    );
  END IF;

  SELECT COALESCE(jsonb_agg(r), '[]'::JSONB) INTO v_is_emirleri
  FROM (
    SELECT jsonb_build_object(
      'id', e.id,
      'yapiId', e.yapi_id,
      'baslik', e.baslik,
      'durum', e.durum,
      'servisNotu', COALESCE(e.servis_notu, ''),
      'tutarKurus', e.tutar_kurus,
      'konumDetay', COALESCE(e.konum_detay, ''),
      'iletisimKisi', COALESCE(e.iletisim_kisi, '')
    ) AS r
    FROM tedarikci_is_emirleri e
    WHERE lower(e.tedarikci_adi) = lower(v_kisi_adi)
    ORDER BY e.olusturulma_tarihi DESC
  ) t;

  SELECT COALESCE(jsonb_agg(r), '[]'::JSONB) INTO v_teklifler
  FROM (
    SELECT jsonb_build_object(
      'id', tk.id,
      'isBasligi', tk.is_basligi,
      'tutarKurus', tk.tutar_kurus,
      'secildiMi', tk.secildi_mi,
      'gerekce', COALESCE(tk.gerekce, '')
    ) AS r
    FROM tedarikci_teklifleri tk
    WHERE lower(tk.firma_adi) = lower(v_kisi_adi)
    ORDER BY tk.olusturulma_tarihi DESC
  ) t;

  SELECT COALESCE(jsonb_agg(r), '[]'::JSONB) INTO v_sozlesmeler
  FROM (
    SELECT jsonb_build_object(
      'id', s.id,
      'isTanimi', s.is_tanimi,
      'toplamTutarKurus', s.toplam_tutar_kurus,
      'teminatKurus', s.teminat_kurus,
      'stopajOrani', s.stopaj_orani,
      'bitisTarihi', s.bitis_tarihi
    ) AS r
    FROM tedarikci_sozlesmeleri s
    WHERE lower(s.firma_adi) = lower(v_kisi_adi)
    ORDER BY s.olusturulma_tarihi DESC
  ) t;

  SELECT COALESCE(jsonb_agg(r), '[]'::JSONB) INTO v_ibanlar
  FROM (
    SELECT jsonb_build_object(
      'id', i.id,
      'bankaAdi', i.banka_adi,
      'ibanNo', i.iban_no,
      'varsayilanMi', i.varsayilan_mi
    ) AS r
    FROM kisi_ibanlari i
    WHERE i.kisi_id = v_kisi_id AND i.aktif_mi = TRUE
    ORDER BY i.varsayilan_mi DESC
  ) t;

  RETURN jsonb_build_object(
    'isEmirleri', v_is_emirleri,
    'teklifler', v_teklifler,
    'sozlesmeler', v_sozlesmeler,
    'ibanlar', v_ibanlar
  );
END;
$$;
REVOKE ALL ON FUNCTION app_tedarikci_islerim_getir(TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_tedarikci_islerim_getir(TEXT) TO service_role;

-- 4. Personel Panel Özeti (görev alanına göre dinamik izolasyon)
CREATE OR REPLACE FUNCTION app_personel_panel_ozeti(
  p_actor_uid TEXT
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_kisi_adi TEXT;
  v_yapi_idleri TEXT[] := '{}';
  v_alanlar TEXT[] := '{}';
  v_gorevler JSONB := '[]'::JSONB;
  v_ziyaretciler JSONB := '[]'::JSONB;
  v_kargolar JSONB := '[]'::JSONB;
  v_vardiyalar JSONB := '[]'::JSONB;
  v_olcumler JSONB := '[]'::JSONB;
  v_stoklar JSONB := '[]'::JSONB;
  v_izinler JSONB := '[]'::JSONB;
BEGIN
  IF p_actor_uid IS NULL OR btrim(p_actor_uid) = '' THEN
    RAISE EXCEPTION 'OTURUM_GEREKLI';
  END IF;

  SELECT k.adi INTO v_kisi_adi
  FROM kullanicilar u
  LEFT JOIN kisiler k ON k.id = u.kisi_id
  WHERE u.id = p_actor_uid
  LIMIT 1;

  SELECT
    COALESCE(array_agg(DISTINCT yy.yapi_id), '{}'),
    COALESCE(array_agg(DISTINCT ga) FILTER (WHERE ga IS NOT NULL), '{}')
  INTO v_yapi_idleri, v_alanlar
  FROM yapi_yetkileri yy
  LEFT JOIN LATERAL unnest(yy.gorev_alanlari) AS ga ON TRUE
  WHERE yy.auth_uid = p_actor_uid
    AND ('personel' = ANY(yy.aktif_roller));

  IF array_length(v_yapi_idleri, 1) IS NOT NULL THEN
    SELECT COALESCE(jsonb_agg(r), '[]'::JSONB) INTO v_gorevler
    FROM (
      SELECT jsonb_build_object(
        'id', g.id,
        'yapiId', g.yapi_id,
        'gorevAlani', g.gorev_alani,
        'baslik', g.baslik,
        'aciklama', COALESCE(g.aciklama, ''),
        'oncelik', g.oncelik,
        'durum', g.durum
      ) AS r
      FROM personel_gorev_listesi g
      WHERE g.yapi_id = ANY(v_yapi_idleri)
        AND (g.gorev_alani = ANY(v_alanlar) OR (g.gorev_alani = 'kapici' AND 'danisma' = ANY(v_alanlar)))
      ORDER BY g.olusturulma_tarihi DESC
    ) t;

    IF v_alanlar && ARRAY['guvenlik', 'danisma'] THEN
      SELECT COALESCE(jsonb_agg(r), '[]'::JSONB) INTO v_kargolar
      FROM (
        SELECT jsonb_build_object(
          'id', ke.id,
          'hedefDaire', ke.hedef_daire,
          'tur', ke.tur,
          'aciklama', ke.aciklama,
          'teslimEdildiMi', ke.teslim_edildi_mi
        ) AS r
        FROM kargo_emanet_kayitlari ke
        WHERE ke.yapi_id = ANY(v_yapi_idleri)
        ORDER BY ke.olusturulma_tarihi DESC
        LIMIT 25
      ) t;
    END IF;

    IF 'guvenlik' = ANY(v_alanlar) THEN
      SELECT COALESCE(jsonb_agg(r), '[]'::JSONB) INTO v_ziyaretciler
      FROM (
        SELECT jsonb_build_object(
          'id', gk.id,
          'ziyaretciAdi', gk.ziyaretci_adi,
          'plaka', COALESCE(gk.plaka, ''),
          'girisZamani', gk.giris_zamani,
          'cikisZamani', gk.cikis_zamani
        ) AS r
        FROM guvenlik_kayitlari gk
        WHERE gk.yapi_id = ANY(v_yapi_idleri)
        ORDER BY gk.giris_zamani DESC
        LIMIT 25
      ) t;

      SELECT COALESCE(jsonb_agg(r), '[]'::JSONB) INTO v_vardiyalar
      FROM (
        SELECT jsonb_build_object(
          'id', pv.id,
          'devredenAdi', pv.devreden_adi,
          'devralanAdi', COALESCE(pv.devralan_adi, ''),
          'acikOlaylar', COALESCE(pv.acik_olaylar, ''),
          'emanetOzeti', COALESCE(pv.emanet_ozeti, ''),
          'arizaliEkipman', COALESCE(pv.arizali_ekipman, '')
        ) AS r
        FROM personel_vardiya_devirleri pv
        WHERE pv.yapi_id = ANY(v_yapi_idleri)
        ORDER BY pv.olusturulma_tarihi DESC
        LIMIT 10
      ) t;
    END IF;

    IF 'teknik' = ANY(v_alanlar) THEN
      SELECT COALESCE(jsonb_agg(r), '[]'::JSONB) INTO v_olcumler
      FROM (
        SELECT jsonb_build_object(
          'id', o.id,
          'alan', o.alan,
          'olcumTipi', o.olcum_tipi,
          'deger', o.deger,
          'notMetni', COALESCE(o.not_metni, '')
        ) AS r
        FROM teknik_olcum_kayitlari o
        ORDER BY o.olusturulma_tarihi DESC
        LIMIT 25
      ) t;
    END IF;

    IF 'temizlik' = ANY(v_alanlar) THEN
      SELECT COALESCE(jsonb_agg(r), '[]'::JSONB) INTO v_stoklar
      FROM (
        SELECT jsonb_build_object(
          'id', s.id,
          'malzemeAdi', s.malzeme_adi,
          'miktarNotu', COALESCE(s.miktar_notu, ''),
          'durum', s.durum
        ) AS r
        FROM temizlik_stok_bildirimleri s
        WHERE s.yapi_id = ANY(v_yapi_idleri)
        ORDER BY s.olusturulma_tarihi DESC
        LIMIT 25
      ) t;
    END IF;

    IF v_kisi_adi IS NOT NULL THEN
      SELECT COALESCE(jsonb_agg(r), '[]'::JSONB) INTO v_izinler
      FROM (
        SELECT jsonb_build_object(
          'id', i.id,
          'tur', i.tur,
          'baslangicTarihi', i.baslangic_tarihi,
          'bitisTarihi', i.bitis_tarihi,
          'aciklama', COALESCE(i.aciklama, '')
        ) AS r
        FROM personel_izin_kayitlari i
        WHERE i.yapi_id = ANY(v_yapi_idleri)
          AND lower(i.personel_adi) = lower(v_kisi_adi)
        ORDER BY i.baslangic_tarihi DESC
      ) t;
    END IF;
  END IF;

  RETURN jsonb_build_object(
    'gorevAlanlari', v_alanlar,
    'gorevler', v_gorevler,
    'ziyaretciler', v_ziyaretciler,
    'kargolar', v_kargolar,
    'vardiyalar', v_vardiyalar,
    'olcumler', v_olcumler,
    'stoklar', v_stoklar,
    'izinler', v_izinler
  );
END;
$$;
REVOKE ALL ON FUNCTION app_personel_panel_ozeti(TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_personel_panel_ozeti(TEXT) TO service_role;

-- 5. Denetçi Panel Özeti (Salt okunur finans/mutabakat/belge + şerhler)
CREATE OR REPLACE FUNCTION app_denetci_panel_ozeti(
  p_actor_uid TEXT
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_yapi_idleri TEXT[] := '{}';
  v_cuzdanlar JSONB := '[]'::JSONB;
  v_uyarilar JSONB := '[]'::JSONB;
  v_serhler JSONB := '[]'::JSONB;
  v_kararlar JSONB := '[]'::JSONB;
  v_belgeler JSONB := '[]'::JSONB;
BEGIN
  IF p_actor_uid IS NULL OR btrim(p_actor_uid) = '' THEN
    RAISE EXCEPTION 'OTURUM_GEREKLI';
  END IF;

  SELECT COALESCE(array_agg(DISTINCT yy.yapi_id), '{}')
  INTO v_yapi_idleri
  FROM yapi_yetkileri yy
  WHERE yy.auth_uid = p_actor_uid
    AND ('denetci' = ANY(yy.aktif_roller));

  IF array_length(v_yapi_idleri, 1) IS NULL THEN
    RETURN jsonb_build_object(
      'cuzdanlar', '[]'::JSONB,
      'mutabakatUyarilari', '[]'::JSONB,
      'serhler', '[]'::JSONB,
      'kararlar', '[]'::JSONB,
      'belgeler', '[]'::JSONB
    );
  END IF;

  -- Teknik 'genel' cüzdanlar gizlenir
  SELECT COALESCE(jsonb_agg(r), '[]'::JSONB) INTO v_cuzdanlar
  FROM (
    SELECT jsonb_build_object(
      'id', c.id,
      'gorunenAd', c.gorunen_ad,
      'tip', c.tip,
      'tur', c.tur,
      'fonTuru', c.fon_turu,
      'guncelBakiyeKurus', c.guncel_bakiye_kurus
    ) AS r
    FROM cuzdanlar c
    WHERE c.yapi_id = ANY(v_yapi_idleri)
      AND c.tip <> 'genel'
      AND c.aktif_mi = TRUE
    ORDER BY c.gorunen_ad
  ) t;

  SELECT COALESCE(jsonb_agg(r), '[]'::JSONB) INTO v_uyarilar
  FROM (
    SELECT jsonb_build_object(
      'id', m.id,
      'kontrolTipi', m.kontrol_tipi,
      'farkKurus', m.fark_kurus,
      'durum', m.durum,
      'cozumNotu', COALESCE(m.cozum_notu, '')
    ) AS r
    FROM mutabakat_uyarilari m
    WHERE m.yapi_id = ANY(v_yapi_idleri)
    ORDER BY m.olusturulma_tarihi DESC
  ) t;

  SELECT COALESCE(jsonb_agg(r), '[]'::JSONB) INTO v_serhler
  FROM (
    SELECT jsonb_build_object(
      'id', s.id,
      'yapiId', s.yapi_id,
      'hedefKoleksiyon', COALESCE(s.hedef_koleksiyon, ''),
      'hedefId', COALESCE(s.hedef_id, ''),
      'notMetni', s.not_metni,
      'olusturulmaTarihi', s.olusturulma_tarihi
    ) AS r
    FROM denetim_serhleri s
    WHERE s.yapi_id = ANY(v_yapi_idleri)
    ORDER BY s.olusturulma_tarihi DESC
  ) t;

  SELECT COALESCE(jsonb_agg(r), '[]'::JSONB) INTO v_kararlar
  FROM (
    SELECT jsonb_build_object(
      'id', k.id,
      'kararNo', k.karar_no,
      'tur', k.tur,
      'baslik', k.baslik,
      'kararTarihi', k.karar_tarihi
    ) AS r
    FROM kararlar k
    WHERE k.yapi_id = ANY(v_yapi_idleri)
    ORDER BY k.karar_tarihi DESC
    LIMIT 20
  ) t;

  SELECT COALESCE(jsonb_agg(r), '[]'::JSONB) INTO v_belgeler
  FROM (
    SELECT jsonb_build_object(
      'id', b.id,
      'tur', b.tur,
      'baslik', b.baslik,
      'sonGecerlilikTarihi', b.son_gecerlilik_tarihi
    ) AS r
    FROM belgeler b
    WHERE b.yapi_id = ANY(v_yapi_idleri)
    ORDER BY b.olusturulma_tarihi DESC
    LIMIT 20
  ) t;

  RETURN jsonb_build_object(
    'cuzdanlar', v_cuzdanlar,
    'mutabakatUyarilari', v_uyarilar,
    'serhler', v_serhler,
    'kararlar', v_kararlar,
    'belgeler', v_belgeler
  );
END;
$$;
REVOKE ALL ON FUNCTION app_denetci_panel_ozeti(TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_denetci_panel_ozeti(TEXT) TO service_role;

-- 6. Blok Temsilcisi Panel Özeti
CREATE OR REPLACE FUNCTION app_temsilci_panel_ozeti(
  p_actor_uid TEXT
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_blok_idleri TEXT[] := '{}';
  v_yapi_idleri TEXT[] := '{}';
  v_bloklar JSONB := '[]'::JSONB;
  v_notlar JSONB := '[]'::JSONB;
  v_kararlar JSONB := '[]'::JSONB;
BEGIN
  IF p_actor_uid IS NULL OR btrim(p_actor_uid) = '' THEN
    RAISE EXCEPTION 'OTURUM_GEREKLI';
  END IF;

  SELECT
    COALESCE(array_agg(DISTINCT yy.yapi_id), '{}'),
    COALESCE(array_agg(DISTINCT bl_id) FILTER (WHERE bl_id IS NOT NULL), '{}')
  INTO v_yapi_idleri, v_blok_idleri
  FROM yapi_yetkileri yy
  LEFT JOIN LATERAL unnest(yy.blok_idleri) AS bl_id ON TRUE
  WHERE yy.auth_uid = p_actor_uid
    AND ('temsilci' = ANY(yy.aktif_roller));

  IF array_length(v_blok_idleri, 1) IS NOT NULL THEN
    SELECT COALESCE(jsonb_agg(r), '[]'::JSONB) INTO v_bloklar
    FROM (
      SELECT jsonb_build_object(
        'id', y.id,
        'ad', y.ad,
        'toplamBolum', (SELECT COUNT(*)::INT FROM bolumler b WHERE b.yapi_id = y.id AND b.aktif_mi = TRUE),
        'gecikmisToplamKurus', COALESCE((SELECT SUM(b.gecikmis_bakiye_kurus) FROM bolumler b WHERE b.yapi_id = y.id AND b.aktif_mi = TRUE), 0),
        'acikTalep', (SELECT COUNT(*)::INT FROM talepler t WHERE t.yapi_id = y.id AND t.durum IN ('acik','inceleniyor','islemde'))
      ) AS r
      FROM yapilar y
      WHERE y.id = ANY(v_blok_idleri)
      ORDER BY y.ad
    ) t;

    SELECT COALESCE(jsonb_agg(r), '[]'::JSONB) INTO v_notlar
    FROM (
      SELECT jsonb_build_object(
        'id', t.id,
        'baslik', t.baslik,
        'aciklama', t.aciklama,
        'kategori', t.kategori,
        'durum', t.durum,
        'olusturulmaTarihi', t.olusturulma_tarihi
      ) AS r
      FROM talepler t
      WHERE t.yapi_id = ANY(v_blok_idleri)
      ORDER BY t.olusturulma_tarihi DESC
      LIMIT 20
    ) t;
  END IF;

  IF array_length(v_yapi_idleri, 1) IS NOT NULL THEN
    SELECT COALESCE(jsonb_agg(r), '[]'::JSONB) INTO v_kararlar
    FROM (
      SELECT jsonb_build_object(
        'id', k.id,
        'kararNo', k.karar_no,
        'tur', k.tur,
        'baslik', k.baslik,
        'kararTarihi', k.karar_tarihi
      ) AS r
      FROM kararlar k
      WHERE k.yapi_id = ANY(v_yapi_idleri)
        AND k.tur IN ('temsilcilerKurulu', 'genelKurul', 'olaganustuGenelKurul')
      ORDER BY k.karar_tarihi DESC
      LIMIT 15
    ) t;
  END IF;

  RETURN jsonb_build_object(
    'bloklar', v_bloklar,
    'blokNotlari', v_notlar,
    'kararlar', v_kararlar
  );
END;
$$;
REVOKE ALL ON FUNCTION app_temsilci_panel_ozeti(TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_temsilci_panel_ozeti(TEXT) TO service_role;

-- 7. Eski Yönetici Salt Okunur Arşiv Panel Özeti
CREATE OR REPLACE FUNCTION app_arsiv_panel_ozeti(
  p_actor_uid TEXT
) RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_yapi_idleri TEXT[] := '{}';
  v_yapilar JSONB := '[]'::JSONB;
  v_tutanaklar JSONB := '[]'::JSONB;
  v_eski_butceler JSONB := '[]'::JSONB;
BEGIN
  IF p_actor_uid IS NULL OR btrim(p_actor_uid) = '' THEN
    RAISE EXCEPTION 'OTURUM_GEREKLI';
  END IF;

  SELECT COALESCE(array_agg(DISTINCT yy.yapi_id), '{}')
  INTO v_yapi_idleri
  FROM yapi_yetkileri yy
  WHERE yy.auth_uid = p_actor_uid
    AND ('yonetici' = ANY(yy.gecmis_roller));

  IF array_length(v_yapi_idleri, 1) IS NULL THEN
    RETURN jsonb_build_object(
      'yapilar', '[]'::JSONB,
      'tutanaklar', '[]'::JSONB,
      'eskiButceler', '[]'::JSONB
    );
  END IF;

  SELECT COALESCE(jsonb_agg(r), '[]'::JSONB) INTO v_yapilar
  FROM (
    SELECT jsonb_build_object(
      'yapiId', y.id,
      'ad', y.ad,
      'gorevBaslangic', yy.gorev_baslangic,
      'gorevBitis', yy.gorev_bitis
    ) AS r
    FROM yapi_yetkileri yy
    JOIN yapilar y ON y.id = yy.yapi_id
    WHERE yy.auth_uid = p_actor_uid
      AND ('yonetici' = ANY(yy.gecmis_roller))
    ORDER BY y.ad
  ) t;

  SELECT COALESCE(jsonb_agg(r), '[]'::JSONB) INTO v_tutanaklar
  FROM (
    SELECT jsonb_build_object(
      'id', dt.id,
      'yapiId', dt.yapi_id,
      'durum', dt.durum,
      'notMetni', COALESCE(dt.not_metni, ''),
      'itirazNedeni', COALESCE(dt.itiraz_nedeni, ''),
      'kararTarihi', dt.karar_tarihi
    ) AS r
    FROM devir_teslim_tutanaklari dt
    WHERE dt.yapi_id = ANY(v_yapi_idleri)
    ORDER BY dt.olusturulma_tarihi DESC
  ) t;

  SELECT COALESCE(jsonb_agg(r), '[]'::JSONB) INTO v_eski_butceler
  FROM (
    SELECT jsonb_build_object(
      'id', eb.id,
      'donemId', eb.donem_id,
      'yapiId', eb.yapi_id,
      'butce', eb.butce,
      'arsivlenmeTarihi', eb.arsivlenme_tarihi
    ) AS r
    FROM eski_butceler eb
    WHERE eb.yapi_id = ANY(v_yapi_idleri)
    ORDER BY eb.donem_id DESC
  ) t;

  RETURN jsonb_build_object(
    'yapilar', v_yapilar,
    'tutanaklar', v_tutanaklar,
    'eskiButceler', v_eski_butceler
  );
END;
$$;
REVOKE ALL ON FUNCTION app_arsiv_panel_ozeti(TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_arsiv_panel_ozeti(TEXT) TO service_role;
