# 09 — İdeal KMK Muhatabı: Uçtan Uca Kullanım Senaryoları (Kapsamlı Envanter)

> **Amaç:** Bu belge, **Bizim Blok** uygulamasının "en ideal versiyonunda" gerçek hayatta karşılaşabileceği **19 farklı kullanıcı tipinin** en basit günlük ihtiyacından en karmaşık hukuki, mali, operasyonel ve kriz senaryolarına kadar tüm beklentilerini eksiksiz listeler. Senaryolar arayüz butonlarına göre değil; **kullanıcının gerçek hayattaki problemi, sorumluluğu, riski ve ideal çözüm beklentisi** odağında kurgulanmıştır.
>
> **Kullanım:** Her satırın başındaki işaretlenmemiş onay kutusu (`- [ ]`), ürün doğrulama, gap analizi (eksik özellik tespiti), kabul testi (UAT), regresyon ve yol haritası önceliklendirmesi için kullanılır.
>
> **Temel Finansal İlke — `Tahakkuk → Tahsilat/Ödeme`:** Her para hareketi yolculuğuna **`Tahakkuk (açık)`** olarak başlar.
> - **Kademeli akış:** Aidat, fatura ve periyodik gelir/giderler önce **`açık tahakkuk`** olarak doğar (henüz ödeme/tahsilat olmamış demektir). Ödeme veya tahsilat gerçekleştiğinde ilgili tahakkuka bağlanır; tam ödendiğinde tahakkuk **`kapalı`** duruma geçer, kısmi ödemede kalan bakiye nedeniyle **`açık`** kalır.
> - **Eşzamanlı kayıt:** Yönetici bir masraf/gider (veya gelir) eklerken doğrudan *"ödendi / tahsil edildi"* olarak işaretlerse sistemde aynı anda hem **`kapalı tahakkuk`** hem de ona bağlı **ödeme/tahsilat** kaydı oluşur.
> - **Tahakkuku henüz oluşmamış para girişi:** Erken/peşin ödeme veya açık borcu aşan fazla ödeme doğrudan açık tahakkuksuz havada bırakılmaz; **avans havuzuna** alınır ve ilgili tahakkuk doğdukça mahsup edilerek kapatılır.

---

## İçindekiler

