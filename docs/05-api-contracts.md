# 05 — API Sözleşmeleri, State Machine ve Adaptörler

> Tüm Edge Function uç noktaları `/v1/` prefix'iyle (`POST /v1/rpc/{rpcAdi}`, `POST /v1/webhooks/sanal-pos/{saglayici}`, `POST /v1/webhooks/sms/{saglayici}`, `POST /v1/webhooks/eposta/{saglayici}`) sunulur. Breaking değişiklikte en az `30 gün` paralel sürüm desteği sağlanır. Tüm isteklerde `X-App-Version` header'ı gönderilir; `MIN_SUPPORTED_VERSION` altındaysa `426 Upgrade Required` (`GUNCELLEME_GEREKLI`) döner.

---

## 1. Standart Zarf, Hata Kodları ve HTTP Eşlemesi

- **Başarılı Liste Yanıtı (Keyset Cursor Pagination):** `{ "ok": true, "items": [], "nextCursor": string | null, "hasMore": boolean }` (istek: `limit: 1..100`, varsayılan `25`, `cursor` = opaque Base64url JSON `{ "s": "<sortValue>", "id": "<id>" }`, `sortBy` sunucu tablo bazlı allowlist).
- **Örnek JSON Sözleşmeleri (Standart Zarf):**
  - `POST /v1/rpc/hizliKurulumTamamla` → İstek: `{ "idempotencyKey": "uuid", "yapiAdi": "Çınar Apt.", "daireSayisi": 12, "aidatKurus": 100000, "iban": "TR..." }` | Yanıt: `{ "ok": true, "yapiId": "...", "projeId": "...", "cuzdanId": "...", "sablonId": "...", "claimRefreshRequired": true }`.
  - `POST /v1/rpc/giderKaydetVeOde` → İstek: `{ "idempotencyKey": "uuid", "yapiId": "...", "karsiTarafId": "...", "kategoriKodu": "elektrik", "tutarKurus": 250000, "cuzdanId": "...", "yontem": "bankaHavale", "zamani": "2026-12-25", "aciklama": "...", "dekontPath": null }` | Yanıt: `{ "ok": true, "tahakkukId": "...", "tahsilatId": "..." }`.
  - `POST /v1/rpc/avukatDavaOneriKararVer` → İstek: `{ "yapiId": "...", "davaId": "...", "onaylaMi": true, "aciklama": "..." }` | Yanıt: `{ "ok": true, "davaId": "...", "durum": "..." }`.
- **Hata Zarfı:** `{ "ok": false, "code": "...", "message": "...", "requestId": "uuid", "details": {} }`.
- **HTTP Status Eşlemesi:**
  - `400`: `DOSYA_GECERSIZ`
  - `401`: `KIMLIK_DOGRULANMADI`
  - `403`: `YETKI_YOK`, `ABONELIK_SURESI_DOLDU`
  - `404`: `KAYIT_BULUNAMADI`
  - `409`: `IDEMPOTENCY_CAKISMA`, `GECERSIZ_DURUM_GECISI`, `AKTIF_ODEME_VAR`, `ODEME_ZAMAN_ASIMI`, `DONEM_KAPALI`, `DONEM_KAPATILMADI`, `BUTCE_LIMITI_ASILDI`, `YETERSIZ_BAKIYE`, `REPLAY_LIMIT_ASILDI`, `KOTA_ASILDI`, `YETERSIZ_SMS_KONTORU`, `SON_YONETICI`, `SON_SISTEM_YONETICISI`
  - `413`: `DOSYA_BOYUT_ASILDI`
  - `415`: `DESTEKLENMEYEN_MEDYA_TIPI`
  - `422`: `TUTAR_UYUSMAZLIGI`, `EKSIK_SAYAC_OKUMASI`
  - `429`: `RATE_LIMIT_ASILDI`
  - `503`: `BAKIM_MODU`
  - `504`: `AG_ZAMAN_ASIMI`

### `idempotency_keys` Eşzamanlılık Protokolü
Her mutasyon RPC'si transaction başında `INSERT INTO idempotency_keys (idempotency_key, actor_uid, yapi_id, rpc_adi, request_hash, sonuc, expires_at) VALUES (...) ON CONFLICT (idempotency_key) DO NOTHING` çalıştırır:
1. `(actor_uid, rpc_adi, request_hash)` üçlüsünden herhangi biri farklıysa → `409 IDEMPOTENCY_CAKISMA`.
2. `sonuc IS NOT NULL` → kayıtlı yanıt tekrar çalıştırılmadan döndürülür.
3. `sonuc IS NULL` (eşzamanlı devam eden ilk istek) → `409 IDEMPOTENCY_CAKISMA` + `details.retryAfterSeconds = 2`.

---

## 2. Durum Geçiş Matrisi (State Machine)

- **`TalepDurumu`:** `acik → inceleniyor → islemde → cozuldu → kapatildi` (`acik`/`inceleniyor → kapatildi`; `tedarikci` ve `teknik`/`temizlik` personeli `islemde → cozuldu` [malzeme/dış masraf yoksa fotoğraf opsiyonel]; mazeret notuyla `islemde → acik`; **hatalı fatura/eksik iş gerekçesiyle `yonetici` tarafından `cozuldu → islemde`**; `kapatildi` onayı yalnızca `yonetici`).
- **`RezervasyonDurumu`:** `onayBekliyor → onaylandi / reddedildi / iptalEdildi`; `onaylandi → iptalEdildi`.
- **`DavaDurumu`:** `hazirlik → icraTakibi / davaAcildi → istinaf → sonuclandi → tahsilEdildi`, `icraTakibi → davaAcildi`; terminal kapanış: `reddedildi` / `feragat` / `sulh` (`yasal_takip_bitis_tarihi` set edilir).
- **`BankaHareketDurumu`:** `beklemede → onerildi → eslesti`, `beklemede → eslesti`, `beklemede/onerildi → yokSayildi`.
- **`OdemeBildirimDurumu`:** `beklemede → onaylandi / reddedildi`.
- **`OdemeNiyetDurumu`:** `baslatildi → isleniyor → basarili / basarisiz / zamanAsimi`; `zamanAsimi → basarili` *(yalnızca imzalı geç webhook veya `odemeNiyetiDurumKontrolCron` kesin onayıyla + `denetim_kayitlari` + yönetici uyarısı)*; `basarili → kismiIadeEdildi / iadeEdildi / chargeback`; `kismiIadeEdildi → kismiIadeEdildi / iadeEdildi / chargeback`.
- **`DavetDurumu`:** `bekliyor → kabulEdildi / iptalEdildi / zamaniDoldu`.
- **`KullaniciDurumu`:** `onayBekliyor → aktif ↔ askiyaAlindi`; `aktif/askiyaAlindi → engellendi / silindi`.
- **`DevirTeslimDurumu`:** `hazirlaniyor → onayBekliyor → tamamlandi / itirazli` (`7 gün` devreden yanıtsızlıkta otomatik `itirazli`).

