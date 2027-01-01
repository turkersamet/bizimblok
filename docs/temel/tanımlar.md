# Bizim Blok — Temel Kavramlar ve Tanımlar Sözlüğü

> **Amaç:** Uygulamadaki **Kişi – Yapı – Firma – Para – Hukuk – Operasyon – Sistem** kavramlarını tek bir sözlükte kategorik olarak sınıflandırmak ve aralarındaki ilişkileri netleştirmek. Tüm tanımlar `supabase/migrations/` şeması ve proje kurallarıyla birebir uyumludur.

---

## Kategori Özeti & Üst İlişki Haritası

```text
FİRMA (Organizasyon) ──[1:N]──> YAPI (Site -> Blok / Apartman / Tesis)
                                  ├── [1:N] BÖLÜM (Daire / İş Yeri / Ticari Ortak Alan)
                                  ├── [1:N] KİŞİ_ROLÜ <──[N:1]── KİŞİ <──[1:1?]── KULLANICI
                                  ├── [1:N] CÜZDAN / BÜTÇE / İŞLETME PROJESİ
                                  ├── [1:N] TAHAKKUK <──> TAHSİLAT / FAİZ / AVANS / BANKA
                                  ├── [1:N] DAVA / ÖZEL HUKUK
                                  └── [1:N] DUYURU / TALEP / KARAR / BELGE / SAHA / TEDARİKÇİ
```

| Kategori | Kapsam |
|---|---|
| **1. Kimlik, Kişi ve Yetki** | İnsan/tüzel kişi, giriş hesabı, rol atamaları ve davetler |
| **2. Roller** | Sistemde tanımlı tüm görev ve erişim profilleri |
| **3. Firma / Kurumsal (SaaS)** | Çoklu site yöneten yönetim firmaları, abonelik ve SMS kontörü |
| **4. Yapı ve Fiziksel Hiyerarşi** | Site, blok, apartman, tesis, bölüm ve yönetim devri |
| **5. Finans — Çekirdek & Planlama** | Para birimi, yuvarlama, cüzdan, fon, bütçe ve işletme projesi |
| **6. Finans — Hareket & Ödeme** | Tahakkuk, tahsilat, faiz, avans, banka eşleştirme, POS, mutabakat |
| **7. Hukuk ve İcra** | Borç takibi, davalar, masraflar ve özel hukuk kayıtları |
| **8. Operasyon, Kurul & Saha** | Duyuru, talep, karar, genel kurul, personel, güvenlik, tedarikçi |
| **9. Sistem, Güvenlik & Altyapı** | Denetim izi, RLS, RPC, idempotency, KVKK, bildirim ve dosya güvenliği |

---

## 1. Kimlik, Kişi ve Yetki Kavramları

### Kullanıcı (`kullanicilar`)
- **Kategori:** Kimlik, Kişi ve Yetki
- **Ne olduğu:** Sisteme giriş yapan kimlik doğrulama hesabı (`auth_uid`, `durum`: `onayBekliyor | aktif | askiyaAlindi | engellendi | silindi`).
- **Ne işe yaradığı:** Oturum açma, cihaz yönetimi ve yetkilendirmeyi kişiye bağlar.
- **Uygulamamız açısından ne ifade ettiği:** Bir insanın dijital hesabıdır; her `Kişi`nin henüz bir `Kullanıcı` hesabı olmak zorunda değildir (ör. davet edilmemiş malik).
- **Diğer kavramlarla ilişkisi:** `Kişi` ile eşleşir; `Kullanıcı Cihazı` ve `Kişi Tanımlayıcı` kayıtlarının sahibidir.

### Kişi (`kisiler`)
- **Kategori:** Kimlik, Kişi ve Yetki
- **Ne olduğu:** Gerçek (`gercek`) veya tüzel (`tuzel` — şirket/kurum) aktörün temel kartı.
- **Ne işe yaradığı:** Tüm yapılarda tekil kişi/kurum referansı sağlar.
- **Uygulamamız açısından ne ifade ettiği:** Bir insan aynı anda A sitesinde `malik`, B sitesinde `yonetici`, C sitesinde `tedarikci` olabilir; tek `Kişi` kaydı tutulur.
- **Diğer kavramlarla ilişkisi:** `Kişi Rolü` ile `Yapı` veya `Bölüm`e bağlanır; `İletişim`, `Kişi IBAN` ve `Kişi Hassas Veri` alt kayıtlarını taşır.

### Kişi Hassas Veri (`kisi_hassas_veriler`)
- **Kategori:** Kimlik, Kişi ve Yetki
- **Ne olduğu:** TCKN (`kimlik_no`) ve `hukukiSaklama` bayrağını ana `kisiler` tablosundan ayrı tutan korumalı tablo.
- **Ne işe yaradığı:** KVKK kapsamında en hassas kimlik bilgisinin gereksiz yere okunmasını ve sızmasını önler.
- **Uygulamamız açısından ne ifade ettiği:** Sadece hukuki takip/tebligat gibi zorunlu durumlarda ve denetim izine loglanarak erişilir.
- **Diğer kavramlarla ilişkisi:** `Kişi`ye 1:1 bağlıdır; okumaları `Denetim Kaydı`na (`tcknRead`) yazılır.

### İletişim (`iletisimler`)
- **Kategori:** Kimlik, Kişi ve Yetki
- **Ne olduğu:** Kişiye ait telefon (`cepTel`, `isTel`, `evTel`), `eposta` veya sosyal/web iletişim kanalı (`ticariIletiIzni` dahil).
- **Ne işe yaradığı:** Bilgilendirme, davet ve borç hatırlatmalarının ulaşacağı kanalları tutar.
- **Uygulamamız açısından ne ifade ettiği:** Telefonlar DB'de E.164 (`+905055554455`), kartlarda `0505 555 44 55` gösterilir. Ticari ileti (İYS) ile yasal borç bildirimi ayrı tutulur.
- **Diğer kavramlarla ilişkisi:** `Kişi` ve `Bildirim Kuyruğu` ile ilişkilidir.

### Kişi Tanımlayıcı (`kisi_tanimlayicilar`)
- **Kategori:** Kimlik, Kişi ve Yetki
- **Ne olduğu:** Kişiyi tekilleştiren giriş/eşleştirme anahtarı (`telefon`, `eposta`, `google`, `apple`).
- **Ne işe yaradığı:** Aynı kişinin farklı yapılarda mükerrer oluşturulmasını önler.
- **Uygulamamız açısından ne ifade ettiği:** Doğrulanmamış/yerel kayıtlar `yerel_${yapiId}_...` önekiyle ayrılır; davet kabulünde global tanımlayıcıya dönüşür.
- **Diğer kavramlarla ilişkisi:** `Kişi`, `Kişi Daveti` ve `Kişi Birleştirme` süreçlerinin temelidir.

### Kişi Birleştirme (`kisi_birlestirme_log`)
- **Kategori:** Kimlik, Kişi ve Yetki
- **Ne olduğu:** Aynı insana ait yerel ve global `Kişi` kayıtlarını tek kimlikte birleştiren izlenebilir işlem.
- **Ne işe yaradığı:** Çoklu site davetlerinde hesap ve borç parçalanmasını engeller.
- **Uygulamamız açısından ne ifade ettiği:** Eski yerel `Kişi` pasife çekilir (`birlestirildi_kisi_id`); tüm roller ve finans bağlantıları tek ACID işlemde taşınır.
- **Diğer kavramlarla ilişkisi:** `Kişi`, `Kişi Rolü`, `Tahakkuk` ve `Denetim Kaydı`nı etkiler.

### Kişi IBAN (`kisi_ibanlari`)
- **Kategori:** Kimlik, Kişi ve Yetki
- **Ne olduğu:** Kişi veya tedarikçiye ait MOD-97 doğrulamalı `TR` + 24 rakam banka hesap bilgisi.
- **Ne işe yaradığı:** İade ve tedarikçi ödemelerinde doğru alıcı hesabını saklar.
- **Uygulamamız açısından ne ifade ettiği:** Özellikle `tedarikci` panelinde ödeme alınacak varsayılan IBAN olarak kullanılır.
- **Diğer kavramlarla ilişkisi:** `Kişi`ye bağlıdır; `Ödeme İade Hareketi` ve `Tedarikçi` akışlarında kullanılır.

### Kişi Rolü (`kisi_roller`)
- **Kategori:** Kimlik, Kişi ve Yetki
- **Ne olduğu:** Bir `Kişi`nin belirli bir `Birim` (`topluYapi | anaYapi | blok | bolum`) üzerindeki görevi/yetkisi ve tarih aralığı.
- **Ne işe yaradığı:** Uygulamadaki **yetkinin ve sakin/yönetici bağının tek doğruluk kaynağıdır**.
- **Uygulamamız açısından ne ifade ettiği:** `yapilar.yonetici_id` gibi alanlar sadece özettir; gerçek yetki daima `kisi_roller`den okunur. Eski roller tarih aralığıyla saklanır (arşiv erişimi için).
- **Diğer kavramlarla ilişkisi:** `Kişi`, `Yapı`, `Bölüm`, `Yapı Yetkisi` ve tüm panellerin giriş/guard kararlarına bağlanır.

### Kişi Daveti (`kisi_davetler`)
- **Kategori:** Kimlik, Kişi ve Yetki
- **Ne olduğu:** Henüz sisteme bağlı olmayan bir kişiyi belirli rol ve yapıya davet etme kaydı (`bekliyor | kabulEdildi | iptalEdildi | zamaniDoldu`).
- **Ne işe yaradığı:** Kişiyi telefon/e-posta/sosyal giriş üzerinden güvenli şekilde `Kişi Rolü`ne bağlar.
- **Uygulamamız açısından ne ifade ettiği:** Yönetici kişi ekler ama şifre belirlemez; davet kabul edildiğinde gerçek kullanıcı bağlanır.
- **Diğer kavramlarla ilişkisi:** `Kişi`, `Kişi Rolü` ve `Kişi Tanımlayıcı` ile ilişkilidir.

