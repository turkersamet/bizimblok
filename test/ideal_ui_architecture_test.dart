import 'package:bizim_blok/core/theme/app_theme.dart';
import 'package:bizim_blok/core/widgets/app_shell.dart';
import 'package:bizim_blok/core/widgets/canli_dagitim_onizleme.dart';
import 'package:bizim_blok/core/widgets/otomatik_surec_takvim_karti.dart';
import 'package:bizim_blok/core/widgets/rol_bilgi_bandi.dart';
import 'package:bizim_blok/core/widgets/yumusak_karar_alani.dart';
import 'package:bizim_blok/features/finans/models/finans_models.dart';
import 'package:bizim_blok/features/finans/widgets/bakiye_hero_karti.dart';
import 'package:bizim_blok/features/finans/widgets/banka_eslestirme_karti.dart';
import 'package:bizim_blok/features/finans/widgets/finans_kartlari.dart';
import 'package:bizim_blok/features/finans/widgets/komuta_grafik_kartlari.dart';
import 'package:bizim_blok/features/odeme/widgets/dekont_inceleme_karti.dart';
import 'package:bizim_blok/features/operasyon/widgets/operasyon_kartlari.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _wrapMobile2x(Widget child) {
  return MaterialApp(
    theme: AppTheme.light(),
    darkTheme: AppTheme.dark(),
    home: MediaQuery(
      data: const MediaQueryData(
        size: Size(390, 844),
        textScaler: TextScaler.linear(2.0),
      ),
      child: Scaffold(
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(12),
          child: child,
        ),
      ),
    ),
  );
}

