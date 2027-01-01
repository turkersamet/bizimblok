-- =============================================================================
-- Bizim Blok — Kapsamlı Gerçekçi Demo Veri Paketi (82 / 82 Tablo)
-- Referans Belge : docs/11-demo-veri-paketi.md
-- Firebase Auth  : bizimblok-37cc5 (20 demo kullanıcı, ortak şifre: BizimBlok2026!)
-- Çalıştırma     : supabase db query --remote --yes < supabase/seed_demo.sql
-- İdempotent     : Tüm INSERT ifadeleri ON CONFLICT DO NOTHING kullanır.
--                  Mevcut gerçek kullanıcı/yapı kayıtlarına DOKUNULMAZ.
-- =============================================================================

BEGIN;

-- =============================================================================
-- 1. PLATFORM, SİSTEM AYARLARI & ORGANİZASYONLAR
-- =============================================================================

INSERT INTO sistem_yoneticileri (auth_uid, aktif_mi, mfa_aktif_mi)
VALUES ('usr_sys_01', TRUE, TRUE)
ON CONFLICT DO NOTHING;

INSERT INTO sistem_ayarlar (anahtar, deger, aciklama, guncelleyen_uid) VALUES
  ('demo.paket_surumu', '{"surum": "2026.12.28", "aktif": true}'::JSONB, 'Kapsamlı demo veri paketi sürüm bilgisi', 'usr_sys_01'),
  ('finans.max_gecikme_faiz_orani', '{"yuzde": 5.0, "ust_sinir": 20.0}'::JSONB, 'KMK m.20 varsayılan ve üst sınır gecikme faizi', 'usr_sys_01'),
  ('devir.oto_itiraz_aktif', '{"aktif": true, "gun_siniri": 7}'::JSONB, '7 gün yanıtsız devir-teslim otomatik itiraz kuralı', 'usr_sys_01'),
  ('pos.varsayilan_saglayici', '{"saglayici": "iyzico", "max_taksit": 12}'::JSONB, 'Platform varsayılan sanal POS sağlayıcısı', 'usr_sys_01'),
  ('kvkk.saklama_sureleri', '{"finans_yil": 10, "guvenlik_gun": 180, "idempotency_gun": 90}'::JSONB, 'Yasal saklama ve anonimleştirme süreleri', 'usr_sys_01')
ON CONFLICT DO NOTHING;

INSERT INTO organizasyonlar (
  id, ad, vergi_dairesi, vergi_numarasi, paket_kodu,
  max_yapi_sayisi, max_bolum_sayisi, sms_baslik_durumu, iys_kodu,
  abonelik_bitis_tarihi, aktif_mi
) VALUES
  ('org_marmara', 'Marmara Yönetim Hizmetleri A.Ş.', 'Kadıköy', '6120345678', 'kurumsal', 50, 2500, 'onaylandi', 'IYS-MRM-2026', '2027-12-31T23:59:59+03:00', TRUE),
  ('org_bireysel', 'Boğaziçi Apartman Danışmanlık Ltd.', 'Beşiktaş', '1840987654', 'starter', 10, 200, 'bekliyor', NULL, '2027-06-30T23:59:59+03:00', TRUE)
ON CONFLICT DO NOTHING;

INSERT INTO organizasyon_yetkileri (auth_uid, organizasyon_id, aktif_roller) VALUES
  ('usr_yon_01', 'org_marmara', ARRAY['owner', 'admin']),
  ('usr_den_01', 'org_marmara', ARRAY['auditor']),
  ('usr_yon_03', 'org_bireysel', ARRAY['owner'])
ON CONFLICT DO NOTHING;

-- =============================================================================
-- 2. KİŞİLER, HASSAS VERİLER, IBAN, İLETİŞİM, KULLANICILAR & CİHAZLAR
-- =============================================================================

INSERT INTO kisiler (
  id, tipi, adi, resmi_adi, vergi_dairesi, vergi_numarasi,
  birincil_iletisim, arama_anahtarlari, aktif_mi, birlestirildi_kisi_id
) VALUES
  ('kisi_sys_01', 'gercek', 'Tarık Güven', NULL, NULL, NULL, '+905001000001', ARRAY['tarik', 'guven'], TRUE, NULL),
  ('kisi_yon_01', 'gercek', 'Ahmet Yılmaz', NULL, NULL, NULL, '+905051110001', ARRAY['ahmet', 'yilmaz'], TRUE, NULL),
  ('kisi_yon_02', 'gercek', 'Selin Kaya', NULL, NULL, NULL, '+905051110002', ARRAY['selin', 'kaya'], TRUE, NULL),
  ('kisi_yon_03', 'gercek', 'Murat Demir', NULL, NULL, NULL, '+905051110003', ARRAY['murat', 'demir'], TRUE, NULL),
  ('kisi_yon_eski', 'gercek', 'Kemal Öz', NULL, NULL, NULL, '+905051110004', ARRAY['kemal', 'oz'], TRUE, NULL),
  ('kisi_den_01', 'gercek', 'Ayşe Çelik', NULL, NULL, NULL, '+905051110005', ARRAY['ayse', 'celik'], TRUE, NULL),
  ('kisi_tem_01', 'gercek', 'Hakan Arslan', NULL, NULL, NULL, '+905051110006', ARRAY['hakan', 'arslan'], TRUE, NULL),
  ('kisi_mal_01', 'gercek', 'Zeynep Aksoy', NULL, NULL, NULL, '+905051110007', ARRAY['zeynep', 'aksoy'], TRUE, NULL),
  ('kisi_mal_02', 'gercek', 'Burak Aksoy', NULL, NULL, NULL, '+905051110021', ARRAY['burak', 'aksoy'], TRUE, NULL),
  ('kisi_mal_tuzel', 'tuzel', 'Yıldız Emlak', 'Yıldız Emlak Yatırım A.Ş.', 'Şişli', '9810234567', '+905051110008', ARRAY['yildiz', 'emlak'], TRUE, NULL),
  ('kisi_mal_c1', 'gercek', 'Necati Erdem', NULL, NULL, NULL, '+905051110022', ARRAY['necati', 'erdem'], TRUE, NULL),
  ('kisi_mal_apt1', 'gercek', 'Sevda Kara', NULL, NULL, NULL, '+905051110023', ARRAY['sevda', 'kara'], TRUE, NULL),
  ('kisi_kir_01', 'gercek', 'Emre Şahin', NULL, NULL, NULL, '+905051110009', ARRAY['emre', 'sahin'], TRUE, NULL),
  ('kisi_sak_01', 'gercek', 'Elif Şahin', NULL, NULL, NULL, '+905051110010', ARRAY['elif', 'sahin'], TRUE, NULL),
  ('kisi_kir_eski', 'gercek', 'Serkan Doğan', NULL, NULL, NULL, '+905051110024', ARRAY['serkan', 'dogan'], FALSE, NULL),
  ('kisi_per_guv', 'gercek', 'Mustafa Kurt', NULL, NULL, NULL, '+905051110011', ARRAY['mustafa', 'kurt'], TRUE, NULL),
  ('kisi_per_tek', 'gercek', 'İbrahim Yıldız', NULL, NULL, NULL, '+905051110012', ARRAY['ibrahim', 'yildiz'], TRUE, NULL),
  ('kisi_per_tem', 'gercek', 'Fatma Öztürk', NULL, NULL, NULL, '+905051110013', ARRAY['fatma', 'ozturk'], TRUE, NULL),
  ('kisi_per_dan', 'gercek', 'Ali Koç', NULL, NULL, NULL, '+905051110014', ARRAY['ali', 'koc'], TRUE, NULL),
  ('kisi_ted_asansor', 'tuzel', 'Atlas Asansör', 'Atlas Asansör Bakım Mühendislik Ltd. Şti.', 'Ümraniye', '1020304050', '+905051110015', ARRAY['atlas', 'asansor'], TRUE, NULL),
  ('kisi_ted_temiz', 'tuzel', 'Parlak Temizlik', 'Parlak Kurumsal Temizlik Hizmetleri A.Ş.', 'Ataşehir', '7150628394', '+905051110025', ARRAY['parlak', 'temizlik'], TRUE, NULL),
  ('kisi_av_01', 'gercek', 'Av. Deniz Aydın', NULL, NULL, NULL, '+905051110016', ARRAY['deniz', 'aydin', 'avukat'], TRUE, NULL),
  ('kisi_bek_01', 'gercek', 'Oğuzhan Polat', NULL, NULL, NULL, '+905051110017', ARRAY['oguzhan', 'polat'], TRUE, NULL),
  ('kisi_ask_01', 'gercek', 'Melis Tekin', NULL, NULL, NULL, '+905051110018', ARRAY['melis', 'tekin'], TRUE, NULL),
  ('kisi_eng_01', 'gercek', 'Caner Uslu', NULL, NULL, NULL, '+905051110019', ARRAY['caner', 'uslu'], TRUE, NULL),
  ('kisi_sil_01', 'gercek', 'Anonim Kullanıcı (KVKK)', NULL, NULL, NULL, NULL, ARRAY['anonim'], FALSE, NULL),
  ('kisi_yerel_dup', 'gercek', 'Zeynep A. (Yerel)', NULL, NULL, NULL, '+905051110007', ARRAY['zeynep'], FALSE, 'kisi_mal_01')
ON CONFLICT DO NOTHING;

INSERT INTO kisi_hassas_veriler (kisi_id, kimlik_no, hukuki_saklama, hukuki_saklama_nedeni) VALUES
  ('kisi_mal_01', '10000000146', FALSE, NULL),
  ('kisi_kir_01', '10000000232', FALSE, NULL),
  ('kisi_mal_c1', '10000000318', TRUE, 'İcra dosyası 2026/1458 E. devam ediyor (KVKK silme engeli)'),
  ('kisi_sil_01', NULL, FALSE, 'KVKK anonimleştirme tamamlandı')
ON CONFLICT DO NOTHING;

INSERT INTO kisi_ibanlari (id, kisi_id, banka_adi, sube_adi, hesap_sahibi, iban_no, varsayilan_mi, aktif_mi) VALUES
  ('iban_ted_01', 'kisi_ted_asansor', 'Garanti BBVA', 'Ümraniye', 'Atlas Asansör Bakım Müh. Ltd. Şti.', 'TR330006200000000000001001', TRUE, TRUE),
  ('iban_ted_02', 'kisi_ted_temiz', 'Türkiye İş Bankası', 'Ataşehir', 'Parlak Kurumsal Temizlik A.Ş.', 'TR440006400000000000002002', TRUE, TRUE),
  ('iban_mal_01', 'kisi_mal_01', 'Akbank', 'Kadıköy', 'Zeynep Aksoy', 'TR550004600000000000003003', TRUE, TRUE),
  ('iban_yon_01', 'kisi_yon_01', 'Ziraat Bankası', 'Moda', 'Ahmet Yılmaz', 'TR660001000000000000004004', TRUE, TRUE)
ON CONFLICT DO NOTHING;

INSERT INTO iletisimler (id, kisi_id, tipi, deger, normalize_deger, ticari_ileti_izni, varsayilan_mi, dogrulandi_mi) VALUES
  ('ilt_01', 'kisi_yon_01', 'cepTel', '+905051110001', '+905051110001', TRUE, TRUE, TRUE),
  ('ilt_02', 'kisi_yon_01', 'eposta', 'ahmet.yilmaz@demo.bizimblok.com', 'ahmet.yilmaz@demo.bizimblok.com', TRUE, FALSE, TRUE),
  ('ilt_03', 'kisi_ted_asansor', 'isTel', '+902165550101', '+902165550101', TRUE, TRUE, TRUE),
  ('ilt_04', 'kisi_ted_asansor', 'website', 'https://atlasasansor.demo.bizimblok.com', 'atlasasansor.demo.bizimblok.com', FALSE, FALSE, TRUE),
  ('ilt_05', 'kisi_mal_01', 'evTel', '+902163334455', '+902163334455', FALSE, FALSE, FALSE),
  ('ilt_06', 'kisi_mal_tuzel', 'instagram', '@yildizemlak.demo', 'yildizemlak.demo', FALSE, FALSE, FALSE),
  ('ilt_07', 'kisi_ted_temiz', 'facebook', 'fb.com/parlaktemizlik.demo', 'fb.com/parlaktemizlik.demo', FALSE, FALSE, FALSE)
ON CONFLICT DO NOTHING;

INSERT INTO kullanicilar (
  id, kisi_id, ana_tanimlayici, durum, basarisiz_giris_sayisi,
  kvkk_onaylandi_mi, kullanim_kosullari_onaylandi_mi, aydinlatma_versiyonu, acik_riza_versiyonu, tercihler
) VALUES
  ('usr_sys_01', 'kisi_sys_01', 'admin@demo.bizimblok.com', 'aktif', 0, TRUE, TRUE, 'v2.1', 'v2.1', '{"tema":"koyu","dil":"tr"}'::JSONB),
  ('usr_yon_01', 'kisi_yon_01', 'ahmet.yilmaz@demo.bizimblok.com', 'aktif', 0, TRUE, TRUE, 'v2.1', 'v2.1', '{"tema":"acik","varsayilanYapi":"yapi_zumrut_site"}'::JSONB),
  ('usr_yon_02', 'kisi_yon_02', 'selin.kaya@demo.bizimblok.com', 'aktif', 0, TRUE, TRUE, 'v2.1', 'v2.1', '{"tema":"acik","varsayilanYapi":"yapi_zumrut_c"}'::JSONB),
  ('usr_yon_03', 'kisi_yon_03', 'murat.demir@demo.bizimblok.com', 'aktif', 0, TRUE, TRUE, 'v2.1', 'v2.1', '{"tema":"sistem"}'::JSONB),
  ('usr_yon_eski', 'kisi_yon_eski', 'kemal.oz@demo.bizimblok.com', 'aktif', 0, TRUE, TRUE, 'v2.0', 'v2.0', '{}'::JSONB),
  ('usr_den_01', 'kisi_den_01', 'ayse.celik@demo.bizimblok.com', 'aktif', 0, TRUE, TRUE, 'v2.1', 'v2.1', '{}'::JSONB),
  ('usr_tem_01', 'kisi_tem_01', 'hakan.arslan@demo.bizimblok.com', 'aktif', 0, TRUE, TRUE, 'v2.1', 'v2.1', '{}'::JSONB),
  ('usr_mal_01', 'kisi_mal_01', 'zeynep.aksoy@demo.bizimblok.com', 'aktif', 0, TRUE, TRUE, 'v2.1', 'v2.1', '{"bildirim_sessiz_saat":"22:00-08:00"}'::JSONB),
  ('usr_mal_tuzel', 'kisi_mal_tuzel', 'muhasebe@demo.bizimblok.com', 'aktif', 0, TRUE, TRUE, 'v2.1', 'v2.1', '{}'::JSONB),
  ('usr_kir_01', 'kisi_kir_01', 'emre.sahin@demo.bizimblok.com', 'aktif', 0, TRUE, TRUE, 'v2.1', 'v2.1', '{}'::JSONB),
  ('usr_sak_01', 'kisi_sak_01', 'elif.sahin@demo.bizimblok.com', 'aktif', 0, TRUE, TRUE, 'v2.1', 'v2.1', '{}'::JSONB),
  ('usr_per_guv', 'kisi_per_guv', 'mustafa.kurt@demo.bizimblok.com', 'aktif', 0, TRUE, TRUE, 'v2.1', 'v2.1', '{}'::JSONB),
  ('usr_per_tek', 'kisi_per_tek', 'ibrahim.yildiz@demo.bizimblok.com', 'aktif', 0, TRUE, TRUE, 'v2.1', 'v2.1', '{}'::JSONB),
  ('usr_per_tem', 'kisi_per_tem', 'fatma.ozturk@demo.bizimblok.com', 'aktif', 0, TRUE, TRUE, 'v2.1', 'v2.1', '{}'::JSONB),
  ('usr_per_dan', 'kisi_per_dan', 'ali.koc@demo.bizimblok.com', 'aktif', 0, TRUE, TRUE, 'v2.1', 'v2.1', '{}'::JSONB),
  ('usr_ted_01', 'kisi_ted_asansor', 'servis@demo.bizimblok.com', 'aktif', 0, TRUE, TRUE, 'v2.1', 'v2.1', '{}'::JSONB),
  ('usr_av_01', 'kisi_av_01', 'av.deniz.aydin@demo.bizimblok.com', 'aktif', 0, TRUE, TRUE, 'v2.1', 'v2.1', '{}'::JSONB),
  ('usr_bek_01', 'kisi_bek_01', 'oguzhan.polat@demo.bizimblok.com', 'onayBekliyor', 0, FALSE, FALSE, NULL, NULL, '{}'::JSONB),
  ('usr_ask_01', 'kisi_ask_01', 'melis.tekin@demo.bizimblok.com', 'askiyaAlindi', 5, TRUE, TRUE, 'v2.1', 'v2.1', '{}'::JSONB),
  ('usr_eng_01', 'kisi_eng_01', 'caner.uslu@demo.bizimblok.com', 'engellendi', 8, TRUE, TRUE, 'v2.0', 'v2.0', '{}'::JSONB),
  ('usr_sil_01', 'kisi_sil_01', 'silindi-usr_sil_01', 'silindi', 0, FALSE, FALSE, NULL, NULL, '{}'::JSONB)
