import 'package:bizim_blok/core/theme/app_theme.dart';
import 'package:bizim_blok/features/operasyon/screens/davalar_page.dart';
import 'package:bizim_blok/features/operasyon/screens/faz4_ek_sayfalar.dart';
import 'package:bizim_blok/features/operasyon/screens/raporlar_page.dart';
import 'package:bizim_blok/features/sistem/screens/bildirim_kuyrugu_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _wrap(Widget child, {List<dynamic> overrides = const []}) {
  return ProviderScope(
    overrides: overrides.cast(),
    child: MaterialApp(
      theme: AppTheme.light(),
      home: MediaQuery(
        data: const MediaQueryData(
          size: Size(390, 844),
          textScaler: TextScaler.linear(2.0),
        ),
        child: child,
      ),
    ),
  );
}

void main() {
  void setPhoneSize(WidgetTester tester) {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
  }

  testWidgets('RaporlarPage renders async queue actions without overflow', (
    tester,
  ) async {
    setPhoneSize(tester);
    await tester.pumpWidget(
      _wrap(
        const RaporlarPage(yapiId: 'yp_1'),
        overrides: [
          raporGecmisiProvider('yp_1').overrideWith(
            (_) async => <Map<String, dynamic>>[
              <String, dynamic>{
                'id': 'rp_1',
                'rapor_tipi': 'kmkIsletmeDefteri',
                'durum': 'sirada',
                'olusturulma_tarihi': '2026-12-27T01:00:00Z',
              },
            ],
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Asenkron Kuyruğa Al (>500 satır)'), findsOneWidget);
    expect(find.text('Kuyruğu İşle'), findsOneWidget);
    expect(find.text('Sırada'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('BildirimKuyruguPage renders actions and opens IYS dialog', (
    tester,
  ) async {
    setPhoneSize(tester);
    await tester.pumpWidget(
      _wrap(
        const BildirimKuyruguPage(),
        overrides: [
          bildirimKuyruguProvider.overrideWith(
            (_) async => <Map<String, dynamic>>[
              <String, dynamic>{
                'id': 'bk_1',
                'baslik': 'Aidat Hatırlatma',
                'kanal': 'eposta',
                'durum': 'basarisiz',
                'hata_mesaji': 'Bounce',
                'planlanan_zaman': '2026-12-27T01:00:00Z',
              },
            ],
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Kuyruğu İşle'), findsOneWidget);
    expect(find.text('İYS / Sender ID'), findsOneWidget);
    expect(find.text('Bounce / Şikayet'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('İYS / Sender ID'));
    await tester.pumpAndSettle();
    expect(find.text('İYS & Gönderici Başlığı'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('DavalarPage renders reject, expenses, and PDF actions', (
    tester,
  ) async {
    setPhoneSize(tester);
    await tester.pumpWidget(
      _wrap(
        const DavalarPage(yapiId: 'yp_1'),
        overrides: [
          davalarProvider('yp_1').overrideWith(
            (_) async => <Map<String, dynamic>>[
              <String, dynamic>{
                'id': 'dv_1',
                'dosya_no': '2026/123 E.',
                'mahkeme_adi': 'İstanbul 1. İcra Dairesi',
                'durum': 'hazirlik',
                'onerilen_durum': 'icraTakibi',
                'bagli_tahakkuk_idleri': <String>['thk_1'],
              },
            ],
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Öneriyi Onayla'), findsOneWidget);
    expect(find.text('Öneriyi Reddet'), findsOneWidget);
    expect(find.text('Masraflar'), findsOneWidget);
    expect(find.text('İcra Emri PDF'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('SayacOkumaPage renders CSV distribute action and dialog', (
    tester,
  ) async {
    setPhoneSize(tester);
    await tester.pumpWidget(
      _wrap(
        const SayacOkumaPage(yapiId: 'yp_1'),
        overrides: [
          sayacDonemleriProvider('yp_1').overrideWith(
            (_) async => <Map<String, dynamic>>[
              <String, dynamic>{
                'id': 'syc_1',
                'donem_anahtari': '2026-12',
                'sayac_tipi': 'su',
                'toplam_tutar_kurus': 120000,
                'durum': 'taslak',
              },
            ],
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Taslak'), findsOneWidget);
    expect(find.text('CSV Dağıt'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('CSV Dağıt'));
    await tester.pumpAndSettle();
    expect(find.text('CSV Sayaç Okuma Dağıt'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
