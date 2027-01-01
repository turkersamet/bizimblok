import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_models.dart';
import '../../../core/state/app_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/app_badges.dart';
import '../../../core/widgets/app_state_views.dart';
import '../../../core/widgets/rol_bilgi_bandi.dart';

final denetciOzetProvider = FutureProvider.autoDispose
    .family<Map<String, dynamic>, String>((ref, yapiId) async {
      return ref
          .read(apiClientProvider)
          .callRpc(
            'denetciOzetGetir',
            body: <String, dynamic>{'yapiId': yapiId},
          );
    });

final denetimSerhleriProvider = FutureProvider.autoDispose
    .family<List<Map<String, dynamic>>, String>((ref, yapiId) async {
      final page = await ref
          .read(apiClientProvider)
          .callListRpc<Map<String, dynamic>>(
            'denetimSerhleriListele',
            filters: <String, dynamic>{'yapiId': yapiId},
            itemParser: (j) => j,
          );
      return page.items;
    });

final tedarikciIsleriProvider =
    FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
      final page = await ref
          .read(apiClientProvider)
          .callListRpc<Map<String, dynamic>>(
            'tedarikciIsleriListele',
            itemParser: (j) => j,
          );
      return page.items;
    });

/// `/yapi/:yapiId/ozet-rapor` — Bağımsız Denetçi / Blok Temsilcisi maskeli özet
/// ve şerh ekranı (`KMK m. 41 & KVKK`).
class OzetRaporPage extends ConsumerWidget {
  const OzetRaporPage({super.key, required this.yapiId});

  final String yapiId;