ON CONFLICT DO NOTHING;

INSERT INTO kisi_tanimlayicilar (id, tip, normalize_deger, kisi_id, organizasyon_id, kullanici_id, dogrulandi_mi) VALUES
  ('tan_01', 'telefon', '+905051110001', 'kisi_yon_01', 'org_marmara', 'usr_yon_01', TRUE),
  ('tan_02', 'eposta', 'ahmet.yilmaz@demo.bizimblok.com', 'kisi_yon_01', 'org_marmara', 'usr_yon_01', TRUE),
  ('tan_03', 'google', 'google-sub-zeynep-001', 'kisi_mal_01', NULL, 'usr_mal_01', TRUE),
  ('tan_04', 'apple', 'apple-sub-emre-001', 'kisi_kir_01', NULL, 'usr_kir_01', TRUE)
ON CONFLICT DO NOTHING;

INSERT INTO kullanici_cihazlari (kullanici_id, cihaz_id, fcm_token, platform, cihaz_modeli, os_surumu) VALUES
  ('usr_yon_01', 'dev_web_01', 'fcm_demo_yon_web_01', 'web', 'Chrome 131', 'Windows 11'),
  ('usr_yon_01', 'dev_ios_01', 'fcm_demo_yon_ios_01', 'ios', 'iPhone 15 Pro', 'iOS 18.2'),
  ('usr_kir_01', 'dev_and_01', 'fcm_demo_kir_and_01', 'android', 'Samsung S24', 'Android 15'),
  ('usr_per_guv', 'dev_and_02', 'fcm_demo_guv_and_02', 'android', 'Xiaomi Redmi Note 13', 'Android 14')
ON CONFLICT DO NOTHING;

-- =============================================================================
-- 3. YAPILAR, BÖLÜMLER, ROLLER, YETKİLER, DAVETLER & GEÇMİŞ SAKİNLER
-- =============================================================================

INSERT INTO yapilar (
  id, ad, tip, tur, ust_yapi_id, organizasyon_id, yonetici_id,
  iletisim_kisisi_id, iletisim_kisi_adi, adres, arsa_alani,
  vergi_dairesi, vergi_numarasi, blok_sayisi, toplam_bolum_sayisi,
  temsilci_idleri, denetci_idleri, gorevli_idleri,
  aktif_proje_bitis_tarihi, aktif_proje_gecici_mi, aidat_bedeli_kurus,
  arama_anahtarlari, ayarlar, aktif_mi
) VALUES
  ('yapi_zumrut_site', 'Zümrüt Konutları Sitesi', 'toplu', 'site', NULL, 'org_marmara', 'usr_yon_01',
   'kisi_yon_01', 'Ahmet Yılmaz', '{"il":"İstanbul","ilce":"Kadıköy","mahalle":"Suadiye","sokak":"Bağdat Cad. No:120"}'::JSONB, 12400.0,
   'Kadıköy', '4520198765', 3, 12,
   ARRAY['kisi_tem_01'], ARRAY['kisi_den_01'], ARRAY['kisi_per_guv','kisi_per_tek','kisi_per_tem'],
   '2026-12-31', FALSE, NULL,
   ARRAY['zumrut', 'konutlari', 'sitesi', 'suadiye'],
   '{"hariciYonetim":false,"karmaBlok":true,"paraBirimi":"TRY"}'::JSONB, TRUE),

  ('yapi_zumrut_a', 'A Blok', 'ana', 'blok', 'yapi_zumrut_site', 'org_marmara', 'usr_yon_01',
   'kisi_yon_01', 'Ahmet Yılmaz', '{"il":"İstanbul","ilce":"Kadıköy","mahalle":"Suadiye"}'::JSONB, 3200.0,
   'Kadıköy', '4520198765', 0, 5,
   ARRAY[]::TEXT[], ARRAY['kisi_den_01'], ARRAY['kisi_per_tek','kisi_per_tem'],
   '2026-12-31', FALSE, 250000,
   ARRAY['zumrut', 'a', 'blok'],
   '{"hariciYonetim":false}'::JSONB, TRUE),

  ('yapi_zumrut_b', 'B Blok', 'ana', 'blok', 'yapi_zumrut_site', 'org_marmara', 'usr_yon_01',
   'kisi_tem_01', 'Hakan Arslan', '{"il":"İstanbul","ilce":"Kadıköy","mahalle":"Suadiye"}'::JSONB, 3100.0,
   'Kadıköy', '4520198765', 0, 3,
   ARRAY['kisi_tem_01'], ARRAY['kisi_den_01'], ARRAY['kisi_per_tek','kisi_per_tem'],
   '2026-12-31', FALSE, 250000,
   ARRAY['zumrut', 'b', 'blok'],
   '{"hariciYonetim":false}'::JSONB, TRUE),

  ('yapi_zumrut_c', 'C Blok', 'ana', 'blok', 'yapi_zumrut_site', 'org_marmara', 'usr_yon_02',
   'kisi_yon_02', 'Selin Kaya', '{"il":"İstanbul","ilce":"Kadıköy","mahalle":"Suadiye"}'::JSONB, 3100.0,
   'Kadıköy', '3180765432', 0, 2,
   ARRAY[]::TEXT[], ARRAY[]::TEXT[], ARRAY[]::TEXT[],
   '2026-12-31', FALSE, 275000,
   ARRAY['zumrut', 'c', 'blok', 'harici'],
   '{"hariciYonetim":true}'::JSONB, TRUE),

  ('yapi_zumrut_tesis', 'Zümrüt Sosyal Tesis', 'ana', 'tesis', 'yapi_zumrut_site', 'org_marmara', 'usr_yon_01',
   'kisi_yon_01', 'Ahmet Yılmaz', '{"il":"İstanbul","ilce":"Kadıköy","mahalle":"Suadiye"}'::JSONB, 1800.0,
   'Kadıköy', '4520198765', 0, 2,
   ARRAY[]::TEXT[], ARRAY['kisi_den_01'], ARRAY['kisi_per_guv'],
   '2026-12-31', FALSE, NULL,
   ARRAY['zumrut', 'sosyal', 'tesis'],
   '{"hariciYonetim":false,"havuz":true,"sporSalonu":true}'::JSONB, TRUE),

  ('yapi_camlica_apt', 'Çamlıca Apartmanı', 'ana', 'apartman', NULL, 'org_bireysel', 'usr_yon_03',
   'kisi_yon_03', 'Murat Demir', '{"il":"İstanbul","ilce":"Üsküdar","mahalle":"Acıbadem","sokak":"Çamlıca Cad. No:14"}'::JSONB, 850.0,
   'Üsküdar', '7740112233', 0, 4,
   ARRAY[]::TEXT[], ARRAY[]::TEXT[], ARRAY['kisi_per_dan'],
   '2027-12-31', TRUE, 180000,
   ARRAY['camlica', 'apartmani', 'acibadem'],
   '{"hariciYonetim":false,"asansorSayisi":1}'::JSONB, TRUE)
ON CONFLICT DO NOTHING;

INSERT INTO bolumler (
  id, yapi_id, bolum_numarasi, kapi_numarasi, arsa_payi, arsa_payda, tip, kat,
  alan_net, alan_brut, oda_sayisi, iletisim_kisisi_id, iletisim_kisi_adi,
  varsayilan_borc_sorumlu_malik_id, plaka_bilgileri, arama_anahtarlari,
  doluluk_durumu, aidat_bedeli_kurus, gecikmis_bakiye_kurus, en_eski_gecikmis_son_odeme,
  eklentiler, muafiyetler, aktif_mi
) VALUES
  ('bol_a1', 'yapi_zumrut_a', 1, 'Daire 1', 100, 1000, 'daire', 0, 95, 115, '2+1', 'kisi_yon_01', 'Ahmet Yılmaz', 'kisi_yon_01', ARRAY['34ABC101'], ARRAY['daire 1', 'ahmet yilmaz'], 'dolu', 250000, 0, NULL, '{"depo":"D-1"}'::JSONB, ARRAY['asansor'], TRUE),
  ('bol_a2', 'yapi_zumrut_a', 2, 'Daire 2', 120, 1000, 'daire', 1, 115, 138, '3+1', 'kisi_kir_01', 'Emre Şahin', 'kisi_mal_01', ARRAY['34ZYN202','34EMR203'], ARRAY['daire 2', 'emre sahin', 'zeynep aksoy'], 'dolu', 250000, 262500, '2026-11-06', '{"otopark":"K-12"}'::JSONB, ARRAY[]::TEXT[], TRUE),
  ('bol_a3', 'yapi_zumrut_a', 3, 'Daire 3', 120, 1000, 'daire', 2, 115, 138, '3+1', 'kisi_mal_01', 'Zeynep Aksoy', 'kisi_mal_01', ARRAY[]::TEXT[], ARRAY['daire 3', 'bos'], 'bos', 250000, 0, NULL, '{}'::JSONB, ARRAY[]::TEXT[], TRUE),
  ('bol_a4', 'yapi_zumrut_a', 4, 'Daire 4', 140, 1000, 'daire', 3, 140, 168, '4+1', 'kisi_mal_02', 'Burak Aksoy', 'kisi_mal_02', ARRAY['34TDL404'], ARRAY['daire 4', 'burak aksoy'], 'tadilatta', 250000, 565000, '2026-08-06', '{"teras":"18m2"}'::JSONB, ARRAY[]::TEXT[], TRUE),
  ('bol_a5', 'yapi_zumrut_a', 5, 'Dükkan 1', 200, 1000, 'isYeri', 0, 180, 210, 'Açık', 'kisi_mal_tuzel', 'Yıldız Emlak', 'kisi_mal_tuzel', ARRAY['34YLD505'], ARRAY['dukkan 1', 'yildiz emlak'], 'dolu', 450000, 0, NULL, '{"depo":"BOD-2"}'::JSONB, ARRAY[]::TEXT[], TRUE),
  ('bol_b1', 'yapi_zumrut_b', 1, 'Daire 1', 150, 1000, 'daire', 1, 125, 150, '3+1', 'kisi_mal_01', 'Zeynep Aksoy', 'kisi_mal_01', ARRAY['34B0101'], ARRAY['daire 1', 'b blok'], 'dolu', 250000, 0, NULL, '{}'::JSONB, ARRAY[]::TEXT[], TRUE),
  ('bol_b2', 'yapi_zumrut_b', 2, 'Daire 2', 150, 1000, 'daire', 2, 125, 150, '3+1', 'kisi_tem_01', 'Hakan Arslan', 'kisi_tem_01', ARRAY['34HKB202'], ARRAY['daire 2', 'hakan arslan'], 'dolu', 250000, 0, NULL, '{"otopark":"B-04"}'::JSONB, ARRAY[]::TEXT[], TRUE),
  ('bol_b3', 'yapi_zumrut_b', 3, 'Daire 3', 150, 1000, 'daire', 3, 125, 150, '3+1', NULL, NULL, NULL, ARRAY[]::TEXT[], ARRAY['daire 3', 'bos'], 'bos', 250000, 0, NULL, '{}'::JSONB, ARRAY[]::TEXT[], TRUE),
  ('bol_c1', 'yapi_zumrut_c', 1, 'Daire 1', 200, 1000, 'daire', 1, 130, 155, '3+1', 'kisi_mal_c1', 'Necati Erdem', 'kisi_mal_c1', ARRAY['34HRC001'], ARRAY['c blok', 'daire 1'], 'dolu', 275000, 275000, '2026-12-06', '{}'::JSONB, ARRAY[]::TEXT[], TRUE),
  ('bol_c2', 'yapi_zumrut_c', 2, 'Daire 2', 200, 1000, 'daire', 2, 130, 155, '3+1', 'kisi_yon_02', 'Selin Kaya', 'kisi_yon_02', ARRAY['34HRC002'], ARRAY['c blok', 'daire 2'], 'dolu', 275000, 0, NULL, '{}'::JSONB, ARRAY[]::TEXT[], TRUE),
  ('bol_t1', 'yapi_zumrut_tesis', 1, 'Baz İstasyonu', 50, 1000, 'ticariOrtakAlan', 1, 15, 15, 'Alan', 'kisi_yon_01', 'Ahmet Yılmaz', NULL, ARRAY[]::TEXT[], ARRAY['baz istasyonu'], 'dolu', 0, 0, NULL, '{}'::JSONB, ARRAY[]::TEXT[], TRUE),
  ('bol_t2', 'yapi_zumrut_tesis', 2, 'Sosyal Kafe', 150, 1000, 'isYeri', 0, 120, 140, 'Kafe', 'kisi_yon_01', 'Ahmet Yılmaz', NULL, ARRAY[]::TEXT[], ARRAY['sosyal kafe'], 'dolu', 0, 0, NULL, '{}'::JSONB, ARRAY[]::TEXT[], TRUE),
  ('bol_apt1', 'yapi_camlica_apt', 1, 'Daire 1', 250, 1000, 'daire', 0, 90, 108, '2+1', 'kisi_mal_apt1', 'Sevda Kara', 'kisi_mal_apt1', ARRAY['34CML001'], ARRAY['camlica', 'daire 1'], 'dolu', 180000, 180000, '2025-12-31', '{}'::JSONB, ARRAY['asansor'], TRUE),
  ('bol_apt2', 'yapi_camlica_apt', 2, 'Daire 2', 250, 1000, 'daire', 1, 95, 112, '2+1', 'kisi_mal_apt1', 'Sevda Kara', 'kisi_mal_apt1', ARRAY['34CML002'], ARRAY['camlica', 'daire 2'], 'dolu', 180000, 0, NULL, '{}'::JSONB, ARRAY[]::TEXT[], TRUE),
  ('bol_apt3', 'yapi_camlica_apt', 3, 'Daire 3', 250, 1000, 'daire', 2, 95, 112, '2+1', NULL, NULL, NULL, ARRAY[]::TEXT[], ARRAY['camlica', 'daire 3'], 'bos', 180000, 0, NULL, '{}'::JSONB, ARRAY[]::TEXT[], TRUE),
  ('bol_apt4', 'yapi_camlica_apt', 4, 'Dükkan A', 250, 1000, 'isYeri', 0, 110, 128, 'Açık', 'kisi_yon_03', 'Murat Demir', NULL, ARRAY['34CML004'], ARRAY['camlica', 'dukkan a'], 'dolu', 300000, 0, NULL, '{}'::JSONB, ARRAY[]::TEXT[], TRUE)
ON CONFLICT DO NOTHING;

INSERT INTO gecmis_sakinler (id, yapi_id, bolum_id, sakin, ayrilma_nedeni, arsivlenme_tarihi) VALUES
  ('gs_01', 'yapi_zumrut_a', 'bol_a2', '{"kisi_id":"kisi_kir_eski","adi":"Serkan Doğan","rol":"kiraci","giris":"2024-02-01","cikis":"2026-02-20"}'::JSONB, 'Kira sözleşmesi sona erdi', '2026-02-21T10:00:00+03:00'),
  ('gs_02', 'yapi_camlica_apt', 'bol_apt2', '{"kisi_id":"kisi_mal_eski","adi":"Haluk Tan","rol":"malik","giris":"2020-05-01","cikis":"2026-01-15"}'::JSONB, 'Taşınmaz satışı', '2026-01-16T11:30:00+03:00')
ON CONFLICT DO NOTHING;

INSERT INTO kisi_davetler (
  id, yapi_id, kisi_id, davet_eden_kullanici_id, hedef_tip, hedef_normalize_deger,
  davet_kodu_hash, deneme_sayisi, durum, son_gecerlilik_tarihi
) VALUES
  ('dav_01', 'yapi_zumrut_a', 'kisi_bek_01', 'usr_yon_01', 'telefon', '+905051110017', 'hash_demo_dav_01', 0, 'bekliyor', '2027-01-04T23:59:59+03:00'),
  ('dav_02', 'yapi_zumrut_a', 'kisi_kir_01', 'usr_yon_01', 'eposta', 'emre.sahin@demo.bizimblok.com', 'hash_demo_dav_02', 1, 'kabulEdildi', '2026-03-10T23:59:59+03:00'),
  ('dav_03', 'yapi_zumrut_b', 'kisi_mal_02', 'usr_yon_01', 'google', 'burak.aksoy@demo.bizimblok.com', 'hash_demo_dav_03', 0, 'iptalEdildi', '2026-10-15T23:59:59+03:00'),
  ('dav_04', 'yapi_camlica_apt', 'kisi_mal_apt1', 'usr_yon_03', 'apple', 'sevda.kara@demo.bizimblok.com', 'hash_demo_dav_04', 3, 'zamaniDoldu', '2026-11-01T23:59:59+03:00')
ON CONFLICT DO NOTHING;

INSERT INTO kisi_birlestirme_log (id, yapi_id, eski_yerel_kisi_id, yeni_global_kisi_id, islem_yapan_uid, olusturulma_tarihi) VALUES
  ('kbl_01', 'yapi_zumrut_a', 'kisi_yerel_dup', 'kisi_mal_01', 'usr_yon_01', '2026-04-12T14:20:00+03:00')
ON CONFLICT DO NOTHING;

