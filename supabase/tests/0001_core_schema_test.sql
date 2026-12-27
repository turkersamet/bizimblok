-- =============================================================================
-- Bizim Blok — Faz 1.1 pgTAP Güvenlik, RLS, Trigger & CHECK Testleri
-- Çalıştırma: supabase test db
-- =============================================================================

BEGIN;

SELECT plan(23);

-- -----------------------------------------------------------------------------
-- 1. RLS Etkinliği ve Seed Kontrolü
-- -----------------------------------------------------------------------------
SELECT is(
  (
    SELECT count(*)::INT
    FROM pg_tables
    WHERE schemaname = 'public'
      AND tablename IN (
        'organizasyonlar', 'sistem_ayarlar', 'sistem_yoneticileri', 'kisiler',
        'kisi_ibanlari', 'kisi_hassas_veriler', 'iletisimler', 'kisi_tanimlayicilar',
        'kullanicilar', 'kullanici_cihazlari', 'yapilar', 'bolumler', 'gecmis_sakinler',
        'kisi_davetler', 'kisi_roller', 'yapi_yetkileri', 'organizasyon_yetkileri',
        'kisi_birlestirme_log', 'isletme_projeleri', 'butceler', 'alt_butceler',
        'eski_butceler', 'cuzdanlar', 'periyodik_tahakkuk_sablonlari', 'davalar',
        'kararlar', 'duyurular', 'belgeler', 'talepler', 'tahakkuklar', 'tahsilatlar',
        'faiz_indirimleri', 'odeme_bildirimleri', 'bildirim_kuyrugu', 'rapor_isleri',
        'denetim_kayitlari', 'idempotency_keys', 'kvkk_talepleri', 'cron_calisma_log'
      )
      AND rowsecurity = TRUE
  ),
  39,
  '39 çekirdek tablonun tamamında RLS etkin olmalıdır'
);

SELECT is(
  (
    SELECT count(*)::INT
    FROM sistem_ayarlar
    WHERE anahtar IN ('faz2OtomasyonAktif', 'faz3HukukKurumsalAktif', 'bakimModu')
      AND deger = 'false'::JSONB
  ),
  3,
  'sistem_ayarlar Faz 1 varsayılan bayrakları false olmalıdır'
);

-- -----------------------------------------------------------------------------
-- 2. Test Verisi Kurulumu (postgres / service_role olarak)
-- -----------------------------------------------------------------------------
INSERT INTO organizasyonlar (id, ad, vergi_dairesi, vergi_numarasi, paket_kodu, max_yapi_sayisi, max_bolum_sayisi, abonelik_bitis_tarihi)
VALUES ('org-1', 'Test Yönetim A.Ş.', 'Kadıköy', '1234567890', 'pro', 10, 500, NOW() + INTERVAL '1 year');

INSERT INTO kisiler (id, tipi, adi, yetkili_yapi_idleri) VALUES
  ('kisi-yon', 'gercek', 'Aktif Yönetici', ARRAY['yapi-1']),
  ('kisi-eski', 'gercek', 'Eski Yönetici', ARRAY['yapi-1']),
  ('kisi-malik', 'gercek', 'Malik Ali', ARRAY['yapi-1']),
  ('kisi-ted', 'gercek', 'Tedarikçi Veli', ARRAY['yapi-1']),
  ('kisi-diger', 'gercek', 'Diğer Kişi', ARRAY['yapi-2']);

INSERT INTO kisi_hassas_veriler (kisi_id, kimlik_no) VALUES
  ('kisi-malik', '10000000146'),
  ('kisi-diger', '10000000146');

INSERT INTO kisi_ibanlari (id, kisi_id, banka_adi, iban_no) VALUES
  ('iban-malik', 'kisi-malik', 'Ziraat', 'TR330006100519786457841326'),
  ('iban-ted', 'kisi-ted', 'Garanti', 'TR330006100519786457841326');

INSERT INTO yapilar (id, ad, tip, tur, organizasyon_id, yonetici_id, arsa_alani) VALUES
  ('yapi-1', 'Çınar Apartmanı', 'ana', 'apartman', 'org-1', 'uid-yon', 500),
  ('yapi-2', 'Başka Apartman', 'ana', 'apartman', NULL, 'uid-diger', 400);

