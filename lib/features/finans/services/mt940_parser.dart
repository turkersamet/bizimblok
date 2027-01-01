import 'dart:convert';

/// MT940 (SWIFT) ekstresinden ayrıştırılan tekil banka hareketi.
class Mt940Hareket {
  const Mt940Hareket({
    required this.tarih,
    required this.yon,
    required this.tutarKurus,
    required this.aciklama,
    required this.imza,
  });

  final String tarih; // YYYY-MM-DD
  final String yon; // 'C' (giren) veya 'D' (çıkan)
  final int tutarKurus;
  final String aciklama;
  final String imza; // mükerrer kontrolü için SHA-256 kısa imza
}

/// Standart Türk bankası SWIFT MT940 (`:61:` ve `:86:`) ayrıştırıcısı.
class Mt940Parser {
  const Mt940Parser._();

  static final RegExp _line61 = RegExp(
    r'^:61:(\d{6})(?:\d{4})?(C|D)([0-9]+[,.][0-9]{1,2})',
  );

  static List<Mt940Hareket> parse(String raw) {
    final lines = const LineSplitter().convert(raw);
    final result = <Mt940Hareket>[];
    String? pendingDate;
    String? pendingYon;
    int? pendingKurus;
    final descBuf = StringBuffer();

    void flush() {
      if (pendingDate == null || pendingYon == null || pendingKurus == null) {
        return;
      }
      final aciklama = descBuf.toString().trim();
      final sigInput = '$pendingDate|$pendingYon|$pendingKurus|$aciklama';
      final imza = _fnv64Hex(sigInput);
      result.add(
        Mt940Hareket(
          tarih: pendingDate!,
          yon: pendingYon!,
          tutarKurus: pendingKurus!,
          aciklama: aciklama,
          imza: imza,
        ),
      );
      pendingDate = null;
      pendingYon = null;
      pendingKurus = null;
      descBuf.clear();
    }

    for (final line in lines) {
      final t = line.trim();
      if (t.startsWith(':61:')) {
        flush();
        final m = _line61.firstMatch(t);
        if (m == null) continue;
        final yyMMdd = m.group(1)!;
        final year = 2000 + int.parse(yyMMdd.substring(0, 2));
        final month = yyMMdd.substring(2, 4);
        final day = yyMMdd.substring(4, 6);
        pendingDate = '$year-$month-$day';
        pendingYon = m.group(2)!;
        final amountStr = m.group(3)!.replaceAll(',', '.');
        final parts = amountStr.split('.');
        final lira = int.tryParse(parts[0]) ?? 0;
        final kurusStr = parts.length > 1
            ? parts[1].padRight(2, '0').substring(0, 2)
            : '00';
        pendingKurus = (lira * 100) + (int.tryParse(kurusStr) ?? 0);
      } else if (t.startsWith(':86:')) {
        descBuf.write(t.substring(4).trim());
      } else if (pendingDate != null && !t.startsWith(':') && t.isNotEmpty) {
        if (descBuf.isNotEmpty) descBuf.write(' ');
        descBuf.write(t);
      }
    }
    flush();
    return result;
  }

  static String _fnv64Hex(String input) {
    var hash = BigInt.parse('cbf29ce484222325', radix: 16);
    final prime = BigInt.parse('100000001b3', radix: 16);
    final mask = (BigInt.one << 64) - BigInt.one;
    for (final byte in utf8.encode(input)) {
      hash ^= BigInt.from(byte);
      hash = (hash * prime) & mask;
    }
    return hash.toRadixString(16).padLeft(16, '0');
  }
}
