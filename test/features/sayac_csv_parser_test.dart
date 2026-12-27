import 'package:bizim_blok/features/operasyon/services/sayac_csv_parser.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'SayacCsvParser parses semicolon CSV with header and Turkish decimals',
    () {
      final rows = SayacCsvParser.parse(
        'bolumNo;oncekiEndeks;yeniEndeks\n'
        '1;100,5;120,0\n'
        '=2;50;80\n',
      );

      expect(rows.length, 2);
      expect(rows[0].bolumNo, '1');
      expect(rows[0].tuketim, closeTo(19.5, 0.001));
      // Formula Injection önek temizliği
      expect(rows[1].bolumNo, '2');
      expect(rows[1].tuketim, 30);
    },
  );

  test('SayacCsvParser rejects decreasing meter reading', () {
    expect(
      () => SayacCsvParser.parse('1;120;100'),
      throwsA(isA<FormatException>()),
    );
  });
}
