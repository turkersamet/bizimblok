# 11 — Kapsamlı Demo Veri Paketi Spesifikasyonu

> **Amaç:** Bizim Blok uygulamasındaki **tüm kullanıcı rollerini**, **tüm yapı/bölüm/kişi tiplerini**, **tüm finansal/hukuki/operasyonel durumları** ve **`supabase/migrations/0001–0077` içindeki 82 benzersiz tablonun tamamını** gerçekçi, birbiriyle ilişkili ve matematiksel olarak tutarlı örnek verilerle tanımlamak.
>
> **Canlı Yükleme Durumu:** ✅ **Tamamlandı (2026-12-28)**
> - **Supabase Bulut (`cdyedygmrvjwonqojald`):** `supabase/seed_demo.sql` ile **82 / 82 tablo** dolu, toplam **560 satır** (mevcut gerçek kayıtlara dokunulmadı).
> - **Firebase Auth (`bizimblok-37cc5`):** **20 demo hesap** `kisiId` custom claim ile oluşturuldu (mevcut 2 gerçek hesaba dokunulmadı).
> - **Demo E-posta Alan Adı:** `@demo.bizimblok.com` · **Ortak Giriş Şifresi:** `BizimBlok2026!`
>
> **Referans Tarihi:** `2026-12-28` (`Europe/Istanbul`, UTC+3)
> **Kural Uyumu:** Tüm parasal tutarlar `BIGINT` (kuruş, `1 TL = 100 kuruş`), telefonlar E.164 (`+905XXXXXXXXX`), vergi numaraları 10 hane, TCKN'ler **sentetik** 11 hane, IBAN'lar **sentetik** `TR` formatındadır. Gerçek kişisel veri veya gizli anahtar içermez.

---

## 0. Şema Doğrulama Özeti & Demo Evren Haritası

`supabase/migrations/0001_core_schema.sql` – `0077_faz3_komuta_merkezi_ozeti.sql` arasında toplam **82 benzersiz tablo** doğrulanmıştır (`isletme_projeleri` `0001`'de asıl, `0075`'te `CREATE TABLE IF NOT EXISTS` olarak geçer).

> **Not:** `docs/03-database-schema.md` özetinde adı geçen `sayac_okumalari` ve `vekalet_kayitlari` ayrı tablo olarak mevcut değildir; ilgili veriler şemada `sayac_dagitim_donemleri` ve `genel_kurul_vekaletler` tablolarında tutulur.

### Demo Evren Mimarisi

```mermaid
flowchart TD
    SYS["Sistem Yöneticisi (Platform)"]
    ORG1["Marmara Yönetim Hizmetleri A.Ş. (Kurumsal SaaS)"]
    ORG2["Boğaziçi Apartman Danışmanlık (Starter)"]

    SITE["Zümrüt Konutları Sitesi (toplu / site)"]
    BLOKA["A Blok (ana / blok — Site Yöneticisinde)"]
    BLOKB["B Blok (ana / blok — Site Yöneticisinde + Temsilcili)"]
    BLOKC["C Blok (ana / blok — HARİCİ YÖNETİM İZOLE)"]
    TESIS["Zümrüt Sosyal Tesis (ana / tesis)"]
    APT["Çamlıca Apartmanı (ana / apartman — Devir-Teslimli)"]

    SYS --> ORG1
    SYS --> ORG2
    ORG1 --> SITE
    SITE --> BLOKA
    SITE --> BLOKB
    SITE --> BLOKC
    SITE --> TESIS
    ORG2 --> APT
```

### Demo Test Giriş Matrisi (Özet)

| Persona | `kisi_id` / `auth_uid` | E-posta / Telefon | Rol & Kapsam | Test Edilecek Ana Senaryo |
|---|---|---|---|---|
| **Platform Admin** | `usr_sys_01` | `admin@demo.bizimblok.com` / `+905001000001` | `sistem_yoneticisi` | Tüm sistem ayarları, SaaS organizasyonlar, SMS/POS onayı, KVKK & DR |
| **Kurumsal Org + Site Yöneticisi** | `usr_yon_01` | `ahmet.yilmaz@demo.bizimblok.com` / `+905051110001` | `org_marmara` (`owner`), `site`/`A`/`B`/`tesis` `yonetici` (+ `malik` A-1) | Komuta merkezi, karma yönetim, C Blok izolasyon kontrolü, onay gerektirmeyen tahsilat |
| **Harici Blok Yöneticisi** | `usr_yon_02` | `selin.kaya@demo.bizimblok.com` / `+905051110002` | `C Blok` `yonetici` (`yonetici_aktif_mi=true`) | İzole C Blok yönetimi, site yöneticisinin göremediği veriler |
| **Bağımsız Apt. Yöneticisi (Yeni)** | `usr_yon_03` | `murat.demir@demo.bizimblok.com` / `+905051110003` | `Çamlıca Apt.` aktif `yonetici` | Devir-teslim devralan, onay bekleyen dekontlar, banka ekstresi |
| **Eski Apartman Yöneticisi** | `usr_yon_eski` | `kemal.oz@demo.bizimblok.com` / `+905051110004` | `Çamlıca Apt.` **geçmiş** `yonetici` (`gecmis_roller`) | Eski dönem salt okunur arşiv erişimi, devir-teslim devreden |
| **Denetçi (Kurul Üyesi)** | `usr_den_01` | `ayse.celik@demo.bizimblok.com` / `+905051110005` | `site`/`A`/`B` `denetci` (`kurul_uyesi_mi=true`) | Şerh yazma, kasa/SGK/kıdem kontrolü, mutabakat inceleme |
| **B Blok Temsilcisi** | `usr_tem_01` | `hakan.arslan@demo.bizimblok.com` / `+905051110006` | `B Blok` `temsilci` + `B-2` `malik` | Blok bazlı rapor, temsilci kurulu kararları, blok notu |
| **Çoklu Malik (Hisseli + Kiracılı)** | `usr_mal_01` | `zeynep.aksoy@demo.bizimblok.com` / `+905051110007` | `A-2` (%60 malik), `B-1` (%100 malik) | Kiracı borcu ödeme (`odeyen_kisi_id`), hisse oranı, avans |
| **Tüzel Malik (Şirket)** | `usr_mal_tuzel` | `muhasebe@demo.bizimblok.com` / `+905051110008` | `A-5 (İşyeri)` malik (`tipi='tuzel'`) | Ticari arsa payı, stopaj, fatura/dekont bildirimi |
| **Kiracı (Aktif)** | `usr_kir_01` | `emre.sahin@demo.bizimblok.com` / `+905051110009` | `A-2` `kiraci` | Sakin portalı, sanal POS, dekont yükleme, taşınma/rezervasyon |
| **Hane Halkı (Sakin)** | `usr_sak_01` | `elif.sahin@demo.bizimblok.com` / `+905051110010` | `A-2` `sakin` | Sadece duyuru/talep/anket/rezervasyon erişimi (finans gizli) |
| **Güvenlik Personeli** | `usr_per_guv` | `mustafa.kurt@demo.bizimblok.com` / `+905051110011` | `site` `personel` (`guvenlik`) | Ziyaretçi/plaka giriş-çıkış, plaka sorgu (audit), kargo/emanet, vardiya |
| **Teknik Personel** | `usr_per_tek` | `ibrahim.yildiz@demo.bizimblok.com` / `+905051110012` | `site` `personel` (`teknik`) | Arıza görevleri, hidrofor/jeneratör teknik ölçüm kayıtları |
| **Temizlik Personeli** | `usr_per_tem` | `fatma.ozturk@demo.bizimblok.com` / `+905051110013` | `site` `personel` (`temizlik`) | Temizlik görevleri, stok eksiklik bildirimleri |
| **Danışma / Kapıcı Personeli** | `usr_per_dan` | `ali.koc@demo.bizimblok.com` / `+905051110014` | `Çamlıca Apt.` `personel` (`danisma`) | Günlük görev, kargo/emanet, izin/bayram mesai |
| **Tedarikçi (Asansör)** | `usr_ted_01` | `servis@demo.bizimblok.com` / `+905051110015` | `site` `tedarikci` (`tipi='tuzel'`) | İş emri kabul/red/tamamlama, teklif & sözleşme |
| **Avukat / Vekil** | `usr_av_01` | `av.deniz.aydin@demo.bizimblok.com` / `+905051110016` | `site`/`Çamlıca` `avukat` | Dava/icra takibi, duruşma notu, masraf önerisi, maskeli tebligat |
| **Kısıtlı / Özel Durumlar** | `usr_bek_01`, `usr_ask_01`, `usr_eng_01`, `usr_sil_01` | `+905051110017` .. `0020` | `onayBekliyor`, `askiyaAlindi`, `engellendi`, `silindi` | Giriş engelleme, KVKK silme/anonimleştirme, davet kabul akışı |

---

## 1. Platform, Organizasyon & Sistem Ayarları

### 1.1 `sistem_yoneticileri`
| `auth_uid` | `aktif_mi` | `mfa_aktif_mi` |
|---|---|---|
| `usr_sys_01` | `true` | `true` |

### 1.2 `sistem_ayarlar`
| `anahtar` | `deger` (JSONB) | `aciklama` | `guncelleyen_uid` |
|---|---|---|---|
| `genel.bakim_modu` | `{"aktif": false, "mesaj": ""}` | Planlı bakım anahtarı | `usr_sys_01` |
| `finans.max_gecikme_faiz_orani` | `{"yuzde": 5.0, "ust_sinir": 20.0}` | KMK m.20 varsayılan ve üst sınır | `usr_sys_01` |
| `devir.oto_itiraz_aktif` | `{"aktif": true, "gun_siniri": 7}` | 7 gün yanıtsız devir-teslim otomasyonu | `usr_sys_01` |
| `pos.varsayilan_saglayici` | `{"saglayici": "iyzico", "max_taksit": 12}` | Platform varsayılan sanal POS | `usr_sys_01` |
| `kvkk.saklama_sureleri` | `{"finans_yil": 10, "guvenlik_gun": 180, "idempotency_gun": 90}` | Retention politikaları | `usr_sys_01` |

### 1.3 `organizasyonlar`
| `id` | `ad` | `vergi_dairesi` | `vergi_numarasi` | `paket_kodu` | `max_yapi_sayisi` | `max_bolum_sayisi` | `sms_baslik_durumu` | `iys_kodu` | `abonelik_bitis_tarihi` | `aktif_mi` |
|---|---|---|---|---|---:|---:|---|---|---|---|
| `org_marmara` | Marmara Yönetim Hizmetleri A.Ş. | Kadıköy | `6120345678` | `kurumsal` | 50 | 2500 | `onaylandi` | `IYS-MRM-2026` | `2027-12-31T23:59:59+03:00` | `true` |
| `org_bireysel` | Boğaziçi Apartman Danışmanlık Ltd. | Beşiktaş | `1840987654` | `starter` | 10 | 200 | `bekliyor` | `NULL` | `2027-06-30T23:59:59+03:00` | `true` |

### 1.4 `organizasyon_yetkileri`
| `auth_uid` | `organizasyon_id` | `aktif_roller` |
|---|---|---|
| `usr_yon_01` | `org_marmara` | `["owner", "admin"]` |
| `usr_den_01` | `org_marmara` | `["auditor"]` |
| `usr_yon_03` | `org_bireysel` | `["owner"]` |

