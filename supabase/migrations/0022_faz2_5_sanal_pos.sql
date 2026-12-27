-- =============================================================================
-- Bizim Blok — Faz 2.5: Sanal POS (6493) & İade / Chargeback Altyapısı
-- Kaynak: docs/04-rbac-security.md, docs/05-api-contracts.md, docs/08-mvp-roadmap.md
-- =============================================================================

CREATE TABLE IF NOT EXISTS yapi_pos_yapilandirmalari (
  yapi_id TEXT PRIMARY KEY REFERENCES yapilar(id),
  saglayici TEXT NOT NULL DEFAULT 'iyzico' CHECK (saglayici IN ('iyzico', 'paytr', 'param')),
  mod TEXT NOT NULL DEFAULT 'kapali' CHECK (mod IN ('kapali', 'test', 'canli')),
  komisyon_yansitma TEXT NOT NULL DEFAULT 'yapi' CHECK (komisyon_yansitma IN ('yapi', 'odeyen')),
  aktif_mi BOOLEAN NOT NULL DEFAULT FALSE,
  guncellenme_tarihi TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS odeme_niyetleri (
  id TEXT PRIMARY KEY,
  yapi_id TEXT NOT NULL REFERENCES yapilar(id),
  odeyen_kisi_id TEXT NOT NULL REFERENCES kisiler(id),
  tahakkuk_idleri TEXT[] NOT NULL DEFAULT '{}',
  tutar_kurus BIGINT NOT NULL CHECK (tutar_kurus > 0),
  beklenen_cekim_kurus BIGINT NOT NULL CHECK (beklenen_cekim_kurus > 0),
  taksit INT NOT NULL DEFAULT 1 CHECK (taksit BETWEEN 1 AND 12),
  durum TEXT NOT NULL DEFAULT 'baslatildi' CHECK (
    durum IN (
      'baslatildi', 'isleniyor', 'basarili', 'basarisiz',
      'zamanAsimi', 'kismiIadeEdildi', 'iadeEdildi', 'chargeback'
    )
  ),
  saglayici_islem_id TEXT,
  olusturulma_tarihi TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  guncellenme_tarihi TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS odeme_iade_hareketleri (
  id TEXT PRIMARY KEY,
  niyet_id TEXT NOT NULL REFERENCES odeme_niyetleri(id),
  yapi_id TEXT NOT NULL REFERENCES yapilar(id),
  tip TEXT NOT NULL CHECK (tip IN ('iade', 'chargeback')),
  tutar_kurus BIGINT NOT NULL CHECK (tutar_kurus > 0),
  aciklama TEXT,
  olusturulma_tarihi TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

ALTER TABLE yapi_pos_yapilandirmalari ENABLE ROW LEVEL SECURITY;
ALTER TABLE odeme_niyetleri ENABLE ROW LEVEL SECURITY;
ALTER TABLE odeme_iade_hareketleri ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS yapi_pos_yapilandirmalari_select ON yapi_pos_yapilandirmalari;
CREATE POLICY yapi_pos_yapilandirmalari_select ON yapi_pos_yapilandirmalari
  FOR SELECT USING (app_is_yapi_yonetici_aktif(yapi_id));

DROP POLICY IF EXISTS odeme_niyetleri_select ON odeme_niyetleri;
CREATE POLICY odeme_niyetleri_select ON odeme_niyetleri
  FOR SELECT USING (
    app_is_yapi_yonetici_donem(yapi_id, olusturulma_tarihi)
    OR odeyen_kisi_id = app_kisi_id()
  );

DROP POLICY IF EXISTS odeme_iade_hareketleri_select ON odeme_iade_hareketleri;
CREATE POLICY odeme_iade_hareketleri_select ON odeme_iade_hareketleri
  FOR SELECT USING (app_is_yapi_yonetici_aktif(yapi_id));

-- 1) Sanal POS yapılandırma RPC (`denetim_kayitlari.islem_tipi = 'posConfigChange'`)
CREATE OR REPLACE FUNCTION app_yapi_pos_yapilandir(
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_saglayici TEXT,
  p_mod TEXT,
  p_komisyon_yansitma TEXT DEFAULT 'yapi',
  p_aktif_mi BOOLEAN DEFAULT FALSE
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM yapi_yetkileri y
    WHERE y.auth_uid = p_actor_uid AND y.yapi_id = p_yapi_id AND y.yonetici_aktif_mi = TRUE
  ) THEN
    RAISE EXCEPTION 'YETKI_YOK: Sanal POS ayarlarını değiştirme yetkiniz yok';
  END IF;

  INSERT INTO yapi_pos_yapilandirmalari (
    yapi_id, saglayici, mod, komisyon_yansitma, aktif_mi, guncellenme_tarihi
  ) VALUES (
    p_yapi_id, p_saglayici, p_mod, p_komisyon_yansitma, COALESCE(p_aktif_mi, FALSE), NOW()
  )
  ON CONFLICT (yapi_id) DO UPDATE
    SET saglayici = EXCLUDED.saglayici,
        mod = EXCLUDED.mod,
        komisyon_yansitma = EXCLUDED.komisyon_yansitma,
        aktif_mi = EXCLUDED.aktif_mi,
        guncellenme_tarihi = NOW();

  INSERT INTO denetim_kayitlari (
    id, yapi_id, koleksiyon, dokuman_id, islem_tipi, yapan_kullanici_id, yeni_ozet, kaynak_olusturulma_tarihi
  ) VALUES (
    'den_' || gen_random_uuid()::TEXT, p_yapi_id, 'yapi_pos_yapilandirmalari', p_yapi_id,
    'posConfigChange', p_actor_uid,
    jsonb_build_object(
      'yapiId', p_yapi_id, 'saglayici', p_saglayici,
      'mod', p_mod, 'aktifMi', COALESCE(p_aktif_mi, FALSE)
    ),
    NOW()
  );

  RETURN jsonb_build_object(
    'ok', TRUE, 'yapiId', p_yapi_id, 'saglayici', p_saglayici,
    'mod', p_mod, 'aktifMi', COALESCE(p_aktif_mi, FALSE)
  );
END;
$$;

-- 2) Sanal POS ödeme niyeti başlatma (çift aktif ödeme engelli)
CREATE OR REPLACE FUNCTION app_sanal_pos_odeme_baslat(
  p_idempotency_key TEXT,
  p_actor_uid TEXT,
  p_yapi_id TEXT,
  p_tahakkuk_idleri TEXT[],
  p_tutar_kurus BIGINT,
  p_taksit INT DEFAULT 1
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_kisi_id TEXT;
  v_pos RECORD;
  v_id TEXT := 'on_' || gen_random_uuid()::TEXT;
BEGIN
  SELECT kisi_id INTO v_kisi_id FROM kullanicilar WHERE id = p_actor_uid;
  IF v_kisi_id IS NULL THEN
    RAISE EXCEPTION 'KIMLIK_DOGRULANMADI: kullanıcı kişi kaydı bulunamadı';
  END IF;

  SELECT * INTO v_pos FROM yapi_pos_yapilandirmalari WHERE yapi_id = p_yapi_id;
  IF NOT FOUND OR v_pos.aktif_mi = FALSE OR v_pos.mod = 'kapali' THEN
    RAISE EXCEPTION 'BAKIM_MODU: bu yapıda Sanal POS henüz etkinleştirilmemiş';
  END IF;

  IF p_tutar_kurus IS NULL OR p_tutar_kurus <= 0 THEN
    RAISE EXCEPTION 'DOSYA_GECERSIZ: ödeme tutarı pozitif olmalıdır';
  END IF;

  IF EXISTS (
    SELECT 1 FROM odeme_niyetleri
    WHERE yapi_id = p_yapi_id
      AND odeyen_kisi_id = v_kisi_id
      AND durum IN ('baslatildi', 'isleniyor')
      AND olusturulma_tarihi >= NOW() - INTERVAL '15 minutes'
  ) THEN
    RAISE EXCEPTION 'AKTIF_ODEME_VAR: devam eden bir ödeme işleminiz var';
  END IF;

  INSERT INTO odeme_niyetleri (
    id, yapi_id, odeyen_kisi_id, tahakkuk_idleri,
    tutar_kurus, beklenen_cekim_kurus, taksit, durum
  ) VALUES (
    v_id, p_yapi_id, v_kisi_id, COALESCE(p_tahakkuk_idleri, '{}'::TEXT[]),
    p_tutar_kurus, p_tutar_kurus, GREATEST(1, LEAST(12, COALESCE(p_taksit, 1))), 'baslatildi'
  );

  RETURN jsonb_build_object(
    'ok', TRUE,
    'niyetId', v_id,
    'durum', 'baslatildi',
    'saglayici', v_pos.saglayici,
    'mod', v_pos.mod,
    'redirect3dsUrl', NULL
  );
END;
$$;

REVOKE ALL ON FUNCTION app_yapi_pos_yapilandir(TEXT, TEXT, TEXT, TEXT, TEXT, BOOLEAN) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION app_sanal_pos_odeme_baslat(TEXT, TEXT, TEXT, TEXT[], BIGINT, INT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_yapi_pos_yapilandir(TEXT, TEXT, TEXT, TEXT, TEXT, BOOLEAN) TO service_role;
GRANT EXECUTE ON FUNCTION app_sanal_pos_odeme_baslat(TEXT, TEXT, TEXT, TEXT[], BIGINT, INT) TO service_role;