---

## 3. RPC / Edge Function Sözleşmeleri

| Uç Nokta | Faz | Girdi (Özet) | Çıktı | Yetkili Roller |
|---|---|---|---|---|
| `yapiOlustur` / `bolumOlustur` / `blokOlustur` | F1 | `yapi/bolum/blok payload` | `id, claimRefreshRequired?, uyari?` | `oturum`/`yonetici`/`orgYon.` |
| `hizliKurulumTamamla` | F1 | `yapiAdi, yapiTuru ('apartman'\|'site'), blokSayisi?, tumBloklariYonet?, daireSayisi (site için blok başına), aidatKurus, iban?` | `yapiId, projeId, cuzdanId, sablonId, blokSayisi, toplamBolumSayisi` | `oturum` |
| `kisiOlustur` / `kisiGuncelle` / `iletisimGuncelle` | F1 | `kisi/iletisim payload` | `kisiId` | `yonetici`, `orgYon.` |
| `davetOlustur` / `davetDogrulaVeSahiplen` | F1 | `kisiId, hedef / davetKodu` | `davetId / authClaimOk, claimRefreshRequired` | `yonetici` / `oturum` |
| `kisiBirlestir` *(internal)* | F1 | `yapiId, eskiYerelKisiId, yeniGlobalKisiId` | `aktarilanTahakkukAdet, birlesenAvansKurus` | `service_role` |
| `isletmeProjesiKaydet` / `isletmeProjesiKesinlestir` | F1 | `proje payload / projeId, kararId?` | `projeId, kesinlestiMi` | `yonetici`, `orgYon.` |
| `butceGuncelle` / `cuzdanOlustur` / `cuzdanGuncelle` | F1 | `butce / cuzdan payload` | `id` | `yonetici`, `orgYon.` |
| `tahakkukOlustur` / `topluBorclandirmaOlustur` | F1 | `idempotencyKey, yapiId, ..., tutarKurus, dagitimModeli?, kararId?` | `tahakkukId / topluIslemId, uretilenAdet` | `yonetici`, `orgYon.` |
| `giderKaydetVeOde` / `gelirKaydetVeTahsilEt` | F1 | `idempotencyKey, yapiId, karsiTaraf, kategoriKodu, tutarKurus, cuzdanId, yontem, dekontPath?` | `tahakkukId, tahsilatId` | `yonetici`, `orgYon.` |
| `tahsilatOlustur` / `tersKayitOlustur` / `topluTersKayitOlustur` | F1 | `idempotencyKey, tahakkukId / topluIslemId, ...` | `tahsilatId / tersTahakkukId` | `yonetici`, `orgYon.` |
| `odemeBildirimiOlustur` / `odemeBildirimiOnayla` | F1 | `idempotencyKey, yapiId, tutarKurus, bolumId?, hedefCuzdanId?, dekontPath?, aciklama?` / `bildirimId, onaylaMi, retNedeni?` | `bildirimId, durum, hedefCuzdanId, otomatikOnaylandi` *(aktif `yonetici` eklediğinde `onaylandi` + cüzdana anında işlenir)* | `malik`/`kiraci`/`ayr.` / `yonetici` |
| `odemeBildirimleriListele` / `dekontUrlGetir` | F1 | `yapiId` / `yapiId, bildirimId` | `items[]` (`bolum_etiketi`, `hedef_cuzdan_adi`, `gonderen_adi`) / `url (15 dk V4 signed URL), expiresInSeconds, mimeType` | `yonetici`, `orgYon.` *(kendi dekontu için gönderen)* |
| `acilisDevriOlustur` | F1 | `idempotencyKey, yapiId, bolumId?, tutarKurus, devirFaizKurus?, devirTarihi` | `tahakkukId` | `yonetici`, `orgYon.` |
| `profilGetir` / `profilGuncelle` | F1 | `—` / `adi, birincilIletisim?` | `uid, kisiId, adi, birincilIletisim, eposta` (`kullanicilar.ana_tanimlayici`) | `oturum` |
| `kararOlustur` / `duyuruOlustur` / `belgeOlustur` *(+ `*Listele`)* | F1 | `yapiId, payload` | `id` / `items[]` | `yonetici`, `orgYon.` |
| `talepOlustur` / `talepDurumGuncelle` / `taleplerListele` | F1 | `yapiId, baslik, aciklama, kategori?, oncelik?, bolumId?` / `talepId, durum, yanitMetni?, mazeretNotu?` | `talepId, durum` / `items[]` | `malik`/`kiraci`/`sakin`/`yonetici` |
| `denetimKayitlariListele` | F1 | `yapiId` | `items[]` (maskeli `yeni_ozet`) | `yonetici`, `orgYon.` |
| `yasalRaporOlustur` / `raporGecmisiListele` | F1 | `yapiId, raporTipi ('kmkIsletmeDefteri'\|'bolumEkstresi'\|'donemOzeti')` / `yapiId` | `yapiAdi, vergiNo, dogrulamaKodu, ozet, csv` *(anlık üretim; istemcide `YasalPdfService` ile `%PDF` + QR, `TL`)* / `items[]` | `yonetici`, `orgYon.` |
| `kvkkVeriDisaAktar` / `kvkkVeriSilmeIsle` / `kvkkTalepleriListele` | F1 | `—` (`24 sa` rate-limit) / `gerekce?` | `talepId, veri` / `durum, hukukiSaklama` | Kişinin kendisi |
| `donemKapatVeArsivle` | F1.1 | `yapiId, uyariOnayMi?` | `ok, uyariVar, eskiDonemId, yeniProjeId, yeniDonemBaslangici, yeniDonemBitisi` | `yonetici`, `orgYon.` |
| `cuzdanTransferOlustur` / `fonTransferiOlustur` | F2 | `idempotencyKey, yapiId, kaynak, hedef, tutarKurus, kararId?` | `transferId` | `yonetici`, `orgYon.` |
| `periyodikSablonKaydet` / `periyodikEkUret` | F2 | `sablon payload / sablonId, donemAnahtari, bolumId` | `id / tahakkukId` | `yonetici`, `orgYon.` |
| `avansMahsupUygula` / `avansIadeEt` | F2 | `idempotencyKey, avansBakiyeId, tutarKurus, ...` | `hareketId, tahsilatId?` | `yonetici`, `orgYon.` |
| `bankaEkstresiIceAktar` / `bankaEslestirmeOnayla` / `bankaHareketiYokSay` | F2 | `yapiId, cuzdanId, satirlar[] / hareketId, tahakkukIdleri[]` | `eklenenAdet / odemeGrupId` | `yonetici` |
| `yapiPosYapilandir` / `sanalPosOdemeBaslat` / `sanalPosWebhook` | F2 | `yapiId, mod / tahakkukIdleri[], taksit / saglayiciPayload, imza, timestamp` | `durum / niyetId, redirect3dsUrl / 200 OK` | `yonetici` / `malik`/`kiraci`/`ayr.` / imzalı sağlayıcı |
| `POST /v1/webhooks/eposta/{saglayici}` | F2 | `saglayiciPayload, imza, timestamp` | `200 OK` | İmzalı sağlayıcı |
| `POST /v1/webhooks/sms/{saglayici}` | F2 | `saglayiciMesajId, durum, hataKodu, imza, timestamp` | `200 OK` | İmzalı sağlayıcı |
| `malikKiraciGecikmisOzetGetir` / `malikKiraciBorcuOde` | F2 | `yapiId, bolumId / tahakkukId, tutarKurus, yontem` | `ozet / niyetId` | `malik` |
| `tahsilatDuzelt` / `faizIndirimiUygula` / `kistelyevmDuzelt` | F3 | `tahsilatId, grupModu / tahakkukId, kararId / devirTarihi` | `etkilenenSayisi / indirimId / yeniTahakkukIdler` | `yonetici`, `orgYon.` |
| `davaAcVeTahakkukBagla` / `davaKapat` / `davayaTahakkukEkle` / `avukatDavaGuncelle` / `avukatDavaOzetGetir` | F3 | `dava payload / yapiId, davaId` | `davaId / dava, tahakkukOzetleri[], faizDokumu, tahsilatlar[]` | `yonetici`, `orgYon.`, `avukat` (atanan) |
| `donemKapatVeArsivle` / `devirTeslimOlustur` / `devirTeslimOnayla` / `devirTeslimItirazEt` | F3 | `yapiId, yeniProjeId? / devralanKullaniciId / tutanakId` | `eskiDonemId / tutanakId, durum` | `yonetici`, `orgYon.`, `devreden`/`devralan` |
| `denetciOzetGetir` / `denetciHareketGetir` / `denetimSerhiEkle` / `denetimKarariEkle` | F3 | `yapiId, donemId?, tur?, cursor? / notMetni` | `ozet / maskeli hareket / serhId / kararId` | `denetci` |
| `temsilciBlokOzetGetir` / `blokNotuEkle` / `cuzdanOzetGetir` *(SECURITY DEFINER)* | F3 | `yapiId, blokId?` | `blok ozet / notId / maskeli cuzdan ozeti` | `temsilci`, `denetci` |
| `dayanakKararTalepEt` | F3 | `yapiId, tahakkukId, kararId?, aciklama` | `bildirimId` | `ayrılan malik`/`kiraci` |
| `icTahakkukTahsilatBaslat` | F3 | `idempotencyKey, tahakkukId, kaynakCuzdanId, tutarKurus` | `onayTalepId, durum` | `yonetici` (alt `blok` / `topluYapi` fallback) / `orgYon.` |
| `onboardingIceAktar` | F3 | `idempotencyKey, yapiId, satirlar[], dryRun` | `hatalar[], ozet` | `yonetici`, `orgYon.` |
| `sayacOkumaDagit` / `sayacOzetGetir` | F4 | `idempotencyKey, dagitimId / yapiId` | `topluIslemId / toplamTuketim` | `yonetici` / `denetci`/`temsilci` |
| `genelKurulOlustur` / `genelKurulOzetGetir` / `anketOlustur` / `anketlerListele` / `anketOyVer` | F4 | `payload / anketId, bolumId, secenekIndex` | `id / anonim ozet / oyId` | `yonetici` / `denetci`/`temsilci` / `malik` |
| `guvenlikKaydiOlustur` / `guvenlikKayitlariListele` / `plakaSorgula` / `rezervasyonOlustur` / `rezervasyonlarListele` / `rezervasyonKararVer` | F4 | `payload / plaka / baslangic, bitis` | `kayitId / max 5 maskeli / rezId` | `personel` (`guvenlik`/`danisma`), `yonetici`, `malik`/`kiraci`/`sakin` |
| `cihazKaydet` / `tumCihazlardanCikisYap` / `odemeNiyetiDurumKontrolCron` | F1–F2 | `cihazId, fcmToken, platform` / `—` / `—` | `ok, silinenCihazSayisi / zamanAsimiAdet` | `oturum` / `service_role` |
| `yapiPosYapilandir` / `sanalPosOdemeBaslat` *(simülasyon UI destekli)* / `smsKontorYukle` *(simülasyon UI destekli)* | F2 | `yapiId, mod / tutarKurus, taksit / organizasyonId, adet` | `durum / niyetId / kalanKontor` | `yonetici` / `orgYon.` |
| `smsKontorYukle` / `abonelikUzat` / `abonelikYenilemeTalepEt` / `kullaniciDurumGuncelle` / `mutabakatCozulduIsaretle` / `tahsilatManuelMutabakatOnayla` | F2–F4 | `idempotencyKey, payload` | `guncelBakiye / durum / denetimId` | `sistemYon.` / `orgYon.` |
| `kisiOzetGetir` / `kisiDetayGetir` | F1 | `yapiId?` *(boşsa yetkili tüm yapı/bloklar birleşik)*, `arama?, cursor?` / `kisiId, yapiId?` | `items[]` (eski yönetici için maskeli) / `kisi, roller[], duzenleyebilirMi` | `eski yön.`, `yonetici`, `orgYon.` |
| `yapiGorevliEkle` | F1 | `yapiId, adi, rolTipi ('yonetici'\|'denetci'\|'temsilci'\|'personel'\|'tedarikci'\|'avukat'), gorevAlani?, birincilIletisim?, tckn?` | `kisiId, rolId` | `yonetici`, `orgYon.` |
| `bolumSakinEkle` / `bolumSakinleriListele` | F1 | `yapiId, bolumId, adi, rolTipi ('malik'\|'kiraci'\|'sakin'), birincilIletisim?, tckn?` | `kisiId, rolId / items[]` | `yonetici`, `orgYon.` |
| `yapilarListele` / `altBloklarListele` / `bolumlerListele` | F1 | `yapiId?` | `items[]` (`altBloklarListele` içinde `harici_yonetim_mi` dahil), `nextCursor, hasMore` | `yetkili oturum` |
| `finansOzetGetir` | F1 | `yapiId` | `kasaBankaToplamKurus, cuzdanlar[] (genel hariç), tahakkuklar[], tahsilatlar[]` | `yonetici`, `orgYon.` |
| `yapiAyarlariGuncelle` / `rolSenkronizeEt` | F1 | `yapiId, ayarlar / rol payload` | `ok` | `yonetici`, `orgYon.` |

