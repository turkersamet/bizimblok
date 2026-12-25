import 'package:bizim_blok/core/utils/date_utils.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Europe/Istanbul date helpers', () {
    test('respects UTC+3 midnight boundary', () {
      // 2026-12-25 21:00 UTC == 2026-12-26 00:00 TRT
      final trtMidnight = DateTime.utc(2026, 12, 25, 21, 0);
      expect(istanbulGunu(trtMidnight), DateTime.utc(2026, 12, 26));
      expect(donemAnahtari(trtMidnight), '2026-12');
    });

    test('gunFarkiIstanbul ignores time of day', () {
      final a = DateTime.utc(2026, 12, 30);
      final b = DateTime.utc(2026, 12, 26);
      expect(gunFarkiIstanbul(a, b), 4);
      expect(gunFarkiIstanbul(b, a), -4);
    });

    test('gecikmeGunuHesapla returns 0 when not overdue', () {
      final nowUtc = DateTime.utc(2026, 12, 25, 22, 0); // 2026-12-26 TRT
      expect(gecikmeGunuHesapla(DateTime.utc(2026, 12, 27), nowUtc: nowUtc), 0);
      expect(gecikmeGunuHesapla(DateTime.utc(2026, 12, 26), nowUtc: nowUtc), 0);
      expect(gecikmeGunuHesapla(DateTime.utc(2026, 12, 20), nowUtc: nowUtc), 6);
    });
  });
}