void main() {
  testWidgets(
    'BakiyeHeroKarti teknik genel cuzdanini gizler ve toplamdan cikarir',
    (tester) async {
      final cuzdanlar = [
        const Cuzdan(
          id: 'cz_banka_1',
          yapiId: 'y1',
          tip: 'banka',
          tur: 'varlik',
          fonTuru: 'isletme',
          gorunenAd: 'Ziraat Bankasi',
          guncelBakiyeKurus: 100000,
        ),
        const Cuzdan(
          id: 'cz_nakit_1',
          yapiId: 'y1',
          tip: 'nakit',
          tur: 'varlik',
          fonTuru: 'isletme',
          gorunenAd: 'Kasa Nakit',
          guncelBakiyeKurus: 50000,
        ),
        const Cuzdan(
          id: 'genel_y1',
          yapiId: 'y1',
          tip: 'genel',
          tur: 'varlik',
          fonTuru: 'isletme',
          gorunenAd: 'genel',
          guncelBakiyeKurus: 9999900,
        ),
      ];

      await tester.pumpWidget(
        _wrapMobile2x(BakiyeHeroKarti(cuzdanlar: cuzdanlar)),
      );
      expect(find.textContaining('1.500,00'), findsOneWidget);
      expect(find.textContaining('99.999,00'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('TahakkukKarti kismi ilerleme cubugu ve Detayi Goster calisir', (
    tester,
  ) async {
    final tahakkuk = Tahakkuk(
      id: 't1',
      yapiId: 'y1',
      kaynakId: 'y1',
      kaynakAdi: 'Yapi',
      hedefId: 'b4',
      hedefAdi: 'Daire 4',
      tutarKurus: 200000,
      guncelAnaparaKurus: 80000,
      guncelBakiyeKurus: 80000,
      kategori: 'Aidat',
      kategoriKodu: 'aidat',
      aciklama: 'Ocak 2027 Aidati',
      zamani: DateTime(2027, 1, 1),
      aktifMi: true,
      tersKayitMi: false,
      tersKayitlaKapatildiMi: false,
      acilisDevriMi: false,
      butceDisiMi: false,
    );

    await tester.pumpWidget(
      _wrapMobile2x(
        TahakkukKarti(
          tahakkuk: tahakkuk,
          onTahsilEt: () {},
          onWhatsApp: () {},
          onTersKayit: () {},
        ),
      ),
    );
    expect(find.text('Kısmi'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    await tester.tap(find.text('Detayı Göster'));
    await tester.pumpAndSettle();
    expect(find.text('Düzelt / Geri Al'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('DekontIncelemeKarti hazir ret gerekcesi ile reddetmeyi acar', (
    tester,
  ) async {
    String? retNedeni;
    await tester.pumpWidget(
      _wrapMobile2x(
        DekontIncelemeKarti(
          gonderenAdi: 'Ahmet Y.',
          bolumEtiketi: 'A Blok - Daire 4',
          tutarKurus: 150000,
          hedefCuzdanAdi: 'Ziraat',
          mukerrerUyarisi: true,
          onOnayla: () {},
          onReddet: (g) => retNedeni = g,
        ),
      ),
    );
    await tester.ensureVisible(find.text('Okunaksız'));
    await tester.tap(find.text('Okunaksız'));
    await tester.pump();
    await tester.ensureVisible(find.text('Gerekçeyle Reddet'));
    await tester.tap(find.text('Gerekçeyle Reddet'));
    await tester.pump();
    expect(retNedeni, 'Okunaksız');
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Tum yeni kartlar ve rol bantlari 390x844 ve 2.0x olcekte tasmasiz',
    (tester) async {
      await tester.pumpWidget(
        _wrapMobile2x(
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              RolBilgiBandi.hariciBlok(),
              const SizedBox(height: 8),
              RolBilgiBandi.eskiYonetici(donemMetni: '2025'),
              const SizedBox(height: 8),
              RolBilgiBandi.denetci(coolingOff: true, onSerhEkle: () {}),
              const SizedBox(height: 8),
              RolBilgiBandi.breakGlass(kalanSure: '14 dk', onSonlandir: () {}),
              const SizedBox(height: 8),
              const TahsilatOraniKarti(
                yuzde: 78,
                borcsuzBolumSayisi: 39,
                toplamBolumSayisi: 50,
              ),
              const SizedBox(height: 8),
              const AlacakYaslandirmaSeridi(
                gun1_30Kurus: 10000,
                gun31_60Kurus: 20000,
                gun61_90Kurus: 30000,
                gun90PlusKurus: 40000,
              ),
              const SizedBox(height: 8),
              const ButceGerceklesenKarti(
                kalemler: [
                  {
                    'kategori': 'Elektrik',
                    'planlananKurus': 100000,
                    'gerceklesenKurus': 92000,
                    'yuzde': 92,
                  },
                ],
              ),
              const SizedBox(height: 8),
              const NakitAkisTahminKarti(
                aylar: [
                  {
                    'ayEtiketi': '01/2027',
                    'beklenenGelirKurus': 500000,
                    'beklenenGiderKurus': 320000,
                  },
                ],
              ),
              const SizedBox(height: 8),
              const OtomatikSurecTakvimKarti(
                ogeler: [
                  OtomatikSurecOgesi(
                    baslik: 'Asansör bakımı',
                    kalanGun: 12,
                    tur: 'sozlesme',
                    degiskenTutarliMi: true,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              BankaEslestirmeKarti(
                aciklama: 'AHMET YILMAZ AIDAT',
                tarih: DateTime(2027, 1, 5),
                tutarKurus: 150000,
                oneriEtiketi: 'Daire 7',
                guvenYuzdesi: 94,
                onOnayla: () {},
                onFarkliSec: () {},
                onYokSay: () {},
              ),
              const SizedBox(height: 8),
              const TalepKarti(
                baslik: 'Asansör arızası',
                kategori: 'arıza',
                oncelik: 'acil',
                durum: 'islemde',
                fotoSayisi: 2,
              ),
              const SizedBox(height: 8),
              DavaKarti(
                borcluEtiketi: 'Daire 9',
                asama: 'icra',
                takipTutariKurus: 450000,
                onPdfIndir: () {},
              ),
              const SizedBox(height: 8),
              GenelKurulKarti(
                baslik: '2027 Olağan Genel Kurul',
                birinciTarih: DateTime(2027, 1, 20, 19, 0),
                hazirunYuzdesi: 62,
                yeterSayiYuzdesi: 51,
                vekaletSayisi: 4,
                kararSayisi: 6,
              ),
              const SizedBox(height: 8),
              DenetimFarkKarti(
                tarih: DateTime(2027, 1, 10, 10, 30),
                aktorEtiketi: 'Yönetici',
                islemTipi: 'faizIndirimi',
                eskiDeger: '1.200,00 TL',
                yeniDeger: '900,00 TL',
                kendiIslemiMi: true,
                onSerhEkle: () {},
              ),
            ],
          ),
        ),
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('AppShell offline bandi ve gelismis grup calisir', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: MediaQuery(
          data: const MediaQueryData(size: Size(1200, 800)),
          child: AppShell(
            isOffline: true,
            title: 'Güneş Sitesi',
            items: const [
              AppNavItem(
                label: 'Özet',
                icon: Icons.dashboard_outlined,
                selectedIcon: Icons.dashboard,
                route: '/a',
              ),
              AppNavItem(
                label: 'Dava & İcra',
                icon: Icons.gavel_outlined,
                selectedIcon: Icons.gavel,
                route: '/b',
                advanced: true,
              ),
            ],
            selectedIndex: 0,
            onSelect: (_) {},
            body: const Center(child: Text('İçerik')),
          ),
        ),
      ),
    );
    expect(find.textContaining('Çevrimdışısınız'), findsOneWidget);
    expect(find.text('Gelişmiş'), findsOneWidget);
    expect(find.text('Dava & İcra'), findsNothing);
    await tester.tap(find.text('Gelişmiş'));
    await tester.pumpAndSettle();
    expect(find.text('Dava & İcra'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'CanliDagitimOnizlemeKarti ve YumusakKararAlani 390x844 ve 2.0x tasmasiz',
    (tester) async {
      await tester.pumpWidget(
        _wrapMobile2x(
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const CanliDagitimOnizlemeKarti(
                toplamTutarKurus: 10000,
                bolumEtiketleri: ['Daire 1', 'Daire 2', 'Daire 3'],
              ),
              const SizedBox(height: 8),
              YumusakKararAlani(seciliKararId: null, onKararBagla: () {}),
            ],
          ),
        ),
      );
      expect(find.textContaining('En Büyük Kalan farkı'), findsOneWidget);
      expect(find.text('Kararsız Kaydedilecek'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
