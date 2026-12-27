-- =============================================================================
-- Bizim Blok — Faz 1.2 pgTAP Testleri: hizliKurulumTamamla & Türkçe Normalizasyon
-- =============================================================================

BEGIN;

SELECT plan(10);

-- 1. Türkçe normalizasyon paylaşılan vektörü (docs/README.md)
SELECT is(
  app_turkce_ara_normalize('Şişli Işık Ğ-Blok'),
  ARRAY['blok', 'isik', 'sisli'],
  'Türkçe normalizasyon Şişli Işık Ğ-Blok vektörünü doğru üretmelidir'
);

SELECT is(
  app_turkce_ara_normalize('A.B.C.'),
  '{}'::TEXT[],
  '2 karakter altı tokenlar elenmelidir'
);

-- 2. hizliKurulumTamamla mutlu yol
SELECT is(
  (app_hizli_kurulum_tamamla(
    'idem-hk-1',
    'uid-kurucu-1',
    'Çınar Apt.',
    12,
    100000,
    'TR33 0006 1005 1978 6457 8413 26',
    NULL
  ) ->> 'ok')::BOOLEAN,
  TRUE,
  'hizliKurulumTamamla ok=true döndürmelidir'
);

SELECT is(
  (SELECT count(*)::INT FROM bolumler WHERE yapi_id = (
    SELECT yapi_id FROM idempotency_keys WHERE idempotency_key = 'idem-hk-1'
  )),
  12,
  '12 eşit bölüm otomatik oluşturulmalıdır'
);

SELECT is(
  (SELECT tip FROM cuzdanlar WHERE id = (
    SELECT sonuc ->> 'cuzdanId' FROM idempotency_keys WHERE idempotency_key = 'idem-hk-1'
  )),
  'banka',
  'IBAN girildiğinde ana cüzdan banka tipinde oluşturulmalıdır'
);

SELECT is(
  (SELECT faiz_orani FROM isletme_projeleri WHERE id = (
    SELECT sonuc ->> 'projeId' FROM idempotency_keys WHERE idempotency_key = 'idem-hk-1'
  )),
  0.0::DOUBLE PRECISION,
  'Faz 1 varsayılanında (faz2OtomasyonAktif=false) faiz_orani 0.0 olmalıdır'
);

SELECT is(
  (SELECT yeni_ozet ->> 'ibanNo' FROM denetim_kayitlari WHERE yapi_id = (
    SELECT yapi_id FROM idempotency_keys WHERE idempotency_key = 'idem-hk-1'
  ) LIMIT 1),
  'TR33****1326',
  'denetim_kayitlari IBAN bilgisini maskelemiş olmalıdır'
);

-- 3. Idempotency replay aynı sonucu döndürür (yeni yapı oluşturmaz)
SELECT is(
  app_hizli_kurulum_tamamla(
    'idem-hk-1',
    'uid-kurucu-1',
    'Çınar Apt.',
    12,
    100000,
    'TR33 0006 1005 1978 6457 8413 26',
    NULL
  ) ->> 'yapiId',
  (SELECT yapi_id FROM idempotency_keys WHERE idempotency_key = 'idem-hk-1'),
  'Aynı idempotencyKey + payload replay yapıldığında aynı yapiId döndürmelidir'
);

-- 4. Aynı idempotencyKey farklı payload -> IDEMPOTENCY_CAKISMA
SELECT throws_ok(
  $$SELECT app_hizli_kurulum_tamamla('idem-hk-1', 'uid-kurucu-1', 'Farklı Apt.', 12, 100000, NULL, NULL)$$,
  'P0001',
  'IDEMPOTENCY_CAKISMA: idempotencyKey farklı bir istekle kullanılmış',
  'Farklı payload ile aynı idempotencyKey reddedilmelidir'
);

-- 5. Geçersiz IBAN reddi
SELECT throws_ok(
  $$SELECT app_hizli_kurulum_tamamla('idem-hk-bad', 'uid-kurucu-1', 'Test Apt.', 4, 100000, 'INVALID', NULL)$$,
  'P0001',
  'DOSYA_GECERSIZ: IBAN formatı geçersiz',
  'Geçersiz IBAN formatı reddedilmelidir'
);

SELECT * FROM finish();

ROLLBACK;
