import 'dart:convert';

import 'package:bizim_blok/core/network/api_client.dart';
import 'package:bizim_blok/core/network/api_error_codes.dart';
import 'package:bizim_blok/core/network/api_models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  group('ApiClient envelope & headers', () {
    test(
      'sends X-App-Version, Authorization, and auto idempotencyKey',
      () async {
        late http.Request captured;
        final client = ApiClient(
          baseUrl: 'https://example.supabase.co/functions/v1',
          appVersion: '1.0.0',
          tokenProvider: () async => 'jwt-token',
          httpClient: MockClient((request) async {
            captured = request;
            return http.Response(
              jsonEncode(<String, dynamic>{'ok': true, 'tahakkukId': 't-1'}),
              200,
            );
          }),
        );

        final res = await client.callRpc(
          'tahakkukOlustur',
          body: <String, dynamic>{'tutarKurus': 100000},
          mutasyonMu: true,
        );

        expect(res['tahakkukId'], 't-1');
        expect(
          captured.url.toString(),
          'https://example.supabase.co/functions/v1/rpc/tahakkukOlustur',
        );
        expect(captured.headers['X-App-Version'], '1.0.0');
        expect(captured.headers['Authorization'], 'Bearer jwt-token');

        final body = jsonDecode(captured.body) as Map<String, dynamic>;
        expect(body['idempotencyKey'], isA<String>());
        expect((body['idempotencyKey'] as String).isNotEmpty, isTrue);
      },
    );

    test('triggers onUpdateRequired on 426 GUNCELLEME_GEREKLI', () async {
      var updateTriggered = false;
      final client = ApiClient(
        baseUrl: 'https://example.supabase.co/functions/v1',
        appVersion: '0.9.0',
        onUpdateRequired: () => updateTriggered = true,
        httpClient: MockClient((_) async {
          return http.Response(
            jsonEncode(<String, dynamic>{
              'ok': false,
              'code': ApiErrorCodes.guncellemeGerekli,
            }),
            426,
          );
        }),
      );

      await expectLater(
        () => client.callRpc('ping'),
        throwsA(
          isA<ApiException>()
              .having((e) => e.isUpdateRequired, 'isUpdateRequired', isTrue)
              .having(
                (e) => e.userMessage,
                'userMessage',
                'Devam etmek için uygulamayı güncelleyin.',
              ),
        ),
      );
      expect(updateTriggered, isTrue);
    });

    test('parses CursorPage responses correctly', () async {
      final client = ApiClient(
        baseUrl: 'https://example.supabase.co/functions/v1',
        appVersion: '1.0.0',
        httpClient: MockClient((_) async {
          return http.Response(
            jsonEncode(<String, dynamic>{
              'ok': true,
              'items': <Map<String, dynamic>>[
                <String, dynamic>{'id': '1'},
                <String, dynamic>{'id': '2'},
              ],
              'nextCursor': 'abc',
              'hasMore': true,
            }),
            200,
          );
        }),
      );

      final page = await client.callListRpc<String>(
        'listele',
        itemParser: (json) => json['id'] as String,
      );
      expect(page.items, <String>['1', '2']);
      expect(page.nextCursor, 'abc');
      expect(page.hasMore, isTrue);
    });
  });
}
