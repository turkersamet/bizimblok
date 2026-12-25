# 07 — Operasyon, Altyapı, Test ve Canlıya Çıkış (Release Gate)

---

## 1. Ortam Ayrımı & Secret Envanteri

- **Ortamlar:** `dev`, `staging`, `prod` için tamamen ayrı Supabase ve Firebase projeleri; prod verisi dev/staging'e kopyalanmaz.
- **Bölge & Altyapı:** Supabase ve Firebase **aynı AB bölgesinde** (`eu-central-1` / `europe-west3`). Supabase **`PostgreSQL >= 15`**, `pg_cron` ve `btree_gist` aktif. Supavisor `transaction` pooling; RPC varsayılan `lock_timeout = '5s'`, `statement_timeout = '30s'` (rapor/batch `120s`).
- **İstemci (Public) Değişkenleri:** `APP_ENV`, `MIN_SUPPORTED_VERSION`, `SUPABASE_URL`, `SUPABASE_ANON_KEY`, `FIREBASE_PROJECT_ID`, `FIREBASE_REGION`, `SENTRY_DSN`.
- **Sunucu Gizli Anahtarları (Supabase Vault / Secret Manager):** `SUPABASE_SERVICE_ROLE_KEY`, `ALLOWED_ORIGINS`, `CRON_TARGET_BASE_URL`, `SANAL_POS_ADAPTER_CONFIG`, `SMS_ADAPTER_CONFIG`, `EMAIL_PROVIDER_KEY`, `CRON_INTERNAL_SECRET`.

---

## 2. Observability, Migration, Rollback & DR/KMS

- **Structured JSON Log:** `requestId`, `yapiId`, `authUid`, `islemTipi`, `hataKodu`, `sureMs`. TCKN, IBAN, telefon, e-posta ve dekont içeriği zorunlu maskelenir.
- **Alarm Eşikleri:**
  - *Uyarı:* Okuma `p95 > 500 ms` (5 dk), yazma `p95 > 1.0 s`, webhook `> 20 s`, `5xx > %0.5`, DB pool `> %80`, Storage/disk `> %85`.
  - *Kritik:* Yazma `p95 > 1.5 s`, webhook `> 30 s`, cron hatası, `mutabakat_uyarilari` açık kayıt, `sanalPosWebhook` 5xx/imza hatası.
- **Alarm & On-Call Sahipliği:** Her kritik alarm **birincil + yedek on-call sorumlusu** tanımlı olarak Slack/PagerDuty/e-posta kanalına düşer.
- **Zero-Downtime Migration:** `supabase/migrations/` altında **expand-contract** deseni. Canlıda yıkıcı olmayan migration geri alınmaz; `forward-fix` tercih edilir. Deploy sırası: `1) Supabase migration → 2) Edge Functions → 3) İstemci (web/mobil)`.
- **Kısmi Arıza (Graceful Degradation):** SMS/e-posta sağlayıcısında `5` ardışık hata → `5 dk` circuit breaker; `push` (FCM) etkilenmez.
- **DR & KMS:** **RPO ≤ 15 dk** (PITR), **RTO ≤ 2 sa**; çeyreklik restore drill. `pg_dump` ve Firebase Storage yedekleri ayrı proje/bölgede **KMS anahtarıyla** şifrelenir (en az yetki, yılda `1` kez rotasyon).
- **Runbook Envanteri (`docs/runbooks/`):** `cron-hatasi.md`, `bildirim-kuyrugu.md`, `mutabakat-sapmasi.md`, `webhook-imza-hatasi.md`, `supabase-kesintisi.md`, `restore-drill.md`. SLA: *kritik `15 dk`, yüksek `1 sa`*.

---

## 3. Feature Flag / Kill-Switch (`sistem_ayarlar`)

- **Operasyonel Kill-Switch:** `sanalPosAktif`, `smsGonderimAktif`, `epostaGonderimAktif`, `periyodikUretimAktif`, `bakimModu`.
- **Faz Aktivasyon Bayrakları:** `faz2OtomasyonAktif`, `faz3HukukKurumsalAktif`, `sayacAktif`, `genelKurulAktif`, `anketAktif`, `guvenlikAktif`, `rezervasyonAktif`, `saasOrgAktif`.

