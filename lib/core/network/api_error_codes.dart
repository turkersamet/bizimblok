/// Standart API hata kodları ve Türkçe kullanıcı mesajları.
/// Referans: `docs/05-api-contracts.md`
abstract final class ApiErrorCodes {
  static const String kimlikDogrulanmadi = 'KIMLIK_DOGRULANMADI';
  static const String yetkiYok = 'YETKI_YOK';
  static const String abonelikSuresiDoldu = 'ABONELIK_SURESI_DOLDU';
  static const String kayitBulunamadi = 'KAYIT_BULUNAMADI';
  static const String dosyaGecersiz = 'DOSYA_GECERSIZ';
  static const String dosyaBoyutAsildi = 'DOSYA_BOYUT_ASILDI';
  static const String desteklenmeyenMedyaTipi = 'DESTEKLENMEYEN_MEDYA_TIPI';
  static const String idempotencyCakisma = 'IDEMPOTENCY_CAKISMA';
  static const String gecersizDurumGecisi = 'GECERSIZ_DURUM_GECISI';
  static const String aktifOdemeVar = 'AKTIF_ODEME_VAR';
  static const String odemeZamanAsimi = 'ODEME_ZAMAN_ASIMI';
  static const String donemKapali = 'DONEM_KAPALI';
  static const String donemKapatilmadi = 'DONEM_KAPATILMADI';
  static const String butceLimitiAsildi = 'BUTCE_LIMITI_ASILDI';
  static const String yetersizBakiye = 'YETERSIZ_BAKIYE';
  static const String replayLimitAsildi = 'REPLAY_LIMIT_ASILDI';
  static const String kotaAsildi = 'KOTA_ASILDI';
  static const String yetersizSmsKontoru = 'YETERSIZ_SMS_KONTORU';
  static const String sonYonetici = 'SON_YONETICI';
  static const String sonSistemYoneticisi = 'SON_SISTEM_YONETICISI';
  static const String tutarUyusmazligi = 'TUTAR_UYUSMAZLIGI';
  static const String eksikSayacOkumasi = 'EKSIK_SAYAC_OKUMASI';
  static const String avansDevreDisi = 'AVANS_DEVRE_DISI';
  static const String guncellemeGerekli = 'GUNCELLEME_GEREKLI';
  static const String rateLimitAsildi = 'RATE_LIMIT_ASILDI';
  static const String bakimModu = 'BAKIM_MODU';
  static const String agZamanAsimi = 'AG_ZAMAN_ASIMI';
  static const String bilinmeyenHata = 'BILINMEYEN_HATA';

  static const Map<String, String> turkishMessages = <String, String>{
    kimlikDogrulanmadi: 'Oturumunuz doğrulanamadı. Lütfen yeniden giriş yapın.',
    yetkiYok: 'Bu işlemi gerçekleştirmek için yetkiniz yok.',
    abonelikSuresiDoldu:
        'Abonelik süreniz doldu; yazma işlemleri salt-okunur moda alındı.',
    kayitBulunamadi: 'Aradığınız kayıt bulunamadı.',
    dosyaGecersiz: 'Yüklenen dosya geçersiz veya bozuk.',
    dosyaBoyutAsildi: 'Dosya boyutu izin verilen sınırı aşıyor.',
    desteklenmeyenMedyaTipi: 'Bu dosya türü desteklenmiyor.',
    idempotencyCakisma:
        'Bu işlem zaten gönderildi veya devam ediyor. Lütfen sonucu kontrol edin.',
    gecersizDurumGecisi: 'Bu kayıt için istenen durum değişikliği geçersiz.',
    aktifOdemeVar: 'Bu borç için devam eden bir ödeme işleminiz var.',
    odemeZamanAsimi:
        'Ödeme oturumu zaman aşımına uğradı; lütfen tekrar kontrol edin.',
    donemKapali: 'Bu bütçe dönemi kapatıldığı için değişiklik yapılamaz.',
    donemKapatilmadi: 'Önce mevcut dönemi kapatmalısınız.',
    butceLimitiAsildi:
        'Ek bütçe limiti aşıldı; karar bağlantısı girilmezse "Onaysız" olarak devam edebilirsiniz.',
    yetersizBakiye: 'İşlem için cüzdan bakiyesi yetersiz.',
    replayLimitAsildi:
        'Çok fazla bağlı hareket var; inceleme için yönetime iletildi.',
    kotaAsildi: 'Paket yapı veya bölüm limitine ulaştınız.',
    yetersizSmsKontoru: 'Yeterli SMS kontörünüz bulunmuyor.',
    sonYonetici:
        'Yapının tek aktif yöneticisi hesabı silmeden önce devir-teslim yapmalı veya yeni yönetici atamalıdır.',
    sonSistemYoneticisi: 'Son aktif sistem yöneticisi pasiflenemez.',
    tutarUyusmazligi: 'Ödeme tutarı doğrulanamadı.',
    eksikSayacOkumasi:
        'Tüm aktif bölümlerin sayacı girilmeden dağıtım yapılamaz.',
    avansDevreDisi:
        'Fazla ödeme (Avans Havuzu) Faz 2 ile aktifleşecektir; lütfen en fazla açık bakiye kadar giriniz.',
    guncellemeGerekli: 'Devam etmek için uygulamayı güncelleyin.',
    rateLimitAsildi: 'Çok fazla istek; lütfen biraz sonra tekrar deneyin.',
    bakimModu:
        'Sistem planlı bakım çalışması nedeniyle geçici olarak kapalıdır.',
    agZamanAsimi:
        'Bağlantı zaman aşımına uğradı. Tekrar denerseniz çift kayıt oluşmaz.',
    bilinmeyenHata: 'Beklenmeyen bir hata oluştu. Lütfen tekrar deneyin.',
  };

  static const Map<String, int> httpStatusByCode = <String, int>{
    dosyaGecersiz: 400,
    kimlikDogrulanmadi: 401,
    yetkiYok: 403,
    abonelikSuresiDoldu: 403,
    kayitBulunamadi: 404,
    idempotencyCakisma: 409,
    gecersizDurumGecisi: 409,
    aktifOdemeVar: 409,
    odemeZamanAsimi: 409,
    donemKapali: 409,
    donemKapatilmadi: 409,
    butceLimitiAsildi: 409,
    yetersizBakiye: 409,
    replayLimitAsildi: 409,
    kotaAsildi: 409,
    yetersizSmsKontoru: 409,
    sonYonetici: 409,
    sonSistemYoneticisi: 409,
    dosyaBoyutAsildi: 413,
    desteklenmeyenMedyaTipi: 415,
    tutarUyusmazligi: 422,
    eksikSayacOkumasi: 422,
    avansDevreDisi: 422,
    guncellemeGerekli: 426,
    rateLimitAsildi: 429,
    bakimModu: 503,
    agZamanAsimi: 504,
  };

  /// Hata kodunu Türkçe kullanıcı mesajına çevirir.
  static String messageFor(String? code, {String? fallback}) {
    if (code != null && turkishMessages.containsKey(code)) {
      return turkishMessages[code]!;
    }
    if (fallback != null && fallback.trim().isNotEmpty) {
      return fallback;
    }
    return turkishMessages[bilinmeyenHata]!;
  }
}
