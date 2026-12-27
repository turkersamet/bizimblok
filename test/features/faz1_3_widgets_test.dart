import 'package:bizim_blok/core/theme/app_theme.dart';
import 'package:bizim_blok/features/kisiler/widgets/kisi_karti.dart';
import 'package:bizim_blok/features/yapi/models/yapi_models.dart';
import 'package:bizim_blok/features/yapi/widgets/bolum_karti.dart';
import 'package:bizim_blok/features/yapi/widgets/yapi_karti.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> pumpCard(WidgetTester tester, Widget child) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(390, 844),
            textScaler: TextScaler.linear(2.0),
          ),
          child: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: child,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'YapiKarti renders badges and balances with no overflow at 2.0x',
    (tester) async {
      await pumpCard(
        tester,
        YapiKarti(
          yapi: const Yapi(
            id: 'y1',
            ad: 'Çınar Sitesi Çok Uzun Bir Yapı Adı Örneği',
            tip: YapiTipi.toplu,
            tur: YapiTuru.site,
            blokSayisi: 4,
            toplamBolumSayisi: 64,
            iletisimKisiAdi: 'Ali Yılmaz',
            gecikmisAlacakKurus: 125050,
            gecikmisBorcKurus: 45000,
            acikTalepSayisi: 3,
            gorevliSayisi: 2,
            aktifDavaSayisi: 1,
          ),
          nowUtc: DateTime.utc(2026, 12, 26),
        ),
      );
      expect(find.text('Proje Eksik'), findsOneWidget);
      expect(find.text('Alacak: 1.250,50 ₺'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('BolumKarti renders overdue amount and tip chip at 2.0x', (
    tester,
  ) async {
    await pumpCard(
      tester,
      BolumKarti(
        bolum: Bolum(
          id: 'b1',
          yapiId: 'y1',
          bolumNumarasi: 12,
          kapiNumarasi: '12A',
          arsaPayi: 100,
          iletisimKisiAdi: 'Ayşe Demir',
          dolulukDurumu: DolulukDurumu.bos,
          gecikmisBakiyeKurus: 250000,
          enEskiGecikmisSonOdeme: DateTime.utc(2026, 12, 16),
          acikTalepSayisi: 1,
        ),
        nowUtc: DateTime.utc(2026, 12, 26),
      ),
    );
    expect(find.text('Boş Bölüm'), findsOneWidget);
    expect(find.text('Daire'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'KisiKarti renders initials, masked icon, and role chips at 2.0x',
    (tester) async {
      await pumpCard(
        tester,
        const KisiKarti(
          kisi: KisiOzet(
            id: 'k1',
            adi: 'Mehmet Kaya',
            birincilIletisim: '05** *** ** 67',
            roller: <String>['Malik', 'Denetçi'],
            maskeliMi: true,
          ),
        ),
      );
      expect(find.text('MK'), findsOneWidget);
      expect(find.byIcon(Icons.visibility_off_outlined), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
