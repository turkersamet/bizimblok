import 'package:flutter/material.dart';

import '../theme/app_tokens.dart';

/// `docs/10-ideal-ui-architecture.md` §7:
/// 1–4 alanlı hızlı aksiyonlar için mobilde (`< 600 px`) Alt Sheet,
/// tablet/masaüstünde Modal Dialog açar.
Future<T?> showResponsiveModalSheetOrDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  double maxDialogWidth = 520,
}) {
  final isMobile = MediaQuery.sizeOf(context).width < AppBreakpoints.mobileMax;
  if (isMobile) {
    return showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: builder,
    );
  }
  return showDialog<T>(
    context: context,
    builder: (ctx) => Dialog(
      insetPadding: const EdgeInsets.all(AppSpacing.lg),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxDialogWidth),
        child: builder(ctx),
      ),
    ),
  );
}