---

## 4. Otomatik Test Paketi (CI Zorunlu)

- **Supabase RLS, Trigger & `pgTAP`:** `tahakkuklar`/`tahsilatlar` silme ve doğrudan istemci yazma reddi, eski yönetici dönem kısıtı, sakin `sorumlu_kisi_id` izolasyonu, `organizasyonYoneticisi` pozitif okuma, `malikKiraciBorcuOde` sonrası `odeyen_kisi_id` okuma, `cuzdanOzetGetir` (`SECURITY DEFINER`), `personel.gorev_alanlari` erişimi, `SoD` (`yonetici`/`orgYon.` + `denetci`) reddi, `maskSensitiveFields(jsonb)` allowlist PII testi, `CHECK` kısıtları (`(guncel_bakiye_kurus = 0) = (NOT aktif_mi)` ve `yasal_temerrut_faiz_orani <= 20.0`).
- **Finansal Hesap & `BigInt`:** Günlük basit faiz, temerrüt faizi, Largest Remainder kuruş dağılımı, `100M ₺ × 2000 gün` `BigInt`/`NUMERIC` taşma testi, zincirleme replay (kısmi ödeme + kıstelyevm + `faiz_indirimleri` + chargeback).
- **Eşzamanlılık & İdempotency:** Çift `idempotencyKey` (`(actor_uid, rpc_adi, request_hash)`) ve paralel kısmi/tam ödeme `FOR UPDATE` testleri.
- **Banka & Webhook Güvenliği:** Dosya içi `gunIciSiraNo` mükerrer engeli, Formula Injection nötralizasyonu, `beklenenCekimKurus` (`vadeFarkiKurus` dahil) `TUTAR_UYUSMAZLIGI` testi, rate-limit.
- **Erişilebilirlik & Kontrat:** `Semantics`, WCAG AA kontrast, `textScaleFactor: 2.0` golden taşma testleri, Safari 3DS dönüşü.
- **Yük Eşikleri (1.000+ bölüm, yapı başına):** `topluBorclandirmaOlustur < 15 s`, `geceFaizHesaplaCron < 30 s`, `lock_timeout` hatası `= 0`, `p95` okuma `< 500 ms`.

---

## 5. Yayın Sonrası Smoke Test & Go / No-Go Kriterleri

- **5 Dakikalık Smoke Test:** Giriş → yapı listesi → bakiye okuma → test `tahakkuk`/`tahsilat` + `tersKayit` → PDF rapor export → FCM push bildirimi.
- **Rollback Tetikleyicileri:** 5 dk boyunca API `5xx > %2`, `sanalPosWebhook` imza/5xx hatası `≥ 3`, herhangi bir `mutabakat_uyarilari` sapması `> 0`.

| Kriter | Kanıt / Artefakt | Hedef | Durum |
|---|---|---|---|
| Güvenlik & Mutabakat | SAST/gitleaks + `mutabakat_uyarilari` sorgusu | `0` kritik/yüksek, `0` açık uyarı | Bekliyor |
| Test & Kapsama | CI raporu (`pgTAP` + birim + `textScaleFactor 2.0`) | Finansal `%100` yeşil, kapsam `≥ %85` | Bekliyor |
| Staging E2E & Restore Drill | Sentetik seed E2E + yedekten dönüş kaydı | 1 tam E2E + 1 restore drill (`RTO ≤ 2 sa`) | Bekliyor |
| Supabase Migrations | `supabase/migrations/0001_core_schema.sql` | Tüm tablolar (`PG >= 15`, `btree_gist`, `pg_cron`) sürümlü | Bekliyor |
| Somut Sağlayıcı & 6493/İYS | Staging sandbox kaydı + merchant/sub-merchant + sender ID/İYS | 1 Sanal POS + 1 SMS + 1 E-posta hazır | Bekliyor |
| KVKK & Mağaza Uyumluluğu | DPA / Standart Sözleşme, sürüm metinleri, hesap silme videosu | App Store / Play Store + KVKK Md. 9 onaylı | Bekliyor |

