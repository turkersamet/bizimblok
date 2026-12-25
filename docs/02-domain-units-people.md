# 02 — Birimler, Kişiler, Operasyon ve Hukuk Modelleri

> Tüm koleksiyon/tablo modelleri **Supabase PostgreSQL**'de tutulur. Alt yapı/üst yapı, kişi/rol ve operasyonel ilişkiler tek ACID veritabanında yabancı anahtarlarla (FK) doğrulanır.

---

## 1. Ortak Yardımcı Modeller

- **`Adres`:** `il`, `ilce`, opsiyonel `mahalle`, `caddeSokak`, `disKapiNo`, `postaKodu`, `acikAdres`, `enlem`, `boylam`.
- **`BankaHesabi`:** Hem `yapilar.banka_hesaplari` (PDF/IBAN gösterimi) hem `kisiler.ibanlari` için ortak model. `ibanNo`: `TR` + 24 rakam (**MOD-97 doğrulaması zorunlu**).
- **`YapiAyarlari`:** `otomatikFaizUygulansinMi`, `otomatikHatirlatmaGonderilsinMi`, `hatirlatmaOncesiGun` (varsayılan `3`), `kiraciyaBorcBildirilsinMi`, `malikeBorcBildirilsinMi`, `otomatikAvansMahsup`. *(Ayrı `basit`/`profesyonel` modu yoktur; tüm kolaylıklar her kullanıcı için açıktır.)*
- **`Sakin`:** `kisiId`, `kisiAdi`, `rolTipi` (`malik`/`kiraci`/`sakin`), `bagliOlduguKisiId?` (`rolTipi == sakin` için bağlı olduğu `malik`/`kiraci` `kisiId`'si zorunlu), `birincilIletisim`, `hisseOrani` (yalnızca `malik`, `double`), `baslangicTarihi`, `bitisTarihi`.

---

## 2. Yapı ve Bölüm (`yapilar`, `bolumler`, `gecmis_sakinler`)

### `Yapi`
- `YapiTipi`: `toplu`, `ana`.
- `YapiTuru`: `site` (`toplu` zorunlu), `blok` (`ana` ve `ustYapiId` zorunlu), `apartman` (`ana`), `tesis` (ikisi de olabilir).
- Önemli alanlar: `id`, `ad`, `ustYapiId?`, `organizasyonId?`, `yoneticiId` (denormalize özet; tek kaynak `kisi_roller`), `bankaHesaplari`, `iletisimKisisiId?`, `adres?`, `arsaPayi?`, `arsaPayda?`, `arsaAlani`, `vergiDairesi?`, `vergiNumarasi?` (opsiyonel, doluysa `10` hane), `dosyaNo?`, `blokSayisi`, `toplamBolumSayisi`, `aktifProjeBitisTarihi?`, `aktifProjeGeciciMi` (`YapiKart`'ta `Geçici Bütçe` rozeti), `aidatBedeliKurus?`, `aramaAnahtarlari`, `ayarlar`, `aktifMi`.
- *(Not: Tek veritabanı Supabase olduğu için `gecikmisAlacakKurus`, `gecikmisBorcKurus`, `acikTalepSayisi`, `aktifDavaSayisi` gibi özetler SQL `VIEW` / indeksli `SUM` veya trigger ile sapmasız hesaplanır; `sonFinansalSurum` yarışı yoktur.)*

### `Bolum`
- `BolumTipi`: `daire`, `isYeri`, `ticariOrtakAlan`.
- `DolulukDurumu`: `dolu`, `bos`, `tadilatta`.
- Önemli alanlar: `id`, `yapiId`, `bolumNumarasi` (yapı içinde tekil, `> 0`), `kapiNumarasi?`, `tasinmazNo?`, `arsaPayi` (`> 0`), `arsaPayda?`, `tip`, `kat?`, `alanNet?`, `alanBrut?`, `odaSayisi?`, `iletisimKisisiId?`, `varsayilanBorcSorumluMalikId?`, `plakaBilgileri` (normalize), `dolulukDurumu`, `aidatBedeliKurus`, `aktifMi`.
- **Hisse Kuralı:** Aktif maliklerin `hisseOrani` toplamı `(toplam - 1.0).abs() <= 0.001` ile doğrulanır (v1.0'da tek model alanı `double hisseOrani`dır).
- **Ayrık Rol Kuralı:** Aynı `kisiId` aynı bölümde aynı anda `aktifMalikler`, `aktifKiracilar` ve `aktifHaneHalki` listelerinden birden fazlasında yer alamaz.
- **Yaşam Döngüsü & Rezervasyon Önceliği:**
  - Bölüm satışı veya kiracı çıkışı (`rolSenkronizeEt` / `kistelyevmDuzelt`) sırasında ilgili eski sakin/kiracıya bağlı `aktifHaneHalki` (`sakin`) kayıtları otomatik olarak `gecmis_sakinler` tablosuna arşivlenip yetkilerden çıkarılır.
  - Kiraya verilmiş bölümde (`aktifKiracilar.isNotEmpty`) ortak alan rezervasyon talebi yalnızca aktif `kiraci` ve ona bağlı `sakin` tarafından açılabilir (`malik` ve eski `sakin` kapalıdır).

---

## 3. Kişi, İletişim, Tanımlayıcı, Rol, Kullanıcı & Davet

### `Kisi` (`kisiler`) ve `KisiHassasVeri` (`kisi_hassas_veriler`)
- `KisiTipi`: `gercek`, `tuzel` (tüzelde `resmiAdi`, `vergiNumarasi` 10 hane, `vergiDairesi` zorunlu).
- **TCKN (`kimlikNo`)** ana `kisiler` tablosunda değil, ayrı korumalı `kisi_hassas_veriler` tablosunda tutulur (`hukukiSaklama` bayrağı dahil).
- **Çoklu Yapı Global Profil Koruması:** Doğrulanmış global `Kisi` kayıtlarında `adi` ve `Iletisim` güncellemelerini yalnızca kişinin kendisi (veya onaylı davet akışı) yapabilir. Tüzel olmayan şahıs `tedarikci`/`avukat` başka bir sitede `malik` ise ticari unvan/tabela adı global `Kisi.adi` yerine yapı içi yerel `cariGorunenAd` / `kisi_roller.aciklama` alanında tutulur.

### `Iletisim` (`iletisimler`) & `KisiTanimlayici` (`kisi_tanimlayicilar`)
- `IletisimTipi`: `cepTel`, `eposta`, `isTel`, `evTel`, `instagram`, `facebook`, `website`. `ticariIletiIzni` (İYS izni, borç bilgilendirmesinden ayrıdır).
- `TanimlayiciTipi`: `telefon`, `eposta`, `google`, `apple`. Doğrulanmış: `'telefon_+905551234567'`; yerel/doğrulanmamış: `'yerel_${yapiId}_telefon_+905551234567'`.
- **Hesap Birleştirme (`kisiBirlestir` RPC):** İkinci siteden davet kabulünde mevcut global `kisiId` esas alınır; yerel `kisiId` pasife çekilip `birlestirildi_kisi_id` işaretlenir. Tek Supabase transaction içinde `kisi_birlestirme_log`, `kisi_roller`, `tahakkuklar.sorumlu_kisi_id` (`app.kisi_merge_mode = 'true'`), `avans_bakiyeleri`, **`davalar.avukat_kisi_id`**, **`belgeler.tedarikci_kisi_id`** ve **`talepler.olusturan_kisi_id`/`atanan_gorevli_id`** birleştirilir.

### `KisiRol` (`kisi_roller`)
```dart
enum RolTipi {
  sistemYoneticisi,       // Global: yalnızca sistem_yoneticileri tablosunda
  organizasyonYoneticisi, // Org bazlı: yalnızca organizasyon_yetkileri tablosunda
  yonetici,
  denetci,                // KMK m. 41 bağımsız yapı denetçisi
  temsilci,               // KMK blok temsilcisi (birimTipi == TarafTuru.blok zorunlu!)
  malik,
  kiraci,
  sakin,                  // Hane halkı (finansal erişimi kapalı)
  personel,               // gorevAlani: 'guvenlik' | 'teknik' | 'temizlik' | 'danisma'
  tedarikci,
  avukat,
}
```
- Aynı yapıda birden fazla `gorevAlani` gereken personelde birden fazla `kisi_roller` kaydı oluşturulur; RLS tarafında `gorev_alanlari TEXT[]` olarak birleştirilir.

### `Kullanici` (`kullanicilar`, `kullanici_cihazlari`)
- `KullaniciDurumu`: `onayBekliyor`, `aktif`, `askiyaAlindi`, `engellendi`, `silindi`.
- `kvkkOnaylandiMi`, `kullanimKosullariOnaylandiMi`, `aydinlatmaVersiyonu`, `acikRizaVersiyonu`, `hukukiOnayTarihi`, `tercihler` (`dil`, `tema`, `push/sms/eposta`).
- `kullanici_cihazlari`: `cihazId`, `fcmToken`, `platform` (`ios`/`android`/`web`), `sonGuncellemeTarihi`. (`UNREGISTERED` dönen tokenlar otomatik temizlenir.)

### `KisiDavet` (`kisi_davetler`)
- `DavetDurumu`: `bekliyor`, `kabulEdildi`, `iptalEdildi`, `zamaniDoldu`.
- `davetKoduHash` (SHA-256; düz metin saklanmaz), `maxDenemeSayisi = 5`, **`7 gün`** geçerlilik. Aynı hedefe yeni davet gelirse önceki `bekliyor` davetler `iptalEdildi` olur.
- Deep-link kodu `?code=` yerine URL fragment **`#code=`** ile taşınır ve okuma sonrası `history.replaceState` ile temizlenir.

---

## 4. Operasyon, Hukuk, Kararlar & Bildirimler

- **Talep / Arıza (`talepler`, Faz 1):** `TalepDurumu`: `acik → inceleniyor → islemde → cozuldu → kapatildi`. `TalepOncelik`: `dusuk`, `normal`, `yuksek`, `acil`. `temsilci` blok notları ayrı tablo yerine `talepler` içinde **`kategori = 'blok_notu'`** olarak izlenir (`acik` / `yanitlandi` / `kapatildi` durum akışı). Çözüm/masraf doğduğunda `tahakkuk_id` bağlanır; `fatura_path` ve `mazeret_notu` opsiyonel. `max 5 foto (5 MB/foto)`. Malzeme/dış masraf yoksa `personel` için iş tamamlama fotoğrafı **opsiyoneldir**.
- **Dava / Hukuk (`davalar`, Faz 3):** `DavaDurumu`: `hazirlik`, `icraTakibi`, `davaAcildi`, `istinaf`, `sonuclandi`, `tahsilEdildi`, `reddedildi`, `feragat`, `sulh`. Tek PostgreSQL transaction içinde açılışta bağlı `tahakkuklar`a `yasal_takip_baslangic_tarihi`, `yasal_temerrut_faiz_orani` ve `dava_id` yazılır (artık çapraz DB senkron durumu gerekmez!). `reddedildi`/`feragat`/`sulh` kapanışında `yasal_takip_bitis_tarihi` set edilip temerrüt durdurulur.
- **Karar Defteri (`kararlar`, Faz 1/3):** `KararTuru`: `genelKurul`, `olaganustuGenelKurul`, `yonetimKurulu`, `denetimKurulu`, `temsilcilerKurulu`. `kararNo` yapı içinde tekil; `resmiPdfPath` max `10 MB`.
- **Duyuru (`duyurular`, Faz 1):** `hedefBolumIdleri` boş ise tüm yapı. `gecerlilikBitisi >= yayinTarihi`.
- **Blok Notu (`talepler`, `kategori = 'blok_notu'`) & Denetim Şerhi (`denetim_serhleri`, Faz 3):** Ayrı `blok_notlari` tablosu yerine `talepler` üzerinden tek akışta takip edilir; `denetci` append-only inceleme şerhi `denetim_serhleri` tablosundadır.
- **Bildirim Kuyruğu (`bildirim_kuyrugu`):** `BildirimKanali`: `push`, `sms`, `eposta`. `BildirimDurumu`: `sirada`, `gonderildi`, `basarisiz`, `atlandi`.
  - **Tekilleştirme:** `dedupeKey` (`UNIQUE`: `"${olay}_${kanal}_${hedefKisiId}_${referansId ?? planlananGun}"`).
  - **`BildirimOlayi`:** `vadeHatirlatma`, `gecikmeUyarisi`, `odemeAlindi`, `odemeBildirimiAlindi`, `odemeBildirimiOnaylandi`, `odemeBildirimiReddedildi`, `faizIndirimiUygulandi`, `davetGonderildi`, `yeniDuyuru`, `donemKapanisiHatirlatma`, `talepDurumDegisti`, `davaAcildi`, `devirTeslimOnayBekliyor`, `belgeSuresiDoluyor`, `anketAcildi`, `rezervasyonKarar`, `abonelikSuresiDoluyor`, `sozlesmeKotaUyarisi`, `mutabakatUyarisi`. *(Tek DB ACID mimarisinde `davaSenkronHatasi` olayı kaldırılmıştır.)*
  - SMS öncesi `organizasyon_sms_bakiyeleri` atomik rezerve edilir; kalıcı başarısızlıkta iade edilir.
- **Devir-Teslim Tutanağı (`devir_teslim_tutanaklari`, Faz 3):** `hazirlaniyor → onayBekliyor → tamamlandi / itirazli`. `cuzdan_bakiyeleri_ozet_kurus`, `fon_bakiyeleri_kurus`. **`7 gün` içinde devreden onay/itiraz vermezse** varsayılan olarak yöneticiye hatırlatma gönderilir ve manuel `"Onay Alınamadı"` işaretlenebilir (`devirOtoItirazAktif` açılırsa otomatik `itirazli` statüsüne çekilip `denetim_kayitlari`na yazılır).
- **Merkezi Denetim İzi (`denetim_kayitlari`, Tüm Fazlar):** Append-only. `kaynak_olusturulma_tarihi` ile eski yönetici dönem RLS sorgusu hızlı çalışır. `eski_ozet` / `yeni_ozet` **allowlist tabanlı `maskSensitiveFields(jsonb)`** filtresinden geçer; `tahsilatDuzelt` / `faizIndirimiUygula` sırasında canlı `cuzdan.guncel_bakiye_kurus` **asla yazılmaz**. `orgYon.` doğrudan müdahalesinde `"orgYoneticiMudahalesi": true`, kendi cari/bölüm/dava işleminde `"kendiIslemiMi": true` yazılır.

---

## 5. Faz 4 (`v1.1+`) Modüler Modeller

- **Sayaç Okuma (`sayac_dagitim_donemleri`, `sayac_okumalari`):** `isiPayOlcer`, `sicakSu`, `sogukSu`, `dogalgaz`, `elektrik`. `ortakPayBps = (ortakPayOrani * 10000).round()`, `ortakPayToplam = ((toplamFaturaKurus * ortakPayBps) + 5000) ~/ 10000` (`HALF_UP`, `BigInt`/`NUMERIC`) + iki ayrı Largest Remainder dağıtımı. `sum(tuketim) == 0` ise %100 ortak payla dağıtılır. Eksik okuma varsa yöneticiye *"Tahmini / Önceki ay ortalaması"* veya *"Bu bölümü geçici hariç tut"* seçeneği sunulur (sonraki ay fark mahsup edilir).
- **Belge Arşivi (`belgeler`):** `yonetimPlani`, `sigortaPolicesi`, `bakimSozlesmesi`, `periyodikRapor`, `sertifika`, `diger`. `uyariOncesiGun` (`1–180`).
- **Genel Kurul / Vekalet & Anket (`genel_kurullar`, `vekalet_kayitlari`, `anketler`, `anket_oylari`):** `anket_oylari` `UNIQUE (anket_id, bolum_id)`. `arsaPayiAgirlikliMi == true` ise `hedefRoller.length == 1 && hedefRoller[0] IN (malik, temsilci)`. *(Varsayılan hafif akış `Anket` + `Karar PDF`tir; dijital hazirun ve vekalet büyük siteler için opsiyoneldir.)*
- **Güvenlik, Plaka & Rezervasyon (`guvenlik_kayitlari`, `ortak_alan_rezervasyonlari`):** `ziyaretciGiris`, `ziyaretciCikis` (`iliskili_kayit_id` ile girişe bağlı), `kargoTeslim`. Plaka sorgu yalnızca `plakaSorgula` RPC (`limit 5`, `30 / dk`, **varsayılan telefon maskeli** + audit-logged *"Numarayı Göster"* veya uygulama içi bildirim). Rezervasyonda çakışma PostgreSQL **`EXCLUDE USING gist`** (`tstzrange`) ile atomik engellenir; `dolulukDurumu == 'tadilatta'` ise yeni rezervasyon kapalıdır.
- **SaaS Organizasyon (`organizasyonlar`, `organizasyon_sms_bakiyeleri`, `sms_kontor_hareketleri`):** `maxYapiSayisi`, `maxBolumSayisi`, `abonelikBitisTarihi` (`15 gün` grace period → sonra yazma salt-okunur; sakin tahsilatları kesintisiz sürer).

<!-- LOSSLESS_REFERENCE_START -->

---

> **Kayıpsız Tam Spesifikasyon ve Dart `@freezed` / `enum` Modelleri:** Aşağıdaki bölümler orijinal şartnameden eksiksiz aktarılmıştır. *(Tek veritabanı notu: Tüm tablolar artık Supabase PostgreSQL üzerindedir; `Supabase PostgreSQL` / `outbox` ifadeleri tarihsel bağlamdır.)*

## Tam Referans — Birimler (Ortak Modeller, Yapı, Bölüm, Geçmiş Sakin)

## ORTAK YARDIMCI MODELLER

```dart
@freezed
class Adres with _$Adres {
  const factory Adres({
    required String il,
    required String ilce,
    String? mahalle,
    String? caddeSokak,
    String? disKapiNo,
    String? postaKodu,
    String? acikAdres,
    double? enlem,
    double? boylam,
  }) = _Adres;

  const Adres._();

  String get tamAdres => [mahalle, caddeSokak, disKapiNo, ilce, il]
      .where((e) => e != null && e.trim().isNotEmpty)
      .join(' ');

  factory Adres.fromJson(Map<String, dynamic> json) => _$AdresFromJson(json);
}

/// Ortak banka hesabı modeli: hem Yapi.bankaHesaplari (resmi çıktı/PDF/IBAN gösterimi) hem Kisi.ibanlari için tek kaynak şema.
/// Canlı bakiye ve para hareketleri yalnızca Supabase `cuzdanlar` tablosunda tutulur.
@freezed
class BankaHesabi with _$BankaHesabi {
  const factory BankaHesabi({
    required String id,
    required String bankaAdi,
    String? subeAdi,
    String? hesapSahibi,
    required String ibanNo, // TR... boşluksuz (26 karakter + MOD-97 doğrulaması zorunlu)
    String? cuzdanId, // Tahsilat takibi için bağlı Cuzdan(CuzdanTip.banka) id'si
    @Default(false) bool varsayilanMi,
    @Default(true) bool aktifMi,
    @OptionalTimestampConverter() DateTime? eklenmeTarihi,
  }) = _BankaHesabi;

  factory BankaHesabi.fromJson(Map<String, dynamic> json) => _$BankaHesabiFromJson(json);
}

@freezed
class YapiAyarlari with _$YapiAyarlari {
  const factory YapiAyarlari({
    @Default(true) bool otomatikFaizUygulansinMi,
    @Default(true) bool otomatikHatirlatmaGonderilsinMi,
    @Default(3) int hatirlatmaOncesiGun,
    @Default(true) bool kiraciyaBorcBildirilsinMi,
    @Default(true) bool malikeBorcBildirilsinMi,
    @Default(true) bool otomatikAvansMahsup, // Yeni tahakkukta kullanılabilir AvansBakiye varsa otomatik mahsup uygula
  }) = _YapiAyarlari;

  factory YapiAyarlari.fromJson(Map<String, dynamic> json) => _$YapiAyarlariFromJson(json);
}

/// Bölüm üzerindeki aktif sakin özeti (birim perspektifi).
/// Geçmiş sakin kayıtları alt koleksiyonda tutulur.
@freezed
class Sakin with _$Sakin {
  const factory Sakin({
    required String kisiId,
    required String kisiAdi,
    required RolTipi rolTipi, // malik, kiraci, sakin
    String? bagliOlduguKisiId, // rolTipi == sakin ise bağlı olduğu malik/kiraci kisiId (ayrılış ve rezervasyon önceliği için zorunlu)
    String? birincilIletisim, // Hızlı gösterim için denormalize telefon/e-posta
    @Default(1.0) double hisseOrani, // Yalnızca RolTipi.malik için anlamlıdır (kiracı/sakin için kullanılmaz)
    @TimestampConverter() required DateTime baslangicTarihi,
    @OptionalTimestampConverter() DateTime? bitisTarihi,
  }) = _Sakin;

  factory Sakin.fromJson(Map<String, dynamic> json) => _$SakinFromJson(json);
}
```

## TEMEL UNSURLAR

> **Çift Perspektifli Senkronizasyon Sözleşmesi (`KisiRol` ↔ `Yapi`/`Bolum` ↔ `yetki_matrisi`):**
> **Tek kaynak (SSOT) `KisiRol` koleksiyonudur.** `Yapi` ve `Bolum` üzerindeki rol listeleri (`yoneticiId`, `temsilciIdleri`, `denetciIdleri`, `gorevliIdleri`, `aktifMalikler`, `aktifKiracilar`, `aktifHaneHalki`) hızlı okuma için denormalize özet, `yapi_yetkileri` ise Supabase RLS projeksiyonudur. Tutarlılığı korumak için tüm rol ekleme, güncelleme ve sonlandırma işlemleri **PostgreSQL ACID Transaction** üzerinden yapılır ve üç katman atomik olarak senkronize edilir.

### YAPI

```dart
enum YapiTipi { toplu, ana }

enum YapiTuru { site, blok, apartman, tesis }

@freezed
class Yapi with _$Yapi {
  @Assert(
    '(tur != YapiTuru.blok && tur != YapiTuru.apartman) || tip == YapiTipi.ana',
    'Blok ve apartman türleri toplu olamaz',
  )
  @Assert(
    'tur != YapiTuru.site || tip == YapiTipi.toplu',
    'Site türü ana olamaz',
  )
  const factory Yapi({
    @Default(1) int schemaVersion,
    required String id,
    required String ad,
    required YapiTipi tip, // toplu: birden fazla blok içerir; ana: doğrudan bölümler içerir
    required YapiTuru tur, // blok ve apartman toplu olamaz; site ana olamaz; tesis ikisi de olabilir
    String? ustYapiId, // Yalnızca blok türünde zorunlu; diğerlerinde null
    String? organizasyonId, // SaaS çoklu yönetim firması bağlantısı (opsiyonel)
    required String yoneticiId, // Birincil/ana yönetici denormalize özeti (tek kaynak: KisiRol / yetki_matrisi; birden fazla aktif `yonetici` atansa dahi v1.0'da tek imza modeli geçerlidir, çift imza v1.1+)
    @Default([]) List<BankaHesabi> bankaHesaplari, // Resmi çıktı/PDF ve IBAN gösterimi içindir; para hareketleri Cuzdan'da tutulur
    String? iletisimKisisiId,
    String? iletisimKisiAdi, // Denormalize özet (Kisi.adi değiştiğinde senkronize edilir)
    Adres? adres,
    int? arsaPayi, // Blok ise üst yapıdaki arsa payı
    int? arsaPayda, // Blok ise üst yapıdaki arsa paydası
    required double arsaAlani, // Resmi tapu arsa alanı
    String? vergiDairesi,
    String? vergiNumarasi,
    String? dosyaNo,
    @Default(0) int blokSayisi, // tip == toplu ise alt blok sayısı (id dizisi tutulmaz)
    @Default(0) int toplamBolumSayisi, // Denormalize toplam bölüm sayısı (toplu yapıda tüm alt blokların toplamı dahil)
    @Default([]) List<String> temsilciIdleri, // tur == blok ise temsilciler
    @Default([]) List<String> denetciIdleri,
    @Default([]) List<String> gorevliIdleri,
    // Aktif bütçe tek kaynak olarak Supabase `butceler` / `alt_butceler` tablolarındadır; eski dönemler `eski_butceler` tablosunda arşivlenir.
    @OptionalTimestampConverter() DateTime? aktifProjeBitisTarihi, // YapiKart kalanGun rozetinin N+1 sorgusuz denormalize kaynağı (aktif IsletmeProjesi.donemBitisi; bütçe dönemi bitişini gösterir, yönetim sözleşmesi bitişinden bağımsızdır)
    @Default(false) bool aktifProjeGeciciMi, // Aktif işletme projesi geciciMi == true ise YapiKart'ta 'Geçici Bütçe' rozeti göstermek için denormalize bayrak
    int? aidatBedeliKurus, // Blok ise üst yapıya ödeyeceği güncel aidat (kuruş)
    @Default([]) List<String> aramaAnahtarlari, // Normalize edilmiş arama tokenları
    // Kart gösterimi için denormalize özet alanlar (tek DB PostgreSQL transaction / trigger ile güncel tutulur; DB↔DB outbox yoktur)
    @Default(0) int gecikmisAlacakKurus, // Faiz hariç vadesi geçmiş alacak (gelir) anapara toplamı (Istatistikler.gecikmisGelirlerKurus ile uyumlu). Toplu yapıda yalnızca üst yapının doğrudan alacakları tutulur (alt blok bölüm borçları çift sayılmaması için hariçtir).
    @Default(0) int gecikmisBorcKurus, // Faiz hariç vadesi geçmiş borç (gider) anapara toplamı (Istatistikler.gecikmisGiderlerKurus ile uyumlu). Toplu yapıda yalnızca üst yapının doğrudan gider borçları tutulur.
    @Default(0) int acikTalepSayisi,
    @Default(0) int aktifDavaSayisi,
    required YapiAyarlari ayarlar,
    @Default(true) bool aktifMi,
    @TimestampConverter() required DateTime olusturulmaTarihi,
    @OptionalTimestampConverter() DateTime? guncellenmeTarihi,
    @OptionalTimestampConverter() DateTime? silinmeTarihi,
    @OptionalTimestampConverter() DateTime? kurulusTarihi,
  }) = _Yapi;

  factory Yapi.fromJson(Map<String, dynamic> json) => _$YapiFromJson(json);
}
```

### BÖLÜM

Aktif sakinler (`aktifMalikler`, `aktifKiracilar`, `aktifHaneHalki`) hızlı birim okuması için doğrudan `Bolum` üzerinde tutulur. Süresiz büyüyebilecek geçmiş kayıtlar ise 1 MB doküman limitine çarpmamak için **`yapilar/{yapiId}/bolumler/{bolumId}/gecmis_sakinler`** alt koleksiyonunda saklanır.

```dart
enum BolumTipi { daire, isYeri, ticariOrtakAlan }

enum DolulukDurumu { dolu, bos, tadilatta }

@freezed
class Bolum with _$Bolum {
  const factory Bolum({
    @Default(1) int schemaVersion,
    required String id,
    required String yapiId, // Bağlı olduğu yapının id
    required int bolumNumarasi, // Tapuda yazılı bağımsız bölüm numarası
    String? kapiNumarasi,
    String? tasinmazNo,
    required int arsaPayi,
    int? arsaPayda, // Boş ise Yapi.arsaPayda veya yapıdaki ortak payda esas alınır
    required BolumTipi tip,
    int? kat,
    double? alanNet,
    double? alanBrut,
    int? odaSayisi,
    String? iletisimKisisiId,
    String? iletisimKisiAdi, // Denormalize özet (Kisi.adi değiştiğinde senkronize edilir)
    String? varsayilanBorcSorumluMalikId, // Hisseli mülkiyette (aktifMalikler.length > 1) malik sorumluluğundaki tahakkukların atanacağı varsayılan malik id'si. Null ise backend deterministik fallback uygular: en yüksek hisseOrani sahibi (eşitlikte en eski baslangicTarihi, sonra kisiId) seçilir ve yönetici UI'da uyarı görür.
    @Default([]) List<Sakin> aktifMalikler, // RolTipi.malik kayıtlarında hisseOrani toplamı (toplam - 1.0).abs() <= 0.001 toleransıyla doğrulanır (v1.0'da tek model alanı double hisseOrani'dir; hissePay/hissePayda kullanılmaz). Hisseli pay satışında kalan hisseler yeniden 1.0 toplamına ve varsayilanBorcSorumluMalikId geçerliliğine doğrulanır. Aynı kisiId aynı anda aktifMalikler, aktifKiracilar ve aktifHaneHalki listelerinden birden fazlasında yer alamaz.
    @Default([]) List<Sakin> aktifKiracilar, // aktifMalikler ve aktifHaneHalki ile kesişemez; kiraya verilen bölümde (aktifKiracilar.isNotEmpty) ortak alan rezervasyon yetkisi yalnızca aktif kiracı ve ona bağlı `sakin`e aittir (malik ve eski sakin kapalıdır). Bölüm satışı veya kiracı çıkışı (`rolSenkronizeEt` / `kistelyevmDuzelt`) sırasında ilgili eski sakin/kiracıya bağlı `aktifHaneHalki` kayıtları da otomatik `gecmis_sakinler`e arşivlenip `yetki_matrisi`nden çıkarılır.
    @Default([]) List<Sakin> aktifHaneHalki, // aktifMalikler ve aktifKiracilar ile kesişemez.
    @Default([]) List<String> plakaBilgileri,
    @Default([]) List<String> aramaAnahtarlari, // Normalize edilmiş arama tokenları
    required DolulukDurumu dolulukDurumu,
    required int aidatBedeliKurus, // Güncel aidat bedeli (kuruş)
    // Kart gösterimi için denormalize özet alanlar (tek DB PostgreSQL transaction / trigger ile güncel tutulur)
    @Default(0) int gecikmisBakiyeKurus, // Daima >= 0 (faiz hariç vadesi geçmiş anapara toplamı; Istatistikler.gecikmis* ile uyumlu). Fazla ödeme AvansBakiye'de tutulur.
    @OptionalTimestampConverter() DateTime? enEskiGecikmisSonOdeme, // Gecikme gün sayısı UI'da (bugun - enEskiGecikmisSonOdeme) hesaplanır; gece yazma maliyeti sıfırlanır.
    @Default(0) int acikTalepSayisi,
    @Default(0) int aktifDavaSayisi,
    @Default(true) bool aktifMi,
    @TimestampConverter() required DateTime olusturulmaTarihi,
    @OptionalTimestampConverter() DateTime? guncellenmeTarihi,
    @OptionalTimestampConverter() DateTime? silinmeTarihi,
  }) = _Bolum;

  factory Bolum.fromJson(Map<String, dynamic> json) => _$BolumFromJson(json);
}
```

```dart
/// Geçmiş sakin arşivi: yapilar/{yapiId}/bolumler/{bolumId}/gecmis_sakinler/{kayitId}
@freezed
class GecmisSakinKaydi with _$GecmisSakinKaydi {
  const factory GecmisSakinKaydi({
    @Default(1) int schemaVersion,
    required String id,
    required String yapiId,
    required String bolumId,
    required Sakin sakin,
    String? ayrilmaNedeni, // Örn: "Satış", "Tahliye", "Sözleşme Bitişi"
    @TimestampConverter() required DateTime arsivlenmeTarihi,
  }) = _GecmisSakinKaydi;

  factory GecmisSakinKaydi.fromJson(Map<String, dynamic> json) => _$GecmisSakinKaydiFromJson(json);
}
```

## Tam Referans — Kişiler (Kişi, İletişim, Tanımlayıcı, Rol, Kullanıcı, Davet)

## TEMEL UNSURLAR

### KİŞİ

Platformdaki tüm gerçek ve tüzel kişi kayıtlarını taşıyan ana modeldir. Birim–kişi ilişkileri **kişi perspektifinden** `KisiRol` koleksiyonunda, **birim perspektifinden** ise `Yapi` ve `Bolum` üzerindeki listelerde tutulur ve Supabase Edge Functions tarafından senkronize edilir.

**KVKK ve Pratik Kullanım:**
- `adresi` alanı opsiyoneldir (ör. yalnızca telefonla eklenen sakin veya usta için zorunlu tutulmaz).
- **TCKN (`kimlikNo`)** ana `Kisi` dokümanında **tutulmaz**; opsiyonel olarak ayrı korumalı **`kisi_hassas_veriler/{kisiId}`** koleksiyonunda saklanır ve yalnızca yetkili roller / Supabase Edge Functions erişebilir.

```dart
enum KisiTipi { gercek, tuzel }

@freezed
class Kisi with _$Kisi {
  @Assert(
    'tipi != KisiTipi.tuzel || (vergiNumarasi != null && vergiDairesi != null && resmiAdi != null)',
    'Tüzel kişilerde resmiAdi, vergiNumarasi ve vergiDairesi zorunludur',
  )
  const factory Kisi({
    @Default(1) int schemaVersion,
    required String id,
    required KisiTipi tipi,
    required String adi, // Gerçek: ad soyad; Tüzel: kısa/tabela adı
    String? resmiAdi, // Tüzel: resmi uzun ad
    String? vergiDairesi,
    String? vergiNumarasi,
    String? birincilIletisim, // KisiKart'ta ek sorgu yapmadan gösterim için denormalize özet
    @Default([]) List<String> aramaAnahtarlari, // Normalize edilmiş arama tokenları
    String? yapiId, // Yerel/doğrulanmamış kayıt için kaynak yapı izolasyonu
    @Default([]) List<String> yetkiliYapiIdleri, // RLS tenant izolasyonu için Edge Functions / trigger tarafından güncel tutulan bağlı yapı id'leri
    @Default([]) List<BankaHesabi> ibanlari, // Ortak BankaHesabi modeli kullanılır
    Adres? adresi, // Opsiyonel
    String? fotoPath,
    @Default(true) bool aktifMi,
    String? birlestirildiKisiId, // Çoklu site davet birleştirmesinde pasife çekilen yerel kaydın hedef global kisiId'si
    @TimestampConverter() required DateTime olusturulmaTarihi,
    @OptionalTimestampConverter() DateTime? guncellenmeTarihi,
    @OptionalTimestampConverter() DateTime? silinmeTarihi,
  }) = _Kisi;

  factory Kisi.fromJson(Map<String, dynamic> json) => _$KisiFromJson(json);
}

/// Korumalı koleksiyon: kisi_hassas_veriler/{kisiId}
@freezed
class KisiHassasVeri with _$KisiHassasVeri {
  const factory KisiHassasVeri({
    required String kisiId,
    String? kimlikNo, // TCKN (opsiyonel, KVKK korumalı)
    @Default(false) bool hukukiSaklama, // Aktif icra/dava varsa KVKK silme talebinde veri izole tutulur (Legal Hold)
    String? hukukiSaklamaNedeni,
    @OptionalTimestampConverter() DateTime? guncellenmeTarihi,
  }) = _KisiHassasVeri;

  factory KisiHassasVeri.fromJson(Map<String, dynamic> json) => _$KisiHassasVeriFromJson(json);
}

/// Ortak banka hesabı bilgisi olarak yukarıdaki BankaHesabi modeli kullanılır (ayrı Iban modeli kaldırılmıştır).
```

### İLETİŞİM

> **Senkronizasyon Kuralı:** Bir kişinin `Iletisim` kaydı eklendiğinde, değiştiğinde veya pasife alındığında Supabase Edge Functions aynı transaction içinde `KisiTanimlayici` (eski değer serbest bırakılarak), `Kisi.birincilIletisim` ve ilgili `Sakin.birincilIletisim` denormalize alanlarını günceller. `Kisi.adi` güncellendiğinde de `Yapi.iletisimKisiAdi`, `Bolum.iletisimKisiAdi`, `Sakin.kisiAdi` ve doğrudan SQL/RPC ile Supabase **`cuzdanlar.aktorun_gorunen_adi`** alanları senkronize edilir. **Çoklu Yapı Global Profil Koruması:** Doğrulanmış ve bir `Kullanici` hesabına bağlanmış global `Kisi` kayıtlarında `adi` ve `Iletisim` güncellemelerini yalnızca kişinin kendisi (veya onaylı davet/talep akışı) yapabilir; tek bir yapının yöneticisi diğer yapılarda görünen global adı/iletişimi doğrudan ezemez. Tüzel olmayan şahıs `tedarikci`/`avukat` başka bir sitede `malik` ise ticari unvan/tabela adı global `Kisi.adi` yerine yapı içi yerel `cariGorunenAd` / `KisiRol.aciklama` alanında tutulur; böylece diğer sitedeki `Bolum.iletisimKisiAdi` kirlenmez.

```dart
enum IletisimTipi { cepTel, eposta, isTel, evTel, instagram, facebook, website }

@freezed
class Iletisim with _$Iletisim {
  const factory Iletisim({
    required String id,
    required String kisiId,
    String? yapiId, // Yerel iletişim kaydı izolasyonu
    @Default([]) List<String> yetkiliYapiIdleri, // RLS tenant izolasyonu (Kisi.yetkiliYapiIdleri yansıması)
    required IletisimTipi tipi,
    required String deger, // Görünen değer (Örn: "0 (555) 123 45 67")
    required String normalizeDeger, // İndeks değeri (Örn: "+905551234567")
    @Default(false) bool ticariIletiIzni, // İYS / ticari SMS-e-posta izni (bilgilendirme/borç bildirimi bu izinden ayrıdır)
    @Default(false) bool varsayilanMi,
    @Default(false) bool dogrulandiMi,
    @Default(true) bool aktifMi,
    @TimestampConverter() required DateTime olusturulmaTarihi,
    @OptionalTimestampConverter() DateTime? dogrulanmaTarihi,
    @OptionalTimestampConverter() DateTime? guncellenmeTarihi,
  }) = _Iletisim;

  factory Iletisim.fromJson(Map<String, dynamic> json) => _$IletisimFromJson(json);
}
```

### KİŞİ TANIMLAYICI

Doküman ID’si **doğrulanmış ve sahiplenilmiş `Kullanici` hesabı** bağlamında `"${tip.name}_${normalizeDeger}"` biçimindedir ve bir telefon/e-postanın yalnızca tek hesaba ait olmasını garanti eder. Doğrulanmamış / yönetici tarafından yerel eklenen `Kisi` kayıtları ise farklı siteler arasında çakışma veya gizlilik sızıntısı yaratmaması için **`yapiId` / `organizasyonId` kapsamında** (`"yerel_${yapiId}_${tip.name}_${normalizeDeger}"`) izole tutulur; davet kabul edildiğinde global `KisiTanimlayici` kaydına bağlanır veya birleştirilir.

**Çoklu Sitede Hesap Birleştirme Protokolü (`davetDogrulaVeSahiplen` / `kisiBirlestir`):** Kayıtlı bir kullanıcı (global `kisiId`) ikinci bir siteden davet kabul ettiğinde, o sitede daha önce oluşturulmuş yerel `kisiId` global `kisiId` ile çakışır. Bu durumda **mevcut global `kisiId` esas alınır**: yerel `kisiId` pasife çekilip `birlestirildiKisiId` referansıyla işaretlenir; ilgili `kisi_roller`, `bolumler.aktifMalikler/aktifKiracilar/aktifHaneHalki` listeleri atomik olarak güncellenir. Supabase tarafında ise **`kisiBirlestir`** `SECURITY DEFINER` RPC'si transaction içinde `kisi_birlestirme_log` kaydı yazar, `set_config('app.kisi_merge_mode', 'true', true)` ile yalnızca `tahakkuklar.sorumlu_kisi_id` sütununun kontrollü güncellenmesine izin verir; `avans_bakiyeleri` `(yapi_id, aktor_id, fon_turu)` çakışırsa bakiyeler toplanıp global kayda aktarılır, yerel `avans_bakiyeleri` sıfırlanır ve `avans_hareketleri` tablosuna iki telafi `duzeltme` kaydı (`-bakiye` yerel, `+bakiye` global) eklenir. Tüm adımlar `denetim_kayitlari`na (`islemTipi: 'roleChange'`) yazılır.

```dart
enum TanimlayiciTipi { telefon, eposta, google, apple }

@freezed
class KisiTanimlayici with _$KisiTanimlayici {
  const factory KisiTanimlayici({
    required String id, // Doğrulanmış: 'telefon_+905551234567' | Yerel/doğrulanmamış: 'yerel_${yapiId}_telefon_+905551234567'
    required TanimlayiciTipi tip,
    required String normalizeDeger,
    required String kisiId,
    String? yapiId, // dogrulanmamis yerel kayıt izolasyonu için zorunlu
    String? organizasyonId, // Organizasyon düzeyinde yerel izolasyon (opsiyonel)
    String? kullaniciId,
    @Default(false) bool dogrulandiMi,
    @TimestampConverter() required DateTime olusturulmaTarihi,
    @OptionalTimestampConverter() DateTime? sonKullanimTarihi,
  }) = _KisiTanimlayici;

  factory KisiTanimlayici.fromJson(Map<String, dynamic> json) => _$KisiTanimlayiciFromJson(json);
}
```

### ROL (`KisiRol`)

```dart
enum RolTipi { sistemYoneticisi, organizasyonYoneticisi, yonetici, denetci, temsilci, malik, kiraci, sakin, personel, tedarikci, avukat }
// Not: `sistemYoneticisi` ve `organizasyonYoneticisi` yapı/bölüm bazlı değil global/organizasyon bazlıdır; bu nedenle `KisiRol` koleksiyonuna YAZILMAZ, yalnızca `sistem_yoneticileri` ve `organizasyon_yetkileri` tablolarında tutulur.

@freezed
class KisiRol with _$KisiRol {
  const factory KisiRol({
    @Default(1) int schemaVersion,
    required String id,
    required String kisiId, // Hangi kişi? (İndeksli)
    required String yapiId, // Zorunlu yapı ekseni (Supabase RLS ve yapı bazlı rol sorguları için)
    required String birimId, // Hangi topluYapi / anaYapi / blok / bolum? (İndeksli)
    required TarafTuru birimTipi, // topluYapi, anaYapi, blok, bolum (Kural: rolTipi == RolTipi.temsilci ise birimTipi == TarafTuru.blok zorunludur)
    required RolTipi rolTipi,
    String? gorevAlani, // Yalnızca personel için: 'guvenlik' | 'danisma' (birleşik kapı/danışma yetki profili; etiket farkı) | 'teknik' | 'temizlik' (birleşik saha talep profili; etiket farkı). Tümü ortak alan talepOlustur açabilir. Çoklu gorevAlani için birden fazla KisiRol oluşturulur.
    @Default(false) bool kurulUyesiMi, // denetci rolünde denetimKurulu üyesi / tekil denetci ayrımı (denetimKarariEkle yetkisi)
    String? cariGorunenAd, // Tüzel olmayan şahıs tedarikci/avukat için yapı içi yerel ticari ad (global Kisi.adi kirlenmez)
    @Default(true) bool aktifMi,
    @TimestampConverter() required DateTime baslangicTarihi,
    @OptionalTimestampConverter() DateTime? bitisTarihi,
    String? atayanKisiId,
    String? aciklama,
    @TimestampConverter() required DateTime olusturulmaTarihi,
  }) = _KisiRol;

  factory KisiRol.fromJson(Map<String, dynamic> json) => _$KisiRolFromJson(json);
}
```

### KULLANICI

Aktif cihaz bilgileri **`kullanicilar/{kullaniciId}/cihazlar/{cihazId}`** alt koleksiyonunda saklanır.

```dart
enum KullaniciDurumu { onayBekliyor, aktif, askiyaAlindi, engellendi, silindi }

@freezed
class Kullanici with _$Kullanici {
  const factory Kullanici({
    @Default(1) int schemaVersion,
    required String id, // Firebase Auth UID
    required String kisiId, // 1-e-1 bağlı Kisi ID
    required String anaTanimlayici,
    required KullaniciDurumu durum,
    @Default(0) int basarisizGirisSayisi,
    @OptionalTimestampConverter() DateTime? kilitlenmeBitisTarihi,
    @Default(false) bool kvkkOnaylandiMi,
    @Default(false) bool kullanimKosullariOnaylandiMi,
    String? aydinlatmaVersiyonu, // Onaylanan KVKK aydınlatma metni sürümü (ör. "v1.0")
    String? acikRizaVersiyonu, // Onaylanan yurt dışı aktarım / açık rıza metni sürümü
    @OptionalTimestampConverter() DateTime? hukukiOnayTarihi,
    @Default(KullaniciTercihleri()) KullaniciTercihleri tercihler,
    @OptionalTimestampConverter() DateTime? sonGirisTarihi,
    String? sonGirisIp,
    @TimestampConverter() required DateTime olusturulmaTarihi,
    @OptionalTimestampConverter() DateTime? guncellenmeTarihi,
  }) = _Kullanici;

  factory Kullanici.fromJson(Map<String, dynamic> json) => _$KullaniciFromJson(json);
}

@freezed
class CihazBilgisi with _$CihazBilgisi {
  const factory CihazBilgisi({
    required String cihazId,
    required String fcmToken,
    required String platform, // 'ios', 'android', 'web'
    String? cihazModeli,
    String? osSurumu,
    @TimestampConverter() required DateTime sonGuncellemeTarihi,
  }) = _CihazBilgisi;

  factory CihazBilgisi.fromJson(Map<String, dynamic> json) => _$CihazBilgisiFromJson(json);
}

@freezed
class KullaniciTercihleri with _$KullaniciTercihleri {
  const factory KullaniciTercihleri({
    @Default('tr') String dil,
    @Default('system') String tema,
    @Default(true) bool pushBildirimleri,
    @Default(true) bool smsBildirimleri,
    @Default(true) bool epostaBildirimleri,
  }) = _KullaniciTercihleri;

  factory KullaniciTercihleri.fromJson(Map<String, dynamic> json) => _$KullaniciTercihleriFromJson(json);
}
```

### DAVET VE SAHİPLENME (`KisiDavet`)

Güvenlik gereği davet kodu veritabanında **SHA-256 hash’lenmiş** olarak saklanır; düz metin kod yalnızca SMS/e-posta ile iletilir. Deneme limiti aşıldığında davet otomatik iptal edilir. Aynı telefon/e-posta için yeni davet oluşturulduğunda önceki `bekliyor` durumundaki davetler otomatik `iptalEdildi` yapılır; `KisiTanimlayici` kaydı ise yalnızca davet kabul edildiğinde/doğrulandığında kilitlenir (reddedilen davet gerçek kullanıcıyı bloke etmez).

```dart
enum DavetDurumu { bekliyor, kabulEdildi, iptalEdildi, zamaniDoldu }

@freezed
class KisiDavet with _$KisiDavet {
  const factory KisiDavet({
    @Default(1) int schemaVersion,
    required String id,
    required String yapiId,
    required String kisiId,
    required String davetEdenKullaniciId,
    required TanimlayiciTipi hedefTip,
    required String hedefNormalizeDeger,
    required String davetKoduHash, // SHA-256 hash (düz metin saklanmaz)
    @Default(0) int denemeSayisi,
    @Default(5) int maxDenemeSayisi, // Limit aşılırsa durum = iptalEdildi
    required DavetDurumu durum,
    @TimestampConverter() required DateTime olusturulmaTarihi,
    @TimestampConverter() required DateTime sonGecerlilikTarihi, // Örn: 7 gün
    @OptionalTimestampConverter() DateTime? kabulTarihi,
  }) = _KisiDavet;

  factory KisiDavet.fromJson(Map<String, dynamic> json) => _$KisiDavetFromJson(json);
}
```

## Tam Referans — Operasyon, Hukuk, Kararlar, Bildirimler, Sayaç, Belge, Kurul, Anket, Devir-Teslim, Denetim, Güvenlik

# OPERASYON, HUKUK, KARARLAR VE BİLDİRİMLER

Finans ve birim çekirdeğine bağlı yardımcı operasyonel modüllerin temel veri sözleşmeleridir.

## TALEP / ARIZA (`Talep`)

Bir arıza veya talep kapatılırken doğan masraf doğrudan ilgili **`tahakkukId`** alanına bağlanır; böylece teknik operasyon ile finansal defter arasında tam izlenebilirlik sağlanır.

```dart
enum TalepDurumu { acik, inceleniyor, islemde, cozuldu, kapatildi }

enum TalepOncelik { dusuk, normal, yuksek, acil }

@freezed
class Talep with _$Talep {
  const factory Talep({
    @Default(1) int schemaVersion,
    required String id,
    required String yapiId,
    String? bolumId, // Ortak alan arızasında null
    required String olusturanKisiId,
    String? atananGorevliId,
    required String baslik,
    required String aciklama,
    required TalepOncelik oncelik,
    required TalepDurumu durum,
    @Default([]) List<String> fotoPaths,
    String? faturaPath, // Tedarikçi iş tamamlama faturası (Storage object path, opsiyonel)
    String? mazeretNotu, // Tedarikçi iş red/atama iadesi gerekçesi
    String? tahakkukId, // Masraf oluştuysa bağlanan tahakkuk id'si
    @TimestampConverter() required DateTime olusturulmaTarihi,
    @OptionalTimestampConverter() DateTime? guncellenmeTarihi,
    @OptionalTimestampConverter() DateTime? kapatilmaTarihi,
  }) = _Talep;

  factory Talep.fromJson(Map<String, dynamic> json) => _$TalepFromJson(json);
}
```

## HUKUK / DAVA (`Dava`)

`yapilar/{yapiId}/davalar/{davaId}` alt koleksiyonunda tutulur. Dava açıldığında bağlı tahakkuklara Supabase Edge Functions + outbox tarafından otomatik olarak **`yasalTakipBaslangicTarihi`**, **`yasalTemerrutFaizOrani`** ve **`davaId`** yazılır; böylece gece faiz cron-job’u temerrüt faizini otomatik başlatır. İcra harcı, vekalet ücreti ve tebligat giderleri ilgili `davaId`'ye bağlı ayrı `Tahakkuk` (`kategoriKodu: 'icra_masrafi'`) olarak izlenir ve tahsilatta temerrüt/gecikme faizi ile anaparadan önce düşülür. Sonradan doğan dönem borçları aynı davaya `bagliTahakkukIdleri` güncellemesi ve Supabase RPC çağrısıyla eklenebilir.

```dart
enum DavaDurumu { hazirlik, icraTakibi, davaAcildi, istinaf, sonuclandi, tahsilEdildi, reddedildi, feragat, sulh }

@freezed
class Dava with _$Dava {
  const factory Dava({
    @Default(1) int schemaVersion,
    required String id,
    required String yapiId,
    String? bolumId,
    required List<String> bagliTahakkukIdleri,
    String? dosyaNo, // Mahkeme / icra dosya numarası
    String? mahkemeAdi,
    String? avukatKisiId, // RolTipi.avukat ile eşleşir; davet kabul edene kadar pasif cari karttır, kabul sonrası yalnızca atandığı davaları ve bağlı borç dökümünü salt-okunur görür
    required DavaDurumu durum,
    String? onerilenDurum, // avukatDavaGuncelle ile avukatın yönetici onayına sunduğu durum önerisi
    String? onerilenDurumAciklama,
    int? onerilenMasrafKurus, // avukat tarafından önerilen yapısal icra masrafı tutarı
    @Default([]) List<String> onerilenTahakkukIdleri, // avukat tarafından davaya eklenmesi önerilen yeni dönem tahakkukları
    @TimestampConverter() required DateTime baslangicTarihi,
    required double yasalTemerrutFaizOrani, // 0.0..20.0 % (SQL CHECK <= 20.0)
    String? aciklama,
    @TimestampConverter() required DateTime olusturulmaTarihi,
    @OptionalTimestampConverter() DateTime? guncellenmeTarihi,
    @OptionalTimestampConverter() DateTime? kapanisTarihi,
  }) = _Dava;

  factory Dava.fromJson(Map<String, dynamic> json) => _$DavaFromJson(json);
}
```

## KARAR DEFTERİ VE DUYURU (`Karar`, `Duyuru`)

İşletme projeleri ve `faizOrani` gibi bağlayıcı değişiklikler `kararId` üzerinden genel kurul veya yönetim kurulu kararına dayandırılır.

```dart
enum KararTuru { genelKurul, olaganustuGenelKurul, yonetimKurulu, denetimKurulu, temsilcilerKurulu } // temsilcilerKurulu: toplu yapılarda blok temsilcilerinin oy kullandığı kurul

@freezed
class Karar with _$Karar {
  const factory Karar({
    @Default(1) int schemaVersion,
    required String id,
    required String yapiId,
    required KararTuru tur,
    required String kararNo,
    required String baslik,
    required String ozet,
    String? resmiPdfPath, // İmzalı karar defteri sayfası (Storage object path)
    @TimestampConverter() required DateTime kararTarihi,
    @TimestampConverter() required DateTime olusturulmaTarihi,
  }) = _Karar;

  factory Karar.fromJson(Map<String, dynamic> json) => _$KararFromJson(json);
}

@freezed
class Duyuru with _$Duyuru {
  const factory Duyuru({
    @Default(1) int schemaVersion,
    required String id,
    required String yapiId,
    @Default([]) List<String> hedefBolumIdleri, // Boş ise tüm yapı
    required String baslik,
    required String icerik,
    String? kararId, // İlgili karar varsa referans
    required String olusturanKullaniciId,
    @TimestampConverter() required DateTime yayinTarihi,
    @OptionalTimestampConverter() DateTime? gecerlilikBitisi,
  }) = _Duyuru;

  factory Duyuru.fromJson(Map<String, dynamic> json) => _$DuyuruFromJson(json);
}
```

## BİLDİRİM VE HATIRLATMA KUYRUĞU (`BildirimKaydi`)

`YapiAyarlari` içindeki `hatirlatmaOncesiGun` ve `KullaniciTercihleri` kanal ayarlarına göre tetiklenen tüm push/SMS/e-posta gönderimleri **`bildirim_kuyrugu`** koleksiyonundan izlenir. SMS kanalı **sağlayıcı-bağımsız `SmsSaglayiciAdapter`**, e-posta kanalı ise **`EpostaSaglayiciAdapter`** arayüzü (sağlayıcı seçimleri ileride netleştirilecektir; ör. SMS için Netgsm vb.) ile çalışır; Türkiye'de **başlık (sender ID) onayı ve İYS/izin süreçleri** sağlanmadan ticari SMS gönderilmez. Gönderim öncesinde `Organizasyon.smsKontorBakiyesi` (SSOT: Supabase `organizasyon_sms_bakiyeleri`; Supabase PostgreSQL alanı `organizasyon_sms_bakiyeleri` outbox yansımasıdır) atomik olarak rezerve edilir/düşülür; sağlayıcıdan kalıcı başarısızlık (`durum: basarisiz`) dönerse veya gönderim atlanırsa (`durum: atlandi`) düşülen kontör otomatik iade edilir / hiç düşülmez.

```dart
enum BildirimKanali { push, sms, eposta }

enum BildirimOlayi {
  vadeHatirlatma,
  gecikmeUyarisi,
  odemeAlindi,
  odemeBildirimiAlindi,
  odemeBildirimiOnaylandi,
  odemeBildirimiReddedildi,
  faizIndirimiUygulandi,
  davetGonderildi,
  yeniDuyuru,
  donemKapanisiHatirlatma,
  talepDurumDegisti,
  davaAcildi,
  devirTeslimOnayBekliyor,
  belgeSuresiDoluyor,
  anketAcildi,
  rezervasyonKarar,
  abonelikSuresiDoluyor,
  sozlesmeKotaUyarisi,
  mutabakatUyarisi,
}

enum BildirimDurumu { sirada, gonderildi, basarisiz, atlandi }

@freezed
class BildirimKaydi with _$BildirimKaydi {
  const factory BildirimKaydi({
    @Default(1) int schemaVersion,
    required String id,
    required String dedupeKey, // Retry/çift üretim engeli: "${olay.name}_${kanal.name}_${hedefKisiId}_${referansId ?? planlananGun}" (UNIQUE)
    required String yapiId,
    required String hedefKisiId,
    required BildirimOlayi olay,
    required BildirimKanali kanal,
    required String baslik,
    required String icerik,
    String? referansId, // tahakkukId, tahsilatId, duyuruId vb.
    required BildirimDurumu durum,
    @Default(false) bool okunduMu, // /bildirimler ekranı okundu rozeti
    @OptionalTimestampConverter() DateTime? okunmaTarihi,
    @Default(0) int denemeSayisi,
    String? hataMesaji,
    @TimestampConverter() required DateTime planlananZaman,
    @OptionalTimestampConverter() DateTime? gonderimTarihi,
  }) = _BildirimKaydi;

  factory BildirimKaydi.fromJson(Map<String, dynamic> json) => _$BildirimKaydiFromJson(json);
}
```

---

## SAYAÇ OKUMA VE TÜKETİM DAĞITIMI (`SayacOkuma`)

Merkezi ısıtma (ısı pay ölçer), sıcak/soğuk su ve doğalgaz tüketimlerini bölüm bazında okuyup doğrudan `topluBorclandirmaOlustur` çağrısıyla borçlandırmaya dönüştürür.

```dart
enum SayacTipi { isiPayOlcer, sicakSu, sogukSu, dogalgaz, elektrik }

/// Bina geneli dönem dağıtım üst kaydı (Supabase tablosu): sayac_dagitim_donemleri
/// Not: sum(tuketim) == 0 olduğunda (örn. yaz dönemi bekleme modu) sıfıra bölme yerine toplam fatura %100 ortakPayDagitimModeli ile dağıtılır.
@freezed
class SayacDagitimDonemi with _$SayacDagitimDonemi {
  @Assert('ortakPayOrani >= 0.0 && ortakPayOrani <= 1.0', 'Ortak pay oranı 0.0 ile 1.0 arasında olmalıdır')
  const factory SayacDagitimDonemi({
    @Default(1) int schemaVersion,
    required String id,
    required String yapiId,
    required String donemAnahtari, // Örn: "2026-12"
    required SayacTipi tip,
    @Default(0.30) double ortakPayOrani, // Örn: merkezi ısıtmada %30 ortak + %70 tüketim
    @Default(DagitimModeli.metrekare) DagitimModeli ortakPayDagitimModeli, // Ortak payın dağıtım esası (genelde metrekare veya arsaPayi)
    required int toplamFaturaKurus, // Bina geneli toplam fatura tutarı
    @Default([]) List<String> haricBolumIdleri, // Dağıtıma dahil edilmeyecek bölümler (boş bölüm, ortak ticari alan vb.)
    String? topluIslemId, // Tahakkuk üretildiğinde bağlanan toplu işlem id'si
    @TimestampConverter() required DateTime olusturulmaTarihi,
    required String olusturanKullaniciId,
  }) = _SayacDagitimDonemi;

  factory SayacDagitimDonemi.fromJson(Map<String, dynamic> json) => _$SayacDagitimDonemiFromJson(json);
}

/// Bölüm bazlı sayaç okuması (Supabase tablosu): sayac_okumalari
@freezed
class SayacOkuma with _$SayacOkuma {
  const factory SayacOkuma({
    @Default(1) int schemaVersion,
    required String id,
    required String yapiId,
    required String dagitimId, // Bağlı SayacDagitimDonemi id'si
    required String bolumId,
    required String donemAnahtari, // Örn: "2026-12"
    required SayacTipi tip,
    required double oncekiEndeks,
    required double sonEndeks,
    @Default(1.0) double carpan, // Isı pay ölçer / ticari sayaç katsayısı
    @Default(false) bool sayacDegistiMi, // sonEndeks < oncekiEndeks durumunda sayaç değişimi/sıfırlama onayı
    required double tuketim, // (sonEndeks - oncekiEndeks) * carpan (sayacDegistiMi ise manuel düzeltilmiş net tüketim; çarpan dahil edilir ve SQL CHECK (tuketim >= 0) ile korunur)
    int? hesaplananOrtakPayKurus, // Bölümün ortak pay tutarı
    int? hesaplananTuketimPayKurus, // Bölümün tüketim payı tutarı
    int? hesaplananTutarKurus, // hesaplananOrtakPayKurus + hesaplananTuketimPayKurus
    @TimestampConverter() required DateTime okumaTarihi,
    required String okuyanKullaniciId,
  }) = _SayacOkuma;

  factory SayacOkuma.fromJson(Map<String, dynamic> json) => _$SayacOkumaFromJson(json);
}
```

## BELGE ARŞİVİ, SÖZLEŞME VE PERİYODİK BAKIM (`Belge`)

Yönetim planı, sigorta poliçeleri, asansör/jeneratör bakım sözleşmeleri ve periyodik sertifikalar `yapilar/{yapiId}/belgeler/{belgeId}` altında saklanır. `sonGecerlilikTarihi` yaklaşan belgeler için otomatik `bildirim_kuyrugu` uyarısı üretilir; düzenli sözleşmeler opsiyonel `sablonId` ile `periyodik_tahakkuk_sablonlari` kaydına bağlanır. *(Not: `YapiKart` üzerindeki `kalanGun <= 30` rozetinin kaynağı bu belgeler değil, aktif bütçe döneminin bitişini temsil eden `IsletmeProjesi.donemBitisi` tarihidir.)*

```dart
enum BelgeTuru { yonetimPlani, sigortaPolicesi, bakimSozlesmesi, periyodikRapor, sertifika, diger }

@freezed
class Belge with _$Belge {
  const factory Belge({
    @Default(1) int schemaVersion,
    required String id,
    required String yapiId,
    required BelgeTuru tur,
    required String baslik,
    String? aciklama,
    String? tedarikciKisiId,
    String? sablonId, // Düzenli gider şablonu bağlantısı
    required String dosyaPath, // Firebase Storage object path
    @OptionalTimestampConverter() DateTime? baslangicTarihi,
    @OptionalTimestampConverter() DateTime? sonGecerlilikTarihi,
    @Default(30) int uyariOncesiGun,
    @TimestampConverter() required DateTime olusturulmaTarihi,
  }) = _Belge;

  factory Belge.fromJson(Map<String, dynamic> json) => _$BelgeFromJson(json);
}
```

## GENEL KURUL, HAZİRUN, VEKALETNAME VE ANKET (`GenelKurul`, `Anket`)

```dart
@freezed
class GenelKurul with _$GenelKurul {
  const factory GenelKurul({
    @Default(1) int schemaVersion,
    required String id,
    required String yapiId,
    required KararTuru tur,
    @TimestampConverter() required DateTime toplantiTarihi,
    String? toplantiYeri,
    @Default([]) List<String> gundemMaddeleri,
    @Default([]) List<VekaletKaydi> vekaletler,
    @Default([]) List<String> katilanBolumIdleri, // Hazirun cetveli
    String? hazirunPdfPath, // Firebase Storage object path (denetci/temsilci erişimine kapalı)
    String? kararId,
    @TimestampConverter() required DateTime olusturulmaTarihi,
  }) = _GenelKurul;

  factory GenelKurul.fromJson(Map<String, dynamic> json) => _$GenelKurulFromJson(json);
}

@freezed
class VekaletKaydi with _$VekaletKaydi {
  const factory VekaletKaydi({
    required String bolumId,
    required String malikKisiId,
    required String vekilKisiId, // Not: Dışarıdan atanan ve yapı rolü bulunmayan vekiller için bağımsız portal hesabı v1.1+ kapsamındadır; v1.0'da vekalet belgesi yönetici tarafından yüklenir ve ilgili malik kendi kaydını salt-okunur görür.
    String? belgePath, // Firebase Storage object path
  }) = _VekaletKaydi;

  factory VekaletKaydi.fromJson(Map<String, dynamic> json) => _$VekaletKaydiFromJson(json);
}

@freezed
class Anket with _$Anket {
  @Assert(
    '!arsaPayiAgirlikliMi || (hedefRoller.length == 1 && (hedefRoller.contains(RolTipi.malik) || hedefRoller.contains(RolTipi.temsilci)))',
    'Arsa payı ağırlıklı anketlerde yalnızca malik veya temsilcilerKurulu için temsilci oy kullanabilir',
  )
  const factory Anket({
    @Default(1) int schemaVersion,
    required String id,
    required String yapiId,
    required String baslik,
    @Default([]) List<String> secenekler,
    @Default(false) bool arsaPayiAgirlikliMi,
    @Default([RolTipi.malik]) List<RolTipi> hedefRoller, // arsaPayiAgirlikliMi == true olduğunda genel kurulda RolTipi.malik, temsilcilerKurulu oylamasında ise temsil ettikleri blok arsa payı ağırlığıyla RolTipi.temsilci oy kullanır
    @TimestampConverter() required DateTime bitisTarihi,
    @Default(true) bool aktifMi,
    @TimestampConverter() required DateTime olusturulmaTarihi,
  }) = _Anket;

  factory Anket.fromJson(Map<String, dynamic> json) => _$AnketFromJson(json);
}

/// Denetçi inceleme notu / şerhi (append-only, Supabase): denetim_serhleri
@freezed
class DenetimSerhi with _$DenetimSerhi {
  const factory DenetimSerhi({
    @Default(1) int schemaVersion,
    required String id,
    required String yapiId,
    required String ilgiliKayitTipi, // 'tahakkuk' | 'tahsilat' | 'banka_hareketi' | 'donem_raporu'
    required String ilgiliKayitId,
    required String notMetni,
    String? belgePath, // İsteğe bağlı denetim kurulu rapor PDF'i
    required String denetciKullaniciId,
    @TimestampConverter() required DateTime olusturulmaTarihi,
  }) = _DenetimSerhi;

  factory DenetimSerhi.fromJson(Map<String, dynamic> json) => _$DenetimSerhiFromJson(json);
}

/// Blok temsilcisi geri bildirim / not kaydı notu:
/// Sadeleştirme kapsamında ayrı `blok_notlari` tablosu kaldırılmıştır; blok notları `talepler` tablosunda
/// `kategori = 'blok_notu'` ve `durum IN ('acik', 'yanitlandi', 'kapatildi')` (`yanit_metni`, `yanit_tarihi` ile) tutulur.

/// Çift oylama engeli için doküman ID = bolumId: yapilar/{yapiId}/anketler/{anketId}/oylar/{bolumId}
/// İstemci doğrudan yazması kapalıdır (Supabase RLS deny-all); oylar Supabase Edge Function (`anketOyVer`) ile doğrulanır.
/// Hisseli maliklerde varsayılan olarak çoğunluk hisse sahibi / temsilci oy kullanır; eşit hissede ilk geçerli oy kaydedilir ve değişiklik yeniden doğrulamayla yapılır.
@freezed
class AnketOy with _$AnketOy {
  const factory AnketOy({
    @Default(1) int schemaVersion,
    required String bolumId, // Doküman ID (bölüm başına tek oy)
    required String oyVerenKisiId,
    required int secenekIndex,
    @Default(1.0) double agirlik, // arsaPayiAgirlikliMi ise normalize edilmiş bolum.arsaPayi / (bolum.arsaPayda ?? yapiOrtakArsaPayda)
    @TimestampConverter() required DateTime oyTarihi,
  }) = _AnketOy;

  factory AnketOy.fromJson(Map<String, dynamic> json) => _$AnketOyFromJson(json);
}
```

## YÖNETİCİ DEVİR-TESLİM TUTANAĞI (`DevirTeslimTutanagi`)

Yönetici değişikliğinde `yetki_matrisi` geçişiyle eş zamanlı olarak kasa/banka bakiyelerini, açık tahakkuk/dava özetini ve devreden–devralan dijital onayını belgeleyen **`devir_teslim_tutanaklari`** kaydı ve resmi PDF çıktısı üretilir.

```dart
enum DevirTeslimDurumu { hazirlaniyor, onayBekliyor, tamamlandi, itirazli }

@freezed
class DevirTeslimTutanagi with _$DevirTeslimTutanagi {
  const factory DevirTeslimTutanagi({
    @Default(1) int schemaVersion,
    required String id,
    required String yapiId,
    required String devredenKullaniciId,
    required String devralanKullaniciId,
    @TimestampConverter() required DateTime devirTarihi,
    required int devirVarlikToplamiKurus, // genel_* hariç CuzdanTuru.varlik toplamı (TL kuruş)
    @Default(0) int devirBorcToplamiKurus, // genel_* hariç CuzdanTuru.borc toplamı (TL kuruş)
    @Default({}) Map<FonTuru, int> fonBakiyeleriKurus, // İşletme, yedek akçe, demirbaş ve kıdem fonu ayrı devir bakiyeleri
    @Default({}) Map<String, int> cuzdanBakiyeleriOzetKurus, // cuzdanId -> devir anı bakiyesi kırılımı (kasa/banka/kart itiraz ispatı için)
    required int acikAlacakToplamiKurus, // Faiz hariç açık alacak anapara toplamı
    required int acikBorcToplamiKurus, // Faiz hariç açık borç anapara toplamı
    @Default(0) int aktifDavaSayisi,
    String? tutanakPdfPath, // Firebase Storage object path
    required DevirTeslimDurumu durum,
    String? itirazAciklamasi, // itirazli durumda şerh veya 7 gün timeout açıklaması
    @OptionalTimestampConverter() DateTime? devredenOnayTarihi,
    @OptionalTimestampConverter() DateTime? devralanOnayTarihi,
    @TimestampConverter() required DateTime olusturulmaTarihi,
  }) = _DevirTeslimTutanagi;

  factory DevirTeslimTutanagi.fromJson(Map<String, dynamic> json) => _$DevirTeslimTutanagiFromJson(json);
}
```

## MERKEZİ DENETİM İZİ (`DenetimKaydi`)

Finansal ve kritik yapılandırma değişikliklerinin (`TahsilatDuzelt`, `YapiAyarlari`, `Bolum`, `IsletmeProjesi`, `YetkiMatrisi`, `KisiRol`, `Dava`) değiştirilemez izini Supabase **`denetim_kayitlari`** tablosunda tutar (append-only SQL trigger; yalnızca sunucu tarafı RPC/Edge Function yazar).

```dart
enum DenetimIslemTipi {
  create,
  update,
  delete,
  roleChange,
  faizIndirimi,
  devirTeslim,
  tcknRead,
  plakaRead,
  manualReconciliation,
  bildirimRetry,
  kvkkErase,
  kvkkExport,
  donemCloseWithWarning,
  reservationDecision,
  vendorComplete,
  posConfigChange,
}

@freezed
class DenetimKaydi with _$DenetimKaydi {
  const factory DenetimKaydi({
    @Default(1) int schemaVersion,
    required String id,
    String? yapiId,
    required String koleksiyon,
    required String dokumanId,
    required DenetimIslemTipi islemTipi,
    required String yapanKullaniciId,
    Map<String, dynamic>? eskiOzet,
    Map<String, dynamic>? yeniOzet,
    String? ipAdresi,
    @OptionalTimestampConverter() DateTime? kaynakOlusturulmaTarihi, // İlgili kaynak kaydın ilk oluşturulma zamanı (eski yönetici dönem RLS sorgusunda correlated JOIN olmadan hızlı eşleşme için)
    @TimestampConverter() required DateTime olusturulmaTarihi,
  }) = _DenetimKaydi;

  factory DenetimKaydi.fromJson(Map<String, dynamic> json) => _$DenetimKaydiFromJson(json);
}
```

## SAKİN / KAT MALİKİ SELF-SERVİS PORTALI

Yönetici ekranlarından ayrı olarak `malik`, `kiraci` ve `sakin` rollerinin gördüğü kısıtlı ekran setidir:
- **Bakiye ve Ekstre:** Yalnızca kendi bölümü/sorumlu olduğu tahakkuk ve tahsilatları salt-okunur izleme.
- **Ödeme Yap / Bildir:** Online Sanal POS (`OdemeNiyeti`) veya dekontlu ödeme bildirimi (`OdemeBildirimi`).
- **Arıza / Talep:** Fotoğraflı talep açma ve durum takibi.
- **Duyurular, Kararlar ve Anketler:** Yapıya ait duyurular, resmi karar PDF’leri ve aktif oylamalar.

## GÜVENLİK, KAPI VE ORTAK ALAN MODÜLÜ

- **Plaka ve Ziyaretçi/Kargo:** `Bolum.plakaBilgileri` üzerinden görevli/güvenlik ekranında hızlı plaka sorgulama, ziyaretçi giriş-çıkış ve kargo teslim kayıtları (`guvenlik_kayitlari`).
- **Ortak Alan Rezervasyonu:** Toplantı odası, sosyal tesis vb. alanlar için zaman çakışma kontrollü rezervasyon (`ortak_alan_rezervasyonlari`).

```dart
enum GuvenlikKayitTipi { ziyaretciGiris, ziyaretciCikis, kargoTeslim }

@freezed
class GuvenlikKaydi with _$GuvenlikKaydi {
  const factory GuvenlikKaydi({
    @Default(1) int schemaVersion,
    required String id,
    required String yapiId,
    String? bolumId,
    required GuvenlikKayitTipi tip,
    String? iliskiliKayitId, // ziyaretciCikis kaydını ilgili ziyaretciGiris kaydına bağlar
    String? adSoyad,
    String? plaka,
    String? aciklama,
    required String kaydedenKullaniciId,
    @TimestampConverter() required DateTime islemZamani,
    @TimestampConverter() required DateTime olusturulmaTarihi,
  }) = _GuvenlikKaydi;

  factory GuvenlikKaydi.fromJson(Map<String, dynamic> json) => _$GuvenlikKaydiFromJson(json);
}

enum RezervasyonDurumu { onayBekliyor, onaylandi, reddedildi, iptalEdildi }

@freezed
class OrtakAlanRezervasyonu with _$OrtakAlanRezervasyonu {
  const factory OrtakAlanRezervasyonu({
    @Default(1) int schemaVersion,
    required String id,
    required String yapiId,
    required String alanAdi,
    required String bolumId,
    required String talepEdenKisiId,
    @TimestampConverter() required DateTime baslangicZamani,
    @TimestampConverter() required DateTime bitisZamani,
    required RezervasyonDurumu durum,
    String? aciklama,
    @TimestampConverter() required DateTime olusturulmaTarihi,
  }) = _OrtakAlanRezervasyonu;

  factory OrtakAlanRezervasyonu.fromJson(Map<String, dynamic> json) => _$OrtakAlanRezervasyonuFromJson(json);
}
```

---

## Tam Referans — SaaS Organizasyon Katmanı (`Organizasyon`)

## SAAS / ÇOKLU YÖNETİM FİRMASI KATMANI (`Organizasyon`)

Ürün birden fazla profesyonel yönetim firmasına hizmet verdiğinde **`organizasyonlar/{organizasyonId}`** kökü ile çoklu kiracı (multi-tenant) izolasyonu sağlanır:
- `Yapi` üzerinde opsiyonel `organizasyonId` tutulur.
- `paketKodu`, `maxYapiSayisi`, `maxBolumSayisi`, `smsKontorBakiyesi`, `abonelikBitisTarihi` alanları Supabase Edge Functions tarafından her yeni yapı/bölüm oluşturma ve SMS gönderiminde doğrulanır.
- **Abonelik Bitiş Kuralı:** `abonelikBitisTarihi` dolduğunda `15 gün` grace period tanınır; süre sonunda `orgYon.`/`yonetici` yazma aksiyonları salt-okunur moda alınır (paket yenileme/iletişim yönlendirmesi gösterilir), ancak sakinlerin mevcut borç ödemeleri ve salt-okunur ekstre erişimleri kesintisiz devam eder.

```dart
@freezed
class Organizasyon with _$Organizasyon {
  const factory Organizasyon({
    @Default(1) int schemaVersion,
    required String id,
    required String ad,
    required String vergiDairesi,
    required String vergiNumarasi,
    required String paketKodu,
    required int maxYapiSayisi,
    required int maxBolumSayisi,
    @Default(0) int smsKontorBakiyesi, // SSOT: Supabase organizasyon_sms_bakiyeleri
    @Default('onaysiz') String smsBaslikDurumu, // 'onaysiz' | 'bekliyor' | 'onaylandi'
    String? iysKodu, // İYS marka/kurum referans kodu
    @TimestampConverter() required DateTime abonelikBitisTarihi,
    @Default(true) bool aktifMi,
    @TimestampConverter() required DateTime olusturulmaTarihi,
    @OptionalTimestampConverter() DateTime? guncellenmeTarihi,
  }) = _Organizasyon;

  factory Organizasyon.fromJson(Map<String, dynamic> json) => _$OrganizasyonFromJson(json);
}
```
