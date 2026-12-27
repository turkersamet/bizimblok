import 'package:bizim_blok/core/utils/formatters.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('formatKurusTL', () {
    test('formats standard TL amounts with tr_TR separators', () {
      expect(formatKurusTL(0), '0,00 ₺');
      expect(formatKurusTL(5), '0,05 ₺');
      expect(formatKurusTL(50), '0,50 ₺');
      expect(formatKurusTL(125050), '1.250,50 ₺');
      expect(formatKurusTL(100000000), '1.000.000,00 ₺');
      expect(formatKurusTL(-125050), '-1.250,50 ₺');
      expect(formatKurusTL(125050, includeSymbol: false), '1.250,50');
    });
  });

  group('parseTLToKurus', () {
    test('parses valid TL formats accurately', () {
      expect(parseTLToKurus('1.250,50'), 125050);
      expect(parseTLToKurus('1250,5'), 125050);
      expect(parseTLToKurus('1250.50'), 125050);
      expect(parseTLToKurus('1250'), 125000);
      expect(parseTLToKurus('1.250,50 ₺'), 125050);
    });

    test('rejects invalid, negative, or >2 decimal inputs', () {
      expect(parseTLToKurus(''), isNull);
      expect(parseTLToKurus('-10,00'), isNull);
      expect(parseTLToKurus('10,123'), isNull);
      expect(parseTLToKurus('abc'), isNull);
    });
  });

  group('formatTarihTR / formatTarihSaatTR', () {
    test('formats dates in Europe/Istanbul (UTC+3)', () {
      final utc = DateTime.utc(2026, 12, 25, 22, 30); // 2026-12-26 01:30 TRT
      expect(formatTarihTR(utc), '26.12.2026');
      expect(formatTarihSaatTR(utc), '26.12.2026 01:30');
    });
  });

  group('formatTelefonTR / normalizeTelefonE164', () {
    test('normalizes and formats Turkish mobile numbers cleanly', () {
      expect(normalizeTelefonE164('5055554455'), '+905055554455');
      expect(normalizeTelefonE164('0505 555 44 55'), '+905055554455');
      expect(normalizeTelefonE164('+905055554455'), '+905055554455');
      expect(normalizeTelefonE164('12345'), isNull);

      expect(formatTelefonTR('5055554455'), '0505 555 44 55');
      expect(formatTelefonTR('+905055554455'), '0505 555 44 55');
      expect(formatTelefonTR('05** *** ** 67'), '05** *** ** 67');
      expect(formatTelefonTR('ali@ornek.com'), 'ali@ornek.com');
    });
  });
}
