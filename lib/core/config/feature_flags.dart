/// `sistem_ayarlar` tablosundaki feature flag ve operasyonel kill-switch bayrakları.
class FeatureFlags {
  const FeatureFlags({
    this.faz2OtomasyonAktif = false,
    this.faz3HukukKurumsalAktif = false,
    this.sayacAktif = false,
    this.genelKurulAktif = false,
    this.anketAktif = false,
    this.guvenlikAktif = false,
    this.rezervasyonAktif = false,
    this.saasOrgAktif = false,
    this.sanalPosAktif = false,
    this.smsGonderimAktif = false,
    this.epostaGonderimAktif = false,
    this.periyodikUretimAktif = false,
    this.bakimModu = false,
  });

  // Faz aktivasyon bayrakları
  final bool faz2OtomasyonAktif;
  final bool faz3HukukKurumsalAktif;
  final bool sayacAktif;
  final bool genelKurulAktif;
  final bool anketAktif;
  final bool guvenlikAktif;
  final bool rezervasyonAktif;
  final bool saasOrgAktif;

  // Operasyonel kill-switch bayrakları
  final bool sanalPosAktif;
  final bool smsGonderimAktif;
  final bool epostaGonderimAktif;
  final bool periyodikUretimAktif;
  final bool bakimModu;

  /// Faz 1 (`v1.0a`) canlı varsayılanı: Faz 2/3/4 kapalı.
  static const FeatureFlags faz1Defaults = FeatureFlags();

  factory FeatureFlags.fromMap(Map<String, dynamic> map) {
    return FeatureFlags(
      faz2OtomasyonAktif:
          map['faz2OtomasyonAktif'] == true ||
          map['faz2_otomasyon_aktif'] == true,
      faz3HukukKurumsalAktif:
          map['faz3HukukKurumsalAktif'] == true ||
          map['faz3_hukuk_kurumsal_aktif'] == true,
      sayacAktif: map['sayacAktif'] == true || map['sayac_aktif'] == true,
      genelKurulAktif:
          map['genelKurulAktif'] == true || map['genel_kurul_aktif'] == true,
      anketAktif: map['anketAktif'] == true || map['anket_aktif'] == true,
      guvenlikAktif:
          map['guvenlikAktif'] == true || map['guvenlik_aktif'] == true,
      rezervasyonAktif:
          map['rezervasyonAktif'] == true || map['rezervasyon_aktif'] == true,
      saasOrgAktif:
          map['saasOrgAktif'] == true || map['saas_org_aktif'] == true,
      sanalPosAktif:
          map['sanalPosAktif'] == true || map['sanal_pos_aktif'] == true,
      smsGonderimAktif:
          map['smsGonderimAktif'] == true || map['sms_gonderim_aktif'] == true,
      epostaGonderimAktif:
          map['epostaGonderimAktif'] == true ||
          map['eposta_gonderim_aktif'] == true,
      periyodikUretimAktif:
          map['periyodikUretimAktif'] == true ||
          map['periyodik_uretim_aktif'] == true,
      bakimModu: map['bakimModu'] == true || map['bakim_modu'] == true,
    );
  }
}