### Yapı Yetkisi (`yapi_yetkileri`)
- **Kategori:** Kimlik, Kişi ve Yetki
- **Ne olduğu:** Bir `auth_uid`nin ilgili `Yapı` üzerindeki aktif yetki özet tablosu (`yonetici_aktif_mi` vb.).
- **Ne işe yaradığı:** RLS politikalarının ve route guard'ların hızlı, güvenli ve fail-closed çalışmasını sağlar.
- **Uygulamamız açısından ne ifade ettiği:** **`Harici Yönetim` bloklarını site yöneticisine kapatan asıl güvenlik kilididir.**
- **Diğer kavramlarla ilişkisi:** `Kişi Rolü`nden beslenir; `RLS` ve `Panel` erişimlerini belirler.

### Kullanıcı Cihazı (`kullanici_cihazlari`)
- **Kategori:** Kimlik, Kişi ve Yetki
- **Ne olduğu:** Kullanıcının giriş yaptığı `ios | android | web` cihaz ve push token kaydı.
- **Ne işe yaradığı:** Push bildirim gönderimi ve oturum/cihaz güvenliğini sağlar.
- **Uygulamamız açısından ne ifade ettiği:** Bildirimlerin doğru cihaza düşmesini ve çoklu cihaz yönetimini destekler.
- **Diğer kavramlarla ilişkisi:** `Kullanıcı` ve `Bildirim Kuyruğu` ile bağlantılıdır.

### Ayrık Rol Kuralı
- **Kategori:** Kimlik, Kişi ve Yetki
- **Ne olduğu:** Aynı kişinin aynı `Bölüm`de aynı anda `malik`, `kiraci` ve `sakin` listelerinden birden fazlasında yer alamaması kuralı.
- **Ne işe yaradığı:** Borç sorumluluğu, oy hakkı ve rezervasyon yetkisi çakışmalarını önler.
- **Uygulamamız açısından ne ifade ettiği:** Ör. bir kişi kendi dairesinde ya maliktir ya kiracıdır; ikisi birden kaydedilemez.
- **Diğer kavramlarla ilişkisi:** `Bölüm` ve `Kişi Rolü` doğrulamalarını yönetir.

### Hisse Oranı
- **Kategori:** Kimlik, Kişi ve Yetki
- **Ne olduğu:** Bir bölümde birden fazla `malik` varsa her malikin payını gösteren oran (toplamları `1.0` olmalıdır).
- **Ne işe yaradığı:** Ortak mülkiyette hak ve borç/karar dağılımını temsil eder.
- **Uygulamamız açısından ne ifade ettiği:** Sadece `malik` rolü için geçerlidir; aktif malik hisse toplamı `0.001` toleransla kontrol edilir.
- **Diğer kavramlarla ilişkisi:** `Bölüm` ve `Kişi Rolü (malik)` ile bağlantılıdır.

### Bağlı Hane Halkı (`bagliOlduguKisiId`)
- **Kategori:** Kimlik, Kişi ve Yetki
- **Ne olduğu:** `sakin` rolündeki kişinin hangi `malik` veya `kiraci`ya bağlı yaşadığını gösteren bağ.
- **Ne işe yaradığı:** Sakin çıkışında hane halkının da otomatik arşivlenmesini sağlar.
- **Uygulamamız açısından ne ifade ettiği:** Kiracı taşınınca ona bağlı hane halkı da yetkiden otomatik düşer; finans/borç verisi göremezler.
- **Diğer kavramlarla ilişkisi:** `Kişi Rolü (sakin)` ve `Geçmiş Sakin` ile bağlantılıdır.

### Geçmiş Sakin (`gecmis_sakinler`)
- **Kategori:** Kimlik, Kişi ve Yetki
- **Ne olduğu:** Bölüm satışı veya taşınma sonrası ayrılan `malik`, `kiraci` ve bağlı `sakin`lerin tarihçeli arşiv kaydı.
- **Ne işe yaradığı:** Geçmiş dönem borç, karar ve ikamet kayıtlarının kaybolmasını önler.
- **Uygulamamız açısından ne ifade ettiği:** Ayrılan kişiler silinmez; arşivlenir ve aktif erişimleri kapatılır.
- **Diğer kavramlarla ilişkisi:** `Bölüm`, `Kişi` ve `Kişi Rolü` yaşam döngüsünün devamıdır.

---

## 2. Roller

### Sistem Yöneticisi (`sistem_yoneticileri`)
- **Kategori:** Roller
- **Ne olduğu:** Platformun en üst seviye teknik/operasyonel yöneticisi.
- **Ne işe yaradığı:** Organizasyonları, SMS/POS onaylarını, sistem ayarlarını, cron ve KVKK taleplerini izler.
- **Uygulamamız açısından ne ifade ettiği:** Normal site/apartman yöneticisi değildir; `/sistem` panelinde çalışır.
- **Diğer kavramlarla ilişkisi:** `Organizasyon`, `Sistem Ayarları`, `Cron Çalışma Logu` ve `KVKK Talebi` ile ilgilidir.

### Yönetici (`yonetici`)
- **Kategori:** Roller
- **Ne olduğu:** Bir yapı (`site`, `blok`, `apartman`, `tesis`) üzerinde yönetim ve finansal onay yetkisine sahip kişi.
- **Ne işe yaradığı:** Yapı/bölüm/kişi, aidat, tahsilat, gider, duyuru, rapor ve karar süreçlerini yürütür.
- **Uygulamamız açısından ne ifade ettiği:** Onay mercii olduğu için kendi eklediği ödeme/dekont tekrar onaya düşmez; doğrudan işlenir. `Harici Yönetim` bloğuna erişemez.
- **Diğer kavramlarla ilişkisi:** `Yapı`, `Yapı Yetkisi`, `Bütçe`, `Tahakkuk`, `Tahsilat` ve `Karar Defteri` ile doğrudan ilişkilidir.

### Blok Temsilcisi (`temsilci`)
- **Kategori:** Roller
- **Ne olduğu:** Yalnızca `birim_tipi = 'blok'` için atanabilen blok temsilcisi.
- **Ne işe yaradığı:** Kendi bloğunun özet durumunu, blok notlarını ve kurul kararlarını takip eder.
- **Uygulamamız açısından ne ifade ettiği:** Tüm site kasasını ve diğer blokları göremez; `/panel/temsilci` ekranında çalışır.
- **Diğer kavramlarla ilişkisi:** `Blok`, `Talep (blok_notu)` ve `Genel Kurul` ile bağlantılıdır.

### Denetçi (`denetci`)
- **Kategori:** Roller
- **Ne olduğu:** Yapının mali ve idari kayıtlarını denetleyen rol.
- **Ne işe yaradığı:** Salt okunur finans/belge/SGK incelemesi yapar ve `Denetim Şerhi` yazar.
- **Uygulamamız açısından ne ifade ettiği:** Hiçbir veriyi değiştiremez/silemez; şeffaflık ve kontrol sağlar (`/panel/denetci`).
- **Diğer kavramlarla ilişkisi:** `Denetim Şerhi`, `Kasa Mutabakatı`, `Karar Defteri` ve `Rapor İşi` ile bağlantılıdır.

### Malik (`malik`)
- **Kategori:** Roller
- **Ne olduğu:** Bir bağımsız bölümün tapulu sahibi (ev/iş yeri sahibi).
- **Ne işe yaradığı:** Kendi ve (gerekirse) kiracısının borçlarını görür, öder, genel kurul/ankette oy kullanır.
- **Uygulamamız açısından ne ifade ettiği:** `/panel/sakin` üzerinden finansal hak ve yükümlülüklerini takip eder.
- **Diğer kavramlarla ilişkisi:** `Bölüm`, `Hisse Oranı`, `Tahakkuk`, `Tahsilat`, `Genel Kurul` ve `Anket` ile bağlantılıdır.

### Kiracı (`kiraci`)
- **Kategori:** Roller
- **Ne olduğu:** Bir bölümü kira ilişkisiyle kullanan kişi.
- **Ne işe yaradığı:** Kendi sorumluluğundaki aidat/gider borçlarını öder, talep ve ortak alan rezervasyonu açar.
- **Uygulamamız açısından ne ifade ettiği:** Kiraya verilmiş bölümde ortak alan rezervasyon önceliği aktif `kiraci`dadır; malik verilerini göremez.
- **Diğer kavramlarla ilişkisi:** `Bölüm`, `Tahakkuk (sorumlulukTipi = kiraci)`, `Talep` ve `Ortak Alan Rezervasyonu` ile bağlantılıdır.

### Sakin / Hane Halkı (`sakin`)
- **Kategori:** Roller
- **Ne olduğu:** Bir `malik` veya `kiraci`ya bağlı olarak dairede yaşayan hane üyesi.
- **Ne işe yaradığı:** Duyuruları görür, talep/rezervasyon açar, anketlere katılır.
- **Uygulamamız açısından ne ifade ettiği:** **Hiçbir borç, ödeme veya finansal veriyi kesinlikle göremez.**
- **Diğer kavramlarla ilişkisi:** `Bağlı Hane Halkı` üzerinden `malik`/`kiraci`ya ve `Bölüm`e bağlıdır.

### Personel (`personel`)
- **Kategori:** Roller
- **Ne olduğu:** Görev alanı zorunlu (`guvenlik`, `teknik`, `temizlik`, `danisma`) saha çalışanı.
- **Ne işe yaradığı:** Görev, izin, vardiya ve görev alanına özel operasyonel kayıtları yürütür.
- **Uygulamamız açısından ne ifade ettiği:** Finans/borç/yapı ekleme ekranlarını görmez; `/panel/personel` alt sekmeleri `gorev_alani`na göre dinamik açılır.
- **Diğer kavramlarla ilişkisi:** `Güvenlik Kaydı`, `Kargo & Emanet`, `Teknik Ölçüm`, `Temizlik Stok Bildirimi`, `Personel Görev/İzin/Vardiya` ile bağlantılıdır.