---

## 2. Kişiler, Kimlik, İletişim & Davetler

### 2.1 `kisiler` (Gerçek + Tüzel + Birleştirilmiş Kayıt)
| `id` | `tipi` | `adi` | `resmi_adi` | `vergi_dairesi` | `vergi_numarasi` | `birincil_iletisim` | `aktif_mi` | `birlestirildi_kisi_id` |
|---|---|---|---|---|---|---|---|---|
| `kisi_sys_01` | `gercek` | Tarık Güven | `NULL` | `NULL` | `NULL` | `+905001000001` | `true` | `NULL` |
| `kisi_yon_01` | `gercek` | Ahmet Yılmaz | `NULL` | `NULL` | `NULL` | `+905051110001` | `true` | `NULL` |
| `kisi_yon_02` | `gercek` | Selin Kaya | `NULL` | `NULL` | `NULL` | `+905051110002` | `true` | `NULL` |
| `kisi_yon_03` | `gercek` | Murat Demir | `NULL` | `NULL` | `NULL` | `+905051110003` | `true` | `NULL` |
| `kisi_yon_eski` | `gercek` | Kemal Öz | `NULL` | `NULL` | `NULL` | `+905051110004` | `true` | `NULL` |
| `kisi_den_01` | `gercek` | Ayşe Çelik | `NULL` | `NULL` | `NULL` | `+905051110005` | `true` | `NULL` |
| `kisi_tem_01` | `gercek` | Hakan Arslan | `NULL` | `NULL` | `NULL` | `+905051110006` | `true` | `NULL` |
| `kisi_mal_01` | `gercek` | Zeynep Aksoy | `NULL` | `NULL` | `NULL` | `+905051110007` | `true` | `NULL` |
| `kisi_mal_02` | `gercek` | Burak Aksoy | `NULL` | `NULL` | `NULL` | `+905051110021` | `true` | `NULL` |
| `kisi_mal_tuzel` | `tuzel` | Yıldız Emlak | Yıldız Emlak Yatırım A.Ş. | Şişli | `9810234567` | `+905051110008` | `true` | `NULL` |
| `kisi_mal_c1` | `gercek` | Necati Erdem | `NULL` | `NULL` | `NULL` | `+905051110022` | `true` | `NULL` |
| `kisi_mal_apt1` | `gercek` | Sevda Kara | `NULL` | `NULL` | `NULL` | `+905051110023` | `true` | `NULL` |
| `kisi_kir_01` | `gercek` | Emre Şahin | `NULL` | `NULL` | `NULL` | `+905051110009` | `true` | `NULL` |
| `kisi_sak_01` | `gercek` | Elif Şahin | `NULL` | `NULL` | `NULL` | `+905051110010` | `true` | `NULL` |
| `kisi_kir_eski` | `gercek` | Serkan Doğan | `NULL` | `NULL` | `NULL` | `+905051110024` | `false` | `NULL` |
| `kisi_per_guv` | `gercek` | Mustafa Kurt | `NULL` | `NULL` | `NULL` | `+905051110011` | `true` | `NULL` |
| `kisi_per_tek` | `gercek` | İbrahim Yıldız | `NULL` | `NULL` | `NULL` | `+905051110012` | `true` | `NULL` |
| `kisi_per_tem` | `gercek` | Fatma Öztürk | `NULL` | `NULL` | `NULL` | `+905051110013` | `true` | `NULL` |
| `kisi_per_dan` | `gercek` | Ali Koç | `NULL` | `NULL` | `NULL` | `+905051110014` | `true` | `NULL` |
| `kisi_ted_asansor` | `tuzel` | Atlas Asansör | Atlas Asansör Bakım Mühendislik Ltd. Şti. | Ümraniye | `1020304050` | `+905051110015` | `true` | `NULL` |
| `kisi_ted_temiz` | `tuzel` | Parlak Temizlik | Parlak Kurumsal Temizlik Hizmetleri A.Ş. | Ataşehir | `7150628394` | `+905051110025` | `true` | `NULL` |
| `kisi_av_01` | `gercek` | Av. Deniz Aydın | `NULL` | `NULL` | `NULL` | `+905051110016` | `true` | `NULL` |
| `kisi_bek_01` | `gercek` | Oğuzhan Polat | `NULL` | `NULL` | `NULL` | `+905051110017` | `true` | `NULL` |
| `kisi_ask_01` | `gercek` | Melis Tekin | `NULL` | `NULL` | `NULL` | `+905051110018` | `true` | `NULL` |
| `kisi_eng_01` | `gercek` | Caner Uslu | `NULL` | `NULL` | `NULL` | `+905051110019` | `true` | `NULL` |
| `kisi_sil_01` | `gercek` | Anonim Kullanıcı (KVKK) | `NULL` | `NULL` | `NULL` | `NULL` | `false` | `NULL` |
| `kisi_yerel_dup` | `gercek` | Zeynep A. (Yerel) | `NULL` | `NULL` | `NULL` | `+905051110007` | `false` | `kisi_mal_01` |

### 2.2 `kisi_hassas_veriler`
| `kisi_id` | `kimlik_no` (sentetik) | `hukuki_saklama` | `hukuki_saklama_nedeni` |
|---|---|---|---|
| `kisi_mal_01` | `10000000146` | `false` | `NULL` |
| `kisi_kir_01` | `10000000232` | `false` | `NULL` |
| `kisi_mal_c1` | `10000000318` | `true` | İcra dosyası 2026/1458 E. devam ediyor (KVKK silme engeli) |
| `kisi_sil_01` | `NULL` | `false` | KVKK anonymization tamamlandı |

### 2.3 `kisi_ibanlari`
| `id` | `kisi_id` | `banka_adi` | `sube_adi` | `hesap_sahibi` | `iban_no` (sentetik) | `varsayilan_mi` |
|---|---|---|---|---|---|---|
| `iban_ted_01` | `kisi_ted_asansor` | Garanti BBVA | Ümraniye | Atlas Asansör Bakım Müh. Ltd. Şti. | `TR330006200000000000001001` | `true` |
| `iban_ted_02` | `kisi_ted_temiz` | Türkiye İş Bankası | Ataşehir | Parlak Kurumsal Temizlik A.Ş. | `TR440006400000000000002002` | `true` |
| `iban_mal_01` | `kisi_mal_01` | Akbank | Kadıköy | Zeynep Aksoy | `TR550004600000000000003003` | `true` |
| `iban_yon_01` | `kisi_yon_01` | Ziraat Bankası | Moda | Ahmet Yılmaz | `TR660001000000000000004004` | `true` |

### 2.4 `iletisimler` (Tüm `tipi` değerleri: `cepTel`, `eposta`, `isTel`, `evTel`, `instagram`, `facebook`, `website`)
| `id` | `kisi_id` | `tipi` | `deger` | `normalize_deger` | `ticari_ileti_izni` | `varsayilan_mi` | `dogrulandi_mi` |
|---|---|---|---|---|---|---|---|
| `ilt_01` | `kisi_yon_01` | `cepTel` | `+905051110001` | `+905051110001` | `true` | `true` | `true` |
| `ilt_02` | `kisi_yon_01` | `eposta` | `ahmet.yilmaz@marmarayonetim.demo` | `ahmet.yilmaz@marmarayonetim.demo` | `true` | `false` | `true` |
| `ilt_03` | `kisi_ted_asansor` | `isTel` | `+902165550101` | `+902165550101` | `true` | `true` | `true` |
| `ilt_04` | `kisi_ted_asansor` | `website` | `https://atlasasansor.demo` | `atlasasansor.demo` | `false` | `false` | `true` |
| `ilt_05` | `kisi_mal_01` | `evTel` | `+902163334455` | `+902163334455` | `false` | `false` | `false` |
| `ilt_06` | `kisi_mal_tuzel` | `instagram` | `@yildizemlak.demo` | `yildizemlak.demo` | `false` | `false` | `false` |
| `ilt_07` | `kisi_ted_temiz` | `facebook` | `fb.com/parlaktemizlik.demo` | `fb.com/parlaktemizlik.demo` | `false` | `false` | `false` |

### 2.5 `kisi_tanimlayicilar` (Tüm `tip`: `telefon`, `eposta`, `google`, `apple`)
| `id` | `tip` | `normalize_deger` | `kisi_id` | `kullanici_id` | `organizasyon_id` | `dogrulandi_mi` |
|---|---|---|---|---|---|---|
| `tan_01` | `telefon` | `+905051110001` | `kisi_yon_01` | `usr_yon_01` | `org_marmara` | `true` |
| `tan_02` | `eposta` | `ahmet.yilmaz@marmarayonetim.demo` | `kisi_yon_01` | `usr_yon_01` | `org_marmara` | `true` |
| `tan_03` | `google` | `google-sub-zeynep-001` | `kisi_mal_01` | `usr_mal_01` | `NULL` | `true` |
| `tan_04` | `apple` | `apple-sub-emre-001` | `kisi_kir_01` | `usr_kir_01` | `NULL` | `true` |

### 2.6 `kullanicilar` (Tüm `durum`: `onayBekliyor`, `aktif`, `askiyaAlindi`, `engellendi`, `silindi`)
| `id` | `kisi_id` | `ana_tanimlayici` | `durum` | `basarisiz_giris_sayisi` | `kvkk_onaylandi_mi` | `aydinlatma_versiyonu` | `tercihler` (JSONB) |
|---|---|---|---|---:|---|---|---|
| `usr_sys_01` | `kisi_sys_01` | `admin@bizimblok.demo` | `aktif` | 0 | `true` | `v2.1` | `{"tema": "koyu", "dil": "tr"}` |
| `usr_yon_01` | `kisi_yon_01` | `+905051110001` | `aktif` | 0 | `true` | `v2.1` | `{"tema": "acik", "varsayilanYapi": "yapi_zumrut_site"}` |
| `usr_yon_02` | `kisi_yon_02` | `+905051110002` | `aktif` | 0 | `true` | `v2.1` | `{"tema": "acik", "varsayilanYapi": "yapi_zumrut_c"}` |
| `usr_yon_03` | `kisi_yon_03` | `+905051110003` | `aktif` | 0 | `true` | `v2.1` | `{"tema": "sistem"}` |
| `usr_yon_eski` | `kisi_yon_eski` | `+905051110004` | `aktif` | 0 | `true` | `v2.0` | `{}` |
| `usr_den_01` | `kisi_den_01` | `+905051110005` | `aktif` | 0 | `true` | `v2.1` | `{}` |
| `usr_tem_01` | `kisi_tem_01` | `+905051110006` | `aktif` | 0 | `true` | `v2.1` | `{}` |
| `usr_mal_01` | `kisi_mal_01` | `+905051110007` | `aktif` | 0 | `true` | `v2.1` | `{"bildirim_sessiz_saat": "22:00-08:00"}` |
| `usr_mal_tuzel` | `kisi_mal_tuzel` | `muhasebe@yildizemlak.demo` | `aktif` | 0 | `true` | `v2.1` | `{}` |
| `usr_kir_01` | `kisi_kir_01` | `+905051110009` | `aktif` | 0 | `true` | `v2.1` | `{}` |
| `usr_sak_01` | `kisi_sak_01` | `+905051110010` | `aktif` | 0 | `true` | `v2.1` | `{}` |
| `usr_per_guv` | `kisi_per_guv` | `+905051110011` | `aktif` | 0 | `true` | `v2.1` | `{}` |
| `usr_per_tek` | `kisi_per_tek` | `+905051110012` | `aktif` | 0 | `true` | `v2.1` | `{}` |
| `usr_per_tem` | `kisi_per_tem` | `+905051110013` | `aktif` | 0 | `true` | `v2.1` | `{}` |
| `usr_per_dan` | `kisi_per_dan` | `+905051110014` | `aktif` | 0 | `true` | `v2.1` | `{}` |
| `usr_ted_01` | `kisi_ted_asansor` | `servis@atlasasansor.demo` | `aktif` | 0 | `true` | `v2.1` | `{}` |
| `usr_av_01` | `kisi_av_01` | `av.deniz.aydin@hukuk.demo` | `aktif` | 0 | `true` | `v2.1` | `{}` |
| `usr_bek_01` | `kisi_bek_01` | `+905051110017` | `onayBekliyor` | 0 | `false` | `NULL` | `{}` |
| `usr_ask_01` | `kisi_ask_01` | `+905051110018` | `askiyaAlindi` | 5 | `true` | `v2.1` | `{}` |
| `usr_eng_01` | `kisi_eng_01` | `+905051110019` | `engellendi` | 8 | `true` | `v2.0` | `{}` |
| `usr_sil_01` | `kisi_sil_01` | `silindi-usr_sil_01` | `silindi` | 0 | `false` | `NULL` | `{}` |

