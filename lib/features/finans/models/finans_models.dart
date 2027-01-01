/// `cuzdanlar` modeli (teknik `genel` cüzdanları UI listelerinde gizlenir).
class Cuzdan {
  const Cuzdan({
    required this.id,
    required this.yapiId,
    required this.gorunenAd,
    required this.tip,
    this.tur = 'varlik',
    this.fonTuru = 'isletme',
    this.guncelBakiyeKurus = 0,
    this.aktifMi = true,
  });

  final String id;
  final String yapiId;
  final String gorunenAd;
  final String tip; // 'nakit' | 'banka' | 'kredi' | 'krediKarti'
  final String tur; // 'varlik' | 'borc'
  final String fonTuru;
  final int guncelBakiyeKurus;
  final bool aktifMi;

  factory Cuzdan.fromSnakeJson(Map<String, dynamic> j) => Cuzdan(
    id: (j['id'] as String?) ?? '',
    yapiId: (j['yapi_id'] as String?) ?? '',
    gorunenAd: (j['gorunen_ad'] as String?) ?? '',
    tip: (j['tip'] as String?) ?? 'nakit',
    tur: (j['tur'] as String?) ?? 'varlik',
    fonTuru: (j['fon_turu'] as String?) ?? 'isletme',
    guncelBakiyeKurus: (j['guncel_bakiye_kurus'] as num?)?.toInt() ?? 0,
    aktifMi: j['aktif_mi'] != false,
  );
}

/// `tahakkuklar` DTO (`faiz_*` düz sütunları okunur, UI'da "Borç / Alacak Kaydı").
class Tahakkuk {
  const Tahakkuk({
    required this.id,
    required this.yapiId,
    this.bolumId,
    required this.kaynakId,
    required this.kaynakAdi,
    required this.hedefId,
    required this.hedefAdi,
    required this.tutarKurus,
    required this.guncelAnaparaKurus,
    required this.guncelBakiyeKurus,
    this.faizGuncelBakiyeKurus = 0,
    this.faizTemerrutGuncelKurus = 0,
    required this.kategori,
    required this.kategoriKodu,
    required this.aciklama,
    this.fonTuru = 'isletme',
    required this.zamani,
    this.sonOdeme,
    this.aktifMi = true,
    this.tersKayitMi = false,
    this.tersKayitlaKapatildiMi = false,
    this.acilisDevriMi = false,
    this.butceDisiMi = false,
  });

  final String id;
  final String yapiId;
  final String? bolumId;
  final String kaynakId;
  final String kaynakAdi;
  final String hedefId;
  final String hedefAdi;
  final int tutarKurus;
  final int guncelAnaparaKurus;
  final int guncelBakiyeKurus;
  final int faizGuncelBakiyeKurus;
  final int faizTemerrutGuncelKurus;
  final String kategori;
  final String kategoriKodu;
  final String aciklama;
  final String fonTuru;
  final DateTime zamani;
  final DateTime? sonOdeme;
  final bool aktifMi;
  final bool tersKayitMi;
  final bool tersKayitlaKapatildiMi;
  final bool acilisDevriMi;
  final bool butceDisiMi;

  bool get gelirMi => kaynakId == yapiId;