### Tedarikçi (`tedarikci`)
- **Kategori:** Roller
- **Ne olduğu:** Dış hizmet/bakım/onarım sağlayan firma veya kişi.
- **Ne işe yaradığı:** Kendisine atanan iş emirlerini, tekliflerini ve sözleşmelerini yönetir.
- **Uygulamamız açısından ne ifade ettiği:** Yapı listesini, kişileri ve finansı **hiç görmez**; `/panel/tedarikci`de yalnızca kendi işlerini görür.
- **Diğer kavramlarla ilişkisi:** `Tedarikçi İş Emri`, `Tedarikçi Teklifi`, `Tedarikçi Sözleşmesi` ve `Kişi IBAN` ile bağlantılıdır.

### Avukat / Vekil (`avukat`)
- **Kategori:** Roller
- **Ne olduğu:** Yapının hukuki takip ve icra dosyalarını yürüten vekil.
- **Ne işe yaradığı:** Kendisine atanmış dava dosyalarını, duruşma notlarını ve masraf önerilerini yönetir.
- **Uygulamamız açısından ne ifade ettiği:** Yapı listesini, kişileri ve kasa/aidat ekranlarını **hiç görmez**; `/panel/avukat`ta sadece atanan dosyaları görür.
- **Diğer kavramlarla ilişkisi:** `Dava / İcra`, `Dava Masrafı`, `Dava Duruşma Notu`, `Özel Hukuk Kaydı` ve `Kişi Hassas Veri` ile bağlantılıdır.

---

## 3. Firma / Kurumsal (SaaS) Kavramları

### Organizasyon / Firma (`organizasyonlar`)
- **Kategori:** Firma / Kurumsal (SaaS)
- **Ne olduğu:** Birden fazla site/apartmanı profesyonel olarak yöneten üst firma (SaaS kiracısı).
- **Ne işe yaradığı:** Firma düzeyinde yapı kotası, sözleşme, abonelik ve ekip yönetimini toplar.
- **Uygulamamız açısından ne ifade ettiği:** Tek apartman/bireysel yöneticinin görmesine gerek olmayan üst kurumsal katmandır.
- **Diğer kavramlarla ilişkisi:** Birden çok `Yapı`yı kapsar; `Organizasyon Yetkisi`, `SMS Bakiyesi` ve `Abonelik` ile bağlıdır.

### Organizasyon Yetkisi (`organizasyon_yetkileri`)
- **Kategori:** Firma / Kurumsal (SaaS)
- **Ne olduğu:** Kullanıcının belirli bir `Organizasyon` üzerindeki firma düzeyinde yetki kaydı.
- **Ne işe yaradığı:** Saha yöneticisi devri, şablon ve portföy işlemlerini kontrol eder.
- **Uygulamamız açısından ne ifade ettiği:** Normal yapı yöneticiliğinden ayrı, firma çapında yetki sınırıdır; doğrudan müdahaleler denetim izinde `orgYoneticiMudahalesi` işaretlenir.
- **Diğer kavramlarla ilişkisi:** `Organizasyon`, `Kullanıcı` ve `Denetim Kaydı` ile ilişkilidir.

### Organizasyon SMS Bakiyesi (`organizasyon_sms_bakiyeleri`)
- **Kategori:** Firma / Kurumsal (SaaS)
- **Ne olduğu:** Organizasyonun sahip olduğu kalan SMS kontör miktarı.
- **Ne işe yaradığı:** SMS gönderiminden önce atomik rezervasyon yaparak kota aşımını önler.
- **Uygulamamız açısından ne ifade ettiği:** Şu an test/simülasyon modunda kullanılabilir; gerçek gönderim sağlayıcı onayıyla çalışır.
- **Diğer kavramlarla ilişkisi:** `Organizasyon`, `SMS Kontör Hareketi` ve `Bildirim Kuyruğu` ile bağlantılıdır.

### SMS Kontör Hareketi (`sms_kontor_hareketleri`)
- **Kategori:** Firma / Kurumsal (SaaS)
- **Ne olduğu:** SMS kontör yükleme, düşüm ve başarısız gönderim iade kayıtları.
- **Ne işe yaradığı:** Kontör bakiyesinin tam izlenebilir geçmişini tutar.
- **Uygulamamız açısından ne ifade ettiği:** Kalıcı başarısız SMS gönderimlerinde rezerve kontör otomatik iade edilir.
- **Diğer kavramlarla ilişkisi:** `Organizasyon SMS Bakiyesi` ve `Bildirim Kuyruğu` ile bağlantılıdır.

### Abonelik & Ek Süre (Grace Period)
- **Kategori:** Firma / Kurumsal (SaaS)
- **Ne olduğu:** Organizasyonun `max_yapi_sayisi`, `max_bolum_sayisi` ve `abonelik_bitis_tarihi` sınırları.
- **Ne işe yaradığı:** Ticari kullanım limitlerini uygular; bitişte `15 gün` ek süre tanır.
- **Uygulamamız açısından ne ifade ettiği:** Süre dolsa bile sakinlerin ödeme/tahsilat akışı kesintiye uğramaz; sadece yeni yazma işlemleri salt-okunura alınır.
- **Diğer kavramlarla ilişkisi:** `Organizasyon` ve `Yapı` oluşturma limitlerini belirler.

### Sistem Ayarları (`sistem_ayarlar`)
- **Kategori:** Firma / Kurumsal (SaaS)
- **Ne olduğu:** Platform genelindeki anahtar/parametre yapılandırma tablosu.
- **Ne işe yaradığı:** Sürüm zorunluluğu, bakım modu ve özellik bayraklarını merkezi yönetir.
- **Uygulamamız açısından ne ifade ettiği:** Sadece `Sistem Yöneticisi` tarafından değiştirilir; bakım/güncelleme yönlendirmelerini tetikler.
- **Diğer kavramlarla ilişkisi:** `Sistem Yöneticisi` ve uygulama yönlendirme (router guard) katmanına bağlanır.

---

## 4. Yapı ve Fiziksel Hiyerarşi Kavramları

### Yapı (`yapilar`)
- **Kategori:** Yapı ve Fiziksel Hiyerarşi
- **Ne olduğu:** Yönetilen her fiziksel veya idari gayrimenkul birimi (`tip`: `toplu | ana`, `tur`: `site | blok | apartman | tesis`).
- **Ne işe yaradığı:** Finans, kişi, rol, belge ve operasyon kayıtlarının ana kapsayıcısıdır (veri izolasyon sınırı).
- **Uygulamamız açısından ne ifade ettiği:** Arayüzdeki üst bağlam başlığı `Site Adı` → `Site Adı - Blok Adı` → `Site Adı - Blok Adı - Daire X` şeklinde buradan türer.
- **Diğer kavramlarla ilişkisi:** İsteğe bağlı olarak `Organizasyon`a bağlanır; `Bölüm`, `Cüzdan`, `Bütçe`, `Kişi Rolü` ve tüm modüllerin üst çatısıdır.

### Toplu Yapı / Site (`tip = 'toplu'`, `tur = 'site'`)
- **Kategori:** Yapı ve Fiziksel Hiyerarşi
- **Ne olduğu:** Birden fazla blok veya tesisi bünyesinde barındıran üst yapı.
- **Ne işe yaradığı:** Ortak giderleri (güvenlik, havuz, site yönetimi vb.) ve alt bloklara yansıyan site payını yönetir.
- **Uygulamamız açısından ne ifade ettiği:** Kurulumda girilen `Bölüm Sayısı` blok başına uygulanır; `"Tüm blokları da ben yönetiyorum"` kapalıysa bloklar izole edilir.
- **Diğer kavramlarla ilişkisi:** `ust_yapi_id` üzerinden alt `Blok` ve `Tesis` kayıtlarına sahiptir.

### Ana Yapı / Blok / Apartman (`tip = 'ana'`)
- **Kategori:** Yapı ve Fiziksel Hiyerarşi
- **Ne olduğu:** Doğrudan `Bölüm`leri (daire/dükkân) barındıran bağımsız `apartman` veya siteye bağlı `blok`.
- **Ne işe yaradığı:** Bölümlerin aidat, bakım ve sakin yönetimini yürütür.
- **Uygulamamız açısından ne ifade ettiği:** `blok` ise mutlaka bir `ust_yapi_id` (Site) taşır; kendi bütçesi ve cüzdanı olabilir.
- **Diğer kavramlarla ilişkisi:** `Bölüm`lerin doğrudan üstüdür; `Site`ye bağlıysa `İç Tahakkuk` ile site payı ilişkisi kurar.

### Tesis (`tur = 'tesis'`)
- **Kategori:** Yapı ve Fiziksel Hiyerarşi
- **Ne olduğu:** Sosyal tesis, havuz, spor salonu veya ortak hizmet binası gibi özel yapı türü.
- **Ne işe yaradığı:** Ortak gider veya rezervasyon/bakım kayıtlarını ana konut bloklarından ayırır.
- **Uygulamamız açısından ne ifade ettiği:** `Site` altında ayrı bir alt birim olarak izlenir.
- **Diğer kavramlarla ilişkisi:** `Toplu Yapı` ve `Ortak Alan Rezervasyonu` ile ilişkilidir.

### Harici Yönetim (Blok İzolasyonu)
- **Kategori:** Yapı ve Fiziksel Hiyerarşi
- **Ne olduğu:** Bir site içindeki bloğun site yöneticisi tarafından değil, kendi ayrı yöneticisi tarafından yönetilmesi durumu.
- **Ne işe yaradığı:** Bloklar arası gizlilik ve yasal yetki sınırını korur.
- **Uygulamamız açısından ne ifade ettiği:** **Mutlak kırmızı çizgidir:** `yapi_yetkileri.yonetici_aktif_mi = TRUE` olmayan bloğun daire, sakin ve defter verileri site yöneticisine kesinlikle açılmaz.
- **Diğer kavramlarla ilişkisi:** `Yapı Yetkisi`, `Blok` ve `İç Tahakkuk` (site payı) ile bağlantılıdır.

