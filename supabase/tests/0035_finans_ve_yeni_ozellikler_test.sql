-- =============================================================================
-- Bizim Blok — pgTAP Testleri (0008–0035: Finans, Faz 2/3/4 & Migration 0035)
-- =============================================================================
BEGIN;
SELECT plan(14);

-- 1) Tablo varlık & RLS kontrolleri
SELECT has_table('public', 'odeme_bildirimleri', 'odeme_bildirimleri mevcut');
SELECT has_table('public', 'mutabakat_uyarilari', 'mutabakat_uyarilari mevcut');
SELECT has_table('public', 'avans_bakiyeleri', 'avans_bakiyeleri mevcut');
SELECT has_table('public', 'banka_hareketleri', 'banka_hareketleri mevcut');
SELECT has_table('public', 'devir_teslim_tutanaklari', 'devir_teslim_tutanaklari mevcut');
SELECT has_table('public', 'bildirim_supresyon_listesi', 'bildirim_supresyon_listesi mevcut');
SELECT has_table('public', 'bildirim_saglayici_ayarlari', 'bildirim_saglayici_ayarlari mevcut');
SELECT has_table('public', 'dava_masraflari', 'dava_masraflari mevcut');

-- 2) Yeni RPC güvenlik kontrolleri (authenticated EXECUTE olmamalı)
SELECT ok(
  NOT has_function_privilege('authenticated', 'public.app_asenkron_rapor_talep_et(text,text,text,text)', 'EXECUTE'),
  'authenticated app_asenkron_rapor_talep_et calistiramamali'
);
SELECT ok(
  NOT has_function_privilege('authenticated', 'public.app_bildirim_webhook_isle(text,text,text,text,text,text)', 'EXECUTE'),
  'authenticated app_bildirim_webhook_isle calistiramamali'
);
SELECT ok(
  NOT has_function_privilege('authenticated', 'public.app_bildirim_kuyrugu_isle_cron(int)', 'EXECUTE'),
  'authenticated app_bildirim_kuyrugu_isle_cron calistiramamali'
);
SELECT ok(
  NOT has_function_privilege('authenticated', 'public.app_dava_masraf_ekle(text,text,text,text,bigint)', 'EXECUTE'),
  'authenticated app_dava_masraf_ekle calistiramamali'
);
SELECT ok(
  NOT has_function_privilege('authenticated', 'public.app_dava_masraf_karar_ver(text,text,text,boolean)', 'EXECUTE'),
  'authenticated app_dava_masraf_karar_ver calistiramamali'
);
SELECT ok(
  NOT has_function_privilege('authenticated', 'public.app_sayac_csv_dagit(text,text,text,jsonb)', 'EXECUTE'),
  'authenticated app_sayac_csv_dagit calistiramamali'
);

SELECT * FROM finish();
ROLLBACK;
