import 'package:flutter/material.dart';

/// `Outfit` tipografi skalası (sistem fallback destekli) ve `tabular-nums`.
abstract final class AppTypography {
  static const String fontFamily = 'Outfit';
  static const List<String> fontFamilyFallback = <String>[
    'Inter',
    'Roboto',
    'Segoe UI',
    'sans-serif',
  ];

  static const List<FontFeature> tabularFigures = <FontFeature>[
    FontFeature.tabularFigures(),
  ];

  static TextStyle _base({
    required double size,
    required FontWeight weight,
    required double height,
    required Color color,
    bool tabular = false,
  }) {
    return TextStyle(
      fontFamily: fontFamily,
      fontFamilyFallback: fontFamilyFallback,
      fontSize: size,
      fontWeight: weight,
      height: height,
      color: color,
      fontFeatures: tabular ? tabularFigures : null,
    );
  }

  /// KPI / Ana tutar (`26–28 px`, `w800`, `tabular-nums`).
  static TextStyle kpi(Color color) => _base(
    size: 27,
    weight: FontWeight.w800,
    height: 1.2,
    color: color,
    tabular: true,
  );

  /// Parasal tutar (`tabular-nums`).
  static TextStyle money(
    Color color, {
    double size = 15,
    FontWeight weight = FontWeight.w700,
  }) => _base(
    size: size,
    weight: weight,
    height: 1.3,
    color: color,
    tabular: true,
  );

  /// Ekran başlığı (`20 px`, `w700`).
  static TextStyle screenTitle(Color color) =>
      _base(size: 20, weight: FontWeight.w700, height: 1.25, color: color);

  /// Kart / bölüm başlığı (`16 px`, `w600`).
  static TextStyle cardTitle(Color color) =>
      _base(size: 16, weight: FontWeight.w600, height: 1.3, color: color);

  /// Gövde metni (`14–15 px`, `w400 / w500`).
  static TextStyle body(Color color, {FontWeight weight = FontWeight.w400}) =>
      _base(size: 14.5, weight: weight, height: 1.45, color: color);

  /// İkincil / meta bilgi (`12–13 px`, `w500`).
  static TextStyle meta(Color color) =>
      _base(size: 12.5, weight: FontWeight.w500, height: 1.35, color: color);

  /// Durum rozeti (`min 11 px`, `w600`).
  static TextStyle badge(Color color) =>
      _base(size: 11, weight: FontWeight.w600, height: 1.2, color: color);

  static TextTheme buildTextTheme({
    required Color primary,
    required Color secondary,
  }) {
    return TextTheme(
      displaySmall: kpi(primary),
      headlineSmall: screenTitle(primary),
      titleLarge: screenTitle(primary),
      titleMedium: cardTitle(primary),
      titleSmall: _base(
        size: 14,
        weight: FontWeight.w600,
        height: 1.35,
        color: primary,
      ),
      bodyLarge: body(primary),
      bodyMedium: _base(
        size: 14,
        weight: FontWeight.w400,
        height: 1.45,
        color: primary,
      ),
      bodySmall: meta(secondary),
      labelLarge: _base(
        size: 14,
        weight: FontWeight.w600,
        height: 1.25,
        color: primary,
      ),
      labelMedium: meta(secondary),
      labelSmall: badge(secondary),
    );
  }
}