### Bölüm (`bolumler`)
- **Kategori:** Yapı ve Fiziksel Hiyerarşi
- **Ne olduğu:** Bağımsız birim (`tip`: `daire | isYeri | ticariOrtakAlan`); `bolum_numarasi`, `kapi_numarasi`, `arsa_payi`, `aidat_bedeli_kurus` taşır.
- **Ne işe yaradığı:** Borçlandırma, sakin atama, oy hakkı ve rezervasyonun temel birimidir.
- **Uygulamamız açısından ne ifade ettiği:** Her `Bölüm` tek bir `ana` yapıya (blok veya apartman) bağlıdır.
- **Diğer kavramlarla ilişkisi:** `Yapı`, `Kişi Rolü`, `Tahakkuk`, `Geçmiş Sakin` ve `Anket Oyu` ile doğrudan ilişkilidir.

### Doluluk Durumu (`doluluk_durumu`)
- **Kategori:** Yapı ve Fiziksel Hiyerarşi
- **Ne olduğu:** Bölümün fiziksel kullanım durumu (`dolu | bos | tadilatta`).
- **Ne işe yaradığı:** Operasyonel ve rezervasyon kısıtlarını belirler.
- **Uygulamamız açısından ne ifade ettiği:** `tadilatta` olan bölüm için yeni ortak alan rezervasyonu kapatılır.
- **Diğer kavramlarla ilişkisi:** `Bölüm` ve `Ortak Alan Rezervasyonu` ile bağlantılıdır.

### Arsa Payı (`arsa_payi` / `arsa_payda`)
- **Kategori:** Yapı ve Fiziksel Hiyerarşi
- **Ne olduğu:** KMK'ya göre bölümün ana taşınmaz üzerindeki mülkiyet payı.
- **Ne işe yaradığı:** Arsa paylı gider dağıtımında ve ağırlıklı genel kurul oylamasında kullanılır.
- **Uygulamamız açısından ne ifade ettiği:** Daima `> 0` olmalıdır; dağıtımlarda `Largest Remainder` ile kuruş sapması önlenir.
- **Diğer kavramlarla ilişkisi:** `Bölüm`, `Dağıtım Modeli` ve `Anket / Genel Kurul` ile bağlantılıdır.

### Yapı Ayarları
- **Kategori:** Yapı ve Fiziksel Hiyerarşi
- **Ne olduğu:** Yapıya özel davranış bayrakları (`otomatikFaizUygulansinMi`, `otomatikHatirlatmaGonderilsinMi`, `hatirlatmaOncesiGun`, `otomatikAvansMahsup` vb.).
- **Ne işe yaradığı:** Faiz, bildirim ve avans otomasyonunu yapının tercihine göre ayarlar.
- **Uygulamamız açısından ne ifade ettiği:** Her yapı kendi kuralını belirler; ayrı "basit/profesyonel" uygulama modu yoktur.
- **Diğer kavramlarla ilişkisi:** `Yapı`, `Gecikme Faizi`, `Bildirim Kuyruğu` ve `Avans` ile ilişkilidir.

### Yapı Hayati Bilgiler (`yapi_hayati_bilgiler`)
- **Kategori:** Yapı ve Fiziksel Hiyerarşi
- **Ne olduğu:** Haneye/bölüme ait acil yakın, araç plakası, evcil hayvan gibi güvenlik/acil durum bilgileri.
- **Ne işe yaradığı:** Acil durumlarda ve güvenlik/plaka doğrulamada hızlı bilgi sağlar.
- **Uygulamamız açısından ne ifade ettiği:** Sakin panelinde **"Hanem"** sekmesinde görünür; plaka sorgusu audit'lidir.
- **Diğer kavramlarla ilişkisi:** `Bölüm`, `Güvenlik Kaydı` ve `Plaka Sorgu` ile bağlantılıdır.

### Yapı SSS Kartları (`yapi_sss_kartlari`)
- **Kategori:** Yapı ve Fiziksel Hiyerarşi
- **Ne olduğu:** Yapıya özel sıkça sorulan sorular ve bilgilendirme kartları.
- **Ne işe yaradığı:** Tekrarlayan yönetici sorularını azaltır.
- **Uygulamamız açısından ne ifade ettiği:** Sakin panelinde **"Belgeler & SSS"** alanında salt okunur gösterilir.
- **Diğer kavramlarla ilişkisi:** `Yapı`ya bağlıdır; `Duyuru` ve `Belge Arşivi`ni tamamlar.

### Devir-Teslim Tutanağı (`devir_teslim_tutanaklari`)
- **Kategori:** Yapı ve Fiziksel Hiyerarşi
- **Ne olduğu:** Eski ve yeni yönetici arasındaki kasa/fon/evrak devir kaydı (`hazirlaniyor → onayBekliyor → tamamlandi / itirazli`).
- **Ne işe yaradığı:** Yönetim değişikliğinde mali sorumluluk sınırını belgelendirir.
- **Uygulamamız açısından ne ifade ettiği:** Eski yönetici yalnızca görev yaptığı dönemin kayıtlarını `/panel/arsiv`de salt okunur görebilir. `7 gün` yanıtsız kalırsa hatırlatma/itiraz akışı işler.
- **Diğer kavramlarla ilişkisi:** `Yapı`, `Cüzdan`, `Yönetici` ve `Denetim Kaydı` ile bağlantılıdır.

---

## 5. Finans — Çekirdek ve Planlama Kavramları

### Kuruş (`BIGINT`)
- **Kategori:** Finans — Çekirdek & Planlama
- **Ne olduğu:** Tüm parasal tutarların ondalıklı sayı (`double`/`float`) yerine tamsayı kuruş olarak saklanması standardı (`100 TL = 10000`).
- **Ne işe yaradığı:** Kayan nokta (floating-point) kaynaklı kuruş kayıplarını tamamen önler.
- **Uygulamamız açısından ne ifade ettiği:** DB'de `BIGINT`, hesapta `BigInt`/`NUMERIC`, PDF'te `TL` (`₺` glifi yerine) kullanılır.
- **Diğer kavramlarla ilişkisi:** Tüm finans tabloları ve `Tahakkuk`/`Tahsilat` tutarlarının ortak birimidir.

### `HALF_UP` Yuvarlama & `Largest Remainder` Dağıtımı
- **Kategori:** Finans — Çekirdek & Planlama
- **Ne olduğu:** Kuruş bölme işlemlerinde `HALF_UP` (buçukları yukarı) yuvarlama ve kalan kuruşları en büyük kesirli paya dağıtma algoritması.
- **Ne işe yaradığı:** Dairelere bölünen ortak faturanın/giderin toplamının ana tutarla **birebir aynı** çıkmasını garanti eder.
- **Uygulamamız açısından ne ifade ettiği:** Ör. `100,00 TL` 3 daireye bölününce `33,34 + 33,33 + 33,33 = 100,00 TL` olur; 1 kuruş kaybolmaz.
- **Diğer kavramlarla ilişkisi:** `Dağıtım Modeli`, `Faiz`, `Sayaç Dağıtım Dönemi` ve toplu `Tahakkuk` üretiminde kullanılır.

### Cüzdan (`cuzdanlar`)
- **Kategori:** Finans — Çekirdek & Planlama
- **Ne olduğu:** Paranın durduğu hesap kabı (`tip`: `genel | nakit | banka | kredi | krediKarti`; `tur`: `varlik | borc`).
- **Ne işe yaradığı:** Kasa ve banka bakiyelerini gerçek hayattaki hesaplarla birebir takip eder.
- **Uygulamamız açısından ne ifade ettiği:** Hareketi olan cüzdan silinemez (`aktif_mi = false`). UI'daki kasa toplamında sadece gerçek cüzdanlar (`nakit`, `banka` vb.) görünür.
- **Diğer kavramlarla ilişkisi:** `Yapı` ve `Fon Türü`ne bağlıdır; `Tahsilat`, `Cüzdan Transferi` ve `Kasa Mutabakatı` ile çalışır.

### Teknik `genel` Cüzdan
- **Kategori:** Finans — Çekirdek & Planlama
- **Ne olduğu:** Arka planda her aktörün cari/tahakkuk eşleşmesini tutan sistem içi teknik cüzdan (`genel_${yapiId}_${aktorId}`).
- **Ne işe yaradığı:** Double-entry / çift taraflı defter mantığının bozulmamasını sağlar.
- **Uygulamamız açısından ne ifade ettiği:** **Kullanıcıya kesinlikle gösterilmez;** UI listelerinde, kasa toplamlarında ve raporlarda gizlenir.
- **Diğer kavramlarla ilişkisi:** `Cüzdan` tablosundadır; `Tahakkuk`ların varsayılan muhasebe taşıyıcısıdır.

### Fon Türü (`fon_turu`)
- **Kategori:** Finans — Çekirdek & Planlama
- **Ne olduğu:** Paranın hangi yasal amaçla ayrıldığını gösteren etiket (`isletme | yedekAkce | demirbas | kidemTazminati`).
- **Ne işe yaradığı:** İşletme giderleriyle yatırım/demirbaş/kıdem paralarının birbirine karışmasını önler.
- **Uygulamamız açısından ne ifade ettiği:** KMK uyumluluğu ve raporlama kırılımı için temel sınıftır.
- **Diğer kavramlarla ilişkisi:** `Alt Bütçe`, `Cüzdan`, `Tahakkuk` ve `Tahsilat` üzerinde bulunur.

### Bütçe (`butceler`) & Eski Bütçe (`eski_butceler`)
- **Kategori:** Finans — Çekirdek & Planlama
- **Ne olduğu:** Bir dönemin (`donem_baslangici..donem_bitisi`) aidat günü, vade süresi, faiz oranı ve ek bütçe limiti kurallarını tutan mali dönem kaydı.
- **Ne işe yaradığı:** Yapının yıllık/dönemlik finansal planını ve kapanışını yönetir.
- **Uygulamamız açısından ne ifade ettiği:** Dönem kapatıldığında `eski_butceler`e arşivlenir; geçmiş dönem düzeltmeleri aktif dönemi bozmadan ayrı sayaçta izlenir.
- **Diğer kavramlarla ilişkisi:** `Yapı` ve `Alt Bütçe` ile doğrudan bağlantılıdır.