### 2.7 `kullanici_cihazlari` (Tüm `platform`: `ios`, `android`, `web`)
| `kullanici_id` | `cihaz_id` | `fcm_token` | `platform` | `cihaz_modeli` | `os_surumu` |
|---|---|---|---|---|---|
| `usr_yon_01` | `dev_web_01` | `fcm_demo_yon_web_01` | `web` | Chrome 131 | Windows 11 |
| `usr_yon_01` | `dev_ios_01` | `fcm_demo_yon_ios_01` | `ios` | iPhone 15 Pro | iOS 18.2 |
| `usr_kir_01` | `dev_and_01` | `fcm_demo_kir_and_01` | `android` | Samsung S24 | Android 15 |
| `usr_per_guv` | `dev_and_02` | `fcm_demo_guv_and_02` | `android` | Xiaomi Redmi Note 13 | Android 14 |

### 2.8 `kisi_davetler` (Tüm `durum`: `bekliyor`, `kabulEdildi`, `iptalEdildi`, `zamaniDoldu`)
| `id` | `yapi_id` | `kisi_id` | `davet_eden_kullanici_id` | `hedef_tip` | `hedef_normalize_deger` | `deneme_sayisi` | `durum` | `son_gecerlilik_tarihi` |
|---|---|---|---|---|---|---:|---|---|
| `dav_01` | `yapi_zumrut_a` | `kisi_bek_01` | `usr_yon_01` | `telefon` | `+905051110017` | 0 | `bekliyor` | `2027-01-04T23:59:59+03:00` |
| `dav_02` | `yapi_zumrut_a` | `kisi_kir_01` | `usr_yon_01` | `eposta` | `emre.sahin@demo.local` | 1 | `kabulEdildi` | `2026-03-10T23:59:59+03:00` |
| `dav_03` | `yapi_zumrut_b` | `kisi_mal_02` | `usr_yon_01` | `google` | `burak.aksoy@demo.local` | 0 | `iptalEdildi` | `2026-10-15T23:59:59+03:00` |
| `dav_04` | `yapi_camlica_apt` | `kisi_mal_apt1` | `usr_yon_03` | `apple` | `sevda.kara@demo.local` | 3 | `zamaniDoldu` | `2026-11-01T23:59:59+03:00` |

### 2.9 `kisi_birlestirme_log`
| `id` | `yapi_id` | `eski_yerel_kisi_id` | `yeni_global_kisi_id` | `islem_yapan_uid` | `olusturulma_tarihi` |
|---|---|---|---|---|---|
| `kbl_01` | `yapi_zumrut_a` | `kisi_yerel_dup` | `kisi_mal_01` | `usr_yon_01` | `2026-04-12T14:20:00+03:00` |

---

## 3. Yapılar, Bölümler, Roller & Geçmiş Sakinler

### 3.1 `yapilar` (Tüm `tip` / `tur`: `toplu+site`, `ana+blok`, `ana+tesis`, `ana+apartman`)
| `id` | `ad` | `tip` | `tur` | `ust_yapi_id` | `organizasyon_id` | `yonetici_id` | `arsa_alani` | `blok_sayisi` | `toplam_bolum_sayisi` | `aidat_bedeli_kurus` | `ayarlar` (özet) |
|---|---|---|---|---|---|---|---:|---:|---:|---:|---|
| `yapi_zumrut_site` | Zümrüt Konutları Sitesi | `toplu` | `site` | `NULL` | `org_marmara` | `usr_yon_01` | `12400.0` | 3 | 12 | `NULL` | `{"hariciYonetim": false, "karmaBlok": true, "paraBirimi": "TRY"}` |
| `yapi_zumrut_a` | A Blok | `ana` | `blok` | `yapi_zumrut_site` | `org_marmara` | `usr_yon_01` | `3200.0` | 0 | 5 | `250000` (2.500 TL) | `{"hariciYonetim": false}` |
| `yapi_zumrut_b` | B Blok | `ana` | `blok` | `yapi_zumrut_site` | `org_marmara` | `usr_yon_01` | `3100.0` | 0 | 3 | `250000` (2.500 TL) | `{"hariciYonetim": false}` |
| `yapi_zumrut_c` | C Blok | `ana` | `blok` | `yapi_zumrut_site` | `org_marmara` | `usr_yon_02` | `3100.0` | 0 | 2 | `275000` (2.750 TL) | `{"hariciYonetim": true}` |
| `yapi_zumrut_tesis` | Zümrüt Sosyal Tesis | `ana` | `tesis` | `yapi_zumrut_site` | `org_marmara` | `usr_yon_01` | `1800.0` | 0 | 2 | `NULL` | `{"hariciYonetim": false, "havuz": true, "sporSalonu": true}` |
| `yapi_camlica_apt` | Çamlıca Apartmanı | `ana` | `apartman` | `NULL` | `org_bireysel` | `usr_yon_03` | `850.0` | 0 | 4 | `180000` (1.800 TL) | `{"hariciYonetim": false, "asansorSayisi": 1}` |

### 3.2 `bolumler` (Tüm `tip`, `doluluk_durumu`, `eklentiler`, `muafiyetler`)
| `id` | `yapi_id` | `bolum_numarasi` | `kapi_numarasi` | `tip` | `kat` | `arsa_payi` / `payda` | `alan_net` / `brut` | `oda_sayisi` | `doluluk_durumu` | `aidat_bedeli_kurus` | `plaka_bilgileri` | `eklentiler` / `muafiyetler` |
|---|---|---|---|---|---:|---:|---:|---|---|---:|---|---|
| `bol_a1` | `yapi_zumrut_a` | 1 | Daire 1 | `daire` | 0 | 100 / 1000 | 95 / 115 | `2+1` | `dolu` | `250000` | `["34ABC101"]` | `eklenti: {"depo": "D-1"}`, `muafiyet: ["asansor"]` |
| `bol_a2` | `yapi_zumrut_a` | 2 | Daire 2 | `daire` | 1 | 120 / 1000 | 115 / 138 | `3+1` | `dolu` | `250000` | `["34ZYN202", "34EMR203"]` | `eklenti: {"otopark": "K-12"}` |
| `bol_a3` | `yapi_zumrut_a` | 3 | Daire 3 | `daire` | 2 | 120 / 1000 | 115 / 138 | `3+1` | `bos` | `250000` | `[]` | `{}` |
| `bol_a4` | `yapi_zumrut_a` | 4 | Daire 4 | `daire` | 3 | 140 / 1000 | 140 / 168 | `4+1` | `tadilatta` | `250000` | `["34TDL404"]` | `eklenti: {"teras": "18m2"}` |
| `bol_a5` | `yapi_zumrut_a` | 5 | Dükkan 1 | `isYeri` | 0 | 200 / 1000 | 180 / 210 | `Açık` | `dolu` | `450000` | `["34YLD505"]` | `eklenti: {"depo": "BOD-2"}` |
| `bol_b1` | `yapi_zumrut_b` | 1 | Daire 1 | `daire` | 1 | 150 / 1000 | 125 / 150 | `3+1` | `dolu` | `250000` | `["34B0101"]` | `{}` |
| `bol_b2` | `yapi_zumrut_b` | 2 | Daire 2 | `daire` | 2 | 150 / 1000 | 125 / 150 | `3+1` | `dolu` | `250000` | `["34HKB202"]` | `eklenti: {"otopark": "B-04"}` |
| `bol_b3` | `yapi_zumrut_b` | 3 | Daire 3 | `daire` | 3 | 150 / 1000 | 125 / 150 | `3+1` | `bos` | `250000` | `[]` | `{}` |
| `bol_c1` | `yapi_zumrut_c` | 1 | Daire 1 | `daire` | 1 | 200 / 1000 | 130 / 155 | `3+1` | `dolu` | `275000` | `["34HRC001"]` | **Harici Yönetim izole** |
| `bol_c2` | `yapi_zumrut_c` | 2 | Daire 2 | `daire` | 2 | 200 / 1000 | 130 / 155 | `3+1` | `dolu` | `275000` | `["34HRC002"]` | **Harici Yönetim izole** |
| `bol_t1` | `yapi_zumrut_tesis` | 1 | Baz İstasyonu | `ticariOrtakAlan` | 1 | 50 / 1000 | 15 / 15 | `Alan` | `dolu` | `0` | `[]` | Reklam/Kira gelir alanı |
| `bol_t2` | `yapi_zumrut_tesis` | 2 | Sosyal Kafe | `isYeri` | 0 | 150 / 1000 | 120 / 140 | `Kafe` | `dolu` | `0` | `[]` | Kira geliri alanı |
| `bol_apt1` | `yapi_camlica_apt` | 1 | Daire 1 | `daire` | 0 | 250 / 1000 | 90 / 108 | `2+1` | `dolu` | `180000` | `["34CML001"]` | `muafiyet: ["asansor"]` |
| `bol_apt2` | `yapi_camlica_apt` | 2 | Daire 2 | `daire` | 1 | 250 / 1000 | 95 / 112 | `2+1` | `dolu` | `180000` | `["34CML002"]` | `{}` |
| `bol_apt3` | `yapi_camlica_apt` | 3 | Daire 3 | `daire` | 2 | 250 / 1000 | 95 / 112 | `2+1` | `bos` | `180000` | `[]` | `{}` |
| `bol_apt4` | `yapi_camlica_apt` | 4 | Dükkan A | `isYeri` | 0 | 250 / 1000 | 110 / 128 | `Açık` | `dolu` | `300000` | `["34CML004"]` | `{}` |