---

## 4. Dış Sağlayıcı Adapter Sözleşmeleri

- **`SanalPosAdapter`:** `odemeBaslat(OdemeNiyeti)`, `webhookDogrula(headers, rawBody)`, `iadeBaslat(saglayiciIslemId, tutarKurus)`, `durumSorgula(saglayiciIslemId)`. Webhook doğrulaması: `HMAC-SHA256` imza + `±300 sn` timestamp replay + destekleniyorsa IP allowlist.
- **`SmsSaglayiciAdapter`:** `gonder(hedefE164, mesaj, senderId, iysRef)`, `durumSorgula(saglayiciMesajId)`.
- **`EpostaSaglayiciAdapter`:** `gonder(hedef, konu, html, metin)`, `durumSorgula(saglayiciMesajId)`. `hardBounce`/`complaint` webhook'unda ilgili `iletisimler` kaydı pasiflenir.
- **Timeout & Retry:** Dış HTTP çağrıları `timeout = 10 s`; geçici hatalarda (`429`, `5xx`) exponential backoff + jitter (`1 dk → 4 dk → 15 dk → 1 sa`, max `8` deneme).

<!-- LOSSLESS_REFERENCE_START -->

---

> **Kayıpsız Tam State Machine, Hata/Offline/Destek Politikası & RPC Sözleşmeleri:** Aşağıdaki bölümler orijinal şartnameden eksiksiz aktarılmıştır.