### Alt Bütçe (`alt_butceler`)
- **Kategori:** Finans — Çekirdek & Planlama
- **Ne olduğu:** `Bütçe` içindeki gelir veya gider kalemi (`tip`: `gelir | gider`, `fon_turu`, `miktar_kurus`, `tahakkuk_eden_kurus`, `dagitim_modeli`).
- **Ne işe yaradığı:** Planlanan tutar ile gerçekleşen tahakkuku kalem bazında karşılaştırır.
- **Uygulamamız açısından ne ifade ettiği:** Ör. "Elektrik", "Asansör Bakım", "Aidat Geliri" birer alt bütçe kalemidir.
- **Diğer kavramlarla ilişkisi:** `Bütçe`, `Tahakkuk` ve `Ters Kayıt` ile bağlantılıdır.

### İşletme Projesi (`isletme_projeleri`) & Geçici Bütçe
- **Kategori:** Finans — Çekirdek & Planlama
- **Ne olduğu:** KMK uyarınca bir sonraki dönemin tahmini gelir/gider ve aidat planı (`aktifProjeGeciciMi` geçici bütçeyi işaretler).
- **Ne işe yaradığı:** Genel kurul onayına sunulan resmi aidat dayanağını oluşturur.
- **Uygulamamız açısından ne ifade ettiği:** Yapı kartında `Geçici Bütçe` rozeti olarak kullanıcıya durum bildirir.
- **Diğer kavramlarla ilişkisi:** `Yapı`, `Bütçe` ve `Proje Taksit Planı` ile bağlantılıdır.

### Proje Taksit Planı (`proje_taksit_planlari`)
- **Kategori:** Finans — Çekirdek & Planlama
- **Ne olduğu:** Büyük demirbaş/yatırım veya işletme projesi ödemelerinin taksitlere bölünmüş planı.
- **Ne işe yaradığı:** Tek seferde ağır yük bindirmeden dönemsel tahakkuk planlamasını sağlar.
- **Uygulamamız açısından ne ifade ettiği:** `İşletme Projesi` altındaki taksit takvimini temsil eder.
- **Diğer kavramlarla ilişkisi:** `İşletme Projesi` ve `Tahakkuk` ile bağlantılıdır.

### Dağıtım Modeli (`dagitim_modeli`)
- **Kategori:** Finans — Çekirdek & Planlama
- **Ne olduğu:** Ortak bir giderin bölümlere nasıl paylaştırılacağı kuralı (`esit | arsaPayi | metrekare | bulunduguKatMin | bulunduguKatMax`).
- **Ne işe yaradığı:** KMK ve yönetim planına uygun adil gider dağılımı yapar.
- **Uygulamamız açısından ne ifade ettiği:** Alt bütçe veya periyodik şablon tanımlanırken seçilir.
- **Diğer kavramlarla ilişkisi:** `Alt Bütçe`, `Periyodik Tahakkuk Şablonu`, `Bölüm` ve `Arsa Payı` ile bağlantılıdır.

### Sorumluluk Tipi (`sorumluluk_tipi`)
- **Kategori:** Finans — Çekirdek & Planlama
- **Ne olduğu:** Bir borcun yasal muhatabı (`malik | kiraci | yapi`).
- **Ne işe yaradığı:** Aynı dairede işletme aidatını `kiraci`ya, demirbaş/yatırım giderini `malik`e yazmayı sağlar.
- **Uygulamamız açısından ne ifade ettiği:** Yanlış kişinin borçlandırılmasını ve panellerde yanlış borç gösterilmesini önler.
- **Diğer kavramlarla ilişkisi:** `Tahakkuk`, `Periyodik Tahakkuk Şablonu`, `Malik` ve `Kiracı` ile bağlantılıdır.

### İç Tahakkuk (`ic_tahakkuk_mi`)
- **Kategori:** Finans — Çekirdek & Planlama
- **Ne olduğu:** Bir `Site` ile alt `Blok`u (özellikle `Harici Yönetim` bloğu) arasındaki karşılıklı borç/alacak kaydı.
- **Ne işe yaradığı:** Site ortak gider payının bloğa yansıtılmasını izole şekilde sağlar.
- **Uygulamamız açısından ne ifade ettiği:** Blok verisi site yöneticisine açılmadan iki tarafın da kendi defteri tutarlı kalır.
- **Diğer kavramlarla ilişkisi:** `Tahakkuk`, `karsi_yapi_id`, `Toplu Yapı` ve `Blok` ile bağlantılıdır.

### Açılış Devri (`acilis_devri_mi`)
- **Kategori:** Finans — Çekirdek & Planlama
- **Ne olduğu:** Uygulamaya geçişte önceki dönemden devreden mevcut borç/alacak/faiz bakiyesi.
- **Ne işe yaradığı:** Eski defterlerin yeni sisteme doğru bakiye ile taşınmasını sağlar.
- **Uygulamamız açısından ne ifade ettiği:** Aktif dönem `Alt Bütçe` gerçekleşen tutarını yapay olarak şişirmez.
- **Diğer kavramlarla ilişkisi:** `Tahakkuk`, `Alt Bütçe` ve `Gecikme Faizi` ile bağlantılıdır.

### Kıstelyevm (`kistelyevm_duzeltme_mi`)
- **Kategori:** Finans — Çekirdek & Planlama
- **Ne olduğu:** Ay ortası satış veya kiracı değişiminde aidatın gün sayısına göre bölünerek düzeltilmesi.
- **Ne işe yaradığı:** Eski ve yeni sakin arasında adil gün bazlı borç paylaşımı sağlar.
- **Uygulamamız açısından ne ifade ettiği:** Gerçek tahsilat varken bile izin verilen tek kontrollü düzeltme istisnasıdır.
- **Diğer kavramlarla ilişkisi:** `Tahakkuk`, `Bölüm` ve `Geçmiş Sakin` ile bağlantılıdır.

---

## 6. Finans — Borç, Tahsilat, Faiz ve Ödeme Kavramları

### Tahakkuk (`tahakkuklar`)
- **Kategori:** Finans — Hareket & Ödeme
- **Ne olduğu:** İki taraflı (`kaynak` → `hedef`) kesinleşmiş borç/alacak kaydı. **Asla silinemez.**
- **Ne işe yaradığı:** Uygulamadaki her finansal hareketin (aidat, fatura, demirbaş, icra masrafı) temel belgesidir.
- **Uygulamamız açısından ne ifade ettiği:** `kaynak` açısından gider, `hedef` açısından gelirdir. Kapanması ancak `guncel_bakiye_kurus == 0` olduğunda (`aktif_mi = false`) gerçekleşir.
- **Diğer kavramlarla ilişkisi:** `Cüzdan`, `Bölüm`, `Alt Bütçe`, `Tahsilat`, `Gecikme Faizi` ve `Ters Kayıt` ile bağlantılıdır.

### Ters Kayıt (`ters_kayit_mi`)
- **Kategori:** Finans — Hareket & Ödeme
- **Ne olduğu:** Hatalı bir `Tahakkuk`u silmek yerine kaynak/hedefi yer değiştirilmiş karşıt kayıtla dengeleme yöntemi.
- **Ne işe yaradığı:** Denetim izini ve defter değişmezliğini korur.
- **Uygulamamız açısından ne ifade ettiği:** Gerçek tahsilatı olmayan tahakkuklarda uygulanır; orijinal ve ters kayıt `mahsup` ile kapatılır.
- **Diğer kavramlarla ilişkisi:** `Tahakkuk`, `Faiz İndirimi` ve `Tahsilat (mahsup)` ile bağlantılıdır.

### Tahsilat (`tahsilatlar`)
- **Kategori:** Finans — Hareket & Ödeme
- **Ne olduğu:** Bir tahakkuku kapatan para girişi/çıkışı (`yontem`: `nakit | bankaHavale | eft | krediKarti | otomatikOdeme | mahsup`). **Asla silinemez.**
- **Ne işe yaradığı:** Borcu anapara/faiz/temerrüt öncelik sırasına göre düşer ve ilgili gerçek `Cüzdan`ı günceller.
- **Uygulamamız açısından ne ifade ettiği:** Hatalar silinerek değil `tahsilatDuzelt` ile kontrollü fark/replay işlemiyle düzeltilir.
- **Diğer kavramlarla ilişkisi:** `Tahakkuk`, `Cüzdan`, `Avans`, `Ödeme Grubu` ve `Ödeyen Kişi` ile bağlantılıdır.

### Mahsup (`yontem = 'mahsup'`)
- **Kategori:** Finans — Hareket & Ödeme
- **Ne olduğu:** Nakit/banka hareketi olmadan yapılan kapatma (`tersKayit | avansMahsup | karsilikliMahsup`).
- **Ne işe yaradığı:** Ters kayıtları veya avans bakiyesini borca uygulayarak kapatmayı sağlar.
- **Uygulamamız açısından ne ifade ettiği:** Gerçek tahsilat sayılmaz; kasa toplamını ve `gerceklesen*` sayaçlarını artırmaz.
- **Diğer kavramlarla ilişkisi:** `Tahsilat`, `Ters Kayıt` ve `Avans Bakiyesi` ile bağlantılıdır.

### Ödeme Grubu (`odemeGrupId`) & Ödeyen Kişi (`odeyenKisiId`)
- **Kategori:** Finans — Hareket & Ödeme
- **Ne olduğu:** Tek bir ödemenin birden çok tahakkuku kapatmasını gruplayan kimlik ve ödemeyi fiilen yapan kişinin ID'si.
- **Ne işe yaradığı:** Çoklu borç kapatmada ve malikin kiracı borcunu ödemesinde makbuz/RLS görünürlüğü sağlar.
- **Uygulamamız açısından ne ifade ettiği:** Kiracı borcunu ödeyen malik kendi makbuzunu güvenle görebilir.
- **Diğer kavramlarla ilişkisi:** `Tahsilat`, `Malik` ve `Kiracı` ile bağlantılıdır.