INSERT INTO bolumler (id, yapi_id, bolum_numarasi, arsa_payi, tip) VALUES
  ('bol-1', 'yapi-1', 1, 100, 'daire'),
  ('bol-2', 'yapi-1', 2, 100, 'daire');

INSERT INTO cuzdanlar (id, yapi_id, aktor_id, aktor_turu, aktorun_gorunen_adi, gorunen_ad, tip, tur) VALUES
  ('cuz-genel', 'yapi-1', 'yapi-1', 'anaYapi', 'Çınar', 'Genel', 'genel', 'varlik'),
  ('cuz-kasa', 'yapi-1', 'yapi-1', 'anaYapi', 'Çınar', 'Kasa', 'nakit', 'varlik');

INSERT INTO kisi_roller (id, kisi_id, yapi_id, birim_id, birim_tipi, rol_tipi, aktif_mi, baslangic_tarihi) VALUES
  ('rol-ted', 'kisi-ted', 'yapi-1', 'yapi-1', 'anaYapi', 'tedarikci', TRUE, '2025-01-01T00:00:00Z');

INSERT INTO yapi_yetkileri (auth_uid, yapi_id, aktif_roller, gecmis_roller, bolum_idleri, bolum_yetkileri, yonetici_aktif_mi, gorev_baslangic, gorev_bitis, gorev_donemleri) VALUES
  ('uid-yon', 'yapi-1', ARRAY['yonetici'], '{}', '{}', '[]'::JSONB, TRUE, '2026-01-01T00:00:00Z', NULL,
   '[{"baslangic":"2026-01-01T00:00:00Z","bitis":null}]'::JSONB),
  ('uid-eski', 'yapi-1', '{}', ARRAY['yonetici'], '{}', '[]'::JSONB, FALSE, '2025-01-01T00:00:00Z', '2026-01-01T00:00:00Z',
   '[{"baslangic":"2025-01-01T00:00:00Z","bitis":"2026-01-01T00:00:00Z"}]'::JSONB),
  ('uid-malik', 'yapi-1', ARRAY['malik'], '{}', ARRAY['bol-1'],
   '[{"bolum_id":"bol-1","rol_tipi":"malik","baslangic":"2025-06-01T00:00:00Z"}]'::JSONB, FALSE, NULL, NULL, '[]'::JSONB);

INSERT INTO organizasyon_yetkileri (auth_uid, organizasyon_id, aktif_roller) VALUES
  ('uid-org', 'org-1', ARRAY['organizasyonYoneticisi']);

INSERT INTO tahakkuklar (
  id, yapi_id, bolum_id, kaynak_id, kaynak_turu, kaynak_adi, hedef_id, hedef_turu, hedef_adi,
  sorumlu_kisi_id, sorumluluk_tipi, tutar_kurus, kategori, kategori_kodu, aciklama,
  zamani, son_odeme, guncel_anapara_kurus, guncel_bakiye_kurus, olusturan_kullanici_id, olusturulma_tarihi
) VALUES
  ('tah-2025', 'yapi-1', 'bol-1', 'yapi-1', 'anaYapi', 'Çınar', 'bol-1', 'bolum', 'Daire 1',
   'kisi-malik', 'malik', 100000, 'Aidat', 'aidat', '2025 Aidat',
   '2025-03-01T10:00:00Z', '2025-03-15', 100000, 100000, 'uid-eski', '2025-03-01T10:00:00Z'),
  ('tah-2026', 'yapi-1', 'bol-2', 'yapi-1', 'anaYapi', 'Çınar', 'bol-2', 'bolum', 'Daire 2',
   'kisi-diger', 'malik', 150000, 'Aidat', 'aidat', '2026 Aidat',
   '2026-03-01T10:00:00Z', '2026-03-15', 150000, 150000, 'uid-yon', '2026-03-01T10:00:00Z');