## Tam Referans — Durum Geçiş Matrisi (State Machine)

## DURUM GEÇİŞ MATRİSİ (STATE MACHINE)

Finansal durum geçişleri (`BankaHareketDurumu`, `OdemeBildirimDurumu`, `OdemeNiyetDurumu`) **Supabase RPC / Edge Function**, operasyonel durum geçişleri (`TalepDurumu`, `DavaDurumu`, `DavetDurumu`, `KullaniciDurumu`) **Supabase Edge Functions / RPC** üzerinde doğrulanır; tanımsız veya geriye dönüş niteliğindeki geçişler reddedilir:
- **`TalepDurumu`:** `acik → inceleniyor → islemde → cozuldu → kapatildi` *(red/iptal gerekiyorsa `acik`/`inceleniyor` → `kapatildi`; `tedarikci` ve `gorevAlani IN ('teknik','temizlik')` olan `personel` kendisine atanan işte `islemde → cozuldu` yapabilir — fotoğraf + açıklama zorunlu; mazeret/iş iadesi halinde `mazeretNotu` zorunlu olarak `islemde → acik` dönüşüyle atama kaldırılır; **`kapatildi` onayını yalnızca `yonetici` verir**)*
- **`RezervasyonDurumu`:** `onayBekliyor → onaylandi / reddedildi / iptalEdildi`; `onaylandi → iptalEdildi` *(serbest `baslangic–bitis` aralığı kullanılır; PostgreSQL **`EXCLUDE USING gist`** (`tstzrange`) kısıtıyla çakışma kontrolü atomik yapılır)*
- **`DavaDurumu`:** `hazirlik → icraTakibi / davaAcildi → istinaf → sonuclandi → tahsilEdildi` ve `icraTakibi → davaAcildi` (itirazın iptali); terminal kapanış için `reddedildi` / `feragat` / `sulh` izinli *(`reddedildi`/`feragat`/`sulh` kapanışında `yasalTakipBitisTarihi` set edilir ve temerrüt faizi durur; `tahsilEdildi` durumunda tahakkuklar zaten kapalı/pasiftir; geriye dönüş yasak)*
- **`BankaHareketDurumu`:** `beklemede → onerildi → eslesti`, `beklemede → eslesti` (manuel eşleştirme) veya `beklemede/onerildi → yokSayildi` *(`eslesti` değiştirilemez)*
- **`OdemeBildirimDurumu`:** `beklemede → onaylandi / reddedildi` *(nihai durum; `idempotency_keys` temizlense dahi tekrar onayı kalıcı `durum` üzerinden reddedilir)*
- **`OdemeNiyetDurumu`:** `baslatildi → isleniyor → basarili / basarisiz / zamanAsimi`; `zamanAsimi → basarili` *(yalnızca imzalı geç webhook veya `odemeNiyetiDurumKontrolCron` kesin onayıyla + `denetim_kayitlari` + yönetici uyarısı)*; `basarili → kismiIadeEdildi / iadeEdildi / chargeback`; `kismiIadeEdildi → kismiIadeEdildi / iadeEdildi / chargeback`
- **`DavetDurumu`:** `bekliyor → kabulEdildi / iptalEdildi / zamaniDoldu` *(nihai durum)*
- **`KullaniciDurumu`:** `onayBekliyor → aktif ↔ askiyaAlindi`; `aktif/askiyaAlindi → engellendi / silindi`
- **`DevirTeslimDurumu`:** `hazirlaniyor → onayBekliyor → tamamlandi / itirazli` *(kesin sıra: `1) devirTeslimOlustur` tutanağı `onayBekliyor` açar → `2) devreden` ve `devralan` doğrudan tutanak bazlı RLS/RPC yetkisiyle onay/itiraz verir (`tamamlandi` veya şerhli `itirazli`) → `3) fail-closed` Supabase `yapi_yetkileri` ve Supabase `yapi_yetkileri` geçişi yapılır; `itirazli` durumu tutanakta şerh olarak kalır, genel kurul kararlı yeni yönetici atamasını bloke etmez. **Yanıtsızlık (Timeout) Kuralı:** `7 gün` içinde devreden onay veya itiraz vermezse cron tutanağı otomatik `itirazli` (`itiraz_aciklamasi: "Süresi içinde devreden onayı alınamadı — genel kurul kararı ile devir tamamlandı"`) statüsüne çeker ve `denetim_kayitlari`na düşer)*

## Tam Referans — Hata, Offline ve Destek Politikası (Türkçe Mesajlar Dahil)

## HATA, OFFLINE VE DESTEK POLİTİKASI

