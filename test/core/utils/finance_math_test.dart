import 'package:bizim_blok/core/utils/finance_math.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('FinanceMath.divRoundHalfUp', () {
    test('rounds .5 upward', () {
      expect(
        FinanceMath.divRoundHalfUp(BigInt.from(5), BigInt.from(2)),
        BigInt.from(3),
      );
      expect(
        FinanceMath.divRoundHalfUp(BigInt.from(7), BigInt.from(2)),
        BigInt.from(4),
      );
      expect(
        FinanceMath.divRoundHalfUp(BigInt.from(1), BigInt.from(3)),
        BigInt.zero,
      );
      expect(
        FinanceMath.divRoundHalfUp(BigInt.from(2), BigInt.from(3)),
        BigInt.one,
      );
    });
  });

  group('FinanceMath.gunlukBasitFaizKurus', () {
    test('computes 5% monthly interest over 30 days accurately', () {
      final faiz = FinanceMath.gunlukBasitFaizKurus(
        anaparaKurus: BigInt.from(100000), // 1.000,00 ₺
        aylikOranYuzde: 5.0,
        gunSayisi: 30,
      );
      expect(faiz, BigInt.from(5000)); // 50,00 ₺
    });

    test('handles 100M TL x 2000 days without overflow (BigInt)', () {
      final hundredMillionTLKurus = BigInt.from(100000000) * BigInt.from(100);
      final faiz = FinanceMath.gunlukBasitFaizKurus(
        anaparaKurus: hundredMillionTLKurus,
        aylikOranYuzde: 5.0,
        gunSayisi: 2000,
      );
      // 10^10 * 500 * 2000 / 300000 = 33,333,333,333.33... -> 33,333,333,333
      expect(faiz, BigInt.from(33333333333));
    });
  });

  group('FinanceMath.largestRemainderDagit', () {
    test('guarantees exact sum on indivisible equal split', () {
      final shares = FinanceMath.esitDagit(toplamTutarKurus: 10000, adet: 3);
      expect(shares, <int>[3334, 3333, 3333]);
      expect(shares.fold<int>(0, (a, b) => a + b), 10000);
    });

    test('guarantees exact sum on weighted split', () {
      final shares = FinanceMath.largestRemainderDagit(
        toplamTutarKurus: 100001,
        agirliklar: <double>[1, 2, 3, 4],
      );
      expect(shares.fold<int>(0, (a, b) => a + b), 100001);
    });
  });
}
