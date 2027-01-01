enum YapiTipi { toplu, ana }

enum YapiTuru { site, blok, apartman, tesis }

enum BolumTipi { daire, isYeri, ticariOrtakAlan }

enum DolulukDurumu { dolu, bos, tadilatta }

/// Yapı özeti (`snake_case` PostgREST ↔ `camelCase` açık DTO eşlemesi).
class Yapi {
  const Yapi({
    required this.id,
    required this.ad,
    required this.tip,
    required this.tur,
    this.ustYapiId,
    this.iletisimKisiAdi,
    this.blokSayisi = 0,
    this.toplamBolumSayisi = 0,
    this.aktifProjeBitisTarihi,
    this.aktifProjeGeciciMi = false,
    this.gecikmisAlacakKurus = 0,
    this.gecikmisBorcKurus = 0,
    this.acikTalepSayisi = 0,
    this.gorevliSayisi = 0,
    this.aktifDavaSayisi = 0,
    this.hariciYonetimMi = false,
  });

  final String id;
  final String ad;
  final YapiTipi tip;
  final YapiTuru tur;
  final String? ustYapiId;
  final String? iletisimKisiAdi;
  final int blokSayisi;
  final int toplamBolumSayisi;
  final DateTime? aktifProjeBitisTarihi;
  final bool aktifProjeGeciciMi;
  final int gecikmisAlacakKurus;
  final int gecikmisBorcKurus;
  final int acikTalepSayisi;
  final int gorevliSayisi;
  final int aktifDavaSayisi;
  final bool hariciYonetimMi;

  factory Yapi.fromSnakeJson(Map<String, dynamic> json) {
    final gorevliList = json['gorevli_idleri'];
    return Yapi(
      id: (json['id'] as String?) ?? '',
      ad: (json['ad'] as String?) ?? '',
      tip: json['tip'] == 'toplu' ? YapiTipi.toplu : YapiTipi.ana,
      tur: switch (json['tur']) {
        'site' => YapiTuru.site,
        'blok' => YapiTuru.blok,
        'tesis' => YapiTuru.tesis,
        _ => YapiTuru.apartman,
      },
      ustYapiId: json['ust_yapi_id'] as String?,
      iletisimKisiAdi: json['iletisim_kisi_adi'] as String?,
      blokSayisi: (json['blok_sayisi'] as num?)?.toInt() ?? 0,
      toplamBolumSayisi: (json['toplam_bolum_sayisi'] as num?)?.toInt() ?? 0,
      aktifProjeBitisTarihi: json['aktif_proje_bitis_tarihi'] != null
          ? DateTime.tryParse(json['aktif_proje_bitis_tarihi'] as String)
          : null,
      aktifProjeGeciciMi: json['aktif_proje_gecici_mi'] == true,
      gecikmisAlacakKurus:
          (json['gecikmis_alacak_kurus'] as num?)?.toInt() ?? 0,
      gecikmisBorcKurus: (json['gecikmis_borc_kurus'] as num?)?.toInt() ?? 0,
      acikTalepSayisi: (json['acik_talep_sayisi'] as num?)?.toInt() ?? 0,
      gorevliSayisi: gorevliList is List ? gorevliList.length : 0,
      aktifDavaSayisi: (json['aktif_dava_sayisi'] as num?)?.toInt() ?? 0,
      hariciYonetimMi: json['harici_yonetim_mi'] == true,
    );
  }
}

/// Bölüm özeti (`bolumler` tablosu).
class Bolum {
  const Bolum({
    required this.id,
    required this.yapiId,
    required this.bolumNumarasi,
    this.kapiNumarasi,
    required this.arsaPayi,
    this.tip = BolumTipi.daire,
    this.iletisimKisisiId,
    this.iletisimKisiAdi,
    this.iletisimBilgisi,
    this.dolulukDurumu = DolulukDurumu.dolu,
    this.gecikmisBakiyeKurus = 0,
    this.enEskiGecikmisSonOdeme,
    this.acikTalepSayisi = 0,
    this.aktifDavaSayisi = 0,
    this.toplamTalepSayisi = 0,
    this.toplamDavaSayisi = 0,
  });

  final String id;
  final String yapiId;
  final int bolumNumarasi;
  final String? kapiNumarasi;
  final int arsaPayi;
  final BolumTipi tip;
  final String? iletisimKisisiId;
  final String? iletisimKisiAdi;
  final String? iletisimBilgisi;
  final DolulukDurumu dolulukDurumu;
  final int gecikmisBakiyeKurus;
  final DateTime? enEskiGecikmisSonOdeme;
  final int acikTalepSayisi;
  final int aktifDavaSayisi;
  final int toplamTalepSayisi;
  final int toplamDavaSayisi;

  factory Bolum.fromSnakeJson(Map<String, dynamic> json) {
    return Bolum(
      id: (json['id'] as String?) ?? '',
      yapiId: (json['yapi_id'] as String?) ?? '',
      bolumNumarasi: (json['bolum_numarasi'] as num?)?.toInt() ?? 0,
      kapiNumarasi: json['kapi_numarasi'] as String?,
      arsaPayi: (json['arsa_payi'] as num?)?.toInt() ?? 0,
      tip: switch (json['tip']) {
        'isYeri' => BolumTipi.isYeri,
        'ticariOrtakAlan' => BolumTipi.ticariOrtakAlan,
        _ => BolumTipi.daire,
      },
      iletisimKisisiId: json['iletisim_kisisi_id'] as String?,
      iletisimKisiAdi: json['iletisim_kisi_adi'] as String?,
      iletisimBilgisi: json['iletisim_bilgisi'] as String?,
      dolulukDurumu: switch (json['doluluk_durumu']) {
        'bos' => DolulukDurumu.bos,
        'tadilatta' => DolulukDurumu.tadilatta,
        _ => DolulukDurumu.dolu,
      },
      gecikmisBakiyeKurus:
          (json['gecikmis_bakiye_kurus'] as num?)?.toInt() ?? 0,
      enEskiGecikmisSonOdeme: json['en_eski_gecikmis_son_odeme'] != null
          ? DateTime.tryParse(json['en_eski_gecikmis_son_odeme'] as String)
          : null,
      acikTalepSayisi: (json['acik_talep_sayisi'] as num?)?.toInt() ?? 0,
      aktifDavaSayisi: (json['aktif_dava_sayisi'] as num?)?.toInt() ?? 0,
      toplamTalepSayisi:
          (json['toplam_talep_sayisi'] as num?)?.toInt() ??
          (json['acik_talep_sayisi'] as num?)?.toInt() ??
          0,
      toplamDavaSayisi:
          (json['toplam_dava_sayisi'] as num?)?.toInt() ??
          (json['aktif_dava_sayisi'] as num?)?.toInt() ??
          0,
    );
  }
}

/// Kişi özeti (`kisiOzetGetir` / `kisiler`).
class KisiOzet {
  const KisiOzet({
    required this.id,
    required this.adi,
    this.tipi = 'gercek',
    this.birincilIletisim,
    this.roller = const <String>[],
    this.maskeliMi = false,
  });

  final String id;
  final String adi;
  final String tipi;
  final String? birincilIletisim;
  final List<String> roller;
  final bool maskeliMi;

  String get basHarfler {
    final parts = adi
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }
}
