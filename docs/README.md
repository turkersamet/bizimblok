# Bizim Blok — Teknik Mimari & Ürün Dokümantasyonu

> **Tek Kaynak (SSOT) Mimarisi:** Tüm yapısal, finansal, operasyonel ve yetkilendirme verileri **Supabase PostgreSQL** üzerinde tek bir ACID veritabanında tutulur. **Firebase** yalnızca **Auth** (kimlik doğrulama), **FCM** (anlık bildirim) ve **Storage** (dekont, PDF, fotoğraf) servisleri için kullanılır. Veritabanları arası (DB↔DB) senkronizasyon, çift yönlü outbox veya Firestore Security Rules yoktur.

---

## Doküman İndeksi

| Dosya | Kapsam |
|---|---|
| [README.md](./README.md) | Ürün hedefi, kapsam dışı, 4 fazlı MVP yol haritası, SLO/KPI ve temel mimari ilkeler |
| [01-domain-finance.md](./01-domain-finance.md) | Tahakkuk, faiz, tahsilat, ters kayıt, avans, periyodik şablon, banka ekstresi, Sanal POS, mutabakat ve yasal çıktılar |
| [02-domain-units-people.md](./02-domain-units-people.md) | Yapı, bölüm, kişi, iletişim, davet, roller, talep, dava, karar, duyuru, bildirim, sayaç, belge, kurul, anket, güvenlik ve SaaS organizasyon |
| [03-database-schema.md](./03-database-schema.md) | Tek kaynak Supabase PostgreSQL DDL, trigger, indeksler, `pg_cron` (TRT + UTC), retention ve Firebase Auth/FCM/Storage kuralları |
| [04-rbac-security.md](./04-rbac-security.md) | Roller, SoD, `yetki` modeli, RLS politikaları, Rol × Ekran erişim matrisi, KVKK, rate-limit, oturum ve PII maskeleme |
| [05-api-contracts.md](./05-api-contracts.md) | Edge Function / PostgreSQL RPC sözleşmeleri, durum geçiş matrisi (state machine), hata kodları, HTTP eşleme, sayfalama ve adapter arayüzleri |
| [06-ui-screens-ux.md](./06-ui-screens-ux.md) | Mobile-first kurallar, evrensel kolay kullanım ilkeleri, ekran envanteri, `RoutePaths`, Auth Guard, widget sözleşmeleri, form kuralları ve kritik akışlar |
| [07-ops-testing-release.md](./07-ops-testing-release.md) | Ortam değişkenleri, migration/rollback, observability, DR/KMS, otomatik test paketi, feature flag / kill-switch, Go/No-Go ve runbook listesi |
| [08-mvp-roadmap.md](./08-mvp-roadmap.md) | Aşama 0 iskeletinden Faz 1, Faz 1.1, Faz 2, Faz 3, Faz 4 ve Go/No-Go kapısına kadar uçtan uca uygulama yol haritası |
| [09-use-cases.md](./09-use-cases.md) | İdeal KMK muhatabı açısından tüm kullanıcı tiplerinin en basitten en karmaşığa uçtan uca kullanım senaryoları (checkbox takip listesi) |
| [10-ideal-ui-architecture.md](./10-ideal-ui-architecture.md) | Tüm kullanım senaryolarını bütüncül karşılayan ideal arayüz mimarisi, rol bazlı dashboard yerleşimleri, widget anatomisi ve kullanım mantığı |

---

## Ürün Hedefi, Kapsam Dışı ve Başarı Metrikleri

