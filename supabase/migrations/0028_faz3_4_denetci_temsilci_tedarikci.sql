-- =============================================================================
-- Bizim Blok — Faz 3.4: Bağımsız Denetçi, Blok Temsilcisi & Tedarikçi Portalları
-- Kaynak: docs/04-rbac-security.md, docs/05-api-contracts.md, docs/08-mvp-roadmap.md
-- =============================================================================

CREATE TABLE IF NOT EXISTS denetim_serhleri (
  id TEXT PRIMARY KEY,
  yapi_id TEXT NOT NULL REFERENCES yapilar(id),
  hedef_koleksiyon TEXT,
  hedef_id TEXT,
  yazan_kisi_id TEXT NOT NULL REFERENCES kisiler(id),
  not_metni TEXT NOT NULL CHECK (char_length(not_metni) BETWEEN 3 AND 1000),
  olusturulma_tarihi TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

ALTER TABLE denetim_serhleri ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS denetim_serhleri_select ON denetim_serhleri;
CREATE POLICY denetim_serhleri_select ON denetim_serhleri
  FOR SELECT USING (
    app_is_yapi_yonetici_aktif(yapi_id)
    OR EXISTS (
      SELECT 1 FROM yapi_yetkileri y
      WHERE y.auth_uid = app_auth_uid() AND y.yapi_id = denetim_serhleri.yapi_id
        AND 'denetci' = ANY(y.aktif_roller)
    )
  );

-- 1) Denetçi / Yönetici Maskeli Özet (`genel` cüzdanları ve bireysel sakin borçları gizli)
CREATE OR REPLACE FUNCTION app_denetci_ozet_getir(
  p_actor_uid TEXT,
  p_yapi_id TEXT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_kasa BIGINT := 0;
  v_tah_toplam BIGINT := 0;
  v_tsh_toplam BIGINT := 0;
  v_cuzdanlar JSONB;
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM yapi_yetkileri y
    WHERE y.auth_uid = p_actor_uid
      AND y.yapi_id = p_yapi_id
      AND (y.yonetici_aktif_mi = TRUE OR 'denetci' = ANY(y.aktif_roller) OR 'temsilci' = ANY(y.aktif_roller))
  ) THEN
    RAISE EXCEPTION 'YETKI_YOK: özet raporu görüntüleme yetkiniz yok';
  END IF;

  SELECT COALESCE(SUM(guncel_bakiye_kurus), 0),
         COALESCE(jsonb_agg(jsonb_build_object(
           'id', id, 'gorunenAd', gorunen_ad, 'tip', tip, 'bakiyeKurus', guncel_bakiye_kurus
         )), '[]'::JSONB)
    INTO v_kasa, v_cuzdanlar
  FROM cuzdanlar
  WHERE yapi_id = p_yapi_id AND tip IN ('banka', 'nakit') AND aktif_mi = TRUE;

  SELECT COALESCE(SUM(tutar_kurus), 0) INTO v_tah_toplam
  FROM tahakkuklar WHERE yapi_id = p_yapi_id AND ters_kayit_mi = FALSE;

  SELECT COALESCE(SUM(tutar_kurus), 0) INTO v_tsh_toplam
  FROM tahsilatlar WHERE yapi_id = p_yapi_id AND ters_kayit_mi = FALSE;

  RETURN jsonb_build_object(
    'ok', TRUE,
    'yapiId', p_yapi_id,
    'kasaBankaToplamKurus', v_kasa,
    'tahakkukToplamKurus', v_tah_toplam,
    'tahsilatToplamKurus', v_tsh_toplam,
    'cuzdanOzetleri', v_cuzdanlar
  );
END;
$$;

-- 2) Denetim Şerhi Ekleme
CREATE OR REPLACE FUNCTION app_denetim_serhi_ekle(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_not_metni TEXT,
  p_hedef_koleksiyon TEXT DEFAULT NULL,
  p_hedef_id TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_kisi_id TEXT;
  v_id TEXT := 'ds_' || gen_random_uuid()::TEXT;
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM yapi_yetkileri y
    WHERE y.auth_uid = p_actor_uid
      AND y.yapi_id = p_yapi_id
      AND (y.yonetici_aktif_mi = TRUE OR 'denetci' = ANY(y.aktif_roller))
  ) THEN
    RAISE EXCEPTION 'YETKI_YOK: denetim şerhi ekleme yetkiniz yok';
  END IF;

  SELECT kisi_id INTO v_kisi_id FROM kullanicilar WHERE id = p_actor_uid;
  IF v_kisi_id IS NULL THEN
    RAISE EXCEPTION 'KIMLIK_DOGRULANMADI: kullanıcı kişi kaydı bulunamadı';
  END IF;

  INSERT INTO denetim_serhleri (id, yapi_id, hedef_koleksiyon, hedef_id, yazan_kisi_id, not_metni)
  VALUES (
    v_id, p_yapi_id,
    NULLIF(btrim(COALESCE(p_hedef_koleksiyon, '')), ''),
    NULLIF(btrim(COALESCE(p_hedef_id, '')), ''),
    v_kisi_id, btrim(p_not_metni)
  );

  INSERT INTO denetim_kayitlari (
    id, yapi_id, koleksiyon, dokuman_id, islem_tipi, yapan_kullanici_id, yeni_ozet, kaynak_olusturulma_tarihi
  ) VALUES (
    'den_' || gen_random_uuid()::TEXT, p_yapi_id, 'denetim_serhleri', v_id,
    'create', p_actor_uid,
    jsonb_build_object('id', v_id, 'yapiId', p_yapi_id),
    NOW()
  );

  RETURN jsonb_build_object('ok', TRUE, 'serhId', v_id);
END;
$$;

REVOKE ALL ON FUNCTION app_denetci_ozet_getir(TEXT, TEXT) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION app_denetim_serhi_ekle(TEXT, TEXT, TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_denetci_ozet_getir(TEXT, TEXT) TO service_role;
GRANT EXECUTE ON FUNCTION app_denetim_serhi_ekle(TEXT, TEXT, TEXT, TEXT, TEXT) TO service_role;
