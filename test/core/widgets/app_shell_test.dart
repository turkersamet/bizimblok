import 'package:bizim_blok/core/screens/status_pages.dart';
import 'package:bizim_blok/core/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> pumpAtSize(
    WidgetTester tester,
    Size size, {
    double textScale = 1.0,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: MediaQuery(
          data: MediaQueryData(
            size: size,
            textScaler: TextScaler.linear(textScale),
          ),
          child: const FoundationShellPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'renders compact left NavigationRail (<600 px) with no overflow',
    (tester) async {
      await pumpAtSize(tester, const Size(390, 844), textScale: 2.0);
      final rail = tester.widget<NavigationRail>(find.byType(NavigationRail));
      expect(rail.labelType, NavigationRailLabelType.none);
      expect(rail.minWidth, 52);
      expect(find.byType(NavigationBar), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('renders labeled tablet NavigationRail (600-1024 px)', (
    tester,
  ) async {
    await pumpAtSize(tester, const Size(800, 1024));
    final rail = tester.widget<NavigationRail>(find.byType(NavigationRail));
    expect(rail.labelType, NavigationRailLabelType.all);
    expect(find.byType(NavigationBar), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('renders wide desktop collapsible sidebar (>1024 px)', (
    tester,
  ) async {
    await pumpAtSize(tester, const Size(1280, 800));
    expect(find.byType(NavigationBar), findsNothing);
    expect(find.byType(NavigationRail), findsNothing);
    expect(find.byIcon(Icons.menu), findsOneWidget);

    await tester.tap(find.byIcon(Icons.menu));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.menu_open), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('state views tab renders cleanly at textScale 2.0', (
    tester,
  ) async {
    await pumpAtSize(tester, const Size(390, 844), textScale: 2.0);
    await tester.tap(find.byIcon(Icons.layers_outlined));
    await tester.pumpAndSettle();
    expect(find.text('Yeniden Dene'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
