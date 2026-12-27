-- =============================================================================
-- Bizim Blok — pgTAP: Harici Blok İzolasyonu & Blok Başına Eşit Bölüm
-- =============================================================================

BEGIN;

SELECT plan(5);

-- 1. Site + tüm bloklar yönetimli: 4 blok x 10 bölüm = 40 bölüm
SELECT is(
  (app_hizli_kurulum_tamamla(
    'idem-site-full', 'uid-site-1', 'Tam Site', 10, 100000, NULL, NULL, 'site', 4, TRUE
  ) ->> 'toplamBolumSayisi')::INT,
  40,
  '4 blok x 10 bölüm toplam 40 bölüm olmalıdır'
);

-- 2. Harici bloklu site: Site yöneticisine alt bloklarda yapi_yetkileri verilmemeli
SELECT is(
  (
    SELECT count(*)::INT
    FROM yapi_yetkileri y
    JOIN yapilar b ON b.id = y.yapi_id
    WHERE b.ust_yapi_id = (
      app_hizli_kurulum_tamamla(
        'idem-site-ext', 'uid-site-2', 'Karma Site', 10, 200000, NULL, NULL, 'site', 2, FALSE
      ) ->> 'yapiId'
    )
    AND y.auth_uid = 'uid-site-2'
  ),
  0,
  'Harici yönetim modunda site yöneticisine alt bloklarda yetki atanmamalıdır'
);

-- 3. RLS İzolasyonu: Site yöneticisi A Blok'u yönetir, B Blok harici yöneticidedir
INSERT INTO yapilar (id, ad, tip, tur, yonetici_id, arsa_alani) VALUES
  ('s-iso', 'İzo Site', 'toplu', 'site', 'uid-site-yon', 1000);
INSERT INTO yapilar (id, ad, tip, tur, ust_yapi_id, yonetici_id, arsa_alani) VALUES
  ('b-kendi', 'A Blok', 'ana', 'blok', 's-iso', 'uid-site-yon', 500),
  ('b-harici', 'B Blok', 'ana', 'blok', 's-iso', 'uid-harici-yon', 500);
INSERT INTO bolumler (id, yapi_id, bolum_numarasi, arsa_payi, tip) VALUES
  ('bol-kendi-1', 'b-kendi', 1, 100, 'daire'),
  ('bol-harici-1', 'b-harici', 1, 100, 'daire');
INSERT INTO yapi_yetkileri (auth_uid, yapi_id, aktif_roller, yonetici_aktif_mi) VALUES
  ('uid-site-yon', 's-iso', ARRAY['yonetici'], TRUE),
  ('uid-site-yon', 'b-kendi', ARRAY['yonetici'], TRUE),
  ('uid-harici-yon', 'b-harici', ARRAY['yonetici'], TRUE);

SET LOCAL ROLE authenticated;
SELECT set_config('app.auth_uid', 'uid-site-yon', true);

SELECT is(
  (SELECT array_agg(id ORDER BY id) FROM bolumler WHERE yapi_id IN ('b-kendi', 'b-harici')),
  ARRAY['bol-kendi-1'],
  'Site yöneticisi yalnızca kendi yönettiği bloğun bölümlerini görmelidir'
);

SELECT is(
  (SELECT count(*)::INT FROM bolumler WHERE yapi_id = 'b-harici'),
  0,
  'Site yöneticisi harici yönetilen bloğun iç bölümlerini görememelidir'
);

SELECT set_config('app.auth_uid', 'uid-harici-yon', true);

SELECT is(
  (SELECT array_agg(id ORDER BY id) FROM bolumler WHERE yapi_id = 'b-harici'),
  ARRAY['bol-harici-1'],
  'Harici blok yöneticisi kendi bloğunun bölümlerini görmelidir'
);

SELECT * FROM finish();

ROLLBACK;