<!-- LOSSLESS_REFERENCE_START -->

---

> **Kayıpsız Tam Test, Oturum/Rate-Limit, Env/Secret, Observability, DR & Release Gate Spesifikasyonları:** Aşağıdaki bölümler orijinal şartnameden eksiksiz aktarılmıştır.

## Tam Referans — Otomatik Test Paketi (Tam Metin)

## OTOMATİK TEST PAKETİ (SUPABASE + FİREBASE EMULATOR)

Üretime çıkmadan önce CI hattında otomatik çalışan zorunlu test senaryoları:
- **Supabase RLS, Trigger & `pgTAP` Testleri:** `tahakkuklar`/`tahsilatlar` silme ve doğrudan istemci yazma reddi, eski yönetici dönem kısıtı, sakin `sorumlu_kisi_id` izolasyonu, `organizasyonYoneticisi` tüm finansal tablolarda pozitif okuma, `cuzdanOzetGetir` (`SECURITY DEFINER`) ile `denetci`/`temsilci` maskeli cüzdan özeti doğrulaması, `maskSensitiveFields(jsonb)` allowlist PII sızıntı testi ve `CHECK` kısıtları (`(guncel_bakiye_kurus = 0) = (NOT aktif_mi)` ve `yasal_temerrut_faiz_orani <= 20.0`).
- **Supabase PostgreSQL RLS (`pgTAP`) Ek İzolasyon Testleri:** Yetkisiz birim/rol okuma, `kisi_hassas_veriler` KVKK izolasyonu ve `yapi_yetkileri` yazma reddi.
- **Finansal Hesap Testleri:** Günlük basit faiz (`%5` / 30 gün), özel oran override, yasal temerrüt faizi (`max(yasalTakipBaslangicTarihi, sonAnaparaDegisimTarihi)`), idempotent gece cron-job’u.
- **Kuruş Dağıtım Testleri:** Largest Remainder yönteminin bölünmeyen tutarlarda `sum(payKurus) == toplamTutarKurus` değişmezini sağlaması.
- **Eşzamanlılık ve İdempotency Testleri:** Aynı `idempotencyKey` ile çift tahsilat isteği ve aynı tahakkuka paralel kısmi/tam ödeme yarış durumları (`FOR UPDATE`).
- **Mutabakat, Bildirim Kuyruğu ve Banka Eşleştirme Testleri:** Ekstre tekrar yükleme hash engeli, CSV Formula Injection nötralizasyonu, `bildirim_kuyrugu` coalesce & retry idempotency’si ve bütünlük doğrulayıcının sapma yakalaması.
- **Zincirleme Replay & `BigInt` Testleri:** Dart Web/TS `BigInt` ara çarpım taşma testi (`100M ₺ × 2000 gün`), kısmi ödeme + kıstelyevm (`odenen < eskiPay`, `odenen > eskiPay`) + `faiz_indirimleri` + chargeback zincirleme replay tutarlılığı.
- **Erişilebilirlik & Kontrat Testleri (CI Zorunlu):** `Semantics` etiket doğrulaması, WCAG AA kontrast kontrolü (`≥ 4.5:1`), `textScaleFactor: 2.0` golden taşma testleri, **Safari (macOS/iOS WebView)** üzerinde 3DS redirect dönüşü `OdemeNiyeti` polling / `BigInt` faiz hesabı / `signedUrl` PDF indirme testleri ve seçilen Sanal POS / SMS / E-posta sağlayıcıları için staging sandbox sözleşme testleri.
- **E2E, Yük & Güvenlik Testleri:** Kayıt → yapı oluşturma → aidat → tahsilat → dönem kapanışı kilidi (`DONEM_KAPATILMADI`) → hesap silme kritik akışları; **`tedarikci` iş tamamlama (`islemde → cozuldu`) & kendi cari izolasyonu**; **`denetci`/`temsilci` satır bazlı RLS/403 reddi**; **`ayrılan sakin` ödeme ve dekont yükleme izni**; **`personel` serbest aralıklı rezervasyon çakışma testi**; 1.000+ bölümlü sitede toplu borçlandırma ve gece faiz cron yük testi (**kabul eşikleri (yapı başına):** `topluBorclandirmaOlustur < 15 s`, `geceFaizHesaplaCron < 30 s`, `lock_timeout` hatası `= 0`, `p95` okuma `< 500 ms`); webhook imza/`TUTAR_UYUSMAZLIGI`, çift çekim aktif `OdemeNiyeti` engeli ve rate-limit testleri.