INSERT INTO kisi_roller (
  id, kisi_id, yapi_id, birim_id, birim_tipi, rol_tipi, gorev_alani,
  kurul_uyesi_mi, hisse_orani, iletisim_sorumlusu_mu, aktif_mi, baslangic_tarihi, bitis_tarihi, atayan_kisi_id
) VALUES
  ('rol_01', 'kisi_yon_01', 'yapi_zumrut_site', 'yapi_zumrut_site', 'topluYapi', 'yonetici', NULL, TRUE, NULL, TRUE, TRUE, '2026-01-01T00:00:00+03:00', NULL, 'kisi_yon_01'),
  ('rol_02', 'kisi_yon_01', 'yapi_zumrut_a', 'yapi_zumrut_a', 'blok', 'yonetici', NULL, TRUE, NULL, TRUE, TRUE, '2026-01-01T00:00:00+03:00', NULL, 'kisi_yon_01'),
  ('rol_03', 'kisi_yon_01', 'yapi_zumrut_a', 'bol_a1', 'bolum', 'malik', NULL, FALSE, 100.0000, TRUE, TRUE, '2024-05-01T00:00:00+03:00', NULL, 'kisi_yon_01'),
  ('rol_04', 'kisi_yon_02', 'yapi_zumrut_c', 'yapi_zumrut_c', 'blok', 'yonetici', NULL, TRUE, NULL, TRUE, TRUE, '2025-07-01T00:00:00+03:00', NULL, 'kisi_yon_02'),
  ('rol_05', 'kisi_yon_03', 'yapi_camlica_apt', 'yapi_camlica_apt', 'anaYapi', 'yonetici', NULL, TRUE, NULL, TRUE, TRUE, '2026-07-01T00:00:00+03:00', NULL, 'kisi_yon_03'),
  ('rol_06', 'kisi_yon_eski', 'yapi_camlica_apt', 'yapi_camlica_apt', 'anaYapi', 'yonetici', NULL, FALSE, NULL, FALSE, FALSE, '2025-01-01T00:00:00+03:00', '2026-06-30T23:59:59+03:00', 'kisi_yon_eski'),
  ('rol_07', 'kisi_den_01', 'yapi_zumrut_site', 'yapi_zumrut_site', 'topluYapi', 'denetci', NULL, TRUE, NULL, FALSE, TRUE, '2026-01-01T00:00:00+03:00', NULL, 'kisi_yon_01'),
  ('rol_08', 'kisi_tem_01', 'yapi_zumrut_b', 'yapi_zumrut_b', 'blok', 'temsilci', NULL, TRUE, NULL, TRUE, TRUE, '2026-01-01T00:00:00+03:00', NULL, 'kisi_yon_01'),
  ('rol_09', 'kisi_mal_01', 'yapi_zumrut_a', 'bol_a2', 'bolum', 'malik', NULL, FALSE, 60.0000, TRUE, TRUE, '2022-03-15T00:00:00+03:00', NULL, 'kisi_yon_01'),
  ('rol_10', 'kisi_mal_02', 'yapi_zumrut_a', 'bol_a2', 'bolum', 'malik', NULL, FALSE, 40.0000, FALSE, TRUE, '2022-03-15T00:00:00+03:00', NULL, 'kisi_yon_01'),
  ('rol_11', 'kisi_mal_tuzel', 'yapi_zumrut_a', 'bol_a5', 'bolum', 'malik', NULL, FALSE, 100.0000, TRUE, TRUE, '2023-09-01T00:00:00+03:00', NULL, 'kisi_yon_01'),
  ('rol_12', 'kisi_kir_01', 'yapi_zumrut_a', 'bol_a2', 'bolum', 'kiraci', NULL, FALSE, NULL, TRUE, TRUE, '2026-03-01T00:00:00+03:00', NULL, 'kisi_yon_01'),
  ('rol_13', 'kisi_sak_01', 'yapi_zumrut_a', 'bol_a2', 'bolum', 'sakin', NULL, FALSE, NULL, FALSE, TRUE, '2026-03-01T00:00:00+03:00', NULL, 'kisi_yon_01'),
  ('rol_14', 'kisi_per_guv', 'yapi_zumrut_site', 'yapi_zumrut_site', 'topluYapi', 'personel', 'guvenlik', FALSE, NULL, FALSE, TRUE, '2024-01-15T00:00:00+03:00', NULL, 'kisi_yon_01'),
  ('rol_15', 'kisi_per_tek', 'yapi_zumrut_site', 'yapi_zumrut_site', 'topluYapi', 'personel', 'teknik', FALSE, NULL, FALSE, TRUE, '2024-06-01T00:00:00+03:00', NULL, 'kisi_yon_01'),
  ('rol_16', 'kisi_per_tem', 'yapi_zumrut_site', 'yapi_zumrut_site', 'topluYapi', 'personel', 'temizlik', FALSE, NULL, FALSE, TRUE, '2025-02-01T00:00:00+03:00', NULL, 'kisi_yon_01'),
  ('rol_17', 'kisi_per_dan', 'yapi_camlica_apt', 'yapi_camlica_apt', 'anaYapi', 'personel', 'danisma', FALSE, NULL, FALSE, TRUE, '2023-01-01T00:00:00+03:00', NULL, 'kisi_yon_eski'),
  ('rol_18', 'kisi_ted_asansor', 'yapi_zumrut_site', 'yapi_zumrut_site', 'topluYapi', 'tedarikci', NULL, FALSE, NULL, FALSE, TRUE, '2025-01-01T00:00:00+03:00', NULL, 'kisi_yon_01'),
  ('rol_19', 'kisi_av_01', 'yapi_zumrut_site', 'yapi_zumrut_site', 'topluYapi', 'avukat', NULL, FALSE, NULL, FALSE, TRUE, '2025-03-01T00:00:00+03:00', NULL, 'kisi_yon_01'),
  ('rol_20', 'kisi_mal_c1', 'yapi_zumrut_c', 'bol_c1', 'bolum', 'malik', NULL, FALSE, 100.0000, TRUE, TRUE, '2023-01-01T00:00:00+03:00', NULL, 'kisi_yon_02'),
  ('rol_21', 'kisi_mal_apt1', 'yapi_camlica_apt', 'bol_apt1', 'bolum', 'malik', NULL, FALSE, 100.0000, TRUE, TRUE, '2021-05-01T00:00:00+03:00', NULL, 'kisi_yon_eski')
ON CONFLICT DO NOTHING;

INSERT INTO yapi_yetkileri (
  auth_uid, yapi_id, aktif_roller, gecmis_roller, bolum_idleri, blok_idleri,
  gorev_alanlari, yonetici_aktif_mi, gorev_baslangic, gorev_bitis, gorev_donemleri
) VALUES
  -- Platform Admin (tüm demo yapılara üst erişim)
  ('usr_sys_01', 'yapi_zumrut_site', ARRAY['yonetici'], ARRAY[]::TEXT[], ARRAY[]::TEXT[], ARRAY['yapi_zumrut_a','yapi_zumrut_b','yapi_zumrut_c'], ARRAY[]::TEXT[], TRUE, '2026-01-01T00:00:00+03:00', NULL, '[]'::JSONB),
  ('usr_sys_01', 'yapi_camlica_apt', ARRAY['yonetici'], ARRAY[]::TEXT[], ARRAY[]::TEXT[], ARRAY[]::TEXT[], ARRAY[]::TEXT[], TRUE, '2026-01-01T00:00:00+03:00', NULL, '[]'::JSONB),
  -- Site & Org Yöneticisi (C Blok Harici Yönetim olduğu için C Blok yetkisi YOK)
  ('usr_yon_01', 'yapi_zumrut_site', ARRAY['yonetici'], ARRAY[]::TEXT[], ARRAY[]::TEXT[], ARRAY['yapi_zumrut_a','yapi_zumrut_b'], ARRAY[]::TEXT[], TRUE, '2026-01-01T00:00:00+03:00', NULL, '[]'::JSONB),
  ('usr_yon_01', 'yapi_zumrut_a', ARRAY['yonetici','malik'], ARRAY[]::TEXT[], ARRAY['bol_a1'], ARRAY['yapi_zumrut_a'], ARRAY[]::TEXT[], TRUE, '2026-01-01T00:00:00+03:00', NULL, '[]'::JSONB),
  ('usr_yon_01', 'yapi_zumrut_b', ARRAY['yonetici'], ARRAY[]::TEXT[], ARRAY[]::TEXT[], ARRAY['yapi_zumrut_b'], ARRAY[]::TEXT[], TRUE, '2026-01-01T00:00:00+03:00', NULL, '[]'::JSONB),
  ('usr_yon_01', 'yapi_zumrut_tesis', ARRAY['yonetici'], ARRAY[]::TEXT[], ARRAY[]::TEXT[], ARRAY[]::TEXT[], ARRAY[]::TEXT[], TRUE, '2026-01-01T00:00:00+03:00', NULL, '[]'::JSONB),
  -- Harici Blok Yöneticisi (C Blok) — sitede yalnızca C Blok erişimi, site yönetici yetkisi FALSE
  ('usr_yon_02', 'yapi_zumrut_site', ARRAY[]::TEXT[], ARRAY[]::TEXT[], ARRAY['bol_c2'], ARRAY['yapi_zumrut_c'], ARRAY[]::TEXT[], FALSE, '2025-07-01T00:00:00+03:00', NULL, '[]'::JSONB),
  ('usr_yon_02', 'yapi_zumrut_c', ARRAY['yonetici'], ARRAY[]::TEXT[], ARRAY['bol_c2'], ARRAY['yapi_zumrut_c'], ARRAY[]::TEXT[], TRUE, '2025-07-01T00:00:00+03:00', NULL, '[]'::JSONB),
  -- Çamlıca Apartmanı (Yeni & Eski Yönetici)
  ('usr_yon_03', 'yapi_camlica_apt', ARRAY['yonetici'], ARRAY[]::TEXT[], ARRAY[]::TEXT[], ARRAY[]::TEXT[], ARRAY[]::TEXT[], TRUE, '2026-07-01T00:00:00+03:00', NULL, '[]'::JSONB),
  ('usr_yon_eski', 'yapi_camlica_apt', ARRAY[]::TEXT[], ARRAY['yonetici'], ARRAY[]::TEXT[], ARRAY[]::TEXT[], ARRAY[]::TEXT[], FALSE, '2025-01-01T00:00:00+03:00', '2026-06-30T23:59:59+03:00', '[{"baslangic":"2025-01-01T00:00:00+03:00","bitis":"2026-06-30T23:59:59+03:00"}]'::JSONB),
  -- Denetçi
  ('usr_den_01', 'yapi_zumrut_site', ARRAY['denetci'], ARRAY[]::TEXT[], ARRAY[]::TEXT[], ARRAY['yapi_zumrut_a','yapi_zumrut_b'], ARRAY[]::TEXT[], FALSE, '2026-01-01T00:00:00+03:00', NULL, '[]'::JSONB),
  -- B Blok Temsilcisi (hem site hem B Blok satırı zorunlu)
  ('usr_tem_01', 'yapi_zumrut_site', ARRAY['temsilci','malik'], ARRAY[]::TEXT[], ARRAY['bol_b2'], ARRAY['yapi_zumrut_b'], ARRAY[]::TEXT[], FALSE, '2026-01-01T00:00:00+03:00', NULL, '[]'::JSONB),
  ('usr_tem_01', 'yapi_zumrut_b', ARRAY['temsilci','malik'], ARRAY[]::TEXT[], ARRAY['bol_b2'], ARRAY['yapi_zumrut_b'], ARRAY[]::TEXT[], FALSE, '2026-01-01T00:00:00+03:00', NULL, '[]'::JSONB),
  -- Çoklu Malik (hem site hem A/B Blok satırları)
  ('usr_mal_01', 'yapi_zumrut_site', ARRAY['malik'], ARRAY[]::TEXT[], ARRAY['bol_a2','bol_a3','bol_b1'], ARRAY['yapi_zumrut_a','yapi_zumrut_b'], ARRAY[]::TEXT[], FALSE, '2022-03-15T00:00:00+03:00', NULL, '[]'::JSONB),
  ('usr_mal_01', 'yapi_zumrut_a', ARRAY['malik'], ARRAY[]::TEXT[], ARRAY['bol_a2','bol_a3'], ARRAY['yapi_zumrut_a'], ARRAY[]::TEXT[], FALSE, '2022-03-15T00:00:00+03:00', NULL, '[]'::JSONB),
  ('usr_mal_01', 'yapi_zumrut_b', ARRAY['malik'], ARRAY[]::TEXT[], ARRAY['bol_b1'], ARRAY['yapi_zumrut_b'], ARRAY[]::TEXT[], FALSE, '2022-03-15T00:00:00+03:00', NULL, '[]'::JSONB),
  -- Tüzel Malik (hem site hem A Blok satırı)
  ('usr_mal_tuzel', 'yapi_zumrut_site', ARRAY['malik'], ARRAY[]::TEXT[], ARRAY['bol_a5'], ARRAY['yapi_zumrut_a'], ARRAY[]::TEXT[], FALSE, '2023-09-01T00:00:00+03:00', NULL, '[]'::JSONB),
  ('usr_mal_tuzel', 'yapi_zumrut_a', ARRAY['malik'], ARRAY[]::TEXT[], ARRAY['bol_a5'], ARRAY['yapi_zumrut_a'], ARRAY[]::TEXT[], FALSE, '2023-09-01T00:00:00+03:00', NULL, '[]'::JSONB),
  -- Kiracı (hem site hem A Blok satırı)
  ('usr_kir_01', 'yapi_zumrut_site', ARRAY['kiraci'], ARRAY[]::TEXT[], ARRAY['bol_a2'], ARRAY['yapi_zumrut_a'], ARRAY[]::TEXT[], FALSE, '2026-03-01T00:00:00+03:00', NULL, '[]'::JSONB),
  ('usr_kir_01', 'yapi_zumrut_a', ARRAY['kiraci'], ARRAY[]::TEXT[], ARRAY['bol_a2'], ARRAY['yapi_zumrut_a'], ARRAY[]::TEXT[], FALSE, '2026-03-01T00:00:00+03:00', NULL, '[]'::JSONB),
  -- Hane Halkı / Sakin (hem site hem A Blok satırı)
  ('usr_sak_01', 'yapi_zumrut_site', ARRAY['sakin'], ARRAY[]::TEXT[], ARRAY['bol_a2'], ARRAY['yapi_zumrut_a'], ARRAY[]::TEXT[], FALSE, '2026-03-01T00:00:00+03:00', NULL, '[]'::JSONB),
  ('usr_sak_01', 'yapi_zumrut_a', ARRAY['sakin'], ARRAY[]::TEXT[], ARRAY['bol_a2'], ARRAY['yapi_zumrut_a'], ARRAY[]::TEXT[], FALSE, '2026-03-01T00:00:00+03:00', NULL, '[]'::JSONB),
  -- Personel, Tedarikçi, Avukat
  ('usr_per_guv', 'yapi_zumrut_site', ARRAY['personel'], ARRAY[]::TEXT[], ARRAY[]::TEXT[], ARRAY[]::TEXT[], ARRAY['guvenlik'], FALSE, '2024-01-15T00:00:00+03:00', NULL, '[]'::JSONB),
  ('usr_per_tek', 'yapi_zumrut_site', ARRAY['personel'], ARRAY[]::TEXT[], ARRAY[]::TEXT[], ARRAY[]::TEXT[], ARRAY['teknik'], FALSE, '2024-06-01T00:00:00+03:00', NULL, '[]'::JSONB),
  ('usr_per_tem', 'yapi_zumrut_site', ARRAY['personel'], ARRAY[]::TEXT[], ARRAY[]::TEXT[], ARRAY[]::TEXT[], ARRAY['temizlik'], FALSE, '2025-02-01T00:00:00+03:00', NULL, '[]'::JSONB),
  ('usr_per_dan', 'yapi_camlica_apt', ARRAY['personel'], ARRAY[]::TEXT[], ARRAY[]::TEXT[], ARRAY[]::TEXT[], ARRAY['danisma'], FALSE, '2023-01-01T00:00:00+03:00', NULL, '[]'::JSONB),
  ('usr_ted_01', 'yapi_zumrut_site', ARRAY['tedarikci'], ARRAY[]::TEXT[], ARRAY[]::TEXT[], ARRAY[]::TEXT[], ARRAY[]::TEXT[], FALSE, '2025-01-01T00:00:00+03:00', NULL, '[]'::JSONB),
  ('usr_av_01', 'yapi_zumrut_site', ARRAY['avukat'], ARRAY[]::TEXT[], ARRAY[]::TEXT[], ARRAY[]::TEXT[], ARRAY[]::TEXT[], FALSE, '2025-03-01T00:00:00+03:00', NULL, '[]'::JSONB),
  ('usr_av_01', 'yapi_camlica_apt', ARRAY['avukat'], ARRAY[]::TEXT[], ARRAY[]::TEXT[], ARRAY[]::TEXT[], ARRAY[]::TEXT[], FALSE, '2025-03-01T00:00:00+03:00', NULL, '[]'::JSONB)
ON CONFLICT DO NOTHING;

-- =============================================================================
-- 4. KARARLAR, İŞLETME PROJELERİ, BÜTÇELER & CÜZDANLAR
-- =============================================================================

