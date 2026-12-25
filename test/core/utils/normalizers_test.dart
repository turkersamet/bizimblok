import 'package:bizim_blok/core/utils/normalizers.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('turkceAraNormalize (shared vector from docs/README.md)', () {
    test('matches all canonical shared test vectors exactly', () {
      expect(turkceAraNormalize('Şişli Işık Ğ-Blok'), <String>[
        'sisli',
        'isik',
        'blok',
      ]);
      expect(turkceAraNormalize('Çankaya Çağdaş Öğretmen Apt. No:12'), <String>[
        'cankaya',
        'cagdas',
        'ogretmen',
        'apt',
        'no',
        '12',
      ]);
      expect(turkceAraNormalize('Üsküdar Ömerli Şubesi'), <String>[
        'uskudar',
        'omerli',
        'subesi',
      ]);
      expect(turkceAraNormalize('ISPARTA-Iğdır'), <String>['isparta', 'igdir']);
      expect(turkceAraNormalize('A.B.C.'), isEmpty);
    });
  });

  group('plakaNormalize', () {
    test('trims, uppercases, removes spaces and hyphens', () {
      expect(plakaNormalize('34 ABC 123'), '34ABC123');
      expect(plakaNormalize(' 06-xyz 45 '), '06XYZ45');
    });
  });
}
