-- =============================================================================
-- Bizim Blok — Faz 1.6 (devam): KVKK (Dışa Aktar / Silme) & Yasal Rapor Özeti
-- Kaynak: docs/04-rbac-security.md, docs/05-api-contracts.md, docs/08-mvp-roadmap.md
-- =============================================================================

-- 1) KVKK Veri Dışa Aktarma (24 saatte 1 rate-limit)
CREATE OR REPLACE FUNCTION app_kvkk_veri_disa_aktar(
  p_actor_uid TEXT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_kisi_id TEXT;
  v_son_talep TIMESTAMPTZ;
  v_talep_id TEXT := 'kvkk_' || gen_random_uuid()::TEXT;
  v_paket JSONB;
BEGIN
  SELECT kisi_id INTO v_kisi_id FROM kullanicilar WHERE id = p_actor_uid;
  IF v_kisi_id IS NULL THEN
    RAISE EXCEPTION 'KIMLIK_DOGRULANMADI: kullanıcı kişi kaydı bulunamadı';
  END IF;

  SELECT MAX(olusturulma_tarihi) INTO v_son_talep
  FROM kvkk_talepleri
  WHERE auth_uid = p_actor_uid
    AND tip = 'export'
    AND durum = 'tamamlandi'
    AND olusturulma_tarihi >= NOW() - INTERVAL '24 hours';

  IF v_son_talep IS NOT NULL THEN
    RAISE EXCEPTION 'RATE_LIMIT_ASILDI: veri dışa aktarma 24 saatte en fazla 1 kez yapılabilir';
  END IF;

  SELECT jsonb_build_object(
    'uretilmeTarihi', NOW() AT TIME ZONE 'Europe/Istanbul',
    'profil', jsonb_build_object(
      'kisiId', k.id,
      'adi', k.adi,
      'tipi', k.tipi,
      'birincilIletisim', k.birincil_iletisim
    ),
    'roller', COALESCE((
      SELECT jsonb_agg(jsonb_build_object(
        'yapiId', r.yapi_id,
        'rolTipi', r.rol_tipi,
        'aktifMi', r.aktif_mi,
        'baslangic', r.baslangic_tarihi
      ))
      FROM kisi_roller r WHERE r.kisi_id = v_kisi_id
    ), '[]'::JSONB),
    'odemeBildirimleri', COALESCE((
      SELECT jsonb_agg(jsonb_build_object(
        'id', ob.id,
        'yapiId', ob.yapi_id,
        'tutarKurus', ob.tutar_kurus,
        'durum', ob.durum,
        'islemTarihi', ob.islem_tarihi
      ))
      FROM odeme_bildirimleri ob WHERE ob.gonderen_kisi_id = v_kisi_id
    ), '[]'::JSONB)
  ) INTO v_paket
  FROM kisiler k
  WHERE k.id = v_kisi_id;

  INSERT INTO kvkk_talepleri (
    id, auth_uid, kisi_id, tip, durum, hukuki_saklama, tamamlanma_tarihi
  ) VALUES (
    v_talep_id, p_actor_uid, v_kisi_id, 'export', 'tamamlandi', FALSE, NOW()
  );

  INSERT INTO denetim_kayitlari (
    id, yapi_id, koleksiyon, dokuman_id, islem_tipi, yapan_kullanici_id, yeni_ozet, kaynak_olusturulma_tarihi
  ) VALUES (
    'den_' || gen_random_uuid()::TEXT, NULL, 'kvkk_talepleri', v_talep_id,
    'kvkkExport', p_actor_uid,
    jsonb_build_object('id', v_talep_id, 'tip', 'export', 'durum', 'tamamlandi'),
    NOW()
  );

  RETURN jsonb_build_object('ok', TRUE, 'talepId', v_talep_id, 'veri', v_paket);
END;
$$;

-- 2) KVKK Verilerimi Sil (Legal hold kontrolü + iletişim kapatma + anonimleştirme)
CREATE OR REPLACE FUNCTION app_kvkk_veri_silme_isle(
  p_actor_uid TEXT,
  p_gerekce TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_kisi_id TEXT;
  v_talep_id TEXT := 'kvkk_' || gen_random_uuid()::TEXT;
  v_aktif_dava_var BOOLEAN := FALSE;
BEGIN
  SELECT kisi_id INTO v_kisi_id FROM kullanicilar WHERE id = p_actor_uid;
  IF v_kisi_id IS NULL THEN
    RAISE EXCEPTION 'KIMLIK_DOGRULANMADI: kullanıcı kişi kaydı bulunamadı';
  END IF;

  -- Aktif dava varsa TCKN/hassas kayıtlar hukuki saklama altına alınır.
  SELECT EXISTS (
    SELECT 1 FROM davalar d
    JOIN kisi_roller r ON r.yapi_id = d.yapi_id AND r.kisi_id = v_kisi_id
    WHERE d.durum NOT IN ('tahsilEdildi', 'reddedildi', 'feragat', 'sulh')
  ) INTO v_aktif_dava_var;

  -- İletişim kanalları kapatılır, arama anahtarları ve birincil iletişim temizlenir.
  UPDATE iletisimler SET aktif_mi = FALSE WHERE kisi_id = v_kisi_id;
  UPDATE kisiler
    SET birincil_iletisim = NULL,
        arama_anahtarlari = '{}'
  WHERE id = v_kisi_id;

  IF NOT v_aktif_dava_var THEN
    DELETE FROM kisi_hassas_veriler WHERE kisi_id = v_kisi_id;
  END IF;

  UPDATE kullanicilar
    SET durum = 'silindi'
  WHERE id = p_actor_uid;

  INSERT INTO kvkk_talepleri (
    id, auth_uid, kisi_id, tip, durum, hukuki_saklama, gerekce, tamamlanma_tarihi
  ) VALUES (
    v_talep_id, p_actor_uid, v_kisi_id, 'erase', 'tamamlandi',
    v_aktif_dava_var, NULLIF(btrim(COALESCE(p_gerekce, '')), ''), NOW()
  );

  INSERT INTO denetim_kayitlari (
    id, yapi_id, koleksiyon, dokuman_id, islem_tipi, yapan_kullanici_id, yeni_ozet, kaynak_olusturulma_tarihi
  ) VALUES (
    'den_' || gen_random_uuid()::TEXT, NULL, 'kvkk_talepleri', v_talep_id,
    'kvkkErase', p_actor_uid,
    jsonb_build_object(
      'id', v_talep_id,
      'tip', 'erase',
      'hukukiSaklama', v_aktif_dava_var,
      'durum', 'tamamlandi'
    ),
    NOW()
  );

  RETURN jsonb_build_object(
    'ok', TRUE,
    'talepId', v_talep_id,
    'durum', 'tamamlandi',
    'hukukiSaklama', v_aktif_dava_var
  );
END;
$$;

REVOKE ALL ON FUNCTION app_kvkk_veri_disa_aktar(TEXT) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION app_kvkk_veri_silme_isle(TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_kvkk_veri_disa_aktar(TEXT) TO service_role;
GRANT EXECUTE ON FUNCTION app_kvkk_veri_silme_isle(TEXT, TEXT) TO service_role;
