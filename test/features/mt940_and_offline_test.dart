import 'package:bizim_blok/core/network/offline_queue_service.dart';
import 'package:bizim_blok/features/finans/services/mt940_parser.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Mt940Parser', () {
    test('parses :61: and :86: lines into accurate kurus & direction', () {
      const sample = '''
:20:STATEMENT
:61:2612151215C1250,50NTRFNONREF
:86:DAIRE 5 ARALIK AIDAT
:61:2612161216D400,00NTRFNONREF
:86:ELEKTRIK FATURASI
''';
      final items = Mt940Parser.parse(sample);
      expect(items.length, 2);
      expect(items[0].tarih, '2026-12-15');
      expect(items[0].yon, 'C');
      expect(items[0].tutarKurus, 125050);
      expect(items[0].aciklama, 'DAIRE 5 ARALIK AIDAT');
      expect(items[0].imza.length, 16);
      expect(items[1].yon, 'D');
      expect(items[1].tutarKurus, 40000);
    });
  });

  group('OfflineQueueService', () {
    test('deduplicates by idempotencyKey and flushes cleanly', () async {
      final q = OfflineQueueService();
      const rec = OfflineKuyrukKaydi(
        idempotencyKey: 'k-1',
        rpcAdi: 'talepOlustur',
        body: <String, dynamic>{'baslik': 'Lamba'},
        olusturulmaIso: '2026-12-28T00:00:00Z',
      );
      expect(q.enqueue(rec), isTrue);
      expect(q.enqueue(rec), isFalse);

      final raw = q.serialize();
      final q2 = OfflineQueueService()..restore(raw);
      expect(q2.items.length, 1);

      final sent = await q2.flush((_) async {});
      expect(sent, 1);
      expect(q2.items, isEmpty);
    });
  });
}
