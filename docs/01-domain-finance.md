# 01 — Finansal Domain ve Muhasebe Kuralları

- **Tek DB Notu:** Tüm denormalize özetler (`yapilar.gecikmis_alacak_kurus`, `bolumler.gecikmis_bakiye_kurus` vb.) aynı PostgreSQL transaction içinde veya indeksli SQL `VIEW` ile güncellenir; ayrı DB↔DB outbox yoktur.
- **Faz 1 Davranış Notu:** `faz2OtomasyonAktif == false` iken `geceFaizHesaplaCron` ve `AvansBakiye` kapalıdır; tahsilatta `tutarKurus > guncelBakiyeKurus` girişi `"Fazla ödeme (Avans Havuzu) Faz 2 ile aktifleşecektir; lütfen en fazla açık bakiye kadar giriniz."` uyarısıyla engellenir ve `faizOrani` otomatik faiz işletilmeyeceği notuyla gösterilir.
- **Temerrüt Faizi Üst Sınırı:** Hem `faizOrani` hem `yasalTemerrutFaizOrani` için `0.0–20.0%` (`CHECK <= 20.0`) sınırı geçerlidir.

---

## 1. Tahakkuk (`tahakkuklar`)

Her finansal hareket bir tahakkuka bağlıdır. İki taraflıdır: **Kaynak** (alacaklandırılan, paranın çıktığı taraf) ve **Hedef** (borçlandırılan, paranın girdiği taraf). Varsayılan olarak ilgili aktörün `genel_${yapiId}_${aktorId}` cüzdanında takip edilir.

- **Değişmezlik & Ters Kayıt:** Silinemez, iptal edilemez, tutar/taraf değiştirilemez.
  1. Gerçek tahsilatı (`nakit`, `bankaHavale`, `eft`, `krediKarti`, `otomatikOdeme`) olan tahakkuka doğrudan ters kayıt **reddedilir**; önce `tahsilatDuzelt` / iade ile kapatılır. *(Tek istisna: ay ortası devirde `kistelyevmDuzelt`.)*
  2. Gerçek tahsilatı olmayan hatalı tahakkuk için `iliskiliTahakkukId` bağlı, kaynak ve hedefi yer değiştirmiş **ters kayıt (`tersKayitMi: true`)** üretilir.
  3. Aynı transaction içinde birikmiş gecikme/temerrüt faizi `faiz_indirimleri` (`neden: 'tersKayit'`) ile sıfırlanır; orijinal ve ters kayıt yalnızca anapara üzerinden **`TahsilatYontemi.mahsup`** ile kapatılır (`guncelBakiyeKurus = 0`, `guncelAnaparaKurus = 0`, `aktifMi = false`, `tersKayitlaKapatildiMi = true`).
- **Tarihsel Ad Snapshot:** `kaynakAdi` ve `hedefAdi` işlem anındaki resmi adın kopyasıdır; kişi/yapı adı sonradan değişse bile güncellenmez.
- **Gelir/Gider Algısı:** Kaynak açısından gider, hedef açısından gelirdir.
- **Temel Değişmezler:**
  - `guncelBakiyeKurus == guncelAnaparaKurus + (faiz?.guncelBakiyeKurus ?? 0) + (faiz?.guncelTemerrutBakiyeKurus ?? 0)`
  - `(guncelBakiyeKurus == 0) == (!aktifMi)`

```dart
enum TarafTuru { topluYapi, anaYapi, blok, bolum, kisi }
enum SorumlulukTipi { malik, kiraci, yapi }

@freezed
class Tahakkuk with _$Tahakkuk {
  @Assert('tutarKurus > 0', 'Tahakkuk tutarı pozitif olmalıdır')
  const factory Tahakkuk({
    @Default(1) int schemaVersion,
    required String id,
    required String yapiId,
    String? karsiYapiId, // icTahakkukMi == true ise karşı yapı id'si
    String? bolumId,
    required String kaynakId,
    required TarafTuru kaynakTuru,
    required String kaynakAdi,
    required String hedefId,
    required TarafTuru hedefTuru,
    required String hedefAdi,
    String? sorumluKisiId,
    SorumlulukTipi? sorumlulukTipi,
    required int tutarKurus,
    @Default(FonTuru.isletme) FonTuru fonTuru,
    required String kategori,
    required String kategoriKodu,
    String? altButceId,
    String? karsiAltButceId,
    DagitimModeli? dagitimModeli,
    required String aciklama,
    String? sablonId,
    String? kararId,
    String? donemAnahtari, // Örn: "2026-12"
    @Default(0) int kistelyevmSiraNo,
    @Default(5.0) double faizOrani, // 0..20 %
    @OptionalTimestampConverter() DateTime? yasalTakipBaslangicTarihi,
    @OptionalTimestampConverter() DateTime? yasalTakipBitisTarihi,
    double? yasalTemerrutFaizOrani, // 0..20 %
    String? davaId,
    @TimestampConverter() required DateTime zamani, // Normalde max 45 gün geçmiş
    @OptionalTimestampConverter() DateTime? sonOdeme,
    String? topluIslemId,
    String? yoneticiId,
    @Default([]) List<String> aramaAnahtarlari,
    required int guncelAnaparaKurus,
    required int guncelBakiyeKurus,
    Faiz? faiz,
    @Default(false) bool gecikmeyeDustuMu,
    @Default(false) bool icTahakkukMi,
    @Default(false) bool butceDisiMi,
    @Default(false) bool tersKayitMi,
    @Default(false) bool tersKayitlaKapatildiMi,
    @Default(false) bool kistelyevmDuzeltmeMi,
    @Default(false) bool acilisDevriMi,
    String? iliskiliTahakkukId,
    required String olusturanKullaniciId,
    @TimestampConverter() required DateTime olusturulmaTarihi,
    @Default(true) bool aktifMi,
  }) = _Tahakkuk;
}
```

