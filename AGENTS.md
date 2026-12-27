# Bizim Blok — Proje Kuralları (`AGENTS.md`)

> Bu dosya, projedeki tüm geliştirme, veritabanı, API, UI, dokümantasyon ve doğrulama adımlarında **en yüksek öncelikten düşüğe** uyulması gereken zorunlu kuralları içerir.

## P0 — Mutlak Kırmızı Çizgiler (Asla İhlal Edilmez)
1. **%100 Dürüstlük & Sıfır Uydurma:** Eksik, test edilmemiş, kurulmamış veya hata veren hiçbir şey "tamamlandı" diye raporlanmaz. API, şema, kolon veya `CHECK` kısıtı tahmin edilmez; önce kaynak dosyadan doğrulanır.
2. **Güvenlik, RLS & KVKK İzolasyonu:**
   - İstemci iş/finans tablolarına doğrudan `INSERT` / `UPDATE` / `DELETE` yapamaz; tüm mutasyonlar `SECURITY DEFINER SET search_path = public` RPC + `service_role` Edge Function üzerinden yürür.
   - Her yeni RPC için `REVOKE ALL FROM PUBLIC, anon, authenticated; GRANT EXECUTE TO service_role;` zorunludur.
   - `yapi_yetkileri.yonetici_aktif_mi = TRUE` olmayan **`Harici Yönetim`** bloklarının `bolumler`, sakin ve defter verileri site yöneticisine kesinlikle açılmaz.
   - Dosya yüklemede uzantı/MIME tek başına yeterli değildir; `storage.rules` doğrudan okumayı kapatır (`allow read: if false`), Edge Function ilk `16 bayt` magic-byte (`PDF/PNG/JPEG/WEBP`) doğrular ve `15 dk` (`900 sn`) V4 signed URL üretir.
   - Gerçek şifre, service account JSON veya API anahtarı koda/repoya yazılmaz.
3. **Finansal Bütünlük & KMK Doğruluğu:**
   - Tüm tutarlar kuruş (`BIGINT`/`int`), hesaplamalar `BigInt`/`NUMERIC`, yuvarlama `HALF_UP`, dağıtımlar `Largest Remainder`.
   - Finansal kayıtlar ve hareketi olan cüzdanlar kalıcı silinmez; ters kayıt veya `aktif_mi = false` kullanılır.
   - Her finansal mutasyon `idempotency_keys` ve çoklu kilitlerde `ORDER BY id FOR UPDATE` (deadlock koruması) kullanır.
   - Denetim logları `denetim_kayitlari.islem_tipi` `CHECK` listesine uyar (`'create'`, `'update'`, `'kvkkExport'`, `'kvkkErase'`, `'donemCloseWithWarning'` vb.) ve `mask_sensitive_fields` ile maskelenir.
   - Teknik `genel` cüzdanları UI listelerinde, kasa toplamlarında ve raporlarda gizlenir.
4. **Mobile-First & Sıfır Taşma:**
   - Sabit `maxHeight`, ekranı kilitleyen sabit `px` genişliği ve yatay kaydırma/overflow yasaktır.
   - Tüm kart, satır ve dialog bileşenleri `390×844` ekranda `textScaleFactor: 2.0` altında taşmasız (`Wrap`, `Expanded`, `Flexible`, `minHeight`) çalışmalıdır.

