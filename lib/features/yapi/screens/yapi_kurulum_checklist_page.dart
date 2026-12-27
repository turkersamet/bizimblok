import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/app_badges.dart';

/// `/yapi/:yapiId/kurulum` — İlk kurulum kontrol listesi ekranı.
class YapiKurulumChecklistPage extends StatelessWidget {
  const YapiKurulumChecklistPage({super.key, required this.yapiId});

  final String yapiId;

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final pad = AppSpacing.screenPadding(MediaQuery.sizeOf(context).width);

    const steps = <({String title, String subtitle, bool done})>[
      (
        title: 'Bölümler oluşturuldu',
        subtitle: 'Eşit dağıtımlı daireleriniz hazır.',
        done: true,
      ),
      (
        title: 'Cüzdan hazırlandı',
        subtitle: 'Genel + kasa/banka cüzdanı açıldı.',
        done: true,
      ),
      (
        title: '1 yıllık İşletme Projesi açıldı',
        subtitle: 'Yıllık aidat bütçesi ve şablon oluşturuldu.',
        done: true,
      ),
      (
        title: 'Açılış devri ve sakin davetleri',
        subtitle: 'Faz 1.3–1.4 ile tamamlanacak.',
        done: false,
      ),
    ];

    return Scaffold(
      appBar: AppBar(title: const Text('Kurulum Kontrol Listesi')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.all(pad),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Card(
                    child: Padding(
                      padding: AppSpacing.cardPadding,
                      child: Wrap(
                        spacing: AppSpacing.sm,
                        runSpacing: AppSpacing.xs,
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            'Yapı ID: $yapiId',
                            style: AppTypography.meta(c.secondaryText),
                          ),
                          const AppStatusChip(
                            label: 'Hazır',
                            tone: AppStatusTone.success,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  for (final step in steps) ...[
                    Card(
                      child: ListTile(
                        leading: Icon(
                          step.done
                              ? Icons.check_circle
                              : Icons.radio_button_unchecked,
                          color: step.done ? c.success : c.secondaryText,
                        ),
                        title: Text(step.title),
                        subtitle: Text(step.subtitle),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                  ],
                  const SizedBox(height: AppSpacing.md),
                  FilledButton(
                    onPressed: () => context.go('/yapilar'),
                    child: const Text('Yapılarım Ekranına Git'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