  factory Tahakkuk.fromSnakeJson(Map<String, dynamic> j) => Tahakkuk(
    id: (j['id'] as String?) ?? '',
    yapiId: (j['yapi_id'] as String?) ?? '',
    bolumId: j['bolum_id'] as String?,
    kaynakId: (j['kaynak_id'] as String?) ?? '',
    kaynakAdi: (j['kaynak_adi'] as String?) ?? '',
    hedefId: (j['hedef_id'] as String?) ?? '',
    hedefAdi: (j['hedef_adi'] as String?) ?? '',
    tutarKurus: (j['tutar_kurus'] as num?)?.toInt() ?? 0,
    guncelAnaparaKurus: (j['guncel_anapara_kurus'] as num?)?.toInt() ?? 0,
    guncelBakiyeKurus: (j['guncel_bakiye_kurus'] as num?)?.toInt() ?? 0,
    faizGuncelBakiyeKurus:
        (j['faiz_guncel_bakiye_kurus'] as num?)?.toInt() ?? 0,
    faizTemerrutGuncelKurus:
        (j['faiz_guncel_temerrut_bakiye_kurus'] as num?)?.toInt() ?? 0,
    kategori: (j['kategori'] as String?) ?? '',
    kategoriKodu: (j['kategori_kodu'] as String?) ?? '',
    aciklama: (j['aciklama'] as String?) ?? '',
    fonTuru: (j['fon_turu'] as String?) ?? 'isletme',
    zamani: DateTime.tryParse((j['zamani'] as String?) ?? '') ?? DateTime.now(),
    sonOdeme: j['son_odeme'] != null
        ? DateTime.tryParse(j['son_odeme'] as String)
        : null,
    aktifMi: j['aktif_mi'] != false,
    tersKayitMi: j['ters_kayit_mi'] == true,
    tersKayitlaKapatildiMi: j['ters_kayitla_kapatildi_mi'] == true,
    acilisDevriMi: j['acilis_devri_mi'] == true,
    butceDisiMi: j['butce_disi_mi'] == true,
  );
}

/// `tahsilatlar` modeli.
class Tahsilat {
  const Tahsilat({
    required this.id,
    required this.yapiId,
    required this.tahakkukId,
    required this.kaynakCuzdanAdi,
    required this.hedefCuzdanAdi,
    required this.tutarKurus,
    required this.anaparadanDusenKurus,
    this.faizdenDusenKurus = 0,
    this.temerrutFaizdenDusenKurus = 0,
    this.avansaAktarilanKurus = 0,
    required this.yontem,
    this.aciklama,
    this.tersKayitMi = false,
    this.duzeltildiMi = false,
    required this.zamani,
  });

  final String id;
  final String yapiId;
  final String tahakkukId;
  final String kaynakCuzdanAdi;
  final String hedefCuzdanAdi;
  final int tutarKurus;
  final int anaparadanDusenKurus;
  final int faizdenDusenKurus;
  final int temerrutFaizdenDusenKurus;
  final int avansaAktarilanKurus;
  final String yontem;
  final String? aciklama;
  final bool tersKayitMi;
  final bool duzeltildiMi;
  final DateTime zamani;

  factory Tahsilat.fromSnakeJson(Map<String, dynamic> j) => Tahsilat(
    id: (j['id'] as String?) ?? '',
    yapiId: (j['yapi_id'] as String?) ?? '',
    tahakkukId: (j['tahakkuk_id'] as String?) ?? '',
    kaynakCuzdanAdi: (j['kaynak_cuzdan_adi'] as String?) ?? '',
    hedefCuzdanAdi: (j['hedef_cuzdan_adi'] as String?) ?? '',
    tutarKurus: (j['tutar_kurus'] as num?)?.toInt() ?? 0,
    anaparadanDusenKurus: (j['anaparadan_dusen_kurus'] as num?)?.toInt() ?? 0,
    faizdenDusenKurus: (j['faizden_dusen_kurus'] as num?)?.toInt() ?? 0,
    temerrutFaizdenDusenKurus:
        (j['temerrut_faizden_dusen_kurus'] as num?)?.toInt() ?? 0,
    avansaAktarilanKurus: (j['avansa_aktarilan_kurus'] as num?)?.toInt() ?? 0,
    yontem: (j['yontem'] as String?) ?? 'bankaHavale',
    aciklama: j['aciklama'] as String?,
    tersKayitMi: j['ters_kayit_mi'] == true,
    duzeltildiMi: j['duzeltildi_mi'] == true,
    zamani: DateTime.tryParse((j['zamani'] as String?) ?? '') ?? DateTime.now(),
  );
}

class FinansOzet {
  const FinansOzet({
    required this.kasaBankaToplamKurus,
    required this.cuzdanlar,
    required this.tahakkuklar,
    required this.tahsilatlar,
    this.sitePayiBorclari = const <Tahakkuk>[],
  });

  final int kasaBankaToplamKurus;
  final List<Cuzdan> cuzdanlar;
  final List<Tahakkuk> tahakkuklar;
  final List<Tahsilat> tahsilatlar;
  final List<Tahakkuk> sitePayiBorclari;
}
