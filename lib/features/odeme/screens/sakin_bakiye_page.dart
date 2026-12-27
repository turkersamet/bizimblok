import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/whatsapp_helper.dart';

/// `/sakin/bakiye` — Tek net ödenecek tutar + açılır "Detayı Göster" +
/// PII içermeyen WhatsApp hatırlatma metni kopyalama.
class SakinBakiyePage extends StatefulWidget {
  const SakinBakiyePage({
    super.key,
    this.toplamKurus = 0,
    this.anaparaKurus = 0,
    this.faizKurus = 0,
  });

  final int toplamKurus;
  final int anaparaKurus;
  final int faizKurus;

  @override
  State<SakinBakiyePage> createState() => _SakinBakiyePageState();
}

class _SakinBakiyePageState extends State<SakinBakiyePage> {
  bool _detayAcik = false;

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final pad = AppSpacing.screenPadding(MediaQuery.sizeOf(context).width);

    return Scaffold(
      appBar: AppBar(title: const Text('Bakiye & Ödeme')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.all(pad),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Card(
                child: Padding(
                  padding: AppSpacing.cardPadding,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Ödenecek Toplam',
                        style: AppTypography.meta(c.secondaryText),
                      ),
                      const SizedBox(height: AppSpacing.xxs),
                      Text(
                        formatKurusTL(widget.toplamKurus),
                        style: AppTypography.kpi(c.brandText),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      TextButton.icon(
                        onPressed: () =>
                            setState(() => _detayAcik = !_detayAcik),
                        icon: Icon(
                          _detayAcik ? Icons.expand_less : Icons.expand_more,
                        ),
                        label: Text(
                          _detayAcik ? 'Detayı Gizle' : 'Detayı Göster',
                        ),
                      ),
                      if (_detayAcik) ...[
                        const Divider(),
                        const SizedBox(height: AppSpacing.xs),
                        Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          spacing: AppSpacing.sm,
                          children: [
                            Text(
                              'Anapara',
                              style: AppTypography.body(c.secondaryText),
                            ),
                            Text(
                              formatKurusTL(widget.anaparaKurus),
                              style: AppTypography.money(c.brandText),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.xxs),
                        Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          spacing: AppSpacing.sm,
                          children: [
                            Text(
                              'Gecikme / Temerrüt Faizi',
                              style: AppTypography.body(c.secondaryText),
                            ),
                            Text(
                              formatKurusTL(widget.faizKurus),
                              style: AppTypography.money(c.secondaryText),
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: AppSpacing.md),
                      OutlinedButton.icon(
                        onPressed: () async {
                          final msg = WhatsAppReminderHelper.buildMessage(
                            adBasHarf: 'Sakin',
                            yapiAdi: 'Bizim Blok',
                            bolumEtiketi: 'Bölüm',
                            donem: 'Güncel Dönem',
                            tutarKurus: widget.toplamKurus,
                            sonOdeme: DateTime.now().add(
                              const Duration(days: 7),
                            ),
                            kisaLink: 'https://bizimblok.app',
                          );
                          await Clipboard.setData(ClipboardData(text: msg));
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'WhatsApp hatırlatma metni kopyalandı.',
                                ),
                              ),
                            );
                          }
                        },
                        icon: const Icon(Icons.chat_outlined),
                        label: const Text(
                          'WhatsApp Hatırlatma Metnini Kopyala',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
