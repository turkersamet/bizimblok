import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_tokens.dart';
import '../theme/app_typography.dart';
import '../utils/finance_math.dart';
import '../utils/formatters.dart';
import 'app_badges.dart';

/// Toplu aidat / sayaç dağıtımı öncesi `En Büyük Kalan` (Largest Remainder)
/// canlı önizleme kartı (`docs/10-ideal-ui-architecture.md` §7).
class CanliDagitimOnizlemeKarti extends StatefulWidget {
  const CanliDagitimOnizlemeKarti({
    super.key,
    required this.toplamTutarKurus,
    required this.bolumEtiketleri,
    this.agirliklar,
  });

  final int toplamTutarKurus;
  final List<String> bolumEtiketleri;
  final List<int>? agirliklar;

  @override
  State<CanliDagitimOnizlemeKarti> createState() =>
      _CanliDagitimOnizlemeKartiState();
}

class _CanliDagitimOnizlemeKartiState extends State<CanliDagitimOnizlemeKarti> {
  String _arama = '';

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final n = widget.bolumEtiketleri.length;
    if (n == 0 || widget.toplamTutarKurus <= 0) {
      return const SizedBox.shrink();
    }

    final weights = widget.agirliklar != null && widget.agirliklar!.length == n
        ? widget.agirliklar!.map((e) => e.toDouble()).toList()
        : List<double>.filled(n, 1.0);
    final dagitim = FinanceMath.largestRemainderDagit(
      toplamTutarKurus: widget.toplamTutarKurus,
      agirliklar: weights,
    );

    final tabanPay = widget.toplamTutarKurus ~/ n;
    final kalanFarkliBolum = dagitim.where((p) => p != tabanPay).length;
    final q = _arama.trim().toLowerCase();

    final eslesen = <int>[];
    for (var i = 0; i < n; i++) {
      if (q.isEmpty || widget.bolumEtiketleri[i].toLowerCase().contains(q)) {
        eslesen.add(i);
      }
    }

    return Card(
      child: Padding(
        padding: AppSpacing.cardPadding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xxs,
              children: [
                Text(
                  'Canlı Dağıtım Önizlemesi',
                  style: AppTypography.cardTitle(c.brandText),
                ),
                const AppStatusChip(
                  label: 'Largest Remainder',
                  tone: AppStatusTone.info,
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              '$n bölüm × ~${formatKurusTL(tabanPay)} = ${formatKurusTL(widget.toplamTutarKurus)}'
              '${kalanFarkliBolum > 0 ? ' (En Büyük Kalan farkı: +0,01 TL, $kalanFarkliBolum bölümde)' : ''}',
              style: AppTypography.body(
                c.brandText,
                weight: FontWeight.w600,
              ).copyWith(fontFeatures: AppTypography.tabularFigures),
            ),
            if (n > 4) ...[
              const SizedBox(height: AppSpacing.xs),
              TextField(
                onChanged: (v) => setState(() => _arama = v),
                decoration: const InputDecoration(
                  isDense: true,
                  prefixIcon: Icon(Icons.search, size: 18),
                  hintText: 'Bölüm ara...',
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.xs),
            for (final idx in eslesen.take(10))
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  spacing: AppSpacing.xs,
                  children: [
                    Text(
                      widget.bolumEtiketleri[idx],
                      style: AppTypography.meta(c.secondaryText),
                    ),
                    Text(
                      formatKurusTL(dagitim[idx]),
                      style: AppTypography.meta(c.brandText).copyWith(
                        fontWeight: FontWeight.w600,
                        fontFeatures: AppTypography.tabularFigures,
                      ),
                    ),
                  ],
                ),
              ),
            if (eslesen.length > 10)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  '+${eslesen.length - 10} bölüm daha',
                  style: AppTypography.meta(c.secondaryText),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