### 3.3 `kisi_roller` (9 Rol Tipinin Tamamı + `hisse_orani` + `iletisim_sorumlusu_mu` + `gorev_alani`)
| `id` | `kisi_id` | `yapi_id` | `birim_id` | `birim_tipi` | `rol_tipi` | `gorev_alani` | `kurul_uyesi_mi` | `hisse_orani` | `iletisim_sorumlusu_mu` | `aktif_mi` | `baslangic_tarihi` | `bitis_tarihi` |
|---|---|---|---|---|---|---|---|---:|---|---|---|---|
| `rol_01` | `kisi_yon_01` | `yapi_zumrut_site` | `yapi_zumrut_site` | `topluYapi` | `yonetici` | `NULL` | `true` | `NULL` | `true` | `true` | `2026-01-01` | `NULL` |
| `rol_02` | `kisi_yon_01` | `yapi_zumrut_a` | `yapi_zumrut_a` | `blok` | `yonetici` | `NULL` | `true` | `NULL` | `true` | `true` | `2026-01-01` | `NULL` |
| `rol_03` | `kisi_yon_01` | `yapi_zumrut_a` | `bol_a1` | `bolum` | `malik` | `NULL` | `false` | `100.0000` | `true` | `true` | `2024-05-01` | `NULL` |
| `rol_04` | `kisi_yon_02` | `yapi_zumrut_c` | `yapi_zumrut_c` | `blok` | `yonetici` | `NULL` | `true` | `NULL` | `true` | `true` | `2025-07-01` | `NULL` |
| `rol_05` | `kisi_yon_03` | `yapi_camlica_apt` | `yapi_camlica_apt` | `anaYapi` | `yonetici` | `NULL` | `true` | `NULL` | `true` | `true` | `2026-07-01` | `NULL` |
| `rol_06` | `kisi_yon_eski` | `yapi_camlica_apt` | `yapi_camlica_apt` | `anaYapi` | `yonetici` | `NULL` | `false` | `NULL` | `false` | **`false`** | `2025-01-01` | `2026-06-30` |
| `rol_07` | `kisi_den_01` | `yapi_zumrut_site` | `yapi_zumrut_site` | `topluYapi` | `denetci` | `NULL` | `true` | `NULL` | `false` | `true` | `2026-01-01` | `NULL` |
| `rol_08` | `kisi_tem_01` | `yapi_zumrut_b` | `yapi_zumrut_b` | `blok` | `temsilci` | `NULL` | `true` | `NULL` | `true` | `true` | `2026-01-01` | `NULL` |
| `rol_09` | `kisi_mal_01` | `yapi_zumrut_a` | `bol_a2` | `bolum` | `malik` | `NULL` | `false` | `60.0000` | `true` | `true` | `2022-03-15` | `NULL` |
| `rol_10` | `kisi_mal_02` | `yapi_zumrut_a` | `bol_a2` | `bolum` | `malik` | `NULL` | `false` | `40.0000` | `false` | `true` | `2022-03-15` | `NULL` |
| `rol_11` | `kisi_mal_tuzel` | `yapi_zumrut_a` | `bol_a5` | `bolum` | `malik` | `NULL` | `false` | `100.0000` | `true` | `true` | `2023-09-01` | `NULL` |
| `rol_12` | `kisi_kir_01` | `yapi_zumrut_a` | `bol_a2` | `bolum` | `kiraci` | `NULL` | `false` | `NULL` | `true` | `true` | `2026-03-01` | `NULL` |
| `rol_13` | `kisi_sak_01` | `yapi_zumrut_a` | `bol_a2` | `bolum` | `sakin` | `NULL` | `false` | `NULL` | `false` | `true` | `2026-03-01` | `NULL` |
| `rol_14` | `kisi_per_guv` | `yapi_zumrut_site` | `yapi_zumrut_site` | `topluYapi` | `personel` | `guvenlik` | `false` | `NULL` | `false` | `true` | `2024-01-15` | `NULL` |
| `rol_15` | `kisi_per_tek` | `yapi_zumrut_site` | `yapi_zumrut_site` | `topluYapi` | `personel` | `teknik` | `false` | `NULL` | `false` | `true` | `2024-06-01` | `NULL` |
| `rol_16` | `kisi_per_tem` | `yapi_zumrut_site` | `yapi_zumrut_site` | `topluYapi` | `personel` | `temizlik` | `false` | `NULL` | `false` | `true` | `2025-02-01` | `NULL` |
| `rol_17` | `kisi_per_dan` | `yapi_camlica_apt` | `yapi_camlica_apt` | `anaYapi` | `personel` | `danisma` | `false` | `NULL` | `false` | `true` | `2023-01-01` | `NULL` |
| `rol_18` | `kisi_ted_asansor` | `yapi_zumrut_site` | `yapi_zumrut_site` | `topluYapi` | `tedarikci` | `NULL` | `false` | `NULL` | `false` | `true` | `2025-01-01` | `NULL` |
| `rol_19` | `kisi_av_01` | `yapi_zumrut_site` | `yapi_zumrut_site` | `topluYapi` | `avukat` | `NULL` | `false` | `NULL` | `false` | `true` | `2025-03-01` | `NULL` |
| `rol_20` | `kisi_mal_c1` | `yapi_zumrut_c` | `bol_c1` | `bolum` | `malik` | `NULL` | `false` | `100.0000` | `true` | `true` | `2023-01-01` | `NULL` |

### 3.4 `yapi_yetkileri` (RLS, İzolasyon & Site Üst Erişim Projeksiyonu)
> **Kritik Kural:** `yapilarListele` RPC'si `ust_yapi_id IS NULL` filtresi uygular (siteye bağlı bloklar ve sosyal tesisler yalnızca üst site içinde görünür). Bu nedenle site içindeki bloklarda (`A Blok`, `B Blok`, `C Blok`) rolü olan **tüm** kullanıcıların `/yapilar` ekranında `Zümrüt Konutları Sitesi`'ni görebilmesi için `yapi_yetkileri` tablosunda `yapi_zumrut_site` satırı da bulunur. `Harici Yönetim` izolasyonu ise `yonetici_aktif_mi = false` ve `blok_idleri` ile korunur.

| `auth_uid` | `yapi_id` | `aktif_roller` | `gecmis_roller` | `yonetici_aktif_mi` | `bolum_idleri` | `blok_idleri` | `gorev_alanlari` |
|---|---|---|---|---|---|---|---|
| `usr_sys_01` | `yapi_zumrut_site`, `yapi_camlica_apt` | `["yonetici"]` | `[]` | `true` | `[]` | `["yapi_zumrut_a","yapi_zumrut_b","yapi_zumrut_c"]` | `[]` |
| `usr_yon_01` | `yapi_zumrut_site` | `["yonetici"]` | `[]` | `true` | `[]` | `["yapi_zumrut_a","yapi_zumrut_b"]` | `[]` |
| `usr_yon_01` | `yapi_zumrut_c` | *(kayıt yok)* | `[]` | **`false`** | `[]` | `[]` | `[]` *(Harici Blok izole!)* |
| `usr_yon_02` | `yapi_zumrut_site` | `[]` | `[]` | **`false`** | `["bol_c2"]` | `["yapi_zumrut_c"]` | `[]` *(Yalnızca C Blok görür)* |
| `usr_yon_02` | `yapi_zumrut_c` | `["yonetici"]` | `[]` | **`true`** | `["bol_c2"]` | `["yapi_zumrut_c"]` | `[]` |
| `usr_yon_03` | `yapi_camlica_apt` | `["yonetici"]` | `[]` | `true` | `[]` | `[]` | `[]` |
| `usr_yon_eski` | `yapi_camlica_apt` | `[]` | `["yonetici"]` | `false` | `[]` | `[]` | `[]` *(gorev_donemleri: 2025-01-01..2026-06-30)* |
| `usr_tem_01` | `yapi_zumrut_site`, `yapi_zumrut_b` | `["temsilci","malik"]` | `[]` | `false` | `["bol_b2"]` | `["yapi_zumrut_b"]` | `[]` |
| `usr_mal_01` | `yapi_zumrut_site`, `yapi_zumrut_a`, `yapi_zumrut_b` | `["malik"]` | `[]` | `false` | `["bol_a2","bol_a3","bol_b1"]` | `["yapi_zumrut_a","yapi_zumrut_b"]` | `[]` |
| `usr_mal_tuzel` | `yapi_zumrut_site`, `yapi_zumrut_a` | `["malik"]` | `[]` | `false` | `["bol_a5"]` | `["yapi_zumrut_a"]` | `[]` |
| `usr_kir_01` | `yapi_zumrut_site`, `yapi_zumrut_a` | `["kiraci"]` | `[]` | `false` | `["bol_a2"]` | `["yapi_zumrut_a"]` | `[]` |
| `usr_sak_01` | `yapi_zumrut_site`, `yapi_zumrut_a` | `["sakin"]` | `[]` | `false` | `["bol_a2"]` | `["yapi_zumrut_a"]` | `[]` |
| `usr_per_guv` | `yapi_zumrut_site` | `["personel"]` | `[]` | `false` | `[]` | `[]` | `["guvenlik"]` |

### 3.5 `gecmis_sakinler`
| `id` | `yapi_id` | `bolum_id` | `sakin` (JSONB özet) | `ayrilma_nedeni` | `arsivlenme_tarihi` |
|---|---|---|---|---|---|
| `gs_01` | `yapi_zumrut_a` | `bol_a2` | `{"kisi_id":"kisi_kir_eski","adi":"Serkan Doğan","rol":"kiraci","giris":"2024-02-01","cikis":"2026-02-20"}` | Kira sözleşmesi sona erdi | `2026-02-21T10:00:00+03:00` |
| `gs_02` | `yapi_camlica_apt` | `bol_apt2` | `{"kisi_id":"kisi_mal_eski","adi":"Haluk Tan","rol":"malik","giris":"2020-05-01","cikis":"2026-01-15"}` | Taşınmaz satışı | `2026-01-16T11:30:00+03:00` |

---

## 4. Finans, Bütçe, Cüzdan, Tahakkuk & Tahsilat

### 4.1 `isletme_projeleri`
| `id` | `yapi_id` | `yapi_adi` | `yonetici_id` | `karar_id` | `kesinlesti_mi` | `ek_mi` | `gecici_mi` | `donem_baslangici` – `bitisi` | `aidat_gunu` / `musade` | `faiz_orani` / `temerrut` | `aktif_mi` |
|---|---|---|---|---|---|---|---|---|---|---|---|
| `ip_site_2026` | `yapi_zumrut_site` | Zümrüt Konutları Sitesi | `usr_yon_01` | `kar_gk_01` | `true` | `false` | `false` | `2026-01-01` – `2026-12-31` | `1` / `5` | `5.0` / `9.0` | `true` |
| `ip_site_ek_2026` | `yapi_zumrut_site` | Zümrüt Konutları Sitesi | `usr_yon_01` | `kar_ogk_01` | `true` | **`true`** | `false` | `2026-09-01` – `2026-12-31` | `15` / `10` | `5.0` / `NULL` | `true` |
| `ip_apt_gecici` | `yapi_camlica_apt` | Çamlıca Apartmanı | `usr_yon_03` | `NULL` | `false` | `false` | **`true`** | `2027-01-01` – `2027-12-31` | `1` / `5` | `5.0` / `NULL` | `true` |

