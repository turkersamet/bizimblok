/// Sayaç okuma CSV satır modeli (`bolumNo`, `oncekiEndeks`, `yeniEndeks`).
class SayacOkumaSatiri {
  const SayacOkumaSatiri({
    required this.bolumNo,
    required this.oncekiEndeks,
    required this.yeniEndeks,
  });

  final String bolumNo;
  final double oncekiEndeks;
  final double yeniEndeks;

  double get tuketim => yeniEndeks - oncekiEndeks;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'bolumNo': bolumNo,
    'oncekiEndeks': oncekiEndeks,
    'yeniEndeks': yeniEndeks,
  };
}

/// Faz 4.1 — CSV sayaç okuma ayrıştırıcı ve doğrulayıcı.
/// Desteklenen biçim: `bolumNo;oncekiEndeks;yeniEndeks` veya `,` ayırıcı.
/// İlk satır başlık ise otomatik atlanır.
class SayacCsvParser {
  SayacCsvParser._();

  static String _stripFormulaPrefix(String value) {
    final v = value.trim();
    if (v.isEmpty) return v;
    if (v.startsWith('=') ||
        v.startsWith('+') ||
        v.startsWith('-') ||
        v.startsWith('@')) {
      return v.substring(1).trim();
    }
    return v;
  }

  static List<SayacOkumaSatiri> parse(String rawCsv) {
    final lines = rawCsv
        .split(RegExp(r'\r?\n'))
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    if (lines.isEmpty) {
      throw const FormatException('CSV içeriği boş.');
    }

    final result = <SayacOkumaSatiri>[];
    for (var i = 0; i < lines.length; i++) {
      final sep = lines[i].contains(';') ? ';' : ',';
      final cols = lines[i].split(sep).map(_stripFormulaPrefix).toList();
      if (cols.length < 3) {
        if (i == 0) continue;
        throw FormatException('Satır ${i + 1}: en az 3 sütun bekleniyor.');
      }
      final onceki = double.tryParse(cols[1].replaceAll(',', '.'));
      final yeni = double.tryParse(cols[2].replaceAll(',', '.'));
      if (onceki == null || yeni == null) {
        // Başlık satırını atla
        if (i == 0) continue;
        throw FormatException('Satır ${i + 1}: sayısal endeks geçersiz.');
      }
      if (cols[0].isEmpty) {
        throw FormatException('Satır ${i + 1}: bölüm numarası boş olamaz.');
      }
      if (onceki < 0 || yeni < onceki) {
        throw FormatException(
          'Satır ${i + 1}: yeni endeks önceki endeksten küçük olamaz.',
        );
      }
      result.add(
        SayacOkumaSatiri(
          bolumNo: cols[0],
          oncekiEndeks: onceki,
          yeniEndeks: yeni,
        ),
      );
    }

    if (result.isEmpty) {
      throw const FormatException('Geçerli sayaç okuma satırı bulunamadı.');
    }
    return result;
  }
}