- **Optimistik UI Yasağı:** Tahakkuk, tahsilat, ters kayıt ve ödeme onayı gibi finansal mutasyonlarda sunucu onayı gelmeden UI bakiyesi güncellenmez.
- **Offline / Yeniden Deneme:** Ağ kesintisinde form `idempotencyKey` değeri korunur; kullanıcı yeniden gönderdiğinde çift kayıt oluşmaz. `idempotency_keys` **90 gün** sonra temizlendiği için bu süreyi aşan bekleyen offline istekler otomatik gönderilmez, kullanıcıdan manuel doğrulama istenir.
- **Hata Kodu Sözlüğü:** Backend (Supabase Edge Functions / RPC ve Supabase Edge Functions) tüm hataları standart JSON zarfıyla (`{ "ok": false, "code": "...", "message": "...", "requestId": "uuid", "details": {} }`) ve standart kodlarla (`KIMLIK_DOGRULANMADI`, `YETERSIZ_BAKIYE`, `IDEMPOTENCY_CAKISMA`, `YETKI_YOK`, `KAYIT_BULUNAMADI`, `DONEM_KAPALI`, `DONEM_KAPATILMADI`, `BUTCE_LIMITI_ASILDI`, `GECERSIZ_DURUM_GECISI`, `AKTIF_ODEME_VAR`, `EKSIK_SAYAC_OKUMASI`, `ODEME_ZAMAN_ASIMI`, `REPLAY_LIMIT_ASILDI`, `TUTAR_UYUSMAZLIGI`, `DOSYA_GECERSIZ`, `RATE_LIMIT_ASILDI`, `ABONELIK_SURESI_DOLDU`, `KOTA_ASILDI`, `YETERSIZ_SMS_KONTORU`, `SON_YONETICI`, `BAKIM_MODU`) döndürür:
  - `DONEM_KAPATILMADI` → *"Önce mevcut dönemi kapatmalısınız."*
  - `BUTCE_LIMITI_ASILDI` → *"Ek bütçe limiti aşıldı; karar bağlantısı girilmezse onay kutusuyla 'Onaysız' olarak devam edebilirsiniz (`kararOnaysizOnaylandiMi = true`)."*
  - `GUNCELLEME_GEREKLI` → *"Devam etmek için uygulamayı güncelleyin."*
  - `SON_SISTEM_YONETICISI` → *"Son aktif sistem yöneticisi pasiflenemez."*
  - `AVANS_DEVRE_DISI` → *"Fazla ödeme (Avans Havuzu) Faz 2 ile aktifleşecektir; lütfen en fazla açık bakiye kadar giriniz."*
  - `AKTIF_ODEME_VAR` → *"Bu borç için devam eden bir ödeme işleminiz var."*
  - `EKSIK_SAYAC_OKUMASI` → *"Tüm aktif bölümlerin sayacı girilmeden dağıtım yapılamaz."*
  - `ODEME_ZAMAN_ASIMI` → *"Ödeme oturumu zaman aşımına uğradı; lütfen tekrar kontrol edin."*
  - `REPLAY_LIMIT_ASILDI` → *"Çok fazla bağlı hareket var; inceleme için yönetime iletildi."*
  - `TUTAR_UYUSMAZLIGI` → *"Ödeme tutarı doğrulanamadı."*
  - `RATE_LIMIT_ASILDI` → *"Çok fazla istek; lütfen biraz sonra tekrar deneyin."*
  - `ABONELIK_SURESI_DOLDU` → *"Abonelik süreniz doldu; yazma işlemleri salt-okunur moda alındı."*
  - `KOTA_ASILDI` → *"Paket yapı veya bölüm limitine ulaştınız."*
  - `YETERSIZ_SMS_KONTORU` → *"Yeterli SMS kontörünüz bulunmuyor."*
  - `SON_YONETICI` → *"Yapının tek aktif yöneticisi hesabı silmeden önce devir-teslim yapmalı veya yeni yönetici atamalıdır."*
  - `BAKIM_MODU` → *"Sistem planlı bakım çalışması nedeniyle geçici olarak kapalıdır."*
  - Diğer kodlar (`KIMLIK_DOGRULANMADI`, `KAYIT_BULUNAMADI`, `YETERSIZ_BAKIYE`, `IDEMPOTENCY_CAKISMA`, `YETKI_YOK`, `DONEM_KAPALI`, `GECERSIZ_DURUM_GECISI`, `DOSYA_GECERSIZ`) doğrudan Türkçe karşılıklarıyla kullanıcıya gösterilir.
- **HTTP Status Eşlemesi:** `KIMLIK_DOGRULANMADI → 401`, `YETKI_YOK / ABONELIK_SURESI_DOLDU → 403`, `KAYIT_BULUNAMADI → 404`, `DOSYA_GECERSIZ → 400`, `DOSYA_BOYUT_ASILDI → 413`, `DESTEKLENMEYEN_MEDYA_TIPI → 415`, `TUTAR_UYUSMAZLIGI / EKSIK_SAYAC_OKUMASI / AVANS_DEVRE_DISI → 422`, `IDEMPOTENCY_CAKISMA / GECERSIZ_DURUM_GECISI / AKTIF_ODEME_VAR / ODEME_ZAMAN_ASIMI / DONEM_KAPALI / DONEM_KAPATILMADI / BUTCE_LIMITI_ASILDI / YETERSIZ_BAKIYE / REPLAY_LIMIT_ASILDI / KOTA_ASILDI / YETERSIZ_SMS_KONTORU / SON_YONETICI / SON_SISTEM_YONETICISI → 409`, `GUNCELLEME_GEREKLI → 426`, `RATE_LIMIT_ASILDI → 429`, `BAKIM_MODU → 503`, `AG_ZAMAN_ASIMI → 504`.
- **`RaporTipi` Enum Sözleşmesi (`yasalRaporOlustur`):** `kmkIsletmeDefteri | bolumEkstresi | donemOzeti | altButceOzet | blokOzet | icraOdemeEmri | devirTeslimTutanagi`.
- **Abonelik Grace Period Sonrası (`403 ABONELIK_SURESI_DOLDU`) Açık Kalan RPC Allowlist:** `sanalPosOdemeBaslat`, `sanalPosWebhook`, `odemeBildirimiOlustur`, `malikKiraciBorcuOde`, `kvkkVeriSilmeIsle`, `kvkkVeriDisaAktar`, `abonelikYenilemeTalepEt`, `yasalRaporOlustur` (salt-okunur ekstre).
- **Standart Cursor Sayfalama Zarfı:** Liste uç noktaları istek olarak `{ limit: 1..100 (varsayılan 25), cursor?: string, sortBy, sortDir }`, yanıt olarak `{ ok: true, items: [], nextCursor: string | null, hasMore: boolean }` döndürür.

## Tam Referans — Kritik RPC / Edge Function Sözleşmeleri Tablosu

## KRİTİK RPC / EDGE FUNCTION SÖZLEŞMELERİ