- **Hedef:** Apartman, site ve profesyonel yönetim firmaları için KMK uyumlu, kuruş hassasiyetli muhasebe, şeffaf aidat/borç takibi ve operasyon yönetimini herkesin kolayca kullanabileceği tek bir çerçevede sunmak.
- **Kapsam Dışı:** Çoklu para birimi/kur dönüşümü, resmi e-fatura/e-arşiv entegratörü, banka açık API (PSD2) üzerinden otomatik para transferi, bina içi donanım/IoT sayaç kontrolü.
- **Desteklenen Platform & Tarayıcı Matrisi:** iOS `15+`, Android `8.0+ (API 26+)`, Web güncel son 2 sürüm Chrome / Safari / Edge / Firefox.
- **Teknik SLO:** API p95 gecikme `< 500 ms` (okuma) / `< 1.5 s` (yazma), aylık erişilebilirlik `≥ %99,9`, gece mutabakat sapması `= 0`, ödeme bildirimi / webhook işleme süresi `< 30 s`.
- **Ürün / İş KPI'ları:** İlk yapı kurulum tamamlama oranı `≥ %70`, sakin davet kabul oranı `≥ %50`, çevrimiçi/dekontlu tahsilat dönüşüm oranı `≥ %40`, aylık aktif yönetim oranı (MAU/aktif yapı) `≥ %80`.

---

## 4 Fazlı MVP Yol Haritası

Tüm şemalar Supabase PostgreSQL üzerinde ileriye uyumlu kurulur; her faz kendi UI/feature flag bayraklarıyla kademeli açılır.

| Faz | Sürüm | Hedef | Kapsam |
|---|---|---|---|
| **Faz 1 — Çekirdek Canlı** | `v1.0a` | İlk canlıya çıkış, temel aidat & kasa yönetimi | Auth/Davet/Rol, Yapı–Bölüm–Kişi, 5 dakikalık Hızlı Kurulum, tekil İşletme Projesi, Tahakkuk & Toplu Aidat (`esit`/`arsaPayi`/`metrekare`), Gerçek Tahsilat + Ters Kayıt, **"Gider Kaydet ve Öde"** tek akışı, Dekontlu Ödeme Bildirimi, Temel Kasa/Banka Cüzdanı, Duyuru & Talep, Bölüm Ekstresi & İşletme Defteri (PDF/Excel), Temel `denetim_kayitlari`, KVKK Temel (hesap silme / dışa aktarma), WhatsApp hatırlatma paylaşım metni. |
| **Faz 1.1 — Dönem Geçişi (Yıl Sonu Öncesi)** | `v1.0a.1` | 12. ay dolmadan kilitlenmeyi önlemek | Temel `donemKapatVeArsivle` (Geçici Bütçe ve Devir-Teslim Tutanağı hariç sade dönem kapatma & yeni proje devri). |
| **Faz 2 — Otomasyon & Online Tahsilat** | `v1.0b` | Manuel iş yükünü sıfırlamak ve tahsilatı hızlandırmak | Periyodik Tahakkuk Motoru, Gece Faiz + Temerrüt (`geceFaizHesaplaCron`), `AvansBakiye`, Sanal POS (`OdemeNiyeti`, iade/chargeback, 6493 merchant/sub-merchant), Banka Ekstresi İçe Aktarma & Eşleştirme, SMS/E-posta Bildirim Kuyruğu + İYS, Gece Mutabakat Cron'u (`finansalMutabakatKontrolCron`). |
| **Faz 3 — Hukuk, Gelişmiş Düzeltme & Kurumsal** | `v1.0c` | Profesyonel denetim, icra ve dönem yönetimi | `tahsilatDuzelt` Kronolojik Replay, `faizIndirimiUygula`, `kistelyevmDuzelt`, `Dava` / İcra Dökümü, `donemKapatVeArsivle` tam sürüm (Geçici Bütçe dahil), `DevirTeslimTutanagi`, `denetci`/`temsilci`/`avukat`/`tedarikci` tam portalları, `onboardingIceAktar`. |
| **Faz 4 — Modüler Büyüme** | `v1.1+` | Büyük siteler ve SaaS yönetim firmaları | Sayaç Okuma & Tüketim Dağıtımı, Genel Kurul / Hazirun / Vekalet & Anket, Güvenlik / Kapı / Plaka & Ortak Alan Rezervasyonu, SaaS Çoklu Organizasyon (`organizasyonlar`, kota, abonelik faturalama), dışarıdan atanan `vekil` portalı. |