  Future<void> _serhEkle(BuildContext context, WidgetRef ref) async {
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Denetim Şerhi Ekle'),
        content: TextField(
          controller: ctrl,
          maxLines: 3,
          decoration: const InputDecoration(labelText: 'Şerh / Not Metni'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Kaydet'),
          ),
        ],
      ),
    );
    final not = ctrl.text.trim();
    ctrl.dispose();
    if (ok != true || not.length < 3) return;
    try {
      await ref
          .read(apiClientProvider)
          .callRpc(
            'denetimSerhiEkle',
            body: <String, dynamic>{'yapiId': yapiId, 'notMetni': not},
          );
      ref.invalidate(denetimSerhleriProvider(yapiId));
    } on ApiException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.userMessage)));
      }
    }
  }

  Future<void> _blokNotuEkle(BuildContext context, WidgetRef ref) async {
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Blok Notu / Bütçe İhtiyacı Bildir'),
        content: TextField(
          controller: ctrl,
          maxLines: 3,
          decoration: const InputDecoration(
            labelText: 'Not / Öneri Metni',
            hintText: 'Örn. Asansör sesi, aydınlatma, boya ihtiyacı...',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Gönder'),
          ),
        ],
      ),
    );
    final metin = ctrl.text.trim();
    ctrl.dispose();
    if (ok != true || metin.length < 3) return;
    try {
      await ref
          .read(apiClientProvider)
          .callRpc(
            'blokNotuEkle',
            body: <String, dynamic>{'yapiId': yapiId, 'notMetni': metin},
          );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Blok notu yönetime iletildi.')),
        );
      }
    } on ApiException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.userMessage)));
      }
    }
  }

  Future<void> _blokTalepEkle(BuildContext context, WidgetRef ref) async {
    final baslikCtrl = TextEditingController();
    final aciklamaCtrl = TextEditingController();
    var oncelik = 'acil';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: const Text('Blok Ortak Alan Talebi'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'acil', label: Text('Acil')),
                  ButtonSegment(value: 'yuksek', label: Text('Yüksek')),
                  ButtonSegment(value: 'normal', label: Text('Normal')),
                ],
                selected: <String>{oncelik},
                onSelectionChanged: (s) => setD(() => oncelik = s.first),
              ),
              const SizedBox(height: AppSpacing.xs),
              TextField(
                controller: baslikCtrl,
                decoration: const InputDecoration(labelText: 'Konu'),
              ),
              const SizedBox(height: AppSpacing.xs),
              TextField(
                controller: aciklamaCtrl,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'Açıklama'),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Vazgeç'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('İlet'),
            ),
          ],
        ),
      ),
    );
    final baslik = baslikCtrl.text.trim();
    final aciklama = aciklamaCtrl.text.trim();
    baslikCtrl.dispose();
    aciklamaCtrl.dispose();
    if (ok != true || baslik.length < 3 || aciklama.length < 5) return;
    try {
      await ref
          .read(apiClientProvider)
          .callRpc(
            'talepOlustur',
            body: <String, dynamic>{
              'yapiId': yapiId,
              'baslik': baslik,
              'aciklama': aciklama,
              'kategori': 'ariza',
              'oncelik': oncelik,
            },
          );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Blok talebi yönetime iletildi.')),
        );
      }
    } on ApiException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.userMessage)));
      }
    }
  }

  Future<void> _showDavaMasrafDenetim(
    BuildContext context,
    WidgetRef ref,
  ) async {
    try {
      final res = await ref
          .read(apiClientProvider)
          .callRpc(
            'denetciDavaMasrafOzeti',
            body: <String, dynamic>{'yapiId': yapiId},
          );
      if (!context.mounted) return;
      showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Dava Masraf & Devir Uyum Özeti'),
          content: Text(
            'Kasa+Banka: ${formatKurusTL((res['kasaBankaKurus'] as num?)?.toInt() ?? 0)}\n'
            'Dava Sayısı: ${res['davaSayisi'] ?? 0}\n'
            'Dava Masrafı: ${formatKurusTL((res['toplamDavaMasrafKurus'] as num?)?.toInt() ?? 0)}\n'
            'Açık Bulgu/Şerh: ${res['acikBulguSayisi'] ?? 0}\n'
            'Devir Uyumlu mu: ${res['devirUyumluMu'] == true ? 'Evet' : 'Hayır'}',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Kapat'),
            ),
          ],
        ),
      );
    } on ApiException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.userMessage)));
      }
    }
  }

  Future<void> _openSerhYanit(BuildContext context, WidgetRef ref) async {
    final serhCtrl = TextEditingController();
    final yanitCtrl = TextEditingController();
    var kapandi = false;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: const Text('Denetim Şerhine Yanıt / Kapat'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: serhCtrl,
                decoration: const InputDecoration(labelText: 'Şerh ID'),
              ),
              const SizedBox(height: AppSpacing.xs),
              TextField(
                controller: yanitCtrl,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'Yönetim Yanıtı'),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Bulguyu kapat'),
                value: kapandi,
                onChanged: (v) => setDlg(() => kapandi = v),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Vazgeç'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Kaydet'),
            ),
          ],
        ),
      ),
    );
    final sId = serhCtrl.text.trim();
    final yanit = yanitCtrl.text.trim();
    serhCtrl.dispose();
    yanitCtrl.dispose();
    if (ok != true || sId.isEmpty || yanit.isEmpty) return;
    try {
      await ref
          .read(apiClientProvider)
          .callRpc(
            'denetciSerhYanitKaydet',
            body: <String, dynamic>{
              'yapiId': yapiId,
              'serhId': sId,
              'yanit': yanit,
              'kapandiMi': kapandi,
            },
          );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Denetim şerhi yanıtı kaydedildi.')),
        );
      }
    } on ApiException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.userMessage)));
      }
    }
  }

  Future<void> _showKararDefteriKontrol(
    BuildContext context,
    WidgetRef ref,
  ) async {
    try {
      final res = await ref
          .read(apiClientProvider)
          .callRpc(
            'denetciKararDefteriKontrol',
            body: <String, dynamic>{'yapiId': yapiId},
          );
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Karar: ${res['toplamKarar']} · Hazirun: ${res['genelKurulSayisi']} · Vekalet: ${res['vekaletSayisi']}',
          ),
        ),
      );
    } on ApiException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.userMessage)));
      }
    }
  }

  Future<void> _openTemsilciOyu(BuildContext context, WidgetRef ref) async {
    final gundemCtrl = TextEditingController();
    String oy = 'kabul';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: const Text('Temsilciler Kurulu Oyu'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: gundemCtrl,
                decoration: const InputDecoration(labelText: 'Gündem Maddesi'),
              ),
              const SizedBox(height: AppSpacing.xs),
              DropdownButtonFormField<String>(
                initialValue: oy,
                decoration: const InputDecoration(labelText: 'Blok Oyu'),
                items: const [
                  DropdownMenuItem(value: 'kabul', child: Text('Kabul')),
                  DropdownMenuItem(value: 'ret', child: Text('Ret')),
                  DropdownMenuItem(value: 'cekimser', child: Text('Çekimser')),
                ],
                onChanged: (v) {
                  if (v != null) setDlg(() => oy = v);
                },
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Vazgeç'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Kaydet'),
            ),
          ],
        ),
      ),
    );
    final gundem = gundemCtrl.text.trim();
    gundemCtrl.dispose();
    if (ok != true || gundem.isEmpty) return;
    try {
      await ref
          .read(apiClientProvider)
          .callRpc(
            'temsilciKurulOyuKaydet',
            body: <String, dynamic>{
              'yapiId': yapiId,
              'gundem': gundem,
              'oy': oy,
            },
          );
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Blok oyu kaydedildi.')));
      }
    } on ApiException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.userMessage)));
      }
    }
  }

  Future<void> _showUcTeklifKontrol(BuildContext context, WidgetRef ref) async {
    try {
      final res = await ref
          .read(apiClientProvider)
          .callRpc(
            'denetciUcTeklifKontrol',
            body: <String, dynamic>{'yapiId': yapiId},
          );
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'İhale işi: ${res['toplamIhaleIsi'] ?? 0} · 3 teklif altı: ${res['ucTeklifAltiIsSayisi'] ?? 0}',
          ),
        ),
      );
    } on ApiException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.userMessage)));
      }
    }
  }

  Future<void> _showDenetciDonemRapor(
    BuildContext context,
    WidgetRef ref,
  ) async {
    try {
      final res = await ref
          .read(apiClientProvider)
          .callRpc(
            'denetciDonemOzetRaporu',
            body: <String, dynamic>{'yapiId': yapiId, 'aySayisi': 6},
          );
      if (!context.mounted) return;
      showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('6 Aylık Denetim Raporu'),
          content: Text(
            'Tahakkuk: ${res['tahakkukSayisi'] ?? 0}\n'
            'Tahsilat: ${formatKurusTL((res['tahsilatKurus'] as num?)?.toInt() ?? 0)}\n'
            'Karar: ${res['kararSayisi'] ?? 0}\n'
            'Denetim Kaydı: ${res['denetimKayitSayisi'] ?? 0}',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Kapat'),
            ),
          ],
        ),
      );
    } on ApiException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.userMessage)));
      }
    }
  }

  Future<void> _openOzelHukukKaydi(BuildContext context, WidgetRef ref) async {
    String tur = 'mirasIntikal';
    final aciklamaCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: const Text('Özel Hukuk / Kriz Kaydı'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: tur,
                decoration: const InputDecoration(labelText: 'Durum Türü'),
                items: const [
                  DropdownMenuItem(
                    value: 'mirasIntikal',
                    child: Text('Vefat / Miras İntikali'),
                  ),
                  DropdownMenuItem(
                    value: 'bosanmaDevri',
                    child: Text('Boşanma / Hisse Devri'),
                  ),
                  DropdownMenuItem(
                    value: 'icraIhalesi',
                    child: Text('İcra İhalesi ile Satış'),
                  ),
                  DropdownMenuItem(
                    value: 'kacakKullanim',
                    child: Text('Kaçak Kullanım / İşgalci'),
                  ),
                  DropdownMenuItem(
                    value: 'kararIptali',
                    child: Text('Mahkeme Karar İptali'),
                  ),
                  DropdownMenuItem(
                    value: 'muteahhitDonemi',
                    child: Text('Müteahhit Teslim Dönemi'),
                  ),
                  DropdownMenuItem(
                    value: 'kayipDefter',
                    child: Text('Kayıp Defter / Yönetici Devri'),
                  ),
                ],
                onChanged: (v) {
                  if (v != null) setDlg(() => tur = v);
                },
              ),
              const SizedBox(height: AppSpacing.xs),
              TextField(
                controller: aciklamaCtrl,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'Açıklama'),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Vazgeç'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Kaydet'),
            ),
          ],
        ),
      ),
    );
    final acik = aciklamaCtrl.text.trim();
    aciklamaCtrl.dispose();
    if (ok != true || acik.isEmpty) return;
    try {
      await ref
          .read(apiClientProvider)
          .callRpc(
            'ozelHukukKaydiEkle',
            body: <String, dynamic>{
              'yapiId': yapiId,
              'tur': tur,
              'aciklama': acik,
            },
          );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Özel hukuk / kriz kaydı eklendi.')),
        );
      }
    } on ApiException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.userMessage)));
      }
    }
  }

  Future<void> _showTamVeriIhrac(BuildContext context, WidgetRef ref) async {
    try {
      final res = await ref
          .read(apiClientProvider)
          .callRpc(
            'yapiTamVeriDisaAktar',
            body: <String, dynamic>{'yapiId': yapiId},
          );
      if (!context.mounted) return;
      showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Tam Veri Dışa Aktarım Özeti'),
          content: Text(
            'Format: ${res['format']}\n'
            'Bölüm: ${res['bolumSayisi'] ?? 0} · Rol: ${res['rolSayisi'] ?? 0}\n'
            'Tahakkuk: ${res['tahakkukSayisi'] ?? 0} · Tahsilat: ${res['tahsilatSayisi'] ?? 0}\n'
            'Karar: ${res['kararSayisi'] ?? 0} · Belge: ${res['belgeSayisi'] ?? 0}',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Kapat'),
            ),
          ],
        ),
      );
    } on ApiException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.userMessage)));
      }
    }
  }

  Future<void> _showDengeKontrol(BuildContext context, WidgetRef ref) async {
    try {
      final res = await ref
          .read(apiClientProvider)
          .callRpc(
            'denetciDonemDengeKontrol',
            body: <String, dynamic>{'yapiId': yapiId},
          );
      if (!context.mounted) return;
      showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Bağımsız Denge Kontrolü'),
          content: Text(
            'Açılış: ${formatKurusTL((res['acilisBakiyeKurus'] as num?)?.toInt() ?? 0)}\n'
            'Gelir: ${formatKurusTL((res['toplamGelirKurus'] as num?)?.toInt() ?? 0)}\n'
            'Gider: ${formatKurusTL((res['toplamGiderKurus'] as num?)?.toInt() ?? 0)}\n'
            'Güncel: ${formatKurusTL((res['guncelBakiyeKurus'] as num?)?.toInt() ?? 0)}\n'
            'Fark: ${formatKurusTL((res['beklenenFarkKurus'] as num?)?.toInt() ?? 0)}\n'
            'Belgesiz Gider: ${res['belgesizGiderAdet'] ?? 0}',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Kapat'),
            ),
          ],
        ),
      );
    } on ApiException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.userMessage)));
      }
    }
  }

  Future<void> _showSupheliIslemler(BuildContext context, WidgetRef ref) async {
    try {
      final res = await ref
          .read(apiClientProvider)
          .callRpc(
            'denetciSupheliIslemler',
            body: <String, dynamic>{'yapiId': yapiId},
          );
      if (!context.mounted) return;
      final items = ((res['items'] as List?) ?? const [])
          .cast<Map<String, dynamic>>();
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Şüpheli & Özel Denetim İşlemleri'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'kendiIslemiMi: ${res['kendiIslemiAdet'] ?? 0} · '
                  'Org Müdahale: ${res['orgMudahaleAdet'] ?? 0} · '
                  'Düzeltme/İndirim: ${res['duzeltmeAdet'] ?? 0}',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                if (res['coolingOffUyarisi'] == true) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    'Cooling-off: Kendi eski yöneticilik döneminizi '
                    'denetleyemezsiniz.',
                    style: TextStyle(color: ctx.appColors.warningText),
                  ),
                ],
                const SizedBox(height: AppSpacing.xs),
                for (final item in items.take(15))
                  Text(
                    '• ${item['islemTipi'] ?? ''} (${item['koleksiyon'] ?? ''})',
                  ),
              ],
            ),
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Kapat'),
            ),
          ],
        ),
      );
    } on ApiException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.userMessage)));
      }
    }
  }

  Future<void> _denetimKarariEkle(BuildContext context, WidgetRef ref) async {
    var tip = 'ibraOnerisi';
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: const Text('Denetim Kurulu Kararı'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: tip,
                decoration: const InputDecoration(labelText: 'Karar Tipi'),
                items: const [
                  DropdownMenuItem(
                    value: 'ibraOnerisi',
                    child: Text('İbra Önerisi'),
                  ),
                  DropdownMenuItem(
                    value: 'sartliIbra',
                    child: Text('Şartlı İbra'),
                  ),
                  DropdownMenuItem(
                    value: 'usulsuzlukTespiti',
                    child: Text('Usulsüzlük Tespiti'),
                  ),
                  DropdownMenuItem(
                    value: 'olaganustuKurulCagrisi',
                    child: Text('Olağanüstü Genel Kurul Çağrısı'),
                  ),
                ],
                onChanged: (v) {
                  if (v != null) setD(() => tip = v);
                },
              ),
              const SizedBox(height: AppSpacing.xs),
              TextField(
                controller: ctrl,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'Açıklama'),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Vazgeç'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Kaydet'),
            ),
          ],
        ),
      ),
    );
    final aciklama = ctrl.text.trim();
    ctrl.dispose();
    if (ok != true || aciklama.length < 5) return;
    try {
      await ref
          .read(apiClientProvider)
          .callRpc(
            'denetciKararKaydet',
            body: <String, dynamic>{
              'yapiId': yapiId,
              'kararTipi': tip,
              'aciklama': aciklama,
            },
          );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Denetim kurulu kararı kaydedildi.')),
        );
      }
    } on ApiException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.userMessage)));
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.appColors;
    final ozetAsync = ref.watch(denetciOzetProvider(yapiId));
    final serhlerAsync = ref.watch(denetimSerhleriProvider(yapiId));
    final pad = AppSpacing.screenPadding(MediaQuery.sizeOf(context).width);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Özet Rapor & Şerhler'),
        actions: [
          IconButton(
            tooltip: 'Maskeli Hareketler',
            icon: const Icon(Icons.receipt_long_outlined),
            onPressed: () async {
              try {
                final res = await ref
                    .read(apiClientProvider)
                    .callRpc(
                      'denetciHareketGetir',
                      body: <String, dynamic>{'yapiId': yapiId},
                    );
                final raw = res['items'];
                final count = raw is List ? raw.length : 0;
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        '$count adet maskeli finans hareketi yüklendi.',
                      ),
                    ),
                  );
                }
              } on ApiException catch (e) {
                if (context.mounted) {
                  ScaffoldMessenger.of(
                    context,
                  ).showSnackBar(SnackBar(content: Text(e.userMessage)));
                }
              }
            },
          ),
          PopupMenuButton<String>(
            tooltip: 'Denetim ve temsilci araçları',
            onSelected: (v) async {
              if (v == 'supheli') {
                _showSupheliIslemler(context, ref);
              } else if (v == 'karar') {
                _denetimKarariEkle(context, ref);
              } else if (v == 'blok_notu') {
                _blokNotuEkle(context, ref);
              } else if (v == 'acil_talep') {
                _blokTalepEkle(context, ref);
              } else if (v == 'denge') {
                _showDengeKontrol(context, ref);
              } else if (v == 'uc_teklif') {
                _showUcTeklifKontrol(context, ref);
              } else if (v == 'donem_rapor') {
                _showDenetciDonemRapor(context, ref);
              } else if (v == 'ozel_hukuk') {
                _openOzelHukukKaydi(context, ref);
              } else if (v == 'tam_ihrac') {
                _showTamVeriIhrac(context, ref);
              } else if (v == 'karar_defteri') {
                _showKararDefteriKontrol(context, ref);
              } else if (v == 'temsilci_oy') {
                _openTemsilciOyu(context, ref);
              } else if (v == 'dava_denetim') {
                _showDavaMasrafDenetim(context, ref);
              } else if (v == 'serh_yanit') {
                _openSerhYanit(context, ref);
              } else if (v == 'personel_sgk') {
                try {
                  final res = await ref
                      .read(apiClientProvider)
                      .callRpc(
                        'denetciPersonelSgkKidemKontrol',
                        body: <String, dynamic>{'yapiId': yapiId},
                      );
                  if (!context.mounted) return;
                  showDialog<void>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: const Text('Personel / SGK / Kıdem Fonu'),
                      content: Text(
                        'Kıdem Fonu Toplam: ${formatKurusTL((res['kidemFonuToplamKurus'] as num?)?.toInt() ?? 0)}\n'
                        'Kıdem Fonu Kalan: ${formatKurusTL((res['kidemFonuKalanKurus'] as num?)?.toInt() ?? 0)}\n'
                        'Personel/SGK Tahakkuk: ${res['personelSgkTahakkukSayisi'] ?? 0}\n'
                        'İzin Kaydı: ${res['personelIzinKaydiSayisi'] ?? 0}',
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(ctx),
                          child: const Text('Kapat'),
                        ),
                      ],
                    ),
                  );
                } on ApiException catch (e) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(
                      context,
                    ).showSnackBar(SnackBar(content: Text(e.userMessage)));
                  }
                }
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: 'personel_sgk',
                child: Text('Personel / SGK / Kıdem Kontrolü'),
              ),
              PopupMenuItem(
                value: 'dava_denetim',
                child: Text('Dava Masraf & Devir Uyum'),
              ),
              PopupMenuItem(
                value: 'serh_yanit',
                child: Text('Denetim Şerhine Yanıt / Kapat'),
              ),
              PopupMenuItem(
                value: 'karar_defteri',
                child: Text('Karar Defteri Kontrolü'),
              ),
              PopupMenuItem(
                value: 'temsilci_oy',
                child: Text('Temsilciler Kurulu Oyu'),
              ),
              PopupMenuItem(
                value: 'uc_teklif',
                child: Text('3 Teklif Kuralı Kontrolü'),
              ),
              PopupMenuItem(
                value: 'donem_rapor',
                child: Text('6 Aylık Denetim Raporu'),
              ),
              PopupMenuItem(
                value: 'ozel_hukuk',
                child: Text('Özel Hukuk / Kriz Kaydı'),
              ),
              PopupMenuItem(
                value: 'tam_ihrac',
                child: Text('Tam Veri Dışa Aktar (Açık Format)'),
              ),
              PopupMenuItem(
                value: 'denge',
                child: Text('Bağımsız Denge & Belgesiz Gider'),
              ),
              PopupMenuItem(
                value: 'supheli',
                child: Text('Şüpheli / kendiIslemiMi'),
              ),
              PopupMenuItem(
                value: 'karar',
                child: Text('Denetim Kurulu Kararı'),
              ),
              PopupMenuItem(
                value: 'blok_notu',
                child: Text('Blok Notu / İhtiyaç Bildir'),
              ),
              PopupMenuItem(
                value: 'acil_talep',
                child: Text('Blok Acil / Ortak Alan Talebi'),
              ),
            ],
          ),
        ],
      ),
      body: SafeArea(
        child: ozetAsync.when(
          loading: () => const AppLoadingSkeleton(itemCount: 3),
          error: (err, _) => AppErrorState(
            error: err,
            onRetry: () => ref.invalidate(denetciOzetProvider(yapiId)),
          ),
          data: (ozet) {
            final cuzdanlar = (ozet['cuzdanOzetleri'] as List?) ?? const [];
            return ListView(
              padding: EdgeInsets.all(pad),
              children: [
                RolBilgiBandi.denetci(
                  onSerhEkle: () => _denetimKarariEkle(context, ref),
                ),
                const SizedBox(height: AppSpacing.md),
                Card(
                  child: Padding(
                    padding: AppSpacing.cardPadding,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Kasadaki Gerçek Para',
                          style: AppTypography.meta(c.secondaryText),
                        ),
                        Text(
                          formatKurusTL(
                            (ozet['kasaBankaToplamKurus'] as num?)?.toInt() ??
                                0,
                          ),
                          style: AppTypography.kpi(c.brandText),
                        ),
                        const Divider(),
                        for (final w
                            in cuzdanlar.whereType<Map<String, dynamic>>())
                          Text(
                            '${w['gorunenAd']}: ${formatKurusTL((w['bakiyeKurus'] as num?)?.toInt() ?? 0)}',
                            style: AppTypography.body(c.secondaryText),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  'Denetim Şerhleri',
                  style: AppTypography.cardTitle(c.brandText),
                ),
                const SizedBox(height: AppSpacing.xs),
                serhlerAsync.maybeWhen(
                  data: (list) => list.isEmpty
                      ? const AppEmptyState(
                          title: 'Henüz denetim şerhi yok.',
                          description:
                              'Denetçi notları ve tespitleri burada listelenir.',
                          icon: Icons.fact_check_outlined,
                        )
                      : Column(
                          children: [
                            for (final s in list) ...[
                              Card(
                                child: Padding(
                                  padding: AppSpacing.cardPadding,
                                  child: Text(
                                    (s['not_metni'] as String?) ?? '',
                                    style: AppTypography.body(c.brandText),
                                  ),
                                ),
                              ),
                              const SizedBox(height: AppSpacing.xs),
                            ],
                          ],
                        ),
                  orElse: () => const SizedBox.shrink(),
                ),
              ],
            );
          },
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _serhEkle(context, ref),
        icon: const Icon(Icons.note_add_outlined),
        label: const Text('Şerh Ekle'),
      ),
    );
  }
}