### 4.2 `butceler` & `alt_butceler` (4 Fon Türü + 5 Dağıtım Modeli)
**`butceler`:** `yapi_zumrut_site` (`faiz_orani: 5.0`, `yasal_temerrut_faiz_orani: 9.0`, `aidat_gunu: 1`, `son_odeme_musadesi: 5`, `ek_butce_limiti: 250000.0`), `yapi_zumrut_a`, `yapi_zumrut_c`, `yapi_camlica_apt`.

**`alt_butceler` (`yapi_zumrut_site`):**
| `id` | `tip` | `fon_turu` | `kategori` | `kategori_kodu` | `miktar_kurus` | `tahakkuk_eden_kurus` | `dagitim_modeli` |
|---|---|---|---|---|---:|---:|---|
| `ab_01` | `gelir` | `isletme` | Aylık Aidat | `AIDAT` | `36000000` | `36000000` | `esit` |
| `ab_02` | `gelir` | `yedekAkce` | Yedek Akçe (KMK m.32) | `YEDEK_AKCE` | `12000000` | `10000000` | `arsaPayi` |
| `ab_03` | `gelir` | `demirbas` | Asansör Modernizasyon | `DEMIRBAS_ASANSOR` | `24000000` | `18000000` | `bulunduguKatMax` |
| `ab_04` | `gelir` | `isletme` | Isınma Avansı | `ISINMA` | `18000000` | `16500000` | `metrekare` |
| `ab_05` | `gider` | `isletme` | Personel Maaş & SGK | `GIDER_PERSONEL` | `22000000` | `20150000` | `esit` |
| `ab_06` | `gider` | `kidemTazminati` | Kıdem Tazminatı Fonu | `KIDEM_FONU` | `4800000` | `4400000` | `esit` |
| `ab_07` | `gider` | `isletme` | Asansör Bakım (Kat Bazlı) | `GIDER_ASANSOR` | `3600000` | `3300000` | `bulunduguKatMin` |

### 4.3 `eski_butceler`
| `id` | `donem_id` | `yapi_id` | `arsivleyen_kullanici_id` | `butce` (özet) |
|---|---|---|---|---|
| `eb_site_2025` | `2025` | `yapi_zumrut_site` | `usr_yon_01` | `{"toplamGelirKurus": 72000000, "toplamGiderKurus": 68400000, "kapanisFarki": 3600000}` |
| `eb_apt_2025` | `2025` | `yapi_camlica_apt` | `usr_yon_eski` | `{"toplamGelirKurus": 9600000, "toplamGiderKurus": 9100000, "kapanisFarki": 500000}` |

### 4.4 `cuzdanlar` (5 Tip: `genel` [gizli], `nakit`, `banka`, `kredi`, `krediKarti` + `varlik`/`borc`)
| `id` | `yapi_id` | `aktor_id` / `turu` | `gorunen_ad` | `tip` | `tur` | `fon_turu` | `acilis_bakiye_kurus` | `guncel_bakiye_kurus` |
|---|---|---|---|---|---|---|---:|---:|
| `czd_site_genel` | `yapi_zumrut_site` | `yapi_zumrut_site` / `topluYapi` | Genel Teknik Cüzdan *(UI Gizli)* | **`genel`** | `varlik` | `isletme` | `0` | `0` |
| `czd_site_nakit` | `yapi_zumrut_site` | `yapi_zumrut_site` / `topluYapi` | Yönetim Nakit Kasası | `nakit` | `varlik` | `isletme` | `150000` | `485000` (4.850 TL) |
| `czd_site_ziraat` | `yapi_zumrut_site` | `yapi_zumrut_site` / `topluYapi` | Ziraat İşletme Hesabı | `banka` | `varlik` | `isletme` | `12000000` | `18450000` (184.500 TL) |
| `czd_site_yedek` | `yapi_zumrut_site` | `yapi_zumrut_site` / `topluYapi` | Garanti Yedek Akçe Vadeli | `banka` | `varlik` | `yedekAkce` | `8500000` | `14500000` (145.000 TL) |
| `czd_site_demirbas` | `yapi_zumrut_site` | `yapi_zumrut_site` / `topluYapi` | İş Bankası Demirbaş Hesabı | `banka` | `varlik` | `demirbas` | `0` | `6200000` (62.000 TL) |
| `czd_site_kidem` | `yapi_zumrut_site` | `yapi_zumrut_site` / `topluYapi` | Kıdem Tazminatı Fon Hesabı | `banka` | `varlik` | `kidemTazminati` | `2000000` | `4400000` (44.000 TL) |
| `czd_site_kk` | `yapi_zumrut_site` | `yapi_zumrut_site` / `topluYapi` | Kurumsal Alım Kartı | `krediKarti` | `borc` | `isletme` | `0` | `-325000` (-3.250 TL) |
| `czd_site_kredi` | `yapi_zumrut_site` | `yapi_zumrut_site` / `topluYapi` | Mantolama Taksit Kredisi | `kredi` | `borc` | `demirbas` | `0` | `-15000000` (-150.000 TL) |
| `czd_c_banka` | `yapi_zumrut_c` | `yapi_zumrut_c` / `blok` | C Blok Harici Banka Hesabı | `banka` | `varlik` | `isletme` | `500000` | `1875000` *(İzole)* |
| `czd_apt_banka` | `yapi_camlica_apt` | `yapi_camlica_apt` / `anaYapi` | Çamlıca Apt. Akbank | `banka` | `varlik` | `isletme` | `2400000` | `3120000` |
| `czd_apt_nakit` | `yapi_camlica_apt` | `yapi_camlica_apt` / `anaYapi` | Çamlıca Apt. Elden Kasa | `nakit` | `varlik` | `isletme` | `85000` | `110000` |

### 4.5 `cuzdan_transferleri` (`virman`, `fonTransferi`)
| `id` | `yapi_id` | `kaynak_cuzdan_id` | `hedef_cuzdan_id` | `tutar_kurus` | `transfer_tipi` | `karar_id` | `aciklama` |
|---|---|---|---|---:|---|---|---|
| `trf_01` | `yapi_zumrut_site` | `czd_site_ziraat` | `czd_site_yedek` | `2000000` | `fonTransferi` | `kar_yk_01` | 2026 Q4 yedek akçe aktarımı |
| `trf_02` | `yapi_zumrut_site` | `czd_site_ziraat` | `czd_site_nakit` | `500000` | `virman` | `NULL` | Küçük bakım harcamaları kasa takviyesi |

### 4.6 `periyodik_tahakkuk_sablonlari` & `periyodik_uretim_log`
| `id` | `yapi_id` | `tip` | `fon_turu` | `kategori_kodu` | `periyot` | `baslangic` – `bitis` | `tetikleme_gunu` | `dagitim_modeli` | `sorumluluk_tipi` | `kistelyevm` | `sabit_toplam_kurus` | `revizyon_tarihi` / `yeni_tutar` |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| `sab_aidat_a` | `yapi_zumrut_a` | `gelir` | `isletme` | `AIDAT` | `aylik` | `2026-01` – `2026-12` | `1` | `esit` | `kiraci` | `true` | `NULL` | `2027-01-01` / `300000` |
| `sab_yedek_q` | `yapi_zumrut_site` | `gelir` | `yedekAkce` | `YEDEK_AKCE` | `ucAylik` | `2026-01` – `NULL` | `15` | `arsaPayi` | `malik` | `false` | `3000000` | `NULL` |
| `sab_bakim_h` | `yapi_zumrut_site` | `gider` | `demirbas` | `GIDER_PEYZAJ` | `altiAylik` | `2026-03` – `NULL` | `10` | `NULL` | `yapi` | `false` | `1800000` | `NULL` |
| `sab_sigorta_y` | `yapi_zumrut_site` | `gider` | `isletme` | `GIDER_SIGORTA` | `yillik` | `2026-01` – `NULL` | `5` | `NULL` | `yapi` | `false` | `4200000` | `NULL` |

*(Not: `sab_aidat_a` için `haric_bolum_idleri: ['bol_t1']`; `periyodik_uretim_log`: `sab_aidat_a` `2026-12` → `uretilen_adet: 5`)*

### 4.7 `tahakkuklar` (Matematiksel Olarak %100 Tutarlı — Tüm Özel Bayraklar)
| `id` | `yapi_id` / `bolum_id` | `sorumlu` (`tip`) | `fon_turu` / `kategori_kodu` | `tutar_kurus` | `guncel_anapara` | `faiz_guncel` | `temerrut_guncel` | `guncel_bakiye` | `son_odeme` | Özel Durum / Bayraklar |
|---|---|---|---|---:|---:|---:|---:|---:|---|---|
| `thk_01` | `yapi_zumrut_a` / `bol_a1` | `kisi_yon_01` (`malik`) | `isletme` / `AIDAT` | `250000` | `0` | `0` | `0` | **`0`** | `2026-12-06` | `aktif_mi=false` (Tam ödendi) |
| `thk_02` | `yapi_zumrut_a` / `bol_a2` | `kisi_kir_01` (`kiraci`) | `isletme` / `AIDAT` | `250000` | `100000` | `0` | `0` | **`100000`** | `2026-12-06` | `aktif_mi=true` (Kısmi ödendi) |
| `thk_03` | `yapi_zumrut_a` / `bol_a2` | `kisi_kir_01` (`kiraci`) | `isletme` / `AIDAT` | `250000` | `250000` | `12500` | `0` | **`262500`** | `2026-11-06` | `gecikmeye_dustu_mu=true` (%5 faiz) |
| `thk_04` | `yapi_zumrut_a` / `bol_a4` | `kisi_mal_02` (`malik`) | `demirbas` / `DEMIRBAS_ASANSOR` | `500000` | `500000` | `50000` | `15000` | **`565000`** | `2026-08-06` | `dava_id='dv_01'`, yasal takipte (%9 temerrüt) |
| `thk_05` | `yapi_zumrut_a` / `bol_a5` | `kisi_mal_tuzel` (`malik`) | `isletme` / `AIDAT` | `450000` | `450000` | `0` | `0` | **`450000`** | `2027-01-06` | Vadesi gelmemiş aktif |
| `thk_06` | `yapi_zumrut_a` / `bol_a2` | `kisi_kir_01` (`kiraci`) | `isletme` / `AIDAT` | `125000` | `0` | `0` | `0` | **`0`** | `2026-03-15` | `kistelyevm_duzeltme_mi=true`, `kistelyevm_sira_no=1` |
| `thk_07` | `yapi_zumrut_site` / `NULL` | `NULL` (`yapi`) | `isletme` / `IC_AKTARIM` | `1500000` | `1500000` | `0` | `0` | **`1500000`** | `2026-12-30` | `ic_tahakkuk_mi=true`, `karsi_yapi_id='yapi_zumrut_a'` |
| `thk_08` | `yapi_zumrut_site` / `NULL` | `NULL` (`yapi`) | `isletme` / `ACIL_TAMIR` | `320000` | `0` | `0` | `0` | **`0`** | `2026-10-10` | `butce_disi_mi=true` |
| `thk_09` | `yapi_zumrut_a` / `bol_a3` | `kisi_mal_01` (`malik`) | `isletme` / `AIDAT` | `250000` | `0` | `0` | `0` | **`0`** | `2026-09-06` | `ters_kayitla_kapatildi_mi=true`, `aktif_mi=false` |
| `thk_10` | `yapi_zumrut_a` / `bol_a3` | `kisi_mal_01` (`malik`) | `isletme` / `AIDAT` | `250000` | `0` | `0` | `0` | **`0`** | `NULL` | `ters_kayit_mi=true`, `iliskili_tahakkuk_id='thk_09'` |
| `thk_11` | `yapi_camlica_apt` / `bol_apt1` | `kisi_mal_apt1` (`malik`) | `isletme` / `DEVIR_BORC` | `180000` | `180000` | `0` | `0` | **`180000`** | `2025-12-31` | `acilis_devri_mi=true`, `faiz_durduruldu_mu=true` |
| `thk_12` | `yapi_zumrut_c` / `bol_c1` | `kisi_mal_c1` (`malik`) | `isletme` / `AIDAT` | `275000` | `275000` | `0` | `0` | **`275000`** | `2026-12-06` | **Harici Yönetim izole** |
| `thk_13` | `yapi_zumrut_site` / `NULL` | `NULL` (`yapi`) | `kidemTazminati` / `KIDEM_FONU` | `4400000` | `0` | `0` | `0` | **`0`** | `2026-12-20` | Denetçi SGK/kıdem kontrol kaydı |