---

## Tam Referans — Oturum, Rate-Limit, `pg_cron`, Ortam Değişkenleri, Observability, DR & Release Gate

## OTURUM, RATE-LİMİT, APP CHECK VE `pg_cron` TAKVİMİ

- **Giriş & Oturum:** Telefon OTP, E-posta/Şifre, Google ve Apple Sign-In desteklenir. `sistemYoneticisi` ve `organizasyonYoneticisi` hesapları için **MFA zorunludur**; `yonetici` için opsiyonel (yüksek tutar / devir-teslim / IBAN değişikliğinde re-auth önerilir/zorunludur). Parola politikası: min `10` karakter + zayıf parola/breach kontrolü; web oturum idle timeout `30 dk` (finansal mutasyon öncesi token yenileme). Kullanıcı "Tüm Cihazlardan Çıkış" yaptığında `revokeRefreshTokens` çağrılır ve `cihazlar` altındaki tokenlar pasiflenir.
- **Güvenlik Sertleştirme:** Firebase App Check (Play Integrity / App Attest / reCAPTCHA Enterprise) aktiftir; Edge Functions yalnızca izinli web origin'leri için **CORS** kabul eder. CI'da her PR'da `dependency audit` ve secret scanning (`gitleaks` vb.) zorunludur.
- **Rate-Limit:** Auth/OTP (`5 / 15 dk / numara+IP`), Davet SMS (`3 / saat / numara`, `20 / saat / yönetici`), Finansal yazma (`30 / dk / kullanıcı`), `plakaSorgula` (`30 / dk / kullanıcı`), `kvkkVeriDisaAktar` (`1 / 24 sa / kullanıcı`), Rapor/PDF/Excel export (`10 / saat / kullanıcı`), Dosya yükleme (`20 / 10 dk / kullanıcı`).
- **Timeout & Retry:** Dış HTTP çağrıları `timeout = 10 s`; geçici hatalarda (`429`, `5xx`, ağ) exponential backoff + jitter (`1 dk → 4 dk → 15 dk → 1 sa`, max `8` deneme → `dlq`).
- **Günlük `pg_cron` Takvimi (`Europe/Istanbul` = UTC+3, DST yok; `pg_cron` varsayılan UTC çalışır):** `00:00 TRT` (`0 21 * * *`) `geceFaizHesaplaCron` → `00:45 TRT` (`45 21 * * *`) `finansalMutabakatKontrolCron` → `01:30 TRT` (`30 22 * * *`) `periyodikTahakkukUretCron` → `02:00 TRT` (`0 23 * * *`) `devirTeslimTimeoutCron` → `03:00 TRT` (`0 0 * * *`) `idempotencyKeysTemizleCron` → `03:30 TRT` (`30 0 * * *`) `raporDosyaTemizleCron` (`24 sa` geçici PDF/Excel temizliği) | Saatlik: `davetSureDolumCron` (`bekliyor → zamaniDoldu`) | Her 1 dk: `bildirimKuyruguIsleCron` (`limit(100)`) | Her 5 dk: `odemeNiyetiDurumKontrolCron` (`15 dk` üzeri takılı `baslatildi`/`isleniyor` niyetlerini `durumSorgula` ile netleştirir; `60 dk` sonunda sağlayıcı hala kesin sonuç döndürmezse `mutabakat_uyarilari`na inceleme kaydı düşer) | Haftalık Pazar `04:00 TRT` (`0 1 * * 0`): `retentionTemizleCron`. *(Tüm SQL gün sınırlarında `(NOW() AT TIME ZONE 'Europe/Istanbul')::DATE` kullanılır.)*
- **Sağlayıcı Adapter Sözleşmeleri & Webhook Protokolü:**
  - `SanalPosAdapter`: `odemeBaslat(OdemeNiyeti)`, `webhookDogrula(headers, rawBody)`, `iadeBaslat(saglayiciIslemId, tutarKurus)`, `durumSorgula(saglayiciIslemId)`. Webhook doğrulaması zorunlu olarak **`HMAC-SHA256` imza + `±300 sn` timestamp replay penceresi + destekleniyorsa sağlayıcı IP allowlist** uygular.
  - `SmsSaglayiciAdapter`: `gonder(hedefE164, mesaj, senderId, iysRef)`, `durumSorgula(saglayiciMesajId)`.
  - `EpostaSaglayiciAdapter`: `gonder(hedef, konu, html, metin)`, `durumSorgula(saglayiciMesajId)`. Sağlayıcı `hardBounce`/`complaint` webhook'unda ilgili `iletisimler` kaydı geçersiz/pasif işaretlenir.
  - **FCM Deep-Link Payload & Token Temizliği:** Push `data` payload standardı `{ eventType, yapiId, route, entityId }` olarak taşınır (tıklandığında ilgili rota açılır); `UNREGISTERED` dönen FCM tokenları `kullanicilar/{uid}/cihazlar` altından otomatik temizlenir.
  - **PostgreSQL `arama_anahtarlari` Standardı:** Arama `arama_anahtarlari && ARRAY[...]` (GIN indeks) ve gerektiğinde `pg_trgm` ile sunucu tarafında yürütülür; gelişmiş çoklu kelime araması v1.1+ harici arama motoruyla (Typesense/Meilisearch) opsiyonel genişletilir.
  - *(Canlıya çıkış öncesi MVP'de her kanal için en az 1 somut sağlayıcı seçilip staging ortamında uçtan uca test edilir.)*
- **Cron Bağımlılık Kilidi (`pg_advisory_lock` + `cron_calisma_log`):** `cron_calisma_log.durum` değerleri `'calisiyor' | 'tamamlandi' | 'kismiBasarili' | 'basarisiz'` olarak tutulur. `finansalMutabakatKontrolCron` yapı bazlı checkpoint kullanır ve o gün faiz hesabı tamamlanan yapıları denetler (kısmi başarısızlıkta başarısız yapılar alarm ve retry kuyruğuna alınır, sağlıklı yapılar atlanmaz).
- **Kısmi Arıza (Graceful Degradation) & Circuit Breaker:** SMS/e-posta sağlayıcısında `5` ardışık hata → `5 dk` circuit breaker soğuması; `push` (FCM) kanalı etkilenmez. Supabase kesintisinde istemci `bakimModu` / retry ekranını gösterir ve finansal yazmalar *"Finans servisi geçici olarak bakımda."* mesajıyla kapanır.
- **İstemci Cache & Pool/Timeout Bütçesi:** Provider cache TTL: `yapilar`/`bolumler` (stream), `tahakkuklar` (`60 s`), `butce`/`ayarlar` (`5 dk`); mutasyon sonrası ilgili provider'lar `invalidate` edilir ve **logout/hesap değişiminde tüm yerel cache ve güvenli depolama sıfırlanır**. Supavisor `transaction` pooling; RPC varsayılan `lock_timeout = '5s'`, `statement_timeout = '30s'` (rapor/batch `120s`); `pg_stat_statements` yavaş sorgu alarm eşiği `> 500 ms`.

---

## ORTAM DEĞİŞKENLERİ (`dev` / `staging` / `prod`) VE SECRET ENVANTERİ

- **Ortam Ayrımı, Bölge & Altyapı Sürüm Şartı:** `dev`, `staging`, `prod` için tamamen ayrı Firebase projesi ve Supabase projesi kullanılır; prod verisi dev/staging ortamına kopyalanmaz. Gecikme ve KVKK Madde 9 uyumu için Supabase ve Firebase **aynı AB bölgesinde** (ör. `eu-central-1` / `europe-west3` Frankfurt) konumlandırılır; kritik ödeme/auth RPC'lerinde `minInstances = 1`, aylık bulut bütçe uyarıları (`%50 / %80 / %100`) etkindir. Supabase **`PostgreSQL >= 15`** (`UNIQUE NULLS NOT DISTINCT` için zorunlu), **`pg_cron`** ve **`btree_gist`** eklentileri aktif olmalıdır.
- **API Versiyonlama & Webhook Protokolü:** Tüm Edge Function uç noktaları `/v1/` prefix'iyle (`POST /v1/webhooks/{saglayici}` dahil) sunulur; breaking değişiklikte en az `30 gün` paralel sürüm desteği sağlanır.
- **İsimlendirme & DTO Eşleme Standardı:** Tüm Dart modellerinde `arsaPayi` ve `krediKarti` tek isim standardı kullanılır. PostgREST `snake_case` ↔ Dart `camelCase` dönüşümlerinde (`bolum_yetkileri`, `faiz_*` dahil) doğrudan `fromJson` yerine `freezed` + `FieldRename.snake` veya açık DTO mapper zorunludur.
- **PII Maskeleme Standardı (Sunucu Taraflı):** `eski yönetici` için `kisiOzetGetir` RPC'si veriyi sunucuda maskeler (`tel`: `05** *** ** 67`, `eposta`: `a***@d***.com`, `ibanlari`: `[]`). `denetim_kayitlari.eski_ozet/yeni_ozet` yazımından önce tüm RPC'ler **kara liste yerine alan bazlı allowlist** kullanan ortak **`maskSensitiveFields(jsonb)`** yardımcısından geçer (`kimlikNo`/`tckn` → `***********`, `ibanNo`/`gonderenIban` → ilk 4 + son 4 hane, `telefon`/`birincilIletisim` → `05** *** ** 67`, `eposta` → `a***@d***.com`, `acikAdres`/`dekontPath` → `[MASKED]`); allowlist dışı alanlar varsayılan olarak filtrelenir ve **`tahsilatDuzelt` / `faizIndirimiUygula` kayıtlarında canlı `cuzdan.guncelBakiyeKurus` asla yazılmaz (yalnızca işlem tutarı/farkı kaydedilir)** — CI/`pgTAP` testiyle doğrulanır.
- **Büyük Ölçek Bölümleme (Faz 2):** `denetim_kayitlari` ve `tahakkuklar` tabloları `> 5M` satır eşiğine ulaştığında `olusturulma_tarihi` üzerinden yıllık PostgreSQL `RANGE PARTITION` yapısına alınır.
- **İstemci (Public) Değişkenleri:** `APP_ENV`, `MIN_SUPPORTED_VERSION` (force update), `SUPABASE_URL`, `SUPABASE_ANON_KEY`, Firebase platform config (`FIREBASE_PROJECT_ID`, `FIREBASE_REGION`), `SENTRY_DSN`.
- **Sunucu Gizli Anahtarları (Supabase Vault / Secret Manager):** `SUPABASE_SERVICE_ROLE_KEY`, `ALLOWED_ORIGINS` (CORS web origin allowlist), `CRON_TARGET_BASE_URL` (`pg_cron` Edge Function hedef URL), `SANAL_POS_ADAPTER_CONFIG` (sağlayıcı seçildiğinde: API key, secret, webhook signing key, base URL), `SMS_ADAPTER_CONFIG` (sağlayıcı seçildiğinde: API key, sender ID, İYS referansı), `EMAIL_PROVIDER_KEY`, `CRON_INTERNAL_SECRET`.

---

## OBSERVABILITY, CI/CD, MIGRATION, ROLLBACK VE DR HEDEFLERİ

- **Loglama & İzleme:** Tüm Edge Functions **structured JSON** log üretir (`requestId`, `yapiId`, `authUid`, `islemTipi`, `hataKodu`, `sureMs`). TCKN, IBAN, telefon, e-posta ve dekont içeriği loglarda zorunlu olarak maskelenir. Hata takibi (Sentry/Crashlytics) + alarm eşikleri: **Normal operasyon uyarı (warning):** API okuma `p95 > 500 ms` (5 dk süreyle), API yazma `p95 > 1.0 s`, webhook işleme süresi `> 20 s`, `5xx > %0.5`, DB bağlantı havuzu `> %80`, Storage/disk `> %85`; **Kritik:** API yazma `p95 > 1.5 s`, webhook işleme süresi `> 30 s`, `cron` başarısızlığı, `bildirim_kuyrugu` `basarisiz` ani artışı, `mutabakat_uyarilari` açık kayıt, `sanalPosWebhook` 5xx/imza hatası. Kritik alarmlar anlık bildirim kanalına (Slack/PagerDuty/e-posta) düşer; her alarm tipine ait tek sayfalık müdahale runbook'u repoda (`docs/runbooks/`) tutulur.
- **CI/CD & Zero-Downtime Migration:** `supabase/migrations/` ile sürümlü şema göçleri **expand-contract** deseninde (önce yeni sütun/index → kod dağıtımı → eski sütun temizliği) uygulanır. **Karar kuralı:** Canlıya alınmış yıkıcı olmayan migration geri alınmaz (`down` yalnızca staging/acil durum); canlı hatalarında **`forward-fix`** tercih edilir. Deploy sırası: `1) Supabase migration → 2) Edge Functions → 3) İstemci (web/mobil)`.
- **Rollback, Mobil Force-Update & Bakım Modu:** Web/Edge Function hatalarında önceki sürüme dönüş (`redeploy`). Mobil mağaza geri dönüşü anlık olmadığından kritik hatalarda `MIN_SUPPORTED_VERSION` yükseltilerek `X-App-Version` üzerinden **`426 GUNCELLEME_GEREKLI`** zorunlu güncelleme veya `bakimModu` devreye alınır.
- **DR (Felaket Kurtarma), KMS & Veri Saklama (Retention):**
  - Hedefler: **RPO ≤ 15 dakika** (PITR), **RTO ≤ 2 saat**; çeyreklik yedekten geri yükleme tatbikatı (restore drill).
  - **Yedek Şifreleme (KMS) & Alarm Sahipliği:** `pg_dump` ve Firebase Storage yedekleri ayrı proje/bölgede **KMS anahtarıyla** şifrelenir; anahtar erişimi en az yetki ilkesiyle sınırlandırılır ve yılda `1` kez rotasyondan geçirilir. Her kritik alarm bir **birincil + bir yedek on-call sorumlusu** tanımlı olarak Slack/PagerDuty/e-posta kanalına yönlendirilir.
  - Retention: `idempotency_keys` **90 gün**; `bildirim_kuyrugu` tamamlanan (`gonderildi`/`atlandi`) kayıtlar **90 gün** sonra arşivlenir, **1 yıl** sonra kalıcı silinir; `guvenlik_kayitlari` ziyaretçi ad/plaka alanları **180 gün** sonra anonimleştirilir; kapatılan `talepler` fotoğrafları **1 yıl** sonra arşivlenir/silinir; `tahakkuklar`, `tahsilatlar`, `denetim_kayitlari`, `kararlar` ve `devir_teslim_tutanaklari` yasal saklama süresince (en az 10 yıl) korunur.
- **SaaS Tahsilat Notu:** `v1.0` kapsamında paket yenileme ve SMS kontör yükleme manuel havale/fatura + `sistemYon.` onayıyla yürütülür.
- **Zorunlu Runbook Envanteri (`docs/runbooks/`) ve Eskalasyon SLA:** `cron-hatasi.md`, `bildirim-kuyrugu.md`, `mutabakat-sapmasi.md`, `webhook-imza-hatasi.md`, `supabase-kesintisi.md`, `restore-drill.md`. Her runbook canlıya çıkış öncesi gerçek komutlar, geri dönüş adımları ve müdahale SLA'sı (`kritik: 15 dk`, `yüksek: 1 saat`) ile tamamlanır. Sessiz kullanıcı taklidi (impersonation) yasaktır; `sistemYoneticisi` destek görüntülemeleri yalnızca audit kayıtlı salt-okunur görünümle yapılır.
- **Yasal PDF Şablon Standardı:** Tüm resmi çıktılarda (`KMK İşletme Defteri`, `Bölüm Ekstresi`, `Dönem Özeti`, `İcra Ödeme Emri`, `Devir-Teslim Tutanağı`) yapı resmi adı, vergi no/adres, üretim tarihi (`Europe/Istanbul`), sayfa no (`X / Y`), imza bloğu ve doğrulama kodu/QR alanı zorunludur.

## RELEASE GATE (GO / NO-GO) KRİTERLERİ

- **Feature Flag / Kill-Switch (`sistem_ayarlar` / Remote Config):** **Operasyonel kill-switch:** `sanalPosAktif`, `smsGonderimAktif`, `epostaGonderimAktif`, `periyodikUretimAktif`, `bakimModu` | **Faz 2 (v1.1+) modül bayrakları:** `sayacAktif`, `genelKurulAktif`, `anketAktif`, `guvenlikAktif`, `rezervasyonAktif`, `saasOrgAktif` (tam rollback yapmadan anında açılıp kapatılabilir).
- **Yayın Sonrası Smoke Test (5 dk içinde):** Giriş → yapı listesi → bakiye okuma → test `tahakkuk`/`tahsilat` + `tersKayit` → PDF rapor export → push bildirimi.
- **Rollback Tetikleme Eşikleri:** 5 dk boyunca API `5xx > %2`, `sanalPosWebhook` imza/5xx hatası `≥ 3`, herhangi bir `mutabakat_uyarilari` sapması `> 0`.
| Kriter | Kanıt / Artefakt | Sorumlu | Hedef | Durum |
|---|---|---|---|---|
| Güvenlik & Mutabakat Temizliği | SAST/gitleaks + `mutabakat_uyarilari` + `bildirim_kuyrugu` DLQ sorgusu | Güvenlik / Backend | `0` kritik/yüksek, `0` açık uyarı, `0` DLQ | Bekliyor |
| Runbook Envanteri | `docs/runbooks/` (6 zorunlu dosya) | DevOps / On-Call | 6 runbook (`15 dk`/`1 sa` SLA) hazır | Tamamlandı |
| Test & Kapsama | CI raporu (birim + `pgTAP` + Emulator + `textScaleFactor 2.0`) | QA / Backend | Finansal `%100` yeşil, satır kapsamı `≥ %85` | Bekliyor |
| Staging E2E & Restore Drill | Sentetik seed E2E raporu + yedekten dönüş kaydı | DevOps / QA | 1 tam E2E + 1 başarılı restore drill (`RTO ≤ 2 sa`) | Bekliyor |
| Supabase Migrations | `supabase/migrations/0001_core_schema.sql` (`PG >= 15`, `btree_gist`, `pg_cron`) | Backend | Tüm çekirdek tablolar (`yapi_pos_yapilandirmalari`, `sms_kontor_hareketleri` dahil) sürümlü | Bekliyor |
| Somut Sağlayıcı & 6493/İYS | Staging sandbox işlem kaydı + merchant/sub-merchant + sender ID/İYS onayı | Ürün / Backend / Hukuk | 1 Sanal POS + 1 SMS + 1 E-posta sağlayıcısı canlıya hazır | Bekliyor |
| KVKK & Mağaza Uyumluluğu | DPA / Standart Sözleşme, aydınlatma/rıza sürüm metinleri, iOS/Android hesap silme videosu | Hukuk / Mobil | App Store / Play Store + KVKK Madde 9 onaylı | Bekliyor |