### Faz 1 Davranış Sözleşmesi (Faz 2–3 Kapalıyken)

- **Otomatik Faiz (`faz2OtomasyonAktif == false`):** `hizliKurulumTamamla` ile açılan yapılarda `faizOrani` UI'da varsayılan `0.0` (veya salt bilgi olarak `%5.0 — Otomatik faiz Faz 2 ile aktifleşecektir` notuyla) gösterilir; gece faiz cron'u kapalıyken sessizce faiz hesaplanıyormuş izlenimi verilmez.
- **Fazla Ödeme / Avans (`faz2OtomasyonAktif == false`):** `tahsilatOlustur` ve `odemeBildirimiOnayla` fazla ödeme (`tutarKurus > guncelBakiyeKurus`) kabul etmez; *"Fazla ödeme (Avans Havuzu) Faz 2 ile aktifleşecektir; lütfen en fazla açık bakiye kadar giriniz."* doğrulaması döner.
- **Dönem Kapanışı:** İlk 12 ay dolmadan **Faz 1.1** temel `donemKapatVeArsivle` canlıya alınır; böylece `DONEM_KAPATILMADI` kilidi kullanıcıları bloke etmez.
- **SaaS Abonelik & SMS Kontör Tahsilatı:** `v1.0` kapsamında paket yenileme ve SMS kontör yükleme işlemleri manuel havale/fatura + `sistemYoneticisi` onayıyla (`abonelikUzat` / `smsKontorYukle`) yürütülür.

---

## Temel Mimari İlkeler (Doküman Geneli)

1. **Tek Veritabanı (Supabase PostgreSQL) + Firebase (Auth / FCM / Storage):**
   - Tüm iş verileri, muhasebe defteri, yapı/bölüm/kişi/rol, talep/dava/karar/duyuru, yetki ve denetim kayıtları **Supabase PostgreSQL**'dedir.
   - **Firebase Auth** kimlik doğrulama ve `sub` (`auth_uid`) / `kisiId` JWT claim üretimi sağlar; Supabase Third-Party Auth bu JWT'yi doğrudan doğrular.
   - **Firebase Storage** yalnızca dosya objelerini (`dekont`, `PDF`, `foto`) tutar; veritabanında yalnızca object path saklanır (`15 dk` signed URL okuma anında üretilir).
   - **Firebase Cloud Messaging (FCM)** anlık push bildirimlerini taşır; bildirim kuyruğu Supabase `bildirim_kuyrugu` tablosundan yönetilir.
   - DB↔DB `outbox` yoktur; harici yan etkiler (FCM/SMS/e-posta gönderimi, geçici rapor silme) hafif `bildirim_kuyrugu` ve zamanlanmış Edge Function işçileriyle yürütülür.
2. **Tek Para Birimi (TL) ve Kuruş Hassasiyeti (`int` / `BIGINT`):**
   - Tüm parasal alanlar `double` yerine **kuruş cinsinden tamsayı** (Dart `int` / PostgreSQL `BIGINT`, `*Kurus` soneki, ör. `1.250,50 ₺` → `125050`) olarak saklanır.
   - `anaparadanDusenKurus + faizdenDusenKurus + temerrutFaizdenDusenKurus + avansaAktarilanKurus == tutarKurus` eşitliği her zaman garanti edilir.
   - `double` yalnızca **oran ve ölçümlerde** (`faizOrani`, `ekButceLimiti`, `arsaAlani`, `alanNet`, `alanBrut`, `hisseOrani`) kullanılır.
   - Dart Web ve TypeScript (Edge Functions) ortamlarında büyük ara çarpımlar zorunlu olarak **`BigInt`**, PostgreSQL'de **`NUMERIC`** ara tip ile yapılır.
3. **Yapı Eksenli İndeksleme ve Görev Dönemi Erişimi:**
   - Yapı altındaki tüm finansal ve operasyonel kayıtlar zorunlu olarak `yapi_id` ile indekslenir. Yönetici değişikliğinde eski yönetici yalnızca kendi görev dönemine (`gorev_donemleri`, `[baslangic, bitis)`) ait işlemsel kayıtları salt-okunur görüntüleyebilir.