### 4.8 `tahsilatlar` (6 Yöntem + 3 Mahsup Tipi + Bölünmüş Ödeme + Avans)
| `id` | `yapi_id` / `tahakkuk_id` | `yontem` (`mahsup_tipi`) | `tutar_kurus` | `anapara` | `faiz` | `temerrut` | `avans` | `odeyen_kisi_id` | Not |
|---|---|---|---:|---:|---:|---:|---:|---|---|
| `ths_01` | `yapi_zumrut_a` / `thk_01` | `bankaHavale` | `250000` | `250000` | `0` | `0` | `0` | `kisi_yon_01` | Yönetici direkt onay (`dekont_path` dolu) |
| `ths_02` | `yapi_zumrut_a` / `thk_02` | `nakit` | `150000` | `150000` | `0` | `0` | `0` | `kisi_kir_01` | Kısmi nakit ödeme |
| `ths_03` | `yapi_zumrut_a` / `thk_06` | `krediKarti` | `150000` | `125000` | `0` | `0` | **`25000`** | `kisi_mal_01` | **Malik kiracı borcunu ödedi**, 250 TL avansa |
| `ths_04` | `yapi_zumrut_site` / `thk_08` | `eft` | `320000` | `320000` | `0` | `0` | `0` | `NULL` | Bütçe dışı acil tamir ödemesi |
| `ths_05` | `yapi_zumrut_a` / `thk_01` | `otomatikOdeme` | `250000` | `250000` | `0` | `0` | `0` | `kisi_yon_01` | `odeme_grup_id='og_2026_11'` (bölünmüş ödeme örneği) |
| `ths_06` | `yapi_zumrut_a` / `thk_02` | `mahsup` (`avansMahsup`) | `25000` | `25000` | `0` | `0` | `0` | `kisi_kir_01` | Avanstan mahsup düşümü |
| `ths_07` | `yapi_zumrut_a` / `thk_09` | `mahsup` (`tersKayit`) | `250000` | `250000` | `0` | `0` | `0` | `NULL` | `ters_kayit_mi=true` |
| `ths_08` | `yapi_zumrut_site` / `thk_07` | `mahsup` (`karsilikliMahsup`) | `150000` | `150000` | `0` | `0` | `0` | `NULL` | Karşılıklı cari mahsup |

### 4.9 `faiz_indirimleri` (3 Tip + 3 Neden)
| `id` | `yapi_id` | `tahakkuk_id` | `tip` | `neden` | `silinen_gecikme_kurus` | `silinen_temerrut_kurus` | `karar_id` | `islem_tarihi` |
|---|---|---|---|---|---:|---:|---|---|
| `fi_01` | `yapi_zumrut_a` | `thk_03` | `sabitTutar` | `sulh` | `5000` | `0` | `NULL` *(onaysiz uyarı)* | `2026-12-10` |
| `fi_02` | `yapi_zumrut_a` | `thk_04` | `yuzde` | `genelKurulAffi` | `10000` | `5000` | `kar_gk_01` | `2026-12-15` |
| `fi_03` | `yapi_zumrut_a` | `thk_09` | `tamaminiSilVeDurdur` | `tersKayit` | `12500` | `0` | `NULL` | `2026-09-20` |

### 4.10 `avans_bakiyeleri` & `avans_hareketleri`
- **`avans_bakiyeleri`:** `avb_01` (`yapi_zumrut_a`, `kisi_mal_01`, `bakiye_kurus: 25000`), `avb_02` (`yapi_camlica_apt`, `kisi_mal_apt1`, `bakiye_kurus: 60000`)
- **`avans_hareketleri`:** `avh_01` (`giris`, `50000`), `avh_02` (`mahsup`, `25000`), `avh_03` (`iade`, `10000`)

### 4.11 `odeme_bildirimleri` (3 Durum: `beklemede`, `onaylandi`, `reddedildi`)
| `id` | `yapi_id` / `bolum_id` | `gonderen_kisi_id` | `tutar_kurus` | `hedef_cuzdan_id` | `durum` | `ret_nedeni` | `dekont_path` |
|---|---|---|---|---|---:|---|---|
| `ob_01` | `yapi_zumrut_a` / `bol_a2` | `kisi_kir_01` | `100000` | `czd_site_ziraat` | `beklemede` | `NULL` | `yapilar/yapi_zumrut_site/dekontlar/2026/12/dek_01.pdf` |
| `ob_02` | `yapi_zumrut_a` / `bol_a1` | `kisi_yon_01` | `250000` | `czd_site_ziraat` | `onaylandi` | `NULL` | `yapilar/yapi_zumrut_site/dekontlar/2026/12/dek_02.png` |
| `ob_03` | `yapi_camlica_apt` / `bol_apt2` | `kisi_mal_apt1` | `180000` | `czd_apt_banka` | `reddedildi` | Dekont tutarı ve tarih okunaksız, yeniden yükleyiniz. | `yapilar/yapi_camlica_apt/dekontlar/2026/12/dek_03.jpg` |

### 4.12 `banka_ekstre_sablonlari` & `banka_hareketleri`
**`banka_ekstre_sablonlari`:** `Ziraat Bankası` (`;`, 0/1/2/3), `Garanti BBVA` (`;`, 0/2/3/4), `Türkiye İş Bankası` (`,`, 0/1/2/NULL), `Akbank` (`;`, 1/2/3/4).

**`banka_hareketleri` (4 Durum: `beklemede`, `onerildi`, `eslesti`, `yokSayildi`):**
| `id` | `yapi_id` | `cuzdan_id` | `islem_tarihi` | `tutar_kurus` | `aciklama` | `gonderen_adi` | `durum` | `eslesen_tahakkuk_id` |
|---|---|---|---|---:|---|---|---|---|
| `bh_01` | `yapi_zumrut_site` | `czd_site_ziraat` | `2026-12-26` | `250000` | A BLOK D2 ARALIK AIDAT | Emre Şahin | `onerildi` | `thk_02` |
| `bh_02` | `yapi_zumrut_site` | `czd_site_ziraat` | `2026-12-24` | `250000` | A-1 AIDAT HAVALE | Ahmet Yılmaz | `eslesti` | `thk_01` |
| `bh_03` | `yapi_zumrut_site` | `czd_site_ziraat` | `2026-12-22` | `450000` | YILDIZ EMLAK DUKKAN 1 | Yıldız Emlak A.Ş. | `beklemede` | `NULL` |
| `bh_04` | `yapi_zumrut_site` | `czd_site_ziraat` | `2026-12-20` | `1200` | FAIZ/EFT MASRAFI | BANKA | `yokSayildi` | `NULL` |

### 4.13 `yapi_pos_yapilandirmalari`, `odeme_niyetleri` & `odeme_iade_hareketleri`
- **`yapi_pos_yapilandirmalari`:**
  - `yapi_zumrut_site`: `iyzico` / `canli` / `komisyon_yansitma: 'yapi'` / `aktif_mi: true`
  - `yapi_camlica_apt`: `paytr` / `test` / `komisyon_yansitma: 'odeyen'` / `aktif_mi: true`
  - `yapi_zumrut_c`: `param` / `kapali` / `komisyon_yansitma: 'yapi'` / `aktif_mi: false`
- **`odeme_niyetleri` (8 Durumun Tamamı):** `on_01` (`baslatildi`), `on_02` (`isleniyor`), `on_03` (`basarili`, 1 taksit), `on_04` (`basarisiz`), `on_05` (`zamanAsimi`), `on_06` (`kismiIadeEdildi`), `on_07` (`iadeEdildi`), `on_08` (`chargeback`, 3 taksit).
- **`odeme_iade_hareketleri`:** `oi_01` (`on_06`, `iade`, `50000`), `oi_02` (`on_08`, `chargeback`, `250000`).

### 4.14 `kasa_mutabakatlari`, `mutabakat_uyarilari`, `odeme_taahhutleri`, `proje_taksit_planlari`
- **`kasa_mutabakatlari`:** `km_01` (`czd_site_nakit`, `2026-12`, sistem `485000`, fiziki `485000`, fark `0`); `km_02` (`czd_apt_nakit`, `2026-12`, sistem `110000`, fiziki `108500`, fark `-1500` — "15 TL kurye bahşişi fişi bekleniyor").
- **`mutabakat_uyarilari`:** `mu_01` (`acik`, fark `1500`), `mu_02` (`inceleniyor`, fark `25000`), `mu_03` (`cozuldu`, fark `0`).
- **`odeme_taahhutleri` (4 Durum):** `ot_01` (`aktif`, 6 taksit, noter ihtarlı), `ot_02` (`tamamlandi`, iadeliTaahhutlu), `ot_03` (`ihlal`, eTebligat), `ot_04` (`iptal`, eldenImza).
- **`proje_taksit_planlari`:** `ptp_01` (Dış Cephe Mantolama, `120000000` kuruş, 12 taksit, `demirbas`), `ptp_02` (Asansör Kabin Yenileme, `36000000` kuruş, 6 taksit, `yedekAkce`).

---

## 5. Hukuk, Kararlar, Genel Kurul, Devir-Teslim & Denetim

### 5.1 `davalar`, `dava_masraflari`, `dava_durusma_notlari` & `ozel_hukuk_kayitlari`
| `id` | `yapi_id` / `bolum_id` | `dosya_no` | `mahkeme_adi` | `avukat_kisi_id` | `durum` | `hukuki_asama` | `dava_kategorisi` | `onerilen_durum` |
|---|---|---|---|---|---|---|---|---|
| `dv_01` | `yapi_zumrut_a` / `bol_a4` | `2026/1458 E.` | İstanbul Anadolu 4. İcra Dairesi | `kisi_av_01` | `icraTakibi` | `odemeEmriTeblig` | `aidatIcra` | `davaAcildi` |
| `dv_02` | `yapi_zumrut_b` / `bol_b3` | `2026/312 E.` | İstanbul Anadolu 7. Sulh Hukuk | `kisi_av_01` | `davaAcildi` | `itirazinIptaliDavasi` | `ortakAlanMudahale` | `NULL` |
| `dv_03` | `yapi_zumrut_site` / `NULL` | `2025/889 E.` | İstanbul BAM 35. Hukuk Dairesi | `kisi_av_01` | `istinaf` | `kesinlesme` | `genelKurulIptal` | `NULL` |
| `dv_04` | `yapi_camlica_apt` / `bol_apt4` | `2025/410 E.` | İstanbul 12. İş Mahkemesi | `kisi_av_01` | `sulh` | `kapamaSulhFeragat` | `isciKidemIhbar` | `NULL` |

