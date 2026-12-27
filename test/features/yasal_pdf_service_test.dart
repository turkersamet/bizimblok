import 'package:bizim_blok/features/operasyon/services/yasal_pdf_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('YasalPdfService builds valid %PDF bytes with QR and summary', () async {
    final bytes = await YasalPdfService.buildRaporPdf(<String, dynamic>{
      'raporTipi': 'kmkIsletmeDefteri',
      'yapiAdi': 'Deneme Sitesi',
      'vergiNo': '1234567890',
      'dogrulamaKodu': 'A1B2C3D4E5F6',
      'uretilmeTarihi': '2026-12-26T20:00:00Z',
      'ozet': <String, dynamic>{
        'kasaToplamKurus': 1250000,
        'tahakkukToplamKurus': 1500000,
        'tahsilatToplamKurus': 1250000,
        'tahakkukAdet': 10,
        'tahsilatAdet': 8,
      },
    });

    expect(bytes.length, greaterThan(500));
    // PDF magic bytes: %PDF
    expect(bytes.sublist(0, 4), [0x25, 0x50, 0x44, 0x46]);
  });

  test('YasalPdfService builds valid icra odeme emri %PDF bytes', () async {
    final bytes = await YasalPdfService.buildIcraOdemeEmriPdf(
      davaId: 'dv_1234567890',
      dosyaNo: '2026/123 E.',
      mahkemeAdi: 'İstanbul 1. İcra Dairesi',
      durum: 'icraTakibi',
      bagliBorcSayisi: 3,
      toplamTutarKurus: 450000,
    );

    expect(bytes.length, greaterThan(500));
    expect(bytes.sublist(0, 4), [0x25, 0x50, 0x44, 0x46]);
  });
}
