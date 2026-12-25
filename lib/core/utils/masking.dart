/// UI/Log tarafında PII maskeleme yardımcıları (`docs/07-ops-testing-release.md`).
/// Not: Sunucu tarafı `denetim_kayitlari` maskelemesi PostgreSQL `mask_sensitive_fields`
/// fonksiyonuyla yapılır; bu yardımcılar istemci görüntüleme/log içindir.
abstract final class PiiMasker {
  static String maskTckn(String _) => '***********';

  static String maskIban(String raw) {
    final cleaned = raw.replaceAll(RegExp(r'\s+'), '').toUpperCase();
    if (cleaned.length < 8) return '****';
    final prefix = cleaned.substring(0, 4);
    final suffix = cleaned.substring(cleaned.length - 4);
    return '$prefix **** **** **** $suffix';
  }

  static String maskTelefon(String raw) {
    final digits = raw.replaceAll(RegExp(r'\D'), '');
    if (digits.length < 4) return '****';
    final last2 = digits.substring(digits.length - 2);
    return '05** *** ** $last2';
  }

  static String maskEposta(String raw) {
    final trimmed = raw.trim();
    final atIndex = trimmed.indexOf('@');
    if (atIndex <= 0 || atIndex == trimmed.length - 1) return '***@***.***';
    final local = trimmed.substring(0, atIndex);
    final domain = trimmed.substring(atIndex + 1);
    final dotIndex = domain.lastIndexOf('.');
    if (dotIndex <= 0) return '${local[0]}***@***';
    final tld = domain.substring(dotIndex + 1);
    return '${local[0]}***@${domain[0]}***.$tld';
  }
}
