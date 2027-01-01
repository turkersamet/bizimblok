-- =============================================================================
-- Bizim Blok — Grup 2 (Tur A): Yapı Özellikleri & Proaktif Rehber RPC'leri
-- Kaynak: docs/09-use-cases.md §1, §2.1, §2.14, §2.15
--         docs/10-ideal-ui-architecture.md §5.1, §5.2, §6.4
-- =============================================================================

-- 1. app_hizli_kurulum_tamamla güncellemesi (opsiyonel p_ozellikler JSONB)
DROP FUNCTION IF EXISTS app_hizli_kurulum_tamamla(TEXT, TEXT, TEXT, INT, BIGINT, TEXT, TEXT, TEXT, INT, BOOLEAN);

CREATE OR REPLACE FUNCTION app_hizli_kurulum_tamamla(
  p_idempotency_key TEXT,
  p_actor_uid TEXT,
  p_yapi_adi TEXT,
  p_daire_sayisi INT,
  p_aidat_kurus BIGINT,
  p_iban TEXT DEFAULT NULL,
  p_kisi_id TEXT DEFAULT NULL,
  p_yapi_turu TEXT DEFAULT 'apartman',
  p_blok_sayisi INT DEFAULT 1,
  p_tum_bloklari_yonet BOOLEAN DEFAULT TRUE,
  p_ozellikler JSONB DEFAULT '{}'::JSONB
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_rpc_adi CONSTANT TEXT := 'hizliKurulumTamamla';
  v_yapi_adi TEXT := btrim(COALESCE(p_yapi_adi, ''));
  v_iban TEXT := NULLIF(upper(regexp_replace(COALESCE(p_iban, ''), '\s+', '', 'g')), '');
  v_tur TEXT := CASE WHEN p_yapi_turu = 'site' THEN 'site' ELSE 'apartman' END;
  v_tip TEXT := CASE WHEN v_tur = 'site' THEN 'toplu' ELSE 'ana' END;
  v_blok_sayisi INT := CASE WHEN v_tur = 'site' THEN GREATEST(1, LEAST(COALESCE(p_blok_sayisi, 1), 50)) ELSE 0 END;
  v_tum_bloklari_yonet BOOLEAN := CASE WHEN v_tur = 'site' THEN COALESCE(p_tum_bloklari_yonet, TRUE) ELSE TRUE END;
  v_ozellikler JSONB := COALESCE(p_ozellikler, '{}'::JSONB);
  v_toplam_bolum_sayisi INT;
  v_request_hash TEXT;
  v_existing RECORD;
  v_kisi_id TEXT;
  v_yapi_id TEXT := 'yapi_' || gen_random_uuid()::TEXT;
  v_proje_id TEXT := 'prj_' || gen_random_uuid()::TEXT;
  v_alt_butce_id TEXT := 'ab_' || gen_random_uuid()::TEXT;
  v_genel_cuzdan_id TEXT := 'cz_' || gen_random_uuid()::TEXT;
  v_ana_cuzdan_id TEXT := 'cz_' || gen_random_uuid()::TEXT;
  v_sablon_id TEXT := 'sbl_' || gen_random_uuid()::TEXT;
  v_bugun DATE := (NOW() AT TIME ZONE 'Europe/Istanbul')::DATE;
  v_bitis DATE := ((NOW() AT TIME ZONE 'Europe/Istanbul')::DATE + INTERVAL '1 year' - INTERVAL '1 day')::DATE;
  v_donem_bas TEXT := to_char((NOW() AT TIME ZONE 'Europe/Istanbul')::DATE, 'YYYY-MM');
  v_faz2_aktif BOOLEAN := FALSE;
  v_faiz_orani DOUBLE PRECISION := 0.0;
  v_banka_hesaplari JSONB := '[]'::JSONB;
  v_yillik_gelir_kurus BIGINT;
  v_blok_id TEXT;
  v_blok_adi TEXT;
  v_b INT;
  v_d INT;
  v_sonuc JSONB;
BEGIN
  IF p_idempotency_key IS NULL OR btrim(p_idempotency_key) = '' THEN
    RAISE EXCEPTION 'DOSYA_GECERSIZ: idempotencyKey zorunludur';
  END IF;
  IF p_actor_uid IS NULL OR btrim(p_actor_uid) = '' THEN
    RAISE EXCEPTION 'KIMLIK_DOGRULANMADI: oturum kimliği gerekli';
  END IF;
  IF char_length(v_yapi_adi) < 2 OR char_length(v_yapi_adi) > 120 THEN
    RAISE EXCEPTION 'DOSYA_GECERSIZ: yapı adı 2-120 karakter olmalıdır';
  END IF;
  IF v_tum_bloklari_yonet AND (p_daire_sayisi IS NULL OR p_daire_sayisi < 1 OR p_daire_sayisi > 1000) THEN
    RAISE EXCEPTION 'DOSYA_GECERSIZ: bölüm sayısı 1-1000 arasında olmalıdır';
  END IF;
  IF p_aidat_kurus IS NULL OR p_aidat_kurus <= 0 THEN
    RAISE EXCEPTION 'DOSYA_GECERSIZ: aylık aidat tutarı pozitif olmalıdır';
  END IF;
  IF v_iban IS NOT NULL AND v_iban !~ '^TR[0-9]{24}$' THEN
    RAISE EXCEPTION 'DOSYA_GECERSIZ: IBAN formatı geçersiz';
  END IF;

  v_toplam_bolum_sayisi := CASE
    WHEN v_tur = 'site' AND v_tum_bloklari_yonet THEN v_blok_sayisi * p_daire_sayisi
    WHEN v_tur = 'site' AND NOT v_tum_bloklari_yonet THEN 0
    ELSE p_daire_sayisi
  END;

  v_request_hash := encode(
    sha256(
      convert_to(
        jsonb_build_object(
          'yapiAdi', v_yapi_adi,
          'daireSayisi', p_daire_sayisi,
          'aidatKurus', p_aidat_kurus,
          'iban', v_iban,
          'yapiTuru', v_tur,
          'blokSayisi', v_blok_sayisi,
          'tumBloklariYonet', v_tum_bloklari_yonet
        )::TEXT,
        'UTF8'
      )
    ),
    'hex'
  );

  INSERT INTO idempotency_keys (
    idempotency_key, actor_uid, rpc_adi, request_hash, sonuc, expires_at
  ) VALUES (
    p_idempotency_key, p_actor_uid, v_rpc_adi, v_request_hash, NULL, NOW() + INTERVAL '90 days'
  )
  ON CONFLICT (idempotency_key) DO NOTHING;

  IF NOT FOUND THEN
    SELECT actor_uid, rpc_adi, request_hash, sonuc
      INTO v_existing
    FROM idempotency_keys
    WHERE idempotency_key = p_idempotency_key;

    IF v_existing.actor_uid <> p_actor_uid
       OR v_existing.rpc_adi <> v_rpc_adi
       OR v_existing.request_hash <> v_request_hash THEN
      RAISE EXCEPTION 'IDEMPOTENCY_CAKISMA: idempotencyKey farklı bir istekle kullanılmış';
    END IF;

    IF v_existing.sonuc IS NOT NULL THEN
      RETURN v_existing.sonuc;
    END IF;

    RAISE EXCEPTION 'IDEMPOTENCY_CAKISMA: istek halen işleniyor';
  END IF;

  SELECT COALESCE((deger)::BOOLEAN, FALSE)
    INTO v_faz2_aktif
  FROM sistem_ayarlar
  WHERE anahtar = 'faz2OtomasyonAktif';

  IF COALESCE(v_faz2_aktif, FALSE) THEN
    v_faiz_orani := 5.0;
  END IF;

  SELECT kisi_id INTO v_kisi_id FROM kullanicilar WHERE id = p_actor_uid;
  IF v_kisi_id IS NULL THEN
    v_kisi_id := COALESCE(NULLIF(btrim(p_kisi_id), ''), 'kisi_' || gen_random_uuid()::TEXT);
    INSERT INTO kisiler (id, tipi, adi, yetkili_yapi_idleri, arama_anahtarlari)
    VALUES (v_kisi_id, 'gercek', 'Yönetici', ARRAY[v_yapi_id], ARRAY['yonetici'])
    ON CONFLICT (id) DO NOTHING;

    INSERT INTO kullanicilar (id, kisi_id, ana_tanimlayici, durum)
    VALUES (p_actor_uid, v_kisi_id, p_actor_uid, 'aktif')
    ON CONFLICT (id) DO NOTHING;
  ELSE
    UPDATE kisiler
      SET yetkili_yapi_idleri = array_append(yetkili_yapi_idleri, v_yapi_id)
    WHERE id = v_kisi_id AND NOT (v_yapi_id = ANY(yetkili_yapi_idleri));
  END IF;

  IF v_iban IS NOT NULL THEN
    v_banka_hesaplari := jsonb_build_array(
      jsonb_build_object('iban', v_iban, 'ad', 'Ana Banka Hesabı', 'varsayilanMi', TRUE)
    );
  END IF;

  INSERT INTO yapilar (
    id, ad, tip, tur, yonetici_id, banka_hesaplari, arsa_alani,
    blok_sayisi, toplam_bolum_sayisi, aktif_proje_bitis_tarihi, aktif_proje_gecici_mi,
    aidat_bedeli_kurus, arama_anahtarlari, kurulus_tarihi, ayarlar
  ) VALUES (
    v_yapi_id, v_yapi_adi, v_tip, v_tur, p_actor_uid, v_banka_hesaplari, 1000,
    v_blok_sayisi, v_toplam_bolum_sayisi, v_bitis, FALSE,
    p_aidat_kurus, app_turkce_ara_normalize(v_yapi_adi), NOW(),
    jsonb_build_object('ozellikler', v_ozellikler, 'rehberDurumlari', '{}'::JSONB)
  );

  INSERT INTO kisi_roller (
    id, kisi_id, yapi_id, birim_id, birim_tipi, rol_tipi, aktif_mi, baslangic_tarihi
  ) VALUES (
    'rol_' || gen_random_uuid()::TEXT,
    v_kisi_id, v_yapi_id, v_yapi_id,
    CASE WHEN v_tur = 'site' THEN 'topluYapi' ELSE 'anaYapi' END,
    'yonetici', TRUE, NOW()
  );

  INSERT INTO yapi_yetkileri (
    auth_uid, yapi_id, aktif_roller, yonetici_aktif_mi, gorev_baslangic, gorev_donemleri
  ) VALUES (
    p_actor_uid, v_yapi_id, ARRAY['yonetici'], TRUE, NOW(),
    jsonb_build_array(jsonb_build_object('baslangic', NOW(), 'bitis', NULL))
  );

  IF v_tur = 'site' THEN
    FOR v_b IN 1..v_blok_sayisi LOOP
      v_blok_id := 'yapi_' || gen_random_uuid()::TEXT;
      v_blok_adi := CASE
        WHEN v_b <= 26 THEN chr(64 + v_b) || ' Blok'
        ELSE 'Blok ' || v_b::TEXT
      END;

      INSERT INTO yapilar (
        id, ad, tip, tur, ust_yapi_id, yonetici_id, arsa_alani,
        toplam_bolum_sayisi, aktif_proje_bitis_tarihi, aidat_bedeli_kurus,
        arama_anahtarlari, kurulus_tarihi
      ) VALUES (
        v_blok_id, v_blok_adi, 'ana', 'blok', v_yapi_id,
        CASE WHEN v_tum_bloklari_yonet THEN p_actor_uid ELSE 'harici_bekliyor' END,
        500,
        CASE WHEN v_tum_bloklari_yonet THEN p_daire_sayisi ELSE 0 END,
        v_bitis, p_aidat_kurus,
        app_turkce_ara_normalize(v_yapi_adi || ' ' || v_blok_adi), NOW()
      );

      IF v_tum_bloklari_yonet THEN
        INSERT INTO yapi_yetkileri (
          auth_uid, yapi_id, aktif_roller, yonetici_aktif_mi, gorev_baslangic, gorev_donemleri
        ) VALUES (
          p_actor_uid, v_blok_id, ARRAY['yonetici'], TRUE, NOW(),
          jsonb_build_array(jsonb_build_object('baslangic', NOW(), 'bitis', NULL))
        );

        FOR v_d IN 1..p_daire_sayisi LOOP
          INSERT INTO bolumler (
            id, yapi_id, bolum_numarasi, arsa_payi, tip, doluluk_durumu,
            aidat_bedeli_kurus, arama_anahtarlari
          ) VALUES (
            'bol_' || gen_random_uuid()::TEXT,
            v_blok_id,
            v_d,
            100,
            'daire',
            'dolu',
            p_aidat_kurus,
            ARRAY['daire', v_d::TEXT]
          );
        END LOOP;
      END IF;
    END LOOP;
  ELSE
    FOR v_d IN 1..p_daire_sayisi LOOP
      INSERT INTO bolumler (
        id, yapi_id, bolum_numarasi, arsa_payi, tip, doluluk_durumu,
        aidat_bedeli_kurus, arama_anahtarlari
      ) VALUES (
        'bol_' || gen_random_uuid()::TEXT,
        v_yapi_id,
        v_d,
        100,
        'daire',
        'dolu',
        p_aidat_kurus,
        ARRAY['daire', v_d::TEXT]
      );
    END LOOP;
  END IF;

  v_yillik_gelir_kurus := (
    CASE WHEN v_tur = 'site' AND NOT v_tum_bloklari_yonet THEN v_blok_sayisi ELSE v_toplam_bolum_sayisi END
  )::BIGINT * p_aidat_kurus * 12;

  INSERT INTO isletme_projeleri (
    id, yapi_id, yapi_adi, yonetici_id, kesinlesti_mi, ek_mi, gecici_mi,
    donem_baslangici, donem_bitisi, aidat_gunu, son_odeme_musadesi, faiz_orani, aktif_mi
  ) VALUES (
    v_proje_id, v_yapi_id, v_yapi_adi, p_actor_uid, FALSE, FALSE, FALSE,
    v_bugun, v_bitis, 1, 5, v_faiz_orani, TRUE
  );

  INSERT INTO butceler (
    yapi_id, faiz_orani, aidat_gunu, son_odeme_musadesi, donem_baslangici, donem_bitisi
  ) VALUES (
    v_yapi_id, v_faiz_orani, 1, 5, v_bugun, v_bitis
  );

  INSERT INTO alt_butceler (
    id, yapi_id, tip, fon_turu, kategori, kategori_kodu, miktar_kurus, dagitim_modeli
  ) VALUES (
    v_alt_butce_id, v_yapi_id, 'gelir', 'isletme', 'Aidat', 'aidat', v_yillik_gelir_kurus, 'esit'
  );

  INSERT INTO cuzdanlar (
    id, yapi_id, aktor_id, aktor_turu, aktorun_gorunen_adi, gorunen_ad, tip, tur, fon_turu
  ) VALUES (
    v_genel_cuzdan_id, v_yapi_id, v_yapi_id,
    CASE WHEN v_tur = 'site' THEN 'topluYapi' ELSE 'anaYapi' END,
    v_yapi_adi, 'Genel', 'genel', 'varlik', 'isletme'
  );

  INSERT INTO cuzdanlar (
    id, yapi_id, aktor_id, aktor_turu, aktorun_gorunen_adi, gorunen_ad, tip, tur, fon_turu
  ) VALUES (
    v_ana_cuzdan_id, v_yapi_id, v_yapi_id,
    CASE WHEN v_tur = 'site' THEN 'topluYapi' ELSE 'anaYapi' END,
    v_yapi_adi,
    CASE WHEN v_iban IS NOT NULL THEN 'Ana Banka Hesabı' ELSE 'Nakit Kasa' END,
    CASE WHEN v_iban IS NOT NULL THEN 'banka' ELSE 'nakit' END,
    'varlik',
    'isletme'
  );

  INSERT INTO periyodik_tahakkuk_sablonlari (
    id, yapi_id, yonetici_id, tip, fon_turu, kategori, kategori_kodu,
    aciklama_sablonu, periyot, baslangic_donemi, tetikleme_gunu, son_odeme_musadesi,
    dagitim_modeli, varsayilan_sorumluluk_tipi, sabit_toplam_tutar_kurus, aktif_mi
  ) VALUES (
    v_sablon_id, v_yapi_id, p_actor_uid, 'gelir', 'isletme', 'Aidat', 'aidat',
    '{donem} Aidat', 'aylik', v_donem_bas, 1, 5,
    'esit', CASE WHEN v_tur = 'site' AND NOT v_tum_bloklari_yonet THEN 'yapi' ELSE 'malik' END,
    (
      CASE WHEN v_tur = 'site' AND NOT v_tum_bloklari_yonet THEN v_blok_sayisi ELSE v_toplam_bolum_sayisi END
    )::BIGINT * p_aidat_kurus,
    TRUE
  );

  INSERT INTO denetim_kayitlari (
    id, yapi_id, koleksiyon, dokuman_id, islem_tipi, yapan_kullanici_id, yeni_ozet, kaynak_olusturulma_tarihi
  ) VALUES (
    'den_' || gen_random_uuid()::TEXT,
    v_yapi_id,
    'yapilar',
    v_yapi_id,
    'create',
    p_actor_uid,
    mask_sensitive_fields(jsonb_build_object(
      'id', v_yapi_id,
      'yapiId', v_yapi_id,
      'tutarKurus', p_aidat_kurus,
      'ibanNo', v_iban,
      'islemTipi', 'hizliKurulumTamamla'
    )),
    NOW()
  );

  v_sonuc := jsonb_build_object(
    'ok', TRUE,
    'yapiId', v_yapi_id,
    'projeId', v_proje_id,
    'cuzdanId', v_ana_cuzdan_id,
    'sablonId', v_sablon_id,
    'blokSayisi', v_blok_sayisi,
    'toplamBolumSayisi', v_toplam_bolum_sayisi,
    'tumBloklariYonet', v_tum_bloklari_yonet,
    'cronHazirMi', TRUE,
    'ozellikler', v_ozellikler,
    'claimRefreshRequired', TRUE
  );

  UPDATE idempotency_keys
    SET yapi_id = v_yapi_id,
        sonuc = v_sonuc
  WHERE idempotency_key = p_idempotency_key;

  RETURN v_sonuc;
END;
$$;

-- 2. Proaktif Rehber Getir (`proaktifRehberGetir`)
CREATE OR REPLACE FUNCTION app_proaktif_rehber_getir(
  p_actor_uid TEXT,
  p_yapi_id TEXT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_yapi RECORD;
  v_ayarlar JSONB;
  v_ozellikler JSONB;
  v_durumlar JSONB;
  v_maddeler JSONB := '[]'::JSONB;
  v_bekleyen_davet INT := 0;
  v_bekleyen_dekont INT := 0;
  v_acik_talep INT := 0;
  v_eksik_arsa_payi INT := 0;
  v_kesin_proje BOOLEAN := FALSE;
  v_toplam INT := 0;
  v_tamam INT := 0;
  v_madde RECORD;
  v_m_durum TEXT;
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM yapi_yetkileri y
    WHERE y.auth_uid = p_actor_uid AND y.yapi_id = p_yapi_id AND y.yonetici_aktif_mi = TRUE
  ) THEN
    RAISE EXCEPTION 'YETKI_YOK: rehberi görüntüleme yetkiniz yok';
  END IF;

  SELECT * INTO v_yapi FROM yapilar WHERE id = p_yapi_id;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'KAYIT_BULUNAMADI: yapı bulunamadı';
  END IF;

  v_ayarlar := COALESCE(v_yapi.ayarlar, '{}'::JSONB);
  v_ozellikler := COALESCE(v_ayarlar -> 'ozellikler', '{}'::JSONB);
  v_durumlar := COALESCE(v_ayarlar -> 'rehberDurumlari', '{}'::JSONB);

  SELECT count(*) INTO v_bekleyen_davet
  FROM kisi_davetler WHERE yapi_id = p_yapi_id AND durum = 'bekliyor';

  SELECT count(*) INTO v_bekleyen_dekont
  FROM odeme_bildirimleri WHERE yapi_id = p_yapi_id AND durum = 'beklemede';

  SELECT count(*) INTO v_acik_talep
  FROM talepler WHERE yapi_id = p_yapi_id AND durum IN ('acik', 'islemde');

  SELECT count(*) INTO v_eksik_arsa_payi
  FROM bolumler WHERE yapi_id = p_yapi_id AND (arsa_payi IS NULL OR arsa_payi <= 0);

  SELECT EXISTS (
    SELECT 1 FROM isletme_projeleri
    WHERE yapi_id = p_yapi_id AND aktif_mi = TRUE AND kesinlesti_mi = TRUE
  ) INTO v_kesin_proje;

  FOR v_madde IN
    SELECT * FROM (VALUES
      ('resmi_bilgi', 'Yasal Risk', 'Resmi bilgiler (Vergi No / Vergi Dairesi) eksik',
       (COALESCE(btrim(v_yapi.vergi_numarasi), '') <> '' AND COALESCE(btrim(v_yapi.vergi_dairesi), '') <> ''),
       '/yapi/' || p_yapi_id || '/ayarlar'),
      ('iban_hesap', 'Finans', 'Ana banka hesabı / IBAN tanımlı değil',
       (jsonb_array_length(COALESCE(v_yapi.banka_hesaplari, '[]'::JSONB)) > 0),
       '/yapi/' || p_yapi_id || '/ayarlar'),
      ('isletme_projesi', 'Yasal Risk', 'İşletme projesi henüz kesinleştirilmedi',
       v_kesin_proje,
       '/yapi/' || p_yapi_id || '/finans'),
      ('davet_kabul', 'Operasyon', v_bekleyen_davet || ' davet henüz kabul edilmedi',
       (v_bekleyen_davet = 0),
       '/yapi/' || p_yapi_id || '/davetler'),
      ('bekleyen_dekont', 'Finans', v_bekleyen_dekont || ' ödeme bildirimi / dekont onay bekliyor',
       (v_bekleyen_dekont = 0),
       '/yapi/' || p_yapi_id || '/odeme-bildirimleri'),
      ('acik_talep', 'Operasyon', v_acik_talep || ' açık arıza / talep bekliyor',
       (v_acik_talep = 0),
       '/yapi/' || p_yapi_id || '/operasyon'),
      ('arsa_payi', 'Yasal Risk', v_eksik_arsa_payi || ' bölümde arsa payı eksik',
       (v_eksik_arsa_payi = 0),
       '/yapi/' || p_yapi_id)
    ) AS t(kod, oncelik, baslik, tamam_mi, rota)
  LOOP
    v_m_durum := COALESCE(v_durumlar ->> v_madde.kod, 'aktif');
    IF v_m_durum <> 'gecerliDegil' THEN
      v_toplam := v_toplam + 1;
      IF v_madde.tamam_mi THEN
        v_tamam := v_tamam + 1;
      END IF;
    END IF;
    v_maddeler := v_maddeler || jsonb_build_object(
      'kod', v_madde.kod,
      'oncelik', v_madde.oncelik,
      'baslik', v_madde.baslik,
      'tamamMi', v_madde.tamam_mi,
      'durum', v_m_durum,
      'rota', v_madde.rota
    );
  END LOOP;

  RETURN jsonb_build_object(
    'ok', TRUE,
    'tamamlanan', v_tamam,
    'toplam', v_toplam,
    'yuzde', CASE WHEN v_toplam = 0 THEN 100 ELSE round((v_tamam::NUMERIC / v_toplam::NUMERIC) * 100) END,
    'ozellikler', v_ozellikler,
    'items', v_maddeler
  );
END;
$$;

-- 3. Proaktif Rehber Maddesini Ertele / Geçerli Değil İşaretle
CREATE OR REPLACE FUNCTION app_proaktif_rehber_isaretle(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_madde_kodu TEXT,
  p_durum TEXT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_durum TEXT := CASE
    WHEN p_durum IN ('ertelendi', 'gecerliDegil', 'aktif') THEN p_durum
    ELSE 'aktif'
  END;
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM yapi_yetkileri y
    WHERE y.auth_uid = p_actor_uid AND y.yapi_id = p_yapi_id AND y.yonetici_aktif_mi = TRUE
  ) THEN
    RAISE EXCEPTION 'YETKI_YOK: rehberi güncelleme yetkiniz yok';
  END IF;

  UPDATE yapilar
    SET ayarlar = jsonb_set(
      COALESCE(ayarlar, '{}'::JSONB),
      ARRAY['rehberDurumlari', btrim(COALESCE(p_madde_kodu, 'genel'))],
      to_jsonb(v_durum),
      TRUE
    ),
    guncellenme_tarihi = NOW()
  WHERE id = p_yapi_id;

  RETURN jsonb_build_object(
    'ok', TRUE,
    'maddeKodu', p_madde_kodu,
    'durum', v_durum
  );
END;
$$;

REVOKE ALL ON FUNCTION app_hizli_kurulum_tamamla(TEXT, TEXT, TEXT, INT, BIGINT, TEXT, TEXT, TEXT, INT, BOOLEAN, JSONB) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_hizli_kurulum_tamamla(TEXT, TEXT, TEXT, INT, BIGINT, TEXT, TEXT, TEXT, INT, BOOLEAN, JSONB) TO service_role;

REVOKE ALL ON FUNCTION app_proaktif_rehber_getir(TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_proaktif_rehber_getir(TEXT, TEXT) TO service_role;

REVOKE ALL ON FUNCTION app_proaktif_rehber_isaretle(TEXT, TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_proaktif_rehber_isaretle(TEXT, TEXT, TEXT, TEXT) TO service_role;
