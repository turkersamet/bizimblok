/// `BigInt` ara çarpımlı, kuruş hassasiyetli ve Dart Web taşma-güvenli finans matematiği.
abstract final class FinanceMath {
  /// İki `BigInt` değerinin bölümünü `HALF_UP` kuralıyla yuvarlar.
  /// `pay >= 0` ve `payda > 0` varsayılır.
  static BigInt divRoundHalfUp(BigInt pay, BigInt payda) {
    if (payda <= BigInt.zero) {
      throw ArgumentError.value(payda, 'payda', 'Pozitif olmalıdır.');
    }
    if (pay.isNegative) {
      return -divRoundHalfUp(-pay, payda);
    }
    final q = pay ~/ payda;
    final r = pay % payda;
    final twiceR = r * BigInt.two;
    return twiceR >= payda ? q + BigInt.one : q;
  }

  /// Aylık yüzde oranı bazında günlük basit gecikme/temerrüt faizini (`BigInt`) hesaplar.
  ///
  /// Formül (ay = 30 gün):
  /// `faizKurus = roundHalfUp(anaparaKurus * oranBps * gunSayisi / (10000 * 30))`
  /// (`oranYuzde = 5.0` → `oranBps = 500`, yani 0.01% hassasiyetli tamsayı baz puan).
  static BigInt gunlukBasitFaizKurus({
    required BigInt anaparaKurus,
    required double aylikOranYuzde,
    required int gunSayisi,
    int ayGunSayisi = 30,
  }) {
    if (anaparaKurus <= BigInt.zero || aylikOranYuzde <= 0 || gunSayisi <= 0) {
      return BigInt.zero;
    }
    final oranBps = BigInt.from((aylikOranYuzde * 100).round());
    final pay = anaparaKurus * oranBps * BigInt.from(gunSayisi);
    final payda = BigInt.from(10000) * BigInt.from(ayGunSayisi);
    return divRoundHalfUp(pay, payda);
  }

  /// Largest Remainder (En Büyük Kalan) yöntemiyle kuruş dağıtımı yapar.
  ///
  /// Garanti: `sum(sonuc) == toplamTutarKurus`.
  /// Eşitlik durumunda daha küçük indeks (kararlı sıra) önceliklidir.
  static List<int> largestRemainderDagit({
    required int toplamTutarKurus,
    required List<double> agirliklar,
  }) {
    if (toplamTutarKurus < 0) {
      throw ArgumentError.value(
        toplamTutarKurus,
        'toplamTutarKurus',
        'Negatif olamaz.',
      );
    }
    if (agirliklar.isEmpty) {
      throw ArgumentError.value(agirliklar, 'agirliklar', 'Boş olamaz.');
    }

    // Double hassasiyet sapmalarını azaltmak için ağırlıkları BigInt ölçeğine (1e6) çevir.
    const scale = 1000000;
    final scaledWeights = <BigInt>[];
    var totalWeight = BigInt.zero;
    for (final w in agirliklar) {
      if (w < 0) {
        throw ArgumentError.value(w, 'agirliklar', 'Negatif ağırlık olamaz.');
      }
      final scaled = BigInt.from((w * scale).round());
      scaledWeights.add(scaled);
      totalWeight += scaled;
    }

    if (totalWeight <= BigInt.zero) {
      throw ArgumentError.value(
        agirliklar,
        'agirliklar',
        'Toplam ağırlık pozitif olmalıdır.',
      );
    }

    final totalBig = BigInt.from(toplamTutarKurus);
    final baseShares = List<int>.filled(agirliklar.length, 0);
    final remainders = <({int index, BigInt remainder})>[];
    var distributed = 0;

    for (var i = 0; i < scaledWeights.length; i++) {
      final numerator = totalBig * scaledWeights[i];
      final floorShare = (numerator ~/ totalWeight).toInt();
      final rem = numerator % totalWeight;
      baseShares[i] = floorShare;
      distributed += floorShare;
      remainders.add((index: i, remainder: rem));
    }

    final leftover = toplamTutarKurus - distributed;
    remainders.sort((a, b) {
      final cmp = b.remainder.compareTo(a.remainder);
      return cmp != 0 ? cmp : a.index.compareTo(b.index);
    });

    for (var i = 0; i < leftover; i++) {
      baseShares[remainders[i].index] += 1;
    }

    return baseShares;
  }

  /// Eşit dağıtım kısayolu (`Largest Remainder`).
  static List<int> esitDagit({
    required int toplamTutarKurus,
    required int adet,
  }) {
    if (adet <= 0) {
      throw ArgumentError.value(adet, 'adet', 'Pozitif olmalıdır.');
    }
    return largestRemainderDagit(
      toplamTutarKurus: toplamTutarKurus,
      agirliklar: List<double>.filled(adet, 1.0),
    );
  }
}
