import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../core/logging/app_error_reporter.dart';
import '../../../core/utils/formatters.dart';

/// Standart şablonlu (vergi no, `Europe/Istanbul` tarih, `Sayfa X / Y`, QR)
/// ikili PDF rapor üretici (`docs/08-mvp-roadmap.md`).
class YasalPdfService {
  YasalPdfService._();

  static String _formatPdfTL(int kurus) =>
      formatKurusTL(kurus).replaceAll('₺', 'TL');

  static String _raporBaslik(String raporTipi) => switch (raporTipi) {
    'bolumEkstresi' => 'Bölüm Ekstresi',
    'donemOzeti' => 'Dönem Özeti Raporu',
    _ => 'KMK İşletme Defteri',
  };

  static Future<pw.Font?> _tryLoadFont(String assetPath) async {
    try {
      final data = await rootBundle.load(assetPath);
      return pw.Font.ttf(data);
    } catch (e, st) {
      AppErrorReporter.recordError(
        e,
        st,
        source: 'yasal_pdf_service.font:$assetPath',
      );
      return null;
    }
  }

  /// `yasalRaporOlustur` JSON çıktısından gerçek PDF baytları (`Uint8List`) üretir.
  static Future<Uint8List> buildRaporPdf(Map<String, dynamic> rapor) async {
    final regularFont = await _tryLoadFont('assets/fonts/Outfit-Regular.ttf');
    final boldFont = await _tryLoadFont('assets/fonts/Outfit-Bold.ttf');
    final theme = (regularFont != null && boldFont != null)
        ? pw.ThemeData.withFont(base: regularFont, bold: boldFont)
        : pw.ThemeData.base();

    final raporTipi = (rapor['raporTipi'] as String?) ?? 'kmkIsletmeDefteri';
    final yapiAdi = (rapor['yapiAdi'] as String?) ?? 'Yapı';
    final vergiNo = rapor['vergiNo'] as String?;
    final dogrulamaKodu = (rapor['dogrulamaKodu'] as String?) ?? '-';
    final uretilme =
        DateTime.tryParse((rapor['uretilmeTarihi'] as String?) ?? '') ??
        DateTime.now();
    final ozet = (rapor['ozet'] as Map<String, dynamic>?) ?? const {};
    final kasaKurus = (ozet['kasaToplamKurus'] as num?)?.toInt() ?? 0;
    final tahakkukKurus = (ozet['tahakkukToplamKurus'] as num?)?.toInt() ?? 0;
    final tahsilatKurus = (ozet['tahsilatToplamKurus'] as num?)?.toInt() ?? 0;
    final tahakkukAdet = (ozet['tahakkukAdet'] as num?)?.toInt() ?? 0;
    final tahsilatAdet = (ozet['tahsilatAdet'] as num?)?.toInt() ?? 0;

    final doc = pw.Document(
      title: '${_raporBaslik(raporTipi)} - $yapiAdi',
      author: 'Bizim Blok',
      theme: theme,
    );

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        footer: (context) => pw.Container(
          alignment: pw.Alignment.centerRight,
          padding: const pw.EdgeInsets.only(top: 8),
          decoration: const pw.BoxDecoration(
            border: pw.Border(top: pw.BorderSide(color: PdfColors.grey300)),
          ),
          child: pw.Text(
            'Bizim Blok · Doğrulama: $dogrulamaKodu · Sayfa ${context.pageNumber} / ${context.pagesCount}',
            style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
          ),
        ),
        build: (_) => <pw.Widget>[
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      _raporBaslik(raporTipi),
                      style: pw.TextStyle(
                        fontSize: 20,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColor.fromHex('#0F2B46'),
                      ),
                    ),
                    pw.SizedBox(height: 4),
                    pw.Text(
                      yapiAdi,
                      style: pw.TextStyle(
                        fontSize: 13,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    if (vergiNo != null && vergiNo.trim().isNotEmpty)
                      pw.Text(
                        'Vergi No: $vergiNo',
                        style: const pw.TextStyle(fontSize: 10),
                      ),
                    pw.Text(
                      'Üretim Tarihi (TRT): ${formatTarihSaatTR(uretilme)}',
                      style: const pw.TextStyle(
                        fontSize: 10,
                        color: PdfColors.grey700,
                      ),
                    ),
                  ],
                ),
              ),
              pw.SizedBox(width: 16),
              pw.Column(
                children: [
                  pw.BarcodeWidget(
                    barcode: pw.Barcode.qrCode(),
                    data: 'bizimblok://dogrula/$dogrulamaKodu',
                    width: 64,
                    height: 64,
                  ),
                  pw.SizedBox(height: 4),
                  pw.Text(
                    dogrulamaKodu,
                    style: pw.TextStyle(
                      fontSize: 8,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ],
          ),
          pw.SizedBox(height: 20),
          pw.Divider(color: PdfColors.grey400),
          pw.SizedBox(height: 12),
          pw.Text(
            'Finansal Özet',
            style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 8),
          pw.TableHelper.fromTextArray(
            headerDecoration: pw.BoxDecoration(
              color: PdfColor.fromHex('#F1F5F9'),
            ),
            headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold),
            cellPadding: const pw.EdgeInsets.all(8),
            headers: const ['Kalem', 'Kayıt Adedi', 'Tutar'],
            data: <List<String>>[
              [
                'Kasadaki Gerçek Para (Nakit + Banka)',
                '-',
                _formatPdfTL(kasaKurus),
              ],
              ['Toplam Tahakkuk', '$tahakkukAdet', _formatPdfTL(tahakkukKurus)],
              ['Toplam Tahsilat', '$tahsilatAdet', _formatPdfTL(tahsilatKurus)],
            ],
          ),
          pw.SizedBox(height: 16),
          pw.Text(
            'Bu belge Bizim Blok tarafından oluşturulmuştur. '
            'Doğrulama kodu ile rapor bütünlüğü kontrol edilebilir.',
            style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
          ),
        ],
      ),
    );

    return doc.save();
  }

  /// Faz 3.2 — İcra Ödeme Emri taslak PDF üretici (`Outfit`, `TL`, `Sayfa X / Y`, QR).
  static Future<Uint8List> buildIcraOdemeEmriPdf({
    required String davaId,
    required String dosyaNo,
    required String mahkemeAdi,
    required String durum,
    required int bagliBorcSayisi,
    required int toplamTutarKurus,
  }) async {
    final regularFont = await _tryLoadFont('assets/fonts/Outfit-Regular.ttf');
    final boldFont = await _tryLoadFont('assets/fonts/Outfit-Bold.ttf');
    final theme = (regularFont != null && boldFont != null)
        ? pw.ThemeData.withFont(base: regularFont, bold: boldFont)
        : pw.ThemeData.base();

    final now = DateTime.now();
    final kod = davaId.length > 10 ? davaId.substring(0, 10) : davaId;

    final doc = pw.Document(
      title: 'İcra Ödeme Emri - $dosyaNo',
      author: 'Bizim Blok',
      theme: theme,
    );

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        footer: (context) => pw.Container(
          alignment: pw.Alignment.centerRight,
          padding: const pw.EdgeInsets.only(top: 8),
          decoration: const pw.BoxDecoration(
            border: pw.Border(top: pw.BorderSide(color: PdfColors.grey300)),
          ),
          child: pw.Text(
            'Bizim Blok · Dosya: $dosyaNo · Sayfa ${context.pageNumber} / ${context.pagesCount}',
            style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
          ),
        ),
        build: (_) => <pw.Widget>[
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      'İcra Ödeme Emri Özeti',
                      style: pw.TextStyle(
                        fontSize: 20,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColor.fromHex('#0F2B46'),
                      ),
                    ),
                    pw.SizedBox(height: 6),
                    pw.Text('Dosya No: $dosyaNo'),
                    pw.Text('Merci: $mahkemeAdi'),
                    pw.Text('Durum: $durum'),
                    pw.Text(
                      'Üretim Tarihi (TRT): ${formatTarihSaatTR(now)}',
                      style: const pw.TextStyle(
                        fontSize: 10,
                        color: PdfColors.grey700,
                      ),
                    ),
                  ],
                ),
              ),
              pw.SizedBox(width: 16),
              pw.BarcodeWidget(
                barcode: pw.Barcode.qrCode(),
                data: 'bizimblok://icra/$kod',
                width: 64,
                height: 64,
              ),
            ],
          ),
          pw.SizedBox(height: 20),
          pw.TableHelper.fromTextArray(
            headerDecoration: pw.BoxDecoration(
              color: PdfColor.fromHex('#F1F5F9'),
            ),
            headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold),
            cellPadding: const pw.EdgeInsets.all(8),
            headers: const ['Açıklama', 'Değer'],
            data: <List<String>>[
              ['Bağlı Tahakkuk Adedi', '$bagliBorcSayisi'],
              ['Toplam Talep Tutarı', _formatPdfTL(toplamTutarKurus)],
            ],
          ),
          pw.SizedBox(height: 16),
          pw.Text(
            'Bu belge bilgilendirme ve icra dosyası hazırlık özetidir. '
            'Resmi tebligat yerine geçmez.',
            style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
          ),
        ],
      ),
    );

    return doc.save();
  }
}
