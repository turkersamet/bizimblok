/// Türkçe arama ve plaka normalizasyon yardımcıları.
/// Paylaşılan test vektörü: `docs/README.md` (Dart / TS / PostgreSQL uyumlu).
String turkceKucukHarf(String input) {
  final buffer = StringBuffer();
  for (final rune in input.runes) {
    final ch = String.fromCharCode(rune);
    switch (ch) {
      case 'İ':
        buffer.write('i');
      case 'I':
        buffer.write('ı');
      case 'Ş':
        buffer.write('ş');
      case 'Ğ':
        buffer.write('ğ');
      case 'Ü':
        buffer.write('ü');
      case 'Ö':
        buffer.write('ö');
      case 'Ç':
        buffer.write('ç');
      default:
        buffer.write(ch.toLowerCase());
    }
  }
  return buffer.toString();
}

/// Türkçe arama anahtarı üretici:
/// 1) `tr_TR` lowercase
/// 2) Karakter katlama (`ı→i, ş→s, ğ→g, ü→u, ö→o, ç→c`)
/// 3) Noktalama temizleme
/// 4) En az `2` karakterli token'lar (sıra korunur, mükerrer elenir).
List<String> turkceAraNormalize(String input) {
  final lower = turkceKucukHarf(input);
  final folded = lower
      .replaceAll('ı', 'i')
      .replaceAll('ş', 's')
      .replaceAll('ğ', 'g')
      .replaceAll('ü', 'u')
      .replaceAll('ö', 'o')
      .replaceAll('ç', 'c');

  final cleaned = folded.replaceAll(RegExp(r'[^a-z0-9]+'), ' ').trim();
  if (cleaned.isEmpty) return const <String>[];

  final seen = <String>{};
  final tokens = <String>[];
  for (final token in cleaned.split(RegExp(r'\s+'))) {
    if (token.length >= 2 && seen.add(token)) {
      tokens.add(token);
    }
  }
  return tokens;
}

/// Plaka normalizasyonu: trim → ASCII büyük harf → boşluk/tire temizleme.
/// Örnek: `'34 abc-123 '` → `'34ABC123'`.
String plakaNormalize(String input) {
  return input.trim().toUpperCase().replaceAll(RegExp(r'[\s\-]+'), '');
}