## P1 — Tamamlama Disiplini (Sıfır Yarım İş)
5. **Dikey Kesit Kuralı (`DB/RLS → RPC → UI → Test`):** Bir faz veya özellik; veritabanı migration'ı, Edge Function RPC'si, **canlı Flutter UI ekranı/butonu**, navigasyon bağlantısı ve testleri **birlikte** tamamlanmadan "tamamlandı" olarak işaretlenmez.
6. **Canlı RPC ↔ UI Eşleşme Kontrolü:** Yeni RPC yazıldığında ilgili buton/ekran da aynı turda eklenir; hiçbir RPC sessizce UI'sız bırakılmaz.
7. **Koda Dokunmadan Önce Şema Doğrulama:** Yeni migration veya PostgREST sorgusu yazmadan önce `supabase/migrations/0001_core_schema.sql` içindeki tablo kolonları, `CHECK` kısıtları ve çoklu FK isimleri (örn. `kisi_roller_kisi_id_fkey`) doğrulanır.
8. **Doküman Senkronizasyonu (`docs/` = Gerçek Uygulama):** Her faz/özellik sonunda değişen tablo, RPC, ekran ve kurallar `docs/03-database-schema.md`, `docs/04-rbac-security.md`, `docs/05-api-contracts.md`, `docs/06-ui-screens-ux.md` ve `docs/08-mvp-roadmap.md` belgelerine birebir işlenir.

## P2 — Ürün & Kullanıcı Deneyimi İlkeleri
9. **Kalıcı Sol Navigasyon:** Kimlik, kurulum ve hata ekranları hariç her ana ekranda sol navigasyon çubuğu görünür (`< 600 px` dar ikon rayı `minWidth: 52`, `600–1024 px` etiketli `NavigationRail`, `> 1024 px` katlanabilir menü).
10. **Giriş & Yönlendirme:** Oturum `authStateChanges()` ile korunur; kullanıcı doğrudan `/yapilar` ekranına iner. `/baslangic` yalnızca hiç yapı yoksa veya yeni yapı eklerken açılır. `/giris` ekranında `min 10 karakter` şifre kontrolü yapılmaz.
11. **Hiyerarşi & Site Davranışı:**
    - Üst başlık: `Site Adı` → `Site Adı - Blok Adı` → `Site Adı - Blok Adı - Daire X`.
    - Site kurulumunda `Bölüm Sayısı` **blok başına** uygulanır.
    - `"Tüm blokları da ben yönetiyorum"` kapalıysa bloklar `Harici Yönetim` olarak izole edilir.
12. **Yönetici / Onay Mantığı:** Onay mercii olan aktif `yonetici` bir ödeme/dekont eklediğinde tekrar onaya düşmez; doğrudan onaylanır ve seçilen cüzdana işlenir. Formlarda bölüm ve hedef cüzdan açıkça seçilir ve kartlarda gösterilir.
13. **Telefon Formatı:** Girişte `+90 ` öneki hazır gelir, veritabanına E.164 (`+905055554455`) yazılır, kartlarda `0505 555 44 55` gösterilir.
14. **PDF / CSV Standartları:** PDF çıktılarda `Outfit` içinde olmayan `₺` glifi yerine `TL` kullanılır; `Sayfa X / Y`, `Europe/Istanbul` tarihi ve QR doğrulama kodu bulunur. CSV hücreleri Formula Injection (`=`, `+`, `-`, `@`) nötralizasyonundan geçer.

## P3 — Doğrulama, Kod Kalitesi & İletişim
15. **Zorunlu Doğrulama Kapıları:**
    - DB değiştiyse: `supabase db push --remote --include-all --yes`
    - Edge Function değiştiyse: `supabase functions deploy rpc --no-verify-jwt --remote --yes`
    - Kod değiştiyse: `dart format lib test && flutter analyze --fatal-infos && flutter test`
    - Yeni paket/plugin eklendiyse kullanıcıya tam yeniden başlatma (stop + start) gerektiği açıkça söylenir.
16. **Hata Yönetimi & Migration Hijyeni:** `catch (_)` ile gerçek hata mesajı yutulmaz. Uzak DB'ye uygulanmış migration düzenlenmez; düzeltmeler yeni numaralı migration ile yapılır. Kullanılmayan dosyalar temizlenir.
17. **İletişim:** Tüm iletişim, kod yorumları ve dokümantasyon **Türkçe**, net, kısa ve çözüm odaklı tutulur.
