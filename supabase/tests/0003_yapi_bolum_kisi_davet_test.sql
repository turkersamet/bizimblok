-- =============================================================================
-- Bizim Blok — Faz 1.3 pgTAP Testleri: Yapı, Bölüm, Kişi, PII Maskeleme, Davet
-- =============================================================================

BEGIN;

SELECT plan(10);

-- 1. Yapı oluşturma & aynı vergi no uyarısı (engelleyici değil)
SELECT is(
  (app_yapi_olustur('uid-yon-13', 'Akasya Apt.', 'ana', 'apartman', 600, NULL, '1234567890', 'Kadıköy') ->> 'ok')::BOOLEAN,
  TRUE,
  'app_yapi_olustur ok=true döndürmelidir'
);

SELECT is(
  app_yapi_olustur('uid-yon-13', 'Akasya 2 Apt.', 'ana', 'apartman', 400, NULL, '1234567890', 'Kadıköy') ->> 'uyari',
  'Benzer bir yapı zaten mevcut (aynı vergi numarası).',
  'Aynı vergi numaralı yapıda engelleyici olmayan uyarı dönmelidir'
);

-- 2. Bölüm oluşturma ve sayaç artışı
SELECT is(
  (app_bolum_olustur(
    'uid-yon-13',
    (SELECT id FROM yapilar WHERE ad = 'Akasya Apt.' LIMIT 1),
    1,
    100,
    'daire',
    '1A',
    1,
    95.0,
    100000
  ) ->> 'ok')::BOOLEAN,
  TRUE,
  'app_bolum_olustur ok=true döndürmelidir'
);

SELECT is(
  (SELECT toplam_bolum_sayisi FROM yapilar WHERE ad = 'Akasya Apt.' LIMIT 1),
  1,
  'Bölüm eklendiğinde yapilar.toplam_bolum_sayisi artmalıdır'
);

-- 3. Kişi oluşturma (TCKN dahil)
SELECT is(
  (app_kisi_olustur(
    'uid-yon-13',
    (SELECT id FROM yapilar WHERE ad = 'Akasya Apt.' LIMIT 1),
    'gercek',
    'Ayşe Yılmaz',
    '+905321234567',
    '10000000146'
  ) ->> 'ok')::BOOLEAN,
  TRUE,
  'app_kisi_olustur ok=true döndürmelidir'
);

-- 4. Eski yönetici için PII maskeleme doğrulaması (`kisiOzetGetir`)
INSERT INTO yapi_yetkileri (auth_uid, yapi_id, aktif_roller, gecmis_roller, yonetici_aktif_mi, gorev_baslangic, gorev_bitis)
VALUES (
  'uid-eski-13',
  (SELECT id FROM yapilar WHERE ad = 'Akasya Apt.' LIMIT 1),
  '{}', ARRAY['yonetici'], FALSE, '2025-01-01T00:00:00Z', '2026-01-01T00:00:00Z'
);

SELECT is(
  (
    SELECT elem ->> 'birincilIletisim'
    FROM jsonb_array_elements(
      app_kisi_ozet_getir('uid-eski-13', (SELECT id FROM yapilar WHERE ad = 'Akasya Apt.' LIMIT 1)) -> 'items'
    ) AS elem
    WHERE elem ->> 'adi' = 'Ayşe Yılmaz'
    LIMIT 1
  ),
  '05** *** ** 67',
  'Eski yönetici kisiOzetGetir içinde telefon numarasını maskeli görmelidir'
);

SELECT is(
  (
    SELECT elem ->> 'maskeliMi'
    FROM jsonb_array_elements(
      app_kisi_ozet_getir('uid-yon-13', (SELECT id FROM yapilar WHERE ad = 'Akasya Apt.' LIMIT 1)) -> 'items'
    ) AS elem
    WHERE elem ->> 'adi' = 'Ayşe Yılmaz'
    LIMIT 1
  ),
  'false',
  'Aktif yönetici kisiOzetGetir içinde maskesiz veriyi görmelidir'
);

-- 5. Davet oluşturma, sahiplenme ve tekrar kullanım engeli
SELECT is(
  (app_davet_olustur(
    'uid-yon-13',
    (SELECT id FROM yapilar WHERE ad = 'Akasya Apt.' LIMIT 1),
    (SELECT id FROM kisiler WHERE adi = 'Ayşe Yılmaz' LIMIT 1),
    'telefon',
    '+905321234567',
    'BLK12345'
  ) ->> 'ok')::BOOLEAN,
  TRUE,
  'app_davet_olustur ok=true döndürmelidir'
);

SELECT is(
  (app_davet_dogrula_ve_sahiplen('uid-sakin-13', 'blk12345') ->> 'claimRefreshRequired')::BOOLEAN,
  TRUE,
  'Davet sahiplenme case-insensitive çalışmalı ve claimRefreshRequired=true dönmelidir'
);

SELECT throws_ok(
  $$SELECT app_davet_dogrula_ve_sahiplen('uid-sakin-13', 'BLK12345')$$,
  'P0001',
  'GECERSIZ_DURUM_GECISI: davet kodu geçersiz veya süresi dolmuş',
  'Kabul edilmiş davet kodu tekrar kullanılamamalıdır'
);

SELECT * FROM finish();

ROLLBACK;
