# Bizim Blok — Kavramlar Arası İlişkiler, Hiyerarşi ve Doğma Zinciri

> **Amaç:** [tanımlar.md](file:///d:/projeler/bizim_blok/docs/temel/tanımlar.md) sözlüğündeki tüm unsurların **hangi unsura bağlı olduğunu**, **hiyerarşik düzenini** ve **birbirlerinden nasıl doğduğunu/tetiklendiğini** tek bakışta göstermek.

---

## 1. Genel Çatı & Hiyerarşik Düzen

```mermaid
flowchart TD
    SYS["Sistem Yöneticisi (sistem_yoneticileri)"] --> ORG["Firma / Organizasyon (organizasyonlar)"]
    SYS --> SET["Sistem Ayarları (sistem_ayarlar)"]
    SYS --> CRON["Cron & KVKK & Denetim İzleme"]

    ORG -- "1:N (opsiyonel SaaS)" --> SITE["Toplu Yapı / Site (tip=toplu, tur=site)"]
    ORG -- "1:N (opsiyonel SaaS)" --> APT["Apartman (tip=ana, tur=apartman)"]
    ORG -- "1:1" --> SMS["SMS Bakiyesi & Kontör"]

    SITE -- "1:N (ust_yapi_id)" --> BLOK["Blok (tip=ana, tur=blok)"]
    SITE -- "1:N (ust_yapi_id)" --> TESIS["Tesis (tur=tesis)"]
    BLOK -. "Harici Yönetim ise izole" .-> SITE

    BLOK -- "1:N" --> BOLUM["Bölüm (daire / isYeri / ticariOrtakAlan)"]
    APT -- "1:N" --> BOLUM

    KISI["Kişi (kisiler)"] -- "1:N" --> ROL["Kişi Rolü (kisi_roller)"]
    USER["Kullanıcı (kullanicilar)"] -- "1:1?" --> KISI
    ROL --> SITE
    ROL --> BLOK
    ROL --> APT
    ROL --> BOLUM
    ROL -- "üretir" --> YETKI["Yapı Yetkisi (yapi_yetkileri)"]

    BLOK --> PARA["Finans (Cüzdan, Bütçe, Tahakkuk, Tahsilat)"]
    SITE --> PARA
    APT --> PARA
    PARA --> HUKUK["Hukuk (Dava / İcra, Özel Hukuk)"]
    BLOK --> OPS["Operasyon (Duyuru, Talep, Karar, Belge, Saha)"]
    SITE --> OPS
    APT --> OPS
```

---

## 2. Kimlik, Kişi, Rol ve Yetki İlişkileri (`ER`)

```mermaid
erDiagram
    KULLANICILAR ||--o| KISILER : "eslesir"
    KULLANICILAR ||--o{ KULLANICI_CIHAZLARI : "push token"
    KULLANICILAR ||--o{ ORGANIZASYON_YETKILERI : "firma yetkisi"
    KISILER ||--o| KISI_HASSAS_VERILER : "TCKN (1:1 izole)"
    KISILER ||--o{ ILETISIMLER : "telefon/eposta"
    KISILER ||--o{ KISI_TANIMLAYICILAR : "tekil anahtar"
    KISILER ||--o{ KISI_IBANLARI : "MOD-97 IBAN"
    KISILER ||--o{ KISI_ROLLER : "yetki ve bag"
    KISILER ||--o{ KISI_DAVETLER : "davet edilir"
    KISI_ROLLER }o--|| YAPILAR : "birim=site/blok/apt"
    KISI_ROLLER }o--o| BOLUMLER : "birim=bolum"
    KISI_ROLLER ||--o{ YAPI_YETKILERI : "RLS ozet kilidi"
    BOLUMLER ||--o{ GECMIS_SAKINLER : "cikis arsivi"
```

> **Kilit Kural:** Gerçek yetki ve sakin bağının tek kaynağı `kisi_roller`dir. `yapi_yetkileri` bunun RLS için hızlı özetidir. Aynı `kisi_id` aynı `bolum_id`de `malik`, `kiraci`, `sakin` rollerinden yalnızca **birine** sahip olabilir.

---

## 3. Para & Finans Üretim Zinciri (Birbirinden Doğma)

```mermaid
flowchart LR
    subgraph PLAN["Planlama & Kaynaklar"]
        IP["İşletme Projesi / Taksit"]
        BUTCE["Bütçe & Alt Bütçe"]
        SAB["Periyodik Şablon"]
        SAYAC["Sayaç Dağıtımı"]
        DAVA_M["Dava Masrafı (onaylı)"]
        GIDER["Gider Kaydet ve Öde"]
    end

    subgraph BORC["Borç / Alacak Çekirdeği"]
        TAH["Tahakkuk (silinemez)"]
        TERS["Ters Kayıt (ters_kayit_mi)"]
        FAIZ["Gecikme & Temerrüt Faizi"]
        IND["Faiz İndirimi / Affı"]
    end

    subgraph ODEME["Kapatma Kanalları"]
        DEK["Dekont (Ödeme Bildirimi)"]
        POS["Sanal POS (Ödeme Niyeti)"]
        BNK["Banka Hareketi (MT940)"]
        AVN["Avans Havuzu"]
    end

    subgraph SONUC["Gerçekleşme & Kontrol"]
        TSH["Tahsilat (silinemez)"]
        MHS["Mahsup (nakit dışı)"]
        CUZ["Cüzdan (Nakit / Banka)"]
        MUT["Kasa Mutabakatı & Uyarı"]
    end

    IP --> BUTCE --> TAH
    SAB -- "cron" --> TAH
    SAYAC -- "Largest Remainder" --> TAH
    DAVA_M -- "onaylanınca" --> TAH
    GIDER -- "tek ACID işlem" --> TAH
    GIDER -- "tek ACID işlem" --> TSH

    TAH -- "vade geçince" --> FAIZ
    FAIZ --> IND
    TAH -- "hatalıysa" --> TERS
    TERS --> MHS
    TAH --> MHS

    DEK -- "yönetici onayı" --> TSH
    POS -- "webhook onayı" --> TSH
    BNK -- "eşleştirme" --> TSH
    AVN -- "avansMahsup" --> MHS

    TSH --> CUZ
    TSH -- "fazla ödeme" --> AVN
    CUZ --> MUT
    BNK --> MUT
```

> **Tahsilat Öncelik Sırası:** `İcra Masrafı` → `Temerrüt Faizi` → `Gecikme Faizi` → `Anapara` → artan tutar `Avans Havuzu`.

---

## 4. Bir Olay Olduğunda Otomatik Doğan Zincirler (Tetikleme)

```mermaid
flowchart TD
    E1["Site Kurulumu"] --> E1A["Bloklar (blok başına bölüm) + Teknik 'genel' Cüzdan"]
    E1A --> E1B["'Tüm blokları yönet' kapalıysa Harici Yönetim izolasyonu"]

    E2["Bölüm Satışı / Kiracı Çıkışı"] --> E2A["Eski rol + bağlı 'sakin' hane halkı -> gecmis_sakinler"]
    E2A --> E2B["Ay ortasıysa Kıstelyevm Tahakkuk düzeltmesi"]

    E3["Davet Kabulü (ikinci site)"] --> E3A["Yerel Kişi + Global Kişi -> kisiBirlestir (tek kimlik)"]
    E3A --> E3B["kisi_birlestirme_log + denetim_kayitlari"]

    E4["Dönem Kapanışı"] --> E4A["Aktif Bütçe -> eski_butceler arşivi"]
    E4A --> E4B["Yeni dönem Bütçe / Alt Bütçe"]

    E5["Yönetici Değişimi"] --> E5A["devir_teslim_tutanaklari (onayBekliyor)"]
    E5A --> E5B["Eski yönetici -> /panel/arsiv (tarih sınırlı salt okunur)"]

    E6["Dava / İcra Açılışı"] --> E6A["Tahakkuk yasal takip tarihleri + temerrüt faizi"]
    E6A --> E6B["Avukat paneline (/panel/avukat) dosya görünürlüğü"]

    E7["SMS Bildirim Tetikleme"] --> E7A["organizasyon_sms_bakiyeleri atomik rezervasyon"]
    E7A --> E7B["Başarısızsa sms_kontor_hareketleri ile otomatik iade"]

    E8["Her Kritik Yazma / TCKN / Plaka Okuma"] --> E8A["denetim_kayitlari (mask_sensitive_fields)"]
```

---

## 5. Kapsamlı İlişki ve Bağlılık Tablosu

| Unsur | Bağlı Olduğu Üst / Ana Unsur | Tür / Kardinalite | Doğurduğu / Etkilediği Unsurlar | Kritik Kural / Sınır |
|---|---|---|---|---|
| **Sistem Yöneticisi** | Platform geneli | Bağımsız | `sistem_ayarlar`, `organizasyonlar` onayı, `kvkk_talepleri` takibi | `/sistem` paneli; normal yönetici değildir |
| **Organizasyon (Firma)** | Sistem | `1:N` `yapilar` | `organizasyon_yetkileri`, `organizasyon_sms_bakiyeleri`, `sms_kontor_hareketleri` | Abonelik bitişinde `15 gün` grace period; tahsilat durmaz |
| **Toplu Yapı (Site)** | `organizasyonlar` (opsiyonel) | `1:N` alt `blok`/`tesis` | `cuzdanlar`, `butceler`, `ic_tahakkuk` (site payı) | `Harici Yönetim` bloğun iç verisini göremez |
| **Blok / Apartman** | Site (`ust_yapi_id`) veya bağımsız | `1:N` `bolumler` | `cuzdanlar`, `butceler`, `kararlar`, `duyurular`, `talepler`, `belgeler` | Blok = `tip: ana` + `ust_yapi_id` zorunlu |
| **Tesis** | Site (`ust_yapi_id`) | `1:N` ortak alan | `ortak_alan_kurallari`, `ortak_alan_rezervasyonlari` | Rezervasyonda `EXCLUDE USING gist` çakışma engeli |
| **Bölüm** | Blok / Apartman | `1:N` rol, tahakkuk | `kisi_roller`, `tahakkuklar`, `gecmis_sakinler`, `yapi_hayati_bilgiler`, `anket_oylari` | Aktif malik `hisse_orani` toplamı = `1.0` |
| **Kullanıcı** | Auth kimliği (`auth_uid`) | `1:1?` `kisiler` | `kullanici_cihazlari`, oturum/guard | Her `Kişi`nin henüz `Kullanıcı`sı olmayabilir |
| **Kişi** | Global tekil aktör | `1:N` `kisi_roller` | `kisi_hassas_veriler`, `iletisimler`, `kisi_tanimlayicilar`, `kisi_ibanlari` | Tek kişi birden çok sitede farklı roller alabilir |
| **Kişi Daveti** | `kisiler`, `yapilar`/`bolumler` | `N:1` hedef | Kabulde `kisi_roller`, gerekirse `kisi_birlestirme_log` | Şifre yönetici tarafından belirlenmez |
| **Kişi Rolü** | `kisiler` ↔ `yapilar`/`bolumler` | `N:M` köprü | `yapi_yetkileri`, panel yönlendirmesi, `gecmis_sakinler` | Yetkinin **tek doğruluk kaynağı** |
| **Yapı Yetkisi** | `auth_uid` ↔ `yapilar` | `N:M` özet | `RLS` ve `GoRouter` erişim izni | `yonetici_aktif_mi = TRUE` yoksa blok kapalı |
| **Bütçe / Alt Bütçe** | `yapilar` | `1:N` `alt_butceler` | `tahakkuklar`, kapanışta `eski_butceler` | `acilis_devri` alt bütçe gerçekleşenini şişirmez |
| **İşletme Projesi** | `yapilar` | `1:N` `proje_taksit_planlari` | `butceler`, `tahakkuklar` | `aktifProjeGeciciMi` → `Geçici Bütçe` rozeti |
| **Periyodik Şablon** | `yapilar`, `alt_butceler` | `1:N` `periyodik_uretim_log` | Otomatik `tahakkuklar` | `periyodik_uretim_log` çift üretimi engeller |
| **Sayaç Dağıtımı** | `yapilar`, `bolumler` | `1:N` bölüm payları | `tahakkuklar` | `HALF_UP` + `Largest Remainder`; 0 tüketimde %100 ortak pay |
| **Tahakkuk** | `yapilar`, `kaynak`, `hedef`, (`bolum`) | Merkez hareket | `faiz_indirimleri`, `tahsilatlar`, `ters_kayit`, `davalar` | **Silinemez**; `bakiye = anapara + gecikme + temerrüt` |
| **Ters Kayıt** | Orijinal `tahakkuklar` | `1:1` karşıt kayıt | `faiz_indirimleri (tersKayit)`, `tahsilatlar (mahsup)` | Gerçek tahsilatı olan tahakkuka doğrudan yapılamaz |
| **Tahsilat** | `tahakkuklar`, `cuzdanlar` | `N:1` ödeme | `cuzdanlar` bakiyesi, fazla ödemede `avans_bakiyeleri` | **Silinemez**; `mahsup` gerçek tahsilat sayılmaz |
| **Avans Havuzu** | `bolumler` / `kisiler` | `1:N` `avans_hareketleri` | `tahsilatlar (avansMahsup)` | Gerçek paradır; gelecek borca mahsup edilir |
| **Ödeme Bildirimi (Dekont)** | `yapilar`, `bolumler`, `kisiler` | Onay bekleyen kayıt | Onayda gerçek `tahsilatlar` | Aktif `yonetici` eklerse doğrudan onaylanır |
| **Ödeme Niyeti (POS)** | `yapilar`, `yapi_pos_yapilandirmalari` | Çevrimiçi oturum | Webhook'ta `tahsilatlar`, iadede `odeme_iade_hareketleri` | POS anahtarları istemciye kapalıdır |
| **Banka Hareketi** | `cuzdanlar (banka)`, `banka_ekstre_sablonlari` | `N:1` ekstre satırı | Eşleşince `tahsilatlar`, `kasa_mutabakatlari` | MT940 / şablonla toplu eşleştirme |
| **Cüzdan** | `yapilar`, `fon_turu` | `1:N` hareket | `cuzdan_transferleri`, `kasa_mutabakatlari` | Hareketi olan silinemez; `genel` cüzdan gizlidir |
| **Kasa Mutabakatı** | `cuzdanlar`, `banka_hareketleri` | Dönem kontrol | `mutabakat_uyarilari`, `denetim_serhleri` | `REPLAY_LIMIT_ASILDI` uyarıya düşer |
| **Dava / İcra** | `yapilar`, `avukat`, `tahakkuklar` | `1:N` not/masraf | `dava_durusma_notlari`, `dava_masraflari`, `ozel_hukuk_kayitlari` | Sadece yönetici ve atanan `avukat` görür |
| **Karar Defteri** | `yapilar` | `1:N` resmi karar | `faiz_indirimleri` dayanağı, `genel_kurullar` sonucu | `kararNo` yapı içinde tekil; PDF max `10 MB` |
| **Genel Kurul** | `yapilar`, `kararlar` | `1:N` hazirun/vekalet | `genel_kurul_hazirun`, `genel_kurul_vekaletler` | Varsayılan hafif akış `Anket + Karar PDF` |
| **Anket** | `yapilar` (`hedefRoller`) | `1:N` `anket_oylari` | Bölüm bazlı tekil oy | `UNIQUE(anket_id, bolum_id)` |
| **Talep / Blok Notu** | `yapilar`, `bolumler`, `kisiler` | İş akışı | `tedarikci_is_emirleri`, `bildirim_kuyrugu` | Ayrı `blok_notlari` tablosu yoktur |
| **Denetim Şerhi** | `yapilar`, `denetci` | Append-only | Yönetime resmi şerh | Denetçinin tek yazma alanı |
| **Tedarikçi Süreci** | `yapilar`, `tedarikci` | 3 tablo zinciri | `tedarikci_teklifleri` → `tedarikci_sozlesmeleri` → `tedarikci_is_emirleri` | Tedarikçi yapı/kişi/finans listesini görmez |
| **Personel Süreci** | `yapilar`, `personel (gorev_alani)` | Alana göre ayrık | `guvenlik_kayitlari`, `kargo_emanet`, `teknik_olcum`, `temizlik_stok`, `gorev/izin/vardiya` | Finans, borç ve yapı ekleme kapalı |
| **Devir-Teslim** | `yapilar`, eski/yeni `yonetici` | Geçiş tutanağı | Eski yönetici için salt-okunur `/panel/arsiv` | `7 gün` yanıtsızsa hatırlatma/itiraz akışı |
| **Bildirim Kuyruğu** | `iletisimler`, `kullanici_cihazlari` | `push \| sms \| eposta` | Gönderim + SMS kontör düşümü/iadesi | `dedupeKey` ve süpresyon listesi kontrolü |
| **Rapor İşi** | `yapilar`, `yonetici`/`denetci` | Arka plan iş | `pdf`/`xlsx` + `V4 Signed URL` | PDF'te `TL`, `Sayfa X / Y`, QR |
| **Denetim Kaydı** | Tüm modüller | Append-only log | Güvenlik ve yasal iz | `mask_sensitive_fields` zorunlu |

---

## 6. Görünürlük ve İzolasyon Sınırları (Özet)

| Kavram / Veri | Yönetici | Site Yöneticisi (Harici Blok) | Denetçi | Temsilci | Malik / Kiracı | Sakin (Hane) | Personel | Avukat | Tedarikçi |
|---|:---:|:---:|:---:|:---:|:---:|:---:|:---:|:---:|:---:|
| **Yapı / Daire Listesi** | Kendi yapısı | **Kapalı** | Salt okunur | Kendi bloğu | Kendi dairesi | Kendi dairesi | Atandığı yapı | **Kapalı** | **Kapalı** |
| **Kasa / Banka / Bütçe** | Tam | **Kapalı** | Salt okunur | Blok özeti | **Kapalı** | **Kapalı** | **Kapalı** | **Kapalı** | **Kapalı** |
| **Borç / Tahakkuk / Dekont** | Tam | **Kapalı** | Salt okunur | Özet (maskeli) | Kendi (+malik:kiracı) | **Kapalı** | **Kapalı** | Dava bağlantılı | **Kapalı** |
| **Teknik `genel` Cüzdan** | **Gizli** | **Gizli** | **Gizli** | **Gizli** | **Gizli** | **Gizli** | **Gizli** | **Gizli** | **Gizli** |
| **Dava / Özel Hukuk** | Tam | **Kapalı** | Salt okunur | **Kapalı** | **Kapalı** | **Kapalı** | **Kapalı** | Atanan dosya | **Kapalı** |
| **İş Emri / Teklif / Sözleşme** | Tam | **Kapalı** | Salt okunur | **Kapalı** | **Kapalı** | **Kapalı** | **Kapalı** | **Kapalı** | Kendi işi |
| **Duyuru / Talep / Anket** | Tam | **Kapalı** | Salt okunur | Kendi bloğu | Evet | Evet | Görev/özet | **Kapalı** | **Kapalı** |