### Gider Kaydet ve Öde & Bütçe Dışı Gelir
- **Kategori:** Finans — Hareket & Ödeme
- **Ne olduğu:** Tek formda fatura/gider girip anında ödeme oluşturan kolaylık akışı ve plan dışı gelir kaydı (`faizMevduat`, `ortakAlanKira`, `sigortaTazminat`, `hurdaSatis`).
- **Ne işe yaradığı:** Yöneticinin iki ayrı ekran gezmesini engellerken defter bütünlüğünü korur.
- **Uygulamamız açısından ne ifade ettiği:** Arka planda tek ACID işlemde hem `Tahakkuk` hem gerçek `Tahsilat` satırı ayrı ayrı yazılır.
- **Diğer kavramlarla ilişkisi:** `Tahakkuk`, `Tahsilat` ve `Cüzdan` ile bağlantılıdır.

### Gecikme Faizi & Yasal Temerrüt Faizi
- **Kategori:** Finans — Hareket & Ödeme
- **Ne olduğu:** Vadesi geçen anaparaya işleyen basit aylık faiz (varsayılan `%5.0`, üst sınır `%20.0`) ve yasal takipte paralel işleyen temerrüt faizi.
- **Ne işe yaradığı:** KMK gecikme tazminatı ve icra/dava faizini kuruşu kuruşuna hesaplar.
- **Uygulamamız açısından ne ifade ettiği:** Faize faiz yürütülmez; `geceFaizHesaplaCron` ile günlük hesaplanır. Tahsilatta önce icra masrafı → temerrüt → gecikme faizi → anapara sırası izlenir.
- **Diğer kavramlarla ilişkisi:** `Tahakkuk`, `Faiz İndirimi` ve `Dava / İcra` ile bağlantılıdır.

### Faiz İndirimi / Affı (`faiz_indirimleri`)
- **Kategori:** Finans — Hareket & Ödeme
- **Ne olduğu:** Append-only faiz silme/durdurma kaydı (`tip`: `sabitTutar | yuzde | tamaminiSilVeDurdur`; `neden`: `genelKurulAffi | sulh | tersKayit`).
- **Ne işe yaradığı:** Genel kurul affı, sulh veya ters kayıt kaynaklı faiz düşümlerini belgelendirir.
- **Uygulamamız açısından ne ifade ettiği:** `kararId` teşvik edilir; girilmezse yumuşak uyarıyla ilerlenir ve denetim izine `kararDurumu = 'onaysiz'` yazılır.
- **Diğer kavramlarla ilişkisi:** `Tahakkuk`, `Karar Defteri` ve `Denetim Kaydı` ile bağlantılıdır.

### Avans Bakiyesi (`avans_bakiyeleri`) & Avans Hareketi (`avans_hareketleri`)
- **Kategori:** Finans — Hareket & Ödeme
- **Ne olduğu:** Fazla ödeme yapan sakin veya bölüm adına biriken ön ödeme havuzu ve hareket dökümü.
- **Ne işe yaradığı:** Gelecek ayların aidatlarından `avansMahsup` ile düşülmek üzere fazla parayı korur.
- **Uygulamamız açısından ne ifade ettiği:** Gerçek kasaya girmiş paradır ama henüz belirli bir borca bağlanmamıştır.
- **Diğer kavramlarla ilişkisi:** `Tahsilat`, `Mahsup`, `Bölüm` ve `Cüzdan` ile bağlantılıdır.

### Cüzdan Transferi (`cuzdan_transferleri`)
- **Kategori:** Finans — Hareket & Ödeme
- **Ne olduğu:** İki gerçek cüzdan (ör. Nakit Kasa → Banka Hesabı) arasındaki virman kaydı.
- **Ne işe yaradığı:** Gelir veya gider yaratmadan paranın yer değiştirmesini takip eder.
- **Uygulamamız açısından ne ifade ettiği:** Toplam kasa/banka bakiyesini değiştirmez; yalnızca hesap dağılımını günceller.
- **Diğer kavramlarla ilişkisi:** `Cüzdan` ve `Kasa Mutabakatı` ile bağlantılıdır.

### Ödeme Bildirimi / Dekont (`odeme_bildirimleri`)
- **Kategori:** Finans — Hareket & Ödeme
- **Ne olduğu:** Sakinin yaptığı havale/EFT ödemesini yönetici onayına sunduğu dekont kaydı (`beklemede | onaylandi | reddedildi`).
- **Ne işe yaradığı:** Sakinin ödeme bildirimini güvenli dosya doğrulamasıyla onay akışına taşır.
- **Uygulamamız açısından ne ifade ettiği:** Yönetici onaylayınca gerçek `Tahsilat` oluşur. Aktif `yonetici` kendi eklerse doğrudan onaylanır.
- **Diğer kavramlarla ilişkisi:** `Tahsilat`, `Magic-Byte Doğrulama`, `V4 Signed URL` ve `Bildirim Kuyruğu` ile bağlantılıdır.

### Ödeme Niyeti (`odeme_niyetleri`), İade (`odeme_iade_hareketleri`) & POS (`yapi_pos_yapilandirmalari`)
- **Kategori:** Finans — Hareket & Ödeme
- **Ne olduğu:** Sanal POS / kredi kartı ödeme oturumu, iade hareketi ve yapıya ait POS sağlayıcı ayarı.
- **Ne işe yaradığı:** Çevrimiçi kartlı ödeme ve kontrollü iade süreçlerini yürütür.
- **Uygulamamız açısından ne ifade ettiği:** Gerçek tahsilat webhook/doğrulama sonrası oluşur; POS anahtarları asla istemciye açılmaz.
- **Diğer kavramlarla ilişkisi:** `Tahsilat`, `Yapı` ve `Kişi IBAN` ile bağlantılıdır.

### Ödeme Taahhüdü (`odeme_taahhutleri`)
- **Kategori:** Finans — Hareket & Ödeme
- **Ne olduğu:** Borçlunun belirli tarih/tutarda ödeme yapacağına dair kayıtlı sözü/planı.
- **Ne işe yaradığı:** İcra öncesi ödeme takibini ve hatırlatmaları düzenler.
- **Uygulamamız açısından ne ifade ettiği:** Tek başına borcu kapatmaz; takip ve uyarı amaçlıdır.
- **Diğer kavramlarla ilişkisi:** `Tahakkuk` ve `Dava / İcra` ile bağlantılıdır.

### Periyodik Tahakkuk Şablonu (`periyodik_tahakkuk_sablonlari`) & Üretim Log (`periyodik_uretim_log`)
- **Kategori:** Finans — Hareket & Ödeme
- **Ne olduğu:** Aylık/3 aylık/6 aylık/yıllık otomatik borç veya gider üretme kuralı ve çalışma günlüğü.
- **Ne işe yaradığı:** Her ay elle aidat girme yükünü kaldırır; çift üretimi `periyodik_uretim_log` ile engeller.
- **Uygulamamız açısından ne ifade ettiği:** `tetikleme_gunu` ve `dagitim_modeli`ne göre düzenli `Tahakkuk` üretir.
- **Diğer kavramlarla ilişkisi:** `Tahakkuk`, `Dağıtım Modeli`, `Sorumluluk Tipi` ve `Cron Çalışma Logu` ile bağlantılıdır.

### Banka Ekstre Şablonu (`banka_ekstre_sablonlari`) & Banka Hareketi (`banka_hareketleri`)
- **Kategori:** Finans — Hareket & Ödeme
- **Ne olduğu:** MT940 / banka ekstresi sütun şablonu ve içeri aktarılan banka satırları.
- **Ne işe yaradığı:** Banka hareketlerini daire/kişi borçlarıyla hızlıca eşleştirip tahsilata çevirir.
- **Uygulamamız açısından ne ifade ettiği:** Manuel tek tek tahsilat girişini ve mutabakat hatasını azaltır.
- **Diğer kavramlarla ilişkisi:** `Cüzdan (banka)`, `Tahsilat` ve `Kasa Mutabakatı` ile bağlantılıdır.

### Kasa Mutabakatı (`kasa_mutabakatlari`) & Mutabakat Uyarısı (`mutabakat_uyarilari`)
- **Kategori:** Finans — Hareket & Ödeme
- **Ne olduğu:** Sistem bakiyesi ile fiili kasa/banka sayımının karşılaştırması ve sapma/replay-limit uyarı kayıtları.
- **Ne işe yaradığı:** Kayıp, çift işlem veya kuruş sapmasını erken yakalar.
- **Uygulamamız açısından ne ifade ettiği:** `REPLAY_LIMIT_ASILDI` veya gece mutabakat farkları burada görünür; `Denetçi`nin temel ekranıdır.
- **Diğer kavramlarla ilişkisi:** `Cüzdan`, `Banka Hareketi`, `Denetçi` ve `Denetim Kaydı` ile bağlantılıdır.

---

## 7. Hukuk ve İcra Kavramları

### Dava / İcra (`davalar`)
- **Kategori:** Hukuk ve İcra
- **Ne olduğu:** Ödenmeyen borçlar veya yapı uyuşmazlıkları için açılan hukuki takip dosyası (`avukat_kisi_id` ile vekile atanır).
- **Ne işe yaradığı:** Yasal takip başlangıcını, temerrüt faizini ve hukuki süreci merkezi izler.
- **Uygulamamız açısından ne ifade ettiği:** Yalnızca ilgili `Yönetici` ve atanan `Avukat` tarafından görülür; temerrüt faizini tetikleyebilir.
- **Diğer kavramlarla ilişkisi:** `Tahakkuk`, `Yasal Temerrüt Faizi`, `Avukat`, `Dava Masrafı` ve `Dava Duruşma Notu` ile bağlantılıdır.

### Dava Masrafı (`dava_masraflari`)
- **Kategori:** Hukuk ve İcra
- **Ne olduğu:** İcra/dava sürecinde oluşan harç, tebligat, avukatlık gibi masraf kayıtları ve önerileri.
- **Ne işe yaradığı:** Masrafların tahsilat önceliğinde anaparadan önce kapatılmasını sağlar.
- **Uygulamamız açısından ne ifade ettiği:** Avukat masraf **önerir** (`onerilen_masraf_kurus`), yönetici onayladığında `Tahakkuk`a dönüşür.
- **Diğer kavramlarla ilişkisi:** `Dava / İcra` ve `Tahakkuk` ile bağlantılıdır.

