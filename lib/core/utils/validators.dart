import 'formatters.dart';

/// Türkiye standartlarına uygun form ve kimlik doğrulayıcıları.
abstract final class AppValidators {
  /// T.C. Kimlik No doğrulaması (`11` hane + resmi algoritma).
  static bool isValidTckn(String raw) {
    final tckn = raw.trim();
    if (!RegExp(r'^\d{11}$').hasMatch(tckn)) return false;
    if (tckn.startsWith('0')) return false;

    final d = tckn.split('').map(int.parse).toList(growable: false);
    final oddSum = d[0] + d[2] + d[4] + d[6] + d[8];
    final evenSum = d[1] + d[3] + d[5] + d[7];

    final digit10 = ((oddSum * 7) - evenSum) % 10;
    final normalizedDigit10 = digit10 < 0 ? digit10 + 10 : digit10;
    if (d[9] != normalizedDigit10) return false;

    final sumFirst10 = d.take(10).fold<int>(0, (acc, v) => acc + v);
    if (d[10] != sumFirst10 % 10) return false;

    return true;
  }

  /// Vergi Kimlik Numarası doğrulaması (`10` hane + GİB doğrulama algoritması).
  static bool isValidVergiNo(String raw) {
    final vkn = raw.trim();
    if (!RegExp(r'^\d{10}$').hasMatch(vkn)) return false;

    final digits = vkn.split('').map(int.parse).toList(growable: false);
    var sum = 0;
    for (var i = 0; i < 9; i++) {
      final tmp = (digits[i] + (9 - i)) % 10;
      if (tmp == 9) {
        sum += 9;
      } else {
        final pow2 = 1 << (9 - i); // 2^(9-i)
        sum += (tmp * pow2) % 9;
      }
    }
    final check = (10 - (sum % 10)) % 10;
    return digits[9] == check;
  }

  /// IBAN metnini boşluksuz büyük harfe normalize eder.
  static String normalizeIban(String raw) =>
      raw.replaceAll(RegExp(r'\s+'), '').toUpperCase();

  /// Türk IBAN doğrulaması (`TR` + `24` rakam + ISO 13616 `MOD-97 == 1`).
  static bool isValidIban(String raw) {
    final iban = normalizeIban(raw);
    if (!RegExp(r'^TR\d{24}$').hasMatch(iban)) return false;

    final rearranged = '${iban.substring(4)}${iban.substring(0, 4)}';
    final numericBuffer = StringBuffer();
    for (final code in rearranged.codeUnits) {
      if (code >= 65 && code <= 90) {
        // A=10 .. Z=35
        numericBuffer.write(code - 55);
      } else {
        numericBuffer.writeCharCode(code);
      }
    }

    // Parçalı MOD-97 hesabı (büyük tamsayı taşması olmadan)
    var remainder = 0;
    final digits = numericBuffer.toString();
    for (var i = 0; i < digits.length; i++) {
      remainder = (remainder * 10 + (digits.codeUnitAt(i) - 48)) % 97;
    }
    return remainder == 1;
  }

  /// Türkiye cep/sabit telefon numarasını `+905xxxxxxxxx` E.164 biçimine doğrular.
  static bool isValidTelefonTR(String raw) {
    final digits = raw.replaceAll(RegExp(r'[\s\(\)\-]'), '');
    return RegExp(r'^\+90[2-5]\d{9}$').hasMatch(digits);
  }

  /// Temel RFC uyumlu e-posta doğrulaması.
  static bool isValidEmail(String raw) {
    final email = raw.trim();
    if (email.isEmpty || email.length > 254) return false;
    return RegExp(
      r'^[A-Za-z0-9._%+\-]+@[A-Za-z0-9.\-]+\.[A-Za-z]{2,}$',
    ).hasMatch(email);
  }

  /// Tutar doğrulaması (`> 0`, en fazla 2 ondalık kuruş).
  static bool isValidTutarTL(String raw) {
    final kurus = parseTLToKurus(raw);
    return kurus != null && kurus > 0;
  }
}
