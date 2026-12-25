import 'dart:math' as math;

import 'package:bizim_blok/core/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

double _relativeLuminance(Color c) {
  double channel(double v) {
    return v <= 0.03928
        ? v / 12.92
        : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  }

  return 0.2126 * channel(c.r) + 0.7152 * channel(c.g) + 0.0722 * channel(c.b);
}

double _contrastRatio(Color fg, Color bg) {
  final l1 = _relativeLuminance(fg);
  final l2 = _relativeLuminance(bg);
  final lighter = math.max(l1, l2);
  final darker = math.min(l1, l2);
  return (lighter + 0.05) / (darker + 0.05);
}

void main() {
  group('WCAG AA contrast verification (>= 4.5:1)', () {
    test('light mode text and semantic badges meet WCAG AA', () {
      const s = AppSemanticColors.light;
      expect(
        _contrastRatio(s.brandText, s.cardSurface),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrastRatio(s.secondaryText, s.cardSurface),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrastRatio(s.successText, s.successContainer),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrastRatio(s.warningText, s.warningContainer),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrastRatio(s.cautionText, s.cautionContainer),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrastRatio(s.dangerText, s.dangerContainer),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrastRatio(Colors.white, AppColors.canliMavi),
        greaterThanOrEqualTo(4.5),
      );
    });

    test('dark mode text and semantic badges meet WCAG AA', () {
      const s = AppSemanticColors.dark;
      expect(
        _contrastRatio(s.brandText, s.cardSurface),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrastRatio(s.secondaryText, s.cardSurface),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrastRatio(s.successText, s.successContainer),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrastRatio(s.warningText, s.warningContainer),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrastRatio(s.cautionText, s.cautionContainer),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrastRatio(s.dangerText, s.dangerContainer),
        greaterThanOrEqualTo(4.5),
      );
    });
  });
}
