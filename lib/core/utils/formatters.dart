import 'date_utils.dart';

/// Kuruş cinsinden tamsayıyı `tr_TR` biçiminde biçimlendirir.
/// Örnek: `125050` → `'1.250,50 ₺'`, `-125050` → `'-1.250,50 ₺'`.
String formatKurusTL(int kurus, {bool includeSymbol = true}) {
  return formatKurusBigIntTL(BigInt.from(kurus), includeSymbol: includeSymbol);
}

/// Çok büyük parasal ara sonuçlar (`BigInt`) için `tr_TR` TL biçimlendirici.
String formatKurusBigIntTL(BigInt kurus, {bool includeSymbol = true}) {
  final isNegative = kurus.isNegative;
  final absKurus = isNegative ? -kurus : kurus;
  final hundred = BigInt.from(100);
  final lira = absKurus ~/ hundred;
  final kalanKurus = (absKurus % hundred).toInt().toString().padLeft(2, '0');

  final liraDigits = lira.toString();
  final buffer = StringBuffer();
  for (var i = 0; i < liraDigits.length; i++) {
    final posFromRight = liraDigits.length - i;
    if (i > 0 && posFromRight % 3 == 0) {
      buffer.write('.');
    }
    buffer.write(liraDigits[i]);
  }

  final sign = isNegative ? '-' : '';
  final suffix = includeSymbol ? ' ₺' : '';
  return '$sign${buffer.toString()},$kalanKurus$suffix';
}

/// Kullanıcı tarafından girilen TL metnini kuruş (`int`) değerine çevirir.
/// Geçersiz format, negatif veya 2 ondalık haneden fazla ise `null` döner.
int? parseTLToKurus(String input) {
  var cleaned = input.trim().replaceAll('₺', '').replaceAll('TL', '').trim();
  if (cleaned.isEmpty) return null;

  // Boşluk temizliği
  cleaned = cleaned.replaceAll(RegExp(r'\s+'), '');
  if (cleaned.startsWith('-')) return null;

  // Hem `.` hem `,` varsa Türk formatı (`1.250,50`) kabul edilir.
  if (cleaned.contains(',') && cleaned.contains('.')) {
    cleaned = cleaned.replaceAll('.', '').replaceAll(',', '.');
  } else if (cleaned.contains(',')) {
    cleaned = cleaned.replaceAll(',', '.');
  }

  if (!RegExp(r'^\d+(\.\d{1,2})?$').hasMatch(cleaned)) {
    return null;
  }

  final parts = cleaned.split('.');
  final lira = int.tryParse(parts[0]);
  if (lira == null) return null;
  final kurusPart = parts.length == 2 ? parts[1].padRight(2, '0') : '00';
  final kurus = int.tryParse(kurusPart);
  if (kurus == null) return null;

  final total = BigInt.from(lira) * BigInt.from(100) + BigInt.from(kurus);
  if (total > BigInt.from(9007199254740991)) {
    // JS Number.MAX_SAFE_INTEGER güvenliği (Dart Web uyumluluğu)
    return null;
  }
  return total.toInt();
}

/// Tarihi `GG.AA.YYYY` formatında (`Europe/Istanbul`) biçimlendirir.
String formatTarihTR(DateTime dateTime) {
  final g =
      dateTime.isUtc &&
          dateTime.hour == 0 &&
          dateTime.minute == 0 &&
          dateTime.second == 0 &&
          dateTime.millisecond == 0
      ? dateTime
      : istanbulGunu(dateTime);
  final gun = g.day.toString().padLeft(2, '0');
  final ay = g.month.toString().padLeft(2, '0');
  final yil = g.year.toString().padLeft(4, '0');
  return '$gun.$ay.$yil';
}

/// Tarih ve saati `GG.AA.YYYY SS:DD` formatında (`Europe/Istanbul`) biçimlendirir.
String formatTarihSaatTR(DateTime dateTime) {
  final s = istanbulSimdi(nowUtc: dateTime.toUtc());
  final gun = s.day.toString().padLeft(2, '0');
  final ay = s.month.toString().padLeft(2, '0');
  final yil = s.year.toString().padLeft(4, '0');
  final saat = s.hour.toString().padLeft(2, '0');
  final dakika = s.minute.toString().padLeft(2, '0');
  return '$gun.$ay.$yil $saat:$dakika';
}
