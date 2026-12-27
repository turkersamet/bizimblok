-- =============================================================================
-- Bizim Blok — Faz 3.3: Tam Dönem Kapanışı & Devir-Teslim Tutanakları
-- Kaynak: docs/04-rbac-security.md, docs/05-api-contracts.md, docs/08-mvp-roadmap.md
-- =============================================================================

CREATE TABLE IF NOT EXISTS devir_teslim_tutanaklari (
  id TEXT PRIMARY KEY,
  yapi_id TEXT NOT NULL REFERENCES yapilar(id),
  devreden_kullanici_id TEXT NOT NULL,
  devralan_kullanici_id TEXT,
  durum TEXT NOT NULL DEFAULT 'onayBekliyor'
    CHECK (durum IN ('hazirlaniyor', 'onayBekliyor', 'tamamlandi', 'itirazli')),
  cuzdan_bakiyeleri_ozet_kurus JSONB NOT NULL DEFAULT '[]'::JSONB,
  not_metni TEXT,
  itiraz_nedeni TEXT,
  olusturulma_tarihi TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  karar_tarihi TIMESTAMPTZ
);

ALTER TABLE devir_teslim_tutanaklari ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS devir_teslim_tutanaklari_select ON devir_teslim_tutanaklari;
CREATE POLICY devir_teslim_tutanaklari_select ON devir_teslim_tutanaklari
  FOR SELECT USING (
    app_is_yapi_yonetici_aktif(yapi_id)
    OR devreden_kullanici_id = app_auth_uid()
    OR devralan_kullanici_id = app_auth_uid()
  );

-- 1) Devir-teslim tutanağı oluştur (genel cüzdanları hariç tutan kasa snapshot'ı ile)
CREATE OR REPLACE FUNCTION app_devir_teslim_olustur(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_devralan_kullanici_id TEXT DEFAULT NULL,
  p_not_metni TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_id TEXT := 'dt_' || gen_random_uuid()::TEXT;
  v_ozet JSONB;
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM yapi_yetkileri y
    WHERE y.auth_uid = p_actor_uid AND y.yapi_id = p_yapi_id AND y.yonetici_aktif_mi = TRUE
  ) THEN
    RAISE EXCEPTION 'YETKI_YOK: devir-teslim oluşturma yetkiniz yok';
  END IF;

  SELECT COALESCE(jsonb_agg(jsonb_build_object(
    'cuzdanId', id, 'gorunenAd', gorunen_ad, 'tip', tip, 'bakiyeKurus', guncel_bakiye_kurus
  )), '[]'::JSONB) INTO v_ozet
  FROM cuzdanlar
  WHERE yapi_id = p_yapi_id AND tip IN ('banka', 'nakit') AND aktif_mi = TRUE;

  INSERT INTO devir_teslim_tutanaklari (
    id, yapi_id, devreden_kullanici_id, devralan_kullanici_id,
    durum, cuzdan_bakiyeleri_ozet_kurus, not_metni
  ) VALUES (
    v_id, p_yapi_id, p_actor_uid, NULLIF(btrim(COALESCE(p_devralan_kullanici_id, '')), ''),
    'onayBekliyor', v_ozet, NULLIF(btrim(COALESCE(p_not_metni, '')), '')
  );

  INSERT INTO denetim_kayitlari (
    id, yapi_id, koleksiyon, dokuman_id, islem_tipi, yapan_kullanici_id, yeni_ozet, kaynak_olusturulma_tarihi
  ) VALUES (
    'den_' || gen_random_uuid()::TEXT, p_yapi_id, 'devir_teslim_tutanaklari', v_id,
    'devirTeslim', p_actor_uid,
    jsonb_build_object('id', v_id, 'durum', 'onayBekliyor'),
    NOW()
  );

  RETURN jsonb_build_object('ok', TRUE, 'tutanakId', v_id, 'durum', 'onayBekliyor');
END;
$$;

-- 2) Devir-teslim onayla / itiraz et
CREATE OR REPLACE FUNCTION app_devir_teslim_karar_ver(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_tutanak_id TEXT,
  p_onayla_mi BOOLEAN,
  p_itiraz_nedeni TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_t RECORD;
  v_yeni_durum TEXT := CASE WHEN p_onayla_mi THEN 'tamamlandi' ELSE 'itirazli' END;
BEGIN
  SELECT * INTO v_t FROM devir_teslim_tutanaklari
  WHERE id = p_tutanak_id AND yapi_id = p_yapi_id
  FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'KAYIT_BULUNAMADI: devir-teslim tutanağı bulunamadı';
  END IF;

  IF NOT (
    v_t.devralan_kullanici_id = p_actor_uid
    OR EXISTS (
      SELECT 1 FROM yapi_yetkileri y
      WHERE y.auth_uid = p_actor_uid AND y.yapi_id = p_yapi_id AND y.yonetici_aktif_mi = TRUE
    )
  ) THEN
    RAISE EXCEPTION 'YETKI_YOK: bu tutanağı değerlendirme yetkiniz yok';
  END IF;

  IF NOT p_onayla_mi AND btrim(COALESCE(p_itiraz_nedeni, '')) = '' THEN
    RAISE EXCEPTION 'DOSYA_GECERSIZ: itiraz nedeni zorunludur';
  END IF;

  UPDATE devir_teslim_tutanaklari
    SET durum = v_yeni_durum,
        itiraz_nedeni = CASE WHEN p_onayla_mi THEN NULL ELSE btrim(p_itiraz_nedeni) END,
        karar_tarihi = NOW()
  WHERE id = v_t.id;

  INSERT INTO denetim_kayitlari (
    id, yapi_id, koleksiyon, dokuman_id, islem_tipi, yapan_kullanici_id, yeni_ozet, kaynak_olusturulma_tarihi
  ) VALUES (
    'den_' || gen_random_uuid()::TEXT, p_yapi_id, 'devir_teslim_tutanaklari', v_t.id,
    'devirTeslim', p_actor_uid,
    jsonb_build_object('id', v_t.id, 'durum', v_yeni_durum),
    v_t.olusturulma_tarihi
  );

  RETURN jsonb_build_object('ok', TRUE, 'tutanakId', v_t.id, 'durum', v_yeni_durum);
END;
$$;

REVOKE ALL ON FUNCTION app_devir_teslim_olustur(TEXT, TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION app_devir_teslim_karar_ver(TEXT, TEXT, TEXT, BOOLEAN, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_devir_teslim_olustur(TEXT, TEXT, TEXT, TEXT) TO service_role;
GRANT EXECUTE ON FUNCTION app_devir_teslim_karar_ver(TEXT, TEXT, TEXT, BOOLEAN, TEXT) TO service_role;
