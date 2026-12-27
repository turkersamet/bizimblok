/// `odeme_bildirimleri` DTO (`fromSnakeJson`).
class OdemeBildirimi {
  const OdemeBildirimi({
    required this.id,
    required this.yapiId,
    this.bolumId,
    this.bolumEtiketi,
    this.hedefCuzdanAdi,
    required this.gonderenAdi,
    required this.tutarKurus,
    this.dekontPath,
    this.aciklama,
    required this.durum,
    this.retNedeni,
    required this.islemTarihi,
  });

  final String id;
  final String yapiId;
  final String? bolumId;
  final String? bolumEtiketi;
  final String? hedefCuzdanAdi;
  final String gonderenAdi;
  final int tutarKurus;
  final String? dekontPath;
  final String? aciklama;
  final String durum; // 'beklemede' | 'onaylandi' | 'reddedildi'
  final String? retNedeni;
  final DateTime islemTarihi;

  factory OdemeBildirimi.fromSnakeJson(Map<String, dynamic> j) =>
      OdemeBildirimi(
        id: (j['id'] as String?) ?? '',
        yapiId: (j['yapi_id'] as String?) ?? '',
        bolumId: j['bolum_id'] as String?,
        bolumEtiketi: j['bolum_etiketi'] as String?,
        hedefCuzdanAdi: j['hedef_cuzdan_adi'] as String?,
        gonderenAdi: (j['gonderen_adi'] as String?) ?? 'Sakin',
        tutarKurus: (j['tutar_kurus'] as num?)?.toInt() ?? 0,
        dekontPath: j['dekont_path'] as String?,
        aciklama: j['aciklama'] as String?,
        durum: (j['durum'] as String?) ?? 'beklemede',
        retNedeni: j['ret_nedeni'] as String?,
        islemTarihi:
            DateTime.tryParse((j['islem_tarihi'] as String?) ?? '') ??
            DateTime.now(),
      );
}