INSERT INTO tahsilatlar (
  id, idempotency_key, yapi_id, bolum_id, tahakkuk_id, kaynak_cuzdan_id, kaynak_cuzdan_adi,
  hedef_cuzdan_id, hedef_cuzdan_adi, tutar_kurus, anaparadan_dusen_kurus, faizden_dusen_kurus,
  yontem, mahsup_tipi, olusturan_kullanici_id, zamani
) VALUES
  ('tsh-mahsup', 'idem-m-1', 'yapi-1', 'bol-1', 'tah-2025', 'cuz-genel', 'Genel', 'cuz-kasa', 'Kasa',
   50000, 50000, 0, 'mahsup', 'tersKayit', 'uid-yon', '2026-03-02T10:00:00Z'),
  ('tsh-nakit', 'idem-n-1', 'yapi-1', 'bol-1', 'tah-2026', 'cuz-genel', 'Genel', 'cuz-kasa', 'Kasa',
   50000, 50000, 0, 'nakit', NULL, 'uid-yon', '2026-03-02T10:00:00Z');

INSERT INTO denetim_kayitlari (id, yapi_id, koleksiyon, dokuman_id, islem_tipi, yapan_kullanici_id)
VALUES ('den-1', 'yapi-1', 'tahakkuklar', 'tah-2025', 'create', 'uid-eski');

-- -----------------------------------------------------------------------------
-- 3. CHECK Kısıtları
-- -----------------------------------------------------------------------------
SELECT throws_ok(
  $$INSERT INTO tahakkuklar (
      id, yapi_id, kaynak_id, kaynak_turu, kaynak_adi, hedef_id, hedef_turu, hedef_adi,
      tutar_kurus, kategori, kategori_kodu, aciklama, zamani, guncel_anapara_kurus,
      guncel_bakiye_kurus, olusturan_kullanici_id, aktif_mi
    ) VALUES (
      'tah-bad-aktif', 'yapi-1', 'yapi-1', 'anaYapi', 'Çınar', 'bol-1', 'bolum', 'D1',
      1000, 'Aidat', 'aidat', 'Test', NOW(), 0, 0, 'uid-yon', TRUE
    )$$,
  '23514',
  NULL,
  'guncel_bakiye_kurus = 0 iken aktif_mi = TRUE reddedilmelidir'
);

SELECT throws_ok(
  $$INSERT INTO tahakkuklar (
      id, yapi_id, kaynak_id, kaynak_turu, kaynak_adi, hedef_id, hedef_turu, hedef_adi,
      tutar_kurus, faiz_orani, kategori, kategori_kodu, aciklama, zamani,
      guncel_anapara_kurus, guncel_bakiye_kurus, olusturan_kullanici_id
    ) VALUES (
      'tah-bad-faiz', 'yapi-1', 'yapi-1', 'anaYapi', 'Çınar', 'bol-1', 'bolum', 'D1',
      1000, 25.0, 'Aidat', 'aidat', 'Test', NOW(), 1000, 1000, 'uid-yon'
    )$$,
  '23514',
  NULL,
  'faiz_orani > 20.0 reddedilmelidir'
);

SELECT throws_ok(
  $$INSERT INTO tahakkuklar (
      id, yapi_id, kaynak_id, kaynak_turu, kaynak_adi, hedef_id, hedef_turu, hedef_adi,
      tutar_kurus, yasal_temerrut_faiz_orani, kategori, kategori_kodu, aciklama, zamani,
      guncel_anapara_kurus, guncel_bakiye_kurus, olusturan_kullanici_id
    ) VALUES (
      'tah-bad-temerrut', 'yapi-1', 'yapi-1', 'anaYapi', 'Çınar', 'bol-1', 'bolum', 'D1',
      1000, 21.0, 'Aidat', 'aidat', 'Test', NOW(), 1000, 1000, 'uid-yon'
    )$$,
  '23514',
  NULL,
  'yasal_temerrut_faiz_orani > 20.0 reddedilmelidir'
);

SELECT throws_ok(
  $$INSERT INTO tahsilatlar (
      id, idempotency_key, yapi_id, tahakkuk_id, kaynak_cuzdan_id, kaynak_cuzdan_adi,
      hedef_cuzdan_id, hedef_cuzdan_adi, tutar_kurus, anaparadan_dusen_kurus,
      faizden_dusen_kurus, yontem, olusturan_kullanici_id, zamani
    ) VALUES (
      'tsh-bad-sum', 'idem-bad', 'yapi-1', 'tah-2025', 'cuz-genel', 'Genel',
      'cuz-kasa', 'Kasa', 50000, 40000, 0, 'nakit', 'uid-yon', NOW()
    )$$,
  '23514',
  NULL,
  'tahsilatlar dağılım toplamı tutar_kurus eşitliği zorunlu olmalıdır'
);