INSERT INTO kararlar (id, yapi_id, tur, karar_no, baslik, ozet, karar_tarihi) VALUES
  ('kar_gk_01', 'yapi_zumrut_site', 'genelKurul', '2026/01', '2026 Yılı İşletme Projesi ve Aidat Onayı', '2026 işletme bütçesi ve %5 gecikme tazminatı oy çokluğuyla kabul edildi.', '2026-01-18'),
  ('kar_ogk_01', 'yapi_zumrut_site', 'olaganustuGenelKurul', '2026/02', 'Asansör Modernizasyon Ek Bütçesi', 'A ve B blok asansör modernizasyonu için 240.000 TL demirbaş ek bütçesi onaylandı.', '2026-08-22'),
  ('kar_yk_01', 'yapi_zumrut_site', 'yonetimKurulu', '2026/14', 'Yedek Akçe Vadeli Hesap Aktarımı', '20.000 TL işletme hesabından yedek akçe vadeli hesabına aktarıldı.', '2026-10-05'),
  ('kar_dk_01', 'yapi_zumrut_site', 'denetimKurulu', '2026/03', '3. Çeyrek Denetim Raporu Onayı', '2026 Q3 kasa ve banka hareketleri kontrol edilerek onaylandı.', '2026-10-20'),
  ('kar_tk_01', 'yapi_zumrut_site', 'temsilcilerKurulu', '2026/05', 'Ortak Bahçe Aydınlatma Yenilemesi', 'Bahçe LED armatür değişimi için teklif toplama kararı alındı.', '2026-11-11')
ON CONFLICT DO NOTHING;

INSERT INTO isletme_projeleri (
  id, yapi_id, yapi_adi, yonetici_id, karar_id, kesinlesti_mi, ek_mi, gecici_mi,
  donem_baslangici, donem_bitisi, aidat_gunu, son_odeme_musadesi,
  faiz_orani, yasal_temerrut_faiz_orani, ek_butce_limiti, detaylar, aktif_mi
) VALUES
  ('ip_site_2026', 'yapi_zumrut_site', 'Zümrüt Konutları Sitesi', 'usr_yon_01', 'kar_gk_01', TRUE, FALSE, FALSE, '2026-01-01', '2026-12-31', 1, 5, 5.0, 9.0, 250000.0, '2026 yılı asıl işletme projesi.', TRUE),
  ('ip_site_ek_2026', 'yapi_zumrut_site', 'Zümrüt Konutları Sitesi', 'usr_yon_01', 'kar_ogk_01', TRUE, TRUE, FALSE, '2026-09-01', '2026-12-31', 15, 10, 5.0, NULL, NULL, 'Asansör modernizasyon ek bütçe projesi.', TRUE),
  ('ip_apt_gecici', 'yapi_camlica_apt', 'Çamlıca Apartmanı', 'usr_yon_03', NULL, FALSE, FALSE, TRUE, '2027-01-01', '2027-12-31', 1, 5, 5.0, NULL, 50000.0, '2027 yılı geçici işletme projesi taslağı.', TRUE)
ON CONFLICT DO NOTHING;

INSERT INTO butceler (yapi_id, faiz_orani, yasal_temerrut_faiz_orani, aidat_gunu, son_odeme_musadesi, donem_baslangici, donem_bitisi, ek_butce_limiti) VALUES
  ('yapi_zumrut_site', 5.0, 9.0, 1, 5, '2026-01-01', '2026-12-31', 250000.0),
  ('yapi_zumrut_a', 5.0, 9.0, 1, 5, '2026-01-01', '2026-12-31', 100000.0),
  ('yapi_zumrut_c', 5.0, NULL, 1, 5, '2026-01-01', '2026-12-31', 50000.0),
  ('yapi_camlica_apt', 5.0, NULL, 1, 5, '2026-01-01', '2026-12-31', 50000.0)
ON CONFLICT DO NOTHING;

INSERT INTO alt_butceler (id, yapi_id, tip, fon_turu, kategori, kategori_kodu, miktar_kurus, tahakkuk_eden_kurus, dagitim_modeli) VALUES
  ('ab_01', 'yapi_zumrut_site', 'gelir', 'isletme', 'Aylık Aidat', 'AIDAT', 36000000, 36000000, 'esit'),
  ('ab_02', 'yapi_zumrut_site', 'gelir', 'yedekAkce', 'Yedek Akçe (KMK m.32)', 'YEDEK_AKCE', 12000000, 10000000, 'arsaPayi'),
  ('ab_03', 'yapi_zumrut_site', 'gelir', 'demirbas', 'Asansör Modernizasyon', 'DEMIRBAS_ASANSOR', 24000000, 18000000, 'bulunduguKatMax'),
  ('ab_04', 'yapi_zumrut_site', 'gelir', 'isletme', 'Isınma Avansı', 'ISINMA', 18000000, 16500000, 'metrekare'),
  ('ab_05', 'yapi_zumrut_site', 'gider', 'isletme', 'Personel Maaş & SGK', 'GIDER_PERSONEL', 22000000, 20150000, 'esit'),
  ('ab_06', 'yapi_zumrut_site', 'gider', 'kidemTazminati', 'Kıdem Tazminatı Fonu', 'KIDEM_FONU', 4800000, 4400000, 'esit'),
  ('ab_07', 'yapi_zumrut_site', 'gider', 'isletme', 'Asansör Bakım (Kat Bazlı)', 'GIDER_ASANSOR', 3600000, 3300000, 'bulunduguKatMin')
ON CONFLICT DO NOTHING;

INSERT INTO eski_butceler (id, donem_id, yapi_id, butce, arsivleyen_kullanici_id) VALUES
  ('eb_site_2025', '2025', 'yapi_zumrut_site', '{"toplamGelirKurus":72000000,"toplamGiderKurus":68400000,"kapanisFarki":3600000}'::JSONB, 'usr_yon_01'),
  ('eb_apt_2025', '2025', 'yapi_camlica_apt', '{"toplamGelirKurus":9600000,"toplamGiderKurus":9100000,"kapanisFarki":500000}'::JSONB, 'usr_yon_eski')
ON CONFLICT DO NOTHING;

INSERT INTO cuzdanlar (
  id, yapi_id, aktor_id, aktor_turu, aktorun_gorunen_adi, gorunen_ad,
  tip, tur, fon_turu, acilis_bakiye_kurus, guncel_bakiye_kurus, aktif_mi
) VALUES
  ('czd_site_genel', 'yapi_zumrut_site', 'yapi_zumrut_site', 'topluYapi', 'Zümrüt Konutları Sitesi', 'Genel Teknik Cüzdan', 'genel', 'varlik', 'isletme', 0, 0, TRUE),
  ('czd_site_nakit', 'yapi_zumrut_site', 'yapi_zumrut_site', 'topluYapi', 'Zümrüt Konutları Sitesi', 'Yönetim Nakit Kasası', 'nakit', 'varlik', 'isletme', 150000, 485000, TRUE),
  ('czd_site_ziraat', 'yapi_zumrut_site', 'yapi_zumrut_site', 'topluYapi', 'Zümrüt Konutları Sitesi', 'Ziraat İşletme Hesabı', 'banka', 'varlik', 'isletme', 12000000, 18450000, TRUE),
  ('czd_site_yedek', 'yapi_zumrut_site', 'yapi_zumrut_site', 'topluYapi', 'Zümrüt Konutları Sitesi', 'Garanti Yedek Akçe Vadeli', 'banka', 'varlik', 'yedekAkce', 8500000, 14500000, TRUE),
  ('czd_site_demirbas', 'yapi_zumrut_site', 'yapi_zumrut_site', 'topluYapi', 'Zümrüt Konutları Sitesi', 'İş Bankası Demirbaş Hesabı', 'banka', 'varlik', 'demirbas', 0, 6200000, TRUE),
  ('czd_site_kidem', 'yapi_zumrut_site', 'yapi_zumrut_site', 'topluYapi', 'Zümrüt Konutları Sitesi', 'Kıdem Tazminatı Fon Hesabı', 'banka', 'varlik', 'kidemTazminati', 2000000, 4400000, TRUE),
  ('czd_site_kk', 'yapi_zumrut_site', 'yapi_zumrut_site', 'topluYapi', 'Zümrüt Konutları Sitesi', 'Kurumsal Alım Kartı', 'krediKarti', 'borc', 'isletme', 0, -325000, TRUE),
  ('czd_site_kredi', 'yapi_zumrut_site', 'yapi_zumrut_site', 'topluYapi', 'Zümrüt Konutları Sitesi', 'Mantolama Taksit Kredisi', 'kredi', 'borc', 'demirbas', 0, -15000000, TRUE),
  ('czd_c_banka', 'yapi_zumrut_c', 'yapi_zumrut_c', 'blok', 'C Blok', 'C Blok Harici Banka Hesabı', 'banka', 'varlik', 'isletme', 500000, 1875000, TRUE),
  ('czd_apt_banka', 'yapi_camlica_apt', 'yapi_camlica_apt', 'anaYapi', 'Çamlıca Apartmanı', 'Çamlıca Apt. Akbank', 'banka', 'varlik', 'isletme', 2400000, 3120000, TRUE),
  ('czd_apt_nakit', 'yapi_camlica_apt', 'yapi_camlica_apt', 'anaYapi', 'Çamlıca Apartmanı', 'Çamlıca Apt. Elden Kasa', 'nakit', 'varlik', 'isletme', 85000, 110000, TRUE)
ON CONFLICT DO NOTHING;

INSERT INTO cuzdan_transferleri (id, yapi_id, kaynak_cuzdan_id, hedef_cuzdan_id, tutar_kurus, transfer_tipi, karar_id, aciklama, olusturan_kullanici_id) VALUES
  ('trf_01', 'yapi_zumrut_site', 'czd_site_ziraat', 'czd_site_yedek', 2000000, 'fonTransferi', 'kar_yk_01', '2026 Q4 yedek akçe aktarımı', 'usr_yon_01'),
  ('trf_02', 'yapi_zumrut_site', 'czd_site_ziraat', 'czd_site_nakit', 500000, 'virman', NULL, 'Küçük bakım harcamaları kasa takviyesi', 'usr_yon_01')
ON CONFLICT DO NOTHING;

-- =============================================================================
-- 5. PERİYODİK ŞABLONLAR, DAVALAR, TAHAKKUKLAR, TAHSİLATLAR & FİNANSAL AKIŞ
-- =============================================================================

INSERT INTO periyodik_tahakkuk_sablonlari (
  id, yapi_id, yonetici_id, tip, fon_turu, kategori, kategori_kodu, aciklama_sablonu,
  periyot, baslangic_donemi, bitis_donemi, tetikleme_gunu, son_odeme_musadesi,
  dagitim_modeli, varsayilan_sorumluluk_tipi, kistelyevm_uygulansin_mi,
  sabit_toplam_tutar_kurus, haric_bolum_idleri, aktif_mi, son_uretilen_donem,
  revizyon_tarihi, yeni_tutar_kurus
) VALUES
  ('sab_aidat_a', 'yapi_zumrut_a', 'usr_yon_01', 'gelir', 'isletme', 'Aylık Aidat', 'AIDAT', '{donem} A Blok Aidatı', 'aylik', '2026-01', '2026-12', 1, 5, 'esit', 'kiraci', TRUE, NULL, ARRAY['bol_t1'], TRUE, '2026-12', '2027-01-01', 300000),
  ('sab_yedek_q', 'yapi_zumrut_site', 'usr_yon_01', 'gelir', 'yedekAkce', 'Yedek Akçe', 'YEDEK_AKCE', '{donem} Çeyreklik Yedek Akçe', 'ucAylik', '2026-01', NULL, 15, 10, 'arsaPayi', 'malik', FALSE, 3000000, ARRAY[]::TEXT[], TRUE, '2026-10', NULL, NULL),
  ('sab_bakim_h', 'yapi_zumrut_site', 'usr_yon_01', 'gider', 'demirbas', 'Peyzaj Bakım', 'GIDER_PEYZAJ', '{donem} Peyzaj Bakım Gideri', 'altiAylik', '2026-03', NULL, 10, 5, NULL, 'yapi', FALSE, 1800000, ARRAY[]::TEXT[], TRUE, '2026-09', NULL, NULL),
  ('sab_sigorta_y', 'yapi_zumrut_site', 'usr_yon_01', 'gider', 'isletme', 'Ortak Alan Sigorta', 'GIDER_SIGORTA', '{donem} Yıllık Sigorta Poliçesi', 'yillik', '2026-01', NULL, 5, 15, NULL, 'yapi', FALSE, 4200000, ARRAY[]::TEXT[], TRUE, '2026-01', NULL, NULL)
ON CONFLICT DO NOTHING;

INSERT INTO periyodik_uretim_log (id, sablon_id, yapi_id, donem_anahtari, uretilen_adet) VALUES
  ('pul_01', 'sab_aidat_a', 'yapi_zumrut_a', '2026-12', 5),
  ('pul_02', 'sab_yedek_q', 'yapi_zumrut_site', '2026-10', 10)
ON CONFLICT DO NOTHING;

INSERT INTO davalar (
  id, yapi_id, bolum_id, bagli_tahakkuk_idleri, dosya_no, mahkeme_adi,
  avukat_kisi_id, durum, onerilen_durum, onerilen_durum_aciklama, onerilen_masraf_kurus,
  baslangic_tarihi, yasal_temerrut_faiz_orani, hukuki_asama, dava_kategorisi, aciklama
) VALUES
  ('dv_01', 'yapi_zumrut_a', 'bol_a4', ARRAY['thk_04'], '2026/1458 E.', 'İstanbul Anadolu 4. İcra Dairesi', 'kisi_av_01', 'icraTakibi', 'davaAcildi', 'Borçlu itiraz etti, itirazın iptali öneriliyor.', 185000, '2026-09-10', 9.0, 'odemeEmriTeblig', 'aidatIcra', 'Demirbaş asansör payı icra takibi.'),
  ('dv_02', 'yapi_zumrut_b', 'bol_b3', ARRAY[]::TEXT[], '2026/312 E.', 'İstanbul Anadolu 7. Sulh Hukuk', 'kisi_av_01', 'davaAcildi', NULL, NULL, NULL, '2026-06-15', 9.0, 'itirazinIptaliDavasi', 'ortakAlanMudahale', 'Ortak alana izinsiz müdahale davası.'),
  ('dv_03', 'yapi_zumrut_site', NULL, ARRAY[]::TEXT[], '2025/889 E.', 'İstanbul BAM 35. Hukuk Dairesi', 'kisi_av_01', 'istinaf', NULL, NULL, NULL, '2025-11-20', 9.0, 'kesinlesme', 'genelKurulIptal', '2025 GK 4. madde iptal istinaf dosyası.'),
  ('dv_04', 'yapi_camlica_apt', 'bol_apt4', ARRAY[]::TEXT[], '2025/410 E.', 'İstanbul 12. İş Mahkemesi', 'kisi_av_01', 'sulh', NULL, NULL, NULL, '2025-04-02', 9.0, 'kapamaSulhFeragat', 'isciKidemIhbar', 'Eski görevli kıdem tazminatı sulh anlaşması.')
ON CONFLICT DO NOTHING;

INSERT INTO dava_masraflari (id, dava_id, yapi_id, aciklama, tutar_kurus, durum, ekleyen_kullanici_id) VALUES
  ('dm_01', 'dv_01', 'yapi_zumrut_a', 'Tebligat ve posta masrafı', 45000, 'bekliyor', 'usr_av_01'),
  ('dm_02', 'dv_01', 'yapi_zumrut_a', 'İcra başvuru harcı', 180000, 'onaylandi', 'usr_av_01'),
  ('dm_03', 'dv_02', 'yapi_zumrut_b', 'Onaysız ek bilirkişi talebi', 500000, 'reddedildi', 'usr_av_01')
ON CONFLICT DO NOTHING;

INSERT INTO dava_durusma_notlari (id, yapi_id, dava_id, tarih, baslik, not_metni, olusturan_uid) VALUES
  ('ddn_01', 'yapi_zumrut_b', 'dv_02', '2026-12-12', 'Ara Karar ve Keşif', 'Keşif tarihi 2027-02-18 olarak belirlendi.', 'usr_av_01'),
  ('ddn_02', 'yapi_zumrut_a', 'dv_01', '2026-12-20', 'Tebligat Dönüşü', 'Ödeme emri muhtara tebliğ edildi, itiraz süresi bekleniyor.', 'usr_av_01')
ON CONFLICT DO NOTHING;

INSERT INTO ozel_hukuk_kayitlari (id, yapi_id, tur, bolum_bilgisi, aciklama, olusturan_uid) VALUES
  ('oh_01', 'yapi_zumrut_b', 'mirasIntikal', 'B Blok Daire 3', 'Varisler arası veraset ilamı bekleniyor.', 'usr_yon_01'),
  ('oh_02', 'yapi_zumrut_a', 'bosanmaDevri', 'A Blok Daire 2', 'Hisse devri mahkeme ilamı dosyaya eklendi.', 'usr_yon_01'),
  ('oh_03', 'yapi_camlica_apt', 'icraIhalesi', 'Daire 3', 'İcra dairesi satış ilanı bildirimi alındı.', 'usr_yon_03'),
  ('oh_04', 'yapi_zumrut_site', 'kacakKullanim', 'Ortak Bahçe', 'İzinsiz depo yapımı tutanağı düzenlendi.', 'usr_yon_01'),
  ('oh_05', 'yapi_zumrut_site', 'kararIptali', 'Genel Kurul', '2025 Genel Kurul 4. madde iptal talebi.', 'usr_av_01'),
  ('oh_06', 'yapi_zumrut_site', 'muteahhitDonemi', 'Site Geneli', 'İskân öncesi enerji borcu müteahhit rücu takibi.', 'usr_av_01'),
  ('oh_07', 'yapi_camlica_apt', 'kayipDefter', 'Yönetim Arşivi', '2022–2023 karar defteri zayi belgesi alındı.', 'usr_yon_eski')
