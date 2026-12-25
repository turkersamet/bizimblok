import 'package:flutter/material.dart';

/// 4 px tabanlı boşluk sistemi (`docs/06-ui-screens-ux.md` §1.5).
abstract final class AppSpacing {
  static const double xxs = 4;
  static const double xs = 8;
  static const double sm = 12;
  static const double md = 16;
  static const double lg = 20;
  static const double xl = 24;
  static const double xxl = 32;

  /// Ekran kenar boşluğu: mobilde 16 px, tablet/geniş ekranda 24 px.
  static double screenPadding(double width) => width < 600 ? md : xl;

  /// Kart iç boşluğu.
  static const EdgeInsets cardPadding = EdgeInsets.all(md);

  /// Minimum dokunma hedefi (WCAG / erişilebilirlik).
  static const double minTapTarget = 48;
}

/// Köşe yarıçapı standartları (`14 / 12 / 20 / 999 px`).
abstract final class AppRadius {
  static const double card = 14;
  static const double control = 12;
  static const double sheet = 20;
  static const double pill = 999;

  static const BorderRadius cardBorder = BorderRadius.all(
    Radius.circular(card),
  );
  static const BorderRadius controlBorder = BorderRadius.all(
    Radius.circular(control),
  );
  static const BorderRadius sheetTopBorder = BorderRadius.vertical(
    top: Radius.circular(sheet),
  );
  static const BorderRadius pillBorder = BorderRadius.all(
    Radius.circular(pill),
  );
}

/// Responsive breakpoint sınırları.
abstract final class AppBreakpoints {
  static const double mobileMax = 600;
  static const double tabletMax = 1024;
}