-- -----------------------------------------------------------------------------
-- 4. Append-Only ve Değişmez Alan Trigger'ları
-- -----------------------------------------------------------------------------
SELECT throws_ok(
  $$DELETE FROM tahakkuklar WHERE id = 'tah-2025'$$,
  'P0001',
  'APPEND_ONLY_DELETE_FORBIDDEN: tahakkuklar tablosundan kayıt silinemez',
  'tahakkuklar tablosundan silme engellenmelidir'
);

SELECT throws_ok(
  $$DELETE FROM tahsilatlar WHERE id = 'tsh-nakit'$$,
  'P0001',
  'APPEND_ONLY_DELETE_FORBIDDEN: tahsilatlar tablosundan kayıt silinemez',
  'tahsilatlar tablosundan silme engellenmelidir'
);

SELECT throws_ok(
  $$DELETE FROM denetim_kayitlari WHERE id = 'den-1'$$,
  'P0001',
  'APPEND_ONLY_DELETE_FORBIDDEN: denetim_kayitlari tablosundan kayıt silinemez',
  'denetim_kayitlari tablosundan silme engellenmelidir'
);

SELECT throws_ok(
  $$UPDATE denetim_kayitlari SET dokuman_id = 'hack' WHERE id = 'den-1'$$,
  'P0001',
  'APPEND_ONLY_UPDATE_FORBIDDEN: denetim_kayitlari tablosundaki kayıt güncellenemez',
  'denetim_kayitlari tablosunda güncelleme engellenmelidir'
);

SELECT throws_ok(
  $$UPDATE tahsilatlar SET aciklama = 'deneme' WHERE id = 'tsh-mahsup'$$,
  'P0001',
  'MAHSUP_UPDATE_FORBIDDEN: mahsup tahsilatları güncellenemez, ters kayıt kullanılmalıdır',
  'mahsup tahsilatı güncellenememelidir'
);

SELECT throws_ok(
  $$UPDATE tahsilatlar SET fon_turu = 'demirbas' WHERE id = 'tsh-nakit'$$,
  'P0001',
  'IMMUTABLE_FIELD_UPDATE_FORBIDDEN: tahsilatlar kimlik/yöntem/fon/grup alanları değiştirilemez',
  'tahsilat değişmez alanı güncellenememelidir'
);

SELECT throws_ok(
  $$UPDATE tahakkuklar SET tutar_kurus = 999999 WHERE id = 'tah-2025'$$,
  'P0001',
  'IMMUTABLE_FIELD_UPDATE_FORBIDDEN: tahakkuklar kimlik/tutar/taraf/sorumluluk/şablon/bütçe/açıklama alanları değiştirilemez',
  'tahakkuk tutar_kurus alanı değiştirilememelidir'
);

SELECT throws_ok(
  $$UPDATE tahakkuklar SET sorumlu_kisi_id = 'kisi-diger' WHERE id = 'tah-2025'$$,
  'P0001',
  'IMMUTABLE_FIELD_UPDATE_FORBIDDEN: sorumlu_kisi_id yalnızca kisiBirlestir RPC ile güncellenebilir',
  'sorumlu_kisi_id normal update ile değiştirilememelidir'
);

-- -----------------------------------------------------------------------------
-- 5. mask_sensitive_fields(jsonb) Allowlist PII Maskeleme
-- -----------------------------------------------------------------------------
SELECT is(
  mask_sensitive_fields(jsonb_build_object(
    'id', 'tah-1',
    'tutarKurus', 125050,
    'tckn', '10000000146',
    'ibanNo', 'TR330006100519786457841326',
    'telefon', '+905321234567',
    'eposta', 'ali@domain.com',
    'acikAdres', 'Örnek Mah. No:1',
    'dekontPath', 'yapilar/y1/dekontlar/a.pdf',
    'gizliBilinmeyenAlan', 'SIZMAMALI'
  )),
  jsonb_build_object(
    'id', 'tah-1',
    'tutarKurus', 125050,
    'tckn', '***********',
    'ibanNo', 'TR33****1326',
    'telefon', '05** *** ** **',
    'eposta', '***@***',
    'acikAdres', '[MASKED]',
    'dekontPath', '[MASKED]'
  ),
  'mask_sensitive_fields PII alanlarını maskelemeli ve allowlist dışı alanları elemelidir'
);