ON CONFLICT DO NOTHING;

INSERT INTO tahakkuklar (
  id, yapi_id, karsi_yapi_id, bolum_id, kaynak_id, kaynak_turu, kaynak_adi,
  hedef_id, hedef_turu, hedef_adi, sorumlu_kisi_id, sorumluluk_tipi,
  tutar_kurus, fon_turu, kategori, kategori_kodu, alt_butce_id, dagitim_modeli,
  aciklama, sablon_id, karar_id, donem_anahtari, kistelyevm_sira_no,
  faiz_orani, yasal_temerrut_faiz_orani, dava_id, zamani, son_odeme, yonetici_id,
  guncel_anapara_kurus, guncel_bakiye_kurus,
  faiz_tutar_kurus, faiz_guncel_bakiye_kurus,
  faiz_temerrut_tutar_kurus, faiz_guncel_temerrut_bakiye_kurus,
  faiz_durduruldu_mu, gecikmeye_dustu_mu, ic_tahakkuk_mi, butce_disi_mi,
  ters_kayit_mi, ters_kayitla_kapatildi_mi, kistelyevm_duzeltme_mi, acilis_devri_mi,
  iliskili_tahakkuk_id, olusturan_kullanici_id, aktif_mi
) VALUES
  ('thk_01', 'yapi_zumrut_a', NULL, 'bol_a1', 'yapi_zumrut_a', 'blok', 'A Blok', 'bol_a1', 'bolum', 'Daire 1', 'kisi_yon_01', 'malik', 250000, 'isletme', 'Aylık Aidat', 'AIDAT', 'ab_01', 'esit', '2026-12 A Blok Aidatı', 'sab_aidat_a', 'kar_gk_01', '2026-12', 0, 5.0, NULL, NULL, '2026-12-01T09:00:00+03:00', '2026-12-06', 'usr_yon_01', 0, 0, 0, 0, 0, 0, FALSE, FALSE, FALSE, FALSE, FALSE, FALSE, FALSE, FALSE, NULL, 'usr_yon_01', FALSE),
  ('thk_02', 'yapi_zumrut_a', NULL, 'bol_a2', 'yapi_zumrut_a', 'blok', 'A Blok', 'bol_a2', 'bolum', 'Daire 2', 'kisi_kir_01', 'kiraci', 250000, 'isletme', 'Aylık Aidat', 'AIDAT', 'ab_01', 'esit', '2026-12 A Blok Aidatı (Kısmi Ödendi)', 'sab_aidat_a', 'kar_gk_01', '2026-12', 0, 5.0, NULL, NULL, '2026-12-01T09:00:00+03:00', '2026-12-06', 'usr_yon_01', 100000, 100000, 0, 0, 0, 0, FALSE, TRUE, FALSE, FALSE, FALSE, FALSE, FALSE, FALSE, NULL, 'usr_yon_01', TRUE),
  ('thk_03', 'yapi_zumrut_a', NULL, 'bol_a2', 'yapi_zumrut_a', 'blok', 'A Blok', 'bol_a2', 'bolum', 'Daire 2', 'kisi_kir_01', 'kiraci', 250000, 'isletme', 'Aylık Aidat', 'AIDAT', 'ab_01', 'esit', '2026-11 A Blok Aidatı (Gecikmeli)', 'sab_aidat_a', 'kar_gk_01', '2026-11', 0, 5.0, NULL, NULL, '2026-11-01T09:00:00+03:00', '2026-11-06', 'usr_yon_01', 250000, 262500, 17500, 12500, 0, 0, FALSE, TRUE, FALSE, FALSE, FALSE, FALSE, FALSE, FALSE, NULL, 'usr_yon_01', TRUE),
  ('thk_04', 'yapi_zumrut_a', NULL, 'bol_a4', 'yapi_zumrut_a', 'blok', 'A Blok', 'bol_a4', 'bolum', 'Daire 4', 'kisi_mal_02', 'malik', 500000, 'demirbas', 'Asansör Modernizasyon', 'DEMIRBAS_ASANSOR', 'ab_03', 'bulunduguKatMax', 'Asansör Modernizasyon Payı (İcralı)', NULL, 'kar_ogk_01', '2026-08', 0, 5.0, 9.0, 'dv_01', '2026-08-01T09:00:00+03:00', '2026-08-06', 'usr_yon_01', 500000, 565000, 60000, 50000, 20000, 15000, FALSE, TRUE, FALSE, FALSE, FALSE, FALSE, FALSE, FALSE, NULL, 'usr_yon_01', TRUE),
  ('thk_05', 'yapi_zumrut_a', NULL, 'bol_a5', 'yapi_zumrut_a', 'blok', 'A Blok', 'bol_a5', 'bolum', 'Dükkan 1', 'kisi_mal_tuzel', 'malik', 450000, 'isletme', 'Aylık Aidat', 'AIDAT', 'ab_01', 'esit', '2027-01 Dükkan Aidatı (Vadesi Gelmedi)', NULL, 'kar_gk_01', '2027-01', 0, 5.0, NULL, NULL, '2026-12-27T09:00:00+03:00', '2027-01-06', 'usr_yon_01', 450000, 450000, 0, 0, 0, 0, FALSE, FALSE, FALSE, FALSE, FALSE, FALSE, FALSE, FALSE, NULL, 'usr_yon_01', TRUE),
  ('thk_06', 'yapi_zumrut_a', NULL, 'bol_a2', 'yapi_zumrut_a', 'blok', 'A Blok', 'bol_a2', 'bolum', 'Daire 2', 'kisi_kir_01', 'kiraci', 125000, 'isletme', 'Aylık Aidat', 'AIDAT', 'ab_01', 'esit', '2026-03 Kıstelyevm Giriş Düzeltmesi', 'sab_aidat_a', 'kar_gk_01', '2026-03', 1, 5.0, NULL, NULL, '2026-03-16T09:00:00+03:00', '2026-03-15', 'usr_yon_01', 0, 0, 0, 0, 0, 0, FALSE, FALSE, FALSE, FALSE, FALSE, FALSE, TRUE, FALSE, NULL, 'usr_yon_01', FALSE),
  ('thk_07', 'yapi_zumrut_site', 'yapi_zumrut_a', NULL, 'yapi_zumrut_site', 'topluYapi', 'Zümrüt Konutları Sitesi', 'yapi_zumrut_a', 'blok', 'A Blok', NULL, 'yapi', 1500000, 'isletme', 'İç Aktarım', 'IC_AKTARIM', NULL, NULL, 'Site → A Blok Ortak Gider Payı', NULL, NULL, '2026-12', 0, 0.0, NULL, NULL, '2026-12-10T09:00:00+03:00', '2026-12-30', 'usr_yon_01', 1500000, 1500000, 0, 0, 0, 0, FALSE, FALSE, TRUE, FALSE, FALSE, FALSE, FALSE, FALSE, NULL, 'usr_yon_01', TRUE),
  ('thk_08', 'yapi_zumrut_site', NULL, NULL, 'yapi_zumrut_site', 'topluYapi', 'Zümrüt Konutları Sitesi', 'kisi_ted_asansor', 'kisi', 'Atlas Asansör', NULL, 'yapi', 320000, 'isletme', 'Acil Tamir', 'ACIL_TAMIR', NULL, NULL, 'Bütçe dışı acil pano değişimi', NULL, NULL, '2026-10', 0, 0.0, NULL, NULL, '2026-10-02T09:00:00+03:00', '2026-10-10', 'usr_yon_01', 0, 0, 0, 0, 0, 0, FALSE, FALSE, FALSE, TRUE, FALSE, FALSE, FALSE, FALSE, NULL, 'usr_yon_01', FALSE),
  ('thk_09', 'yapi_zumrut_a', NULL, 'bol_a3', 'yapi_zumrut_a', 'blok', 'A Blok', 'bol_a3', 'bolum', 'Daire 3', 'kisi_mal_01', 'malik', 250000, 'isletme', 'Aylık Aidat', 'AIDAT', 'ab_01', 'esit', '2026-09 Hatalı Tahakkuk (Ters Kayıtla Kapatıldı)', NULL, NULL, '2026-09', 0, 5.0, NULL, NULL, '2026-09-01T09:00:00+03:00', '2026-09-06', 'usr_yon_01', 0, 0, 0, 0, 0, 0, TRUE, FALSE, FALSE, FALSE, FALSE, TRUE, FALSE, FALSE, NULL, 'usr_yon_01', FALSE),
  ('thk_10', 'yapi_zumrut_a', NULL, 'bol_a3', 'yapi_zumrut_a', 'blok', 'A Blok', 'bol_a3', 'bolum', 'Daire 3', 'kisi_mal_01', 'malik', 250000, 'isletme', 'Aylık Aidat', 'AIDAT', 'ab_01', 'esit', 'thk_09 Ters Kayıt Düzeltmesi', NULL, NULL, '2026-09', 0, 0.0, NULL, NULL, '2026-09-20T12:00:00+03:00', NULL, 'usr_yon_01', 0, 0, 0, 0, 0, 0, TRUE, FALSE, FALSE, FALSE, TRUE, FALSE, FALSE, FALSE, 'thk_09', 'usr_yon_01', FALSE),
  ('thk_11', 'yapi_camlica_apt', NULL, 'bol_apt1', 'yapi_camlica_apt', 'anaYapi', 'Çamlıca Apartmanı', 'bol_apt1', 'bolum', 'Daire 1', 'kisi_mal_apt1', 'malik', 180000, 'isletme', 'Açılış Devir Borcu', 'DEVIR_BORC', NULL, NULL, '2025 döneminden devreden bakiye', NULL, NULL, '2025-12', 0, 0.0, NULL, NULL, '2026-07-01T09:00:00+03:00', '2025-12-31', 'usr_yon_03', 180000, 180000, 0, 0, 0, 0, TRUE, TRUE, FALSE, FALSE, FALSE, FALSE, FALSE, TRUE, NULL, 'usr_yon_03', TRUE),
  ('thk_12', 'yapi_zumrut_c', NULL, 'bol_c1', 'yapi_zumrut_c', 'blok', 'C Blok', 'bol_c1', 'bolum', 'Daire 1', 'kisi_mal_c1', 'malik', 275000, 'isletme', 'Aylık Aidat', 'AIDAT', NULL, 'esit', '2026-12 C Blok Aidatı (Harici Yönetim İzole)', NULL, NULL, '2026-12', 0, 5.0, NULL, NULL, '2026-12-01T09:00:00+03:00', '2026-12-06', 'usr_yon_02', 275000, 275000, 0, 0, 0, 0, FALSE, TRUE, FALSE, FALSE, FALSE, FALSE, FALSE, FALSE, NULL, 'usr_yon_02', TRUE),
  ('thk_13', 'yapi_zumrut_site', NULL, NULL, 'yapi_zumrut_site', 'topluYapi', 'Zümrüt Konutları Sitesi', 'yapi_zumrut_site', 'topluYapi', 'Zümrüt Konutları Sitesi', NULL, 'yapi', 4400000, 'kidemTazminati', 'Kıdem Tazminatı Fonu', 'KIDEM_FONU', 'ab_06', 'esit', '2026 Personel Kıdem Tazminatı Karşılığı', NULL, 'kar_gk_01', '2026-12', 0, 0.0, NULL, NULL, '2026-12-01T09:00:00+03:00', '2026-12-20', 'usr_yon_01', 0, 0, 0, 0, 0, 0, FALSE, FALSE, FALSE, FALSE, FALSE, FALSE, FALSE, FALSE, NULL, 'usr_yon_01', FALSE)
ON CONFLICT DO NOTHING;

INSERT INTO tahsilatlar (
  id, idempotency_key, yapi_id, bolum_id, tahakkuk_id, odeme_grup_id,
  kaynak_cuzdan_id, kaynak_cuzdan_adi, hedef_cuzdan_id, hedef_cuzdan_adi,
  tutar_kurus, fon_turu, anaparadan_dusen_kurus, faizden_dusen_kurus,
  temerrut_faizden_dusen_kurus, avansa_aktarilan_kurus,
  yontem, mahsup_tipi, ters_kayit_mi, duzeltildi_mi, iliskili_tahsilat_id,
  aciklama, dekont_path, yonetici_id, odeyen_kisi_id, olusturan_kullanici_id, zamani
) VALUES
  ('ths_01', 'idem_ths_01', 'yapi_zumrut_a', 'bol_a1', 'thk_01', NULL, 'czd_site_genel', 'Genel Teknik Cüzdan', 'czd_site_ziraat', 'Ziraat İşletme Hesabı', 250000, 'isletme', 250000, 0, 0, 0, 'bankaHavale', NULL, FALSE, FALSE, NULL, 'Yönetici direkt onaylı ödeme', 'yapilar/yapi_zumrut_site/dekontlar/2026/12/dek_02.png', 'usr_yon_01', 'kisi_yon_01', 'usr_yon_01', '2026-12-03T10:15:00+03:00'),
  ('ths_02', 'idem_ths_02', 'yapi_zumrut_a', 'bol_a2', 'thk_02', NULL, 'czd_site_genel', 'Genel Teknik Cüzdan', 'czd_site_nakit', 'Yönetim Nakit Kasası', 150000, 'isletme', 150000, 0, 0, 0, 'nakit', NULL, FALSE, FALSE, NULL, 'Kısmi nakit ödeme', NULL, 'usr_yon_01', 'kisi_kir_01', 'usr_yon_01', '2026-12-05T14:30:00+03:00'),
  ('ths_03', 'idem_ths_03', 'yapi_zumrut_a', 'bol_a2', 'thk_06', NULL, 'czd_site_genel', 'Genel Teknik Cüzdan', 'czd_site_ziraat', 'Ziraat İşletme Hesabı', 150000, 'isletme', 125000, 0, 0, 25000, 'krediKarti', NULL, FALSE, FALSE, NULL, 'Malik kiracı borcunu ödedi, 250 TL avansa aktarıldı', NULL, 'usr_yon_01', 'kisi_mal_01', 'usr_yon_01', '2026-03-14T16:45:00+03:00'),
  ('ths_04', 'idem_ths_04', 'yapi_zumrut_site', NULL, 'thk_08', NULL, 'czd_site_ziraat', 'Ziraat İşletme Hesabı', 'czd_site_genel', 'Genel Teknik Cüzdan', 320000, 'isletme', 320000, 0, 0, 0, 'eft', NULL, FALSE, FALSE, NULL, 'Bütçe dışı acil pano değişim ödemesi', NULL, 'usr_yon_01', NULL, 'usr_yon_01', '2026-10-08T11:00:00+03:00'),
  ('ths_05', 'idem_ths_05', 'yapi_zumrut_a', 'bol_a1', 'thk_01', 'og_2026_11', 'czd_site_genel', 'Genel Teknik Cüzdan', 'czd_site_ziraat', 'Ziraat İşletme Hesabı', 250000, 'isletme', 250000, 0, 0, 0, 'otomatikOdeme', NULL, FALSE, FALSE, NULL, 'Bölünmüş otomatik ödeme grubu', NULL, 'usr_yon_01', 'kisi_yon_01', 'usr_yon_01', '2026-11-02T08:00:00+03:00'),
  ('ths_06', 'idem_ths_06', 'yapi_zumrut_a', 'bol_a2', 'thk_02', NULL, 'czd_site_genel', 'Genel Teknik Cüzdan', 'czd_site_ziraat', 'Ziraat İşletme Hesabı', 25000, 'isletme', 25000, 0, 0, 0, 'mahsup', 'avansMahsup', FALSE, FALSE, NULL, 'Avans bakiyesinden mahsup düşümü', NULL, 'usr_yon_01', 'kisi_kir_01', 'usr_yon_01', '2026-12-06T09:00:00+03:00'),
  ('ths_07', 'idem_ths_07', 'yapi_zumrut_a', 'bol_a3', 'thk_09', NULL, 'czd_site_ziraat', 'Ziraat İşletme Hesabı', 'czd_site_genel', 'Genel Teknik Cüzdan', 250000, 'isletme', 250000, 0, 0, 0, 'mahsup', 'tersKayit', TRUE, FALSE, NULL, 'Hatalı tahakkuk ters kayıt mahsubu', NULL, 'usr_yon_01', NULL, 'usr_yon_01', '2026-09-20T12:05:00+03:00'),
  ('ths_08', 'idem_ths_08', 'yapi_zumrut_site', NULL, 'thk_07', NULL, 'czd_site_ziraat', 'Ziraat İşletme Hesabı', 'czd_site_genel', 'Genel Teknik Cüzdan', 150000, 'isletme', 150000, 0, 0, 0, 'mahsup', 'karsilikliMahsup', FALSE, FALSE, NULL, 'Site-blok karşılıklı cari mahsup', NULL, 'usr_yon_01', NULL, 'usr_yon_01', '2026-12-15T15:00:00+03:00')
ON CONFLICT DO NOTHING;