### Ters Kaydın `AltButce` ve `Istatistikler` Etkisi
- `acilisDevriMi == true` ise `alt_butceler` düşülmez.
- **Aktif dönem** tahakkuku ise `alt_butceler.tahakkuk_eden_kurus` ve `butceler.istatistikler` negatif artışla (`-tutarKurus`, `-1`) düşülür (`icTahakkukMi == true` ise `karsiYapiId` / `karsiAltButceId` de aynı transaction'da güncellenir).
- **Arşivlenmiş (eski) dönem** tahakkuku ise aktif dönem `alt_butceler` bozulmaz; etki `istatistikler.gecmisDonemDuzeltmeGelirKurus` / `gecmisDonemDuzeltmeGiderKurus` alanına negatif tamsayı olarak işlenir.
- `TahsilatYontemi.mahsup` gerçek tahsilat sayılmaz; `gerceklesen*` sayaçlarını artırmaz.

---

## 2. Faiz ve Temerrüt (`faiz_indirimleri`)

- **Tür:** Basit faiz (faize faiz yürütülmez; daima `guncelAnaparaKurus` üzerinden).
- **Varsayılan:** KMK aylık `%5.0` (yıllık `%60`), **1 ay = 30 gün**. Tüm gün farkları `Europe/Istanbul` **`DATE`** değerleriyle `gunFarkiIstanbul(bitis, baslangic)` olarak sunucu saatinde hesaplanır.
- **Kümülatif `HALF_UP` Formül (`oranBps = (aylikOran * 100).round()`, `300000 = 100 * 100 * 30`):**
  - `hedefToplamFaizKurus = dondurulanGecikmeFaizKurus + ((guncelAnaparaKurus * oranBps * gunSayisiSonDegisimden) + 150000) ~/ 300000`
  - `eklenecekFaizKurus = max(0, hedefToplamFaizKurus - faiz.tutarKurus)`
  - `gunSayisiSonDegisimden = max(0, gunFarkiIstanbul(bugun, max(sonOdeme, sonAnaparaDegisimTarihi)))`
  - PostgreSQL'de `NUMERIC` ara tip (`FLOOR(...)::BIGINT`), Dart Web/TS'de `BigInt` zorunludur.
- **Kısmi Tahsilat:** Önce `tahsilatGunu`'ne kadar biriken eksik faiz hesaplanır; **yalnızca `anaparadanDusenKurus > 0`** ise biriken faiz `dondurulanGecikmeFaizKurus` (ve varsa `dondurulanTemerrutFaizKurus`) içine dondurulur ve `sonAnaparaDegisimTarihi = max(sonOdeme, tahsilatGunu)` yapılır.
- **Yasal Takip / Temerrüt (Paralel İşleyiş):** `yasalTakipBaslangicTarihi` doluysa normal gecikme faizi durmaz; temerrüt faizi ayrı sütunlarda paralel işler:
  - `temerrutGunSayisiSonDegisimden = max(0, gunFarkiIstanbul(min(bugun, yasalTakipBitisTarihi ?? bugun), max(yasalTakipBaslangicTarihi, sonAnaparaDegisimTarihi)))`
- **Vade Geçişi & İdempotency:** Gece `00:00 TRT` (`21:00 UTC`) `geceFaizHesaplaCron` `faiz.zamani` gün kontrolüyle çift hesaplamayı önler; `faizOrani == 0` veya `otomatikFaizUygulansinMi == false` olsa bile vadesi geçen aktif tahakkukları `gecikmeyeDustuMu = true` işaretleyip `istatistikler.gecikmis*` sayaçlarına tek kez işler.
- **Açılış Devri:** `acilisDevriOlustur` ile `devirFaizKurus > 0` girildiğinde `faiz.tutarKurus = dondurulanGecikmeFaizKurus = faiz.guncelBakiyeKurus = devirFaizKurus`, `sonAnaparaDegisimTarihi = zamani = devirTarihi`.
- **Faiz Affı / Sulh (`faizIndirimiUygula`):** `kararId` **opsiyoneldir (teşvik edilir; girilmezse yumuşak uyarı + onay kutusu ile ilerlenir ve `denetim_kayitlari.yeni_ozet.kararDurumu = 'onaysiz'` yazılır)** (Faz 3). Append-only `faiz_indirimleri` tablosuna yazılır; `tip`: `sabitTutar | yuzde | tamaminiSilVeDurdur`. `tamaminiSilVeDurdur` seçilirse `faizDurdurulduMu = true` olur. Kronolojik `replay` sırasında `min(silinenTutar, oAnkiKalanFaiz)` ile kırpılır.

**Tahsilat Öncelik Sırası:**
1. Aynı `davaId` bağlı `icra_masrafi` tahakkukları (`olusturulmaTarihi ASC`, ayrı `Tahsilat` satırı, aynı `odemeGrupId`).
2. `faiz.guncelTemerrutBakiyeKurus`
3. `faiz.guncelBakiyeKurus` (gecikme faizi)
4. `tahakkuk.guncelAnaparaKurus` → artan tutar `AvansBakiye` havuzuna.

---

## 3. Tahsilat (`tahsilatlar`) ve Tek Akış "Gider Kaydet ve Öde"

- **Silme Yasağı & Kontrollü Düzeltme:** `tahsilatlar` asla silinemez. Gerçek tahsilatlarda `tahsilatDuzelt` RPC'si ile tutar/tarih/cüzdan/açıklama farkları aynı PostgreSQL transaction içinde net fark olarak işlenir; **yalnızca `aciklama` veya `dekontPath` düzeltiliyorsa kronolojik `replay` tetiklenmeden anında kaydedilir.** `odemeGrupId` paylaşanlarda varsayılan `grup` yeniden dağıtımı yapılır; `replay` `> 50` olayda `REPLAY_LIMIT_ASILDI` (`409`) ile geri alınıp `mutabakat_uyarilari`na inceleme kaydı düşülür. `mahsup` tahsilatları yalnızca ters kayıtla dengelenir.
- **`odeyenKisiId`:** Farklı bir kişi ödeme yaptığında (ör. `malikKiraciBorcuOde` ile kiracı borcunu ödeyen `malik`) `odeyen_kisi_id` doldurulur; böylece ödeyen kişi kendi makbuz/tahsilatını RLS üzerinden okuyabilir.
- **Evrensel Kolaylık — "Gider Kaydet ve Öde":** Kullanıcı tek formdan fatura/gider girip *"Hemen Ödendi"* seçtiğinde backend tek ACID transaction içinde hem `Tahakkuk` hem gerçek `Tahsilat` satırını ayrı ayrı üretir (defter bütünlüğü bozulmaz).
- **Cüzdan & Fon Uyumu:**
  - Gelir tahsilatında `hedefCuzdan.fonTuru == tahakkuk.fonTuru`; gider tahsilatında `kaynakCuzdan.fonTuru == tahakkuk.fonTuru`; yapı/blok arası veya `mahsup`ta her iki taraf cüzdanı da eşleşmelidir.
  - Kasa–banka virmanı ve kredi kartı borç ödemeleri `cuzdanTransferOlustur` (`cuzdan_transferleri`) ile yapılır; bütçe/işletme defterini şişirmez.
  - Farklı `FonTuru` arası transfer (`fonTransferiOlustur`): `kararId` opsiyoneldir (teşvik edilir; girilmezse yumuşak uyarı + `'onaysiz'` audit iziyle ilerlenir).
- **`MahsupTipi`:** `tersKayit`, `avansMahsup`, `karsilikliMahsup` *(`karsilikliMahsup` v1.0 aktif kapsamı dışıdır; Faz 4 / backlog için saklıdır).*
- **`CuzdanTip.kredi`:** Varsayılan UI listelerinde gizlidir; gerekirse `banka`/`borc` altında etiket olarak yönetilir.
- **`bulunduguKatMin` / `bulunduguKatMax`:** MVP/Faz 1 düşük önceliklidir; yalnızca *"Gelişmiş"* altında gösterilir.

```dart
enum TahsilatYontemi { nakit, bankaHavale, eft, krediKarti, otomatikOdeme, mahsup }
enum MahsupTipi { tersKayit, avansMahsup, karsilikliMahsup }
```

---

## 4. Toplu Borçlandırma, Largest Remainder & Periyodik Şablon

### Largest Remainder (En Büyük Kalan) Kuruş Dağıtımı
1. Ağırlıklar (`w[i]`, `W = sum(w)`): `esit → 1`, `arsaPayi → bolum.arsaPayi / (bolum.arsaPayda ?? yapi.arsaPayda ?? yapiOrtakArsaPayda)`, `metrekare → (alanBrut ?? alanNet) * 100`, `bulunduguKatMin / Max → pozitif normalize kat sırası`.
2. `tamPayKurus[i] = (T * w[i]) ~/ W`, `kalanPay[i] = (T * w[i]) % W` (Dart/TS `BigInt`, SQL `NUMERIC`).
3. `farkKurus = T - sum(tamPayKurus)` kadar en büyük `kalanPay[i]`'ye `+1` kuruş eklenir (eşitlikte `bolumNumarasi` küçükten büyüğe).
4. `sum(payKurus) == toplamTutarKurus` her zaman kuruşuna kadar eşittir.

### Toplu Geri Alma & Ölçek
- `topluTersKayitOlustur` aynı `topluIslemId` altındaki kayıtları ters kayıt + `mahsup` ile kapatır (`LIMIT 500` chunk, chunk sonunda tek SQL özet `UPDATE`).

### Periyodik Tahakkuk Motoru (`periyodik_tahakkuk_sablonlari`, Faz 2)
- Takvim bazlı (`aylik`, `ucAylik`, `altiAylik`, `yillik`), `baslangicDonemi` ve opsiyonel `bitisDonemi` (`>= baslangicDonemi`), `tetiklemeGunu` (`1–31`, ay sonu aşılırsa ayın son günü).
- Üst kilit: `periyodik_uretim_log (sablon_id, donem_anahtari)`. Satır bazlı kilit: `UNIQUE NULLS NOT DISTINCT (sablon_id, donem_anahtari, bolum_id, sorumluluk_tipi, sorumlu_kisi_id, kistelyevm_sira_no) WHERE sablon_id IS NOT NULL AND ters_kayit_mi = false AND ters_kayitla_kapatildi_mi = false`.
- Boş bölümde `kiraci` şablonu otomatik `malik` sorumluluğuna düşer.
- **Ay Ortası Kıstelyevm (`kistelyevmDuzelt`, Faz 3):** Sabit `1 ay = 30 gün`: `eskiGun = min(30, max(0, devirGunu - 1))`, `yeniGun = max(0, 30 - eskiGun)`. Hiç ödenmemişse ters kayıt + `mahsup` ve yeni kıstelyevm satırları; kısmen/tamamen ödenmişse yalnızca `yeniSakinPayiKurus` kadar `kistelyevmDuzeltmeMi: true` azaltıcı ters kayıt + `mahsup`, fazla anapara eski sakinin `AvansBakiye` havuzuna aktarılır.

---

## 5. Avans Havuzu, Banka Ekstresi, Dekontlu Bildirim & Sanal POS

- **Fazla Ödeme / Avans Havuzu (`avans_bakiyeleri`, `avans_hareketleri`, Faz 2):** `UNIQUE (yapi_id, aktor_id, fon_turu)`. Farklı fonlar arası otomatik mahsup yapılmaz. Nakit/havale iade `avansIadeEt` (`kategoriKodu: 'avans_iadesi'`, `butceDisiMi: true`) ile yapılır. `malikKiraciBorcuOde` fazla ödemesi, açıkça *"Kiracı avansına aktar"* seçilmedikçe ödeyen `malik`'in avans havuzuna yazılır.
- **Banka Ekstresi (`banka_hareketleri`, `banka_ekstre_sablonlari`, Faz 2):** CSV/XLSX (`max 10 MB / 5.000 satır`, `UTF-8`/`Windows-1254`, Formula Injection nötralizasyonu). Tekilleştirme hash'i: referans no varsa `SHA-256(cuzdanId + saglayiciReferansNo)`, yoksa fallback `cuzdanId + islemTarihi + tutarKurus + normalize(aciklama) + (gonderenIban ?? '') + gunIciSiraNo`. **Önemli:** Fallback'te `gunIciSiraNo` DB'deki sayıya göre değil **yalnızca yüklenen dosya içi grup sırasına (`1..K`)** göre hesaplanır.
- **Dekontlu Ödeme Bildirimi (`odeme_bildirimleri`, Faz 1):** Sakin yalnızca **tutar + dekont fotoğrafı** yükler; `hedefCuzdanId` ve `tahakkukIdleri` seçimi istemciden istenmez, backend aktif varsayılan banka cüzdanını ve en eski vade (`sonOdeme ASC`) borç dağılımını otomatik belirler. Yönetici onayında atomik `tahsilatOlustur` çalışır. `dekontPath` yalnızca Firebase Storage object path'idir (`15 dk` signed URL okuma anında üretilir).
- **Online Ödeme / Sanal POS (`odeme_niyetleri`, `odeme_iade_hareketleri`, `yapi_pos_yapilandirmalari`, Faz 2):**
  - **6493 Uyumu:** Her yapı kendi `merchant` veya lisanslı `sub-merchant` hesabıyla tahsilat alır; tek SaaS havuz hesabı kullanılmaz.
  - **Webhook Tutar Doğrulaması:** `beklenenCekimKurus = tutarKurus + (komisyonYapidanKesilsinMi ? 0 : komisyonKurus) + vadeFarkiKurus`. Birebir eşleşmezse `422 TUTAR_UYUSMAZLIGI`.
  - **Çift Ödeme Engeli:** `sanalPosOdemeBaslat` `ORDER BY id` sırasıyla `FOR UPDATE` kilitler; son `15 dk` içinde `baslatildi`/`isleniyor` varsa `409 AKTIF_ODEME_VAR`.
  - **Komisyon:** `komisyonYapidanKesilsinMi == true` ise `kategoriKodu: 'sanal_pos_komisyonu'` gider tahakkuku + gider tahsilatı yazılır (`BUTCE_LIMITI_ASILDI` muaf).
  - **İade / Chargeback:** Kalıcı `odeme_iade_hareketleri (UNIQUE (odeme_niyet_id, saglayici_iade_id))` ile idempotent; tüketilmiş avans farkı `kategoriKodu: 'iade_borcu'` (`butceDisiMi: true`) olarak açılır.

---

## 6. Alt Bütçe, İşletme Projesi, Bütçe, İstatistikler & Cüzdan

- **`AltButce`:** `miktarKurus` (hedef) ve `tahakkukEdenKurus` (hem gelir hem giderde tahakkuk ettikçe artan). `kalanKurus = miktarKurus - tahakkukEdenKurus`.
- **Rezerve `kategoriKodu` Sözlüğü:** `icra_masrafi`, `avans_iadesi`, `iade_borcu`, `sanal_pos_komisyonu`.
- **Fon Kısıtı:** `yedekAkce`, `demirbas`, `kidemTazminati` tutarları rutin `isletme` giderlerinde harcanamaz (ilgili fon cüzdanıyla eşleşir; `kararId` teşvik edilir, girilmezse yumuşak uyarı + `'onaysiz'` audit iziyle ilerlenir).
- **Ek Bütçe Limiti (`ekButceLimiti`):** Aşımda `kararId` yoksa yumuşak uyarı + onay kutusuyla ilerlenir (`denetim_kayitlari.yeni_ozet.kararDurumu = 'onaysiz'`); hiçbir bütçe/fon/faiz affı işleminde `kararId` yokluğu sert engel oluşturmaz.
- **`IsletmeProjesi` & Dönem Kapanışı (`donemKapatVeArsivle`, Faz 3):** `donemBitisi`ne `30/7/1` gün kala hatırlatma. Kapatılmadan yeni dönem tarihli işlemler `DONEM_KAPATILMADI` (`409`) ile engellenir; geçmişe dönük işlemler serbesttir. Yıl başında genel kurul yapılmadıysa `geciciMi: true` geçici bütçe açılabilir. Kesin transaction sırası: `1) butceler → eski_butceler` → `2) eski isletme_projeleri.aktif_mi = false` → `3) yeni proje aktif_mi = true` → `4) yeni butceler`.
- **`Cuzdan`:** `genel_${yapiId}_${aktorId}`, `nakit`, `banka`, `kredi`, `krediKarti`. `CuzdanTuru`: `varlik` (giren +, çıkan -), `borc` (harcama +, ödeme -; mutlak borç).

---

## 7. Gece Finansal Mutabakat (`mutabakat_uyarilari`, Faz 2)

`finansalMutabakatKontrolCron` her gece `00:45 TRT` (`45 21 * * *` UTC) şu 5 değişmezi salt-okunur doğrular:
1. **Tahakkuk Bütünlüğü:** `tutar + faiz_tutar - faiz_silinen + temerrut_tutar - temerrut_silinen - sum(dusenler) == guncel_bakiye` ve `guncel_bakiye == guncel_anapara + faiz_kalan + temerrut_kalan`.
2. **Tahsilat Dağılımı:** `anaparadan + faizden + temerrutten + avansa == tutar`.
3. **Cüzdan Bakiyesi:** Gerçek cüzdanlarda (`varlik` ve `borc`) açılış + gerçek tahsilatlar + `cuzdan_transferleri` == `guncel_bakiye_kurus`; `genel_*` cüzdanlarında yalnızca `karsilikliMahsup`.
4. **Avans Havuzu:** `sum(avans_hareketleri.tutar_kurus) == avans_bakiyeleri.bakiye_kurus`.
5. **Bütçe Özeti:** Aktif dönem `acilis_devri_mi = false AND butce_disi_mi = false` tahakkuk toplamı == `alt_butceler.tahakkuk_eden_kurus` == `butceler.istatistikler.tahakkuk_eden_*`.

---

## 8. Standart Yasal Çıktılar (PDF / Excel)

Tüm çıktılarda yapı resmi adı, vergi no/adres, üretim tarihi (`Europe/Istanbul`), sayfa no (`X / Y`), imza bloğu ve doğrulama kodu/QR alanı bulunur:
- **KMK Uyumlu İşletme Defteri** (Faz 1)
- **Kat Maliki / Bölüm Hesap Ekstresi** (Faz 1)
- **Dönem Gelir-Gider Özeti** (Faz 1/3)
- **İcra / Ödeme Emri Dökümü** (Faz 3)
- **Devir-Teslim Tutanağı** (Faz 3)

<!-- LOSSLESS_REFERENCE_START -->

---

> **Kayıpsız Tam Spesifikasyon ve Dart `@freezed` / `enum` Modelleri:** Aşağıdaki bölümler orijinal şartnameden hiçbir alan, `@Assert`, formül veya iş kuralı kaybedilmeden aktarılmıştır. *(Tek veritabanı notu: Eski metindeki DB↔DB `outbox` / `Supabase PostgreSQL` referansları yeni mimaride tek Supabase PostgreSQL ACID transaction olarak çalışır.)*

## Tam Referans — Finansal Temel ve Yan Unsurlar (Tüm Dart Modelleri & Kurallar)

### TAHAKKUK

Finansal işlemlerin temeli tahakkuktur. Her finansal hareket bir tahakkuka bağlı olmak zorundadır. Tahakkuk her zaman iki taraflıdır: **Kaynak** ve **Hedef**. Kaynak, paranın çıktığı/çıkacağı tarafı (klasik muhasebede alacaklandırılan), hedef ise paranın girdiği/gireceği tarafı (borçlandırılan) ifade eder. Kaynak ve hedef her zaman bir yapı, bölüm veya kişi olmak zorundadır.

Tahakkuk henüz gerçekleşmemiş ama gerçekleşmesi kesin bir finansal işlemi ifade ettiği için henüz hesap cüzdanı kullanılmaz; tarafların kendi `id` değerleri kullanılır ve tüm tahakkuklar varsayılan olarak ilgili aktörün **`genel`** cüzdanında takip edilir. Düzeltme ve ters kayıt işlemlerinde orijinal kaydın **kaynak ve hedefi yer değiştirilerek** denge sağlanır; aynı aktör yalnızca teknik iç dengeleme/düzeltme açıklamasında kullanılabilir.

**Değişmezlik ve Ters Kayıt Kapatma Esası:** Tahakkuklar oluşturulduktan sonra **silinemez, iptal edilemez ve tutar/taraf bilgileri değiştirilemez**. Bir hata yapılmışsa:
1. Orijinal tahakkuk üzerinde gerçek tahsilat (`nakit`, `bankaHavale`, `eft`, `krediKarti`, `otomatikOdeme`) varsa doğrudan ters kayıt **reddedilir**; önce ilgili gerçek tahsilatların `tahsilatDuzelt` / iade akışıyla kapatılması gerekir. *(Tek kontrollü istisna: ay ortası satış/kiracı devrinde **`kistelyevmDuzelt`** RPC'si, kısmi ödenmiş tahakkukta orijinal kayda dokunmadan yalnızca devreden **`yeniSakinPayiKurus`** kadar `kistelyevmDuzeltmeMi: true` işaretli azaltıcı ters kayıt + `mahsup` üretir.)*
2. Gerçek tahsilatı bulunmayan hatalı tahakkuk için `iliskiliTahakkukId` ile bağlanan, **kaynak ve hedefi yer değiştirilmiş** bir **ters kayıt (`tersKayitMi: true`)** oluşturulur.
3. Orijinal tahakkukun açık bakiyesinin sonsuza dek `Gecikmiş Gelirler` listesinde görünmemesi ve faiz işlemeye devam etmemesi için aynı **Supabase PostgreSQL transaction** içinde önce varsa birikmiş gecikme/temerrüt faizi `silinenGecikmeFaizKurus` / `silinenTemerrutFaizKurus` (nedeni: `ters_kayit`) ile sıfırlanır; ardından orijinal ve ters tahakkuk yalnızca **anapara üzerinden eşit tutarla** **`TahsilatYontemi.mahsup`** ile kapatılır. Böylece her iki tahakkukun `guncelBakiyeKurus` ve `guncelAnaparaKurus` değerleri `0` olur, `genel_*` cüzdanında hayali faiz farkı kalmaz, `aktifMi` backend tarafından `false` yapılır ve gece faiz cron-job’u bu kayıtları atlar.

*(Tarihsel ad snapshot kuralı: `Tahakkuk.kaynakAdi` ve `hedefAdi` işlem anındaki resmi adın tarihsel kopyasıdır; kişi/yapı adı sonradan değişse bile geçmiş tahakkuklarda değiştirilmez.)*

Tahakkuklar Supabase **`tahakkuklar`** tablosunda tutulur:

```dart
enum TarafTuru { topluYapi, anaYapi, blok, bolum, kisi }

enum SorumlulukTipi { malik, kiraci, yapi }

@freezed
class Tahakkuk with _$Tahakkuk {
  @Assert('tutarKurus > 0', 'Tahakkuk tutarı pozitif olmalıdır')
  const factory Tahakkuk({
    @Default(1) int schemaVersion,
    required String id, // Doğan her finansal işlemin takip edildiği yegane anahtar
    required String yapiId, // Zorunlu yapı ekseni (sorgu, indeks ve Supabase RLS anahtarı)
    String? karsiYapiId, // icTahakkukMi == true ise karşı yapının id'si (çift perspektif bütçe/istatistik senkronu için)
    String? bolumId, // Bölüm bazlı tahakkuksa ilgili bölüm id'si
    required String kaynakId, // Çıkış işleminin tarafının id (Alacaklandırılan)
    required TarafTuru kaynakTuru, // Kaynağın türü
    required String kaynakAdi, // topluYapi/anaYapi: kendi adı (Örn: Reyhan Sitesi). blok: üst yapı + kendi adı (Örn: Reyhan Sitesi C-Blok). bolum: üst yapı + varsa blok + bölüm no (Örn: Reyhan Sitesi C-Blok No:9). kisi: kisi.adi (Örn: Yılmaz Yolcu)
    required String hedefId, // Giriş işleminin tarafının id (Borçlandırılan)
    required TarafTuru hedefTuru, // Hedefin türü
    required String hedefAdi, // Hedefin görünen adı (kaynakAdi kuralıyla aynı)
    String? sorumluKisiId, // Bölüm satış/kiracı devri durumunda bu borçtan fiilen sorumlu kişi id'si
    SorumlulukTipi? sorumlulukTipi, // Borcun malik, kiracı veya yapı sorumluluğunda olduğunu belirtir
    required int tutarKurus, // Her zaman pozitif yazılır (TL kuruş cinsinden). Taraflarda gider veya gelir olarak algılanır.
    @Default(FonTuru.isletme) FonTuru fonTuru, // İşletme bütçesi veya yedek akçe/demirbaş/kıdem fonu ayrımı
    required String kategori, // Görünen kategorik etiket (Örn: "Aidat", "Elektrik")
    required String kategoriKodu, // Normalize anahtar (Örn: "aidat", "elektrik" — AltButce birleştirmesi ve filtreleme için)
    String? altButceId, // Eşleşen AltButce kaydının tekil id'si (yapiId perspektifi; aynı kategoride farklı dagitimModeli çakışmasını önler)
    String? karsiAltButceId, // icTahakkukMi == true ise karşı yapının AltButce id'si (ters kayıtta çift taraflı düşüm için)
    DagitimModeli? dagitimModeli, // Toplu veya alt bütçeye bağlı tahakkukta kullanılan dağıtım modeli
    required String aciklama, // Finansal işlemin kısa tanımı
    String? sablonId, // Periyodik tahakkuk şablonundan üretildiyse şablon id'si
    String? kararId, // Fon harcamalarında (yedekAkce, demirbas, kidemTazminati) veya özel kararlarda dayanak karar id'si
    String? donemAnahtari, // Örn: "2026-12" (çift üretim engelleme: UNIQUE NULLS NOT DISTINCT (sablon_id, donem_anahtari, bolum_id, sorumluluk_tipi, sorumlu_kisi_id, kistelyevm_sira_no) WHERE sablon_id IS NOT NULL AND ters_kayit_mi = false AND ters_kayitla_kapatildi_mi = false)
    @Default(0) int kistelyevmSiraNo, // Aynı dönem içinde birden fazla devir/kıstelyevm tahakkuku üretilirse artan sıra numarası (0: tam ay / ilk kayıt)
    @Default(5.0) double faizOrani, // Gecikme aylık basit faiz oranı (%). Varsayılan olarak ilgili yapının butce.faizOrani değeri esas alınır; yönetim planına göre farklı oran girilebilir.
    @OptionalTimestampConverter() DateTime? yasalTakipBaslangicTarihi, // Yasal takip başlatılmışsa başlangıç tarihi
    @OptionalTimestampConverter() DateTime? yasalTakipBitisTarihi, // Dava sonuçlanma/feragat/ret/sulh halinde temerrüt faizini durduran bitiş tarihi
    double? yasalTemerrutFaizOrani, // Yasal takip tarih aralığında uygulanacak aylık temerrüt faiz oranı (%)
    String? davaId, // Yasal takip başlatıldıysa bağlı dava id'si
    @TimestampConverter() required DateTime zamani, // Tahakkukun oluşma zamanı (45 güne kadar geçmiş, bütçe dönemi içinde ileri tarihli olabilir; yeni yıl başında onaylı proje yoksa geçici bütçe parametreleriyle girişe izin verilir)
    @OptionalTimestampConverter() DateTime? sonOdeme, // Varsayılan: zamani + butce.sonOdemeMusadesi (gün). SQL CHECK (son_odeme IS NULL OR son_odeme >= zamani::date) ile korunur.
    String? topluIslemId, // Toplu borçlandırmanın bir parçasıysa aynı id ile bağlanır
    String? yoneticiId, // Denetim/tarihsel bilgi: tahakkuku oluşturan dönem yöneticisi (yetki ekseni yapiId'dir)
    @Default([]) List<String> aramaAnahtarlari, // Normalize edilmiş arama tokenları
    required int guncelAnaparaKurus, // Başlangıçta tutarKurus ile aynı olur. Tahsilatta önce faizden sonra anaparadan düşülür. Asla artmaz.
    required int guncelBakiyeKurus, // Başlangıçta tutarKurus ile aynı olur. Faizle artar, tahsilatla düşer. Kalan toplam tutarı gösterir.
    Faiz? faiz, // Birikimli gecikme / temerrüt faizi (null ise faiz tahakkuk etmemiş)
    @Default(false) bool gecikmeyeDustuMu, // Vade geçişi Istatistikler.gecikmis* sayaçlarına işlendiğinde true (faizOrani == 0 olsa bile gece cron çift sayımını önler)
    @Default(false) bool icTahakkukMi, // topluYapi ↔ blok arası iç tahakkuksa true (konsolide raporlarda çift sayımı önlemek için hariç tutulur; her iki yapının kendi Butce.istatistikler perspektifine yansıtılır. Karşı yapıda aktif IsletmeProjesi/AltButce yoksa butceDisiMi: true ile geçici izlenir, işlem bloke edilmez.)
    @Default(false) bool butceDisiMi, // avans_iadesi, iade_borcu veya karşı projesi olmayan icTahakkukMi gibi bütçe dışı dengeleme kalemlerinde true (AltButce.tahakkukEdenKurus tutarını şişirmez; bütçe dışı raporda ayrı gösterilir; sonradan IsletmeProjesi açılsa bile geçmiş butceDisiMi kayıtları geriye dönük alt_butceler'e taşınmaz)
    @Default(false) bool tersKayitMi, // Hatalı bir tahakkuku dengelemek için üretilmiş ters kayıtsa true
    @Default(false) bool tersKayitlaKapatildiMi, // Orijinal tahakkuk bir ters kayıtla kapatıldıysa true (UNIQUE periyodik indeksin yalnızca ters kayıtla kapatılmış kayıtları dışlamasını sağlar; ödenip aktifMi=false olan kayıtlar indekste kalır)
    @Default(false) bool kistelyevmDuzeltmeMi, // Kısmi ödenmiş tahakkukta devreden yeniSakinPayiKurus için üretilen kontrollü azaltıcı ters kayıt istisnası
    @Default(false) bool acilisDevriMi, // Sisteme geçişte girilen devir borcuysa true (45 gün kısıtından muaftır; AltButce.tahakkukEdenKurus ve Istatistikler.tahakkukEden* sayaçlarını artırmaz, tahsilatı devirTahsilat*Kurus alanına işlenir, vadesi geçmişse gecikmis* sayaçlarına dahil edilir)
    String? iliskiliTahakkukId, // tersKayitMi true ise düzelttiği orijinal tahakkukun id'si
    required String olusturanKullaniciId, // İşlemi oluşturan kullanıcı id (append-only audit)
    @TimestampConverter() required DateTime olusturulmaTarihi, // Sunucu zaman damgası (değiştirilemez; görev dönemi erişim filtrelemesinde kullanılır. Yeni yönetici geçmiş tarihli `zamani` ile kayıt girse bile bu alan esas alındığından eski yönetici döneminde görünmez.)
    @Default(true) bool aktifMi, // guncelAnaparaKurus == 0 && guncelBakiyeKurus == 0 olduğunda backend tarafından false yapılır
  }) = _Tahakkuk;

  factory Tahakkuk.fromJson(Map<String, dynamic> json) => _$TahakkukFromJson(json);
}
```

**Borçlu Değişikliği ve Kıstelyevm (Satış / Kiracı Devri):** Bölüm satıldığında veya kiracı giriş-çıkışı olduğunda mevcut açık tahakkukların borçluluğu `sorumluKisiId` ve `sorumlulukTipi` alanlarıyla korunur; geçmiş dönem borçları yeni sakine otomatik aktarılmaz. Ay ortası devirlerde periyodik aidat, aktif gün sayısına göre gün bazlı bölünerek (kıstelyevm, kalan kuruş farkı Largest Remainder kuralıyla) ayrıştırılabilir.

Tahakkuk taraflar arasında gelir-gider olarak farklı algılanır: **Kaynak açısından gider, hedef açısından gelirdir.** İstatistiklerde ve UI gösteriminde bu kural uygulanır. `tutarKurus`, `guncelAnaparaKurus`, `guncelBakiyeKurus` ve `faiz` alanlarının tamamı **TL kuruş** cinsinden tutulur. Her zaman **`guncelBakiyeKurus == guncelAnaparaKurus + (faiz?.guncelBakiyeKurus ?? 0) + (faiz?.guncelTemerrutBakiyeKurus ?? 0)`** değişmezi korunur. `guncelAnaparaKurus == 0` ve `guncelBakiyeKurus == 0` olan tahakkuklar pasif (`aktifMi: false`) sayılır.

**Ters Kaydın `AltButce` ve `Istatistikler` Etkisi:** Orijinal tahakkuk silinmez; ters kayıt (`tersKayitMi: true`) oluşturulduğu aynı **Supabase PostgreSQL transaction** içinde:
- `acilisDevriMi == true` ise açılış devri `alt_butceler.tahakkuk_eden_kurus` tutarını hiç artırmadığı için `alt_butceler` düşülmez.
- Orijinal tahakkuk **aktif döneme** aitse ilgili `alt_butceler.tahakkuk_eden_kurus` ile `butceler.istatistikler` üzerindeki tahakkuk tutar ve sayaçları **negatif artışla (`-tutarKurus`, `-1`) düşülür** (`icTahakkukMi == true` ise `karsiYapiId` / `karsiAltButceId` perspektifi de aynı transaction içinde düşülür).
- Orijinal tahakkuk **arşivlenmiş (eski) bir döneme** aitse aktif dönemin `alt_butceler` ve `tahakkukEden*` sayaçları bozulmaz (negatif değer riski önlenir); ters kayıt etkisi aktif dönem `istatistikler.gecmisDonemDuzeltmeGelirKurus` / `gecmisDonemDuzeltmeGiderKurus` alanına **net azaltıcı fark (negatif tamsayı `-tutarKurus`)** olarak işlenir ve ilgili `eski_butceler` kaydına referans düşülür.
- Orijinal tahakkuk vadesi geçmiş veya faiz işlemişse `gecikmisGelirlerKurus`/`gecikmisGiderlerKurus`, `gecikmis*Sayisi` ve `tahakkukEdenFaiz*Kurus` alanları da aynı SQL transaction içinde tersine güncellenir; denormalize `yapilar.gecikmis_alacak_kurus`/`gecikmis_borc_kurus` ve `bolumler.gecikmis_bakiye_kurus` özetleri aynı transaction içinde (SQL `UPDATE` veya indeksli `VIEW` ile) güncellenir. Orijinal tahakkuku kapatmak için üretilen `TahsilatYontemi.mahsup` tahsilatı **gerçek tahsilat sayılmaz** ve `gerceklesenGelirlerKurus`/`gerceklesenGiderlerKurus` ile `gerceklesen*Sayisi` sayaçlarını artırmaz. Böylece muhasebe defterinde hem orijinal hem ters kayıt izlenebilir kalırken bütçe ve istatistikler net gerçekleşeni gösterir (rapor şişmesi oluşmaz).

### FAİZ

Son ödeme zamanı geçen tahakkuklar için aylık faiz oranı esas alınarak **günlük basit faiz** hesaplanır ve tahakkuk nesnesinin içindeki `faiz` alanında takip edilir.

#### Faiz Hesaplama Kuralları (Kümülatif Esas)
- **Faiz Türü:** Varsayılan olarak **basit faiz** uygulanır (faize faiz yürütülmez; hesaplama her zaman `guncelAnaparaKurus` üzerinden yapılır).
- **Varsayılan Oran:** KMK gereği aylık `%5.0` (yıllık `%60`). Yönetim planında farklı bir oran belirtilmiş ve işletme projesi üzerinden sisteme girilmişse, `%5.0` yerine ilgili `tahakkuk.faizOrani` esas alınır.
- **Gün Sayısı ve Kümülatif Hesap Esası (Yuvarlama Birikimi ve Platform Sapmasını Önleme):** **1 ay = 30 gün** kabul edilir. Tüm faiz ve gecikme gün farkları `timestamp` değil, **`Europe/Istanbul` `DATE` (`YYYY-MM-DD`)** değerleri üzerinden (`bugunTarih - bazTarih`) hesaplanır (`23:59` → `00:01` arası `0 gün` sapmasını önler). Günlük faizi yuvarlayıp `N` ile çarpmak 30 günlük dönemde kuruş sapmasına (ör. `100 ₺` × `%5`'te `5,00 ₺` yerine `5,10 ₺`), `double` aritmetiği ise Dart/TypeScript/PostgreSQL arasında `0.5` kuruş sınırında yuvarlama farkına yol açabileceğinden **tamsayı baz puan (`oranBps = (aylikOran * 100).round()`, ör. `%5.0` → `500`) ve `HALF_UP` kümülatif formül** kullanılır:
  - `hedefToplamFaizKurus = dondurulanGecikmeFaizKurus + ((guncelAnaparaKurus * oranBps * gunSayisiSonDegisimden) + 150000) ~/ 300000`
  - `eklenecekFaizKurus = max(0, hedefToplamFaizKurus - faiz.tutarKurus)`
  - *(Not: `300000 = 100 * 100 * 30`; `+ 150000` ile tamsayı bölmesi her dilde/veritabanında birebir aynı `HALF_UP` sonucunu verir. PostgreSQL tarafında ara çarpım `BIGINT` taşmasını önlemek için `((guncel_anapara_kurus::NUMERIC * oran_bps::NUMERIC * gun_sayisi::NUMERIC) + 150000) / 300000` şeklinde `NUMERIC` ara tip ile hesaplanıp `FLOOR(...)::BIGINT` dönüşümü yapılır. **Dart Web ve TypeScript (Edge Functions)** ortamlarında `int`/`number` 53-bit sınırını (`9.007e15`) büyük tutar × uzun gecikme çarpımlarında aşabileceğinden ara çarpım zorunlu olarak **`BigInt`** ile yapılır. Tüm gün farkları tek standart imzayla `gunFarkiIstanbul(bitis, baslangic) => bitis - baslangic` olarak **sunucu saati** esas alınarak hesaplanır; finansal kararlarda istemci cihaz saatine güvenilmez.)* **`gunSayisiSonDegisimden = max(0, gunFarkiIstanbul(bugun, max(sonOdeme, sonAnaparaDegisimTarihi)))`** esas alınır; böylece vade öncesinde yapılan kısmi ödeme nedeniyle vade öncesi günlere faiz yürütülmez ve `bugun < sonOdeme` durumunda negatif gün çarpımı oluşmaz. İlk gecikme gününde (`faiz == null`) `dondurulanGecikmeFaizKurus = 0` ve `sonAnaparaDegisimTarihi = sonOdeme` (ertesi günden itibaren gün sayılır) kabul edilir. Kısmi tahsilat yapılmadan önce `tahsilatGunu`'ne kadar birikmesi gereken eksik faiz mutlaka hesaplanır; ardından **yalnızca `anaparadanDusenKurus > 0`** ise (sadece faiz ödemesinde tarih değiştirilmez!) o ana kadar biriken `faiz.tutarKurus` değeri `dondurulanGecikmeFaizKurus` içine dondurulur, `sonAnaparaDegisimTarihi` `max(sonOdeme, tahsilatGunu)` olarak güncellenir (aynı gün `gunSayisiSonDegisimden = 0`) ve sonraki günler kalan anapara üzerinden aynı kümülatif esasla sürdürülür.
- **Yasal Takip / Temerrüt Faizi (Paralel İşleyiş):** `yasalTakipBaslangicTarihi` doluysa, bu tarihten `yasalTakipBitisTarihi` (doluysa) veya `bugun` tarihine kadar **normal gecikme faizi durmaz; gecikme faizi ve temerrüt faizi üst üste paralel olarak işler**. Temerrüt faizi aynı `guncelAnaparaKurus` üzerinden ayrı kümülatif `HALF_UP` formülle hesaplanır (`hedefToplamTemerrutKurus = dondurulanTemerrutFaizKurus + ((guncelAnaparaKurus * temerrutOranBps * temerrutGunSayisiSonDegisimden) + 150000) ~/ 300000`) ve `faiz.temerrutTutarKurus` ile `faiz.guncelTemerrutBakiyeKurus` alanlarında ayrı izlenir. Kısmi anapara tahsilatı yasal takipten önce veya sonra yapılmış olabilir; bu nedenle **`temerrutGunSayisiSonDegisimden = max(0, gunFarkiIstanbul(min(bugun, yasalTakipBitisTarihi ?? bugun), max(yasalTakipBaslangicTarihi, sonAnaparaDegisimTarihi)))`** esas alınır (takip öncesi ve takip bitişi sonrası günlere temerrüt faizi yürütülmez). Kısmi anapara tahsilatında (`anaparadanDusenKurus > 0`) temerrüt faizi de aynı şekilde `dondurulanTemerrutFaizKurus` içinde dondurulur.
- **İdempotency (Çift Hesaplama Koruması) ve Vade Geçişi:** Supabase `pg_cron` / Edge Function zamanlayıcısı her gece `00:00`’da yapı bazlı fan-out ile çalışır ve `(son_odeme IS NOT NULL OR yasal_takip_baslangic_tarihi IS NOT NULL)` koşulunu sağlayan aktif tahakkukları işler (`son_odeme == null` iken yalnızca yasal takip varsa temerrüt faizi işletilir). Çalışmadan önce `faiz.zamani` alanının tarihi (gün bazında) kontrol edilir; aynı gün içinde zaten hesaplama yapılmışsa faiz artışı atlanır. **Aynı gece çalışmasında, `faizOrani == 0` veya `otomatikFaizUygulansinMi == false` olsa dahi `sonOdeme` tarihi geçmiş ve `gecikmeyeDustuMu == false` olan aktif tahakkuklar** gecikmiş durumuna geçirilip **`gecikmeyeDustuMu = true`** işaretlenerek `Istatistikler.gecikmis*Kurus` / `gecikmis*Sayisi` ve doğrudan SQL/RPC ile `Yapi.gecikmisAlacakKurus`/`gecikmisBorcKurus` ile `Bolum.gecikmisBakiyeKurus` ve `Bolum.enEskiGecikmisSonOdeme` alanları **tam bir kez** güncellenir. `tersKayitMi == true`, `aktifMi == false` ve `faizDurdurulduMu == true` tahakkuklara faiz işletilmez. Tüm güncellemeler **PostgreSQL transaction (`BEGIN ... COMMIT`, `SELECT ... FOR UPDATE`)** içinde yapılır.
- **Geçmiş Tarihli Tahakkuk, Geçmiş Tarihli Tahsilat ve Açılış Devri:**
  - Eklenen tahakkukun `sonOdeme` tarihi şimdiden eskiyse, `sonOdeme` ertesi gününden bugüne kadar geçen gün sayısı (`gecikmeGunSayisi`) kadar faiz oluşturma anında backend tarafından kümülatif formülle tek seferde hesaplanır ve `gecikmeyeDustuMu = true` işaretlenip `Istatistikler.gecikmis*` sayaçları hemen güncellenir.
  - **`acilisDevriOlustur`** ile devir faizi (`devirFaizKurus > 0`) girildiğinde ilk gece çift faiz oluşmaması için **`faiz.tutarKurus = faiz.dondurulanGecikmeFaizKurus = faiz.guncelBakiyeKurus = devirFaizKurus`**, **`guncelBakiyeKurus = tutarKurus + devirFaizKurus`**, **`faiz.sonAnaparaDegisimTarihi = devirTarihi`** ve **`faiz.zamani = devirTarihi`** olarak başlatılır (`sonOdeme` yaşlandırma için eski kalabilir).
  - Yeni kaydedilen gerçek tahsilatın `zamani` bugünden eskiyse (ör. 3 gün önceki havale), aynı PostgreSQL transaction içinde tahsilat tarihinden bugüne kadar fazla işlemiş faiz kümülatif formülle yeniden hesaplanarak düşülür ve oluşan negatif fark **`butceler.istatistikler.tahakkuk_eden_faiz_*`** alanından eksiltilir. Aynı `tahakkuk_id` üzerinde `zamani > yeniTahsilatZamani` olan sonraki tahsilatlar (veya `faiz_indirimleri` olayları) zaten mevcutsa, **`tahsilatDuzelt` ile aynı kronolojik `replay` motoru** tetiklenerek tüm sonraki kırılımlar ve `avans_hareketleri` tutarlı biçimde yeniden oynatılır.
- **Faiz Affı / Sulh / İskonto (`faizIndirimiUygula`):** Genel kurul kararıyla anaparaya dokunmadan gecikme veya temerrüt faizinin kısmen/tamamen silinmesi gerektiğinde **`faizIndirimiUygula`** RPC'si kullanılır (`tip`: `sabitTutar`, `yuzde` veya `tamaminiSilVeDurdur`; `kararId` opsiyoneldir — girilmezse yumuşak uyarı + `'onaysiz'` audit iziyle ilerlenir). `faiz.tutarKurus` / `temerrutTutarKurus` değiştirilmez; bunun yerine her indirim/ters kayıt faiz silme olayı tarih ve nedeni ile append-only **`faiz_indirimleri`** tablosuna kaydedilir, silinen tutar **`faiz.silinenGecikmeFaizKurus`** / **`faiz.silinenTemerrutFaizKurus`** toplamlarına eklenir ve `faiz.guncelBakiyeKurus` / `guncelTemerrutBakiyeKurus`, `guncelBakiyeKurus` ile `Istatistikler.tahakkukEdenFaiz*Kurus` aynı transaction içinde düşürülür ve işlem `denetim_kayitlari`na yazılır. `tamaminiSilVeDurdur` seçilmişse `faiz.faizDurdurulduMu = true` ve `faiz.faizBitisTarihi` set edilerek sonraki günlerde yeni faiz işlemesi durdurulur. Kronolojik **`replay`** sırasında silinen tutar `faiz_indirimleri` satırlarından tarih sırasıyla okunup her adımda `min(silinenTutar, oAnkiKalanFaiz)` ile kırpılır ve SQL `CHECK (guncel_bakiye_kurus >= 0)` kısıtıyla negatif faiz bakiyesi kesin olarak önlenir. *(Böylece gece faiz cron-job’u silinen faizi ertesi gün geri eklemez ve mutabakat değişmezi bozulmaz.)*

```dart
@freezed
class Faiz with _$Faiz {
  const factory Faiz({
    @Default(0) int tutarKurus, // Toplam biriken gecikme faizi (normal/kronolojik akışta artar; yalnızca kontrollü tahsilat düzeltme/ters kayıt yeniden hesabında güncellenebilir)
    @Default(0) int guncelBakiyeKurus, // Kalan gecikme faizi bakiyesi (hesaplamada artar, tahsilatta düşer)
    @Default(0) int dondurulanGecikmeFaizKurus, // Kısmi anapara tahsilatı anında dondurulan önceki gecikme faizi toplamı
    @Default(0) int silinenGecikmeFaizKurus, // faizIndirimiUygula ile affedilen/silinen toplam gecikme faizi (mutabakat ve cron tutarlılığı için)
    @Default(0) int temerrutTutarKurus, // Yasal takip sonrası biriken toplam temerrüt faizi (yalnızca kontrollü düzeltme/ters kayıt yeniden hesabında güncellenebilir)
    @Default(0) int guncelTemerrutBakiyeKurus, // Kalan temerrüt faizi bakiyesi
    @Default(0) int dondurulanTemerrutFaizKurus, // Kısmi anapara tahsilatı anında dondurulan önceki temerrüt faizi toplamı
    @Default(0) int silinenTemerrutFaizKurus, // faizIndirimiUygula ile affedilen/silinen toplam temerrüt faizi
    @OptionalTimestampConverter() DateTime? sonAnaparaDegisimTarihi, // Kümülatif faiz hesabında yeni anaparanın başlangıç günü
    @Default(false) bool faizDurdurulduMu, // tamaminiSilVeDurdur sulh kararında true yapılır; gece cron yeni faiz eklemez
    @OptionalTimestampConverter() DateTime? faizBitisTarihi, // Faiz durdurulduğu tarih (Europe/Istanbul)
    @TimestampConverter() required DateTime zamani, // Son faiz hesaplama günü (idempotency anahtarı, Europe/Istanbul)
  }) = _Faiz;

  factory Faiz.fromJson(Map<String, dynamic> json) => _$FaizFromJson(json);
}

enum FaizIndirimTipi { sabitTutar, yuzde, tamaminiSilVeDurdur }

enum FaizSilmeNedeni { genelKurulAffi, sulh, tersKayit }

/// Append-only faiz indirim / silme olay defteri (Supabase): faiz_indirimleri
@freezed
class FaizIndirimi with _$FaizIndirimi {
  const factory FaizIndirimi({
    @Default(1) int schemaVersion,
    required String id,
    required String yapiId,
    required String tahakkukId,
    required FaizIndirimTipi tip,
    required FaizSilmeNedeni neden,
    @Default(0) int silinenGecikmeFaizKurus,
    @Default(0) int silinenTemerrutFaizKurus,
    String? kararId, // opsiyonel; teşvik edilir (girilmezse yumuşak uyarı + 'onaysiz' audit izi)
    required String olusturanKullaniciId,
    @TimestampConverter() required DateTime islemTarihi, // Europe/Istanbul kronolojik replay anahtarı
    @TimestampConverter() required DateTime olusturulmaTarihi,
  }) = _FaizIndirimi;

  factory FaizIndirimi.fromJson(Map<String, dynamic> json) => _$FaizIndirimiFromJson(json);
}
```

**Tahsilat Öncelik Sırası:** Tahsilat tutarı her zaman sırasıyla:
1. Varsa aynı `davaId` bağlı icra/dava masrafları (`kategoriKodu: 'icra_masrafi'`, **`olusturulmaTarihi ASC`** sırasıyla) — *ayrı tahakkuk olduğu için aynı PostgreSQL transaction ve aynı `odemeGrupId` altında `icra_masrafi` tahakkukuna özel **ayrı bir `Tahsilat`** satırı olarak kaydedilir. Asıl borç ile `icra_masrafi` farklı `FonTuru` taşıyorsa `odemeGrupId` altında her `FonTuru` için ayrı hedef cüzdan eşleşmesine izin verilir.*
2. `faiz.guncelTemerrutBakiyeKurus` (varsa)
3. `faiz.guncelBakiyeKurus` (gecikme faizi)
4. Kalan tutar → `tahakkuk.guncelAnaparaKurus` ve `tahakkuk.guncelBakiyeKurus`

### TAHSİLAT

Tahsilat; tahakkukun kısmi veya tam gerçek parasal hareketinin ifadesidir ve cüzdanlar arasında gerçekleşir. Tutar `guncelBakiyeKurus` değerini aşarsa tahakkuk kapatılır ve artan kısım `AvansBakiye` havuzuna aktarılır.

Tahsilatlar Supabase **`tahsilatlar`** tablosunda tutulur. **Tahsilatlar asla silinemez;** ancak gerçek tahsilatlarda (`nakit`, `bankaHavale`, `eft`, `krediKarti`, `otomatikOdeme`) **esas olan banka/fiili kayıt olduğu için ters kayıt zorunlu değildir**. Hatalı girilen gerçek tahsilatlar Supabase RPC / Edge Function (`tahsilatDuzelt`) ile kontrollü olarak düzeltilebilir: tutar/tarih/cüzdan/açıklama farkları aynı PostgreSQL transaction içinde ilgili tahakkuk, cüzdan bakiyeleri ve istatistiklere net fark olarak yansıtılır; `odemeGrupId` paylaşan bölünmüş ödemelerde varsayılan olarak **grup bazında yeniden dağıtım** (`icra_masrafi` → temerrüt → gecikme → anapara → avans önceliği korunarak) uygulanır, yalnızca tekil satır düzeltmesi (`grupModu: 'tekilSatir'`) seçilirse yönetici onayı zorunludur ve kardeş tahsilatların tutarları korunur; **aynı `tahakkuk_id` üzerinde `zamani >= min(eskiZamani, yeniZamani)` olan sonraki tüm kısmi tahsilatlar ve `faiz_indirimleri` olayları tek transaction içinde kronolojik sırayla yeniden oynatılır (`replay`)** ve doğan faiz/anapara/avans kırılım farkları güncellenir (arayüzde düzeltme öncesi etkilenecek tahsilat adedi yöneticiye onaylatılır; kilit/timeout güvenliği için `lock_timeout` uygulanır ve tek seferde aşırı derinliğe — ör. `> 50` olay — ulaşan kayıtlarda **`REPLAY_LIMIT_ASILDI`** koduyla işlem geri alınıp `mutabakat_uyarilari`na inceleme kaydı düşülür; `sistemYoneticisi` tarafından kontrol edilen manuel mutabakat akışıyla düzeltme onaylanır); kısmi faiz dondurması veya `AvansBakiye` hareketi doğmuşsa aynı transaction içinde **faiz yeniden hesaplanır** ve `avans_hareketleri`ne `AvansHareketTipi.duzeltme` telafi kaydı yazılır; kapanmış bir tahakkuk tekrar açılırsa (`aktifMi: false → true`) `gerceklesen*Sayisi` (`-1`), vadesi geçmişse `gecikmis*Sayisi` (`+1`) güncellenir ve `bildirim_kuyrugu` tetiklenir; `duzeltildiMi: true` işaretlenir ve önceki/yeni özet zorunlu olarak **`denetim_kayitlari`** tablosuna (`islemTipi: 'update'`) kaydedilir. `mahsup` tahsilatları ise ters kayıt mekanizmasına bağlı kalmaya devam eder.

```dart
enum TahsilatYontemi { nakit, bankaHavale, eft, krediKarti, otomatikOdeme, mahsup }

enum MahsupTipi { tersKayit, avansMahsup, karsilikliMahsup } // Not: karsilikliMahsup Faz 2'ye (v1.1+) ertelidir; v1.0'da RPC seviyesinde kapalıdır (GECERSIZ_DURUM_GECISI) ve yalnızca tersKayit ile avansMahsup üretilir. avansMahsup gerçek nakit/banka ve `genel_*` cüzdan bakiyesini değiştirmez; yalnızca `avans_bakiyeleri`, `avans_hareketleri` ve `tahakkuklar` bakiyesini günceller. Bu nedenle v1.0 boyunca `genel_*` cüzdanlarının `guncelBakiyeKurus` değeri `acilisBakiyeKurus` değerine eşit kalır ve UI'da bilgi amaçlı gösterilir.

@freezed
class Tahsilat with _$Tahsilat {
  @Assert('tutarKurus > 0', 'Tahsilat tutarı pozitif olmalıdır')
  @Assert(
    'yontem != TahsilatYontemi.mahsup || mahsupTipi != null',
    'Mahsup tahsilatlarında mahsupTipi zorunludur',
  )
  const factory Tahsilat({
    @Default(1) int schemaVersion,
    required String id, // Tahsilatın benzersiz id
    required String idempotencyKey, // Çift tıklama ve ağ tekrarlarına karşı istemcinin ürettiği tekil UUID (Supabase idempotency_keys PRIMARY KEY istek tekilliği; tahsilatlar üzerinde UNIQUE (idempotency_key, tahakkuk_id) ile bölünmüş odemeGrupId ödemelerine izin verilir)
    required String yapiId, // Zorunlu yapı ekseni (sorgu, indeks ve Supabase RLS anahtarı)
    String? bolumId, // Bölüm bazlı tahsilatsa ilgili bölüm id'si
    required String tahakkukId, // Bağlı olduğu tahakkukun id
    String? odemeGrupId, // Çoklu tahakkuk veya icra_masrafi bölünmüş tek ödemede üretilen kardeş Tahsilat kayıtlarını bağlar
    required String kaynakCuzdanId, // Çıkış işleminin tarafının cüzdanının id (Alacaklandırılan)
    required String kaynakCuzdanAdi, // Çıkış işleminin tarafının cüzdanının görünen adı
    required String hedefCuzdanId, // Giriş işleminin tarafının cüzdanının id (Borçlandırılan)
    required String hedefCuzdanAdi, // Giriş işleminin tarafının cüzdanının görünen adı
    required int tutarKurus, // Toplam tahsilat tutarı (TL kuruş)
    @Default(FonTuru.isletme) FonTuru fonTuru, // Bağlı tahakkuk ve cüzdanla eşleşmesi zorunlu fon türü
    required int anaparadanDusenKurus, // Anaparadan düşen kısım
    required int faizdenDusenKurus, // Gecikme faizinden düşen kısım
    @Default(0) int temerrutFaizdenDusenKurus, // Temerrüt faizinden düşen kısım
    @Default(0) int avansaAktarilanKurus, // Borcu aşan ve AvansBakiye havuzuna aktarılan fazla ödeme tutarı
    required TahsilatYontemi yontem, // Ödeme yöntemi
    MahsupTipi? mahsupTipi, // yontem == TahsilatYontemi.mahsup ise zorunlu (genel_* mutabakatı için)
    @Default(false) bool tersKayitMi, // Ters kayıt/mahsup kapatma tahsilatıysa true
    @Default(false) bool duzeltildiMi, // Banka/fiili kayda göre kontrollü düzeltme gördüyse true (detay: denetim_kayitlari)
    String? iliskiliTahsilatId, // Hatalı bir tahsilatı dengeliyorsa ilgili tahsilat id'si
    @Default([]) List<String> aramaAnahtarlari, // Normalize edilmiş arama tokenları
    String? aciklama, // İsteğe bağlı kısa açıklama
    String? dekontPath, // Varsa dekont dosya yolu (Firebase Storage object path; signed URL okuma anında üretilir)
    String? yoneticiId, // Denetim/tarihsel bilgi: işlemi kaydeden dönem yöneticisi (yetki ekseni yapiId'dir)
    String? odeyenKisiId, // Fiilen ödemeyi yapan kişi id'si (ör. malikKiraciBorcuOde ile kiracı borcunu ödeyen malik; kendi makbuz/tahsilatını RLS üzerinden okuyabilmesi için)
    required String olusturanKullaniciId, // İşlemi kaydeden kullanıcı id
    @TimestampConverter() required DateTime zamani, // Tahsilatın gerçekleşme zamanı
    @TimestampConverter() required DateTime olusturulmaTarihi, // Sunucu zaman damgası (değiştirilemez; görev dönemi erişim filtrelemesinde kullanılır. Yeni yönetici geçmiş tarihli `zamani` ile kayıt girse bile bu alan esas alındığından eski yönetici döneminde görünmez.)
    @OptionalTimestampConverter() DateTime? guncellenmeTarihi, // Son kontrollü düzeltme zamanı
  }) = _Tahsilat;

  factory Tahsilat.fromJson(Map<String, dynamic> json) => _$TahsilatFromJson(json);
}
```

#### Cüzdan İstatistik ve Çift Sayım Önleme Kuralı
- **Gerçek tahsilat (`nakit`, `bankaHavale`, `eft`, `krediKarti`, `otomatikOdeme`):** Yalnızca seçilen `kaynakCuzdan` ve `hedefCuzdan` üzerindeki `guncelBakiyeKurus` ve `istatistikler` güncellenir. Yapı düzeyindeki `Butce.istatistikler` tahakkuk/tahsilat toplamlarını tek kaynak olarak izler; `genel` cüzdana ayrıca aynı tutar yazılarak **çift sayım (double counting) yapılmaz**.
- **Mahsup (`TahsilatYontemi.mahsup`):** Yalnızca tarafların `genel_${yapiId}_${aktorId}` cüzdanları arasında ters kayıt veya karşılıklı alacak/borç kapatmak için kullanılır; gerçek nakit/banka bakiyesini etkilemez.
- **Kasa–Banka Virmanı, Kredi Kartı Ödemesi ve Fon Transferi (`cuzdan_transferleri`):** Aynı yapıya ait iki cüzdan arasında gelir/gider niteliği taşımayan hareketler (kasadan bankaya para yatırma, bankadan kurumsal kredi kartı borcu ödeme vb.) için yapay tahakkuk oluşturulmaz; **`cuzdanTransferOlustur`** RPC’si kullanılır (istatistik ve KMK İşletme Defterini şişirmez). Farklı `FonTuru` cüzdanları arasında aktarım (ör. yıl sonu `isletme` → `yedekAkce` / `kidemTazminati`) **`fonTransferiOlustur`** RPC’si ile yapılır (`kararId` opsiyoneldir — teşvik edilir; girilmezse yumuşak uyarı + `'onaysiz'` audit iziyle ilerlenir).

#### Eşzamanlılık (Race Condition) ve Tutarlılık Kuralları
1. Tüm tahsilatlar yalnızca Supabase Edge Function / PostgreSQL RPC uç noktası üzerinden tek ACID transaction (`BEGIN ... COMMIT`, `SELECT ... FOR UPDATE`) içinde oluşturulur.
2. Transaction içinde `idempotency_keys` tablosunda `idempotency_key` (`PRIMARY KEY`) kontrol edilir; mevcutsa kayıtlı sonuç döndürülür, yoksa aynı transaction içinde eklenir.
3. Transaction içinde `tahakkuk.aktifMi == true`, `tutarKurus > 0` ve **taraf bazlı kesin fon uyumu** doğrulanır: yapıya giren gelir tahsilatında **`hedefCuzdan.fonTuru == tahakkuk.fonTuru`**, yapıdan çıkan gider tahsilatında **`kaynakCuzdan.fonTuru == tahakkuk.fonTuru`**, iki yapı/blok arası transfer veya `mahsup` işleminde ise **her iki yapı cüzdanının da `tahakkuk.fonTuru` ile eşleşmesi** zorunludur. *(Sakinlerin `genel_${yapiId}_${aktorId}` cüzdanı yapı bazlı izoledir ve varsayılan `isletme` olduğundan bu kural özel fon aidat ödemelerini engellemez, ancak yapı tarafındaki `yedekAkce`/`demirbas`/`kidemTazminati` cüzdanlarından rutin `isletme` gideri ödenmesini kesin olarak önler.)* Ödeme tutarı `tahakkuk.guncelBakiyeKurus` değerini aşarsa tahakkuk kapatılır, **artan kısım `avansaAktarilanKurus` alanında işaretlenip aynı transaction içinde ilgili `fonTuru`'na ait `AvansBakiye` (`avans_bakiyeleri`: `yapi_id, aktor_id, fon_turu` birleşik anahtarı) havuzuna eklenir ve `avans_hareketleri`ne kaydedilir**. Satır bazlı kilit (`FOR UPDATE`) sayesinde eşzamanlı iki istek sırayla işlenir ve yarış durumu oluşmaz.
4. `anaparadanDusenKurus + faizdenDusenKurus + temerrutFaizdenDusenKurus + avansaAktarilanKurus == tutarKurus` değişmezi hem sunucuda hem PostgreSQL `CHECK` kısıtında doğrulanır.
5. Tahsilat, kaynak/hedef cüzdan bakiyeleri, `alt_butceler` ve `butce_ozetleri` aynı transaction içinde (atomik) güncellenir.

### TOPLU BORÇLANDIRMA, KURUŞ DAĞITIMI VE GERİ ALMA

#### Kuruş Dağıtım Kuralı (En Büyük Kalan / Largest Remainder Yöntemi)
Bir tutar `N` bölüme dağıtılırken (eşit, arsa payı, metrekare, kat vb.) bölünmeyen kuruş farkının kaybolmaması veya platformlar arası kayan nokta sapması doğmaması için **tam rasyonel / `BigInt` (`NUMERIC` SQL) aritmetiği** kullanılır:
1. Ağırlıklar tam sayı ölçeğine (`w[i]`, toplam `W = sum(w)`) çevrilir:
   - **Ağırlık kuralı:** `esit` → `1`; `arsaPayi` → `bolum.arsaPayi / (bolum.arsaPayda ?? yapi.arsaPayda ?? yapiOrtakArsaPayda)` *(burada `yapiOrtakArsaPayda = sum(aktifBolum.arsaPayi)`)*; `metrekare` → `(bolum.alanBrut ?? bolum.alanNet) * 100` (tamsayı); `bulunduguKatMin` / `bulunduguKatMax` → kat `null` veya `<= 0` (zemin/bodrum) olduğunda sıfıra bölme/negatif ağırlık oluşmaması için pozitif normalize edilmiş kat sırası (`(kat - minKat) + 1` veya tersi) kullanılır.
2. Her bölümün taban payı ve kalanı kayan nokta olmadan hesaplanır (Dart/TS: `BigInt`, PostgreSQL: `NUMERIC`):
   - `tamPayKurus[i] = (T * w[i]) ~/ W`
   - `kalanPay[i] = (T * w[i]) % W`
3. Kalan kuruş farkı hesaplanır: `farkKurus = T - sum(tamPayKurus)` (her zaman `0 <= farkKurus < N`).
4. `kalanPay[i]` değeri en büyük olan ilk `farkKurus` bölüme `+1` kuruş eklenir (eşitlikte `bolumNumarasi` küçük olandan başlanır).
5. Sonuç olarak `sum(payKurus) == toplamTutarKurus` her zaman **tam olarak** ve Dart/TypeScript/PostgreSQL arasında birebir aynı şekilde sağlanır.

#### Toplu İşlem Geri Alma ve Ölçek Kuralı
Muhasebe değişmezliği gereği hatalı bir toplu borçlandırmanın tahakkukları **silinemez**. Geri alma, aynı `topluIslemId` değerine bağlı tüm tahakkuklar için Supabase RPC / Edge Function tarafından yeni bir `tersTopluIslemId` altında **toplu ters kayıt** (`tersKayitMi: true`, kaynak ve hedef yer değiştirmiş, `iliskiliTahakkukId` dolu) üretilerek yapılır ve orijinal kayıtlar `TahsilatYontemi.mahsup` ile kapatılır. Büyük yapılarda timeout ve bellek güvenliği için toplu üretim/geri alma işlemleri set-based SQL veya **`LIMIT 500` chunk** halinde işlenir; özet sayaçlar her bölüm için ayrı ayrı değil, **chunk sonunda tek SQL `UPDATE` ile** güncellenir.

### PERİYODİK TAHAKKUK MOTORU

Sabit aidat ve düzenli giderlerin otomatik üretimi için Supabase **`periyodik_tahakkuk_sablonlari`** tablosu kullanılır. Sabit gün sayısı yerine **takvim bazlı** periyot çalışır; şablon-dönem üst kilidi **`periyodik_uretim_log (sablon_id, donem_anahtari)`**, satır bazlı çift üretim engeli ise **`tahakkuklar` üzerinde PostgreSQL 15+ `UNIQUE NULLS NOT DISTINCT (sablon_id, donem_anahtari, bolum_id, sorumluluk_tipi, sorumlu_kisi_id, kistelyevm_sira_no)`** (partial index `WHERE sablon_id IS NOT NULL AND ters_kayit_mi = false AND ters_kayitla_kapatildi_mi = false`; daha eski sürümde `COALESCE(..., '')` ifade indeksi) ile kesin olarak sağlanır (`gider` şablonlarındaki `bolum_id IS NULL`, boş bölümlerdeki `sorumlu_kisi_id IS NULL` ve aynı ay içinde çıkıp tekrar giren sakinin kıstelyevm satırlarında çakışmayı önler; ödenip `aktif_mi = false` olan tahakkuklar indeksten düşmeyeceği için çift üretim engellenir). Şablon motoru yalnızca `bolum.aktifMi == true` ve `bolum.id ∉ haricBolumIdleri` bölümleri dahil eder; **boş bölümlerde (`dolulukDurumu == DolulukDurumu.bos` veya aktif kiracı yokken)** `varsayilanSorumlulukTipi == SorumlulukTipi.kiraci` şablonu borcu otomatik olarak **`malik` sorumluluğuna (`varsayilanBorcSorumluMalikId`)** düşürür. `periyodik_uretim_log` yazıldıktan sonra dönem içinde yeni bölüm eklenir veya hariç listesinden çıkarılırsa o bölüm için manuel/ek kıstelyevm tetiklemesine (`periyodikEkUret`) izin verilir. Şablon tutarı veya kuralı güncellendiğinde değişiklikler **yalnızca gelecek dönemlere** uygulanır (üretilmiş tahakkuklar değişmez). Ayın 1'inde üretilmiş tam aylık bir tahakkuk sonrası **ay ortası satış/kiracı devri** gerçekleşirse ve `kistelyevmUygulansinMi == true` ise `rolSenkronizeEt` / `kistelyevmDuzelt` çalışır (**sabit `1 ay = 30 gün`** esası: Şubat dahil her ayda **`eskiGun = min(30, max(0, devirGunu - 1))`**, **`yeniGun = max(0, 30 - eskiGun)`** olacak şekilde `eskiGun + yeniGun = 30`; Largest Remainder ile `eskiSakinPayiKurus + yeniSakinPayiKurus == tutarKurus`):
- **Hiç ödenmemişse:** Orijinal tahakkuk ters kayıt + `mahsup` ile kapatılır (`tersKayitlaKapatildiMi: true`) ve eski/yeni sakine bölünmüş kıstelyevm tahakkukları (`kistelyevmSiraNo` artırılarak) açılır. **`yeniGun == 0` / `yeniSakinPayiKurus == 0`** ise (ör. ayın 31'inde devir) yeni sakin tahakkuku üretilmez; **`eskiGun == 0` / `eskiSakinPayiKurus == 0`** ise eski sakin payı üretilmez.
- **Kısmen veya tamamen ödenmişse:** Orijinal tahakkukun `tutar_kurus` alanı **değiştirilmez**; yalnızca devreden **`yeniSakinPayiKurus`** tutarı kadar `iliskiliTahakkukId` bağlı, **`kistelyevmDuzeltmeMi: true`** işaretli kontrollü azaltıcı ters kayıt + `mahsup` üretilir (gerçek tahsilatlı tahakkuk ters kayıt yasağının tek istisnasıdır). Ödenen anapara tutarı **`odenenAnaparaKurus` önce eski sakin payına (`eskiSakinPayiKurus`) sayılır**. `odenenAnaparaKurus > eskiSakinPayiKurus` ise fazla tutar (`fazlaKurus = odenenAnaparaKurus - eskiSakinPayiKurus`) aynı transaction içinde orijinal gerçek tahsilatın `anaparadan_dusen_kurus` alanından düşülüp `avansa_aktarilan_kurus` alanına kaydırılır (`duzeltildi_mi = true`, `denetim_kayitlari`na yazılır) ve eski sakinin `AvansBakiye` havuzuna `avans_hareketleri` `ekleme` kaydı olarak aktarılır (`eskiSakin` borcu kapanır ve `tutar - ters - sum(anaparadanDusen) == guncelAnapara` mutabakat değişmezi bozulmaz); `odenenAnaparaKurus < eskiSakinPayiKurus` ise **`eskiSakinPayiKurus - odenenAnaparaKurus` farkı eski sakinin açık borcu olarak kalır**. Yeni sakine yalnızca `yeniSakinPayiKurus > 0` ise kendi payı tutarında ayrı kıstelyevm tahakkuku üretilir. Varsa devir tarihine kadar birikmiş faiz eski sakinin açık payına ait kabul edilerek korunur.

```dart
enum TakvimPeriyodu { aylik, ucAylik, altiAylik, yillik }

@freezed
class PeriyodikTahakkukSablonu with _$PeriyodikTahakkukSablonu {
  @Assert(
    'tip != IslemTipi.gider || sabitToplamTutarKurus != null',
    'Gider şablonlarında sabitToplamTutarKurus zorunludur',
  )
  @Assert(
    'tip != IslemTipi.gelir || sabitToplamTutarKurus == null || dagitimModeli != null',
    'Toplam tutarlı gelir şablonlarında dagitimModeli zorunludur',
  )
  @Assert(
    'tip != IslemTipi.gelir || varsayilanSorumlulukTipi != null',
    'Gelir şablonlarında varsayilanSorumlulukTipi zorunludur',
  )
  const factory PeriyodikTahakkukSablonu({
    @Default(1) int schemaVersion,
    required String id,
    required String yapiId,
    required String yoneticiId,
    required IslemTipi tip, // gelir (aidat vb.) veya gider (sabit sözleşme vb.)
    required FonTuru fonTuru, // Yedek akçe, demirbaş veya kıdem fonu aidat/gider şablonu ayrımı
    required String kategori,
    required String kategoriKodu, // Normalize anahtar (AltButce eşleştirmesi için)
    required String aciklamaSablonu, // Örn: "{yil}/{ay} Aidat Tahakkuku"
    String? karsiTarafId, // tip == gider ise alacaklı tedarikçi/personel id'si (sabit sözleşme vb.)
    TarafTuru? karsiTarafTuru, // karsiTarafId doluysa taraf türü
    required TakvimPeriyodu periyot,
    required String baslangicDonemi, // Örn: "2026-01" — ucAylik/altiAylik/yillik tetikleme döngüsünün başlangıç ayı (ay_farki % periyot_ay_sayisi == 0)
    String? bitisDonemi, // Opsiyonel: Örn: "2026-12" (belirli süreli sözleşme/kampanya şablonu bitiş ayı; null ise süresiz)
    @Default(1) int tetiklemeGunu, // 1–31 (cron: EXTRACT(DAY FROM bugun) = LEAST(tetikleme_gunu, ayin_son_gunu) — ay sonu aşılırsa ayın son günü)
    @Default(5) int sonOdemeMusadesi,
    DagitimModeli? dagitimModeli, // tip == gelir && sabitToplamTutarKurus != null iken zorunlu; sabitToplamTutarKurus == null ise Bolum.aidatBedeliKurus esas alınır; tip == gider için kullanılmaz
    SorumlulukTipi? varsayilanSorumlulukTipi, // tip == gelir aidat üretiminde borcun malik/kiraci varsayılan sorumluluğu
    @Default(false) bool kistelyevmUygulansinMi, // Ay ortası satış/kiracı devrinde gün bazlı bölme uygulanır mı?
    int? sabitToplamTutarKurus, // tip == gider için zorunlu; tip == gelir için null ise bölümün güncel aidatBedeliKurus değeri kullanılır
    @Default([]) List<String> haricBolumIdleri,
    @Default(true) bool aktifMi,
    String? sonUretilenDonem, // Örn: "2026-12"
    @TimestampConverter() required DateTime olusturulmaTarihi,
    @OptionalTimestampConverter() DateTime? guncellenmeTarihi,
  }) = _PeriyodikTahakkukSablonu;

  factory PeriyodikTahakkukSablonu.fromJson(Map<String, dynamic> json) =>
      _$PeriyodikTahakkukSablonuFromJson(json);
}
```

### BANKA EKSTRESİ İÇE AKTARMA VE AKILLI EŞLEŞTİRME

Yöneticinin banka hareketlerini tek tek girmesi yerine CSV/Excel ekstre dosyaları Supabase **`banka_hareketleri`** tablosuna aktarılır. Her bankanın sütun başlığı, tarih/ondalık ayırıcı (`,` / `.`) ve karakter kodlaması (`UTF-8` / `Windows-1254`) farklı olabileceğinden içe aktarma akışı **esnek kolon eşleştirme ekranı** ve yeniden kullanılabilir banka şablonu (`bankaSablonu`) içerir. Yüklenen dosyalarda **Formula Injection** (`=`, `+`, `-`, `@` ile başlayan metin hücrelerinin nötralize edilmesi) koruması, MIME/uzantı doğrulaması ve maksimum boyut/satır limiti (ör. `10 MB` / `5.000` satır) zorunludur. Sistem; gönderen IBAN, açıklama içindeki bölüm no / isim ve tutar benzerliğini kullanarak açık tahakkuklarla **önerilen eşleşme** üretir. Yönetici onayladığında ilgili eşleşmeler atomik olarak `tahsilatOlustur` (veya kasa–banka virmanı / kredi kartı borç ödemesi niteliğindeki hareketlerde `cuzdanTransferOlustur`) çağrısıyla kapatılır. Fallback hash kullanıldığında aynı `(cuzdanId, islemTarihi, tutarKurus)` eşleşmesi varsa otomatik kaydetmek yerine **olası mükerrer uyarısı** ile yönetici onayı istenir. Seçili tahakkuk toplamı `abs(tutarKurus)` değerinden farklıysa onay öncesinde **kısmi tahsilat** (eksik tutar) veya **fazla ödeme / `AvansBakiye` aktarımı** (artan tutar) açıkça önizletilir. *(Pozitif `tutarKurus` banka/kart girişini → hedef cüzdan; negatif `tutarKurus` banka/kart çıkışını → kaynak cüzdan ifade eder; `CuzdanTuru.borc` için de aynı yön kuralı geçerlidir — harcama borcu artırır, karta yapılan ödeme borcu azaltır.)*

```dart
enum BankaHareketDurumu { beklemede, onerildi, eslesti, yokSayildi }

@freezed
class BankaHareketi with _$BankaHareketi {
  const factory BankaHareketi({
    @Default(1) int schemaVersion,
    required String id, // PRIMARY KEY = bankaHareketHash (UNIQUE; bankanın verdiği referans/dekont no varsa SHA-256(cuzdanId + saglayiciReferansNo), yoksa fallback: cuzdanId + islemTarihi(YYYY-MM-DD) + tutarKurus + normalize(aciklama) + (gonderenIban ?? '') + gunIciSiraNo — gunIciSiraNo veritabanındaki mevcut kayıt sayısına göre DEĞİL yalnızca yüklenen dosya içindeki aynı (cuzdanId, islemTarihi, tutarKurus, normalize(aciklama), gonderenIban ?? '') grubundaki sıra numarası (1..K) olarak hesaplanır; böylece aynı dosya tekrar yüklendiğinde hash çakışarak mükerrer yükleme kesin engellenir. Farklı dosyada aynı gün aynı tutarlı işlem varsa "Olası Mükerrer — Onayla / Atla" uyarısı gösterilir)
    required String yapiId,
    required String cuzdanId, // İlgili banka cüzdanı id'si
    required String bankaHareketHash, // Tablo PRIMARY KEY (id) ile aynı tekil SHA-256 hash
    @Default(1) int gunIciSiraNo, // Fallback hash grubunda yalnızca yüklenen dosya içi sıra numarası (1'den başlar)
    String? saglayiciReferansNo, // Banka ekstresindeki tekil dekont/işlem/fiş numarası (varsa)
    required int tutarKurus, // Pozitif: giriş, negatif: çıkış (TL kuruş)
    required String aciklama,
    String? gonderenAdi,
    String? gonderenIban,
    @TimestampConverter() required DateTime islemTarihi,
    required BankaHareketDurumu durum,
    @Default([]) List<String> onerilenTahakkukIdleri, // 1-e-N toplu ödeme eşleştirmesini destekler
    double? eslesmeGuvenSkoru, // 0.0 – 1.0 arası
    String? odemeGrupId, // Çoklu tahakkuk kapatmada üretilen kardeş tahsilatları bağlar
    @Default([]) List<String> olusanTahsilatIdleri, // Onaylandığında bağlanan tahsilat id'leri
    @TimestampConverter() required DateTime olusturulmaTarihi,
  }) = _BankaHareketi;

  factory BankaHareketi.fromJson(Map<String, dynamic> json) => _$BankaHareketiFromJson(json);
}

/// Yeniden kullanılabilir CSV/Excel kolon eşleştirme şablonu (Supabase): banka_ekstre_sablonlari
@freezed
class BankaEkstreSablonu with _$BankaEkstreSablonu {
  const factory BankaEkstreSablonu({
    @Default(1) int schemaVersion,
    required String id,
    required String yapiId,
    required String ad, // Örn: "Ziraat Kurumsal CSV"
    required String tarihKolonu,
    required String tutarKolonu,
    required String aciklamaKolonu,
    String? gonderenAdiKolonu,
    String? gonderenIbanKolonu,
    String? referansNoKolonu,
    @Default('UTF-8') String kodlama, // 'UTF-8' | 'Windows-1254'
    @Default(',') String ondalikAyirici, // ',' | '.'
    @Default('GG.AA.YYYY') String tarihFormati,
    required String olusturanKullaniciId,
    @TimestampConverter() required DateTime olusturulmaTarihi,
    @OptionalTimestampConverter() DateTime? guncellenmeTarihi,
  }) = _BankaEkstreSablonu;

  factory BankaEkstreSablonu.fromJson(Map<String, dynamic> json) => _$BankaEkstreSablonuFromJson(json);
}
```

### FAZLA ÖDEME / AVANS HAVUZU (`AvansBakiye`)

Sakin borcundan fazla ödeme yaptığında (ör. `1.000 ₺` borca `1.200 ₺` havale) işlem reddedilmez; tahsilatın `guncelBakiyeKurus` kadar olan kısmı tahakkuku kapatır, artan tutar (`200 ₺`) aynı PostgreSQL transaction içinde ilgili bölüm/kişinin **aynı `fonTuru`'na ait `avans_bakiyeleri` (`${yapiId}_${aktorId}_${fonTuru}`)** kaydına eklenir. Yeni aidat veya borç tahakkuku doğduğunda (yönetici onayıyla veya `YapiAyarlari` otomatik mahsup açıksa) **yalnızca aynı `fonTuru` içindeki** `AvansBakiye`'den `TahsilatYontemi.mahsup` ile otomatik düşülür. Sakine nakit/havale ile avans iadesi yapılacaksa **`avansIadeEt`** RPC'si `kategoriKodu: 'avans_iadesi'` tahakkuku + gerçek `Tahsilat` üreterek cüzdan ve KMK işletme defteri mutabakatını korur.

```dart
@freezed
class AvansBakiye with _$AvansBakiye {
  const factory AvansBakiye({
    @Default(1) int schemaVersion,
    required String id, // "${yapiId}_${aktorId}_${fonTuru.name}" (Supabase UNIQUE(yapi_id, aktor_id, fon_turu))
    required String yapiId,
    required String aktorId,
    required TarafTuru aktorTuru,
    @Default(FonTuru.isletme) FonTuru fonTuru, // KMK fon izolasyonu: farklı fonlar arası otomatik mahsup yapılmaz
    @Default(0) int bakiyeKurus, // Kullanılabilir fazla ödeme bakiyesi (TL kuruş)
    @TimestampConverter() required DateTime guncellenmeTarihi,
  }) = _AvansBakiye;

  factory AvansBakiye.fromJson(Map<String, dynamic> json) => _$AvansBakiyeFromJson(json);
}

enum AvansHareketTipi { ekleme, mahsupDusumu, iade, duzeltme }

/// Append-only avans defteri: avans_hareketleri
@freezed
class AvansHareketi with _$AvansHareketi {
  const factory AvansHareketi({
    @Default(1) int schemaVersion,
    required String id,
    required String yapiId,
    required String avansBakiyeId, // "${yapiId}_${aktorId}_${fonTuru.name}"
    required String aktorId,
    required AvansHareketTipi tip,
    required int tutarKurus, // Pozitif (ekleme) veya negatif (mahsup/iade), TL kuruş
    String? tahsilatId, // Kaynak veya mahsup tahsilatı
    String? tahakkukId, // Mahsup uygulanan tahakkuk
    String? aciklama,
    @TimestampConverter() required DateTime olusturulmaTarihi,
  }) = _AvansHareketi;

  factory AvansHareketi.fromJson(Map<String, dynamic> json) => _$AvansHareketiFromJson(json);
}
```

### DEKONTLU ÖDEME BİLDİRİMİ (`OdemeBildirimi`)

Sakinin havale/EFT sonrası banka ekstresi henüz içe aktarılmadan dekont yükleyerek yaptığı bildirimler Supabase **`odeme_bildirimleri`** tablosunda yönetici onay kuyruğuna düşer. Onaylandığında atomik olarak `tahsilatOlustur` çağrılır (artan tutar varsa `AvansBakiye`'ye aktarılır).

```dart
enum OdemeBildirimDurumu { beklemede, onaylandi, reddedildi }

@freezed
class OdemeBildirimi with _$OdemeBildirimi {
  const factory OdemeBildirimi({
    @Default(1) int schemaVersion,
    required String id,
    required String yapiId,
    String? bolumId,
    required String gonderenKisiId,
    @Default([]) List<String> tahakkukIdleri, // Çoklu borç bildirimi destekler; boş ise onay anında sonOdeme ASC ile otomatik dağıtılır
    required int tutarKurus, // TL kuruş
    required String hedefCuzdanId,
    String? dekontPath, // Firebase Storage object path (15 dk signed URL okuma anında üretilir; DB'de süresi dolan URL saklanmaz)
    String? aciklama,
    required OdemeBildirimDurumu durum,
    String? retNedeni,
    String? odemeGrupId, // Çoklu tahakkuk kapatmada üretilen kardeş tahsilatları bağlar
    @Default([]) List<String> olusanTahsilatIdleri,
    String? degerlendirenKullaniciId,
    @TimestampConverter() required DateTime islemTarihi,
    @TimestampConverter() required DateTime olusturulmaTarihi,
    @OptionalTimestampConverter() DateTime? degerlendirilmeTarihi,
  }) = _OdemeBildirimi;

  factory OdemeBildirimi.fromJson(Map<String, dynamic> json) => _$OdemeBildirimiFromJson(json);
}
```

### ONLİNE ÖDEME / SANAL POS AKIŞI (`OdemeNiyeti`)

`TahsilatYontemi.krediKarti` ödemeleri **sağlayıcı-bağımsız `SanalPosAdapter` arayüzü** (seçim ileride netleştirilecektir; ör. iyzico, PayTR, Param vb.) ile Supabase **`odeme_niyetleri`** tablosu üzerinden yürütülür. İstemci hiçbir zaman ödemeyi "başarılı" işaretleyemez; yalnızca sağlayıcıdan gelen **imzalı webhook** (imza doğrulama + **onaylı tutarın `beklenenCekimKurus = tutarKurus + (komisyonYapidanKesilsinMi ? 0 : komisyonKurus) + vadeFarkiKurus` ile birebir eşleşme (`amount mismatch`) kontrolü** + timestamp replay koruması + destekleniyorsa IP allowlist) doğrulandıktan sonra Supabase Edge Function atomik olarak `tahsilatOlustur` çalıştırır. 3D Secure dönüşünde webhook henüz ulaşmamışsa istemci ekranı `OdemeNiyeti` durumunu kısa aralıklı polling/Realtime ile bekler (`isleniyor`).

> **6493 Sayılı Kanun / Üye İşyeri Uyumu:** Ödemeler hiçbir koşulda lisanssız tek bir SaaS havuz hesabında toplanıp yapılara dağıtılmaz. Her yapı kendi **üye işyeri (merchant)** hesabı üzerinden veya sağlayıcının **lisanslı pazaryeri / alt üye işyeri (`sub-merchant`)** API'si ile doğrudan kendi banka hesabına tahsilat alır; sağlayıcı kimlik/anahtar bilgileri istemcide değil yalnızca sunucu tarafı gizli yapılandırmasında (Secrets / Vault) saklanır.

```dart
enum OdemeNiyetDurumu { baslatildi, isleniyor, basarili, basarisiz, zamanAsimi, kismiIadeEdildi, iadeEdildi, chargeback }

@freezed
class OdemeNiyeti with _$OdemeNiyeti {
  const factory OdemeNiyeti({
    @Default(1) int schemaVersion,
    required String id,
    required String idempotencyKey,
    required String yapiId,
    String? bolumId,
    required String odeyenKisiId,
    required List<String> tahakkukIdleri,
    String? odemeGrupId, // Çoklu tahakkuk ödemesinde kardeş tahsilatları bağlar
    required String saglayici, // Örn: 'iyzico', 'paytr'
    String? saglayiciIslemId,
    required int tutarKurus, // Borç/tahakkuk ödemesine mahsup edilen tutar (komisyon hariç)
    @Default(0) int komisyonKurus, // Sağlayıcı kesintisi (komisyonYapidanKesilsinMi == true ise ilgili ödemenin fonTuru/AltButce kapsamında yapı gideri olarak tahakkuk edilir ve aynı transaction içinde banka cüzdanından gider tahsilatı düşülür; false ise karttan tutarKurus + komisyonKurus çekilir)
    @Default(0) int vadeFarkiKurus, // taksitSayisi > 1 iken uygulanan taksit vade farkı (daima kart sahibine yansıtılır; yapı giderine eklenmez)
    @Default(true) bool komisyonYapidanKesilsinMi,
    @Default(0) int iadeEdilenTutarKurus, // Kısmi veya tam iade/chargeback edilen kümülatif tutar (TL kuruş)
    @Default(1) int taksitSayisi,
    required OdemeNiyetDurumu durum,
    @Default([]) List<String> olusanTahsilatIdleri, // Çoklu tahakkuk ödemesinde üretilen borç Tahsilat id'leri
    @Default([]) List<String> komisyonTahsilatIdleri, // komisyonYapidanKesilsinMi == true iken ayrı üretilen sanal_pos_komisyonu gider tahsilatı id'leri (borç tahsilatlarıyla karıştırılmaz)
    String? hataKodu,
    @TimestampConverter() required DateTime olusturulmaTarihi,
    @OptionalTimestampConverter() DateTime? tamamlanmaTarihi,
  }) = _OdemeNiyeti;

  factory OdemeNiyeti.fromJson(Map<String, dynamic> json) => _$OdemeNiyetiFromJson(json);
}

/// Yapı bazlı 6493 uyumlu merchant / sub-merchant eşleşmesi (Supabase): yapi_pos_yapilandirmalari
/// Gizli API/signing anahtarları veritabanında değil yalnızca Vault / Secret Manager'da tutulur.
@freezed
class YapiPosYapilandirmasi with _$YapiPosYapilandirmasi {
  const factory YapiPosYapilandirmasi({
    @Default(1) int schemaVersion,
    required String yapiId,
    required String saglayici,
    required String mod, // 'merchant' | 'subMerchant'
    required String durum, // 'bekliyor' | 'onaylandi' | 'reddedildi'
    @Default(true) bool komisyonYapidanKesilsinMi, // true: komisyon yapı gideri olarak kesilir; false: kart sahibine yansıtılır
    @Default(1) int maxTaksitSayisi, // 1..12 arası izin verilen azami taksit
    String? altUyeIsyeriRef, // Sağlayıcı sub-merchant / üye işyeri referans kodu (sır değildir)
    String? retNedeni,
    @TimestampConverter() required DateTime guncellenmeTarihi,
  }) = _YapiPosYapilandirmasi;

  factory YapiPosYapilandirmasi.fromJson(Map<String, dynamic> json) => _$YapiPosYapilandirmasiFromJson(json);
}
```

> **Çoklu Tahakkuk Dağıtım ve Komisyon Kuralı:** `tahakkukIdleri` birden fazla borç içeriyorsa `sanalPosWebhook`, ödemeyi **`sonOdeme` artan (en eski vade önce)** sırasıyla tek Transaction içinde tahakkuklara dağıtır (artan tutar `AvansBakiye`'ye aktarılır). Farklı `FonTuru` borçları tek sepette ödenmişse ve `komisyonYapidanKesilsinMi == true` ise `komisyonKurus` Largest Remainder kuralıyla ilgili fonlara paylaştırılır: `sanalPosWebhook` tek transaction'da (1) borç tahsilatını (`tutarKurus`) banka cüzdanına giriş yazar, (2) `kategoriKodu: 'sanal_pos_komisyonu'` gider tahakkuku + aynı banka cüzdanından `komisyonKurus` gider tahsilatı yazar ve gider tahsilatı id'lerini **`komisyonTahsilatIdleri`** alanında ayrı tutar (borç `olusanTahsilatIdleri` ile karıştırılmaz); böylece banka cüzdanında net hesaba geçen tutarla (`tutarKurus - komisyonKurus`) tam uyum sağlanır. **Çift Ödeme Koruması (Backend):** `sanalPosOdemeBaslat`, transaction içinde seçilen `tahakkukIdleri`ni **artan sırada (`ORDER BY id`) `SELECT id FROM tahakkuklar WHERE id = ANY($1) FOR UPDATE`** ile kilitler; herhangi biri için son `15 dakika` içinde `durum IN ('baslatildi', 'isleniyor')` olan aktif bir `OdemeNiyeti` varsa yeni ödeme başlatmayı `409 AKTIF_ODEME_VAR` ile engeller. **Önemli:** Para karttan zaten çekildiği için `sanalPosWebhook` komisyon gideri kaydında `ekButceLimiti` ve eksik `AltButce` kontrolünden muaftır (`BUTCE_LIMITI_ASILDI` nedeniyle webhook asla geri alınmaz). Webhook ulaştığında hedef tahakkukların tamamı başka bir kanalla zaten kapatılmışsa (`aktifMi == false`), ödeme reddedilmez; tutar aynı transaction içinde doğrudan ilgili `fonTuru`'na ait `AvansBakiye` havuzuna aktarılır ve yöneticiye uyarı düşülür. Herhangi bir teknik hatada tüm Transaction geri alınır ve webhook idempotency anahtarıyla güvenle yeniden denenir.
>
> **İade ve Chargeback Akışı:** Sağlayıcıdan `iadeEdildi`, `kismiIadeEdildi` veya `chargeback` webhook’u geldiğinde **kalıcı `odeme_iade_hareketleri` (`UNIQUE (odeme_niyet_id, saglayici_iade_id)`)** tablosu ve `odeme_niyetleri` (`saglayiciIslemId` + `durum` + `iadeEdilenTutarKurus`) üzerinden idempotency sağlanır (`idempotency_keys` 90 gün sonra temizlense veya aynı kısmi iade webhook'u tekrar gönderilse bile çift tersleme kesin olarak önlenir). `iadeEdilenTutarKurus` güncellenir, ilgili `olusanTahsilatIdleri` kayıtları `tahsilatDuzelt` / kontrollü düzeltme mantığıyla kısmi veya tam olarak terslenir (cüzdan bakiyesi düşülür, kapatılan tahakkuk yeniden aktif edilir). Sağlayıcı `komisyonKurus` tutarını iade etmiyorsa bu tutar yapı gideri olarak bırakılır; iade edilen tutarla net cüzdan mutabakatı korunur. Ödeme makbuzunda `Borç Tutarı + Komisyon (varsa) + Taksit Vade Farkı = Karttan Çekilen Toplam` satırları ayrı gösterilir; kısmi iadede `vadeFarkiKurus` iade davranışı seçilen sağlayıcının sözleşmesine göre yürütülür. İlgili ödemeden doğan `AvansBakiye` daha önce **tüketilmişse** avans negatife düşürülmez; kalan fark sakine aynı `fonTuru`, `bolumId` ve `sorumluKisiId` ile yeni bir `kategoriKodu: 'iade_borcu'` tahakkuku olarak açılır (bütçe dışı dengeleme kalemidir; `AltButce.tahakkukEdenKurus` tutarını yapay şişirmez). Tüm adımlar `denetim_kayitlari`na yazılır.

### FİNANSAL MUTABAKAT VE BÜTÜNLÜK KONTROLÜ (RECONCILIATION)

Her gece faiz cron-job’u sonrası yapı bazlı fan-out ile salt-okunur bir **mutabakat doğrulama görevi (`finansalMutabakatKontrolCron`)** çalışır ve aşağıdaki muhasebe değişmezlerini denetler:
1. **Tahakkuk Bütünlüğü (TL Kuruş):** `tutarKurus + (faiz?.tutarKurus ?? 0) - (faiz?.silinenGecikmeFaizKurus ?? 0) + (faiz?.temerrutTutarKurus ?? 0) - (faiz?.silinenTemerrutFaizKurus ?? 0) - sum(anaparadanDusenKurus + faizdenDusenKurus + temerrutFaizdenDusenKurus) == guncelBakiyeKurus` ve `guncelBakiyeKurus == guncelAnaparaKurus + (faiz?.guncelBakiyeKurus ?? 0) + (faiz?.guncelTemerrutBakiyeKurus ?? 0)`
2. **Tahsilat Dağılımı (TL Kuruş):** `anaparadanDusenKurus + faizdenDusenKurus + temerrutFaizdenDusenKurus + avansaAktarilanKurus == tutarKurus`
3. **Cüzdan Bakiyesi:**
   - **Gerçek cüzdanlar (`nakit`, `banka`, `kredi`, `krediKarti`):** Yalnızca `yontem != TahsilatYontemi.mahsup` olan tahsilatlar ile `cuzdan_transferleri` (virman ve `fonTransferiOlustur`) hareketleri dahil edilir:
     - `CuzdanTuru.varlik`: `acilisBakiyeKurus + sum(girenGercekTahsilatlar) - sum(cikanGercekTahsilatlar) + sum(girenTransferler) - sum(cikanTransferler) == cuzdan.guncelBakiyeKurus`
     - `CuzdanTuru.borc`: `acilisBakiyeKurus - sum(girenGercekTahsilatlar) + sum(cikanGercekTahsilatlar) - sum(girenTransferler) + sum(cikanTransferler) == cuzdan.guncelBakiyeKurus` *(borç bakiyesi eksi değil mutlak borç olarak izlenir; harcama borcu artırır, ödeme/transfer borcu azaltır)*
   - **`genel_${yapiId}_${aktorId}` cüzdanları:** Yalnızca karşılıklı alacak/borç kapatma niteliğindeki `yontem == TahsilatYontemi.mahsup && mahsupTipi == MahsupTipi.karsilikliMahsup` hareketleriyle (`MahsupTipi.tersKayit` ve `MahsupTipi.avansMahsup` hariç tutularak; `acilisBakiyeKurus + sum(girenMahsup) - sum(cikanMahsup) == cuzdan.guncelBakiyeKurus`) doğrulanır; çift sayım ve sahte uyarı önlenir.
4. **Avans Havuzu:** `sum(avans_hareketleri.tutarKurus) == avans_bakiyeleri.bakiyeKurus`
5. **Bütçe Özeti Bütünlüğü (`butceOzet`):** Aktif döneme ait, `acilis_devri_mi = false AND butce_disi_mi = false` (aynı dönem ters kayıtlarıyla netlenmiş) `tahakkuklar` toplamı ile `alt_butceler.tahakkuk_eden_kurus` ve `butceler.istatistikler.tahakkuk_eden_*` değerleri kuruşuna kadar eşit olmalıdır.

Sapma tespit edildiğinde kayıt otomatik değiştirilmez; Supabase **`mutabakat_uyarilari`** tablosuna kritik uyarı yazılarak yönetici ve sistem sorumlusu bilgilendirilir.

```dart
enum MutabakatUyariTipi { tahakkukBakiye, tahsilatDagilim, cuzdanBakiye, avansBakiye, butceOzet }

enum MutabakatUyariDurumu { acik, inceleniyor, cozuldu }

@freezed
class MutabakatUyarisi with _$MutabakatUyarisi {
  const factory MutabakatUyarisi({
    @Default(1) int schemaVersion,
    required String id,
    required String yapiId,
    required MutabakatUyariTipi tip,
    required String ilgiliTablo,
    required String ilgiliKayitId,
    required int beklenenDegerKurus,
    required int bulunanDegerKurus,
    required int farkKurus,
    required MutabakatUyariDurumu durum,
    String? aciklama,
    @TimestampConverter() required DateTime olusturulmaTarihi,
    @OptionalTimestampConverter() DateTime? cozulmeTarihi,
  }) = _MutabakatUyarisi;

  factory MutabakatUyarisi.fromJson(Map<String, dynamic> json) => _$MutabakatUyarisiFromJson(json);
}
```

### STANDART YASAL ÇIKTILAR VE RAPORLAR

Uygulama aşağıdaki resmi çıktıları PDF ve Excel formatında üretir:
- **KMK Uyumlu İşletme Defteri:** Tarih sıralı gelir-gider, belge/açıklama ve kümülatif bakiye dökümü.
- **Kat Maliki / Bölüm Hesap Ekstresi:** Anapara, gecikme faizi, temerrüt faizi ve tahsilatların ayrı satırlarda izlendiği bakiye özeti.
- **Dönem Gelir-Gider Özeti:** `AltButce` öngörülen–gerçekleşen–kalan karşılaştırması.
- **İcra / Ödeme Emri Dökümü:** Avukata teslim edilmek üzere anapara, gecikme faizi (`faizOrani`) ve yasal takip sonrası temerrüt faizinin (`yasalTemerrutFaizOrani`) ayrı kalemlerde hesaplandığı döküm.

---

## YAN UNSURLAR

### ALT BÜTÇE

Alt bütçe veri modeli hem işletme projelerinin hem de bütçenin alt veri modelidir. Yapılar açısından (yönetici açısından değil) gelir ve gider kalemlerini ifade eder. Tahakkukla aynı kategorik etiketleri ve dağıtım modelini taşır.

> **Basitleştirilmiş Kalan Mantığı ve İsim Ayrımı:** "Giderlerde azalır, gelirlerde artar" şeklindeki işaret karmaşasını önlemek için `AltButce` üzerinde `miktarKurus` (öngörülen bütçe/hedef) ve **`tahakkukEdenKurus`** (0’dan başlayıp hem gelirde hem giderde tahakkuk ettikçe **her zaman artan** tutar) tutulur. `Istatistikler.gerceklesen*Kurus` ise fiili **tahsilat** tutarını ifade eder; iki kavram aynı kelimeyle karıştırılmaz. Kalan miktar tek bir formülle hesaplanır:
> **`kalanKurus => miktarKurus - tahakkukEdenKurus`**
> - Gider kalemi (ör. Elektrik `miktar: 100.000 ₺`): `20.000 ₺` fatura tahakkuk edince `tahakkukEdenKurus = 20.000 ₺`, `kalanKurus = 80.000 ₺` (kalan harcama hakkı).
> - Gelir kalemi (ör. Ortak alan kira `miktar: 100.000 ₺`): `20.000 ₺` kira tahakkuk edince `tahakkukEdenKurus = 20.000 ₺`, `kalanKurus = 80.000 ₺` (kalan gelir hedefi). Bütçe aşılırsa/hedef geçilirse `kalanKurus` negatif görünerek sapmayı anında gösterir.

```dart
enum IslemTipi { gelir, gider }

enum DagitimModeli { esit, arsaPayi, metrekare, bulunduguKatMin, bulunduguKatMax }

enum FonTuru { isletme, yedekAkce, demirbas, kidemTazminati }

@freezed
class AltButce with _$AltButce {
  const AltButce._();

  const factory AltButce({
    required String id, // Alt bütçe kaleminin tekil id'si (Tahakkuk.altButceId eşleştirmesi için)
    required IslemTipi tip, // Gelir mi yoksa gider mi öngördüğü bilgisi
    @Default(FonTuru.isletme) FonTuru fonTuru, // Normal işletme bütçesi ile KMK yedek akçe/demirbaş/kıdem fonlarını ayırır
    required String kategori, // Görünen kategori adı (Örn: "Elektrik", "Aidat")
    required String kategoriKodu, // Normalize anahtar (Örn: "elektrik", "aidat" — yazım/harf farkı kaynaklı çift kalemi önler)
    required int miktarKurus, // Kategoriye ayrılmış öngörülen bütçe/hedef miktarı (kuruş)
    @Default(0) int tahakkukEdenKurus, // Tahakkuk ettikçe hem gelir hem gider için her zaman artan tutar (kuruş)
    required DagitimModeli dagitimModeli, // Paydaşlar arasındaki dağıtım kuralı
  }) = _AltButce;

  int get kalanKurus => miktarKurus - tahakkukEdenKurus;

  factory AltButce.fromJson(Map<String, dynamic> json) => _$AltButceFromJson(json);
}
```

> **Rezerve `kategoriKodu` Sözlüğü:** Sistem tarafından özel muhasebe mantığıyla işlenen sabit kategori kodları:
> - `icra_masrafi`: `davaId` bağlı icra/dava giderleri (tahsilatta faiz ve anaparadan önce düşülür).
> - `avans_iadesi`: `avansIadeEt` ile sakine yapılan nakit/havale avans iadesi (bütçe dışı dengeleme kalemi).
> - `iade_borcu`: Sanal POS iade/chargeback sonrası tüketilmiş avans farkını sakine yeniden borçlandırma kalemi (bütçe dışı dengeleme kalemi).
> - `sanal_pos_komisyonu`: `komisyonYapidanKesilsinMi == true` durumunda yapıya yansıtılan Sanal POS kesintisi (`BUTCE_LIMITI_ASILDI` muafiyetiyle kaydedilir).

Alt bütçeler işletme projelerinden bütçe nesnesine aktarılır ve o andan sonra bütçe nesnesi üzerinde güncellenir. İşletme projesinde ilk oluşturulduğu haliyle kalır. Ek işletme projesi geldiğinde aynı `(tip, fonTuru, kategoriKodu, dagitimModeli)` kombinasyonuna sahip alt bütçe varsa `miktarKurus` üzerine eklenir, yoksa yeni satır olarak listeye eklenir.

> **Fon Harcama Kısıtı:** `yedekAkce`, `demirbas` ve `kidemTazminati` fonlarına ayrılan tutarlar, rutin `isletme` giderleri için harcanamaz; yalnızca ilgili `FonTuru` etiketli (`tahakkuk.fonTuru == cuzdan.fonTuru == tahsilat.fonTuru`) ve gerekirse `tahakkuk.kararId` dayanağı olan tahakkuk/tahsilatlardan düşülebilir.
>
> **Ek Bütçe Limiti (`ekButceLimiti`) Kuralı:** `tahakkukOlustur` ve `topluBorclandirmaOlustur` sırasında `alt_butce.tahakkuk_eden_kurus + tutarKurus > alt_butce.miktar_kurus * (1 + ekButceLimiti / 100)` aşımı oluşursa (`ekButceLimiti > 0`), `kararId` sağlanmamışsa ve `kararOnaysizOnaylandiMi != true` ise istemciye yumuşak onay gerektiren **`409 BUTCE_LIMITI_ASILDI`** uyarısı döner. Kullanıcı uyarı onay kutusunu işaretleyip `kararOnaysizOnaylandiMi = true` gönderdiğinde (veya `kararId` sağladığında) işlem kaydedilir; `kararId` yoksa `denetim_kayitlari.yeni_ozet.kararDurumu = 'onaysiz'` yazılır.

### İŞLETME PROJESİ

KMK gereğince her yapının en az bir işletme projesi olmak zorundadır. Aynı dönem içinde birden fazla (ek) işletme projesi de olabilir. Tüm işletme projeleri yapı içinde `Butce` nesnesinde toplanıp temsil edilir.

İşletme projeleri Supabase **`isletme_projeleri`** tablosunda tutulur ve `yapiId` ile bağlı oldukları yapıyı referans alır.

```dart
@freezed
class IsletmeProjesi with _$IsletmeProjesi {
  const factory IsletmeProjesi({
    @Default(1) int schemaVersion,
    required String id, // İşletme projesinin benzersiz id
    String? kararId, // Dayandığı genel kurul / yönetim kurulu kararı id'si (faizOrani ve bütçe değişikliklerinde izlenebilirlik)
    @Default(false) bool kesinlestiMi, // İmzalanıp yürürlüğe girdi mi?
    @Default(false) bool ekMi, // Asıl mı yoksa dönem içi ek işletme projesi mi?
    @Default(false) bool geciciMi, // Yıl başında genel kurul henüz yapılmadıysa önceki yıl kalemleriyle açılan geçici bütçe mi?
    @TimestampConverter() required DateTime donemBaslangici,
    @TimestampConverter() required DateTime donemBitisi,
    @Default(1) int aidatGunu, // Ayın hangi günü ödeneceği (1–31)
    @Default(5) int sonOdemeMusadesi, // Vade gününden sonra tanınacak ekstra gün sayısı
    @Default(5.0) double faizOrani, // Geciken ödemelere uygulanacak aylık basit faiz oranı (%)
    double? yasalTemerrutFaizOrani, // Yasal takip halinde uygulanacak aylık temerrüt faiz oranı (%)
    double? ekButceLimiti, // % olarak ek bütçe sınırı (Örn: 25.0). Null değilse butce.ekButceLimiti güncellenir.
    @Default([]) List<AltButce> altButceleri, // Kategorik alt bütçelerin listesi
    String? detaylar,
    String? resmiPdfPath, // İmzalı işletme projesinin Storage object path'i
    required String yapiId,
    required String yapiAdi, // Üst yapı: kendi adı; alt yapı: üst yapı + kendi adı
    required String yoneticiId,
    required bool aktifMi,
    @TimestampConverter() required DateTime olusturulmaTarihi,
    @OptionalTimestampConverter() DateTime? guncellenmeTarihi,
    @OptionalTimestampConverter() DateTime? kesinlesmeTarihi,
    @OptionalTimestampConverter() DateTime? silinmeTarihi, // Yalnızca kesinleşmemiş taslaklar için soft-delete
  }) = _IsletmeProjesi;

  factory IsletmeProjesi.fromJson(Map<String, dynamic> json) => _$IsletmeProjesiFromJson(json);
}
```

### İSTATİSTİKLER

Finansal istatistikleri başta `Butce` ve `Cuzdan` olmak üzere çeşitli yerlerde takip etmek için kullanılır. **Gecikmiş tutarlara faiz dahil edilmez;** gecikme ve temerrüt faizleri kendi ayrı alanlarında izlenir.

```dart
@freezed
class Istatistikler with _$Istatistikler {
  const factory Istatistikler({
    // Anapara bazlı tahakkuk / tahsilat / gecikme (FAİZ HARİÇ)
    @Default(0) int tahakkukEdenGelirlerKurus,
    @Default(0) int tahakkukEdenGiderlerKurus,
    @Default(0) int gerceklesenGelirlerKurus,
    @Default(0) int gerceklesenGiderlerKurus,
    @Default(0) int devirTahsilatGelirKurus, // Önceki dönemden devreden açık tahakkuklara ve acilisDevriMi borçlarına bu dönemde yapılan tahsilatlar (gerceklesen > tahakkukEden yanılgısını önler; ilgili tahakkuk vadesi geçmişse gecikmis* sayaçlarını da düşürür)
    @Default(0) int devirTahsilatGiderKurus,
    @Default(0) int gecmisDonemDuzeltmeGelirKurus, // Arşivlenmiş dönem gelir tahakkuklarına bu dönemde uygulanan ters kayıt net azaltıcı farkı (negatif tamsayı)
    @Default(0) int gecmisDonemDuzeltmeGiderKurus, // Arşivlenmiş dönem gider tahakkuklarına bu dönemde uygulanan ters kayıt net azaltıcı farkı (negatif tamsayı)
    @Default(0) int gecikmisGelirlerKurus, // Sadece vadesi geçmiş anapara (devreden açık gecikmişlerle başlatılır)
    @Default(0) int gecikmisGiderlerKurus, // Sadece vadesi geçmiş anapara (devreden açık gecikmişlerle başlatılır)

    // Faiz bazlı ayrı istatistik alanları
    @Default(0) int tahakkukEdenFaizGelirleriKurus,
    @Default(0) int tahakkukEdenFaizGiderleriKurus,
    @Default(0) int gerceklesenFaizGelirleriKurus,
    @Default(0) int gerceklesenFaizGiderleriKurus,

    // Adet sayaçları
    @Default(0) int tahakkukEdenGelirSayisi,
    @Default(0) int tahakkukEdenGiderSayisi,
    @Default(0) int gerceklesenGelirSayisi, // Tamamen kapanan tahakkuk adedi
    @Default(0) int gerceklesenGiderSayisi, // Tamamen kapanan tahakkuk adedi
    @Default(0) int gecikmisGelirSayisi, // Vadesi geçmiş aktif tahakkuk adedi
    @Default(0) int gecikmisGiderSayisi, // Vadesi geçmiş aktif tahakkuk adedi
  }) = _Istatistikler;

  factory Istatistikler.fromJson(Map<String, dynamic> json) => _$IstatistiklerFromJson(json);
}
```

### BÜTÇE

Her dönemde her yapı için yalnızca bir aktif `Butce` kaydı Supabase **`butceler`** / **`alt_butceler`** tablolarında tutulur ve dönem bitiminde **`eski_butceler`** tablosuna arşivlenir. (Tek kaynak Supabase'dir; Supabase PostgreSQL `Yapi` dokümanında bütçe kopyası tutulmaz.)

> **Dönem Kapanışı Hatırlatma, Geçici Bütçe ve İşlem Kilidi Kuralı:** `donemBitisi` tarihine **30, 7 ve 1 gün** kala ve dönem bittiğinde yöneticiye otomatik `bildirim_kuyrugu` hatırlatması ile uygulama içi uyarı bandı gösterilir. `bugun > butce.donemBitisi` olduğu halde yönetici `donemKapatVeArsivle` işlemini henüz tetiklememişse, o yapı için **yalnızca geçmişe dönük / kapanmamış döneme ait** (`zamani <= butce.donemBitisi` olan düzeltme, ters kayıt, mevcut açık tahakkukların tahsilatı ve `tahsilatDuzelt`) işlemler serbesttir; **yeni dönem tarihli** tahakkuk, toplu borçlandırma ve periyodik üretim (`periyodikTahakkukUretCron` dahil) **`DONEM_KAPATILMADI`** hatasıyla bloke edilir. **Yıl Başı Onaysız Geçici Bütçe Akışı:** Genel kurul henüz yapılmamışsa (ör. Ocak–Mart), yönetici `donemKapatVeArsivle` sihirbazında önceki dönem bütçe kalemlerinden **`geciciMi: true`** işletme projesi üreterek yeni dönemi açabilir ve aidat tahakkuku yapabilir; asıl işletme projesi kesinleştiğinde `ekMi: true` / fark mahsubu ile bütçe güncellenir.

```dart
@freezed
class Butce with _$Butce {
  const factory Butce({
    @Default([]) List<AltButce> altButceleri, // Geçerli dönemdeki tüm işletme projelerinin alt bütçeleri
    @Default(5.0) double faizOrani, // Geciken ödemelere uygulanacak aylık basit faiz oranı (%)
    double? yasalTemerrutFaizOrani, // Yasal takip aylık temerrüt faiz oranı (%)
    @Default(1) int aidatGunu,
    @Default(5) int sonOdemeMusadesi,
    @TimestampConverter() required DateTime donemBaslangici,
    @TimestampConverter() required DateTime donemBitisi,
    @Default(0.0) double ekButceLimiti, // % olarak ek bütçe sınırı
    required Istatistikler istatistikler,
  }) = _Butce;

  factory Butce.fromJson(Map<String, dynamic> json) => _$ButceFromJson(json);
}

/// Arşiv tablosu (Supabase): eski_butceler
@freezed
class EskiButce with _$EskiButce {
  const factory EskiButce({
    @Default(1) int schemaVersion,
    required String donemId, // Örn: "2026" veya "2026-01_2026-12"
    required String yapiId,
    required Butce butce,
    @TimestampConverter() required DateTime arsivlenmeTarihi,
    required String arsivleyenKullaniciId,
  }) = _EskiButce;

  factory EskiButce.fromJson(Map<String, dynamic> json) => _$EskiButceFromJson(json);
}
```

### CÜZDAN

Her yapının, bölümün veya kişinin standart olarak **`genel`** tipinde bir cüzdanı vardır ve tahakkuklar varsayılan olarak bu cüzdanı referans alır. Kullanıcı isterse ek cüzdanlar (`nakit`, `banka`, `kredi`, `krediKarti`) oluşturup tahsilatlarda seçebilir.

```dart
enum CuzdanTip { genel, nakit, banka, kredi, krediKarti }

enum CuzdanTuru { varlik, borc }

@freezed
class Cuzdan with _$Cuzdan {
  const factory Cuzdan({
    @Default(1) int schemaVersion,
    required String id, // Varsayılan genel cüzdan için yapı bazlı izole: "genel_${yapiId}_${aktorId}" (çoklu yapıda veri sızıntısı ve çakışmayı önler)
    required String yapiId, // Zorunlu yapı ekseni (Supabase RLS ve çoklu yapı izolasyonu için)
    required String aktorId,
    required TarafTuru aktorTuru,
    required String aktorunGorunenAdi,
    required String gorunenAd, // Örn: "Genel" veya "Ziraat Ümraniye Şube Vadesiz"
    required CuzdanTip tip,
    required CuzdanTuru tur, // varlik: giren artı/çıkan eksi; borc: harcama artı/ödeme eksi (mutlak borç tutarı)
    @Default(FonTuru.isletme) FonTuru fonTuru, // Yedek akçe, demirbaş veya kıdem fonu cüzdan ayrımı
    @TimestampConverter() required DateTime olusturulmaTarihi,
    required bool aktifMi,
    @Default(0) int acilisBakiyeKurus, // Sisteme devir/açılış bakiyesi (mutabakat başlangıç noktası)
    @Default(0) int guncelBakiyeKurus, // Anlık güncel net bakiye (kuruş)
    required Istatistikler istatistikler, // Gerçek cüzdanlarda yalnızca gerceklesen*Kurus, gerceklesenFaiz*Kurus ve gerceklesen*Sayisi alanları güncellenir; tahakkuk/gecikme alanları çift sayımı önlemek için yapı Butce.istatistikler üzerinde izlenir.
  }) = _Cuzdan;

  factory Cuzdan.fromJson(Map<String, dynamic> json) => _$CuzdanFromJson(json);
}
```
