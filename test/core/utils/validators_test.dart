import 'package:bizim_blok/core/utils/masking.dart';
import 'package:bizim_blok/core/utils/validators.dart';
import 'package:bizim_blok/core/utils/whatsapp_helper.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AppValidators.isValidTckn', () {
    test('accepts valid TCKN and rejects invalid ones', () {
      expect(AppValidators.isValidTckn('10000000146'), isTrue);
      expect(AppValidators.isValidTckn('00000000146'), isFalse);
      expect(AppValidators.isValidTckn('10000000147'), isFalse);
      expect(AppValidators.isValidTckn('1234567890'), isFalse);
    });
  });

  group('AppValidators.isValidVergiNo', () {
    test('validates 10-digit Turkish VKN checksum', () {
      expect(AppValidators.isValidVergiNo('1234567890'), isTrue);
      expect(AppValidators.isValidVergiNo('1234567891'), isFalse);
      expect(AppValidators.isValidVergiNo('12345'), isFalse);
    });
  });

  group('AppValidators.isValidIban', () {
    test('validates TR IBAN using MOD-97', () {
      expect(
        AppValidators.isValidIban('TR33 0006 1005 1978 6457 8413 26'),
        isTrue,
      );
      expect(
        AppValidators.isValidIban('TR34 0006 1005 1978 6457 8413 26'),
        isFalse,
      );
      expect(AppValidators.isValidIban('DE89 3704 0044 0532 0130 00'), isFalse);
    });
  });

  group('AppValidators contact and amount rules', () {
    test('validates E.164 TR phone, email, and TL amount', () {
      expect(AppValidators.isValidTelefonTR('+905321234567'), isTrue);
      expect(AppValidators.isValidTelefonTR('05321234567'), isFalse);
      expect(AppValidators.isValidEmail('ali@ornek.com'), isTrue);
      expect(AppValidators.isValidEmail('hatali@'), isFalse);
      expect(AppValidators.isValidTutarTL('1.250,50'), isTrue);
      expect(AppValidators.isValidTutarTL('0,00'), isFalse);
    });
  });

  group('PiiMasker & WhatsAppReminderHelper', () {
    test('masks PII properly and omits PII from WhatsApp reminder', () {
      expect(PiiMasker.maskTckn('10000000146'), '***********');
      expect(PiiMasker.maskTelefon('+905321234567'), '05** *** ** 67');
      expect(PiiMasker.maskEposta('ali@domain.com'), 'a***@d***.com');
      expect(
        PiiMasker.maskIban('TR330006100519786457841326'),
        'TR33 **** **** **** 1326',
      );

      final msg = WhatsAppReminderHelper.buildMessage(
        adBasHarf: 'A.Y.',
        yapiAdi: 'Çınar Apt.',
        bolumEtiketi: 'Daire 4',
        donem: 'Aralık 2026',
        tutarKurus: 125050,
        sonOdeme: DateTime.utc(2026, 12, 31),
        kisaLink: 'https://bzm.app/o/123',
      );
      expect(msg, contains('1.250,50 ₺'));
      expect(msg, contains('31.12.2026'));
      expect(WhatsAppReminderHelper.buildShareUri(msg).host, 'wa.me');
    });
  });
}
