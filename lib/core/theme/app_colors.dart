import 'package:flutter/material.dart';

/// Bizim Blok Design System renk token'ları (Açık & Koyu mod, WCAG AA ≥ 4.5:1).
/// Referans: `docs/06-ui-screens-ux.md` §1.5
abstract final class AppColors {
  // Açık mod (Light)
  static const Color derinLacivert = Color(0xFF0F2B46);
  static const Color canliMavi = Color(0xFF1D6FE2);
  static const Color arkaPlan = Color(0xFFF6F8FB);
  static const Color kartYuzeyi = Color(0xFFFFFFFF);
  static const Color kenarlik = Color(0xFFE2E8F0);
  static const Color koyuCelikGrisi = Color(0xFF475569);

  // Açık mod anlamsal renkler (metin / ikon kullanımında WCAG AA uyumlu)
  static const Color basariYesili = Color(0xFF16A34A);
  static const Color basariYesiliMetin = Color(0xFF166534);
  static const Color basariYesiliArkaPlan = Color(0xFFDCFCE7);

  static const Color altinSarisi = Color(0xFFD97706);
  static const Color altinSarisiMetin = Color(0xFF92400E);
  static const Color altinSarisiArkaPlan = Color(0xFFFEF3C7);

  static const Color turuncu = Color(0xFFEA580C);
  static const Color turuncuMetin = Color(0xFF9A3412);
  static const Color turuncuArkaPlan = Color(0xFFFFEDD5);

  static const Color koyuKirmizi = Color(0xFFDC2626);
  static const Color koyuKirmiziMetin = Color(0xFF991B1B);
  static const Color koyuKirmiziArkaPlan = Color(0xFFFEE2E2);

  // Koyu mod (Dark)
  static const Color darkDerinLacivert = Color(0xFFE6EEF8);
  static const Color darkCanliMavi = Color(0xFF4D94FF);
  static const Color darkArkaPlan = Color(0xFF0B1220);
  static const Color darkKartYuzeyi = Color(0xFF152033);
  static const Color darkKenarlik = Color(0xFF24344D);
  static const Color darkKoyuCelikGrisi = Color(0xFF94A3B8);

  static const Color darkBasariYesili = Color(0xFF4ADE80);
  static const Color darkBasariYesiliArkaPlan = Color(0xFF143322);

  static const Color darkAltinSarisi = Color(0xFFFBBF24);
  static const Color darkAltinSarisiArkaPlan = Color(0xFF3A2E10);

  static const Color darkTuruncu = Color(0xFFFB923C);
  static const Color darkTuruncuArkaPlan = Color(0xFF3B1E10);

  static const Color darkKoyuKirmizi = Color(0xFFF87171);
  static const Color darkKoyuKirmiziArkaPlan = Color(0xFF3D1519);
}

/// Açık/Koyu moda göre otomatik değişen semantic renk uzantısı.
@immutable
class AppSemanticColors extends ThemeExtension<AppSemanticColors> {
  const AppSemanticColors({
    required this.brandText,
    required this.secondaryText,
    required this.border,
    required this.cardSurface,
    required this.success,
    required this.successText,
    required this.successContainer,
    required this.warning,
    required this.warningText,
    required this.warningContainer,
    required this.caution,
    required this.cautionText,
    required this.cautionContainer,
    required this.danger,
    required this.dangerText,
    required this.dangerContainer,
  });

  final Color brandText;
  final Color secondaryText;
  final Color border;
  final Color cardSurface;

  final Color success;
  final Color successText;
  final Color successContainer;

  final Color warning;
  final Color warningText;
  final Color warningContainer;

  final Color caution;
  final Color cautionText;
  final Color cautionContainer;

  final Color danger;
  final Color dangerText;
  final Color dangerContainer;

  static const AppSemanticColors light = AppSemanticColors(
    brandText: AppColors.derinLacivert,
    secondaryText: AppColors.koyuCelikGrisi,
    border: AppColors.kenarlik,
    cardSurface: AppColors.kartYuzeyi,
    success: AppColors.basariYesili,
    successText: AppColors.basariYesiliMetin,
    successContainer: AppColors.basariYesiliArkaPlan,
    warning: AppColors.altinSarisi,
    warningText: AppColors.altinSarisiMetin,
    warningContainer: AppColors.altinSarisiArkaPlan,
    caution: AppColors.turuncu,
    cautionText: AppColors.turuncuMetin,
    cautionContainer: AppColors.turuncuArkaPlan,
    danger: AppColors.koyuKirmizi,
    dangerText: AppColors.koyuKirmiziMetin,
    dangerContainer: AppColors.koyuKirmiziArkaPlan,
  );

