-- =============================================================================
-- Bizim Blok — Migration 0083: `yapilar.yonetici_id` Nullable Modeli
-- 1) `yapilar.yonetici_id` kolonunu nullable yapar.
-- 2) Önceden magic string `'harici_bekliyor'` ile açılmış harici blokların
--    `yonetici_id` değerini temiz `NULL` değerine çeker.
-- 3) `app_hizli_kurulum_tamamla` içinde harici bloklara `'harici_bekliyor'`
--    yerine `NULL` yazar.
-- =============================================================================

ALTER TABLE yapilar
  ALTER COLUMN yonetici_id DROP NOT NULL;

UPDATE yapilar
SET yonetici_id = NULL
WHERE yonetici_id = 'harici_bekliyor';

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
  p_ozellikler JSONB DEFAULT '{}'::JSONB,
  p_harici_blok_indeksleri INT[] DEFAULT NULL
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
  v_harici_indeksler INT[] := COALESCE(p_harici_blok_indeksleri, '{}'::INT[]);
  v_karma_mod BOOLEAN := FALSE;
  v_yonetilen_blok_sayisi INT := 0;
  v_harici_blok_sayisi INT := 0;
  v_blok_harici_mi BOOLEAN := FALSE;
  v_toplam_bolum_sayisi INT := 0;
  v_aidat_hedef_sayisi INT := 0;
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
  IF p_aidat_kurus IS NULL OR p_aidat_kurus <= 0 THEN
    RAISE EXCEPTION 'DOSYA_GECERSIZ: aylık aidat tutarı pozitif olmalıdır';
  END IF;
  IF v_iban IS NOT NULL AND v_iban !~ '^TR[0-9]{24}$' THEN
    RAISE EXCEPTION 'DOSYA_GECERSIZ: IBAN formatı geçersiz';
  END IF;

  IF v_tur = 'site' THEN
    IF array_length(v_harici_indeksler, 1) IS NOT NULL THEN
      v_karma_mod := TRUE;
      FOR v_b IN 1..v_blok_sayisi LOOP
        IF v_b = ANY(v_harici_indeksler) THEN
          v_harici_blok_sayisi := v_harici_blok_sayisi + 1;
        ELSE
          v_yonetilen_blok_sayisi := v_yonetilen_blok_sayisi + 1;
        END IF;
      END LOOP;
    ELSIF v_tum_bloklari_yonet THEN
      v_yonetilen_blok_sayisi := v_blok_sayisi;
      v_harici_blok_sayisi := 0;
    ELSE
      v_yonetilen_blok_sayisi := 0;
      v_harici_blok_sayisi := v_blok_sayisi;
    END IF;

    IF v_yonetilen_blok_sayisi > 0 AND (p_daire_sayisi IS NULL OR p_daire_sayisi < 1 OR p_daire_sayisi > 1000) THEN
      RAISE EXCEPTION 'DOSYA_GECERSIZ: yönetilen bloklar için bölüm sayısı 1-1000 arasında olmalıdır';
    END IF;

    v_toplam_bolum_sayisi := v_yonetilen_blok_sayisi * GREATEST(COALESCE(p_daire_sayisi, 0), 0);
    v_aidat_hedef_sayisi := v_toplam_bolum_sayisi + v_harici_blok_sayisi;
  ELSE
    IF p_daire_sayisi IS NULL OR p_daire_sayisi < 1 OR p_daire_sayisi > 1000 THEN
      RAISE EXCEPTION 'DOSYA_GECERSIZ: bölüm sayısı 1-1000 arasında olmalıdır';
    END IF;
    v_toplam_bolum_sayisi := p_daire_sayisi;
    v_aidat_hedef_sayisi := p_daire_sayisi;
  END IF;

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
          'tumBloklariYonet', v_tum_bloklari_yonet,
          'hariciBlokIndeksleri', v_harici_indeksler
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

      v_blok_harici_mi := CASE
        WHEN v_karma_mod THEN (v_b = ANY(v_harici_indeksler))
        ELSE (NOT v_tum_bloklari_yonet)
      END;

      INSERT INTO yapilar (
        id, ad, tip, tur, ust_yapi_id, yonetici_id, arsa_alani,
        toplam_bolum_sayisi, aktif_proje_bitis_tarihi, aidat_bedeli_kurus,
        arama_anahtarlari, kurulus_tarihi
      ) VALUES (
        v_blok_id, v_blok_adi, 'ana', 'blok', v_yapi_id,
        CASE WHEN v_blok_harici_mi THEN NULL ELSE p_actor_uid END,
        500,
        CASE WHEN v_blok_harici_mi THEN 0 ELSE p_daire_sayisi END,
        v_bitis, p_aidat_kurus,
        app_turkce_ara_normalize(v_yapi_adi || ' ' || v_blok_adi), NOW()
      );

      IF NOT v_blok_harici_mi THEN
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

  v_yillik_gelir_kurus := v_aidat_hedef_sayisi::BIGINT * p_aidat_kurus * 12;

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
    'esit', CASE WHEN v_yonetilen_blok_sayisi = 0 AND v_tur = 'site' THEN 'yapi' ELSE 'malik' END,
    v_aidat_hedef_sayisi::BIGINT * p_aidat_kurus,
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
      'hariciBlokIndeksleri', v_harici_indeksler,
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
    'yonetilenBlokSayisi', v_yonetilen_blok_sayisi,
    'hariciBlokSayisi', v_harici_blok_sayisi,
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

REVOKE ALL ON FUNCTION app_hizli_kurulum_tamamla(TEXT, TEXT, TEXT, INT, BIGINT, TEXT, TEXT, TEXT, INT, BOOLEAN, JSONB, INT[]) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_hizli_kurulum_tamamla(TEXT, TEXT, TEXT, INT, BIGINT, TEXT, TEXT, TEXT, INT, BOOLEAN, JSONB, INT[]) TO service_role;