-- -----------------------------------------------------------------------------
-- 6. RLS İzolasyonu ve Doğrudan İstemci Yazma Reddi (authenticated rolü)
-- -----------------------------------------------------------------------------
SET LOCAL ROLE authenticated;

-- 6.1 Doğrudan yazma reddi (malik)
SELECT set_config('app.auth_uid', 'uid-malik', true);
SELECT set_config('app.kisi_id', 'kisi-malik', true);

SELECT throws_ok(
  $$INSERT INTO tahakkuklar (
      id, yapi_id, kaynak_id, kaynak_turu, kaynak_adi, hedef_id, hedef_turu, hedef_adi,
      tutar_kurus, kategori, kategori_kodu, aciklama, zamani, guncel_anapara_kurus,
      guncel_bakiye_kurus, olusturan_kullanici_id
    ) VALUES (
      'tah-client', 'yapi-1', 'yapi-1', 'anaYapi', 'Çınar', 'bol-1', 'bolum', 'D1',
      1000, 'Aidat', 'aidat', 'Hack', NOW(), 1000, 1000, 'uid-malik'
    )$$,
  '42501',
  NULL,
  'İstemci tahakkuklar tablosuna doğrudan INSERT yapamamalıdır'
);

SELECT throws_ok(
  $$INSERT INTO yapi_yetkileri (auth_uid, yapi_id, yonetici_aktif_mi)
    VALUES ('uid-malik', 'yapi-1', TRUE)$$,
  '42501',
  NULL,
  'İstemci yapi_yetkileri tablosuna doğrudan yazamamalıdır'
);

-- 6.2 Malik sadece kendi sorumlu_kisi_id tahakkukunu görür
SELECT is(
  (SELECT array_agg(id ORDER BY id) FROM tahakkuklar),
  ARRAY['tah-2025'],
  'Malik yalnızca kendi sorumlu olduğu tahakkuku görebilmelidir'
);

-- 6.3 Hassas veri (TCKN) izolasyonu
SELECT is(
  (SELECT count(*)::INT FROM kisi_hassas_veriler),
  1,
  'kisi_hassas_veriler tablosunda kişi yalnızca kendi kaydını görebilmelidir'
);

-- 6.4 Yönetici Tedarikçi IBAN görebilir, Malik IBAN göremez
SELECT set_config('app.auth_uid', 'uid-yon', true);
SELECT set_config('app.kisi_id', 'kisi-yon', true);

SELECT is(
  (SELECT array_agg(id ORDER BY id) FROM kisi_ibanlari),
  ARRAY['iban-ted'],
  'Yönetici yalnızca yapısındaki tedarikçi/avukat IBAN kaydını görebilmelidir'
);

-- 6.5 Eski yönetici yalnızca kendi görev dönemindeki tahakkuku görebilir
SELECT set_config('app.auth_uid', 'uid-eski', true);
SELECT set_config('app.kisi_id', 'kisi-eski', true);

SELECT is(
  (SELECT array_agg(id ORDER BY id) FROM tahakkuklar),
  ARRAY['tah-2025'],
  'Eski yönetici yalnızca kendi görev dönemindeki [baslangic, bitis) tahakkuku görebilmelidir'
);

-- 6.6 Organizasyon yöneticisi bağlı yapıdaki tüm tahakkukları pozitif okur
SELECT set_config('app.auth_uid', 'uid-org', true);
SELECT set_config('app.kisi_id', 'kisi-org', true);

SELECT is(
  (SELECT array_agg(id ORDER BY id) FROM tahakkuklar),
  ARRAY['tah-2025', 'tah-2026'],
  'organizasyonYoneticisi bağlı yapıdaki tüm tahakkukları okuyabilmelidir'
);

-- 6.7 idempotency_keys istemciye tamamen kapalı (deny-all)
SELECT is(
  (SELECT count(*)::INT FROM idempotency_keys),
  0,
  'idempotency_keys istemciye tamamen kapalı olmalıdır'
);

SELECT * FROM finish();

ROLLBACK;
