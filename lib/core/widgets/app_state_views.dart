import 'package:flutter/material.dart';

import '../network/api_error_codes.dart';
import '../network/api_models.dart';
import '../theme/app_colors.dart';
import '../theme/app_tokens.dart';
import '../theme/app_typography.dart';

/// Layout kayması yapmayan skeleton yükleme durumu.
class AppLoadingSkeleton extends StatelessWidget {
  const AppLoadingSkeleton({super.key, this.itemCount = 3, this.padding});

  final int itemCount;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    return Semantics(
      label: 'Yükleniyor',
      child: ListView.separated(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        padding:
            padding ??
            EdgeInsets.all(
              AppSpacing.screenPadding(MediaQuery.sizeOf(context).width),
            ),
        itemCount: itemCount,
        separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
        itemBuilder: (_, _) => Container(
          constraints: const BoxConstraints(minHeight: 84),
          padding: AppSpacing.cardPadding,
          decoration: BoxDecoration(
            color: c.cardSurface,
            borderRadius: AppRadius.cardBorder,
            border: Border.all(color: c.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _SkeletonBar(widthFactor: 0.55, height: 16, color: c.border),
              const SizedBox(height: AppSpacing.xs),
              _SkeletonBar(widthFactor: 0.85, height: 12, color: c.border),
              const SizedBox(height: AppSpacing.xs),
              _SkeletonBar(widthFactor: 0.35, height: 12, color: c.border),
            ],
          ),
        ),
      ),
    );
  }
}

class _SkeletonBar extends StatelessWidget {
  const _SkeletonBar({
    required this.widthFactor,
    required this.height,
    required this.color,
  });

  final double widthFactor;
  final double height;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return FractionallySizedBox(
      widthFactor: widthFactor,
      child: Container(
        height: height,
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.65),
          borderRadius: BorderRadius.circular(6),
        ),
      ),
    );
  }
}

/// Standart boş durum (`empty`) bileşeni.
class AppEmptyState extends StatelessWidget {
  const AppEmptyState({
    super.key,
    required this.title,
    this.description,
    this.icon = Icons.inbox_outlined,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String? description;
  final IconData icon;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: c.secondaryText.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 28, color: c.secondaryText),
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                title,
                textAlign: TextAlign.center,
                style: AppTypography.cardTitle(c.brandText),
              ),
              if (description != null) ...[
                const SizedBox(height: AppSpacing.xs),
                Text(
                  description!,
                  textAlign: TextAlign.center,
                  style: AppTypography.body(c.secondaryText),
                ),
              ],
              if (actionLabel != null && onAction != null) ...[
                const SizedBox(height: AppSpacing.lg),
                FilledButton(onPressed: onAction, child: Text(actionLabel!)),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Standart hata durumu (`error`): hata kodu eşlemeli Türkçe mesaj + `Yeniden Dene`.
class AppErrorState extends StatelessWidget {
  const AppErrorState({
    super.key,
    this.error,
    this.errorCode,
    this.message,
    this.onRetry,
  });

  final Object? error;
  final String? errorCode;
  final String? message;
  final VoidCallback? onRetry;

  String _resolveMessage() {
    if (message != null && message!.trim().isNotEmpty) return message!;
    if (error is ApiException) return (error! as ApiException).userMessage;
    return ApiErrorCodes.messageFor(errorCode);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: c.dangerContainer,
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.error_outline, size: 28, color: c.dangerText),
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                'İşlem Tamamlanamadı',
                textAlign: TextAlign.center,
                style: AppTypography.cardTitle(c.brandText),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                _resolveMessage(),
                textAlign: TextAlign.center,
                style: AppTypography.body(c.secondaryText),
              ),
              if (onRetry != null) ...[
                const SizedBox(height: AppSpacing.lg),
                FilledButton.icon(
                  onPressed: onRetry,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Yeniden Dene'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Toplu işlemlerde `başarılı / hatalı` satır özeti (`partialSuccess`).
class AppPartialSuccessBanner extends StatelessWidget {
  const AppPartialSuccessBanner({
    super.key,
    required this.successCount,
    required this.failureCount,
    this.details,
    this.onViewDetails,
  });

  final int successCount;
  final int failureCount;
  final String? details;
  final VoidCallback? onViewDetails;

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final hasErrors = failureCount > 0;
    final bg = hasErrors ? c.warningContainer : c.successContainer;
    final fg = hasErrors ? c.warningText : c.successText;

    return Container(
      width: double.infinity,
      padding: AppSpacing.cardPadding,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: AppRadius.cardBorder,
        border: Border.all(color: fg.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xxs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Icon(
                hasErrors ? Icons.warning_amber_rounded : Icons.check_circle,
                size: 20,
                color: fg,
              ),
              Text(
                hasErrors
                    ? '$successCount başarılı, $failureCount hatalı satır'
                    : '$successCount işlem başarıyla tamamlandı',
                style: AppTypography.body(fg, weight: FontWeight.w600),
              ),
            ],
          ),
          if (details != null && details!.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.xxs),
            Text(details!, style: AppTypography.meta(fg)),
          ],
          if (onViewDetails != null) ...[
            const SizedBox(height: AppSpacing.xs),
            TextButton(
              onPressed: onViewDetails,
              style: TextButton.styleFrom(foregroundColor: fg),
              child: const Text('Detayları Gör'),
            ),
          ],
        ],
      ),
    );
  }
}
