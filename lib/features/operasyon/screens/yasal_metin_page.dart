import 'package:flutter/material.dart';

import '../../../core/theme/app_tokens.dart';

/// `/yasal` ve `/yasal/:sayfa` — KVKK, Gizlilik Politikası, Kullanım Koşulları
/// ve Mesafeli Satış metinleri.
class YasalMetinPage extends StatelessWidget {
  const YasalMetinPage({super.key, this.sayfa});

  final String? sayfa;

  @override
  Widget build(BuildContext context) {
    final (baslik, icerik) = switch (sayfa) {
      'kullanim-kosullari' => (
        'Kullanım Koşulları (v1.0)',
        'Bizim Blok apartman ve site yönetim uygulaması, Kat Mülkiyeti Kanunu '
            '(KMK) çerçevesinde mali, hukuki ve operasyonel takip amacıyla '
            'sunulur.\n\n'
            '• Finansal kayıtlar kalıcı olarak silinmez; düzeltmeler ters kayıt '
            've denetim izi ile korunur.\n'
            '• Yalnızca yöneticiler kendi kendine kayıt olabilir; malik, kiracı, '
            'sakin, personel ve diğer roller yönetici davetiyle katılır.\n'
            '• Tüm hesaplamalar ve tarih aralıkları Türkiye saatine '
            '(Europe/Istanbul) göre yürütülür.',
      ),
      'gizlilik' => (
        'Gizlilik Politikası (v1.0)',
        'Kişisel ve mali verileriniz en az yetki ilkesiyle korunur.\n\n'
            '• Harici yönetilen blokların sakin ve defter verileri üst site '
            'yönetimine kesinlikle açılmaz.\n'
            '• Dekont ve resmi belgeler kısa süreli imzalı bağlantılarla '
            'erişime açılır; doğrudan genel erişime kapalıdır.\n'
            '• Hassas alanlar (TCKN, telefon, IBAN) yetkisiz görünümlerde ve '
            'denetim kayıtlarında maskelenir.',
      ),
      'mesafeli-satis' => (
        'Mesafeli Satış Bilgilendirmesi',
        'Çevrimiçi ödeme modülü yalnızca lisanslı 6493 ödeme kuruluşları üzerinden '
            'canlıya alındığında geçerlidir. Test/simülasyon modunda gerçek kart '
            'çekimi yapılmaz.',
      ),
      _ => (
        'KVKK Aydınlatma Metni (v1.0)',
        '6698 sayılı Kişisel Verilerin Korunması Kanunu kapsamında ad, iletişim '
            've mülkiyet/kiralama verileriniz yalnızca apartman ve site yönetimi '
            'amacıyla işlenir.\n\n'
            '• Zorunlu KVKK ve kullanım koşulları onayı hizmetin sunulması için '
            'gereklidir.\n'
            '• Ticari ileti/pazarlama rızası tamamen isteğe bağlıdır; onay '
            'verilmemesi uygulamanın kullanımını kısıtlamaz.\n'
            '• Veri dışa aktarma ve hesap silme taleplerinizi Profil → KVKK '
            'ekranından doğrudan iletebilirsiniz.',
      ),
    };

    final pad = AppSpacing.screenPadding(MediaQuery.sizeOf(context).width);

    return Scaffold(
      appBar: AppBar(title: Text(baslik)),
      body: SafeArea(
        child: ListView(
          padding: EdgeInsets.all(pad),
          children: [
            Card(
              child: Padding(
                padding: AppSpacing.cardPadding,
                child: Text(icerik),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