INSERT INTO faiz_indirimleri (
  id, yapi_id, tahakkuk_id, tip, neden,
  silinen_gecikme_faiz_kurus, silinen_temerrut_faiz_kurus, karar_id, olusturan_kullanici_id, islem_tarihi
) VALUES
  ('fi_01', 'yapi_zumrut_a', 'thk_03', 'sabitTutar', 'sulh', 5000, 0, NULL, 'usr_yon_01', '2026-12-10'),
  ('fi_02', 'yapi_zumrut_a', 'thk_04', 'yuzde', 'genelKurulAffi', 10000, 5000, 'kar_gk_01', 'usr_yon_01', '2026-12-15'),
  ('fi_03', 'yapi_zumrut_a', 'thk_09', 'tamaminiSilVeDurdur', 'tersKayit', 12500, 0, NULL, 'usr_yon_01', '2026-09-20')
ON CONFLICT DO NOTHING;

INSERT INTO avans_bakiyeleri (id, yapi_id, aktor_id, bakiye_kurus) VALUES
  ('avb_01', 'yapi_zumrut_a', 'kisi_mal_01', 25000),
  ('avb_02', 'yapi_camlica_apt', 'kisi_mal_apt1', 60000)
ON CONFLICT DO NOTHING;

INSERT INTO avans_hareketleri (id, avans_bakiye_id, yapi_id, tip, tutar_kurus, aciklama, olusturan_kullanici_id) VALUES
  ('avh_01', 'avb_01', 'yapi_zumrut_a', 'giris', 50000, 'Fazla ödeme avans girişi', 'usr_yon_01'),
  ('avh_02', 'avb_01', 'yapi_zumrut_a', 'mahsup', 25000, 'thk_02 kısmi mahsup', 'usr_yon_01'),
  ('avh_03', 'avb_02', 'yapi_camlica_apt', 'iade', 10000, 'Talep üzerine kısmi avans iadesi', 'usr_yon_03')
ON CONFLICT DO NOTHING;

INSERT INTO odeme_bildirimleri (
  id, yapi_id, bolum_id, gonderen_kisi_id, tahakkuk_idleri, tutar_kurus,
  hedef_cuzdan_id, dekont_path, aciklama, durum, ret_nedeni,
  degerlendiren_kullanici_id, islem_tarihi
) VALUES
  ('ob_01', 'yapi_zumrut_a', 'bol_a2', 'kisi_kir_01', ARRAY['thk_02'], 100000, 'czd_site_ziraat', 'yapilar/yapi_zumrut_site/dekontlar/2026/12/dek_01.pdf', 'Kalan 1.000 TL havale dekontu', 'beklemede', NULL, NULL, '2026-12-27'),
  ('ob_02', 'yapi_zumrut_a', 'bol_a1', 'kisi_yon_01', ARRAY['thk_01'], 250000, 'czd_site_ziraat', 'yapilar/yapi_zumrut_site/dekontlar/2026/12/dek_02.png', 'Aralık aidat dekontu', 'onaylandi', NULL, 'usr_yon_01', '2026-12-03'),
  ('ob_03', 'yapi_camlica_apt', 'bol_apt2', 'kisi_mal_apt1', ARRAY[]::TEXT[], 180000, 'czd_apt_banka', 'yapilar/yapi_camlica_apt/dekontlar/2026/12/dek_03.jpg', 'Aralık aidatı', 'reddedildi', 'Dekont tutarı ve tarih okunaksız, yeniden yükleyiniz.', 'usr_yon_03', '2026-12-12')
ON CONFLICT DO NOTHING;

INSERT INTO banka_ekstre_sablonlari (id, banka_adi, ayirici, tarih_kolonu, tutar_kolonu, aciklama_kolonu, gonderen_kolonu, kodlama) VALUES
  ('bs_ziraat', 'Ziraat Bankası', ';', 0, 1, 2, 3, 'UTF-8'),
  ('bs_garanti', 'Garanti BBVA', ';', 0, 2, 3, 4, 'UTF-8'),
  ('bs_isbank', 'İş Bankası', ',', 0, 1, 2, NULL, 'UTF-8'),
  ('bs_akbank', 'Akbank', ';', 1, 2, 3, 4, 'UTF-8')
ON CONFLICT DO NOTHING;

INSERT INTO banka_hareketleri (
  id, yapi_id, cuzdan_id, islem_tarihi, gun_ici_sira_no, satir_hash,
  tutar_kurus, aciklama, gonderen_adi, durum, eslesen_tahakkuk_id
) VALUES
  ('bh_01', 'yapi_zumrut_site', 'czd_site_ziraat', '2026-12-26', 1, 'hash_bh_demo_01', 250000, 'A BLOK D2 ARALIK AIDAT', 'Emre Şahin', 'onerildi', 'thk_02'),
  ('bh_02', 'yapi_zumrut_site', 'czd_site_ziraat', '2026-12-24', 1, 'hash_bh_demo_02', 250000, 'A-1 AIDAT HAVALE', 'Ahmet Yılmaz', 'eslesti', 'thk_01'),
  ('bh_03', 'yapi_zumrut_site', 'czd_site_ziraat', '2026-12-22', 1, 'hash_bh_demo_03', 450000, 'YILDIZ EMLAK DUKKAN 1', 'Yıldız Emlak A.Ş.', 'beklemede', NULL),
  ('bh_04', 'yapi_zumrut_site', 'czd_site_ziraat', '2026-12-20', 1, 'hash_bh_demo_04', -1200, 'EFT MASRAFI', 'BANKA', 'yokSayildi', NULL)
ON CONFLICT DO NOTHING;

INSERT INTO yapi_pos_yapilandirmalari (yapi_id, saglayici, mod, komisyon_yansitma, aktif_mi) VALUES
  ('yapi_zumrut_site', 'iyzico', 'canli', 'yapi', TRUE),
  ('yapi_camlica_apt', 'paytr', 'test', 'odeyen', TRUE),
  ('yapi_zumrut_c', 'param', 'kapali', 'yapi', FALSE)
ON CONFLICT DO NOTHING;

INSERT INTO odeme_niyetleri (id, yapi_id, odeyen_kisi_id, tahakkuk_idleri, tutar_kurus, beklenen_cekim_kurus, taksit, durum, saglayici_islem_id) VALUES
  ('on_01', 'yapi_zumrut_site', 'kisi_kir_01', ARRAY['thk_02'], 100000, 100000, 1, 'baslatildi', 'iyz_demo_01'),
  ('on_02', 'yapi_zumrut_site', 'kisi_mal_01', ARRAY['thk_03'], 262500, 262500, 1, 'isleniyor', 'iyz_demo_02'),
  ('on_03', 'yapi_zumrut_site', 'kisi_yon_01', ARRAY['thk_01'], 250000, 250000, 1, 'basarili', 'iyz_demo_03'),
  ('on_04', 'yapi_zumrut_site', 'kisi_kir_01', ARRAY['thk_02'], 100000, 100000, 1, 'basarisiz', 'iyz_demo_04'),
  ('on_05', 'yapi_zumrut_site', 'kisi_mal_02', ARRAY['thk_04'], 565000, 565000, 3, 'zamanAsimi', 'iyz_demo_05'),
  ('on_06', 'yapi_zumrut_site', 'kisi_mal_01', ARRAY['thk_03'], 250000, 250000, 1, 'kismiIadeEdildi', 'iyz_demo_06'),
  ('on_07', 'yapi_camlica_apt', 'kisi_mal_apt1', ARRAY['thk_11'], 180000, 185400, 1, 'iadeEdildi', 'ptr_demo_07'),
  ('on_08', 'yapi_zumrut_site', 'kisi_mal_tuzel', ARRAY['thk_05'], 450000, 450000, 3, 'chargeback', 'iyz_demo_08')
ON CONFLICT DO NOTHING;

INSERT INTO odeme_iade_hareketleri (id, niyet_id, yapi_id, tip, tutar_kurus, aciklama) VALUES
  ('oi_01', 'on_06', 'yapi_zumrut_site', 'iade', 50000, 'Kısmi iade talebi onaylandı'),
  ('oi_02', 'on_08', 'yapi_zumrut_site', 'chargeback', 250000, 'Kart hamili harcama itirazı (chargeback)')
ON CONFLICT DO NOTHING;

INSERT INTO kasa_mutabakatlari (id, yapi_id, cuzdan_id, donem_kodu, sistem_bakiye_kurus, fiziki_bakiye_kurus, fark_kurus, not_metni, olusturan_uid) VALUES
  ('km_01', 'yapi_zumrut_site', 'czd_site_nakit', '2026-12', 485000, 485000, 0, 'Aralık ayı kasa sayımı tam mutabık.', 'usr_yon_01'),
  ('km_02', 'yapi_camlica_apt', 'czd_apt_nakit', '2026-12', 110000, 108500, -1500, '15 TL kurye fişi bekleniyor.', 'usr_yon_03')
ON CONFLICT DO NOTHING;

INSERT INTO mutabakat_uyarilari (id, yapi_id, kontrol_tipi, detay, fark_kurus, durum, cozum_notu) VALUES
  ('mu_01', 'yapi_camlica_apt', 'cuzdanBakiye', '{"cuzdan":"czd_apt_nakit","donem":"2026-12"}'::JSONB, -1500, 'acik', NULL),
  ('mu_02', 'yapi_zumrut_a', 'avansBakiye', '{"aktor":"kisi_mal_01"}'::JSONB, 25000, 'inceleniyor', 'Denetçi incelemesinde.'),
  ('mu_03', 'yapi_zumrut_site', 'tahsilatDagilim', '{"tahsilat":"ths_05"}'::JSONB, 0, 'cozuldu', 'Otomatik mutabakat doğrulandı.')
ON CONFLICT DO NOTHING;

INSERT INTO odeme_taahhutleri (id, yapi_id, bolum_id, kisi_id, muhatap_adi, toplam_tutar_kurus, taksit_sayisi, baslangic_tarihi, durum, ihtar_tarihi, ihtar_yontemi, aciklama, olusturan_uid) VALUES
  ('ot_01', 'yapi_zumrut_a', 'bol_a4', 'kisi_mal_02', 'Burak Aksoy', 565000, 6, '2026-12-01', 'aktif', '2026-11-15', 'noter', '6 taksitli icra öncesi ödeme taahhüdü.', 'usr_yon_01'),
  ('ot_02', 'yapi_zumrut_a', 'bol_a2', 'kisi_kir_01', 'Emre Şahin', 250000, 2, '2026-09-01', 'tamamlandi', '2026-08-20', 'iadeliTaahhutlu', 'Tamamlanan taksit protokolü.', 'usr_yon_01'),
  ('ot_03', 'yapi_camlica_apt', 'bol_apt1', 'kisi_mal_apt1', 'Sevda Kara', 180000, 3, '2026-06-01', 'ihlal', '2026-05-15', 'eTebligat', '2. taksit ödenmedi.', 'usr_yon_03'),
  ('ot_04', 'yapi_zumrut_b', 'bol_b2', 'kisi_tem_01', 'Hakan Arslan', 150000, 2, '2026-04-01', 'iptal', '2026-03-20', 'eldenImza', 'Peşin ödeme yapıldığı için iptal.', 'usr_yon_01')
ON CONFLICT DO NOTHING;

INSERT INTO proje_taksit_planlari (id, yapi_id, proje_adi, toplam_tutar_kurus, taksit_sayisi, baslangic_tarihi, fon_turu, olusturan_uid) VALUES
  ('ptp_01', 'yapi_zumrut_site', 'Dış Cephe Mantolama', 120000000, 12, '2027-01-15', 'demirbas', 'usr_yon_01'),
  ('ptp_02', 'yapi_zumrut_site', 'Asansör Kabin Yenileme', 36000000, 6, '2026-09-15', 'yedekAkce', 'usr_yon_01')
ON CONFLICT DO NOTHING;

-- =============================================================================
-- 6. GENEL KURUL, DEVİR-TESLİM & DENETİM ŞERHLERİ
-- =============================================================================

INSERT INTO genel_kurullar (id, yapi_id, baslik, toplanti_tarihi, durum) VALUES
  ('gk_01', 'yapi_zumrut_site', '2026 Yılı Olağan Genel Kurulu', '2026-01-18', 'tamamlandi'),
  ('gk_02', 'yapi_zumrut_site', '2027 Yılı Olağan Genel Kurulu', '2027-01-24', 'planlandi'),
  ('gk_03', 'yapi_zumrut_site', 'Temmuz Ek Toplantısı', '2026-07-10', 'iptal')
ON CONFLICT DO NOTHING;

INSERT INTO genel_kurul_vekaletler (id, yapi_id, malik_adi, vekil_adi, bolum_bilgisi, oy_talimati, durum, olusturan_uid) VALUES
  ('gkv_01', 'yapi_zumrut_site', 'Burak Aksoy', 'Zeynep Aksoy', 'A Blok Daire 2 (%40)', 'Bütçe onayına kabul oyu', 'aktif', 'usr_mal_01'),
  ('gkv_02', 'yapi_zumrut_site', 'Yıldız Emlak A.Ş.', 'Ahmet Yılmaz', 'A Blok Dükkan 1', 'Tam yetkili', 'tamamlandi', 'usr_mal_tuzel'),
  ('gkv_03', 'yapi_zumrut_site', 'Necati Erdem', 'Selin Kaya', 'C Blok Daire 1', 'İptal edildi', 'iptalEdildi', 'usr_yon_02')
ON CONFLICT DO NOTHING;

INSERT INTO genel_kurul_hazirun (id, yapi_id, malik_adi, bolum_no, katilim_tipi, arsa_payi, oy_karari, muhalefet_serhi, olusturan_uid) VALUES
  ('gkh_01', 'yapi_zumrut_site', 'Ahmet Yılmaz', 'A-1', 'asaleten', 100.0000, 'kabul', NULL, 'usr_yon_01'),
  ('gkh_02', 'yapi_zumrut_site', 'Zeynep Aksoy', 'A-2', 'vekaleten', 120.0000, 'kabul', NULL, 'usr_yon_01'),
  ('gkh_03', 'yapi_zumrut_site', 'Burak Aksoy', 'A-4', 'asaleten', 140.0000, 'ret', 'Ek bütçe dağıtımı arsa payı yerine eşit yapılmalıdır.', 'usr_yon_01'),
  ('gkh_04', 'yapi_zumrut_site', 'Hakan Arslan', 'B-2', 'asaleten', 150.0000, 'cekimser', NULL, 'usr_yon_01')
ON CONFLICT DO NOTHING;

INSERT INTO devir_teslim_tutanaklari (id, yapi_id, devreden_kullanici_id, devralan_kullanici_id, durum, cuzdan_bakiyeleri_ozet_kurus, not_metni, itiraz_nedeni, karar_tarihi) VALUES
  ('dt_01', 'yapi_camlica_apt', 'usr_yon_eski', 'usr_yon_03', 'tamamlandi', '[{"cuzdan":"czd_apt_banka","bakiyeKurus":2400000},{"cuzdan":"czd_apt_nakit","bakiyeKurus":85000}]'::JSONB, 'Kasa ve defterler eksiksiz devredildi.', NULL, '2026-07-01T16:00:00+03:00'),
  ('dt_02', 'yapi_zumrut_b', 'usr_yon_01', 'usr_tem_01', 'onayBekliyor', '[]'::JSONB, 'B Blok ara dönem teslim tutanağı.', NULL, NULL),
  ('dt_03', 'yapi_zumrut_a', 'usr_yon_01', NULL, 'hazirlaniyor', '[]'::JSONB, 'Yıl sonu devir hazırlığı.', NULL, NULL),
  ('dt_04', 'yapi_zumrut_c', 'usr_yon_01', 'usr_yon_02', 'itirazli', '[]'::JSONB, 'C Blok ayrılma tutanağı.', 'Eksik asansör bakım faturası nedeniyle itiraz edildi.', '2026-08-05T11:20:00+03:00')
ON CONFLICT DO NOTHING;

INSERT INTO denetim_serhleri (id, yapi_id, hedef_koleksiyon, hedef_id, yazan_kisi_id, not_metni) VALUES
  ('ds_01', 'yapi_camlica_apt', 'kasa_mutabakatlari', 'km_02', 'kisi_den_01', '15 TL kurye fişi bir sonraki denetimde ibraz edilmelidir.'),
  ('ds_02', 'yapi_zumrut_site', 'tahakkuklar', 'thk_08', 'kisi_den_01', 'Bütçe dışı harcama yönetim kurulu kararıyla onaylanmıştır.')
ON CONFLICT DO NOTHING;

-- =============================================================================
-- 7. OPERASYON, DUYURU, BELGE, TALEP, SAYAÇ, ANKET & ORTAK ALAN
-- =============================================================================