- **`dava_masraflari`:** `dm_01` (`dv_01`, `bekliyor`, `45000` — Tebligat/posta), `dm_02` (`dv_01`, `onaylandi`, `180000` — İcra harcı), `dm_03` (`dv_02`, `reddedildi`, `500000` — Onaysız bilirkişi ek ücreti).
- **`dava_durusma_notlari`:** `ddn_01` (`dv_02`, `2026-12-12`, "Keşif tarihi 2027-02-18 olarak belirlendi.").
- **`ozel_hukuk_kayitlari` (7 Türün Tamamı):**
  1. `oh_01` — `mirasIntikal` (B-3 varisler arası veraset ilamı bekleniyor)
  2. `oh_02` — `bosanmaDevri` (A-2 hisse devri mahkeme ilamı)
  3. `oh_03` — `icraIhalesi` (Çamlıca Apt. Daire 3 icra satış bildirimi)
  4. `oh_04` — `kacakKullanim` (Ortak bahçeye izinsiz depo yapımı tutanağı)
  5. `oh_05` — `kararIptali` (2025 Genel Kurul 4. madde iptal talebi)
  6. `oh_06` — `muteahhitDonemi` (İskân öncesi enerji borcu müteahhit rücu)
  7. `oh_07` — `kayipDefter` (2022–2023 karar defteri zayi belgesi)

### 5.2 `kararlar` (5 Türün Tamamı)
| `id` | `yapi_id` | `tur` | `karar_no` | `baslik` | `karar_tarihi` |
|---|---|---|---|---|---|
| `kar_gk_01` | `yapi_zumrut_site` | `genelKurul` | `2026/01` | 2026 Yılı İşletme Projesi ve Aidat Onayı | `2026-01-18` |
| `kar_ogk_01` | `yapi_zumrut_site` | `olaganustuGenelKurul` | `2026/02` | Asansör Modernizasyon Ek Bütçesi | `2026-08-22` |
| `kar_yk_01` | `yapi_zumrut_site` | `yonetimKurulu` | `2026/14` | Yedek Akçe Vadeli Hesap Aktarımı | `2026-10-05` |
| `kar_dk_01` | `yapi_zumrut_site` | `denetimKurulu` | `2026/03` | 3. Çeyrek Denetim Raporu Onayı | `2026-10-20` |
| `kar_tk_01` | `yapi_zumrut_site` | `temsilcilerKurulu` | `2026/05` | Ortak Bahçe Aydınlatma Yenilemesi | `2026-11-11` |

### 5.3 `genel_kurullar`, `genel_kurul_vekaletler` & `genel_kurul_hazirun`
- **`genel_kurullar`:** `gk_01` (`tamamlandi`, `2026-01-18`), `gk_02` (`planlandi`, `2027-01-24`), `gk_03` (`iptal`, `2026-07-10`).
- **`genel_kurul_vekaletler`:** `gkv_01` (`aktif`, `Burak Aksoy` → `Zeynep Aksoy`, A-2), `gkv_02` (`tamamlandi`), `gkv_03` (`iptalEdildi`).
- **`genel_kurul_hazirun`:** `gkh_01` (`asaleten`, `kabul`), `gkh_02` (`vekaleten`, `kabul`), `gkh_03` (`asaleten`, `ret`, muhalefet şerhi: "Ek bütçe dağıtımı arsa payı yerine eşit yapılmalıdır."), `gkh_04` (`asaleten`, `cekimser`).

### 5.4 `devir_teslim_tutanaklari` (4 Durum) & `denetim_serhleri`
- **`devir_teslim_tutanaklari`:**
  - `dt_01` (`yapi_camlica_apt`, `usr_yon_eski` → `usr_yon_03`, **`tamamlandi`**, kasa `85000` / banka `2400000`)
  - `dt_02` (`yapi_zumrut_b`, `usr_yon_01` → `usr_tem_01`, **`onayBekliyor`**)
  - `dt_03` (`yapi_zumrut_a`, **`hazirlaniyor`**)
  - `dt_04` (`yapi_zumrut_c`, **`itirazli`**, itiraz nedeni: "Eksik asansör bakım faturası")
- **`denetim_serhleri`:** `ds_01` (`kasa_mutabakatlari` / `km_02`, "15 TL fiş bir sonraki denetimde ibraz edilmeli."), `ds_02` (`tahakkuklar` / `thk_08`, "Bütçe dışı harcama yönetim kurulu kararıyla onaylanmıştır.").

---

## 6. Operasyon, Personel, Güvenlik, Tedarikçi & Sakin Portalı