| Uç Nokta | Girdi (Özet) | Çıktı | Yetkili Roller | Başlıca Hata Kodları |
|---|---|---|---|---|
| `tahakkukOlustur` | `yapiId, kaynak, hedef, tutarKurus, fonTuru, kategoriKodu, zamani, sonOdeme?, kararId?, butceDisiMi?` | `tahakkukId, uyari?` | `yonetici`, `orgYon.` | `YETKI_YOK`, `DONEM_KAPATILMADI` |
| `topluBorclandirmaOlustur` | `idempotencyKey, yapiId, hedefListesi, toplamTutarKurus, dagitimModeli, fonTuru, kategoriKodu, zamani, sonOdeme?, kararId?` | `topluIslemId, uretilenAdet, uyari?` | `yonetici`, `orgYon.` | `DONEM_KAPATILMADI`, `IDEMPOTENCY_CAKISMA` |
| `topluTersKayitOlustur` | `idempotencyKey, topluIslemId, aciklama` | `tersTopluIslemId, atlananAdet` | `yonetici`, `orgYon.` | `DONEM_KAPALI`, `YETKI_YOK` |
| `acilisDevriOlustur` | `idempotencyKey, yapiId, bolumId?, taraf, tutarKurus, devirFaizKurus?, devirTarihi` | `tahakkukId` | `yonetici`, `orgYon.` | `YETKI_YOK`, `IDEMPOTENCY_CAKISMA` |
| `tahsilatOlustur` | `idempotencyKey, tahakkukId, kaynakCuzdanId, hedefCuzdanId, tutarKurus, yontem, zamani, dekontPath?` | `tahsilatId, odemeGrupId, avansaAktarilanKurus` | `yonetici`, `orgYon.` | `IDEMPOTENCY_CAKISMA`, `YETERSIZ_BAKIYE`, `YETKI_YOK` |
| `tahsilatDuzelt` | `tahsilatId, grupModu, yeniTutarKurus?, yeniZamani?, yeniCuzdan?, aciklama?, dekontPath?` *(yalnızca `aciklama`/`dekontPath` değişiminde replay çalışmaz)* | `etkilenenSayisi, denetimId` | `yonetici`, `orgYon.` | `REPLAY_LIMIT_ASILDI`, `DONEM_KAPALI`, `YETKI_YOK` |
| `tersKayitOlustur` | `tahakkukId, aciklama` | `tersTahakkukId, mahsupId` | `yonetici`, `orgYon.` | `DONEM_KAPALI`, `YETKI_YOK`, `GECERSIZ_DURUM_GECISI` |
| `faizIndirimiUygula` | `tahakkukId, tip, neden, tutarKurus?, oranYuzde?, kararId?` | `indirimId, kalanFaizKurus` | `yonetici`, `orgYon.` | `YETKI_YOK`, `GECERSIZ_DURUM_GECISI` |
| `cuzdanTransferOlustur` / `fonTransferiOlustur` | `idempotencyKey, yapiId, kaynakCuzdanId, hedefCuzdanId, tutarKurus, kararId?` | `transferId` | `yonetici`, `orgYon.` | `YETERSIZ_BAKIYE`, `YETKI_YOK` |
| `avansMahsupUygula` / `avansIadeEt` | `idempotencyKey, avansBakiyeId, tutarKurus, tahakkukId?, hedefCuzdanId?` | `hareketId, tahsilatId?` | `yonetici`, `orgYon.` | `YETERSIZ_BAKIYE`, `YETKI_YOK` |
| `kistelyevmDuzelt` | `tahakkukId, devirTarihi, yeniSorumluKisiId, yeniSorumlulukTipi` | `yeniTahakkukIdler, avansKurus` | `yonetici`, `orgYon.` | `YETKI_YOK`, `GECERSIZ_DURUM_GECISI` |
| `periyodikEkUret` | `sablonId, donemAnahtari, bolumId` | `tahakkukId` | `yonetici`, `orgYon.` | `DONEM_KAPATILMADI`, `YETKI_YOK` |
| `donemKapatVeArsivle` | `yapiId, yeniProjeId?, geciciButceOlustur?, uyariOnaylandiMi?` | `eskiDonemId, devirAdet` | `yonetici`, `orgYon.` | `YETKI_YOK`, `DONEM_KAPALI` |
| `bankaEkstresiIceAktar` | `yapiId, cuzdanId, satirlar[], eslestirmeSablonu` | `eklenenAdet, mukerrerAdayAdet` | `yonetici` | `DOSYA_GECERSIZ`, `YETKI_YOK` |
| `bankaEslestirmeOnayla` | `idempotencyKey, hareketId, tahakkukIdleri[]` | `odemeGrupId, tahsilatIdleri[]` | `yonetici` | `GECERSIZ_DURUM_GECISI`, `IDEMPOTENCY_CAKISMA` |
| `odemeBildirimiOlustur` | `idempotencyKey, yapiId, bolumId, tutarKurus, islemTarihi, dekontPath` *(cüzdan ve borç dağılımı sunucuda otomatik)* | `bildirimId` | `malik`, `kiraci`, `ayrılan` | `DOSYA_GECERSIZ`, `YETKI_YOK` |
| `odemeBildirimiOnayla` | `idempotencyKey, bildirimId, onaylaMi, retNedeni?` | `tahsilatId?, durum` | `yonetici` | `GECERSIZ_DURUM_GECISI`, `YETKI_YOK` |
| `sanalPosOdemeBaslat` | `idempotencyKey, yapiId, tahakkukIdleri[], taksitSayisi` | `niyetId, redirect3dsUrl` | `malik`, `kiraci`, `ayrılan` | `YETKI_YOK`, `AKTIF_ODEME_VAR`, `IDEMPOTENCY_CAKISMA` |
| `sanalPosWebhook` | `saglayiciPayload, imza, timestamp` | `200 OK` | İmzalı sağlayıcı | `TUTAR_UYUSMAZLIGI`, `IDEMPOTENCY_CAKISMA` |
| `sayacOkumaDagit` | `idempotencyKey, dagitimId, eksikOkumaModu?` (`'engelle' | 'tahminiOrtalama' | 'geciciHaric'`) | `topluIslemId, uretilenAdet` | `yonetici` | `DONEM_KAPATILMADI`, `EKSIK_SAYAC_OKUMASI` |
| `devirTeslimOlustur` | `yapiId, devralanKullaniciId, devirTarihi` | `tutanakId, tutanakPdfPath` | `orgYon.`, `yonetici` | `YETKI_YOK` |
| `yapiPosYapilandir` | `yapiId, saglayici, mod, komisyonYapidanKesilsinMi?, maxTaksitSayisi?, altUyeIsyeriRef?` | `durum` | `yonetici`, `orgYon.` | `YETKI_YOK`, `GECERSIZ_DURUM_GECISI` |
| `smsKontorYukle` | `idempotencyKey, organizasyonId, adet, referansId?` | `hareketId, guncelBakiye` | `sistemYon.` | `YETKI_YOK`, `IDEMPOTENCY_CAKISMA` |
| `abonelikUzat` | `idempotencyKey, organizasyonId, yeniBitisTarihi, referansId?` | `durum, abonelikBitisTarihi` | `sistemYon.` | `YETKI_YOK`, `IDEMPOTENCY_CAKISMA` |
| `abonelikYenilemeTalepEt` | `organizasyonId, paketKodu, aciklama?` | `talepId, durum` | `orgYon.` | `YETKI_YOK`, `RATE_LIMIT_ASILDI` |
| `kullaniciDurumGuncelle` *(Supabase Edge Function)* | `hedefUid, yeniDurum, gerekce` | `durum, denetimId` | `sistemYon.` | `YETKI_YOK`, `GECERSIZ_DURUM_GECISI` |
| `denetimSerhiEkle` | `yapiId, ilgiliKayitTipi, ilgiliKayitId, notMetni, belgePath?` | `serhId` | `denetci` | `YETKI_YOK`, `DOSYA_GECERSIZ` |
| `malikKiraciBorcuOde` | `idempotencyKey, yapiId, bolumId, tahakkukId, tutarKurus, yontem, dekontPath?` | `niyetId / bildirimId` | `malik` | `YETKI_YOK`, `AKTIF_ODEME_VAR` |
| `icTahakkukTahsilatBaslat` | `idempotencyKey, tahakkukId, kaynakCuzdanId, tutarKurus, dekontPath?` | `onayTalepId, durum` | `yonetici` (alt `blok`; alt blokta aktif yönetici yoksa yalnızca bu RPC ve `denetim_kayitlari` iziyle `topluYapi` yöneticisi veya `orgYon.`) | `YETKI_YOK`, `YETERSIZ_BAKIYE` |
| `avukatDavaGuncelle` *(Supabase Edge Function)* | `yapiId, davaId, dosyaNo?, mahkemeAdi?, aciklama?, belgePath?, onerilenDurum?, onerilenMasrafKurus?, onerilenTahakkukIdleri?` | `davaId, guncellendiMi` | `avukat` (atanan) | `YETKI_YOK`, `GECERSIZ_DURUM_GECISI` *(düşük riskli alanlar `dosyaNo`/`mahkemeAdi`/`aciklama`/belge doğrudan güncellenir; `onerilenDurum` kapanışı, `onerilenMasrafKurus` tahakkuku ve `onerilenTahakkukIdleri` yönetici onayına tabidir)* |
| `denetimKarariEkle` *(Supabase Edge Function)* | `yapiId, kararNo, baslik, ozet, kararTarihi, resmiPdfPath` | `kararId` | `denetci` (`tur = denetimKurulu` kısıtlı) | `YETKI_YOK`, `DOSYA_GECERSIZ` |
| `dayanakKararTalepEt` *(Supabase Edge Function)* | `yapiId, tahakkukId, kararId?, aciklama` | `bildirimId` | `ayrılan malik`, `ayrılan kiraci` | `YETKI_YOK`, `RATE_LIMIT_ASILDI` |
| `kararOlustur` / `duyuruOlustur` / `belgeOlustur` *(Supabase Edge Function)* | `yapiId, payload` | `id` | `yonetici`, `orgYon.` | `YETKI_YOK`, `DOSYA_GECERSIZ` |
| `genelKurulOlustur` / `anketOlustur` *(Supabase Edge Function)* | `yapiId, payload` | `id` | `yonetici`, `orgYon.` | `YETKI_YOK`, `GECERSIZ_DURUM_GECISI` |
| `guvenlikKaydiOlustur` *(Supabase Edge Function)* | `yapiId, bolumId?, tip, adSoyad?, plaka?, aciklama?` | `kayitId` | `personel` (`guvenlik`/`danisma`), `yonetici` | `YETKI_YOK` |
| `davaKapat` / `davayaTahakkukEkle` *(Supabase Edge Function / RPC)* | `yapiId, davaId, durum / tahakkukIdleri[]` | `davaId, durum` | `yonetici`, `orgYon.` | `YETKI_YOK`, `GECERSIZ_DURUM_GECISI` |
| `bildirimOkunduIsaretle` / `cihazKaydet` / `tumCihazlardanCikisYap` *(Supabase Edge Function)* | `bildirimId? / fcmToken, platform` | `ok` | `oturum` | `KIMLIK_DOGRULANMADI` |
| `kisiBirlestir` *(RPC)* | `yapiId, eskiYerelKisiId, yeniGlobalKisiId` | `aktarilanTahakkukAdet, birlesenAvansKurus` | `service_role` (`davetDogrulaVeSahiplen`) | `YETKI_YOK`, `GECERSIZ_DURUM_GECISI` |
| `avukatDavaOzetGetir` | `yapiId, davaId` | `dava, tahakkukOzetleri[], faizDokumu, tahsilatlar[]` | `avukat` (atanan) | `YETKI_YOK`, `KAYIT_BULUNAMADI` |
| `POST /v1/webhooks/sms/{saglayici}` | `saglayiciMesajId, durum, hataKodu, imza, timestamp` | `200 OK` | İmzalı sağlayıcı | `YETKI_YOK`, `RATE_LIMIT_ASILDI` |
| `POST /v1/webhooks/eposta/{saglayici}` | `saglayiciPayload, imza, timestamp` | `200 OK` | İmzalı sağlayıcı | `YETKI_YOK`, `RATE_LIMIT_ASILDI` |
| `genelKurulOzetGetir` | `yapiId, kurulId?` | `ozet[] (nisap, karar, vekalet/hazirun yok)` | `denetci`, `temsilci` | `YETKI_YOK` |
| `devirTeslimOnayla` / `devirTeslimItirazEt` | `tutanakId, aciklama?` | `durum` | `devreden`, `devralan` | `YETKI_YOK`, `GECERSIZ_DURUM_GECISI` |
| `tahsilatManuelMutabakatOnayla` | `uyariId, tahsilatId, aciklama` | `denetimId, durum` | `sistemYon.` | `YETKI_YOK`, `GECERSIZ_DURUM_GECISI` |
| `isletmeProjesiKaydet` / `isletmeProjesiKesinlestir` | `proje payload / projeId, kararId?` | `projeId, kesinlestiMi` | `yonetici`, `orgYon.` | `YETKI_YOK`, `GECERSIZ_DURUM_GECISI` |
| `butceGuncelle` / `cuzdanOlustur` / `cuzdanGuncelle` | `butce / cuzdan payload` | `id` | `yonetici`, `orgYon.` | `YETKI_YOK`, `GECERSIZ_DURUM_GECISI` |
| `periyodikSablonKaydet` / `bankaHareketiYokSay` | `sablon payload / hareketId, gerekce` | `id / durum` | `yonetici`, `orgYon.` | `YETKI_YOK`, `GECERSIZ_DURUM_GECISI` |
| `rezervasyonOlustur` / `rezervasyonKararVer` | `alanAdi, bolumId, baslangic, bitis / rezId, karar` | `rezId, durum` | `malik`, `kiraci`, `sakin` / `personel`, `yonetici` | `YETKI_YOK`, `GECERSIZ_DURUM_GECISI` |
| `talepOlustur` / `talepDurumGuncelle` | `talep payload / talepId, durum, fotoPaths?, faturaPath?, mazeretNotu?, aciklama?` | `talepId, durum` | `malik`, `kiraci`, `sakin` / `tedarikci` & `personel` (`teknik`/`temizlik`: `cozuldu`/`acik` mazeret), `yonetici` | `YETKI_YOK`, `GECERSIZ_DURUM_GECISI` |
| `yapiAyarlariGuncelle` | `yapiId, ayarlar, faizOrani?, kararId?` | `ok` | `yonetici`, `orgYon.` | `YETKI_YOK`, `GECERSIZ_DURUM_GECISI` |
| `kisiOlustur` / `kisiGuncelle` / `iletisimGuncelle` | `kisi / iletisim payload` | `kisiId` | `yonetici`, `orgYon.` | `YETKI_YOK`, `RATE_LIMIT_ASILDI` |
| `yasalRaporOlustur` | `yapiId, raporTipi, donemId?, fonTuru?, format` | `signedUrl (15 dk)` *(> 500 satır asenkron kuyruk → hazır olunca `bildirim_kuyrugu` + `signedUrl`)* | `yonetici`, `eski yönetici*` (canlı `cuzdanlar` hariç dönem içi/arşiv), `denetci*` (`donemOzeti`/`altButceOzet`), `temsilci*` (`blokOzet`), `malik`/`kiraci`/`ayrılan` (kendi ekstre/makbuz) | `RATE_LIMIT_ASILDI`, `YETKI_YOK` |
| `denetciOzetGetir` / `temsilciBlokOzetGetir` / `sayacOzetGetir` / `cuzdanOzetGetir` *(SECURITY DEFINER)* | `yapiId, blokId?, donemId?` | `altButceOzetleri[], toplamBakiye / toplamTuketim / maskeli cuzdan ozeti (temsilci: yapi_id = ANY(blok_idleri))` | `denetci`, `temsilci` | `YETKI_YOK` |
| `denetciHareketGetir` | `yapiId, donemId?, tur?, cursor?` | `maskeli gider/banka/virman/tersKayit/faizAffi/denetim satırları` | `denetci` | `YETKI_YOK` |
| `malikKiraciGecikmisOzetGetir` | `yapiId, bolumId` | `gecikmisTutarKurus, enEskiSonOdeme, adet (kiracı kişisel verisi yok)` | `malik` | `YETKI_YOK` |
| `kisiOzetGetir` | `yapiId, arama?, cursor?` | `items[] (eski yönetici için sunucuda maskelenmiş tel/eposta; ibanlari: [])` | `eski yönetici`, `yonetici`, `orgYon.` | `YETKI_YOK` |
| `bildirimYenidenDene` / `mutabakatCozulduIsaretle` | `olayIdleri[] / uyariId, aciklama` | `islenenAdet / durum` | `sistemYon.` | `YETKI_YOK` |
| `onboardingIceAktar` | `idempotencyKey, yapiId, satirlar[], dryRun` | `hatalar[], ozet` | `yonetici`, `orgYon.` | `DOSYA_GECERSIZ`, `YETKI_YOK` |
| `yapiOlustur` / `bolumOlustur` / `blokOlustur` | `yapi/bolum/blok payload` | `id, claimRefreshRequired?, uyari?` *(aynı adres veya `vergiNumarasi` varsa engelleyici değil uyarıcı "Benzer bir yapı zaten mevcut" döner)* | `oturum`/`yonetici`/`orgYon.` | `YETKI_YOK` |
| `hizliKurulumTamamla` | `idempotencyKey, yapiAdi, daireSayisi, aidatKurus, iban?` | `yapiId, projeId, cuzdanId, sablonId, claimRefreshRequired` | `oturum` | `IDEMPOTENCY_CAKISMA`, `KOTA_ASILDI` |
| `giderKaydetVeOde` | `idempotencyKey, yapiId, karsiTarafId, kategoriKodu, tutarKurus, cuzdanId, yontem, zamani, aciklama, dekontPath?` | `tahakkukId, tahsilatId, uyari?` | `yonetici`, `orgYon.` | `DONEM_KAPATILMADI`, `YETERSIZ_BAKIYE`, `IDEMPOTENCY_CAKISMA` |
| `avukatDavaOneriKararVer` | `yapiId, davaId, onaylaMi, aciklama?` | `davaId, durum` | `yonetici`, `orgYon.` | `YETKI_YOK`, `GECERSIZ_DURUM_GECISI` |
| `blokNotuEkle` / `blokNotuYanitla` | `yapiId, blokId, baslik, icerik` / `notId, yanitMetni` *(içeride `talepler` `kategori='blok_notu'` ile çalışır)* | `talepId, durum` | `temsilci` / `yonetici` | `YETKI_YOK`, `KAYIT_BULUNAMADI` |
| `dayanakKararPaylas` / `dayanakKararUrlGetir` | `yapiId, kararId, hedefKisiId` / `yapiId, kararId` | `signedUrl (15 dk)` *(izin verildikten sonra `ayr. malik`/`ayr. kiraci` `/bildirimler` içinden her tıklamada taze `15 dk` URL alabilir)* | `yonetici`, `orgYon.` / izinli `ayr. malik`/`ayr. kiraci` | `YETKI_YOK`, `KAYIT_BULUNAMADI` |
| `davaAcVeTahakkukBagla` / `rolSenkronizeEt` | `dava/rol payload` | `id, durum` | `yonetici`, `orgYon.` | `YETKI_YOK`, `GECERSIZ_DURUM_GECISI` |
| `davetOlustur` / `davetDogrulaVeSahiplen` | `kisiId, hedef / davetKodu` | `davetId / authClaimOk, claimRefreshRequired` | `yonetici` / `oturum` | `RATE_LIMIT_ASILDI`, `GECERSIZ_DURUM_GECISI` |
| `plakaSorgula` *(Supabase Edge Function)* | `yapiId, plaka, unmaskTelefon?` | `[{adSoyad, bolumNo, telefonMaskeli, telefon?}] (max 5; unmaskTelefon denetim_kayitlari'na yazılır)` | `personel` (`guvenlik`/`danisma`), `yonetici` | `RATE_LIMIT_ASILDI`, `YETKI_YOK` |
| `anketOyVer` | `yapiId, anketId, bolumId, secenekIndex` | `oyId` | `malik` / `hedefRoller` | `YETKI_YOK`, `GECERSIZ_DURUM_GECISI` |
| `kvkkVeriSilmeIsle` / `kvkkVeriDisaAktar` | `reAuthToken, gerekce?` | `durum, hukukiSaklama / signedUrl` | Kişinin kendisi | `RATE_LIMIT_ASILDI`, `YETKI_YOK`, `SON_YONETICI` |

---