INSERT INTO duyurular (id, yapi_id, hedef_bolum_idleri, baslik, icerik, karar_id, olusturan_kullanici_id, yayin_tarihi, gecerlilik_bitisi) VALUES
  ('duy_01', 'yapi_zumrut_site', ARRAY[]::TEXT[], '2027 Olağan Genel Kurul Çağrısı', '24 Ocak 2027 Pazar günü saat 13:00''te sosyal salonda toplanılacaktır.', 'kar_gk_01', 'usr_yon_01', '2026-12-20T09:00:00+03:00', '2027-01-25T23:59:59+03:00'),
  ('duy_02', 'yapi_zumrut_a', ARRAY['bol_a1','bol_a2','bol_a3','bol_a4'], 'A Blok Su Kesintisi Bilgilendirmesi', 'Hidrofor vana değişimi nedeniyle 29 Aralık 10:00-12:00 arası su kesintisi olacaktır.', NULL, 'usr_yon_01', '2026-12-27T18:00:00+03:00', '2026-12-30T23:59:59+03:00'),
  ('duy_03', 'yapi_camlica_apt', ARRAY[]::TEXT[], 'Kışlık Kazan Bakımı', 'Kazan dairesi yıllık bakımı 5 Ocak günü yapılacaktır.', NULL, 'usr_yon_03', '2026-12-22T12:00:00+03:00', '2027-01-10T23:59:59+03:00')
ON CONFLICT DO NOTHING;

INSERT INTO belgeler (id, yapi_id, tur, baslik, aciklama, tedarikci_kisi_id, dosya_path, baslangic_tarihi, son_gecerlilik_tarihi, uyari_oncesi_gun) VALUES
  ('bel_01', 'yapi_zumrut_site', 'yonetimPlani', 'Tapu Onaylı Yönetim Planı', 'Kat mülkiyeti yönetim planı aslı.', NULL, 'yapilar/yapi_zumrut_site/belgeler/bel_01.pdf', '2020-01-01', NULL, 30),
  ('bel_02', 'yapi_zumrut_site', 'sigortaPolicesi', 'Ortak Alan Yangın ve Deprem Poliçesi', 'Yenileme tarihi yaklaşıyor.', NULL, 'yapilar/yapi_zumrut_site/belgeler/bel_02.pdf', '2026-01-15', '2027-01-15', 30),
  ('bel_03', 'yapi_zumrut_site', 'bakimSozlesmesi', 'Atlas Asansör Yıllık Bakım Sözleşmesi', 'Aylık periyodik bakım dahil.', 'kisi_ted_asansor', 'yapilar/yapi_zumrut_site/belgeler/bel_03.pdf', '2026-07-01', '2027-06-30', 45),
  ('bel_04', 'yapi_zumrut_site', 'periyodikRapor', 'Kazan Dairesi Yıllık Muayene Raporu', 'Makine mühendisleri odası onaylı.', NULL, 'yapilar/yapi_zumrut_site/belgeler/bel_04.pdf', '2026-02-01', '2027-02-01', 30),
  ('bel_05', 'yapi_zumrut_site', 'sertifika', 'Havuz Su Analizi Hijyen Sertifikası', 'Belediye onaylı aylık test.', NULL, 'yapilar/yapi_zumrut_site/belgeler/bel_05.pdf', '2026-12-01', '2027-01-31', 15),
  ('bel_06', 'yapi_zumrut_site', 'diger', 'İSG Risk Değerlendirme Raporu', '6331 sayılı kanun kapsamında.', NULL, 'yapilar/yapi_zumrut_site/belgeler/bel_06.pdf', '2025-05-01', '2027-05-01', 60)
ON CONFLICT DO NOTHING;

INSERT INTO yapi_sss_kartlari (id, yapi_id, soru, cevap, sira, aktif_mi, olusturan_uid) VALUES
  ('sss_01', 'yapi_zumrut_site', 'Aidat ödemesini nasıl yapabilirim?', 'Havale/EFT ile dekont yükleyebilir veya uygulama içi Sanal POS kullanabilirsiniz.', 1, TRUE, 'usr_yon_01'),
  ('sss_02', 'yapi_zumrut_site', 'Taşınma saatleri nedir?', 'Hafta içi 09:00-18:00 arası, en az 3 gün önceden taşınma talebi oluşturulmalıdır.', 2, TRUE, 'usr_yon_01'),
  ('sss_03', 'yapi_zumrut_site', 'Misafir araç otopark kuralı nedir?', 'Güvenliğe plaka bildirimi yapılması koşuluyla en fazla 24 saat park edilebilir.', 3, TRUE, 'usr_yon_01')
ON CONFLICT DO NOTHING;

INSERT INTO yapi_hayati_bilgiler (id, yapi_id, bolum_id, kisi_id, bilgi_tipi, deger, aciklama, gonullu_onayli_mi, olusturan_uid) VALUES
  ('hb_01', 'yapi_zumrut_a', 'bol_a2', 'kisi_kir_01', 'evcilHayvan', 'Golden Retriever (Paşa)', 'Aşılı, çipli.', TRUE, 'usr_kir_01'),
  ('hb_02', 'yapi_zumrut_a', 'bol_a2', 'kisi_mal_01', 'aracPlaka', '34ZYN202', 'Kapalı otopark K-12.', TRUE, 'usr_mal_01'),
  ('hb_03', 'yapi_zumrut_a', 'bol_a2', 'kisi_kir_01', 'acilYakin', 'Okan Şahin (+905320001122)', 'Kardeşi', TRUE, 'usr_kir_01'),
  ('hb_04', 'yapi_camlica_apt', 'bol_apt1', 'kisi_mal_apt1', 'saglikDestegi', 'Asansör öncelikli erişim', 'Acil durumda ilk ulaşılacak daire.', TRUE, 'usr_yon_03')
ON CONFLICT DO NOTHING;

INSERT INTO tasinma_talepleri (id, yapi_id, bolum_id, kisi_adi, tasinma_tarihi, saat_araligi, depozito_kurus, durum, hasar_notu, olusturan_uid) VALUES
  ('tt_01', 'yapi_zumrut_a', 'bol_a3', 'Oğuzhan Polat', '2027-01-08', '09:00-14:00', 500000, 'bekliyor', NULL, 'usr_yon_01'),
  ('tt_02', 'yapi_zumrut_b', 'bol_b3', 'Kaan Demir', '2027-01-12', '10:00-16:00', 500000, 'onaylandi', NULL, 'usr_yon_01'),
  ('tt_03', 'yapi_zumrut_a', 'bol_a4', 'Tadilat Ekibi', '2026-12-29', '18:00-22:00', 0, 'reddedildi', 'Çalışma saatleri dışında talep edildi.', 'usr_yon_01'),
  ('tt_04', 'yapi_zumrut_a', 'bol_a2', 'Serkan Doğan', '2026-02-20', '09:00-15:00', 500000, 'tamamlandi', 'Asansör içi çizik yok, depozito iade edildi.', 'usr_yon_01')
ON CONFLICT DO NOTHING;

INSERT INTO talepler (
  id, yapi_id, bolum_id, olusturan_kisi_id, atanan_gorevli_id,
  baslik, aciklama, kategori, oncelik, durum, yanit_metni, tahakkuk_id, ust_talep_id
) VALUES
  ('tlp_01', 'yapi_zumrut_a', 'bol_a2', 'kisi_kir_01', 'kisi_per_tek', 'Koridor sensörlü lamba arızası', '1. kat koridor lambası sürekli yanıp sönüyor.', 'ariza', 'acil', 'islemde', 'Teknik ekip müdahale ediyor.', NULL, NULL),
  ('tlp_02', 'yapi_zumrut_a', 'bol_a2', 'kisi_kir_01', 'kisi_per_tek', 'Sigorta panosu kontrolü', 'Üst talebe bağlı pano röle kontrolü.', 'ariza', 'yuksek', 'acik', NULL, NULL, 'tlp_01'),
  ('tlp_03', 'yapi_zumrut_b', 'bol_b2', 'kisi_tem_01', 'kisi_yon_01', 'B Blok yangın merdiveni boya ihtiyacı', '3. kat duvarında rutubet kabarması mevcut.', 'blok_notu', 'normal', 'inceleniyor', NULL, NULL, NULL),
  ('tlp_04', 'yapi_zumrut_a', 'bol_a1', 'kisi_yon_01', 'kisi_per_tem', 'Gece gürültü şikayeti', 'Gece 01:00 sonrası yüksek ses hakkında uyarı notu.', 'sikayet', 'dusuk', 'yanitlandi', 'İlgili daireye hatırlatma yapıldı.', NULL, NULL),
  ('tlp_05', 'yapi_zumrut_a', 'bol_a5', 'kisi_mal_tuzel', 'kisi_yon_01', 'Dükkan önü aydınlatma talebi', 'Giriş sundurmasına LED projektör takılması talebi.', 'istek', 'normal', 'cozuldu', 'Aydınlatma montajı tamamlandı.', 'thk_08', NULL),
  ('tlp_06', 'yapi_camlica_apt', 'bol_apt2', 'kisi_mal_apt1', 'kisi_per_dan', 'Çatı oluğu temizliği', 'Yağmur sonrası olukta yaprak birikmesi vardı.', 'ariza', 'yuksek', 'kapatildi', 'Temizlik tamamlandı ve doğrulandı.', NULL, NULL)
ON CONFLICT DO NOTHING;

INSERT INTO sayac_dagitim_donemleri (id, yapi_id, donem_anahtari, sayac_tipi, toplam_tutar_kurus, durum) VALUES
  ('say_01', 'yapi_zumrut_site', '2026-11', 'su', 4200000, 'dagitildi'),
  ('say_02', 'yapi_zumrut_site', '2026-12', 'dogalgaz', 18500000, 'taslak'),
  ('say_03', 'yapi_zumrut_site', '2026-12', 'elektrik', 3100000, 'taslak'),
  ('say_04', 'yapi_zumrut_site', '2026-11', 'isi', 16400000, 'dagitildi')
ON CONFLICT DO NOTHING;

INSERT INTO anketler (id, yapi_id, baslik, secenekler, aktif_mi) VALUES
  ('ank_01', 'yapi_zumrut_site', 'Bahçe çocuk parkı yenilensin mi?', ARRAY['Evet, yenilensin', 'Hayır, mevcut yeterli', '2027 yazına ertelensin'], TRUE)
ON CONFLICT DO NOTHING;

INSERT INTO anket_oylari (id, anket_id, kisi_id, secenek_index) VALUES
  ('ao_01', 'ank_01', 'kisi_mal_01', 0),
  ('ao_02', 'ank_01', 'kisi_kir_01', 0),
  ('ao_03', 'ank_01', 'kisi_tem_01', 1)
ON CONFLICT DO NOTHING;

INSERT INTO ortak_alan_kurallari (id, yapi_id, alan_adi, kullanim_saatleri, kisi_siniri, depozito_kurus, iptal_suresi_saat, bakimda_kapali_mi, bakim_notu) VALUES
  ('oak_01', 'yapi_zumrut_site', 'Sosyal Salon', '09:00-22:00', 40, 100000, 24, FALSE, NULL),
  ('oak_02', 'yapi_zumrut_site', 'Tenis Kortu', '07:00-23:00', 4, 0, 12, TRUE, 'Zemin boyama çalışması nedeniyle kapalı.')
ON CONFLICT DO NOTHING;

INSERT INTO ortak_alan_rezervasyonlari (id, yapi_id, alan_adi, kisi_id, baslangic, bitis, durum) VALUES
  ('oar_01', 'yapi_zumrut_site', 'Sosyal Salon', 'kisi_kir_01', '2027-01-10T14:00:00+03:00', '2027-01-10T18:00:00+03:00', 'onayBekliyor'),
  ('oar_02', 'yapi_zumrut_site', 'Sosyal Salon', 'kisi_mal_01', '2027-01-17T13:00:00+03:00', '2027-01-17T17:00:00+03:00', 'onaylandi'),
  ('oar_03', 'yapi_zumrut_site', 'Tenis Kortu', 'kisi_tem_01', '2027-01-03T10:00:00+03:00', '2027-01-03T11:30:00+03:00', 'reddedildi'),
  ('oar_04', 'yapi_zumrut_site', 'Sosyal Salon', 'kisi_yon_01', '2026-12-19T19:00:00+03:00', '2026-12-19T22:00:00+03:00', 'iptalEdildi')
ON CONFLICT DO NOTHING;

-- =============================================================================
-- 8. PERSONEL, GÜVENLİK & TEDARİKÇİ
-- =============================================================================

INSERT INTO guvenlik_kayitlari (id, yapi_id, ziyaretci_adi, plaka, giris_zamani, cikis_zamani) VALUES
  ('gkay_01', 'yapi_zumrut_site', 'Ahmet Kurye', '34KRY99', '2026-12-28T13:15:00+03:00', NULL),
  ('gkay_02', 'yapi_zumrut_site', 'Nalan Demir', '06NLD42', '2026-12-28T10:00:00+03:00', '2026-12-28T11:45:00+03:00')
ON CONFLICT DO NOTHING;

INSERT INTO kargo_emanet_kayitlari (id, yapi_id, hedef_daire, tur, aciklama, teslim_edildi_mi, olusturan_uid) VALUES
  ('ke_01', 'yapi_zumrut_site', 'A Blok Daire 2', 'kargo', 'Yurtiçi Kargo - 2 adet koli', FALSE, 'usr_per_guv'),
  ('ke_02', 'yapi_zumrut_site', 'B Blok Daire 1', 'emanet', 'Yedek ev anahtarı zarfı', TRUE, 'usr_per_guv'),
  ('ke_03', 'yapi_zumrut_site', 'Sosyal Tesis', 'kayipEsya', 'Siyah katlanır şemsiye', FALSE, 'usr_per_guv')
ON CONFLICT DO NOTHING;

INSERT INTO personel_gorev_listesi (id, yapi_id, gorev_alani, baslik, aciklama, oncelik, durum, olusturan_uid) VALUES
  ('pg_01', 'yapi_zumrut_site', 'guvenlik', 'Gece devriye kontrolü', 'Tüm blok kapıları ve otopark kontrol edilecek.', 'kritik', 'islemde', 'usr_yon_01'),
  ('pg_02', 'yapi_zumrut_site', 'teknik', 'A Blok hidrofor basınç kontrolü', 'Genleşme tankı basıncı ölçülecek.', 'acil', 'bekliyor', 'usr_yon_01'),
  ('pg_03', 'yapi_zumrut_site', 'temizlik', 'B Blok merdiven silimi', 'Haftalık genel temizlik.', 'normal', 'tamamlandi', 'usr_yon_01'),
  ('pg_04', 'yapi_camlica_apt', 'danisma', 'Kargo teslim defteri güncellemesi', 'Günlük kargo kayıtları işlenecek.', 'normal', 'bekliyor', 'usr_yon_03'),
  ('pg_05', 'yapi_camlica_apt', 'kapici', 'Akşam çöp toplama turu', 'Saat 19:00 kat turu.', 'normal', 'tamamlandi', 'usr_yon_03')
ON CONFLICT DO NOTHING;

INSERT INTO personel_izin_kayitlari (id, yapi_id, personel_adi, tur, baslangic_tarihi, bitis_tarihi, tutar_kurus, aciklama, olusturan_uid) VALUES
  ('pi_01', 'yapi_zumrut_site', 'Mustafa Kurt', 'yillikIzin', '2027-01-11', '2027-01-15', 0, '5 günlük yıllık izin planı.', 'usr_yon_01'),
  ('pi_02', 'yapi_zumrut_site', 'Fatma Öztürk', 'rapor', '2026-12-10', '2026-12-12', 0, 'Sağlık raporu.', 'usr_yon_01'),
  ('pi_03', 'yapi_camlica_apt', 'Ali Koç', 'bayramMesai', '2026-10-29', '2026-10-29', 240000, 'Cumhuriyet Bayramı mesai ödemesi.', 'usr_yon_03'),
  ('pi_04', 'yapi_zumrut_site', 'İbrahim Yıldız', 'kidemKarsilik', '2026-12-31', NULL, 4400000, '2026 yıl sonu kıdem tazminatı karşılığı.', 'usr_yon_01')
ON CONFLICT DO NOTHING;

INSERT INTO personel_vardiya_devirleri (id, yapi_id, devreden_adi, devralan_adi, acik_olaylar, emanet_ozeti, arizali_ekipman, olusturan_uid) VALUES
  ('pvd_01', 'yapi_zumrut_site', 'Mustafa Kurt', 'Gece Güvenlik (Hüseyin)', 'B Blok kapı hidroliği yavaş kapanıyor.', '2 adet kargo, 1 kayıp şemsiye.', 'Otopark giriş sensörü ara sıra gecikiyor.', 'usr_per_guv')
ON CONFLICT DO NOTHING;

INSERT INTO teknik_olcum_kayitlari (id, yapi_id, alan, olcum_tipi, deger, not_metni, olusturan_uid) VALUES
  ('to_01', 'yapi_zumrut_site', 'Hidrofor Dairesi', 'Basınç', '4.2 bar', 'Normal aralıkta.', 'usr_per_tek'),
  ('to_02', 'yapi_zumrut_site', 'Jeneratör Odası', 'Yakıt Seviyesi', '%85', 'Haftalık test çalıştırması yapıldı.', 'usr_per_tek'),
  ('to_03', 'yapi_zumrut_tesis', 'Kapalı Havuz', 'pH Değeri', '7.3', 'Klor 1.4 ppm, uygun.', 'usr_per_tek')
ON CONFLICT DO NOTHING;

INSERT INTO temizlik_stok_bildirimleri (id, yapi_id, malzeme_adi, miktar_notu, durum, olusturan_uid) VALUES
  ('ts_01', 'yapi_zumrut_site', 'Çamaşır suyu 5L', '2 bidon kaldı', 'eksik', 'usr_per_tem'),
  ('ts_02', 'yapi_zumrut_site', 'Büyük boy çöp torbası', '10 rulo sipariş verildi', 'siparisEdildi', 'usr_per_tem'),
  ('ts_03', 'yapi_zumrut_site', 'Mikrofiber bez', '20 adet depoya alındı', 'teminEdildi', 'usr_per_tem')
