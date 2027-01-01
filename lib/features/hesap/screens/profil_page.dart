import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_models.dart';
import '../../../core/state/app_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/app_state_views.dart';
import '../../../core/widgets/global_top_bar_actions.dart';
import '../../kisiler/screens/kisiler_page.dart';

final profilProvider = FutureProvider.autoDispose<Map<String, dynamic>>((
  ref,
) async {
  return ref.read(apiClientProvider).callRpc('profilGetir');
});

/// `/hesap/profil` — Kullanıcının kendi adını (varsayılan `'Yönetici'`) ve
/// birincil telefon bilgisini görüntüleyip güncelleme ekranı.
class ProfilPage extends ConsumerStatefulWidget {
  const ProfilPage({super.key});

  @override
  ConsumerState<ProfilPage> createState() => _ProfilPageState();
}

class _ProfilPageState extends ConsumerState<ProfilPage> {
  final _formKey = GlobalKey<FormState>();
  final _adiCtrl = TextEditingController();
  final _telCtrl = TextEditingController();
  bool _initialized = false;
  bool _saving = false;
  String? _statusMsg;
  bool _isError = false;

  @override
  void dispose() {
    _adiCtrl.dispose();
    _telCtrl.dispose();
    super.dispose();
  }

  void _syncInitial(Map<String, dynamic> data) {
    if (_initialized) return;
    _initialized = true;
    _adiCtrl.text = (data['adi'] as String?) ?? '';
    final rawTel = (data['birincilIletisim'] as String?) ?? '';
    if (rawTel.startsWith('+90')) {
      _telCtrl.text = rawTel.substring(3);
    } else if (rawTel.startsWith('0') && rawTel.length == 11) {
      _telCtrl.text = rawTel.substring(1);
    } else if (!rawTel.contains('@')) {
      _telCtrl.text = rawTel;
    }
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _saving = true;
      _statusMsg = null;
      _isError = false;
    });

    final telRaw = _telCtrl.text.trim();
    final telE164 = telRaw.isEmpty ? null : normalizeTelefonE164(telRaw);

    try {
      await ref
          .read(apiClientProvider)
          .callRpc(
            'profilGuncelle',
            body: <String, dynamic>{
              'adi': _adiCtrl.text.trim(),
              'birincilIletisim': ?telE164,
            },
          );
      ref.invalidate(profilProvider);
      ref.invalidate(kisilerOzetProvider);
      if (mounted) {
        setState(() {
          _statusMsg = 'Profil bilgileriniz güncellendi.';
          _isError = false;
        });
      }
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _statusMsg = e.userMessage;
          _isError = true;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _statusMsg = 'Profil güncellenemedi: $e';
          _isError = true;
        });
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final asyncProfil = ref.watch(profilProvider);
    final pad = AppSpacing.screenPadding(MediaQuery.sizeOf(context).width);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Hesap & Profil'),
        actions: const [GlobalTopBarActions()],
      ),
      body: SafeArea(
        child: asyncProfil.when(
          loading: () => const AppLoadingSkeleton(itemCount: 2),
          error: (err, _) => AppErrorState(
            error: err,
            onRetry: () => ref.invalidate(profilProvider),
          ),
          data: (data) {
            _syncInitial(data);
            final eposta = data['eposta'] as String?;
            return SingleChildScrollView(
              padding: EdgeInsets.all(pad),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 520),
                  child: Card(
                    child: Padding(
                      padding: AppSpacing.cardPadding,
                      child: Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              'Profil Bilgileri',
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                            if (eposta != null && eposta.isNotEmpty) ...[
                              const SizedBox(height: AppSpacing.xs),
                              Text(
                                eposta,
                                style: TextStyle(color: c.secondaryText),
                              ),
                            ],
                            const SizedBox(height: AppSpacing.md),
                            TextFormField(
                              controller: _adiCtrl,
                              decoration: const InputDecoration(
                                labelText: 'Ad Soyad',
                                prefixIcon: Icon(Icons.person_outline),
                              ),
                              validator: (v) =>
                                  (v == null || v.trim().length < 2)
                                  ? 'En az 2 karakter girin.'
                                  : null,
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            TextFormField(
                              controller: _telCtrl,
                              keyboardType: TextInputType.phone,
                              decoration: const InputDecoration(
                                labelText: 'Telefon (Opsiyonel)',
                                prefixText: '+90 ',
                                hintText: '505 555 44 55',
                                prefixIcon: Icon(Icons.phone_outlined),
                              ),
                            ),
                            if (_statusMsg != null) ...[
                              const SizedBox(height: AppSpacing.sm),
                              Container(
                                padding: const EdgeInsets.all(AppSpacing.sm),
                                decoration: BoxDecoration(
                                  color: _isError
                                      ? c.dangerContainer
                                      : c.successContainer,
                                  borderRadius: AppRadius.controlBorder,
                                ),
                                child: Text(
                                  _statusMsg!,
                                  style: TextStyle(
                                    color: _isError
                                        ? c.dangerText
                                        : c.successText,
                                  ),
                                ),
                              ),
                            ],
                            const SizedBox(height: AppSpacing.md),
                            FilledButton.icon(
                              onPressed: _saving ? null : _save,
                              icon: const Icon(Icons.save_outlined),
                              label: Text(
                                _saving ? 'Kaydediliyor...' : 'Kaydet',
                              ),
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            OutlinedButton.icon(
                              onPressed: () => context.push('/hesap/kvkk'),
                              icon: const Icon(Icons.privacy_tip_outlined),
                              label: const Text('KVKK & Gizlilik Hakları'),
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            OutlinedButton.icon(
                              onPressed: () =>
                                  context.push('/sistem/mutabakat-uyarilari'),
                              icon: const Icon(Icons.monitor_heart_outlined),
                              label: const Text(
                                'Sistem İzleme (Mutabakat & Cron)',
                              ),
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            OutlinedButton.icon(
                              onPressed: () =>
                                  context.push('/sistem/bildirim-kuyrugu'),
                              icon: const Icon(Icons.mark_email_read_outlined),
                              label: const Text('Bildirim Kuyruğu & DLQ'),
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            OutlinedButton.icon(
                              onPressed: () =>
                                  context.push('/sistem/organizasyonlar'),
                              icon: const Icon(Icons.business_outlined),
                              label: const Text('Organizasyonlar (SaaS)'),
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            OutlinedButton.icon(
                              onPressed: () => context.push('/hesap/ibanlar'),
                              icon: const Icon(Icons.account_balance_outlined),
                              label: const Text('Kayıtlı IBAN\'larım'),
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            OutlinedButton.icon(
                              onPressed: () => context.push('/hesap/guvenlik'),
                              icon: const Icon(Icons.security_outlined),
                              label: const Text('Güvenlik & Oturum'),
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            const Divider(),
                            const SizedBox(height: AppSpacing.xs),
                            Text(
                              'Görünüm Teması',
                              style: Theme.of(context).textTheme.titleSmall,
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            SegmentedButton<ThemeMode>(
                              segments: const [
                                ButtonSegment<ThemeMode>(
                                  value: ThemeMode.system,
                                  icon: Icon(Icons.brightness_auto_outlined),
                                  label: Text('Sistem'),
                                ),
                                ButtonSegment<ThemeMode>(
                                  value: ThemeMode.light,
                                  icon: Icon(Icons.light_mode_outlined),
                                  label: Text('Açık'),
                                ),
                                ButtonSegment<ThemeMode>(
                                  value: ThemeMode.dark,
                                  icon: Icon(Icons.dark_mode_outlined),
                                  label: Text('Koyu'),
                                ),
                              ],
                              selected: <ThemeMode>{
                                ref.watch(themeModeProvider),
                              },
                              onSelectionChanged: (sel) async {
                                final mode = sel.first;
                                ref
                                    .read(themeModeProvider.notifier)
                                    .setThemeMode(mode);
                                try {
                                  await ref
                                      .read(apiClientProvider)
                                      .callRpc(
                                        'temaTercihiKaydet',
                                        body: <String, dynamic>{
                                          'tema': mode.name,
                                        },
                                      );
                                } catch (e) {
                                  debugPrint(
                                    'temaTercihiKaydet başarısız (yerel korundu): $e',
                                  );
                                  // Çevrimdışıysa yerel tema uygulanmış olarak kalır.
                                }
                              },
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            OutlinedButton.icon(
                              onPressed: () => context.push('/destek'),
                              icon: const Icon(Icons.support_agent_outlined),
                              label: const Text('Destek & Yardım'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