### Dava Duruşma Notu (`dava_durusma_notlari`)
- **Kategori:** Hukuk ve İcra
- **Ne olduğu:** Dava dosyasındaki duruşma tarihleri, tutanak özetleri ve durum geçiş notları.
- **Ne işe yaradığı:** Yönetici ile avukat arasında tek noktadan hukuki ilerleme takibi sağlar.
- **Uygulamamız açısından ne ifade ettiği:** Avukat `onerilen_durum` ile aşama değişimi önerebilir.
- **Diğer kavramlarla ilişkisi:** `Dava / İcra` ve `Avukat` ile bağlantılıdır.

### Özel Hukuk Kaydı (`ozel_hukuk_kayitlari`)
- **Kategori:** Hukuk ve İcra
- **Ne olduğu:** Miras, boşanma, icra ihalesi, karar iptali gibi özel hukuki durum kayıtları.
- **Ne işe yaradığı:** Standart aidat/icra dışındaki karmaşık mülkiyet ve karar ihtilaflarını saklar.
- **Uygulamamız açısından ne ifade ettiği:** Sadece yetkili yönetici ve ilgili avukatın görebildiği hassas kayıt alanıdır.
- **Diğer kavramlarla ilişkisi:** `Dava / İcra`, `Bölüm` ve `Avukat` ile bağlantılıdır.

---

## 8. Operasyon, Kurul, Sakin Hizmetleri ve Saha Kavramları

### Duyuru (`duyurular`)
- **Kategori:** Operasyon, Kurul & Saha
- **Ne olduğu:** Tüm yapıya veya seçili `hedefBolumIdleri`ne yayınlanan geçerlilik tarihli bilgilendirme.
- **Ne işe yaradığı:** Kesinti, toplantı, genel kural gibi bilgileri sakinlere ulaştırır.
- **Uygulamamız açısından ne ifade ettiği:** Sakin panelinde öne çıkan son 3 duyuru arasında görünür.
- **Diğer kavramlarla ilişkisi:** `Yapı`, `Bölüm` ve `Bildirim Kuyruğu` ile bağlantılıdır.

### Karar Defteri (`kararlar`)
- **Kategori:** Operasyon, Kurul & Saha
- **Ne olduğu:** Yapı içinde tekil `kararNo`lu resmi karar kaydı (`genelKurul | olaganustuGenelKurul | yonetimKurulu | denetimKurulu | temsilcilerKurulu`).
- **Ne işe yaradığı:** Aidat, yatırım, faiz affı gibi işlemlerin yasal dayanağını saklar.
- **Uygulamamız açısından ne ifade ettiği:** Resmi PDF eki max `10 MB` olarak saklanır ve V4 signed URL ile açılır.
- **Diğer kavramlarla ilişkisi:** `Yapı`, `Faiz İndirimi`, `Genel Kurul` ve `Denetçi` ile bağlantılıdır.

### Belge Arşivi (`belgeler`)
- **Kategori:** Operasyon, Kurul & Saha
- **Ne olduğu:** Yapıya ait resmi belgeler (`yonetimPlani | sigortaPolicesi | bakimSozlesmesi | periyodikRapor | sertifika | diger`).
- **Ne işe yaradığı:** Süreli belgelerde (`uyari_oncesi_gun`) bitiş hatırlatması üretir ve şeffaflık sağlar.
- **Uygulamamız açısından ne ifade ettiği:** Doğrudan storage okuması kapalıdır; magic-byte kontrollü yükleme ve 15 dk signed URL kullanılır.
- **Diğer kavramlarla ilişkisi:** `Yapı`, `Bildirim Kuyruğu` ve `Denetçi` ile bağlantılıdır.

### Talep / Blok Notu (`talepler`)
- **Kategori:** Operasyon, Kurul & Saha
- **Ne olduğu:** Arıza, şikâyet, istek veya blok notu kaydı (`kategori`: `ariza | sikayet | istek | blok_notu`; `durum`: `acik → ... → kapatildi`).
- **Ne işe yaradığı:** Sakinlerden gelen sorunları ve blok temsilcisi notlarını tek iş akışında toplar.
- **Uygulamamız açısından ne ifade ettiği:** Ayrı `blok_notlari` tablosu yoktur; tüm bildirimler `talepler` üzerinden yürür.
- **Diğer kavramlarla ilişkisi:** `Bölüm`, `Temsilci`, `Personel` ve `Bildirim Kuyruğu` ile bağlantılıdır.

### Denetim Şerhi (`denetim_serhleri`)
- **Kategori:** Operasyon, Kurul & Saha
- **Ne olduğu:** `Denetçi`nin yaptığı inceleme sonunda eklediği append-only not/şerh.
- **Ne işe yaradığı:** Denetçinin yazma yetkisi olan tek alandır; yönetime resmi kayıt bırakır.
- **Uygulamamız açısından ne ifade ettiği:** Geçmişi değiştirilemez; şeffaflık ve hesap verebilirlik sağlar.
- **Diğer kavramlarla ilişkisi:** `Denetçi`, `Yapı` ve `Kasa Mutabakatı` ile bağlantılıdır.

### Genel Kurul (`genel_kurullar`), Hazirun (`genel_kurul_hazirun`) & Vekalet (`genel_kurul_vekaletler`)
- **Kategori:** Operasyon, Kurul & Saha
- **Ne olduğu:** Resmi genel kurul toplantısı, katılımcı imza cetveli (hazirun) ve oy vekalet kayıtları.
- **Ne işe yaradığı:** Büyük sitelerde toplantı yeter sayısını ve vekalet sınırını dijital izler.
- **Uygulamamız açısından ne ifade ettiği:** Varsayılan hafif akış `Anket + Karar PDF`tir; hazirun/vekalet opsiyoneldir.
- **Diğer kavramlarla ilişkisi:** `Karar Defteri`, `Bölüm`, `Malik` ve `Temsilci` ile bağlantılıdır.

### Anket (`anketler`) & Anket Oyu (`anket_oylari`)
- **Kategori:** Operasyon, Kurul & Saha
- **Ne olduğu:** Yapı/blok içi oylama ve bölüm başına tekil (`UNIQUE(anket_id, bolum_id)`) oy kaydı.
- **Ne işe yaradığı:** Hızlı karar alma ve sakin nabzı ölçmeyi sağlar.
- **Uygulamamız açısından ne ifade ettiği:** Arsa payı ağırlıklı anketler yalnızca `malik`/`temsilci` rollerine açılır.
- **Diğer kavramlarla ilişkisi:** `Yapı`, `Bölüm`, `Arsa Payı` ve `Bildirim Kuyruğu` ile bağlantılıdır.

### Sayaç Dağıtım Dönemi (`sayac_dagitim_donemleri`)
- **Kategori:** Operasyon, Kurul & Saha
- **Ne olduğu:** `isiPayOlcer`, `sicakSu`, `sogukSu`, `dogalgaz`, `elektrik` ortak fatura paylaştırma dönemi.
- **Ne işe yaradığı:** Ortak pay + tüketim payı oranıyla `HALF_UP` + `Largest Remainder` dağıtım yapar.
- **Uygulamamız açısından ne ifade ettiği:** Toplam tüketim `0` ise `%100` ortak payla dağıtılır; eksik okumalar tahmini/hariç tut seçenekleriyle yönetilir.
- **Diğer kavramlarla ilişkisi:** `Bölüm`, `Tahakkuk` ve `Largest Remainder` ile bağlantılıdır.

### Ortak Alan Kuralı (`ortak_alan_kurallari`) & Rezervasyonu (`ortak_alan_rezervasyonlari`)
- **Kategori:** Operasyon, Kurul & Saha
- **Ne olduğu:** Havuz, toplantı salonu vb. ortak alanların kullanım kuralları ve saat aralıklı rezervasyon kayıtları.
- **Ne işe yaradığı:** PostgreSQL `EXCLUDE USING gist` (`tstzrange`) ile çifte rezervasyonu veritabanı düzeyinde engeller.
- **Uygulamamız açısından ne ifade ettiği:** Daire kiradaysa yalnızca aktif `kiraci` ve ona bağlı `sakin` rezervasyon açabilir; `tadilatta` bölüm kapalıdır.
- **Diğer kavramlarla ilişkisi:** `Tesis`, `Bölüm`, `Kiracı` ve `Bildirim Kuyruğu` ile bağlantılıdır.

### Taşınma Talebi (`tasinma_talepleri`)
- **Kategori:** Operasyon, Kurul & Saha
- **Ne olduğu:** Giriş/çıkış taşınma tarih ve asansör/güvenlik izin talebi.
- **Ne işe yaradığı:** Taşınma sürecini koordineli ve kayıtlı yürütür.
- **Uygulamamız açısından ne ifade ettiği:** Sakin panelinden açılır; yönetim/güvenlik tarafından takip edilir.
- **Diğer kavramlarla ilişkisi:** `Bölüm`, `Sakin` ve `Personel (guvenlik)` ile bağlantılıdır.

### Güvenlik Kaydı (`guvenlik_kayitlari`) & Plaka Sorgu
- **Kategori:** Operasyon, Kurul & Saha
- **Ne olduğu:** Ziyaretçi giriş/çıkış kayıtları ve yalnızca güvenlik/yöneticiye açık audit'li araç plaka doğrulama.
- **Ne işe yaradığı:** Giriş-çıkış güvenliğini ve acil araç sahibine ulaşmayı sağlar.
- **Uygulamamız açısından ne ifade ettiği:** Plaka sorgu varsayılan olarak telefonu **maskeli** döndürür; numara gösterimi denetim izine yazılır.
- **Diğer kavramlarla ilişkisi:** `Personel (guvenlik)`, `Yapı Hayati Bilgiler` ve `Denetim Kaydı` ile bağlantılıdır.