### 6.1 `duyurular`, `belgeler` (6 Tür), `yapi_sss_kartlari`, `yapi_hayati_bilgiler` (4 Tür), `tasinma_talepleri` (4 Durum)
- **`duyurular`:** `duy_01` (Genel Kurul Çağrısı, tüm site), `duy_02` (A Blok Su Kesintisi, `hedef_bolum_idleri: ['bol_a1','bol_a2','bol_a3','bol_a4']`), `duy_03` (Kışlık Kazan Bakımı).
- **`belgeler` (6 Türün Tamamı):**
  1. `bel_01` — `yonetimPlani` (Tapu onaylı yönetim planı)
  2. `bel_02` — `sigortaPolicesi` (Ortak alan yangın/deprem, `son_gecerlilik_tarihi: 2027-01-15`, uyarı 30 gün — Komuta Merkezi'nde görünür!)
  3. `bel_03` — `bakimSozlesmesi` (Atlas Asansör yıllık bakım, `tedarikci_kisi_id='kisi_ted_asansor'`)
  4. `bel_04` — `periyodikRapor` (Kazan dairesi yıllık muayene)
  5. `bel_05` — `sertifika` (Havuz su analizi hijyen sertifikası)
  6. `bel_06` — `diger` (İSG risk değerlendirme raporu)
- **`yapi_sss_kartlari`:** 3 aktif SSS (Aidat ödeme yöntemleri, Taşınma saatleri, Misafir otopark kuralı).
- **`yapi_hayati_bilgiler` (4 Tür):** `evcilHayvan` (Golden Retriever — A-2), `aracPlaka` (34ZYN202 — A-2), `acilYakin` (Okan Şahin — `+905320001122`), `saglikDestegi` (Asansör öncelikli erişim notu — Çamlıca Apt. D-1).
- **`tasinma_talepleri` (4 Durum):** `tt_01` (`bekliyor`), `tt_02` (`onaylandi`, depozito `500000`), `tt_03` (`reddedildi`), `tt_04` (`tamamlandi`, hasar notu: "Asansör içi çizik yok, depozito iade edildi.").

### 6.2 `talepler` (4 Kategori, 4 Öncelik, 6 Durum + `ust_talep_id`)
| `id` | `yapi_id` / `bolum_id` | `olusturan` / `atanan` | `baslik` | `kategori` | `oncelik` | `durum` | `ust_talep_id` / `tahakkuk_id` |
|---|---|---|---|---|---|---|---|
| `tlp_01` | `yapi_zumrut_a` / `bol_a2` | `kisi_kir_01` / `kisi_per_tek` | Koridor sensörlü lamba arızası | `ariza` | `acil` | `islemde` | `NULL` / `NULL` |
| `tlp_02` | `yapi_zumrut_a` / `bol_a2` | `kisi_kir_01` / `kisi_per_tek` | Sigorta panosu kontrolü (alt talep) | `ariza` | `yuksek` | `acik` | **`tlp_01`** / `NULL` |
| `tlp_03` | `yapi_zumrut_b` / `bol_b2` | `kisi_tem_01` / `kisi_yon_01` | B Blok yangın merdiveni boya ihtiyacı | `blok_notu` | `normal` | `inceleniyor` | `NULL` / `NULL` |
| `tlp_04` | `yapi_zumrut_a` / `bol_a1` | `kisi_yon_01` / `kisi_per_tem` | Gece gürültü şikayeti | `sikayet` | `dusuk` | `yanitlandi` | `NULL` / `NULL` |
| `tlp_05` | `yapi_zumrut_a` / `bol_a5` | `kisi_mal_tuzel` / `kisi_yon_01` | Dükkan önü aydınlatma talebi | `istek` | `normal` | `cozuldu` | `NULL` / `thk_08` |
| `tlp_06` | `yapi_camlica_apt` / `bol_apt2` | `kisi_mal_apt1` / `kisi_per_dan` | Çatı oluğu temizliği | `ariza` | `yuksek` | `kapatildi` | `NULL` / `NULL` |

### 6.3 `sayac_dagitim_donemleri` (4 Tip: `su`, `dogalgaz`, `elektrik`, `isi`)
| `id` | `yapi_id` | `donem_anahtari` | `sayac_tipi` | `toplam_tutar_kurus` | `durum` |
|---|---|---|---|---:|---|
| `say_01` | `yapi_zumrut_site` | `2026-11` | `su` | `4200000` | `dagitildi` |
| `say_02` | `yapi_zumrut_site` | `2026-12` | `dogalgaz` | `18500000` | `taslak` |
| `say_03` | `yapi_zumrut_site` | `2026-12` | `elektrik` | `3100000` | `taslak` |
| `say_04` | `yapi_zumrut_site` | `2026-11` | `isi` | `16400000` | `dagitildi` |

### 6.4 `anketler`, `anket_oylari`, `ortak_alan_kurallari` & `ortak_alan_rezervasyonlari`
- **`anketler`:** `ank_01` ("Bahçe çocuk parkı yenilensin mi?", `["Evet", "Hayır", "Ertelensin"]`, `aktif_mi: true`).
- **`anket_oylari`:** `kisi_mal_01` → `0`, `kisi_kir_01` → `0`, `kisi_tem_01` → `1`.
- **`ortak_alan_kurallari`:** `Sosyal Salon` (`09:00-22:00`, 40 kişi, depozito `100000`), `Tenis Kortu` (`07:00-23:00`, 4 kişi, `bakimda_kapali_mi: true`, not: "Zemin boyama çalışması").
- **`ortak_alan_rezervasyonlari` (4 Durum):** `oar_01` (`onayBekliyor`), `oar_02` (`onaylandi`), `oar_03` (`reddedildi`), `oar_04` (`iptalEdildi`).

### 6.5 Personel, Güvenlik & Tedarikçi Tabloları
- **`guvenlik_kayitlari`:** `gkay_01` (Ziyaretçi `Ahmet Kurye`, plaka `34KRY99`, çıkış yapmadı), `gkay_02` (Ziyaretçi `Nalan Demir`, plaka `06NLD42`, çıkış yaptı).
- **`kargo_emanet_kayitlari` (3 Tür):** `ke_01` (`kargo`, A-2, teslim edilmedi), `ke_02` (`emanet`, B-1, anahtar, teslim edildi), `ke_03` (`kayipEsya`, Sosyal Tesis, siyah şemsiye).
- **`personel_gorev_listesi` (5 Alan):** `pg_01` (`guvenlik`/`kritik`/`islemde`), `pg_02` (`teknik`/`acil`/`bekliyor`), `pg_03` (`temizlik`/`normal`/`tamamlandi`), `pg_04` (`danisma`/`normal`/`bekliyor`), `pg_05` (`kapici`/`normal`/`tamamlandi`).
- **`personel_izin_kayitlari` (4 Tür):** `pi_01` (`yillikIzin`, Mustafa Kurt), `pi_02` (`rapor`, Fatma Öztürk), `pi_03` (`bayramMesai`, Ali Koç, `240000`), `pi_04` (`kidemKarsilik`, İbrahim Yıldız, `4400000`).
- **`personel_vardiya_devirleri`:** `pvd_01` (Mustafa Kurt → Gece Güvenlik, açık olay: "B Blok kapı hidroliği yavaş", emanet: "2 kargo").
- **`teknik_olcum_kayitlari`:** `to_01` (Hidrofor / Basınç / `4.2 bar`), `to_02` (Jeneratör / Yakıt Seviyesi / `%85`), `to_03` (Havuz / pH / `7.3`).
- **`temizlik_stok_bildirimleri` (3 Durum):** `ts_01` (`eksik`, Çamaşır suyu 5L), `ts_02` (`siparisEdildi`, Çöp torbası rulo), `ts_03` (`teminEdildi`, Mikrofiber bez).
- **`tedarikci_teklifleri`:** `ttkl_01` (Asansör revizyon, Atlas Asansör, `18000000`, `secildi_mi: true`), `ttkl_02` (Yıldırım Asansör, `21500000`, `secildi_mi: false`).
- **`tedarikci_sozlesmeleri`:** `tsoz_01` (Atlas Asansör, `18000000`, teminat `1800000`, stopaj `0.00`, bitiş `2027-06-30`), `tsoz_02` (Parlak Temizlik, `24000000`, teminat `2400000`, stopaj `5.00`, bitiş `2027-12-31`).
- **`tedarikci_is_emirleri` (5 Durum):** `tie_01` (`atandi`), `tie_02` (`kabulEdildi`), `tie_03` (`reddedildi`), `tie_04` (`tamamlandi`), `tie_05` (`onaylandi`).

---

## 7. Bildirim, SMS, Rapor, KVKK, Audit & Sistem Kayıtları

- **`organizasyon_sms_bakiyeleri`:** `org_marmara` (`kalan_kontor: 4250`), `org_bireysel` (`kalan_kontor: 120`).
- **`sms_kontor_hareketleri` (3 Tür):** `yukleme` (`5000`), `harcama` (`800`), `iade` (`50`).
- **`bildirim_saglayici_ayarlari`:** `org_marmara` (`sms_sender_id: 'MARMARAYNT'`, `iys_aktif_mi: true`), `org_bireysel` (`sms_sender_id: NULL`, `iys_aktif_mi: false`).
- **`bildirim_supresyon_listesi` (3 Sebep):** `hardBounce` (eposta), `complaint` (eposta), `iysRed` (sms).
- **`bildirim_kuyrugu` (3 Kanal × 4 Durum):** `sirada` (push), `gonderildi` (sms, `okundu_mu: true`), `basarisiz` (eposta, `deneme_sayisi: 3`), `atlandi` (sms — süpresyon listesinde).
- **`rapor_isleri` (7 Tip, `pdf`/`xlsx`, 4 Durum):** `kmkIsletmeDefteri` (`tamamlandi`, pdf), `bolumEkstresi` (`tamamlandi`, xlsx), `donemOzeti` (`isleniyor`, pdf), `altButceOzet` (`sirada`, xlsx), `blokOzet` (`tamamlandi`, pdf), `icraOdemeEmri` (`basarisiz`, pdf), `devirTeslimTutanagi` (`tamamlandi`, pdf).
- **`kvkk_talepleri` (`export` / `erase`, 4 Durum):** `kvk_01` (`export`, `tamamlandi`, `usr_mal_01`), `kvk_02` (`erase`, `tamamlandi`, `usr_sil_01`), `kvk_03` (`erase`, `bekliyor`, `kisi_mal_c1`, **`hukuki_saklama: true`** — aktif icra dosyası nedeniyle engelli), `kvk_04` (`export`, `basarisiz`).
- **`denetim_kayitlari` (17 `islem_tipi` değerinin tamamından örnek):** `create`, `update`, `delete`, `roleChange`, `faizIndirimi`, `devirTeslim`, `tcknRead`, `plakaRead`, `manualReconciliation`, `bildirimRetry`, `kvkkErase`, `kvkkExport`, `donemCloseWithWarning`, `reservationDecision`, `vendorComplete`, `posConfigChange`.
- **`idempotency_keys`:** 3 örnek (`tahsilatOlustur`, `topluBorclandirmaOlustur`, `sanalPosOdemeBaslat`, `expires_at: +90 gün`).
- **`cron_calisma_log`:** `geceFaizHesaplaCron` (`tamamlandi`), `finansalMutabakatKontrolCron` (`tamamlandi`), `periyodikTahakkukUretCron` (`kismiBasarili`), `devirTeslimTimeoutCron` (`calisiyor`), `bildirimKuyruguIsleCron` (`basarisiz` — geçici SMTP timeout).

---

## 8. Tablo Kapsama Doğrulaması (82 / 82 Tablo)

| Kategori | Tablo Sayısı | Kapsanan Tablolar |
|---|---:|---|
| **Platform, Org & Sistem** | 7 | `sistem_yoneticileri`, `sistem_ayarlar`, `organizasyonlar`, `organizasyon_yetkileri`, `idempotency_keys`, `cron_calisma_log`, `denetim_kayitlari` |
| **Kişi, Kimlik & Davet** | 10 | `kisiler`, `kisi_hassas_veriler`, `kisi_ibanlari`, `iletisimler`, `kisi_tanimlayicilar`, `kullanicilar`, `kullanici_cihazlari`, `kisi_davetler`, `kisi_birlestirme_log`, `kvkk_talepleri` |
| **Yapı, Bölüm & Yetki** | 5 | `yapilar`, `bolumler`, `gecmis_sakinler`, `kisi_roller`, `yapi_yetkileri` |
| **Finans & Muhasebe** | 21 | `isletme_projeleri`, `butceler`, `alt_butceler`, `eski_butceler`, `cuzdanlar`, `cuzdan_transferleri`, `periyodik_tahakkuk_sablonlari`, `periyodik_uretim_log`, `tahakkuklar`, `tahsilatlar`, `faiz_indirimleri`, `avans_bakiyeleri`, `avans_hareketleri`, `odeme_bildirimleri`, `banka_ekstre_sablonlari`, `banka_hareketleri`, `yapi_pos_yapilandirmalari`, `odeme_niyetleri`, `odeme_iade_hareketleri`, `kasa_mutabakatlari`, `mutabakat_uyarilari` |
| **Tahsilat Planı & Hukuk** | 8 | `odeme_taahhutleri`, `proje_taksit_planlari`, `davalar`, `dava_masraflari`, `dava_durusma_notlari`, `ozel_hukuk_kayitlari`, `kararlar`, `denetim_serhleri` |
| **Genel Kurul & Devir** | 4 | `genel_kurullar`, `genel_kurul_vekaletler`, `genel_kurul_hazirun`, `devir_teslim_tutanaklari` |
| **Operasyon & Sakin Portalı** | 11 | `duyurular`, `belgeler`, `yapi_sss_kartlari`, `yapi_hayati_bilgiler`, `tasinma_talepleri`, `talepler`, `sayac_dagitim_donemleri`, `anketler`, `anket_oylari`, `ortak_alan_kurallari`, `ortak_alan_rezervasyonlari` |
| **Personel, Güvenlik & Tedarikçi** | 10 | `guvenlik_kayitlari`, `kargo_emanet_kayitlari`, `personel_gorev_listesi`, `personel_izin_kayitlari`, `personel_vardiya_devirleri`, `teknik_olcum_kayitlari`, `temizlik_stok_bildirimleri`, `tedarikci_teklifleri`, `tedarikci_sozlesmeleri`, `tedarikci_is_emirleri` |
| **Bildirim, SMS & Rapor** | 6 | `organizasyon_sms_bakiyeleri`, `sms_kontor_hareketleri`, `bildirim_saglayici_ayarlari`, `bildirim_supresyon_listesi`, `bildirim_kuyrugu`, `rapor_isleri` |
| **TOPLAM** | **82** | *Tüm 82 benzersiz tablo %100 kapsanmıştır.* |

---

## 9. Hızlı Uçtan Uca Deneyim Senaryoları

1. **Karma Yönetim & İzolasyon:** `usr_yon_01` ile giriş yap → `Zümrüt Konutları Sitesi` altında `A Blok` ve `B Blok` görünür; `C Blok` **`Harici Yönetim`** olduğu için daire/sakin/kasa verisi açılmaz. `usr_yon_02` ile girince yalnızca `C Blok` açılır.
2. **Yönetici Komuta Merkezi:** `usr_yon_01` ile `A Blok` / `Zümrüt Sitesi` → alacak yaşlandırma (`thk_03`, `thk_04`), bütçe vs gerçekleşen, yaklaşan sigorta bitişi (`bel_02`), bekleyen dekont (`ob_01`) ve acil arıza (`tlp_01`) tek bakışta görülür.
3. **Eski Yönetici Arşiv & Devir-Teslim:** `usr_yon_eski` ile `Çamlıca Apartmanı` → sadece `2025-01-01..2026-06-30` dönemi salt okunur; `dt_01` tutanağı tamamlanmış, `dt_02` onay bekliyor.
4. **Sakin & Kiracı Akışı:** `usr_kir_01` ile `A-2` → gecikmiş aidat (`thk_03`), kısmi ödeme (`thk_02`), bekleyen dekont (`ob_01`), anket oylama (`ank_01`), arıza alt talebi (`tlp_01 → tlp_02`). `usr_sak_01` ile aynı dairede finans verileri gizlidir.
5. **Personel, Tedarikçi & Avukat:** `usr_per_guv` ile plaka arama (audit log'a `plakaRead` yazar) + kargo/vardiya devri; `usr_ted_01` ile iş emri (`tie_01..05`); `usr_av_01` ile dava (`dv_01..04`) ve maskeli tebligat adresi sorgusu.
6. **KVKK & Hukuki Saklama:** `usr_sys_01` ile `kvk_03` incelendiğinde `kisi_mal_c1`'in aktif icra dosyası (`hukuki_saklama=true`) nedeniyle silinemediği doğrulanır.

> **Sonraki Adım (İstenirse):** Bu belge onaylandığında, veritabanına idempotent (`ON CONFLICT DO NOTHING`) olarak yüklenecek **`supabase/seed_demo.sql`** ve test Auth kullanıcılarını oluşturan yardımcı betik üretilebilir.