ON CONFLICT DO NOTHING;

INSERT INTO tedarikci_teklifleri (id, yapi_id, is_basligi, firma_adi, tutar_kurus, secildi_mi, gerekce, olusturan_uid) VALUES
  ('ttkl_01', 'yapi_zumrut_site', 'Asansör Kabin & Pano Revizyonu', 'Atlas Asansör', 18000000, TRUE, '2 yıl garanti ve hızlı servis süresi.', 'usr_yon_01'),
  ('ttkl_02', 'yapi_zumrut_site', 'Asansör Kabin & Pano Revizyonu', 'Yıldırım Asansör', 21500000, FALSE, 'Fiyat farkı yüksek.', 'usr_yon_01')
ON CONFLICT DO NOTHING;

INSERT INTO tedarikci_sozlesmeleri (id, yapi_id, firma_adi, is_tanimi, toplam_tutar_kurus, teminat_kurus, stopaj_orani, bitis_tarihi, olusturan_uid) VALUES
  ('tsoz_01', 'yapi_zumrut_site', 'Atlas Asansör', 'Yıllık periyodik bakım ve revizyon', 18000000, 1800000, 0.00, '2027-06-30', 'usr_yon_01'),
  ('tsoz_02', 'yapi_zumrut_site', 'Parlak Temizlik', 'Ortak alan dış kaynak temizlik', 24000000, 2400000, 5.00, '2027-12-31', 'usr_yon_01')
ON CONFLICT DO NOTHING;

INSERT INTO tedarikci_is_emirleri (id, yapi_id, tedarikci_adi, baslik, durum, servis_notu, tutar_kurus, konum_detay, iletisim_kisi, olusturan_uid) VALUES
  ('tie_01', 'yapi_zumrut_site', 'Atlas Asansör', 'A Blok Asansör Halat Kontrolü', 'atandi', NULL, 450000, 'A Blok Makine Dairesi', 'İbrahim Yıldız', 'usr_yon_01'),
  ('tie_02', 'yapi_zumrut_site', 'Atlas Asansör', 'B Blok Kapı Fotosel Ayarı', 'kabulEdildi', 'Ekip 29 Aralık sabahı gelecek.', 250000, 'B Blok Giriş', 'Hakan Arslan', 'usr_yon_01'),
  ('tie_03', 'yapi_zumrut_site', 'Atlas Asansör', 'C Blok Ekstra Bakım', 'reddedildi', 'Harici blok sözleşme kapsamı dışında.', 0, 'C Blok', 'Selin Kaya', 'usr_yon_01'),
  ('tie_04', 'yapi_zumrut_site', 'Atlas Asansör', 'Acil Pano Kart Değişimi', 'tamamlandi', 'Kart yenilendi, test OK.', 320000, 'A Blok Pano', 'Ahmet Yılmaz', 'usr_yon_01'),
  ('tie_05', 'yapi_zumrut_site', 'Parlak Temizlik', 'Sosyal Tesis Cam Temizliği', 'onaylandi', 'Yönetici tarafından teslim alındı.', 180000, 'Sosyal Tesis', 'Ahmet Yılmaz', 'usr_yon_01')
ON CONFLICT DO NOTHING;

-- =============================================================================
-- 9. BİLDİRİM, SMS, RAPOR, KVKK, AUDIT, IDEMPOTENCY & CRON LOG
-- =============================================================================

INSERT INTO organizasyon_sms_bakiyeleri (organizasyon_id, kalan_kontor) VALUES
  ('org_marmara', 4250),
  ('org_bireysel', 120)
ON CONFLICT DO NOTHING;

INSERT INTO sms_kontor_hareketleri (id, organizasyon_id, tip, adet, aciklama, olusturan_kullanici_id) VALUES
  ('skh_01', 'org_marmara', 'yukleme', 5000, 'Kurumsal paket yıllık SMS yüklemesi', 'usr_sys_01'),
  ('skh_02', 'org_marmara', 'harcama', 800, 'Aralık ayı aidat hatırlatma SMSleri', 'usr_yon_01'),
  ('skh_03', 'org_marmara', 'iade', 50, 'İletilemeyen SMS kontör iadesi', 'usr_sys_01')
ON CONFLICT DO NOTHING;

INSERT INTO bildirim_saglayici_ayarlari (organizasyon_id, sms_sender_id, iys_aktif_mi, eposta_gonderici) VALUES
  ('org_marmara', 'MARMARAYNT', TRUE, 'bildirim@marmarayonetim.demo.bizimblok.com'),
  ('org_bireysel', NULL, FALSE, 'info@camlica.demo.bizimblok.com')
ON CONFLICT DO NOTHING;

INSERT INTO bildirim_supresyon_listesi (id, kanal, hedef_adres, sebep, aciklama) VALUES
  ('sup_01', 'eposta', 'eski.adres@invalid.demo', 'hardBounce', 'Posta kutusu bulunamadı'),
  ('sup_02', 'eposta', 'sikayet@example.demo', 'complaint', 'Spam şikayeti'),
  ('sup_03', 'sms', '+905059998877', 'iysRed', 'İYS ticari ileti reddi')
ON CONFLICT DO NOTHING;

INSERT INTO bildirim_kuyrugu (
  id, dedupe_key, yapi_id, hedef_kisi_id, olay, kanal, baslik, icerik,
  referans_id, durum, okundu_mu, deneme_sayisi, hata_mesaji, planlanan_zaman
) VALUES
  ('bld_01', 'dk_demo_01', 'yapi_zumrut_site', 'kisi_yon_01', 'odemeBildirimi', 'push', 'Yeni Dekont Yüklendi', 'A Blok Daire 2 tarafından 1.000 TL dekont yüklendi.', 'ob_01', 'sirada', FALSE, 0, NULL, NOW()),
  ('bld_02', 'dk_demo_02', 'yapi_zumrut_a', 'kisi_kir_01', 'gecikmeHatirlatma', 'sms', 'Gecikmiş Aidat', '2026-11 dönemi aidatınız gecikmededir.', 'thk_03', 'gonderildi', TRUE, 1, NULL, NOW() - INTERVAL '2 days'),
  ('bld_03', 'dk_demo_03', 'yapi_zumrut_site', 'kisi_mal_01', 'duyuru', 'eposta', 'Genel Kurul Çağrısı', '24 Ocak 2027 Genel Kurul duyurusu.', 'duy_01', 'basarisiz', FALSE, 3, 'SMTP zaman aşımı', NOW() - INTERVAL '1 day'),
  ('bld_04', 'dk_demo_04', 'yapi_zumrut_site', 'kisi_eng_01', 'duyuru', 'sms', 'Bakım Bilgisi', 'Su kesintisi bildirimi.', 'duy_02', 'atlandi', FALSE, 0, 'Süpresyon listesinde', NOW() - INTERVAL '3 hours')
ON CONFLICT DO NOTHING;

INSERT INTO rapor_isleri (id, yapi_id, olusturan_kullanici_id, rapor_tipi, format, durum, dosya_path, hata_mesaji, expires_at) VALUES
  ('rap_01', 'yapi_zumrut_site', 'usr_yon_01', 'kmkIsletmeDefteri', 'pdf', 'tamamlandi', 'yapilar/yapi_zumrut_site/raporlar/rap_01.pdf', NULL, NOW() + INTERVAL '24 hours'),
  ('rap_02', 'yapi_zumrut_a', 'usr_yon_01', 'bolumEkstresi', 'xlsx', 'tamamlandi', 'yapilar/yapi_zumrut_a/raporlar/rap_02.xlsx', NULL, NOW() + INTERVAL '24 hours'),
  ('rap_03', 'yapi_zumrut_site', 'usr_yon_01', 'donemOzeti', 'pdf', 'isleniyor', NULL, NULL, NULL),
  ('rap_04', 'yapi_zumrut_site', 'usr_den_01', 'altButceOzet', 'xlsx', 'sirada', NULL, NULL, NULL),
  ('rap_05', 'yapi_zumrut_b', 'usr_tem_01', 'blokOzet', 'pdf', 'tamamlandi', 'yapilar/yapi_zumrut_b/raporlar/rap_05.pdf', NULL, NOW() + INTERVAL '24 hours'),
  ('rap_06', 'yapi_zumrut_a', 'usr_av_01', 'icraOdemeEmri', 'pdf', 'basarisiz', NULL, 'PDF font yükleme hatası', NULL),
  ('rap_07', 'yapi_camlica_apt', 'usr_yon_03', 'devirTeslimTutanagi', 'pdf', 'tamamlandi', 'yapilar/yapi_camlica_apt/raporlar/rap_07.pdf', NULL, NOW() + INTERVAL '24 hours')
ON CONFLICT DO NOTHING;

INSERT INTO kvkk_talepleri (id, auth_uid, kisi_id, tip, durum, hukuki_saklama, gerekce, hata_ozeti) VALUES
  ('kvk_01', 'usr_mal_01', 'kisi_mal_01', 'export', 'tamamlandi', FALSE, 'Kişisel veri kopyası talebi.', NULL),
  ('kvk_02', 'usr_sil_01', 'kisi_sil_01', 'erase', 'tamamlandi', FALSE, 'Hesap silme ve anonimleştirme.', NULL),
  ('kvk_03', 'usr_yon_02', 'kisi_mal_c1', 'erase', 'bekliyor', TRUE, 'Aktif icra dosyası nedeniyle hukuki saklama devrede.', NULL),
  ('kvk_04', 'usr_kir_01', 'kisi_kir_01', 'export', 'basarisiz', FALSE, 'Arşiv dışa aktarımı.', 'Geçici depolama hatası')
ON CONFLICT DO NOTHING;

INSERT INTO denetim_kayitlari (id, yapi_id, koleksiyon, dokuman_id, islem_tipi, yapan_kullanici_id, yeni_ozet) VALUES
  ('den_01', 'yapi_zumrut_site', 'yapilar', 'yapi_zumrut_site', 'create', 'usr_yon_01', '{"ad":"Zümrüt Konutları Sitesi"}'::JSONB),
  ('den_02', 'yapi_zumrut_a', 'tahakkuklar', 'thk_02', 'update', 'usr_yon_01', '{"guncelBakiyeKurus":100000}'::JSONB),
  ('den_03', 'yapi_zumrut_a', 'kisi_davetler', 'dav_03', 'delete', 'usr_yon_01', '{"durum":"iptalEdildi"}'::JSONB),
  ('den_04', 'yapi_camlica_apt', 'kisi_roller', 'rol_06', 'roleChange', 'usr_yon_03', '{"eski":"yonetici","yeni":"pasif"}'::JSONB),
  ('den_05', 'yapi_zumrut_a', 'faiz_indirimleri', 'fi_01', 'faizIndirimi', 'usr_yon_01', '{"kararDurumu":"onaysiz","tutar":5000}'::JSONB),
  ('den_06', 'yapi_camlica_apt', 'devir_teslim_tutanaklari', 'dt_01', 'devirTeslim', 'usr_yon_03', '{"durum":"tamamlandi"}'::JSONB),
  ('den_07', 'yapi_zumrut_a', 'kisi_hassas_veriler', 'kisi_mal_01', 'tcknRead', 'usr_av_01', '{"maskeliMi":true}'::JSONB),
  ('den_08', 'yapi_zumrut_site', 'bolumler', 'bol_a2', 'plakaRead', 'usr_per_guv', '{"sorgu":"34ZYN202"}'::JSONB),
  ('den_09', 'yapi_zumrut_site', 'kasa_mutabakatlari', 'km_01', 'manualReconciliation', 'usr_yon_01', '{"fark":0}'::JSONB),
  ('den_10', 'yapi_zumrut_site', 'bildirim_kuyrugu', 'bld_03', 'bildirimRetry', 'usr_sys_01', '{"deneme":3}'::JSONB),
  ('den_11', 'yapi_zumrut_site', 'kvkk_talepleri', 'kvk_02', 'kvkkErase', 'usr_sys_01', '{"durum":"tamamlandi"}'::JSONB),
  ('den_12', 'yapi_zumrut_site', 'kvkk_talepleri', 'kvk_01', 'kvkkExport', 'usr_sys_01', '{"durum":"tamamlandi"}'::JSONB),
  ('den_13', 'yapi_zumrut_site', 'isletme_projeleri', 'ip_site_2026', 'donemCloseWithWarning', 'usr_yon_01', '{"acikMutabakat":1}'::JSONB),
  ('den_14', 'yapi_zumrut_site', 'ortak_alan_rezervasyonlari', 'oar_02', 'reservationDecision', 'usr_yon_01', '{"durum":"onaylandi"}'::JSONB),
  ('den_15', 'yapi_zumrut_site', 'tedarikci_is_emirleri', 'tie_04', 'vendorComplete', 'usr_ted_01', '{"durum":"tamamlandi"}'::JSONB),
  ('den_16', 'yapi_zumrut_site', 'yapi_pos_yapilandirmalari', 'yapi_zumrut_site', 'posConfigChange', 'usr_sys_01', '{"saglayici":"iyzico","mod":"canli"}'::JSONB)
ON CONFLICT DO NOTHING;

INSERT INTO idempotency_keys (idempotency_key, actor_uid, yapi_id, rpc_adi, request_hash, sonuc, expires_at) VALUES
  ('idem_demo_01', 'usr_yon_01', 'yapi_zumrut_a', 'tahsilatOlustur', 'sha256_demo_01', '{"ok":true}'::JSONB, NOW() + INTERVAL '90 days'),
  ('idem_demo_02', 'usr_yon_01', 'yapi_zumrut_site', 'topluBorclandirmaOlustur', 'sha256_demo_02', '{"ok":true}'::JSONB, NOW() + INTERVAL '90 days'),
  ('idem_demo_03', 'usr_kir_01', 'yapi_zumrut_site', 'sanalPosOdemeBaslat', 'sha256_demo_03', '{"ok":true}'::JSONB, NOW() + INTERVAL '90 days')
ON CONFLICT DO NOTHING;

INSERT INTO cron_calisma_log (id, gorev_adi, calisma_tarihi, yapi_id, durum, islenen_adet, hata_ozeti, bitis_zamani) VALUES
  ('cr_demo_01', 'geceFaizHesaplaCron', '2026-12-28', 'yapi_zumrut_site', 'tamamlandi', 12, NULL, NOW()),
  ('cr_demo_02', 'finansalMutabakatKontrolCron', '2026-12-28', 'yapi_zumrut_site', 'tamamlandi', 4, NULL, NOW()),
  ('cr_demo_03', 'periyodikTahakkukUretCron', '2026-12-28', 'yapi_zumrut_a', 'kismiBasarili', 5, '1 bölüm hariç tutuldu', NOW()),
  ('cr_demo_04', 'devirTeslimTimeoutCron', '2026-12-28', 'yapi_zumrut_b', 'calisiyor', 0, NULL, NULL),
  ('cr_demo_05', 'bildirimKuyruguIsleCron', '2026-12-28', 'yapi_zumrut_site', 'basarisiz', 2, 'SMTP geçici bağlantı hatası', NOW())
ON CONFLICT DO NOTHING;

-- Kişi → Yapı görünürlük alanlarını (kisiOzetGetir RPC) rol kayıtlarından senkronize et
-- Harici Yönetim izolasyonu korunur: kisi_yon_02 ve kisi_mal_c1 yalnızca yapi_zumrut_c alır.
UPDATE kisiler k
SET
  yetkili_yapi_idleri = sub.yapi_idleri,
  yapi_id = COALESCE(k.yapi_id, sub.yapi_idleri[1])
FROM (
  SELECT
    kr.kisi_id,
    ARRAY_AGG(DISTINCT kr.yapi_id ORDER BY kr.yapi_id) AS yapi_idleri
  FROM kisi_roller kr
  WHERE kr.kisi_id IN (
    'kisi_sys_01','kisi_yon_01','kisi_yon_02','kisi_yon_03','kisi_yon_eski',
    'kisi_den_01','kisi_tem_01','kisi_mal_01','kisi_mal_02','kisi_mal_tuzel',
    'kisi_mal_c1','kisi_mal_apt1','kisi_kir_01','kisi_sak_01','kisi_kir_eski',
    'kisi_per_guv','kisi_per_tek','kisi_per_tem','kisi_per_dan',
    'kisi_ted_asansor','kisi_ted_temiz','kisi_av_01','kisi_bek_01',
    'kisi_ask_01','kisi_eng_01','kisi_sil_01','kisi_yerel_dup'
  )
  GROUP BY kr.kisi_id
) sub
WHERE k.id = sub.kisi_id;

UPDATE kisiler SET yapi_id = 'yapi_zumrut_site', yetkili_yapi_idleri = ARRAY['yapi_zumrut_site']
WHERE id IN ('kisi_ted_temiz','kisi_ask_01','kisi_eng_01','kisi_sil_01');

UPDATE kisiler SET yapi_id = 'yapi_zumrut_a', yetkili_yapi_idleri = ARRAY['yapi_zumrut_a']
WHERE id IN ('kisi_bek_01','kisi_kir_eski','kisi_yerel_dup');

COMMIT;