### Kargo & Emanet (`kargo_emanet_kayitlari`)
- **Kategori:** Operasyon, Kurul & Saha
- **Ne olduğu:** Danışma/güvenliğe teslim edilen kargo ve emanetlerin teslim takip kaydı.
- **Ne işe yaradığı:** Kayıp kargo ve teslimat anlaşmazlıklarını önler.
- **Uygulamamız açısından ne ifade ettiği:** `guvenlik` ve `danisma` personelinin aktif sekmesidir.
- **Diğer kavramlarla ilişkisi:** `Personel` ve `Bölüm` ile bağlantılıdır.

### Personel Görev (`personel_gorev_listesi`), İzin (`personel_izin_kayitlari`) & Vardiya Devri (`personel_vardiya_devirleri`)
- **Kategori:** Operasyon, Kurul & Saha
- **Ne olduğu:** Saha çalışanlarının günlük görevleri, izin talepleri/hakları ve vardiya teslim notları.
- **Ne işe yaradığı:** Personel operasyonunu ve `Denetçi`nin SGK/izin/kıdem kontrolünü destekler.
- **Uygulamamız açısından ne ifade ettiği:** `/panel/personel`de çalışanın sadece kendi kayıtları görünür.
- **Diğer kavramlarla ilişkisi:** `Personel`, `Yönetici` ve `Denetçi` ile bağlantılıdır.

### Teknik Ölçüm (`teknik_olcum_kayitlari`) & Temizlik Stok Bildirimi (`temizlik_stok_bildirimleri`)
- **Kategori:** Operasyon, Kurul & Saha
- **Ne olduğu:** Hidrofor, jeneratör, havuz pH gibi periyodik teknik ölçümler ve malzeme eksikliği bildirimleri (`eksik | siparisEdildi | teminEdildi`).
- **Ne işe yaradığı:** Arızayı önceden yakalar ve malzeme tedarikini izler.
- **Uygulamamız açısından ne ifade ettiği:** Sırasıyla `teknik` ve `temizlik` personel panellerinde görünür.
- **Diğer kavramlarla ilişkisi:** `Personel` ve `Yapı` ile bağlantılıdır.

### Tedarikçi İş Emri (`tedarikci_is_emirleri`), Teklifi (`tedarikci_teklifleri`) & Sözleşmesi (`tedarikci_sozlesmeleri`)
- **Kategori:** Operasyon, Kurul & Saha
- **Ne olduğu:** Dış firmaya verilen iş ataması (`atandi → kabulEdildi/reddedildi → tamamlandi`), fiyat teklifi (`secildi_mi`) ve sözleşme (tutar, teminat, stopaj, bitiş).
- **Ne işe yaradığı:** Bakım ve hizmet alımlarını uçtan uca izler.
- **Uygulamamız açısından ne ifade ettiği:** Tedarikçi `/panel/tedarikci`de yalnızca kendi iş emri, teklif ve sözleşmelerini görür.
- **Diğer kavramlarla ilişkisi:** `Tedarikçi`, `Talep`, `Belge Arşivi` ve `Tahakkuk` ile bağlantılıdır.

---

## 9. Sistem, Güvenlik, Denetim ve Altyapı Kavramları

### Denetim Kaydı (`denetim_kayitlari`)
- **Kategori:** Sistem, Güvenlik & Altyapı
- **Ne olduğu:** Tüm kritik işlem, okuma ve değişikliklerin **append-only** (değiştirilemez) günlüğü.
- **Ne işe yaradığı:** "Kim, ne zaman, neyi değiştirdi/gördü?" sorusunu yasal olarak yanıtlar.
- **Uygulamamız açısından ne ifade ettiği:** `islem_tipi` `CHECK` listesine uyar; hassas alanlar `mask_sensitive_fields` ile maskelenir.
- **Diğer kavramlarla ilişkisi:** Tüm finans, hukuk, KVKK, plaka ve rol değişikliklerinin son durağıdır.

### `mask_sensitive_fields`
- **Kategori:** Sistem, Güvenlik & Altyapı
- **Ne olduğu:** Allowlist tabanlı hassas veri maskeleme fonksiyonu.
- **Ne işe yaradığı:** TCKN, şifre, token veya canlı cüzdan bakiyesi gibi verilerin denetim loglarına açık sızmasını önler.
- **Uygulamamız açısından ne ifade ettiği:** Her `denetim_kayitlari` özetinde zorunlu güvenlik filtresidir.
- **Diğer kavramlarla ilişkisi:** `Denetim Kaydı` ve `KVKK Talebi` ile bağlantılıdır.

### `idempotency_keys`
- **Kategori:** Sistem, Güvenlik & Altyapı
- **Ne olduğu:** Her finansal mutasyon isteğinin benzersiz anahtarını tutan çift-işlem önleme tablosu.
- **Ne işe yaradığı:** Ağ kopması veya çift tıklamada aynı ödemenin/borcun iki kez yazılmasını engeller.
- **Uygulamamız açısından ne ifade ettiği:** Finansal RPC'lerin zorunlu güvenlik kilididir (`ORDER BY id FOR UPDATE` ile birlikte).
- **Diğer kavramlarla ilişkisi:** `Tahakkuk`, `Tahsilat` ve tüm finansal RPC'lerle bağlantılıdır.

### RLS (`Row Level Security`) & `SECURITY DEFINER` RPC
- **Kategori:** Sistem, Güvenlik & Altyapı
- **Ne olduğu:** Veritabanı satır bazlı erişim kilidi ve istemciye kapalı, yalnızca `service_role` Edge Function üzerinden çalışan sunucu fonksiyonları.
- **Ne işe yaradığı:** İstemcinin doğrudan finans/iş tablosuna yazmasını veya başka yapının verisini okumasını imkânsız kılar.
- **Uygulamamız açısından ne ifade ettiği:** Yeni her RPC için `REVOKE ALL FROM PUBLIC, anon, authenticated; GRANT EXECUTE TO service_role;` zorunludur.
- **Diğer kavramlarla ilişkisi:** `Yapı Yetkisi`, `Harici Yönetim` ve tüm tabloların güvenlik temelidir.

### Bildirim Kuyruğu (`bildirim_kuyrugu`), Sağlayıcı (`bildirim_saglayici_ayarlari`) & Süpresyon (`bildirim_supresyon_listesi`)
- **Kategori:** Sistem, Güvenlik & Altyapı
- **Ne olduğu:** `push | sms | eposta` gönderim kuyruğu (`dedupeKey` ile tekilleştirilmiş), sağlayıcı ayarları ve gönderim engelleme listesi.
- **Ne işe yaradığı:** Aynı olayın kullanıcıya mükerrer gitmesini ve engelli adreslere mesaj atılmasını önler.
- **Uygulamamız açısından ne ifade ettiği:** SMS öncesi `Organizasyon SMS Bakiyesi` kontrol edilir.
- **Diğer kavramlarla ilişkisi:** `Kullanıcı Cihazı`, `İletişim` ve `Organizasyon SMS Bakiyesi` ile bağlantılıdır.

### Rapor İşi (`rapor_isleri`)
- **Kategori:** Sistem, Güvenlik & Altyapı
- **Ne olduğu:** Arka planda üretilen `pdf | xlsx` rapor kuyruk kaydı (`sirada | isleniyor | tamamlandi | basarisiz`).
- **Ne işe yaradığı:** Büyük dönem raporlarının ve KMK defterlerinin uygulamanın donmadan üretilmesini sağlar.
- **Uygulamamız açısından ne ifade ettiği:** PDF'lerde `TL`, `Sayfa X / Y`, `Europe/Istanbul` tarihi ve QR kodu bulunur; CSV hücreleri Formula Injection korumalıdır.
- **Diğer kavramlarla ilişkisi:** `Yapı`, `Denetçi`, `Yönetici` ve `V4 Signed URL` ile bağlantılıdır.

### KVKK Talebi (`kvkk_talepleri`)
- **Kategori:** Sistem, Güvenlik & Altyapı
- **Ne olduğu:** Kullanıcının veri dışa aktarma (`export`) veya silme/anonimleştirme (`erase`) başvurusu.
- **Ne işe yaradığı:** Yasal veri sahibi haklarını izlenebilir şekilde yerine getirir.
- **Uygulamamız açısından ne ifade ettiği:** Finansal/hukuki zorunlu kayıtlar silinmez; anonimleştirme/saklama dengesiyle yürütülür ve denetim izine loglanır.
- **Diğer kavramlarla ilişkisi:** `Kişi`, `Kişi Hassas Veri`, `Sistem Yöneticisi` ve `Denetim Kaydı` ile bağlantılıdır.

### Cron Çalışma Logu (`cron_calisma_log`)
- **Kategori:** Sistem, Güvenlik & Altyapı
- **Ne olduğu:** Gece faiz, periyodik tahakkuk, mutabakat ve bildirim görevlerinin çalışma sonucu (`calisiyor | tamamlandi | kismiBasarili | basarisiz`).
- **Ne işe yaradığı:** Sessiz arka plan hatalarını görünür kılar.
- **Uygulamamız açısından ne ifade ettiği:** `Sistem Yöneticisi` `/sistem/izleme` ekranından takip eder.
- **Diğer kavramlarla ilişkisi:** `Gecikme Faizi`, `Periyodik Tahakkuk Şablonu` ve `Mutabakat Uyarısı` ile bağlantılıdır.

### Magic-Byte Doğrulama & V4 Signed URL
- **Kategori:** Sistem, Güvenlik & Altyapı
- **Ne olduğu:** Yüklenen dosyanın ilk `16 bayt`ından gerçek tipinin (`PDF/PNG/JPEG/WEBP`) doğrulanması ve `15 dk` (`900 sn`) süreli geçici indirme bağlantısı.
- **Ne işe yaradığı:** Sahte uzantılı zararlı dosya yüklemelerini ve kalıcı açık belge linklerini engeller.
- **Uygulamamız açısından ne ifade ettiği:** `storage.rules` doğrudan okumaya kapalıdır (`allow read: if false`); her belge Edge Function'dan geçer.
- **Diğer kavramlarla ilişkisi:** `Ödeme Bildirimi (Dekont)`, `Belge Arşivi`, `Karar Defteri` ve `Rapor İşi` ile bağlantılıdır.
