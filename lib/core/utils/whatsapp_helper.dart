import 'date_utils.dart';
import 'formatters.dart';

/// Faz 1 WhatsApp hatırlatma paylaşım metni ve `wa.me` bağlantısı üreticisi.
/// TCKN, IBAN veya açık telefon numarası içermez (`docs/06-ui-screens-ux.md` §2).
abstract final class WhatsAppReminderHelper {
  static String buildMessage({
    required String adBasHarf,
    required String yapiAdi,
    required String bolumEtiketi,
    required String donem,
    required int tutarKurus,
    required DateTime sonOdeme,
    required String kisaLink,
  }) {
    final tutarTL = formatKurusTL(tutarKurus);
    final tarih = formatTarihTR(istanbulGunu(sonOdeme));
    return 'Sayın $adBasHarf, $yapiAdi $bolumEtiketi için $donem dönemine ait '
        '$tutarTL tutarındaki ödemenizin son günü $tarih\'dir. Detay: $kisaLink';
  }

  static Uri buildShareUri(String message) {
    return Uri.parse('https://wa.me/?text=${Uri.encodeComponent(message)}');
  }
}
