-- =============================================================================
-- Bizim Blok — Faz 2.6: SMS / E-posta Bildirim Kuyruğu & İYS Altyapısı
-- Kaynak: docs/04-rbac-security.md, docs/05-api-contracts.md, docs/08-mvp-roadmap.md
-- =============================================================================

CREATE TABLE IF NOT EXISTS organizasyon_sms_bakiyeleri (
  organizasyon_id TEXT PRIMARY KEY REFERENCES organizasyonlar(id),
  kalan_kontor INT NOT NULL DEFAULT 0 CHECK (kalan_kontor >= 0),
  guncellenme_tarihi TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS sms_kontor_hareketleri (
  id TEXT PRIMARY KEY,
  organizasyon_id TEXT NOT NULL REFERENCES organizasyonlar(id),
  tip TEXT NOT NULL CHECK (tip IN ('yukleme', 'harcama', 'iade')),
  adet INT NOT NULL CHECK (adet > 0),
  aciklama TEXT,
  olusturan_kullanici_id TEXT NOT NULL,
  olusturulma_tarihi TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

ALTER TABLE organizasyon_sms_bakiyeleri ENABLE ROW LEVEL SECURITY;
ALTER TABLE sms_kontor_hareketleri ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS organizasyon_sms_bakiyeleri_select ON organizasyon_sms_bakiyeleri;
CREATE POLICY organizasyon_sms_bakiyeleri_select ON organizasyon_sms_bakiyeleri
  FOR SELECT USING (app_is_sistem_yoneticisi());

DROP POLICY IF EXISTS sms_kontor_hareketleri_select ON sms_kontor_hareketleri;
CREATE POLICY sms_kontor_hareketleri_select ON sms_kontor_hareketleri
  FOR SELECT USING (app_is_sistem_yoneticisi());

-- 1) Başarısız bildirimi yeniden deneme (`denetim_kayitlari.islem_tipi = 'bildirimRetry'`)
CREATE OR REPLACE FUNCTION app_bildirim_yeniden_dene(
  p_actor_uid TEXT,
  p_bildirim_id TEXT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_b RECORD;
BEGIN
  SELECT * INTO v_b FROM bildirim_kuyrugu WHERE id = p_bildirim_id FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'KAYIT_BULUNAMADI: bildirim kaydı bulunamadı';
  END IF;

  IF NOT (
    app_is_sistem_yoneticisi()
    OR EXISTS (
      SELECT 1 FROM yapi_yetkileri y
      WHERE y.auth_uid = p_actor_uid AND y.yapi_id = v_b.yapi_id AND y.yonetici_aktif_mi = TRUE
    )
  ) THEN
    RAISE EXCEPTION 'YETKI_YOK: bu bildirimi yeniden deneme yetkiniz yok';
  END IF;

  IF v_b.durum <> 'basarisiz' THEN
    RAISE EXCEPTION 'GECERSIZ_DURUM_GECISI: yalnızca başarısız bildirimler yeniden denenebilir';
  END IF;

  UPDATE bildirim_kuyrugu
    SET durum = 'sirada',
        planlanan_zaman = NOW(),
        hata_mesaji = NULL
  WHERE id = v_b.id;

  INSERT INTO denetim_kayitlari (
    id, yapi_id, koleksiyon, dokuman_id, islem_tipi, yapan_kullanici_id, yeni_ozet, kaynak_olusturulma_tarihi
  ) VALUES (
    'den_' || gen_random_uuid()::TEXT, v_b.yapi_id, 'bildirim_kuyrugu', v_b.id,
    'bildirimRetry', p_actor_uid,
    jsonb_build_object('id', v_b.id, 'kanal', v_b.kanal, 'durum', 'sirada'),
    v_b.planlanan_zaman
  );

  RETURN jsonb_build_object('ok', TRUE, 'bildirimId', v_b.id, 'durum', 'sirada');
END;
$$;

-- 2) SMS Kontör Yükleme RPC
CREATE OR REPLACE FUNCTION app_sms_kontor_yukle(
  p_actor_uid TEXT,
  p_organizasyon_id TEXT,
  p_adet INT,
  p_aciklama TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_yeni_bakiye INT;
BEGIN
  IF p_adet IS NULL OR p_adet <= 0 THEN
    RAISE EXCEPTION 'DOSYA_GECERSIZ: kontör adedi pozitif olmalıdır';
  END IF;

  INSERT INTO organizasyon_sms_bakiyeleri (organizasyon_id, kalan_kontor, guncellenme_tarihi)
  VALUES (p_organizasyon_id, p_adet, NOW())
  ON CONFLICT (organizasyon_id) DO UPDATE
    SET kalan_kontor = organizasyon_sms_bakiyeleri.kalan_kontor + EXCLUDED.kalan_kontor,
        guncellenme_tarihi = NOW()
  RETURNING kalan_kontor INTO v_yeni_bakiye;

  INSERT INTO sms_kontor_hareketleri (id, organizasyon_id, tip, adet, aciklama, olusturan_kullanici_id)
  VALUES (
    'sms_' || gen_random_uuid()::TEXT, p_organizasyon_id, 'yukleme', p_adet,
    NULLIF(btrim(COALESCE(p_aciklama, '')), ''), p_actor_uid
  );

  RETURN jsonb_build_object('ok', TRUE, 'organizasyonId', p_organizasyon_id, 'kalanKontor', v_yeni_bakiye);
END;
$$;

REVOKE ALL ON FUNCTION app_bildirim_yeniden_dene(TEXT, TEXT) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION app_sms_kontor_yukle(TEXT, TEXT, INT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION app_bildirim_yeniden_dene(TEXT, TEXT) TO service_role;
GRANT EXECUTE ON FUNCTION app_sms_kontor_yukle(TEXT, TEXT, INT, TEXT) TO service_role;