  static const AppSemanticColors dark = AppSemanticColors(
    brandText: AppColors.darkDerinLacivert,
    secondaryText: AppColors.darkKoyuCelikGrisi,
    border: AppColors.darkKenarlik,
    cardSurface: AppColors.darkKartYuzeyi,
    success: AppColors.darkBasariYesili,
    successText: AppColors.darkBasariYesili,
    successContainer: AppColors.darkBasariYesiliArkaPlan,
    warning: AppColors.darkAltinSarisi,
    warningText: AppColors.darkAltinSarisi,
    warningContainer: AppColors.darkAltinSarisiArkaPlan,
    caution: AppColors.darkTuruncu,
    cautionText: AppColors.darkTuruncu,
    cautionContainer: AppColors.darkTuruncuArkaPlan,
    danger: AppColors.darkKoyuKirmizi,
    dangerText: AppColors.darkKoyuKirmizi,
    dangerContainer: AppColors.darkKoyuKirmiziArkaPlan,
  );

  @override
  AppSemanticColors copyWith({
    Color? brandText,
    Color? secondaryText,
    Color? border,
    Color? cardSurface,
    Color? success,
    Color? successText,
    Color? successContainer,
    Color? warning,
    Color? warningText,
    Color? warningContainer,
    Color? caution,
    Color? cautionText,
    Color? cautionContainer,
    Color? danger,
    Color? dangerText,
    Color? dangerContainer,
  }) {
    return AppSemanticColors(
      brandText: brandText ?? this.brandText,
      secondaryText: secondaryText ?? this.secondaryText,
      border: border ?? this.border,
      cardSurface: cardSurface ?? this.cardSurface,
      success: success ?? this.success,
      successText: successText ?? this.successText,
      successContainer: successContainer ?? this.successContainer,
      warning: warning ?? this.warning,
      warningText: warningText ?? this.warningText,
      warningContainer: warningContainer ?? this.warningContainer,
      caution: caution ?? this.caution,
      cautionText: cautionText ?? this.cautionText,
      cautionContainer: cautionContainer ?? this.cautionContainer,
      danger: danger ?? this.danger,
      dangerText: dangerText ?? this.dangerText,
      dangerContainer: dangerContainer ?? this.dangerContainer,
    );
  }

  @override
  AppSemanticColors lerp(ThemeExtension<AppSemanticColors>? other, double t) {
    if (other is! AppSemanticColors) return this;
    return AppSemanticColors(
      brandText: Color.lerp(brandText, other.brandText, t)!,
      secondaryText: Color.lerp(secondaryText, other.secondaryText, t)!,
      border: Color.lerp(border, other.border, t)!,
      cardSurface: Color.lerp(cardSurface, other.cardSurface, t)!,
      success: Color.lerp(success, other.success, t)!,
      successText: Color.lerp(successText, other.successText, t)!,
      successContainer: Color.lerp(
        successContainer,
        other.successContainer,
        t,
      )!,
      warning: Color.lerp(warning, other.warning, t)!,
      warningText: Color.lerp(warningText, other.warningText, t)!,
      warningContainer: Color.lerp(
        warningContainer,
        other.warningContainer,
        t,
      )!,
      caution: Color.lerp(caution, other.caution, t)!,
      cautionText: Color.lerp(cautionText, other.cautionText, t)!,
      cautionContainer: Color.lerp(
        cautionContainer,
        other.cautionContainer,
        t,
      )!,
      danger: Color.lerp(danger, other.danger, t)!,
      dangerText: Color.lerp(dangerText, other.dangerText, t)!,
      dangerContainer: Color.lerp(dangerContainer, other.dangerContainer, t)!,
    );
  }
}

extension AppSemanticColorsX on BuildContext {
  AppSemanticColors get appColors =>
      Theme.of(this).extension<AppSemanticColors>() ?? AppSemanticColors.light;
}
