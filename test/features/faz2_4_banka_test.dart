import 'package:bizim_blok/core/theme/app_theme.dart';
import 'package:bizim_blok/features/finans/screens/banka_eslestirme_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'BankaHareketKarti renders actions cleanly at 390x844 and 2.0x textScale',
    (tester) async {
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
                child: BankaHareketKarti(
                  hareket: const <String, dynamic>{
                    'id': 'bh-1',
                    'aciklama': 'Daire 5 Aidat Havale',
                    'islem_tarihi': '2026-12-26',
                    'tutar_kurus': 150000,
                    'durum': 'beklemede',
                  },
                  onEslestir: () {},
                  onYokSay: () {},
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Beklemede'), findsOneWidget);
      expect(find.text('Eşleştir'), findsOneWidget);
      expect(find.text('Yok Say'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