1. [Yeni Yönetici Kaydı, Giriş & Davet Sahiplenme (`rolsüz` / İlk Erişim)](#1-yeni-yönetici-kaydı-giriş--davet-sahiplenme-rolsüz--ilk-erişim)
2. [Apartman / Site Yöneticisi (`yonetici`)](#2-apartman--site-yöneticisi-yonetici)
3. [Harici Yönetilen Blok Yöneticisi (`topluYapi` Altı Bağımsız Blok)](#3-harici-yönetilen-blok-yöneticisi-topluyapi-altı-bağımsız-blok)
4. [Eski Yönetici (`eski yönetici`)](#4-eski-yönetici-eski-yönetici)
5. [Profesyonel Yönetim Firması Yöneticisi (`organizasyonYoneticisi`)](#5-profesyonel-yönetim-firması-yöneticisi-organizasyon-yöneticisi)
6. [Platform / Sistem Yöneticisi (`sistemYoneticisi`)](#6-platform--sistem-yöneticisi-sistem-yöneticisi)
7. [Bağımsız Denetçi / Denetim Kurulu (`denetci` — KMK m. 41)](#7-bağımsız-denetçi--denetim-kurulu-denetci--kmk-m-41)
8. [Blok Temsilcisi / Temsilciler Kurulu (`temsilci`)](#8-blok-temsilcisi--temsilciler-kurulu-temsilci)
9. [Kat Maliki (`malik`)](#9-kat-maliki-malik)
10. [Kiracı (`kiraci`)](#10-kiraci-kiraci)
11. [Ayrılan Malik (`ayrılan malik`)](#11-ayrılan-malik-ayrılan-malik)
12. [Ayrılan Kiracı (`ayrılan kiraci`)](#12-ayrılan-kiraci-ayrılan-kiraci)
13. [Hane Halkı / Aile Bireyi (`sakin`)](#13-hane-halkı--aile-bireyi-sakin)
14. [Personel / Kapıcı / Teknik / Temizlik / Güvenlik / Danışma (`personel`)](#14-personel--kapıcı--teknik--temizlik--güvenlik--danışma-personel)
15. [Tedarikçi / Bakım Firması / Esnaf (`tedarikci`)](#15-tedarikçi--bakım-firması--esnaf-tedarikci)
16. [Avukat / Hukuk Müşaviri (`avukat`)](#16-avukat--hukuk-müşaviri-avukat)
17. [Genel Kurul Vekili (`vekil`)](#17-genel-kurul-vekili-vekil)
18. [Ziyaretçi / Kurye / Misafir / Dış Taraflar & Resmi Denetim](#18-ziyaretçi--kurye--misafir--dış-taraflar--resmi-denetim)
19. [Çoklu Rol, Çıkar Çatışması ve Gerçek Hayat Kriz Senaryoları](#19-çoklu-rol-çıkar-çatışması-ve-gerçek-hayat-kriz-senaryoları)

---

## 1. Yeni Yönetici Kaydı, Giriş & Davet Sahiplenme (`rolsüz` / İlk Erişim)

> **Kesin Ürün Kararı — Kapalı Kayıt Modeli:** Uygulama kayıtsız kullanıcılara kapalıdır; oturumu olmayan kişi yalnızca **Giriş** ve **Yönetici Kayıt** ekranlarını görebilir (kayıtsız kullanıcı = yeni kullanıcı). **Kendi kendine kayıt olabilen tek kullanıcı tipi yöneticilerdir** (bireysel apartman/site yöneticisi veya profesyonel yönetim firması). Malik, kiracı, sakin, denetçi, temsilci, personel, avukat ve vekil gibi diğer tüm tipler önce yönetici tarafından gerçek hayat nesnesi olarak sisteme eklenir, istendiğinde davet linkiyle kullanıcıya dönüştürülür. *(Tedarikçiler ileride aynı veritabanını kullanan ayrı bir web platformundan kayıt olabilecektir; benzer şekilde B2B dizin mantığında avukat/SMMM kendi kendine kaydı da gelecekte yalnızca o ayrı platformda değerlendirilebilir. Bireysel malik/kiracıya açık kayıt, yapı eşleşme karmaşası ve sahte sahiplik riski nedeniyle bilinçli olarak kapalı tutulur.)*

### Giriş Ekranı, Yönlendirme ve Tema
- [x] Uygulamayı kayıtsız açtığında başka hiçbir ekranı göremeden doğrudan sade ve güven veren giriş ekranıyla karşılaşmak; yeni yönetici adaylarının tek dokunuşla kayıt akışına geçebilmesi.
- [x] Uygulamanın cihazın sistem tema ayarına göre otomatik **karanlık mod (`dark mode`)** veya **aydınlık mod (`light mode`)** ile açılması; kullanıcının isterse uygulama içinden tema tercihini (sistem / açık / koyu) değiştirebilmesi.
- [x] Giriş ekranına yanlışlıkla gelen henüz kullanıcımız olmayan kişilerin (malik, kiracı, sakin, personel vb.) net biçimde bilgilendirilip doğru yola yönlendirilmesi: *"Hesabınız yöneticiniz tarafından davet linki ile oluşturulur"* açıklaması ve **"Davet linkim var / Kod gir"** seçeneği.
- [x] Yöneticisi henüz Bizim Blok kullanmayan bir malik veya kiracının, kayıt olmaya çalışıp çıkmaza girmek yerine isterse yöneticisine gönderebileceği hazır bilgi/öneri mesajını veya paylaşılabilir tanıtım bağlantısını alabilmesi.
- [x] Tedarikçi olarak giriş/kayıt arayan firmalara ana uygulama yerine ileride açılacak tedarikçi web platformuna (veya *"Yöneticinizin sizi davet etmesi gerekir"* bilgisine) dair açık yönlendirme gösterilmesi.
- [x] Giriş ekranından çıkmadan uygulamanın apartman/site yöneticisine neler kazandırdığını (şeffaflık, zamandan tasarruf, KMK uyumu) kısa ve teknik jargonsuz bir özetle görebilmek.
- [ ] Şifresini unuttuğunda güvenli sıfırlama bağlantısı/kodu almak; eski şifresini bilen birinin aktif oturumlarda kalmamasını garantilemek.
- [x] Telefon numarasını kaybetmiş veya numarasını değiştirmiş bir kullanıcının kimliğini doğrulayarak yeni numarasıyla hesabını kurtarabilmesi.
- [x] İlk giriş sırasında kötü internet bağlantısı veya sunucu kesintisi yaşanırsa teknik hata kodu yerine anlaşılır Türkçe uyarı ve "Tekrar Dene" yolu görmek.
- [x] Kullanılan uygulama sürümü artık güvenlik nedeniyle desteklenmiyorsa net bir güncelleme yönlendirmesi alıp veri kaybı yaşamamak.

### Yönetici Kayıt ve Hazır Başlangıç (Akıllı Onboarding)
- [x] Bireysel apartman/site yöneticisi veya profesyonel yönetim firması olarak telefon numarası (`+90` öneki hazır) veya e-posta adresiyle sürtünmesiz kayıt olmak; SMS gecikirse bekleme süresini, tekrar gönder seçeneğini ve alternatif e-posta yolunu görmek.
- [x] Yurt dışında yaşayan (gurbetçi/yabancı) bir yönetici olarak yabancı telefon veya yalnızca e-posta ile kayıt olup uygulamayı Türkiye saatiyle doğru tarihlerde kullanabilmek.
- [ ] Google/Apple ile hızlı kayıt/giriş yaparken mevcut e-posta hesabıyla çakışma oluşursa tek ve güvenli hesapta birleşmek.
- [x] Kayıt sırasında **"Bireysel yönetici miyim, profesyonel yönetim firması mıyım?"** ayrımını seçerek kendisine en uygun kurulum akışına yönlendirilmek.
- [x] Kayıt sihirbazında yönettiği yapı/yapıların özelliklerini (tek apartman, çok bloklu site, blokların tamamını mı yönetiyor yoksa harici yönetilen bloklar var mı, karma/dükkan var mı, merkezi ısıtma/sayaç, personel, güvenlik/ortak alan vb.) birkaç kolay seçimle belirleyip hazır kurulum almak.
- [x] Kayıt tamamlandığında yöneteceği bina/binaların, varsayılan cüzdanların (teknik `genel` cüzdan + varsayılan banka/nakit cüzdanı), başlangıç dönem/işletme projesi iskeletinin ve gerekli arka plan zamanlanmış işlerinin (`pg_cron` ilişkileri) **ekstra teknik ayara gerek kalmadan hazır ve çalışır** olması.
- [x] Çok bloklu veya birden fazla apartmanı olan yöneticinin kurulumda aynı yapıları tek seferde tanımlayıp ilk günden düzenli çalışmaya başlayabilmesi.

### KVKK, Gizlilik Onay Kilidi ve Güvenlik
- [x] Kayıt aşamasında KVKK aydınlatma metnini, gizlilik politikasını ve kullanım koşullarını sade ve okunabilir Türkçe ile görmek.
- [x] **Gizlilik ve KVKK kullanım koşullarını onaylamayan yeni kullanıcının kaydının aktifleşmemesi ve onaylayana kadar sisteme giriş yapamaması** (hukuki zorunluluk kilidi).
- [x] Zorunlu KVKK/kullanım koşulu onayı ile isteğe bağlı ticari ileti/pazarlama rızasının ayrı tutulması; **pazarlama izni vermese de uygulamayı tam kapasite kullanabilmek**.
- [x] Yanlışlıkla kayıt başlattıysa veya denemeyi bıraktıysa hiçbir yere mail atmadan uygulama içinden hesabını ve kişisel verilerini kalıcı olarak silebilmek.
- [x] Şüpheli veya tanımadığı bir e-postadan gelen sahte bağlantıya karşı resmi alan adı ve doğrulama ipuçlarıyla güvenle hareket etmek.
- [x] Web, iOS ve Android cihazlardan aynı hesapla giriş yaptığında tüm bilgilerin ve tema tercihinin anında tutarlı görünmesi.

### Davet Doğrulama ve Mevcut Nesnenin Kullanıcıya Dönüşmesi
- [x] Yönetici tarafından önce gerçek hayat nesnesi olarak (ad, iletişim, daire/rol) eklenen malik, kiracı, sakin, denetçi, temsilci, personel, avukat veya vekilin, davet linkine tıkladığında doğrudan doğru yapı ve role bağlanarak kullanıcıya dönüşmesi.
- [x] Yanlış daireye veya yanlış kişiye gönderilmiş bir daveti fark ettiğinde daveti reddedip yöneticinin anında haberdar olmasını sağlamak.
- [x] Davet kodunun süresi dolmuşsa, daha önce kullanılmışsa veya iptal edilmişse net bir açıklama görmek ve yöneticiden yeni davet isteyebilmek.
- [x] Bir daireye hem malik hem kiracı olarak ayrı ayrı davet geldiyse rollerin karışmadan tek profilde doğru şekilde eşleşmesi.
- [x] Daha önce yöneticinin telefon numarasıyla deftere kaydettiği eski borç/tahsilat geçmişinin, kullanıcı davet linkiyle sisteme ilk kez girdiğinde otomatik ve hatasız kendi hesabına bağlanması.
- [x] Aynı kullanıcının kazara iki farklı telefon/e-posta ile iki ayrı hesap açması durumunda veri kaybı ve başkalarının kaydına karışma olmadan hesaplarını birleştirebilmesi.
- [x] Davet kodunu başkasının ele geçirmesini önlemek için hatalı deneme sınırlandırması (rate-limit) ve tek kullanımlık doğrulama beklentisi.
- [x] Görme zorluğu yaşayan veya büyütülmüş yazı tipi / ekran okuyucu kullanan davetlinin/yöneticinin hiçbir metnin taşmadan ve kaybolmadan okunabilmesi.

---

## 2. Apartman / Site Yöneticisi (`yonetici`)

### 2.1. Kurulum, Yapı ve Bağımsız Bölüm Envanteri
- [x] **Dengeli ve ilk kez yöneticilik yapan dostu kurulum:** Tek apartman (`anaYapi`), çok bloklu site (`topluYapi`), dükkanlı iş hanı/pasaj veya müstakil villa sitesini **hız uğruna kritik detayları feda etmeden, ama kullanıcıyı da gereksiz teknik formlara boğmadan**, doğru sorular ve akıllı seçeneklendirmelerle adım adım kurmak.
- [x] İlk kurulum sırasında zorunlu çekirdek bilgileri (yapı tipi, blok/daire yapısı, temel hesap/cüzdan, aidat düzeni) hemen tamamlamak; kalan ayrıntıları (eklentiler, ortak alanlar, demirbaşlar, resmi bilgiler, yönetim planı muafiyetleri vb.) ise "sonra tamamla" olarak işaretleyip yönlendirici hatırlatmalarla eksiksiz bitirmek.
- [x] Çok bloklu site kurarken "tüm blokları da ben yönetiyorum" ile "bazı bloklar harici yönetim altında" ayrımını ilk anda doğru yapılandırıp veri sızıntısını önlemek.
- [x] Blok başına bölüm sayısını tek seferde üretmek; ardından daire, dubleks, çatı katı, dükkan, ofis, depo, otopark gibi farklı bölüm tiplerini ayırt etmek.
- [x] Kapı numarası, kat, cephe, net/brüt metrekare, arsa payı (pay/payda) ve tapu bilgilerini girmek; toplam arsa payı tutarsızlığında (ör. pay toplamı paydadan farklıysa) anında uyarı almak.
- [x] Mevcut bir Excel/CSV sakin-borç-bölüm listesini sisteme aktarırken yükleme öncesi önizleme (dry-run) görmek; eksik telefon, mükerrer daire, hatalı arsa payı ve geçersiz tutar satırlarını tek tek düzeltip hatasız içeri almak.
- [x] Yeni kurulan veya devralınan bir apartmanda açılış bakiyelerini (kasa, banka, her dairenin devir borcu/alacağı, tedarikçi borcu) tarih belirterek sisteme eksiksiz girmek.
- [x] Daireye özel eklentileri (tahsisli otopark no, kapalı garaj, depo/kömürlük no, elektrikli araç şarj soketi) kaydetmek.
- [x] Ortak alanları (asansör, kazan dairesi, hidrofor, jeneratör, çatı, otopark, havuz, spor salonu, toplantı salonu, sığınak, bahçe, çocuk parkı, misafirhane) demirbaş envanteriyle (marka, model, seri no, garanti bitişi, satın alma tarihi) kaydetmek.
- [x] Yapıya ait resmi bilgileri (resmi unvan, vergi kimlik no, vergi dairesi, açık adres, SGK işyeri sicil no, yönetim planı tarihi, MERSİS/e-tebligat bilgileri) tek kaynakta tutup tüm resmi belgelerde otomatik kullanmak.
- [x] Yapının banka hesaplarını (vadesiz işletme, demirbaş/yatırım fonu, ısıtma fonu, personel kıdem fonu, vadeli hesap), nakit kasasını ve varsa kredi kartı/POS hesaplarını ayrı ayrı tanımlamak.
- [x] Sistemin muhasebe dengesi için kullandığı teknik/dahili hesapların kasa toplamlarını şişirmeden görünmez kalmasını beklemek.
- [x] Aynı ada sahip farklı bloklarda veya birleştirilmiş/bölünmüş iki dairede (ör. 14+15 nolu dairelerin birleştirilmesi) geçmiş muhasebe izini bozmadan bölüm yapısını güncelleyebilmek.
- [x] Yönetim planındaki özel muafiyetleri (ör. zemin kat dükkanların asansör giderine katılmaması, bahçe katının belirli bakım giderlerinden muafiyeti) tanımlayıp aidat dağıtımında otomatik uygulamak.

### 2.2. Sakin, Malik, Kiracı, Hissedar ve Rol Yönetimi
- [x] Her bağımsız bölüme tekil malik, birden fazla hisseli malik (hisse oranlarıyla), kiracı ve birlikte yaşayan hane halkını ayrı rollerle ve başlangıç/bitiş tarihleriyle atamak.
- [x] Kiracılı bir dairede varsayılan borç sorumlusu maliki ve iletişim kurulacak kişiyi ayrı ayrı belirlemek; malikin iletişim bilgisi yoksa kiracıya yanlışlıkla malik demirbaş borcu düşmesini önlemek.
- [x] Daireye yeni kiracı taşındığında eski kiracının çıkış tarihini kapatmak, son okuma ve bakiye temiz belgesini oluşturmak, yeni kiracıyı temiz dönemle başlatmak.
- [x] Daire satıldığında eski malikin çıkışını, tapu devir tarihini ve yeni malikin girişini kaydetmek; eski malikin dönemine ait borçların yeni malikin ekranına yanlışlıkla yansımamasını sağlamak.
- [x] Hane halkı üyelerini (eş, çocuk, yaşlı ebeveyn, yardımcı) mali bilgilere erişemeyecek şekilde yalnızca duyuru/talep/güvenlik kapsamıyla eklemek.
- [x] Birden fazla dairesi veya dükkanı olan bir yatırımcı maliki tek kişi kartında toplayıp tüm bölümlerindeki toplam sorumluluğunu görmek.
- [x] Boş/oturulmayan daireleri işaretleyip tüm sorumluluğun otomatik olarak kat malikinde toplanmasını sağlamak; boş dairede olağandışı tüketim (sızıntı şüphesi) varsa fark etmek.
- [ ] İletişim bilgisi (telefon/e-posta) olmayan, teknoloji kullanmayan ileri yaştaki sakinlerin kayıtlarını çevrimdışı da takip edip basılı bildirim/WhatsApp üzerinden yürütmek.
- [x] Yöneticilik yardımıcısı, denetçi, blok temsilcisi, kapıcı, teknik personel, temizlik, güvenlik, tedarikçi ve avukatı en az yetki ilkesiyle doğru rollerde atamak.
- [x] Aynı yapıda hem yönetici hem denetçi olamayacağı gibi yasal görevler ayrılığı (SoD) ihlallerinde sistem tarafından anında uyarılıp engellenmek.
- [x] Sakinin telefon numarası değiştiğinde eski numarayla kalan davetleri iptal edip tek kişi kartında güncellemek; çift kişi kartı oluşursa birleştirmek.
- [x] Evcil hayvan, araç plakaları, acil durumda aranacak yakın bilgisi, kan grubu/özel sağlık desteği ihtiyacı (yalnızca gönüllü beyan ve sıkı gizlilikle) gibi hayati bina bilgilerini yönetmek.
- [x] Kiracı veya malik taşınma gününde asansör kullanım/depozito/saat kuralı talebini onaylayıp hasar kontrolü yapmak.
- [x] Tüm daire sakinlerinin davet kabul oranını görmek; henüz sisteme girmemiş olanlara tek tek veya toplu hatırlatma daveti göndermek.

### 2.3. İşletme Projesi (Bütçe) ve Finansal Planlama
- [x] Yıllık veya dönemlik KMK uyumlu İşletme Projesi oluşturmak; tüm tahmini gelir ve gider kalemlerini (personel, SGK, kıdem fonu, elektrik, su, doğalgaz, asansör, temizlik, bahçe, sigorta, bakım-onarım, yönetim, hukuk, beklenmedik gider karşılığı) ayrıntılı planlamak.
- [x] Geçen yılın gerçekleşen giderlerini enflasyon/zam oranlarıyla baz alıp yeni yılın işletme projesini dakikalar içinde taslak olarak hazırlamak.
- [x] İşletme projesi taslağını genel kurul öncesi tüm kat maliklerine şeffafça sunmak; varsa itirazları ve 7 günlük yasal kesinleşme sürecini takip etmek.
- [x] Onaylanmış bütçenin yanında yıl içi gerçek harcamaları kalem kalem canlı karşılaştırmak; bir kalem bütçenin %80'ini veya %100'ünü geçtiğinde erken uyarı almak.
- [x] Beklenmedik yüksek gider (çatı uçması, pompa yanması, asansör motoru arızası) için ek bütçe veya yedek akçe kullanımını gerekçesi ve karar numarasıyla planlamak.
- [x] İşletme bütçesi ile yatırım/demirbaş fonunu (mantolama, boya, asansör revizyonu, güneş paneli) birbirinden tamamen ayrı tutup fon parasının günlük giderlere karışmasını engellemek.
- [x] Personel kıdem tazminatı karşılık fonunu her ay düzenli ayırıp yıllar sonra çıkacak toplu tazminat krizini önlemek.
- [x] Faiz/vadeli mevduat gelirlerini, ortak alan kira gelirlerini (baz istasyonu, reklam panosu, dükkan, otopark), sigorta tazminatlarını ve hurda/atık satışlarını bütçe dışı gelir kalemi olarak doğru sınıflandırmak.
- [x] Aylık nakit akışı tahmini (önümüzdeki 3 ayda beklenen tahsilatlar vs zorunlu ödemeler) görerek maaş veya elektrik faturası gününde kasada nakit sıkıntısı yaşama riskini önceden görmek.
- [x] Bütçe revizyonu yapıldığında eski bütçe sürümünün silinmeden tarihçede saklanmasını ve kimin hangi kararla revize ettiğinin görünmesini sağlamak.

### 2.4. Aidat, Tahakkuk, Ek Bütçe ve Sayaç/Tüketim Dağıtımı
- [x] Toplu aylık aidat borçlandırmasını tek işlemde tüm dairelere veya yalnızca seçili bloğa/bölüm tipine göre oluşturmak.
- [x] Dağıtım yöntemini kalem bazında seçmek: eşit, arsa payına göre, net/brüt metrekareye göre, oda/sakin sayısına göre veya karma dağıtım.
- [x] Kuruş bölünememesi nedeniyle oluşan artan/eksilen kuruşların (yuvarlama farkı) toplam borcu 1 kuruş bile saptırmadan adil biçimde dağıtıldığını görmek ve işlem öncesi canlı önizleme almak.
- [x] Muaf daireleri (ör. asansör giderinden muaf zemin dükkan) dağıtım şablonunda kalıcı tanımlayıp her ay tekrar manuel düzeltmekten kurtulmak.
- [x] Hatalı açılmış bir toplu borçlandırmayı (ör. yanlış ay veya yanlış tutar) tek tek uğraşmadan toplu ters kayıtla geri alabilmek.
- [x] Her ay aynı günde tekrarlanan periyodik tahakkuk şablonları kurmak (aylık aidat, yakıt avansı, otopark bedeli, dükkan kirası, demirbaş taksiti) ve tatil günlerinde davranışını belirlemek.
- [x] Taksitlendirilmiş büyük projeleri (ör. 12 taksit mantolama, 6 taksit asansör) her daire için ayrı taksit planıyla oluşturup vade takibini otomatikleştirmek.
- [x] Merkezi ısıtma (kalorimetre/payölçer), sıcak su veya süzme su/elektrik faturalarını %30 ortak alan + %70 tüketim (veya yasal yönetmelik oranları) kuralıyla otomatik dağıtmak.
- [x] Sayaç okumalarını toplu CSV/Excel ile içeri alırken önceki aya göre aşırı sapma gösteren (ör. 10 kat artış = sızıntı şüphesi, negatif tüketim = hatalı giriş, sıfır tüketim = bozuk sayaç) satırlarda uyarı almak.
- [x] Tek bir daireye özel borç veya gelir yazmak: otopark kumandası, kart bedeli, ortak alana verilen hasar, izinsiz taşınma cezası, eski dönem farkı vb.
- [x] Demirbaş/yatırım giderlerinin otomatik olarak `malik` sorumluluğuna, işletme/tüketim giderlerinin ise varsa aktif `kiraci` sorumluluğuna yazılmasını sağlamak.
- [x] Daire ay ortasında el değiştirdiğinde veya kiracı girdiğinde/çıktığında o ayın aidatını gün bazında (kıstelyevm) iki taraf arasında hatasız bölmek.
- [x] Daire sahibinin talebi üzerine peşin yıllık aidat ödemesi (erken ödeme indirimi karar varsa) yapıldığında tutarı önce **avans / ön ödeme** olarak tutup, her ay **`açık tahakkuk`** doğdukça otomatik mahsup ederek kapatmak.
- [x] Üst site yönetimi olarak harici yönetilen alt bloklara ortak hizmet bedellerini blok bazında iç tahakkuk olarak yansıtmak.

### 2.5. Tahsilat, Dekont, Banka Ekstresi, Sanal POS ve Avans
- [x] Nakit, havale/EFT, kredi kartı veya otomatik ödeme ile gelen bir tahsilatı saniyeler içinde ilgili **`açık tahakkuk`**a bağlayarak (tam ödendiyse tahakkuku **`kapalı`** duruma geçirip) doğru cüzdana (kasa/banka/fon) işlemek; açık tahakkuku henüz yoksa tutarı avans havuzuna almak veya önce tahakkuk oluşturup eşzamanlı kapatmak.
- [x] Yönetici olarak bizzat kaydettiği ödemenin gereksiz yere tekrar kendi onayına düşmeden anında onaylanıp deftere yansımasını sağlamak.
- [x] Ödemesi tek seferde yapılan ama birden fazla ayı/borcu kapatan tahsilatı en eski vadeden (FIFO), en yüksek faizden veya yöneticinin seçtiği özel sırayla dağıtmak.
- [x] Kısmi ödemeyi kabul edip anapara, gecikme tazminatı ve icra/temerrüt faizinden yasal önceliğe göre ne kadar düştüğünü anlık görmek; kalan bakiye nedeniyle tahakkukun **`açık`** kaldığını net takip etmek.
- [x] Sakinlerin yüklediği havale/EFT dekontlarını tek ekranda önizleyip tutar/tarih/gönderen kontrolüyle onaylamak veya gerekçe belirterek (okunaksız, eksik tutar, yanlış hesap, mükerrer) reddetmek.
- [x] Daha önce yüklenmiş veya başka bir ödemede kullanılmış aynı dekontun tekrar onaylanmasını otomatik engellemek.
- [x] PDF, PNG, JPEG, WEBP görünümlü ama aslında zararlı/bozuk dosya yüklemelerine karşı sistem tarafından otomatik korunmak.
- [x] Bankadan indirilen hesap hareketi ekstresini (CSV/Excel/MT940 vb. Türk bankası formatlarıyla) içeri alıp gelen ödemeleri isim, IBAN, daire no, açıklama veya tutar üzerinden otomatik eşleştirmek.
- [x] Banka açıklamasında daire numarası yazmayan ("Eşimin hesabından gönderdim", "Aidata mahsuben") ödemeleri akıllı öneriyle eşleştirip tek tıkla onaylamak.
- [x] Banka ekstresindeki banka masrafı, stopaj, POS kesintisi veya kendi hesaplar arası virman satırlarını "yok say" veya uygun kategoriyle sınıflandırıp çift kayıt önlemek.
- [x] Bankanın aynı satırı iki farklı ekstre yüklemesinde tekrar göndermesi durumunda satır imzası kontrolüyle mükerrer girişi önlemek.
- [ ] Sanal POS (online kredi kartı) altyapısını kurmak, komisyon kuralını belirlemek, başarılı ödemelerin otomatik daire borcundan düşmesini ve başarısız/iptal/iade (chargeback) işlemlerinin şeffafça işlenmesini sağlamak.
- [x] Fazla ödeme yapan dairenin artan parasını (avans havuzu) güvenli biçimde saklamak, sonraki aidattan otomatik veya onaylı mahsup etmek, daire sahibi isterse IBAN'a belgeli iade etmek.
- [x] Aynı borcu yanlışlıkla iki kez ödeyen sakine fazla tutarı avansa aktarmak veya iade etmek.
- [x] Kasa ile banka veya işletme hesabı ile demirbaş fonu arasında virman/transfer yaparken her iki hesabın bakiyesinin aynı anda atomik güncellenmesini garantilemek.
- [x] Elde toplanan nakit aidatları bankaya yatırırken "kasa → banka" transferiyle gerçek nakit izini eksiksiz belgelemek.
- [ ] Tahsilat anında sakine otomatik SMS/e-posta/push veya WhatsApp paylaşılabilir resmi tahsilat makbuzu üretmek.

### 2.6. Gider, Fatura, Tedarikçi, Personel ve Yasal Ödemeler
- [x] Küçük veya rutin giderleri (nalbur, kırtasiye, temizlik malzemesi, acil tamir) tek akışta **"Gider Kaydet ve Öde"** ile ekleyerek sistemde aynı anda hem **`kapalı tahakkuk`** hem de ona bağlı **ödeme** kaydının fatura/fiş fotoğrafıyla birlikte oluşmasını sağlamak.
- [x] Vadeli faturaları (elektrik, su, doğalgaz, internet, asansör aylık bakımı) önce **`açık` gider tahakkuku** olarak kaydedip vade tarihinde ödemeyi işleyerek tahakkuku **`kapalı`** duruma getirmek; böylece "beklenen ödemeler" listesini güncel tutmak.
- [x] Ödenmemiş/gecikmiş tedarikçi faturalarını ve yaklaşan fatura vadelerini önceden görüp elektrik/su/asansör kesintisi riskini sıfırlamak.
- [x] Aynı fatura numarası ve tedarikçiden gelen mükerrer faturanın yanlışlıkla iki kez ödenmesini engellemek.
- [x] Büyük bir bakım/onarım işini (ör. dış cephe boyama) tedarikçi sözleşmesine bağlayıp hakediş/taksit/teminat kesintisi/stopaj takibiyle yönetmek.
- [x] Yapılan bir giderin hangi ortak alana, hangi arıza talebine veya hangi genel kurul kararına dayandığını birbirine bağlamak.
- [x] Bir gideri birden fazla blok veya fon arasında paylaştırmak (ör. ortak bahçe aydınlatma faturasının A ve B bloğa bölünmesi).
- [x] Tedarikçiden alınan birden fazla teklifi (en az 3 teklif kuralı) arşivleyip seçim gerekçesini denetçi ve genel kurula kanıtlamak.
- [ ] Kapıcı/personel maaşını, fazla mesaiyi, yol/yemek yardımını, avansını, SGK primini ve muhtasar/stopaj ödemelerini her dönem önce **`açık` gider tahakkuku**, ödendiğinde ise **`kapalı` tahakkuk + ödeme** olarak düzenli takip etmek.
- [x] Personel yıllık izin, rapor, bayram mesaisi ve kıdem/ihbar tazminatı yükümlülüklerini önceden görüp bütçe ayırmak.
- [x] İade alınan bir malzeme veya iptal edilen hizmet için tedarikçiden gelen para iadesini muhasebe izini bozmadan **ters tahakkuk veya bağlı iade tahsilatı** ile doğru kapatmak.

### 2.7. Muhasebe Bütünlüğü, Kontrollü Düzeltme ve Faiz
- [x] Hiçbir finansal kaydın kalıcı silinmediğini; yapılan her hatanın muhasebe izini koruyan **ters kayıt** veya **kontrollü düzeltme** ile çözüldüğünü bilmek.
- [x] Yanlış cüzdana, yanlış tarihe, yanlış ödeme yöntemine veya yanlış tutara işlenmiş gerçek bir tahsilatı kronolojik sırayı bozmadan (replay) düzeltmek ve eski/yeni farkın denetim kaydına düşmesini sağlamak.
- [x] Geciken aidatlara KMK uyarınca aylık yasal gecikme tazminatı (faiz) hesaplatmak; tatil günleri ve vade sınırlarında tutarlı takvim günü esası uygulamak.
- [x] Genel kurul kararı veya yönetici sulh yetkisi kapsamında faiz indirimi/affı uygularken karar numarası, gerekçe ve indirim tutarını belgeli kaydetmek.
- [x] Bir ödemeyi silmek/geri almak istediğinde sistemin bağlı tahakkuk, cüzdan ve bütçe etkilerini otomatik ve eksiksiz geri sarmasını beklemek.
- [x] Dairelerin toplam borcu, kasa+banka bakiyesi, avans havuzu toplamı ve bütçe gerçekleşmesi arasında 1 kuruşluk dahi tutarsızlık oluşursa bunu otomatik yakalayıp kaynağını görmek.
- [x] Aynı cüzdan veya aynı daire üzerinde iki kişinin eşzamanlı işlem yapması halinde bakiyenin asla bozulmaması veya çift tahsilat olmaması.
- [x] Ay sonu kasa/banka sayımı yapıp fiziki nakit ve banka ekstre bakiyesiyle sistem bakiyesini karşılaştırıp mutabakat notu düşmek.

### 2.8. Borç Takibi, İhtar, Uzlaşma, İcra ve Dava Yönetimi
- [x] Gecikmiş borçluları gecikme gün sayısına (1–30, 31–60, 61–90, 90+ gün), tutara, bloğa ve sorumlu tipine (malik/kiracı) göre önceliklendirmek.
- [ ] Gecikme büyümeden nazik hatırlatma (WhatsApp hazır metni, SMS, e-posta, push) göndermek; İYS izni/ret durumu olanlara yasal kurala uymak.
- [x] Borçlunun ödeme güçlüğü çekmesi halinde yazılı taksitlendirme/ödeme taahhüdü planı oluşturup taahhüde uyum durumunu izlemek.
- [x] İcra öncesi yasal ihtarname sürecini (noter/iadeli taahhütlü/e-tebligat bilgisi ve tarihiyle) kayıt altına almak.
- [x] Avukata devredilmek üzere anapara, işleyen faiz, kısmi ödemeler, ihtar tarihleri ve dayanak genel kurul/işletme projesi kararlarını içeren eksiksiz icra dökümü ve resmi PDF paket üretmek.
- [x] Dava/icra önerisini avukata iletmek; avukatın onay/ret/eksik belge taleplerini aynı dosya üzerinde takip etmek.
- [x] Avukatın dosyaya girdiği harç, tebligat, bilirkişi ve vekalet ücreti masraflarını belgesiyle inceleyip onaylamak veya reddetmek.
- [x] Borçlu icra dairesine ödeme yaptığında faizin ve icra masrafının eksiksiz kapatılmasını, dosyanın kapanış durumunda faizin otomatik durmasını sağlamak.
- [x] İtirazın iptali veya diğer davaları (ortak alana müdahalenin men'i, komşuluk hukuku, tedarikçi ayıplı iş davası, işçi alacağı davası) da aynı hukuk takip modülünde arşivlemek.
- [x] Müteselsil sorumluluk nedeniyle kiracının ödemediği borçlarda hem kiracıya hem kat malikine eşzamanlı ve hukuka uygun bildirim süreci yürütmek.

### 2.9. Genel Kurul, Hazirun, Vekaletname ve Karar Defteri
- [x] Yıllık olağan veya acil olağanüstü genel kurul çağrısını KMK'daki asgari tebliğ süresine uygun şekilde hazırlamak; 1. ve 2. toplantı tarihlerini, yerini, saatini ve gündemini tüm maliklere belgeli duyurmak.
- [ ] Tebligatın hangi maliklere e-posta/SMS/uygulama/elden imza/iadeli taahhütlü ile ulaştığını kanıtlı arşivlemek (ileride iptal davasına karşı koruma).
- [x] Hazirun cetvelini arsa payı ve bağımsız bölüm sayısına göre otomatik oluşturmak; asaleten ve vekaleten katılanları işaretleyip toplantı yeter sayısını canlı takip etmek.
- [x] Bir kişinin KMK'daki yasal vekalet sınırının (ör. %5 / azami oy sınırı) üstünde vekalet kullanmaya çalışmasını otomatik uyarıp engellemek.
- [x] Gündem maddeleri için karar yeter sayısını (basit çoğunluk, sayı+arsa payı çifte çoğunluk, 4/5 çoğunluk, oybirliği gerektiren kararlar) otomatik kontrol edip yanlış/geçersiz karar alınmasını önlemek.
- [x] Toplantı sırasında alınan kararları, kabul/ret/çekimser oyları, muhalefet şerhlerini ve seçilen yönetici/denetçi bilgilerini karar defterine eksiksiz işlemek.
- [ ] Islak imzalı noter onaylı karar defteri sayfalarını tarayıp dijital karar kaydına eklemek ve tüm maliklerle paylaşmak.
- [x] Yeni yönetici veya denetçi seçildiğinde görev başlangıç tarihini ve yetkilerini doğrudan karar kaydına bağlamak.
- [x] Toplantı dışı konularda nabız yoklamak için anket açmak (ör. dış cephe rengi, otopark düzeni, bahçe aydınlatması); yalnızca malik/kiracı/tüm sakin hedeflemesini ve anonimlik ayarını seçmek.

### 2.10. Yasal Raporlar, Belge Arşivi ve Periyodik Kontroller
- [x] KMK uyumlu İşletme Defteri, Bölüm Ekstresi, Tahsilat/Gider Dökümü, Kasa-Banka Raporu ve Dönem Sonu Özetini sayfa numaralı, `Europe/Istanbul` tarihli ve QR doğrulama kodlu resmi PDF olarak üretmek.
- [x] Muhasebeciye veya Excel'de incelemek isteyen malike güvenli CSV/Excel (formül enjeksiyonuna karşı korumalı) çıktı vermek.
- [x] Çok büyük sitelerde yüzlerce sayfalık yıllık raporları uygulamayı dondurmadan arka planda hazırlatıp hazır olduğunda indirmek.
- [x] Tüm resmi belgeleri kategorize edip saklamak: Yönetim Planı, Karar Defteri, İşletme Projesi, Sigorta Poliçeleri (DASK, Ortak Alan Yangın/Sorumluluk), Asansör Bakım ve Muayene Raporları, Yangın Söndürücü Dolum Belgeleri, Kazan/Baca Kontrolleri, Havuz Su Analizleri, Personel Özlük/SGK, İSG Risk Analizi, Sözleşmeler.
- [x] Bitiş/yenileme tarihi yaklaşan sigorta, bakım sözleşmesi veya yasal muayene için 30/15/7 gün önce otomatik hatırlatma almak.
- [x] Denetçi veya resmi kurum incelemesi istendiğinde seçili tarih aralığındaki tüm defter, fatura ve kararları tek paket halinde hazırlayabilmek.

### 2.11. Dönem Kapanışı ve Devir-Teslim
- [x] 12 aylık dönem bittiğinde eski bütçeyi ve işletme projesini kilitleyip arşivlemek; yeni döneme açık alacaklar, avanslar ve fon bakiyeleriyle temiz geçiş yapmak.
- [x] Dönem kapatırken hâlâ açık tahakkuk veya onay bekleyen dekont varsa net uyarı görmek ve bilinçli onayla devretmek.
- [x] Yöneticilikten ayrılırken yeni yöneticiye devredilecek resmi **Devir-Teslim Tutanağı** oluşturmak: kasa/banka/fon bakiyeleri, açık alacaklar, tedarikçi borçları, devam eden davalar, aktif sözleşmeler, demirbaş/anahtar listesi, ıslak imzalı defterler.
- [x] Eski yönetici ve yeni yöneticinin tutanak üzerinde dijital onay/itiraz/şerh süreçlerini tamamlamasını sağlamak.
- [x] Görevi devrettiği anda kendi canlı yazma yetkilerinin güvenle kapandığını, ancak kendi döneminin kayıtlarını salt-okunur koruduğunu teyit etmek.

### 2.12. İletişim, Duyuru, Talep ve Şikayet Yönetimi
- [x] Tüm binaya, seçili bloğa, yalnızca maliklere, yalnızca kiracılara, yalnızca borçlulara veya yalnızca tek bir daireye hedefli duyuru göndermek.
- [ ] Acil duyuruları (su patlağı, doğalgaz sızıntısı, asansör arızası, yangın, elektrik kesintisi) öncelikli push + SMS + e-posta ile anında ulaştırmak.
- [ ] Duyurunun kaç kişiye iletildiğini, kaç kişinin okuduğunu ve kime ulaşamadığını (kapalı numara/e-posta bounce) görmek.
- [x] Sakinlerden gelen talep/arıza/şikayetleri kategoriye (su, elektrik, asansör, temizlik, güvenlik, gürültü, otopark, bahçe, muhasebe) ve aciliyete göre sıralamak.
- [x] Bir talebi ilgili personele veya dış tedarikçiye atamak, çözüm için harcanan tutarı ve fotoğrafı talebe bağlamak, iş bittiğinde sakinle paylaşıp memnuniyet teyidi almak.
- [x] Aynı arıza için 10 farklı dairenin ayrı ayrı talep açtığı durumlarda bunları ilişkilendirip tek duyuruyla tümünü bilgilendirmek.
- [x] Komşuluk şikayetlerinde (gürültü, koku, çöp, evcil hayvan, ortak alana eşya bırakma) şikayetçinin gizliliğini koruyarak karşı tarafa yapıcı uyarı iletmek ve kayıt altına almak.
- [x] Sakinlerin en sık sorduğu sorular ("Aidat IBAN nedir?", "Çöp saatleri?", "Taşınma kuralları?", "Kapıcı izin günü?") için sabit bilgi kartları paylaşmak.

### 2.13. Güvenlik, Otopark ve Ortak Alan Kullanımı
- [x] Ortak alanlar (havuz, toplantı odası, spor salonu, halı saha, barbekü, misafirhane, sauna) için kullanım saatleri, kişi sınırı, rezervasyon süresi, ücret/depozito ve iptal kurallarını belirlemek.
- [x] Bakım veya tadilat günlerinde ortak alanı geçici olarak rezervasyona kapatıp mevcut rezervasyon sahiplerini otomatik bilgilendirmek.
- [x] Otopark alanlarını ve misafir park kuralını yönetmek; yabancı/hatalı park eden aracın plakasını güvenli biçimde (audit iziyle) sorgulayıp sahibine ulaşmak.
- [x] Siteye giren nakliye, tadilat ekibi ve hizmet araçlarının çalışma saatlerine uymasını takip etmek.
- [x] Kendi yöneticiliği döneminde bir çıkar çatışması (`kendiIslemiMi`) doğduğunda işlemin şeffafça işaretlenip denetçiye/üst yönetime görünmesinden rahatsız değil, hukuken güvende hissetmek.

### 2.14. Proaktif İç Hatırlatmalar, Eksik Tamamlama ve Rutin İş Rehberliği
- [x] Kurulum tamamlandıktan sonra uygulama içinde sade bir rehber/kontrol listesiyle henüz girilmemiş eksikleri (daire eklentileri, ortak alanlar, demirbaş envanteri, resmi bilgiler/vergi no/SGK sicil no, yönetim planı muafiyetleri, eksik arsa payı veya telefonlar, davet kabul etmemiş sakinler) öncelik sırasıyla görüp tek tek tamamlamak.
- [x] İlk kez yöneticilik yapan biri için hangi eksiklerin yasal risk taşıdığını (ör. eksik arsa payı, yönetim planı, sigorta poliçesi, asansör muayene raporu) sade Türkçe açıklamayla anlamak ve ilgili adıma doğrudan yönlendirilmek.
- [x] Günlük/haftalık/aylık rutin işler için (açık/gecikmiş arıza talepleri, onay bekleyen dekontlar, aylık düzenli masraf/fatura girişleri, banka ekstresi eşleştirme, sonuçlanmayı bekleyen anketler, yaklaşan genel kurul hazırlığı) rahatsız etmeyen ama gözden kaçırmayı engelleyen yönlendirici hatırlatmalar almak.
- [x] Aylık kapanış yaklaşırken eksik kalan masraf/fatura girişlerini, onaylanmamış dekontları veya eşleşmemiş banka hareketlerini tek özet ekranda görüp ayı hatasız kapatmak.
- [x] Yönlendirici hatırlatmaları erteleyebilmek veya "bu yapıda geçerli değil" (ör. asansörü veya personeli olmayan küçük apartman) olarak işaretleyip gereksiz uyarı kalabalığından kurtulmak.

### 2.15. Otomatik Periyodik Gelir/Gider ve Zaman Takibi
- [x] Her yapının aidatını ve varsa düzenli hizmet/ortak alan/site katkı bedelini belirlenen periyotta (aylık, 3 aylık, yıllık) ve seçilen günde arka planda **otomatik tahakkuk** ettirmek; hiçbir ay manuel unutma riski yaşamamak.
- [x] Düzenli gider kalemlerini (elektrik, su, doğalgaz, internet, asansör bakımı, bahçe/temizlik sözleşmesi, personel maaşı/SGK, sigorta taksitleri, yönetim ücreti) belirtilen periyotlarda **otomatik gider tahakkuku / beklenen ödeme** olarak arka planda üretmek; değişken tutarlı faturalarda gerçek tutar geldiğinde tek adımda güncelleyip onaylamak.
- [x] Tahakkuku oluştuğu halde henüz ödenmemiş veya vadesi yaklaşan/geçen periyodik fatura ve maaş ödemeleri için otomatik hatırlatma almak.
- [x] Yönetici, denetçi, blok temsilcisi ve personel/tedarikçi sözleşmelerinin **başlangıç ve bitiş tarihlerini** sistemin arka planda otomatik takip etmesi; görev veya sözleşme bitişine yaklaşırken (ör. 60/30/15/7 gün önce) ilgili kişilere otomatik uyarı gitmesi.
- [x] İşletme projesi / mali dönem bitişini, genel kurul zamanını, periyodik muayene/bakım ve sigorta yenileme tarihlerini arka planda otomatik izleyip gecikmeden yeni döneme/sürece yönlendirilmek.
- [x] Periyodik bir süreçte (ör. tatil günü, hafta sonu veya yıl dönümü) vade/üretim kuralının tutarlı `Europe/Istanbul` takvimine göre çalışmasını ve çift üretim (duplicate) yaşanmamasını garantilemek.
- [x] Bir periyodik gelir/gider şablonunda tutar güncellemesi yapıldığında (ör. yeni yılda aidat zammı veya elektrik tahmini artışı) geçmiş ayların kayıtlarını bozmadan yalnızca belirtilen tarihten sonraki üretimleri güncellemek.
- [x] Geçici olarak durdurulması gereken bir periyodik şablonu (ör. kışın kapalı havuz bakım bedeli veya askıya alınan hizmet) silmeden tarih aralığıyla duraklatıp zamanı gelince otomatik devam ettirmek.

---

## 3. Harici Yönetilen Blok Yöneticisi (`topluYapi` Altı Bağımsız Blok)

- [x] Üst site (`topluYapi`) yönetiminin kendi bloğunun daire bazlı borçlarını, sakin kimlik/iletişim verilerini ve blok içi özel defterini hiçbir şekilde göremediğinden emin olmak.
- [x] Kendi bloğuna özel yönetim planı, aidat tarifesi, banka hesabı, kasa ve işletme projesini tamamen bağımsız oluşturup yönetmek.
- [x] Kendi bloğundaki sakinlere duyuru, talep, karar ve genel kurul süreçlerini üst site yönetiminden bağımsız yürütmek.
- [x] Üst site yönetiminin bloğa kestiği ortak gider/altyapı/güvenlik/bahçe paylaşım tahakkuklarını tek kalem cari borç olarak görmek.
- [x] Üst site yönetiminin kestiği ortak gider tutarının arsa payı veya site yönetim planı hesabına uygunluğunu doğrulamak; itiraz varsa belgeli olarak iletmek.
- [x] Site yönetimine yapılan ortak gider ödemelerini (havale/dekont) bloğun kasasından düşerek site yönetimiyle karşılıklı mutabakat sağlamak.
- [x] Üst site yönetiminin yaptığı ortak gider harcamalarının blok bütçesine düşen özetini inceleyip kendi blok maliklerine şeffafça raporlamak.
- [x] Kendi bloğunda özel bir yenileme projesi (asansör değişimi, çatı aktarımı, dış cephe boyası, hidrofor) için site bütçesinden tamamen izole fon hesabı açmak.
- [x] Blok genel kurulunda alınan kararları ve seçilen blok temsilcisini/yöneticisini üst site temsilciler kuruluna resmi olarak bildirmek.
- [x] Site genel kurulunda/temsilciler kurulunda bloğun toplam arsa payı veya oy hakkı ağırlığıyla gündem maddelerinde oy kullanmak.
- [x] Kendi bloğu içinde kiracı/malik değişikliklerini, sayaç okumalarını ve arıza taleplerini üst site yönetimine açmadan yönetmek.
- [x] Site geneli acil durum duyurularını (ana su hattı kesintisi, elektrik trafosu, güvenlik uyarısı) blok sakinlerine kontrollü iletmek.
- [x] Blok yöneticisinin kendi bloğunda görevden ayrılması durumunda devir-teslimi yalnızca kendi bloğunun yeni yöneticisiyle yapmak; üst site yönetiminin blok içi verilere sızmasını önlemek.
- [x] Site yönetimi ile blok yönetimi arasında ihtilaf çıktığında blok iç tahakkuk ve ödeme yazışmalarının tamamını zaman damgalı delil olarak dışa aktarabilmek.
- [x] Kendi bloğunun bağımsız denetçisini atayıp yalnızca kendi blok defterini denetletmek.
- [x] Blokta oluşan bir arıza aslında site ortak altyapısından (ör. ana kanalizasyon, dış çevre aydınlatma, ana su deposu) kaynaklanıyorsa talebi site yönetimine aktarabilmek.
- [x] Üst site yönetiminin gecikmiş blok cari borcu için kestiği faizi kontrol edip anlaşmazlık varsa şerh düşmek.
- [x] Birden fazla harici bloğu aynı anda yöneten bir yöneticiyse her bloğu tamamen ayrı kasa/defter/veri sınırlarıyla yönetebilmek.
- [x] Harici blok statüsünden "site tarafından yönetilen blok" statüsüne (veya tersine) geçiş kararı alındığında tarihsel sınırı net belirleyip veri erişimini kontrollü devretmek.
- [x] Blok sakinlerinin site ortak tesislerine (havuz, spor salonu, güvenlik kapısı) erişim kurallarını ve varsa kullanım katkı payını site yönetimiyle koordineli yürütmek.

---

## 4. Eski Yönetici (`eski yönetici`)

- [x] Görevden ayrıldığı anda canlı kasa/banka bakiyelerini, güncel avans havuzunu ve yeni sakin verilerini göremediğini/değiştiremediğini bilerek hukuki sorumluluktan temiz ayrılmak.
- [x] Kendi görev dönemine (`[baslangic, bitis)`) ait tüm tahakkuk, tahsilat, gider, fatura, karar ve raporlara gelecekteki ibra/denetim/dava ihtiyaçları için salt-okunur erişebilmek.
- [x] Kendi döneminde **`açık`** olarak devrettiği bir tahakkuka yeni yöneticinin döneminde **tahsilat/ödeme** yapıldığında; tahakkukun doğum döneminin kendisinde, tahsilat/kapanış sorumluluğunun ise yeni yönetici döneminde kaldığını şeffafça görebilmek.
- [x] Aynı yapıda birden fazla farklı dönemde yöneticilik yaptıysa yalnızca kendi yönettiği dönem aralıklarını ayrı ayrı görebilmek (aradaki başkasının dönemini görmeden).
- [x] Yeni yöneticinin kendi görev dönemindeki bir işleme sonradan düzeltme, ters kayıt veya faiz indirimi uyguladığını denetim kaydında (maskeli ama açık) görebilmek.
- [x] Görev devri sırasında hazırlanan devir-teslim tutanağını inceleyip doğruysa dijital onaylamak; eksik veya hatalı kasa/alacak/demirbaş kaydı varsa gerekçeli şerh ve itiraz eklemek.
- [x] Devir-teslim sırasında kasadaki paranın banka hesabına ve tutanağa kuruşu kuruşuna geçtiğini belgeleyen imzalı/QR kodlu PDF nüshasını saklamak.
- [x] Genel kurulda ibra oylamasına sunulacak kendi dönem mali özetlerini ve denetçi raporunu eksiksiz indirebilmek.
- [x] İbra edilmemesi veya sonradan açılan bir sorumluluk/alacak davasında kendini savunmak için kendi döneminin maskeli denetim izi (audit log) ve karar/fatura arşivini dışa aktarabilmek.
- [x] Kendi döneminde başlattığı ama henüz sonuçlanmamış davaların devir listesinde eksiksiz aktarıldığını teyit etmek.
- [x] Görevi bıraktıktan sonra aynı yapıda aktif kat maliki ise malik haklarını (kendi dairesi, borç/ödeme, duyurular, genel kurul oyu) kesintisiz sürdürmek.
- [x] Görevi bıraktıktan sonra aynı yapıda kiracı ise kiracı haklarını kesintisiz sürdürmek; yönetici döneminin yetkileriyle karışmamak.
- [x] Görevden ayrılırken eski görevine bağlı e-posta/SMS/WhatsApp/banka bildirimlerinin ve acil çağrıların artık kendisine gelmemesini sağlamak.
- [x] Eski yönetici olarak elinde kalan fiziki belgeleri, kaşeyi, karar defterini, yedek anahtarları ve banka token'larını tutanakla teslim ettiğini kayıt altında görmek.
- [x] Daha sonra aynı yapıda bağımsız denetçi seçildiğinde kendi eski yöneticilik dönemini denetleyemeyeceğini (cooling-off) bilerek yalnızca diğer dönemleri tarafsız denetlemek.
- [x] Eski görev dönemine ait bir tedarikçi "şu faturam ödenmemişti" dediğinde kendi döneminden ödeme dekontunu/kaydını salt-okunur doğrulayıp yanıt verebilmek.
- [x] Eski yöneticilik dönemindeki kişisel verilerin ve telefonunun yeni yönetim tarafından izinsiz paylaşılmadığından emin olmak.
- [x] Devir sonrası yönetici e-posta veya fatura hesaplarından kendi kişisel bilgilerinin çıkarıldığını teyit etmek.

---

## 5. Profesyonel Yönetim Firması Yöneticisi (`organizasyonYoneticisi`)

### Portföy ve Çoklu Yapı Yönetimi
- [x] Tek bir kurumsal hesaptan yönettiği 10, 50 veya 500 apartman/siteyi tek portföyde listelemek, aramak, il/ilçe/temsilci/durum bazında filtrelemek.
- [x] Tüm portföydeki toplam nakit/banka bakiyesini, toplam gecikmiş alacakları, aylık tahsilat oranını, açık acil talepleri ve yaklaşan sözleşme bitişlerini karşılaştırmalı özet ekranda görmek.
- [x] Sorunlu yapıları (tahsilatı %60'ın altına düşen, bütçesi aşan, denetçi şerhi bulunan, acil arızası bekleyen) kırmızı uyarılarla önceliklendirmek.
- [x] Yeni bir site/apartman müşterisi sözleşme imzaladığında hazır şablonlarla (bütçe kalemleri, görev tanımları, aidat kuralları, duyuru/hatırlatma şablonları, banka CSV formatları) hızla devreye almak.
- [x] Eski yazılımdan veya Excel'den gelen yeni bir sitenin verilerini toplu içe aktarma ve doğrulama araçlarıyla veri kaybı olmadan taşımak.
- [x] Yönetim sözleşmesinin başlangıç, bitiş, yenileme ve yönetim hizmet bedeli (aylık sabit veya daire başı) bilgilerini takip etmek; sözleşme yenileme tarihinden önce hatırlatma almak.
- [x] Müşteri sitesiyle sözleşme sona erdiğinde tüm defter, belge ve devir-teslim tutanağını eksiksiz teslim edip firma personelinin erişimini anında ve KVKK uyumlu sonlandırmak.

### Ekip, Yetki ve Operasyon Standardizasyonu
- [x] Şirket bünyesindeki saha yöneticilerini, muhasebecileri ve müşteri temsilcilerini yalnızca sorumlu oldukları yapılara atamak; bir saha personelinin başka müşteri sitelerini görmesini kesin olarak engellemek.
- [x] Saha yöneticisi izne çıktığında, hastalandığında veya işten ayrıldığında sorumlu olduğu tüm siteleri dakikalar içinde vekil/yeni saha yöneticisine devretmek.
- [x] Şirket yöneticisi olarak bir müşteri sitesinde doğrudan müdahale (ör. acil düzeltme) yaptığında bu işlemin `orgYoneticiMudahalesi` olarak şeffafça denetim izine yazılmasını sağlamak.
- [x] Şirket genelinde görevler ayrılığı (SoD) kuralına uymak; kendi çalışanının müşteri sitesinde bağımsız denetçi olarak atanmasını engellemek.
- [x] Tüm müşteri siteleri için standart duyuru, ihtar, hatırlatma ve genel kurul çağrı şablonlarını tek merkezden yönetmek.
- [x] Çoklu siteye hizmet veren anlaşmalı tedarikçileri (asansör, temizlik, güvenlik, haşere ilaçlama, sigorta acentesi, hukuk bürosu) merkezi havuzda takip etmek.
- [x] Her site için yönetim ücretinin düzenli tahakkuk ve tahsilatını takip edip kendi firma gelirini raporlamak.
- [x] Saha personelinin ortalama talep kapatma süresini, dekont onay hızını, tahsilat başarısını ve sakin memnuniyetini site/personel bazında ölçmek.

### Muhasebe, Finans, İletişim ve Güvenlik
- [x] Tüm müşteri sitelerinin aylık/yıllık mali raporlarını ve yönetim kurulu sunumlarını tek tip kurumsal formatta topluca üretmek.
- [x] Müşteri sitelerinin banka ekstrelerini, mutabakat durumlarını ve 1 kuruşluk dahi fark uyarılarını merkezi izleme ekranından takip etmek.
- [x] Şirket geneli toplu SMS/e-posta kontör havuzunu yönetmek; hangi sitenin ne kadar kontör harcadığını raporlamak ve kontör azaldığında yenileme talebi açmak.
- [x] Kurumsal SaaS abonelik paketini, aktif yapı/bölüm kotasını, fatura geçmişini ve yenileme tarihlerini takip ederek hizmet kesintisi yaşamamak.
- [ ] Şirket içi tüm yönetim hesabı kullanıcılarında zorunlu iki faktörlü doğrulama (MFA/TOTP) kullanmak ve oturum güvenliğini (web idle timeout, cihaz kapatma) sıkı tutmak.
- [x] Bir müşteri sitesinin yönetim kurulu veya denetçisi "son 6 ayda firmanız kimlerle ne işlem yaptı?" dediğinde siteye özel maskeli denetim kaydı ve rapor paketini anında sunabilmek.
- [ ] İŞKUR/SGK/İSG mevzuatı kapsamında firmaya bağlı çalışan tüm apartman/site görevlilerinin özlük ve eğitim belgelerinin eksiksizliğini takip etmek.
- [x] Müşteri siteleri için merkezi hukuk/icra bürosuyla koordinasyon kurup tüm icra dosyalarının tahsilat başarı oranını site bazında izlemek.
- [x] KVKK kapsamında bir müşteri sitesinden gelen veri silme veya dışa aktarma talebini yasal süresi (30 gün) içinde tamamlamak.
- [x] Birden fazla müşteri sitesinde aynı daireye/kişiye sahip yatırımcı maliklerin firma içi verilerinin birbirine sızmadan ama doğru yönetilmesini sağlamak.

---

## 6. Platform / Sistem Yöneticisi (`sistemYoneticisi`)

### Sistem Sağlığı, Otomasyon ve İzleme
- [x] Tüm platformdaki organizasyonları, aktif yapıları, bölüm/kullanıcı sayılarını, depolama kullanımını ve anlık sistem sağlığını tek kontrol merkezinden izlemek.
- [x] Zamanlanmış otomatik işlerin (gece faiz hesaplama, periyodik tahakkuk, mutabakat kontrolü, bildirim kuyruğu, rapor temizliği, davet süresi dolumu, retention temizliği) son çalışma durumunu, süresini ve hata sayısını görmek.
- [x] Herhangi bir yapıda 1 kuruşluk bile finansal mutabakat sapması tespit edildiğinde otomatik uyarı alıp kök nedenini incelemek ve düzeltme sonrası gerekçeyle kapatmak.
- [x] Başarısız/gecikmiş API isteklerini, yüksek gecikmeli sorguları ve istemci hata oranlarını (crash/exception) kullanıcı verisi sızdırmadan izlemek.
- [x] Ölü kuyruğa (DLQ) düşen SMS, e-posta ve push bildirimlerini inceleyip sağlayıcı kesintisi sonrası kontrollü yeniden işlemek.
- [ ] E-posta bounce/complaint veya İYS ret bildirimlerini işleyip geçersiz/izin dışı adreslere tekrar gönderim yapılmasını otomatik önlemek.
- [x] Depolama (Storage) kotasını, süresi dolan geçici rapor dosyalarının temizliğini ve yetkisiz dosya erişim denemelerini takip etmek.

### Müşteri, Abonelik, Kontör ve Sağlayıcı Yönetimi
- [x] Yeni profesyonel yönetim firması (organizasyon) oluşturmak, ilk organizasyon yöneticisini atamak ve kota sınırlarını tanımlamak.
- [x] Manuel havale/fatura onayıyla abonelik süresini uzatmak, paket yükseltmek/düşürmek veya deneme süresi tanımlamak.
- [x] Organizasyonlara SMS kontörü yüklemek ve tüm kontör hareketlerini denetim iziyle saklamak.
- [ ] Sanal POS sağlayıcı entegrasyonlarını, 6493 alt üye işyeri onaylarını, komisyon/webhook imzalarını ve ödeme kesintilerini denetlemek.
- [ ] SMS ve e-posta sağlayıcı ayarlarını, gönderici başlıklarını (Sender ID) ve İYS uyum durumunu doğrulamak.
- [x] Özellik bayraklarını (feature flag: otomasyon, faiz, POS, hukuk, sayaç, genel kurul, anket, güvenlik, rezervasyon, SaaS) kademeli ve güvenli biçimde açıp kapatmak.
- [x] Kritik bir arıza veya güvenlik olayında acil durdurma anahtarını (kill-switch) veya bakım modunu (yalnızca sistem yöneticileri erişebilir şekilde) devreye almak.
- [x] İstemci sürüm politikasını (`minSupportedVersion`) güncelleyip eski/güvensiz sürümleri kontrollü güncellemeye yönlendirmek.

### Güvenlik, Break-Glass, KVKK ve İş Sürekliliği
- [x] Müşteri verisine müdahale gerektiren istisnai bir destek vakasında gerekçe ve süre sınırlı (maks. 60 dk) **break-glass** oturumu açmak; bu erişimin ilgili yapı yöneticisine şeffafça bildirildiğinden ve tüm işlemlerin kaydedildiğinden emin olmak.
- [x] Break-glass işi biter bitmez oturumu manuel sonlandırmak veya süre bitiminde otomatik kapanmasını beklemek.
- [x] Zorunlu MFA (TOTP) ve katı oturum güvenliğiyle yetkisiz platform yöneticisi erişimini önlemek.
- [x] Son aktif sistem yöneticisinin yanlışlıkla kendini pasifleyip platformu yönetimsiz bırakmasını engellemek.
- [x] Müşteri yapılarında bağımsız denetçi rolüyle sistem yöneticisi rolünün asla çakışmadığını garanti etmek.
- [x] KVKK kapsamında gelen tüm veri silme, dışa aktarma, hukuki saklama ve ihlal bildirimi taleplerini yasal süre (30 gün / ihlalde 72 saat) içinde takip edip sonuçlandırmak.
- [x] Kötüye kullanım, bot saldırısı, aşırı davet SMS'i veya brute-force denemelerinde rate-limit uyarılarını izleyip şüpheli hesap/IP'leri engellemek.
- [x] Düzenli yedekleme ve felaket kurtarma (DR / restore drill) tatbikatları yürütüp veri kaybı/kesinti hedeflerini (RPO/RTO) doğrulamak.
- [ ] Şema değişikliklerini, migration geçmişini ve güvenlik/gizli anahtar taramalarını (secret scan) sıfır açıkla sürdürmek.
- [ ] Platform düzeyinde sızma testi ve bağımsız güvenlik denetimlerine gereken teknik kanıt ve mimari özetleri sunabilmek.

---

## 7. Bağımsız Denetçi / Denetim Kurulu (`denetci` — KMK m. 41)

- [x] Kişisel veri ve bireysel sakin borç detaylarını (KVKK gereği) görmeden yapının toplam gelirini, giderini, kasa/banka özetlerini ve bütçe gerçekleşmesini bağımsızca incelemek.
- [x] Planlanan işletme projesi bütçesiyle fiili harcamaları kalem kalem karşılaştırıp %10/%20 üzeri sapmaları gerekçeleriyle sorgulamak.
- [x] Bütçe dışı, olağandışı yüksek tutarlı, tekrarlayan veya yuvarlak tutarlı şüpheli harcamaları hızla filtreleyip incelemek.
- [x] Yöneticinin yaptığı tüm **ters kayıt**, **tahsilat düzeltme**, **faiz indirimi/affı**, **avans iadesi** ve **cüzdan transferi** işlemlerini maskeli denetim izinden takip etmek.
- [x] Yöneticinin aynı yapıda kendi dairesi, tedarikçi carisi veya davasıyla ilgili yaptığı çıkar çatışması (`kendiIslemiMi`) işlemlerine özel uyarı alıp öncelikli denetlemek.
- [x] Organizasyon yöneticisinin doğrudan yapıya müdahale ettiği (`orgYoneticiMudahalesi`) işlemleri ayrı filtreyle görmek.
- [x] Teknik muhasebe/iç cüzdanların kasa toplamlarını şişirmediğini ve toplam varlık dengesinin tuttuğunu doğrulamak.
- [x] Giderlerin fatura/fiş/sözleşme/genel kurul kararı dayanağı olup olmadığını kontrol etmek (belgesiz harcama tespiti).
- [x] Yüksek tutarlı alımlarda en az 3 teklif alınmış mı, piyasa rayicine uygun mu ve çıkar ilişkisi var mı kontrol etmek.
- [x] Banka hesabı toplam bakiyesi ile defter bakiyesinin birbirini tuttuğunu (dönem başı + gelir - gider = dönem sonu) bağımsızca teyit etmek.
- [x] Personel maaş, SGK ve kıdem fonu karşılıklarının düzenli ayrılıp ödenip ödenmediğini kontrol etmek.
- [x] İcra/dava giderleri ve vekalet ücretlerinin karar ve belge dayanağını incelemek.
- [x] Herhangi bir usulsüzlük, eksiklik veya risk tespit ettiğinde resmi **denetim şerhi** ekleyip gerekirse düzeltme süresi tanımak.
- [x] Birden fazla denetçiden oluşan Denetim Kurulu'nda ortak **denetim kararı** (ibra önerisi, şartlı ibra, usulsüzlük tespiti, olağanüstü genel kurul çağrısı talebi) kaydetmek.
- [x] Yönetimin şerhe verdiği yanıtları ve düzeltici aksiyonları takip edip kapanmadıkça açık bulgu olarak raporlamak.
- [x] 3 aylık, 6 aylık ve yıllık bağımsız denetim raporlarını özet PDF/Excel olarak dışa aktarıp genel kurula sunmak.
- [x] Karar defteri ve genel kurul tutanaklarının usulüne uygun tutulup tutulmadığını kontrol etmek.
- [x] Aynı yapıda daha önce yöneticilik yaptıysa kendi dönemini denetleyemeyeceğini (cooling-off) bilerek yalnızca tarafsız olabileceği dönemleri denetlemek.
- [x] Aynı yapıda tedarikçi veya avukat olarak da çalışıyorsa kendi faturalarının/davalarının denetim ekranından otomatik hariç tutulduğunu bilmek.
- [x] Çok bloklu bir sitede (`topluYapi`) üst site denetçisi olarak alt blokların özet mali durumlarını da bütüncül görebilmek; ancak yöneticilik yetkisiyle asla çakışmamak.
- [x] Yöneticinin devir-teslim tutanağındaki rakamların denetim özetleriyle uyumlu olduğunu teyit etmek.
- [x] Görev süresi dolduğunda veya genel kurulda yeni denetçi seçildiğinde erişiminin otomatik sonlanmasını beklemek.

---

## 8. Blok Temsilcisi / Temsilciler Kurulu (`temsilci`)

- [x] Yalnızca seçildiği bloğun özet gelir-gider, bütçe gerçekleşme ve kasa durumunu takip etmek (diğer blokların veya dairelerin özel borç/kimlik bilgilerine erişmeden).
- [x] Bloğun ortak alanlarındaki arıza, bakım, güvenlik ve temizlik sorunlarını fotoğraflı talep olarak yönetime iletip çözüm takvimini izlemek.
- [x] Blok sakinlerinin ortak şikayet ve önerilerini (ör. asansör sesi, aydınlatma saati, kapı otomatiği, bahçe düzeni, otopark işgali) tek yerde derleyip resmi **blok notu** olarak yönetime aktarmak.
- [x] Çok bloklu sitenin Temsilciler Kurulu gündem maddelerini toplantı öncesi inceleyip blok sakinlerinin eğilimini toplamak.
- [x] Temsilciler Kurulu toplantılarında bloğu adına oy kullanmak ve alınan kararların bloğu nasıl etkilediğini takip etmek.
- [x] Bloğa özel acil durumları (su sızıntısı, asansörde kalma, elektrik arızası) hızla yönetime ve teknik ekibe bildirmek.
- [x] Bloğun yıllık bütçe/demirbaş ihtiyaçlarını (boya, çatı, izolasyon, kamera) önceden derleyip site yönetiminin yeni işletme projesi hazırlığına katkı sunmak.
- [x] Bloğu ilgilendiren kesinti/bakım/ilaçlama duyurularının zamanında ve doğru bilgiyle sakinlere ulaştığını doğrulamak.
- [x] Sadece kendi bloğunun malik/sakinlerine yönelik temsilciler arası not ve bilgilendirme akışını düzenli yürütmek.
- [x] Yönetimin bloğa vaat ettiği tadilat veya bakım işlerinin zamanında ve kaliteli tamamlandığını sahada kontrol edip not düşmek.
- [x] Harici blokta değil site yönetimi altındaki bir blokta görev yaptığında temsilcilik kapsamı dışında kalan bireysel sakin verilerini göremediğini bilmek.
- [x] Temsilcilik görevi sona erdiğinde veya başka bir bloğa geçtiğinde eski bloğun yetkilerinin otomatik kalktığını, geçmiş blok bilgisinin ise salt-okunur tarihsel iz olarak kaldığını bilmek.
- [x] Kendi bloğu içinde aynı zamanda kat maliki veya kiracı ise kendi dairesine ait kişisel haklarını temsilcilikten bağımsız kullanmak.
- [x] Site genel kuruluna hazırlık sürecinde bloktaki katılım ve vekalet koordinasyonuna (yasal sınırlar dahilinde) destek olmak.

---

## 9. Kat Maliki (`malik`)

### 9.1. Günlük Takip, Aidat ve Ödeme
- [x] Kendi dairesinin (veya birden fazla daire/dükkan/depo varsa tümünün ayrı ayrı ve toplam) güncel borcunu, gecikmiş kalemlerini, işleyen faizini ve yaklaşan vade tarihlerini tek bakışta görmek.
- [x] Borcunun hangi kalemlerden oluştuğunu (işletme aidatı, yakıt/ısıtma, su/elektrik tüketimi, demirbaş, ek bütçe, gecikme tazminatı) şeffaf ayrıntıyla incelemek.
- [ ] Online kredi kartı (Sanal POS) ile 7/24 güvenli ve 3DS doğrulamalı ödeme yapmak; taksit seçeneği veya komisyon bilgisini ödeme öncesi net görmek.
- [x] Havale/EFT yaptıysa dekont fotoğrafını/PDF'ini yükleyip onay sürecini ("Onay Bekliyor → Onaylandı / Reddedildi") canlı takip etmek.
- [x] Dekontu reddedildiyse net ret gerekçesini görüp doğru belgeyle hızlıca yeniden göndermek.
- [x] Aynı borcu yanlışlıkla iki kere ödemekten korunmak; bekleyen bir havale bildirimi veya devam eden POS ödemesi varsa açık uyarı almak.
- [x] Ödeme onaylandığında resmi tahsilat makbuzunu anında PDF olarak indirip muhasebe/kira/vergi amaçlı saklamak.
- [x] Fazla ödeme yaptığında artan tutarın avans havuzunda korunduğunu, sonraki aidattan otomatik/onaylı mahsup edildiğini veya isterse IBAN'ına iade edilebildiğini görmek.
- [x] Tüm geçmiş ödemelerini ve dönem ekstresini yıllar sonra bile tarih filtreleriyle PDF/Excel olarak indirebilmek.
- [x] Vadesi yaklaşmadan birkaç gün önce nazik ödeme hatırlatması almak ve unutma nedeniyle gereksiz gecikme zammı ödememek.

### 9.2. Şeffaflık, Belgeler ve Bina Yönetimi Denetimi
- [x] Aidatının nereye harcandığını görmek: aylık/yıllık gelir-gider dağılımı, en büyük harcama kalemleri, planlanan bütçe vs gerçekleşen harcama özetleri.
- [x] Genel kurul kararlarına, işletme projesine, yönetim planına, bina sigorta poliçelerine (DASK/yangın/sorumluluk) ve periyodik bakım/muayene sertifikalarına yöneticiyi aramadan doğrudan ulaşmak.
- [ ] Yönetimin yayınladığı asansör/havuz/ilaçlama/kesinti/güvenlik duyurularını anlık bildirimle almak; önemli duyuruları sonradan arayarak bulmak.
- [x] Yapılan büyük harcamalar veya beklenmedik ek bütçe çağrıları hakkında dayanak kararı ve özet gerekçeyi incelemek.
- [x] Denetçi raporlarını ve dönem sonu mali özetlerini genel kurul öncesi okuyup toplantıya bilinçli hazırlanmak.

### 9.3. Kiracılı Daire ve KMK Müteselsil Sorumluluk
- [x] Kiraya verdiği dairesinde KMK gereği **malik sorumluluğundaki** giderlerle (demirbaş, yatırım, dış cephe, çatı, asansör revizyonu, ana tesisat) **kiracı sorumluluğundaki** giderlerin (aylık işletme aidatı, temizlik, elektrik/su/ısıtma tüketimi) net ayrıldığını görmek.
- [x] Kiracısının düzenli ödeme yapıp yapmadığı konusunda icra riski oluşmadan **yalnızca gecikmiş tutar/vade özetini** (kiracının özel kişisel verilerini, banka/ödeme kanalını veya dekontlarını ihlal etmeden) görebilmek.
- [x] Kiracı aylarca ödeme yapmadıysa ve icra riski doğduysa borcu malik olarak doğrudan ödeyebilmek; ödeme makbuzunun kendi adına düzenlenmesini sağlamak.
- [x] Kiracı borcunu malik olarak ödediğinde kiracıya yalnızca *"Bölümünüzün ilgili dönem borcu malik tarafından ödenmiştir"* bilgisinin gitmesini, kendi IBAN/kart/dekont bilgilerinin gizli kalmasını garantilemek.
- [x] Kiracı borcunu fazla ödediğinde artan paranın açıkça aksi seçilmedikçe **ödeyen malikin** kendi avans havuzuna yazılmasını sağlamak.
- [x] Kiracı taşındığında/çıkış yaptığında "borcu yoktur" ekstresini görüp depozito iadesine güvenle karar verebilmek.
- [x] Yeni kiracı girdiğinde tarihini yönetime bildirip eski kiracıyla yeni kiracının hesaplarının karışmasını önlemek.

### 9.4. Hisseli Mülkiyet, Çoklu Bölüm ve Ticari Daire
- [x] Hisseli bir dairede (ör. 3 kardeşin eşit mirasçı olduğu daire) kendi hisse oranını ve hangi hissedarın varsayılan borç sorumlusu olarak tanımlandığını net görmek.
- [x] Hisseli dairede diğer hissedarın fazla ödeme veya borç kapama yapması halinde kimin makbuz aldığını ve fazla ödemenin hangi avans havuzuna işlendiğini şeffaf bilmek.
- [x] Aynı sitede birden fazla dairesi veya dükkanı olan yatırımcı malik olarak tek ekranda tüm bölümlerinin borç/alacak/kiracı durumunu yönetmek.
- [x] Dükkan/ticari bağımsız bölüm sahibi olarak yönetim planındaki özel muafiyet veya farklı gider katılım oranlarının (ör. asansörden muafiyet veya vitrin/dış cephe kuralı) aidatına doğru yansıdığını teyit etmek.
- [x] Yurt dışında yaşayan malik olarak tüm süreçleri (ödeme, duyuru, karar, talep, vekalet, icra uyarısı) uzaktan ve Türkiye saatiyle doğru tarihlerde takip edebilmek.

### 9.5. Katılım, Talep, Ortak Alan ve Hukuki Haklar
- [x] Genel kurul çağrısını, gündemini ve ek belgelerini yasal süresi içinde almak; toplantıya bizzat katılamıyorsa yasal vekaletname vererek temsil edilmek.
- [x] Kat malikleri anketlerine ve oylamalara (arsa payı veya kişi başı kuralına göre) güvenle katılıp sonuçları şeffaf görmek.
- [x] Ortak alandaki arıza, güvenlik sorunu, gürültü veya komşuluk rahatsızlığını fotoğraflı talep olarak iletmek; çözüm sürecini ve kapanış notunu izlemek.
- [x] Kendi dairesinde aktif kiracı yoksa ortak alanları (toplantı odası, havuz, misafirhane, spor salonu) rezerve edebilmek; kiracı varken önceliğin kiracıda olduğunu bilmek.
- [x] Dairesi veya kendi sorumluluğu hakkında bir icra/dava süreci varsa dosya aşamasını, toplam tutarı, faizi ve avukat iletişim bilgisini şeffaf takip etmek.
- [x] Haksız olduğunu düşündüğü bir tahakkuk, faiz veya genel kurul kararı hakkında yazılı itiraz/dayanak belge talebi oluşturabilmek.
- [x] Dairesini satarken alıcıya göstermek üzere güncel "aidat borcu yoktur" ve dönem ekstresi belgesini QR doğrulamalı PDF olarak hızlıca almak.
- [x] Telefon, e-posta, adres, araç plakası ve iletişim izinlerini (SMS/e-posta/push) kendisi güncellemek; gerektiğinde KVKK verilerini indirmek veya hesabını yönetmek.
- [x] Bir aile ferdini (`sakin`) kendi dairesine ekleyerek duyuru ve talep takibinden faydalanmasını (mali veriler kapalı olacak şekilde) sağlamak.
- [x] Evcil hayvan, araç, tadilat veya taşınma bilgilerini yönetime önceden bildirip komşuluk kurallarına uyum sağlamak.

---

## 10. Kiracı (`kiraci`)

### Aidat, Tüketim ve Ödeme
- [x] Yalnızca kendi kira dönemi ve kiracı sorumluluğundaki aidat/tüketim/ortak hizmet borçlarını görmek; ev sahibinin demirbaş borçlarıyla veya eski kiracının geçmiş borçlarıyla karıştırılmamak.
- [x] Merkezi ısıtma (kalorimetre), sıcak su, süzme su/elektrik gibi sayaçlı tüketim faturalarının kendi okuma değerini ve paylaşım formülünü şeffaf görmek.
- [ ] Kredi kartı (Sanal POS) veya havale dekontuyla kolayca ödeme yapıp anında onay durumunu takip etmek.
- [x] Ödeme onaylandığında resmi makbuzunu PDF olarak alıp kira/işyeri muhasebesi veya ev sahibiyle paylaşmak.
- [x] Aynı borcu yanlışlıkla iki kez ödememek; onay bekleyen dekont veya aktif POS oturumu varsa net uyarı görmek.
- [x] Fazla ödeme yaptıysa artan bakiyenin avansında güvende durduğunu ve sonraki aydan mahsup edilebildiğini görmek.
- [x] Ev sahibi gecikmiş bir borcu kendisi adına ödediyse *"Bölümünüzün ilgili dönem borcu malik tarafından ödenmiştir"* bildirimini almak; ancak ev sahibinin ödeme kanalı/dekontu/kişisel bilgilerinin gizli kalmasını sağlamak.
- [x] Ödeme vadesi yaklaşmadan nazik hatırlatma almak; gecikme olursa işleyen faizi şeffaf görmek.

### Günlük Yaşam, Talep ve İletişim
- [ ] Bina duyurularını (su/elektrik/doğalgaz/asansör kesintisi, ilaçlama, bahçe bakımı, çöp saatleri, taşınma kuralları, güvenlik uyarıları) anlık bildirimle almak.
- [x] Ortak alan arızasını (asansör, kapı otomatiği, otopark bariyeri, aydınlatma, temizlik, haşere, su sızıntısı) fotoğraflı talep olarak bildirmek ve çözüm durumunu takip etmek.
- [x] Gürültü, çöp, koku veya otopark işgali gibi komşuluk sorunlarını kimliği gereksiz ifşa edilmeden yönetime iletmek.
- [x] Ortak alanları (havuz, spor salonu, toplantı odası, barbekü, misafirhane, halı saha) kiracı önceliğiyle rezerve edip onay/iptal durumunu takip etmek.
- [ ] Kargo/emanet veya misafir/nakliye/servis geldiğinde güvenliğe önceden bildirim bırakıp kapıda sorun yaşamamak.
- [x] Hedef kitlesi kiracıları da kapsayan bina anketlerine (ör. temizlik saatleri, çöp toplama, servis/otopark düzeni) katılıp görüş bildirmek.
- [x] Kendi araç plakalarını, acil durum kişisini ve iletişim tercihlerini güncel tutmak.
- [ ] İletişim izni (SMS/e-posta/push) ayarlarını yönetip yalnızca gerçekten gerekli bildirimleri almak.

### Taşınma, Çıkış ve Gizlilik
- [x] Eve ilk taşındığında (giriş günü) önceki kiracının borçlarından sorumlu olmadığını teyit edip temiz başlangıç ekstresi görmek.
- [x] Taşınma/nakliye günü için asansör ve saat rezervasyonunu yönetime önceden onaylatmak.
- [x] Evden çıkarken güncel borcunun sıfırlandığına dair resmi/QR doğrulamalı **"borcu yoktur" ekstresi** alıp depozito iadesi için ev sahibine sunmak.
- [x] Kira sözleşmesi bittiğinde dairesiyle ilgili aktif erişimin kapanmasını ama kendi geçmiş ödeme makbuzlarını görmeye devam etmeyi beklemek.
- [x] Hakkında açılmış bir icra/dava süreci varsa dosya özetini ve toplam borcunu şeffaf görebilmek.
- [x] Ev sahibinin kendi özel mülkiyet kararlarına, banka bilgilerine veya diğer dairelerin verilerine asla erişemediği gibi ev sahibinin de kendi özel ödeme kanalını/kişisel mesajlarını görmediğini bilmek.
- [x] KVKK kapsamında kendi verilerini dışa aktarabilmek veya yasal engel yoksa hesabını sildirebilmek.

---

## 11. Ayrılan Malik (`ayrılan malik`)

- [x] Dairesini sattığı tarihten itibaren yeni ev sahibinin borçlarını, yeni kiracının kimlik bilgilerini ve güncel bina iç duyuru/yazışmalarını göremediğinden emin olmak.
- [x] Kendi mülkiyet döneminden kalan eski borçlarını veya alacaklarını yalnızca kendi sorumluluğundaki kayıtlarla sınırlı olarak salt-okunur görüntülemek.
- [x] Kalan eski bir borcu varsa havale/dekont veya online ödeme ile güvenle kapatıp resmi makbuzunu alabilmek.
- [x] Satış öncesi ödediği tüm aidat, demirbaş ve ek bütçelerin eksiksiz dökümünü yıllar sonra bile vergi/dava/muhasebe kanıtı olarak PDF/Excel indirebilmek.
- [x] Satış sonrası kendisine yansıtılan eski bir ek bütçe veya gecikme zammı konusunda itirazı varsa ilgili dönemin **dayanak genel kurul kararını/belgesini** talep etmek.
- [x] Tapu devir tarihine göre ay ortası aidat paylaşımının (kıstelyevm) doğru yapıldığını teyit etmek.
- [x] Eski borcuna dair süren bir icra/dava varsa dosya durumunu ve bakiye özetini şeffaf takip etmek.
- [x] Satış sonrası yanlışlıkla kendisine yeni döneme ait aidat hatırlatması veya bina duyurusu gelmemesini sağlamak.
- [x] Fazla ödemeden kalan bir avans alacağı varsa yeni malike bırakmak veya kendi IBAN'ına iade almak için talep oluşturmak.
- [x] Başka bir apartmanda/sitede hâlâ aktif mülkü varsa hesabını kaybetmeden yalnızca satılan dairenin aktif rolünü sonlandırmak.
- [x] Dava/yasal saklama zorunluluğu yoksa iletişim kanallarını kapatmak veya KVKK kapsamında hesabının silinmesini talep etmek.

---

## 12. Ayrılan Kiracı (`ayrılan kiraci`)

- [x] Taşındıktan sonra yeni kiracının, ev sahibinin veya binanın güncel iç yazışmalarının/duyurularının kendisine kesinlikle kapalı olduğundan emin olmak.
- [x] Yalnızca kendi oturduğu dönemden kalan ödenmemiş aidat, tüketim veya hasar borcunu salt-okunur görmek.
- [x] Kalan eski borcunu online veya dekontlu ödeyip kapatabilmek ve resmi **"borcu yoktur" ekstresi** alabilmek.
- [x] Depozito iadesinde veya muhasebe uyuşmazlığında ev sahibine kanıt sunmak için kendi dönemindeki tüm makbuzları/ekstreyi PDF indirebilmek.
- [x] Çıkış tarihine göre ay ortası aidat ve son sayaç okumasının doğru hesaplandığını kontrol etmek; itirazı varsa dayanak belge talep etmek.
- [x] Eski döneminden kalan bir icra/dava dosyası varsa dosya aşamasını ve güncel borç özetini takip etmek.
- [x] Taşındıktan sonra artık o binanın genel duyuru, kesinti veya anket bildirimlerini almamak.
- [x] Fazla ödemeden kalan bir avans bakiyesi varsa IBAN'ına iade talep edip sonucunu takip etmek.
- [x] Yeni taşındığı başka bir binada aynı telefon/e-posta hesabını temiz şekilde kullanmaya devam etmek.
- [x] Eski borcu kapatılmış ve açık davası yoksa kişisel iletişim tercihlerini kapatmak veya KVKK hesabını silmek.

---

## 13. Hane Halkı / Aile Bireyi (`sakin`)

- [x] Dairenin finansal borçlarını, aidat ekstrelerini, banka bilgilerini veya malik/kiracı özel sözleşmelerini görmeden yalnızca günlük yaşam işlevlerini kullanmak.
- [ ] Bina duyurularını (su/elektrik/asansör/doğalgaz kesintisi, ilaçlama, güvenlik, toplantı, bakım) anlık bildirimle almak.
- [x] Ortak alanlardaki günlük arızaları (merdiven lambası, kapı otomatiği, bahçe musluğu, asansör içi düğme, çöp kokusu) kendi hesabından hızlıca fotoğraflı talep olarak bildirmek.
- [x] Açtığı talebin ne zaman işleme alındığını ve çözüldüğünü takip etmek.
- [x] Bağlı olduğu malik veya kiracı aktifse ortak alan (havuz, spor salonu, toplantı odası, barbekü vb.) rezervasyonu oluşturup takip etmek.
- [x] Tüm hane halkına açık bina anketlerine (ör. temizlik saatleri, bahçe düzeni, etkinlik tercihi) katılarak görüş bildirmek.
- [x] Acil durumlarda (deprem, yangın, gaz kaçağı, güvenlik tehdidi) yönetimden gelen acil durum duyurularını ve önemli numaraları tek dokunuşla görmek.
- [x] Kendi araç plakasını veya acil durum iletişim bilgisini (daire yetkisi dahilinde) yönetime bildirip park/güvenlik uyarılarının ulaşmasını sağlamak.
- [x] Reşit olmayan çocuk veya yaşlı ebeveyn için aşırı karmaşık ekranlardan uzak, sade ve büyük yazılı erişim deneyimi yaşamak.
- [x] Dairedeki malik/kiracı taşındığında veya ayrıldığında kendi `sakin` erişiminin de otomatik ve temiz şekilde kapanmasını beklemek.
- [x] Başkasının kişisel verisine, dairesine veya komşuluk şikayeti detayına erişemediğini bilmek.
- [x] Kendi bildirim tercihlerini ve gizlilik/KVKK izinlerini bağımsızca yönetmek.

---

## 14. Personel / Kapıcı / Teknik / Temizlik / Güvenlik / Danışma (`personel`)

### 14.1. Ortak Personel Beklentileri
- [x] Karmaşık muhasebe/yönetim ekranlarını ve sakin borçlarını görmeden yalnızca kendi görev alanına özel sade iş listesiyle çalışmak.
- [x] Kendisine yeni bir görev/arıza atandığında anlık bildirim almak ve aciliyet seviyesini (normal / acil / kritik) hemen görmek.
- [x] İşe başladığında "işleme alındı" durumunu işaretleyip iş bitince öncesi/sonrası fotoğrafı ve kısa notla "çözüldü" olarak kapatmak.
- [x] Görev sırasında malzeme/yedek parça ihtiyacı doğarsa yöneticiye hızlıca not ve tahmini ihtiyaç listesi iletmek.
- [x] Rutin kontrol sırasında fark ettiği yeni bir ortak alan arızasını veya güvenlik riskini yöneticiye talep olarak açmak.
- [x] Bina duyurularını, vardiya/izin çizelgesini ve acil durum iletişim numaralarını tek yerde görmek.
- [ ] Kendi iş güvenliği (İSG) uyarılarını, kullanması gereken ekipman kurallarını ve periyodik bakım takvimini görmek.
- [x] İşten ayrıldığında tüm bina veri ve uygulama erişimlerinin anında kapanmasını sağlamak.

### 14.2. Kapıcı / Hizmetli
- [x] Günlük çöp toplama, merdiven/lobi temizliği, bahçe sulama, kazan/pompa kontrolü gibi tekrarlayan görevleri kontrol listesi (checklist) halinde takip etmek.
- [x] Hangi dairenin tadilat/taşınma/izinli olduğunu bilip kapıda veya serviste sürpriz yaşamamak.
- [x] Elektrik/su/doğalgaz sayaçlarını toplu okuma günlerinde daire/blok sırasıyla hızlı ve hatasız not etmek (veya fotoğrafını çekmek).
- [x] Teslim aldığı kargo/emanet veya bina içi kayıp eşyaları kayıt altına alıp sahibine güvenle ulaştırmak.
- [x] Yıllık izin, rapor ve resmi tatil günlerini yöneticiyle şeffaf koordine etmek.

### 14.3. Teknik Personel
- [x] Asansör, hidrofor, jeneratör, kazan dairesi, havuz motoru, yangın pompası, elektrik panosu ve kamera sistemi arızalarına öncelikli müdahale etmek.
- [x] Yapılan tamirlerin tarihçesini (hangi parça değişti, ne zaman tekrar arızalandı) görerek kronik arızaları erken teşhis etmek.
- [x] Dışarıdan gelen servis/bakım firmasına (tedarikçiye) sahada eşlik edip yapılan işin gerçekten tamamlandığını fotoğraf/notla doğrulamak.
- [x] Kritik teknik odalarda (trafo, kazan, çatı, su deposu) yapılan periyodik ölçümleri (basınç, klor/pH, sıcaklık, jeneratör test çalışması) zaman damgalı kaydetmek.
- [x] Enerji/su tasarrufu veya sızıntı şüphesi (olağandışı sayaç tüketimi) gördüğünde yöneticiye erken uyarı vermek.

### 14.4. Temizlik Personeli
- [x] Günlük, haftalık ve aylık derin temizlik planını blok/kat/ortak alan bazında görmek ve tamamladıklarını işaretlemek.
- [x] Temizlik malzemesi/kimyasal stoğu azaldığında (çamaşır suyu, yüzey temizleyici, çöp poşeti, eldiven) yöneticiye eksikleri bildirmek.
- [x] Lobi, asansör, spor salonu, havuz çevresi veya otoparkta oluşan ani kirlilik/dökülme taleplerine hızla yönlendirilmek.
- [x] Kullanılan temizlik kimyasallarının güvenlik talimatlarını (MSDS/karıştırmama uyarısı) ve ıslak zemin uyarı kurallarını uygulamak.

### 14.5. Güvenlik ve Danışma Görevlisi
- [x] Siteye gelen misafir, kurye, yemek siparişi, teknik servis, emlakçı veya nakliye aracının girişini (plaka, saat, gidilecek daire, ziyaret amacı) saniyeler içinde kaydetmek.
- [x] Önceden daire tarafından bildirilmiş (onaylı) misafirleri kapıda bekletmeden hızla doğrulayıp içeri almak.
- [x] Ziyaretçi veya araç siteden çıkarken çıkış kaydını kapatıp içeride kalan yabancı araç/kişi listesini anlık görebilmek.
- [x] Yolu kapatan, yanlış park eden, farı açık kalan veya çekilmesi gereken bir aracın **plakasını sorgulayıp** ilgili daireye ulaşmak; ancak sistemin toplu veri taramasına izin vermediğini ve her sorgunun denetim izine düştüğünü bilmek.
- [x] Ortak alan rezervasyon taleplerini kurallara ve yoğunluğa göre onaylamak/reddetmek; kullanım sonrası anahtar/teslim/hasar durumunu not etmek.
- [x] Gece vardiyasında gerçekleşen güvenlik olaylarını (şüpheli durum, kavga, hırsızlık şüphesi, kamera kör noktası, açık kapı, yangın alarmı) fotoğraflı ve zaman damgalı raporlayıp sabah yöneticiye eksiksiz devretmek.
- [x] Vardiya değişiminde devam eden olayları, içerideki misafirleri, teslim alınmış emanetleri ve arızalı kapı/kameraları yeni güvenlik görevlisine tutanakla devretmek.
- [x] İtfaiye, ambulans, polis veya AFAD geldiğinde hangi blok/giriş/asansörün kullanılacağını ve acil durum bilgisini en hızlı şekilde yönlendirmek.
- [x] Taşınma, tadilat veya yüksek sesli çalışma saatleri dışında gelen ekipleri kurallara uygun durdurup yöneticiyi bilgilendirmek.
- [x] Daire sahiplerinin telefon, borç veya özel hayat bilgilerini hiçbir koşulda üçüncü kişilere veya kuryelere ifşa etmemek.

---

## 15. Tedarikçi / Bakım Firması / Esnaf (`tedarikci`)

### İş Emirleri ve Saha Operasyonu
- [x] Site sakinlerinin kişisel verilerini, borçlarını veya başka tedarikçilerin tekliflerini görmeden yalnızca kendisine atanan işleri görmek.
- [x] Yönetici tarafından atanan yeni arıza/bakım talebini kabul etmek veya yoğunluk/kapsam dışı gerekçesiyle reddetmek.
- [x] İş emrinin adresini, blok/ortak alan detayını, sorunun fotoğraflarını ve sahadaki iletişim kişisini net görmek.
- [x] Saha ekibi işe giderken/başladığında/bitirdiğinde durumu güncelleyip servis raporu, kullanılan parça listesi ve fotoğraf eklemek.
- [x] Ek iş veya yüksek maliyetli parça değişimi gerekiyorsa yöneticiye ön fiyat/teklif sunup onay almadan işlem yapmamak.
- [x] Asansör, jeneratör, yangın sistemi, hidrofor, havuz veya haşere ilaçlama gibi periyodik bakım sözleşmelerinde aylık/yıllık takvimi site yönetimiyle ortak takip etmek.
- [x] Tamamlanan işin yönetici tarafından onaylanan teslim/kabul tutanağını arşivleyip olası ayıplı iş/garanti anlaşmazlığında kanıt olarak saklamak.

### Teklif, Sözleşme, Fatura ve Cari Hesap
- [x] Yönetimin açtığı alım/bakım işlerine fiyat teklifi ve garanti şartları sunmak.
- [x] Kestiği faturaların/hakedişlerin site yönetiminde kayda alındığını, onaylandığını ve ödeme vadesini şeffafça takip etmek.
- [x] Kısmi veya taksitli ödemelerde kalan alacağını, kesintileri (stopaj, teminat, gecikme cezası) ve ödeme tarihlerini kendi cari ekstresinde görmek.
- [x] Gecikmiş bir alacağı için site yönetimine sistem içinden nazik ödeme hatırlatması iletmek.
- [x] Kendi şirket unvanı, vergi no, iletişim bilgileri ve IBAN bilgisinin yalnızca aktif çalıştığı yapının yöneticisi tarafından görüldüğünden emin olmak.
- [x] Sözleşme bitiş tarihi yaklaşırken yenileme veya yeni dönem teklif hatırlatması almak.
- [x] Birden fazla apartman ve siteye hizmet veren bir firma olarak tüm müşteri yapılarındaki açık iş emirlerini, bakım takvimini ve alacaklarını tek panelden birbirine karıştırmadan yönetmek.
- [x] İş/sözleşme sona erdiğinde aktif bina erişimlerinin kapanmasını ama kendi geçmiş fatura/ödeme/servis kayıtlarının yasal saklama süresince korunmasını beklemek.
- [x] Bir müşteri sitesinde yöneticilik veya denetçilik rolü de varsa çıkar çatışması kuralına uyarak kendi faturalarının denetim dışı bırakıldığını bilmek.

---

## 16. Avukat / Hukuk Müşaviri (`avukat`)

### Dava / İcra Kabulü ve Dosya Hazırlığı
- [x] Diğer sakinlerin kişisel/mali verilerine erişmeden yalnızca kendisine atanan dava, icra ve hukuki danışmanlık dosyalarını görmek.
- [x] Yönetimin icra/dava açılması için gönderdiği dosya önerisini incelemek; borçlu kimliği, mülkiyet/kiracı sorumluluğu, zamanaşımı ve dayanak belge eksikliği varsa gerekçesiyle reddedip eksik belge talep etmek.
- [x] KMK uyumlu eksiksiz **icra dökümünü** (tarih-tarih anapara, gecikme tazminatı, kısmi ödemeler, ihtar tarihi, dayanak işletme projesi ve genel kurul kararları, resmi PDF) tek pakette indirmek.
- [x] Borçlunun müteselsil sorumlu (kiracı + kat maliki) olup olmadığını ve hisseli mülkiyette tüm hissedar paylarını net görmek.
- [x] Daire satış, ölüm/miras (intikal), iflas veya icra ihalesi geçirdiyse doğru yasal muhatabı (eski malik, yeni malik, mirasçı, iflas masası) ayırt edebilecek dönem tarihçesine erişmek.
- [x] Ödeme emri ve ihtarname hazırlığında borçlunun son kayıtlı adres/iletişim verisini (maskeleme/audit korumasıyla) hukuki tebligat için kullanabilmek.

### Dosya Takibi, Masraflar ve Tahsilat Mutabakatı
- [x] Her dosyanın hukuki aşamasını (ihtarname → icra takibi → ödeme emri tebliğ → itiraz → itirazın iptali davası → kesinleşme → haciz/satış → tahsilat → kapama/sulh/feragat) güncel tutup yöneticiye şeffaf raporlamak.
- [x] Duruşma, tebligat, itiraz süresi veya haciz yenileme tarihlerini takip edip süre kaçırma riskini sıfırlamak.
- [x] Dosya için yaptığı resmi masrafları (başvuru harcı, peşin harç, tebligat, posta, bilirkişi, keşif, vekalet ücreti) makbuz/belgesiyle birlikte yönetimin onayına sunmak.
- [x] Onaylanan masraf ve vekalet ücretlerinin iki ayrı zincir olarak net takip edilmesi: **avukata ödeme tahakkuku (`açık` → ödendiğinde `kapalı`)** ve borçluya yansıtılan **masraf/vekalet tahakkuku (`açık` → tahsil edildiğinde `kapalı`)**.
- [x] Borçlu icra dairesine veya doğrudan hukuk bürosuna ödeme yaptığında bunu sisteme bildirip site yönetimiyle çift tahsilat olmadan kuruşu kuruşuna mutabakat sağlamak.
- [x] Borçlu taksitlendirme/ödeme taahhüdü (icra taahhüdü) teklif ettiğinde şartları yöneticiye sunup onay sonrası taahhüt takibini yürütmek.
- [x] Dosya tahsilat, sulh, feragat veya ret ile kesin kapandığında (terminal durum) sistemde faiz işleyişinin otomatik durduğunu ve dosyanın kilitlendiğini doğrulamak.

### İcra Dışı Hukuki Konular ve Yetki Güvenliği
- [x] Aidat dışı davaları da (ortak alana müdahalenin men'i, kaçak yapı/tadilat, komşuluk hukuku, tedarikçi ayıplı iş, işçi/kapıcı kıdem/ihbar davası, sigorta rücu, genel kurul kararı iptal davası) aynı hukuk modülünde takip etmek.
- [x] Yöneticiye toplantı öncesi hukuki görüş, ihtarname şablonu veya genel kurul yeter sayısı doğrulaması sunabilmek.
- [x] Birden fazla siteye hizmet veren hukuk bürosu olarak tüm müşteri sitelerindeki dosyaları, bekleyen masrafları ve tahsilat başarı oranlarını ayrı ayrı izleyebilmek.
- [x] Aynı yapıda hem avukat hem yönetici/denetçi rolü varsa çıkar çatışması kuralına (şeffaflık işaretlemesi / denetim dışı bırakılma) tam uymak.
- [x] Vekalet süresi bittiğinde veya görevden azledildiğinde aktif dosya erişimlerinin kapatılmasını, ancak kendi geçmiş vekalet ücreti/cari kayıtlarının güvenle saklanmasını beklemek.

---

## 17. Genel Kurul Vekili (`vekil`)

- [ ] Kat malikinden aldığı yasal vekaletnameyi (malik adı, daire no, toplantı tarihi/türü, ıslak imza/noter veya davet kodu) doğrulayarak **yalnızca ilgili genel kurula** özel geçici erişim almak.
- [x] Yapının diğer mali defterlerine, bireysel sakin borçlarına veya özel belgelerine erişmeden yalnızca gündem, bütçe taslağı ve oylanacak ek belgeleri görmek.
- [x] Birden fazla malikten vekalet aldıysa KMK'daki azami vekalet temsil sınırını (oy/yüzde limiti) aşmadığını sistem üzerinden doğrulamak.
- [x] Hazirun cetvelinde temsil ettiği malik(ler)in arsa payları ve daire bilgileriyle doğru listelendiğini toplantı öncesi teyit etmek.
- [x] Malikin verdiği yazılı oy talimatına uygun şekilde (ör. madde 1 kabul, madde 2 ret, madde 3 çekimser) her bir malik adına ayrı ayrı oy kullanmak.
- [x] Oylarının ve varsa temsil ettiği malikin muhalefet şerhinin toplantı tutanağına doğru işlendiğini görmek.
- [x] Toplantı tamamlandığında veya vekalet süresi dolduğunda geçici erişiminin otomatik kapandığını bilmek.
- [x] Vekalet veren malikle toplantı sonrası onaylanmış karar özetini ve tutanak doğrulama kodunu güvenle paylaşabilmek.
- [x] Kendi vekaletnamesi malik tarafından toplantı öncesi iptal edilirse erişiminin anında sonlandığını ve oy kullanamadığını bilmek.
- [x] Aynı genel kurulda kendisi de kat maliki ise kendi oyu ile vekalet oylarının ayrı satırlarda ve hatasız sayıldığını teyit etmek.

---

## 18. Ziyaretçi / Kurye / Misafir / Dış Taraflar & Resmi Denetim

### Ziyaretçi, Misafir, Kurye ve Nakliyeci
- [ ] **Davetli Ziyaretçi / Misafir:** Daire sakininin önceden gönderdiği QR/kod veya plaka bildirimiyle kapıda gereksiz beklemeden hızlı ve güvenli giriş yapmak; misafir otoparkına doğru yönlendirilmek.
- [ ] **Kurye / Yemek / Paket Dağıtım:** Gideceği dairenin onayıyla kontrollü giriş yapmak ve apartman/site güvenliği ile teslim kurallarına uygun hareket etmek.
- [ ] **Nakliye / Taşınma / Tadilat Ekibi:** İzin verilen gün ve saat aralıkları dışında çalışmama kuralını, yük asansörü kullanım şartlarını ve ortak alan koruma beklentisini kapıda net bilmek.

### Gayrimenkul İşlemleri (Tapu Alıcısı / Emlakçı / Banka Eksperi)
- [ ] **Tapu Alıcısı / Emlakçı:** Malik izniyle dairenin güncel **"aidat borcu yoktur"** durumunu ve yakın zamanda alınmış büyük demirbaş/mantolama/asansör kararlarını QR doğrulamalı belgeyle teyit ederek sürpriz borçtan korunmak.
- [ ] **Emlakçı / Kiracı Adayı:** Binanın ortalama aylık aidatını, ısınma sistemini (merkezi/bireysel), otopark imkanını, evcil hayvan ve taşınma kurallarını malik/yönetim izniyle önceden öğrenmek.
- [ ] **Konut Kredisi / Banka Eksperi:** Binanın yapı/bağımsız bölüm bilgilerini, sigorta/DASK ve resmi yönetim bilgilerini doğrulayabilmek.

### Sigorta, Denetim, Mali ve Resmi Kurumlar
- [ ] **Sigorta Şirketi / Eksper:** Su baskını, yangın, fırtına, deprem veya üçüncü şahıs hasarı sonrası bina poliçesini, periyodik bakım raporlarını, hasar anındaki talep/fotoğraf tutanağını ve onarım faturalarını yönetici aracılığıyla eksiksiz almak.
- [x] **Bağımsız Mali Müşavir (SMMM):** Apartman/site personelinin aylık bordro, SGK, muhtasar/stopaj ve yıllık beyannameleri için temiz gelir-gider, personel ödemeleri ve fatura özetlerini güvenli Excel/CSV ve PDF olarak almak.
- [ ] **Belediye / Asansör Muayene Kuruluşu (A Tipi):** Asansör periyodik kontrol etiketlerini, bakım sözleşmelerini ve geçmiş arıza/revizyon kayıtlarını sahada hızlıca incelemek.
- [ ] **İSG Uzmanı / İşyeri Hekimi:** Personel özlük, eğitim sertifikaları, risk değerlendirme raporu ve acil durum eylem planına düzenli erişim/arşiv kontrolü yapmak.
- [ ] **Vergi / SGK / Çalışma Bakanlığı / Zabıta Denetçisi:** Denetim anında yönetici tarafından üretilen QR doğrulamalı İşletme Defteri, Karar Defteri, bordro ve ödeme kayıtlarını eksiksiz ve değiştirilemez biçimde incelemek.
- [ ] **Banka / Noter / İcra Dairesi:** Yönetici değişikliğinde yeni yöneticinin imza/temsil yetkisini, genel kurul kararını ve devir-teslim özetini resmi doğrulama koduyla teyit edebilmek.
- [ ] **Komşu Apartman / Site Yöneticisi:** Ortak bahçe duvarı, ortak kanalizasyon hattı, ortak yol veya çevre aydınlatması gibi komşu yapıları ilgilendiren gider paylaşımları ve teknik yazışmalar için belgeli mutabakat yürütebilmek.

---

## 19. Çoklu Rol, Çıkar Çatışması ve Gerçek Hayat Kriz Senaryoları

### 19.1. Çoklu Rol ve Çapraz Portföy
- [x] Aynı kişinin hem **A Sitesi'nde yönetici**, hem **B Apartmanı'nda kat maliki**, hem **C Sitesi'nde denetçi**, hem **D Sitesi'nde kiracı** olduğu durumda tek hesapla yapılar arasında sıfır veri sızıntısıyla anında geçiş yapabilmesi.
- [x] Bir kişinin aynı dairede hem `malik` hem geçmişte `kiraci` olması durumunda eski kiracı kayıtları ile güncel malik kayıtlarının birbirine karışmadan tarihsel olarak ayrılması.
- [x] Profesyonel bir yöneticinin hem kendi oturduğu binada `malik` hem de yönettiği 30 müşteri sitesinde `orgYoneticisi` olarak tek kimlikle güvenli çalışması.
- [x] Bir tedarikçi veya avukatın aynı sitede daire satın alıp `malik` olması halinde iki rolünün (ticari cari vs daire aidatı) tamamen ayrı tutulması.

### 19.2. Çıkar Çatışması ve Görevler Ayrılığı (SoD)
- [x] Aynı yapıda (veya bağlı üst site / alt blok hiyerarşisinde) **`yonetici` + `denetci`** rollerinin asla aynı kişide birleşememesi.
- [x] **`organizasyonYoneticisi`** veya **`sistemYoneticisi`** rolündeki birinin müşteri yapısında `denetci` olarak atanamaması.
- [x] Yönetici aynı zamanda yapıda `malik`, `kiraci`, `tedarikci` veya `avukat` ise kendi bölümü/carisi/davasına yaptığı her işlemin `kendiIslemiMi` olarak otomatik işaretlenip denetçiye ve üst yönetime bildirilmesi.
- [x] Eski bir yöneticinin `denetci` seçilmesi halinde kendi görev dönemine ait kayıtlara denetim erişiminin otomatik engellenmesi (cooling-off).
- [x] Çoklu yönetici (yönetim kurulu) bulunan yapıda bir yöneticinin diğer aktif yöneticiyi tek başına görevden alamaması; değişikliğin yalnızca genel kurul kararı, üst yönetim veya resmi devir-teslimle yapılabilmesi.
- [x] Denetçi aynı yapıda `tedarikci` veya `avukat` ise kendi faturalarını ve davalarını kendi denetim ekranında görememesi/onaylayamaması.

### 19.3. Mülkiyet, Hukuk ve Ailevi Özel Durumlar
- [x] **Malikin vefatı ve miras (intikal):** Malik vefat ettiğinde iletişim/hatırlatma kanallarının saygılı ve doğru yönetilmesi, mirasçılar belirlenene kadar borcun daireye birikmeye devam etmesi, veraset ilamı sonrası yeni hissedarlara eksiksiz devredilmesi.
- [x] **Boşanma veya aile içi hisse devri:** Dairenin eski eşten diğer eşe devredilmesi halinde iletişim, oy hakkı ve borç sorumluluğunun yeni duruma göre tarihsel kesitli güncellenmesi.
- [x] **Haciz, iflas veya icra yoluyla satış (ihale):** Daire icra ihalesiyle el değiştirdiğinde eski dönem borç takibinin ihale alıcısına yanlışlıkla yüklenmemesi; hukuki sorumluluk ayrımının temiz korunması.
- [x] **Kaçak kullanım / kira sözleşmesiz oturan (işgalci):** Malik dışındaki kişinin yasal sözleşme olmadan oturduğu durumlarda sorumluluğun tapu malikinde kalması ve güvenlik/talep kayıtlarının kontrollü yürütülmesi.
- [x] **Genel kurul kararının mahkemece iptali:** Alınan bir ek bütçe, yönetici seçimi veya gider paylaşım kararının sonradan mahkemece iptal edilmesi halinde etkilenen tüm işlemlerin şeffafça işaretlenmesi ve iade/yeniden hesaplama/devir planının yönetilmesi.
- [x] **Kayıp ıslak imzalı karar defteri / yönetici ortadan kaybolması:** Eski yöneticinin görevi bırakmadan iletişimi kesmesi halinde yeni seçilen yöneticinin noter/mahkeme/genel kurul kararı dayanağıyla yönetimi devralabilmesi ve eski erişimlerin güvenli kapatılması.
- [x] **İnşaattan yeni teslim / müteahhit dönemi:** Yapı henüz %100 oturulmamışken satılmamış dairelerin müteahhit sorumluluğunda takip edilmesi, kademeli iskân ve ilk genel kurul sürecinin kesintisiz yönetilmesi.

### 19.4. Afet, Acil Durum ve Fiziki Güvenlik Krizleri
- [x] **Deprem / yangın / büyük su baskını / fırtına:** Tüm sakinlere anında yüksek öncelikli acil durum duyurusu gönderilmesi, hasar tespit fotoğraflarının/taleplerinin daire/blok bazında hızla toplanması, toplanma alanı ve acil numaraların paylaşılması.
- [x] **Afet sonrası sigorta ve ek bütçe:** Hasar fotoğraflarının ve bakım belgelerinin tek sigorta/eksper dosyasında toplanması, acil onarım harcamalarının karar/gerekçeli olarak hızla ama şeffaf yapılması.
- [x] **Asansörde kalma / gaz kaçağı / elektrik çarpması riski:** Acil kritik arıza bildiriminin normal taleplerin önüne geçip ilgili teknik ekip ve yöneticiye anlık ulaşması ve olay tutanağının tutulması.
- [x] **Bina içi salgın / haşere / su deposu kirliliği:** Etkilenen blok/dairelere hedefli sağlık/temizlik duyurusu yapılması ve laboratuvar/ilaçlama raporunun arşivlenmesi.

### 19.5. Ödeme, Banka, Teknik Kesinti ve Güvenlik Krizleri
- [x] **Mükerrer işlem ve yarış durumu (race condition):** Yönetici dekont onaylarken sakinin aynı anda Sanal POS ile ödeme başlatması veya iki yöneticinin aynı anda aynı cüzdandan ödeme çıkması halinde bakiyenin asla eksiye/tutarsızlığa düşmemesi.
- [x] **Çift banka ekstresi / çift dekont:** Aynı banka satırının veya aynı dekont görselinin ikinci kez işlenmek istenmesi halinde sistemin otomatik engelleyip kullanıcıyı uyarması.
- [ ] **Sanal POS kesintisi / 3DS düşmesi / chargeback:** Karttan para çekildiği halde bağlantı koptuğunda ödemenin kaybolmadan otomatik mutabık kalınması; banka itirazı (chargeback) geldiğinde borcun ve cüzdanın kontrollü geri alınması.
- [x] **Yanlışlıkla gönderilen toplu bildirim:** Yanlış dairelere veya yanlış tutarla SMS/push gönderildiğinde hatanın anında fark edilip düzeltme bilgilendirmesi geçilmesi ve gereksiz kalan kuyruk mesajlarının iptal edilmesi.
- [x] **Telefonun çalınması veya hesabın ele geçirilme şüphesi:** Kullanıcının tek dokunuşla tüm açık cihazlardan çıkış yapabilmesi (`tumCihazlardanCikisYap`) ve yeni oturumları doğrulayabilmesi.
- [x] **KVKK veri silme vs 10 yıllık yasal saklama çatışması:** Borcu/davası olan bir kullanıcının "tüm verilerimi sil" talebi geldiğinde yasal saklama zorunluluğu olan defter/dekont/dava kayıtlarının korunması, iletişim kanalları ve reddedilmiş geçici dosyaların güvenle silinmesi ve kullanıcıya anlaşılır gerekçe sunulması.
- [x] **Veri ihlali şüphesi:** Herhangi bir yetkisiz erişim veya veri sızıntısı şüphesinde audit kayıtlarından etki alanının hızla tespit edilmesi ve yasal 72 saatlik bildirim yükümlülüğünün desteklenmesi.
- [x] **Kötü internet / offline saha çalışması:** Bodrum kat, kazan dairesi veya otoparkta zayıf sinyal varken fotoğraf/talep/sayaç girişinin kaybolmaması ve bağlantı geldiğinde çift kayıt üretmeden güvenli gönderilmesi.

### 19.6. Kapsayıcılık, Erişilebilirlik ve Uzun Ömürlülük
- [x] **Otomatik ve manuel tema (`dark mode`):** Cihazın sistem tema ayarına göre otomatik karanlık/aydınlık modda açılması; kullanıcının istediğinde manuel seçim (sistem / açık / koyu) yapabilmesi ve her iki modda okunabilir kontrastın korunması.
- [x] **Yaşlı ve düşük dijital okuryazarlığa sahip kullanıcılar:** Büyütülmüş yazı tipi (`2.0x`), yüksek kontrast, sade Türkçe etiketler ve ekran okuyucu desteğiyle taşma veya kaybolma yaşamadan borç görme/ödeme/duyuru okuma.
- [x] **Farklı ekran boyutları:** Küçük akıllı telefonlardan (`360–390 px`), katlanabilir telefonlara, tabletlere ve geniş masaüstü monitörlere kadar hiçbir ekranda yatay kaydırma/taşma olmadan tutarlı kullanım.
- [x] **Dil ve zaman dilimi tutarlılığı:** Yurt dışındaki maliklerin ödeme/vade/genel kurul tarihlerini `Europe/Istanbul` saat dilimine göre çelişkisiz görmesi; Türkçe karakter aramasının (`ş/s, ı/i, ğ/g, ü/u, ö/o, ç/c`) her ekranda kusursuz çalışması.
- [ ] **Çok yıllı kullanım ve büyüme:** 5–10 yıl boyunca kullanılan 1.000+ daireli bir sitede geçmiş yıllara ait on binlerce kayıt ve belgenin sistem hızını düşürmeden hızlı aranabilir, raporlanabilir ve yasal saklama süresince değiştirilemez kalması.
- [x] **Uygulama veya firma değişikliği (vendor lock-in olmaması):** Bir apartman veya site başka bir sisteme geçmek isterse tüm kendi verisini (yapı, bölüm, kişiler, defter, fatura, dekont, karar, belge) açık, standart ve okunabilir formatlarda eksiksiz dışa aktarabilmesi.
