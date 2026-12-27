import 'package:bizim_blok/core/theme/app_theme.dart';
import 'package:bizim_blok/features/finans/models/finans_models.dart';
import 'package:bizim_blok/features/finans/widgets/finans_kartlari.dart';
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

  testWidgets('CuzdanKarti renders balance with no overflow at 2.0x', (
    tester,
  ) async {
    await pumpCard(
      tester,
      const CuzdanKarti(
        cuzdan: Cuzdan(
          id: 'c1',
          yapiId: 'y1',
          gorunenAd: 'Ana Banka Hesabı',
          tip: 'banka',
          guncelBakiyeKurus: 125050,
        ),
      ),
    );
    expect(find.text('1.250,50 ₺'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('TahakkukKarti renders Düzelt / Geri Al cleanly at 2.0x', (
    tester,
  ) async {
    await pumpCard(
      tester,
      TahakkukKarti(
        tahakkuk: Tahakkuk(
          id: 't1',
          yapiId: 'y1',
          kaynakId: 'k1',
          kaynakAdi: 'BEDAŞ Elektrik',
          hedefId: 'y1',
          hedefAdi: 'Çınar Apt.',
          tutarKurus: 250000,
          guncelAnaparaKurus: 250000,
          guncelBakiyeKurus: 250000,
          kategori: 'Elektrik',
          kategoriKodu: 'elektrik',
          aciklama: 'Aralık 2026 Ortak Alan Faturası',
          zamani: DateTime.utc(2026, 12, 26),
        ),
        onTersKayit: () {},
      ),
    );
    expect(find.text('Düzelt / Geri Al'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('TahsilatKarti renders wallet flow with no overflow at 2.0x', (
    tester,
  ) async {
    await pumpCard(
      tester,
      TahsilatKarti(
        tahsilat: Tahsilat(
          id: 'ts1',
          yapiId: 'y1',
          tahakkukId: 't1',
          kaynakCuzdanAdi: 'Ana Banka',
          hedefCuzdanAdi: 'Genel',
          tutarKurus: 100000,
          anaparadanDusenKurus: 100000,
          yontem: 'bankaHavale',
          aciklama: 'Fatura Ödemesi',
          zamani: DateTime.utc(2026, 12, 26, 10, 30),
        ),
      ),
    );
    expect(find.text('1.000,00 ₺'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