4. **Standart Saat Dilimi (`Europe/Istanbul`):**
   - Tüm gün sınırları, cron zamanlamaları (`00:00` TRT / `21:00` UTC), `sonOdeme`, `donemAnahtari`, `gorevBaslangic`/`gorevBitis` ve `kalanGun` hesapları Türkiye saati (**`Europe/Istanbul` / UTC+3**) esas alınarak yürütülür.
   - Tüm PostgreSQL gün karşılaştırmalarında `(NOW() AT TIME ZONE 'Europe/Istanbul')::DATE` kullanılır.
   - `sonOdeme` hafta sonu veya resmi tatile denk geldiğinde takvim günü esası korunur; erteleme yapılmaz.
5. **Muhasebe Değişmezliği ve Kontrollü Düzeltme:**
   - `tahakkuklar` append-only SQL trigger ile **asla silinemez ve iptal edilemez**; hata durumunda yalnızca ters kayıt ile dengelenir.
   - `tahsilatlar` **asla silinemez**; gerçek tahsilatlarda (nakit, banka havalesi, EFT, kredi kartı, otomatik ödeme) yetkili yönetici `tahsilatDuzelt` RPC'si ile kontrollü düzeltme yapabilir (eski/yeni özet `denetim_kayitlari`na yazılır). `mahsup` tahsilatları ters kayda bağlı kalır.
6. **Atomik Yazma ve Eşzamanlılık Güvenliği:**
   - Tüm finansal ve kritik yazmalar **Supabase Edge Functions / PostgreSQL RPC (`BEGIN ... COMMIT`, `SELECT ... FOR UPDATE`)** üzerinden ve `idempotency_keys` (`PRIMARY KEY`) destekli yürütülür. İstemciden finansal tablolara doğrudan `INSERT/UPDATE/DELETE` kapalıdır.
7. **Şema Sürümleme, Türkçe Arama ve Plaka Normalizasyonu:**
   - Tüm kök tablo/modellerde `@Default(1) int schemaVersion` tutulur.
   - Türkçe arama (`arama_anahtarlari TEXT[]`, GIN indeks veya `pg_trgm`) ortak normalizasyon vektörüyle doğrulanır: `tr_TR` lowercase → karakter katlama (`ı→i, ş→s, ğ→g, ü→u, ö→o, ç→c`) → noktalama temizleme → en az `2` karakterli token.
   - Plaka normalizasyonu: trim → ASCII büyük harf → boşluk/tire temizleme (`34 ABC 123` → `34ABC123`).
8. **Herkes İçin Kolay Kullanım (Ayrı "Basit Mod" Yok):**
   - Küçük apartman veya büyük site ayrımı yapılmaksızın tüm kullanıcılar **5 dakikalık hızlı kurulum**, **akıllı varsayılanlar**, **tek akış "Gider Kaydet ve Öde"**, **sade/katlanabilir menü**, **canlı tutar önizleme** ve **WhatsApp paylaşım metni** kolaylıklarına varsayılan olarak erişir.
9. **Mobile-First ve Akışkan Arayüz:**
   - Sabit `maxHeight`, ekranı kilitleyen sabit piksel genişliği veya yatay taşma üreten katı kolon oranları kullanılmaz.

---

## Türkçe Normalizasyon Paylaşılan Test Vektörü (Dart / TS / PostgreSQL)

- `"Şişli Işık Ğ-Blok"` → `["sisli", "isik", "blok"]`
- `"Çankaya Çağdaş Öğretmen Apt. No:12"` → `["cankaya", "cagdas", "ogretmen", "apt", "no", "12"]`
- `"Üsküdar Ömerli Şubesi"` → `["uskudar", "omerli", "subesi"]`
- `"ISPARTA-Iğdır"` → `["isparta", "igdir"]`
- `"A.B.C."` → `[]` (tüm parçalar `< 2` karakter)
