/// Uygulama geneli kanonik rota sabitleri (`docs/06-ui-screens-ux.md` §2).
abstract final class RoutePaths {
  // Kimlik & Onboarding
  static const String giris = '/giris';
  static const String kayit = '/kayit';
  static const String sifreSifirla = '/sifre-sifirla';
  static const String baslangic = '/baslangic';
  static const String davetSahiplen = '/davet-sahiplen';
  static const String onboardingImport = '/onboarding-import';

  // Yapı & Birim
  static const String yapilar = '/yapilar';
  static const String yapiYeni = '/yapilar/yeni';
  static const String yapiDetay = '/yapi/:yapiId';
  static const String yapiKurulum = '/yapi/:yapiId/kurulum';
  static const String bolumDetay = '/yapi/:yapiId/bolum/:bolumId';
  static const String yapiDavetler = '/yapi/:yapiId/davetler';
  static const String yapiKvkk = '/yapi/:yapiId/kvkk';
  static const String yapiAyarlar = '/yapi/:yapiId/ayarlar';
  static const String yapiSanalPosAyar = '/yapi/:yapiId/ayarlar/sanal-pos';
  static const String yapiDevirTeslim = '/yapi/:yapiId/devir-teslim';

  // Finans
  static const String yapiFinans = '/yapi/:yapiId/finans';
  static const String yapiTahakkukDetay =
      '/yapi/:yapiId/tahakkuklar/:tahakkukId';
  static const String yapiTahsilatlar = '/yapi/:yapiId/tahsilatlar';
  static const String yapiTahsilatDetay =
      '/yapi/:yapiId/tahsilatlar/:tahsilatId';
  static const String yapiButce = '/yapi/:yapiId/butce';
  static const String yapiGecikmisGelirler = '/yapi/:yapiId/gecikmis-gelirler';
  static const String yapiGecikmisGiderler = '/yapi/:yapiId/gecikmis-giderler';
  static const String yapiBeklenen = '/yapi/:yapiId/beklenen';
  static const String yapiOzetRapor = '/yapi/:yapiId/ozet-rapor';
  static const String yapiAvansHavuzu = '/yapi/:yapiId/avans-havuzu';
  static const String yapiIcTahakkuklar = '/yapi/:yapiId/ic-tahakkuklar';
  static const String yapiCuzdanlar = '/yapi/:yapiId/cuzdanlar';
  static const String yapiCuzdanDetay = '/yapi/:yapiId/cuzdanlar/:cuzdanId';
  static const String yapiIsletmeProjeleri = '/yapi/:yapiId/isletme-projeleri';
  static const String yapiPeriyodikSablonlar =
      '/yapi/:yapiId/periyodik-sablonlar';
  static const String yapiBankaEslestirme = '/yapi/:yapiId/banka-eslestirme';
  static const String yapiOdemeBildirimleri =
      '/yapi/:yapiId/odeme-bildirimleri';
  static const String yapiSayacOkuma = '/yapi/:yapiId/sayac-okuma';
  static const String yapiRaporlar = '/yapi/:yapiId/raporlar';
  static const String yapiRaporlarAsenkron = '/yapi/:yapiId/raporlar/asenkron';

  // Operasyon & Hukuk
  static const String yapiTalepler = '/yapi/:yapiId/talepler';
  static const String yapiDavalar = '/yapi/:yapiId/davalar';
  static const String yapiKararlar = '/yapi/:yapiId/kararlar';
  static const String yapiDuyurular = '/yapi/:yapiId/duyurular';
  static const String yapiBelgeler = '/yapi/:yapiId/belgeler';
  static const String yapiGenelKurul = '/yapi/:yapiId/genel-kurul';
  static const String yapiAnketler = '/yapi/:yapiId/anketler';
  static const String yapiGuvenlik = '/yapi/:yapiId/guvenlik';
  static const String yapiRezervasyon = '/yapi/:yapiId/rezervasyon';
  static const String yapiDenetimKayitlari = '/yapi/:yapiId/denetim-kayitlari';
  static const String yapiBildirimler = '/yapi/:yapiId/bildirimler';
  static const String yapiBildirimSablonlari =
      '/yapi/:yapiId/bildirim-sablonlari';

  // Kişiler & Rol Bazlı Paneller
  static const String kisiler = '/kisiler';
  static const String kisiDetay = '/kisi/:kisiId';
  static const String panelSakin = '/panel/sakin';
  static const String panelAvukat = '/panel/avukat';
  static const String panelTedarikci = '/panel/tedarikci';
  static const String panelPersonel = '/panel/personel';
  static const String panelDenetci = '/panel/denetci';
  static const String panelTemsilci = '/panel/temsilci';
  static const String panelArsiv = '/panel/arsiv';
  static const String avukat = '/avukat';
  static const String sakinBakiye = '/sakin/bakiye';
  static const String sakinOdeme = '/sakin/odeme';
  static const String sakinOdemeSonuc = '/sakin/odeme/sonuc';
  static const String sakinTalepler = '/sakin/talepler';
  static const String sakinDuyurular = '/sakin/duyurular';
  static const String sakinAnketler = '/sakin/anketler';
  static const String sakinKararlar = '/sakin/kararlar';
  static const String sakinBelgeler = '/sakin/belgeler';
  static const String sakinRezervasyon = '/sakin/rezervasyon';
  static const String tedarikci = '/tedarikci';

  // Hesap, Bildirim, Yasal & Sistem Durum Ekranları
  static const String hesapProfil = '/hesap/profil';
  static const String hesapIbanlar = '/hesap/ibanlar';
  static const String hesapGuvenlik = '/hesap/guvenlik';
  static const String hesapKvkkSilme = '/hesap/kvkk-silme';
  static const String hesapKvkkDisaAktar = '/hesap/kvkk-disa-aktar';
  static const String bildirimler = '/bildirimler';
  static const String yasal = '/yasal';
  static const String destek = '/destek';
  static const String hata403 = '/hata/403';
  static const String hata404 = '/hata/404';
  static const String bakim = '/bakim';
  static const String guncellemeGerekli = '/guncelleme-gerekli';

  // Sistem Yönetimi
  static const String sistemMutabakat = '/sistem/mutabakat-uyarilari';
  static const String sistemDlq = '/sistem/dlq';
  static const String sistemBildirimKuyrugu = '/sistem/bildirim-kuyrugu';
  static const String sistemCronLog = '/sistem/cron-log';
  static const String sistemPosOnaylari = '/sistem/pos-onaylari';
  static const String sistemAbonelikler = '/sistem/abonelikler';
  static const String sistemOrganizasyonlar = '/sistem/organizasyonlar';
  static const String sistemKvkk = '/sistem/kvkk';
  static const String sistemAyarlar = '/sistem/ayarlar';
  static const String sistemYoneticiler = '/sistem/yoneticiler';
  static const String sistemDestek = '/sistem/destek';

  // Aşama 0 iskelet doğrulama / tasarım sistemi önizleme rotası
  static const String devTasarimSistemi = '/tasarim-sistemi';

  /// Oturum gerektirmeyen açık rotalar (`docs/06-ui-screens-ux.md` §2).
  static const Set<String> publicPaths = <String>{
    giris,
    kayit,
    sifreSifirla,
    davetSahiplen,
    destek,
    bakim,
    guncellemeGerekli,
    hata403,
    hata404,
  };

  static bool isPublicPath(String location) {
    if (publicPaths.contains(location)) return true;
    if (location.startsWith('$yasal/')) return true;
    if (location == yasal) return true;
    return false;
  }
}