/// `/tedarikci` — Tedarikçiye atanan işler portalı.
class TedarikciPortalPage extends ConsumerWidget {
  const TedarikciPortalPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.appColors;
    final asyncList = ref.watch(tedarikciIsleriProvider);
    final pad = AppSpacing.screenPadding(MediaQuery.sizeOf(context).width);

    return Scaffold(
      appBar: AppBar(title: const Text('Tedarikçi Portalı')),
      body: SafeArea(
        child: asyncList.when(
          loading: () => const AppLoadingSkeleton(itemCount: 3),
          error: (err, _) => AppErrorState(
            error: err,
            onRetry: () => ref.invalidate(tedarikciIsleriProvider),
          ),
          data: (list) {
            if (list.isEmpty) {
              return const AppEmptyState(
                title: 'Size atanmış iş bulunmuyor.',
                description:
                    'Yönetici tarafından atanan bakım ve arıza talepleri burada görünür.',
                icon: Icons.build_outlined,
              );
            }
            return ListView.separated(
              padding: EdgeInsets.all(pad),
              itemCount: list.length,
              separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
              itemBuilder: (_, i) {
                final item = list[i];
                return Card(
                  child: Padding(
                    padding: AppSpacing.cardPadding,
                    child: Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.xxs,
                      alignment: WrapAlignment.spaceBetween,
                      children: [
                        Text(
                          (item['baslik'] as String?) ?? 'İş',
                          style: AppTypography.body(
                            c.brandText,
                            weight: FontWeight.w600,
                          ),
                        ),
                        AppStatusChip(
                          label: (item['durum'] as String?) ?? 'acik',
                          tone: AppStatusTone.info,
                        ),
                      ],
                    ),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}
