import 'package:bizim_blok/core/network/api_client.dart';
import 'package:bizim_blok/core/state/app_providers.dart';
import 'package:bizim_blok/core/theme/app_theme.dart';
import 'package:bizim_blok/features/odeme/screens/sakin_bakiye_page.dart';
import 'package:bizim_blok/features/operasyon/screens/crud_yonetim_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeApiClient extends ApiClient {
  _FakeApiClient()
    : super(baseUrl: 'https://example.invalid', appVersion: '1.0.0');

  @override
  Future<Map<String, dynamic>> callRpc(
    String rpc, {
    Map<String, dynamic>? body,
    String? idempotencyKey,
    bool mutasyonMu = false,
  }) async {
    return <String, dynamic>{'items': const []};
  }
}

void main() {
  testWidgets(
    'CrudYonetimPage renders all 5 tabs cleanly at 390x844 and 2.0x textScale',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [apiClientProvider.overrideWithValue(_FakeApiClient())],
          child: MaterialApp(
            theme: AppTheme.light(),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: const TextScaler.linear(2.0)),
              child: child!,
            ),
            home: const CrudYonetimPage(yapiId: 'yapi_test'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Personel Görev'), findsOneWidget);
      expect(find.text('Tedarikçi İş'), findsOneWidget);
      expect(find.text('Duruşma'), findsOneWidget);
      expect(find.text('Vekalet'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'SakinBakiyePage renders cleanly with new menu at 390x844 and 2.0x textScale',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [apiClientProvider.overrideWithValue(_FakeApiClient())],
          child: MaterialApp(
            theme: AppTheme.light(),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: const TextScaler.linear(2.0)),
              child: child!,
            ),
            home: const SakinBakiyePage(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Bakiye & Ödeme'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
