import 'package:flutter/material.dart';

import '../../../core/theme/app_tokens.dart';

/// `/yasal` ve `/yasal/:sayfa` — KVKK, Kullanım Koşulları ve Mesafeli Satış metinleri.
class YasalMetinPage extends StatelessWidget {
  const YasalMetinPage({super.key, this.sayfa});

  final String? sayfa;

  @override
  Widget build(BuildContext context) {
    final (baslik, icerik) = switch (sayfa) {
      'kullanim-kosullari' => (
        'Kullanım Koşulları',
        'Bizim Blok apartman ve site yönetim uygulaması Kat Mülkiyeti Kanunu (KMK) '
            'çerçevesinde mali ve operasyonel takip amacıyla sunulur. Finansal '
            'kayıtlar ters kayıt ilkesiyle korunur.',
      ),
      'mesafeli-satis' => (
        'Mesafeli Satış Bilgilendirmesi',
        'Çevrimiçi ödeme modülü yalnızca lisanslı 6493 ödeme kuruluşları üzerinden '
            'canlıya alındığında geçerlidir. Test/simülasyon modunda gerçek kart çekimi '
            'yapılmaz.',
      ),
      _ => (
        'KVKK Aydınlatma Metni',
        '6698 sayılı Kişisel Verilerin Korunması Kanunu kapsamında ad, iletişim ve '
            'mülkiyet/kiralama verileriniz yalnızca site/apartman yönetimi amacıyla '
            'işlenir. Veri dışa aktarma ve silme taleplerinizi Profil → KVKK '
            'ekranından iletebilirsiniz.',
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
