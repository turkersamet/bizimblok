import 'dart:typed_data';

import 'package:bizim_blok/core/theme/app_theme.dart';
import 'package:bizim_blok/features/odeme/models/odeme_bildirimi.dart';
import 'package:bizim_blok/features/odeme/screens/sakin_bakiye_page.dart';
import 'package:bizim_blok/features/odeme/services/dekont_service.dart';
import 'package:bizim_blok/features/odeme/widgets/odeme_bildirimi_karti.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> pumpAt2x(WidgetTester tester, Widget child) async {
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
    'OdemeBildirimiKarti renders badges and actions cleanly at 2.0x',
    (tester) async {
      await pumpAt2x(
        tester,
        OdemeBildirimiKarti(
          bildirim: OdemeBildirimi(
            id: 'ob-1',
            yapiId: 'y-1',
            gonderenAdi: 'Deneme Malik',
            tutarKurus: 150000,
            dekontPath: 'yapilar/y-1/dekontlar/a.pdf',
            durum: 'beklemede',
            islemTarihi: DateTime.utc(2026, 12, 26),
          ),
          onApprove: () {},
          onReject: () {},
          onViewDekont: () {},
        ),
      );
      expect(find.text('Beklemede'), findsOneWidget);
      expect(find.text('Dekontu Gör'), findsOneWidget);
      expect(find.text('Onayla'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  group('DekontValidator magic-byte checks', () {
    test('detects PDF, PNG, JPEG, and WEBP signatures', () {
      expect(
        DekontValidator.detectMimeType(
          Uint8List.fromList([0x25, 0x50, 0x44, 0x46, 0x2D]),
        ),
        ('application/pdf', '.pdf'),
      );
      expect(
        DekontValidator.detectMimeType(
          Uint8List.fromList([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A]),
        ),
        ('image/png', '.png'),
      );
      expect(
        DekontValidator.detectMimeType(
          Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0]),
        ),
        ('image/jpeg', '.jpg'),
      );
      expect(
        DekontValidator.detectMimeType(
          Uint8List.fromList([
            0x52,
            0x49,
            0x46,
            0x46,
            0x00,
            0x00,
            0x00,
            0x00,
            0x57,
            0x45,
            0x42,
            0x50,
          ]),
        ),
        ('image/webp', '.webp'),
      );
    });

    test('rejects empty, invalid magic-byte, and oversized files', () {
      expect(
        () => DekontValidator.validate(Uint8List(0)),
        throwsA(isA<DekontException>()),
      );
      expect(
        () => DekontValidator.validate(
          Uint8List.fromList([0x4D, 0x5A, 0x90, 0x00]),
        ),
        throwsA(isA<DekontException>()),
      );
      final oversized = Uint8List(DekontValidator.maxBoyutByte + 1);
      oversized.setRange(0, 4, [0x25, 0x50, 0x44, 0x46]);
      expect(
        () => DekontValidator.validate(oversized),
        throwsA(isA<DekontException>()),
      );
    });
  });

  testWidgets('SakinBakiyePage toggles detail cleanly at 2.0x', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: const MediaQuery(
          data: MediaQueryData(
            size: Size(390, 844),
            textScaler: TextScaler.linear(2.0),
          ),
          child: SakinBakiyePage(
            toplamKurus: 125050,
            anaparaKurus: 120000,
            faizKurus: 5050,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('1.250,50 ₺'), findsOneWidget);
    await tester.tap(find.text('Detayı Göster'));
    await tester.pumpAndSettle();
    expect(find.text('1.200,00 ₺'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
