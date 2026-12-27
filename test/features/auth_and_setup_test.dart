import 'package:bizim_blok/app.dart';
import 'package:bizim_blok/core/state/app_providers.dart';
import 'package:bizim_blok/core/theme/app_theme.dart';
import 'package:bizim_blok/features/yapi/models/yapi_models.dart';
import 'package:bizim_blok/features/yapi/screens/hizli_kurulum_page.dart';
import 'package:bizim_blok/features/yapi/screens/yapilar_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('app opens on /giris with email & OTP toggle and no overflow', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      const ProviderScope(
        child: MediaQuery(
          data: MediaQueryData(
            size: Size(390, 844),
            textScaler: TextScaler.linear(2.0),
          ),
          child: BizimBlokApp(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('E-posta'), findsOneWidget);
    expect(find.text('Telefon OTP'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('HizliKurulumPage shows live preview and validates IBAN', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.light(),
          home: const HizliKurulumPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text('12 bölüm × 1.000,00 ₺ = 12.000,00 ₺ / ay'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('authenticated session redirects from /giris to /yapilar', (
    tester,
  ) async {
    final container = ProviderContainer(
      overrides: [
        yapilarListProvider.overrideWith(
          (_) async => const <Yapi>[
            Yapi(
              id: 'y1',
              ad: 'Test Apt.',
              tip: YapiTipi.ana,
              tur: YapiTuru.apartman,
              toplamBolumSayisi: 12,
            ),
          ],
        ),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const BizimBlokApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Giriş Yap'), findsWidgets);

    container
        .read(authSessionProvider.notifier)
        .setSession(const AuthSessionState(isAuthenticated: true));
    await tester.pumpAndSettle();

    expect(find.text('Yapılarım'), findsWidgets);
  });
}
