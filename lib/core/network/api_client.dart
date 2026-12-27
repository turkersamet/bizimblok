import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:uuid/uuid.dart';

import '../logging/app_error_reporter.dart';
import 'api_error_codes.dart';
import 'api_models.dart';

typedef AccessTokenProvider = Future<String?> Function();

/// Standart `/v1/` Edge Function / RPC istemci zarfı.
///
/// - Tüm isteklerde `X-App-Version` başlığını gönderir.
/// - `426 GUNCELLEME_GEREKLI` yanıtında `onUpdateRequired` tetikler.
/// - `503 BAKIM_MODU` yanıtında `onMaintenanceMode` tetikler.
/// - Mutasyonlarda `idempotencyKey` (UUID v4) üretir veya verilen anahtarı korur.
/// - Varsayılan dış HTTP timeout süresi: `10 saniye`.
class ApiClient {
  ApiClient({
    required this.baseUrl,
    required this.appVersion,
    this.tokenProvider,
    this.onUpdateRequired,
    this.onMaintenanceMode,
    this.timeout = const Duration(seconds: 10),
    http.Client? httpClient,
    Uuid? uuid,
  }) : _httpClient = httpClient ?? http.Client(),
       _uuid = uuid ?? const Uuid();

  final String baseUrl;
  final String appVersion;
  final AccessTokenProvider? tokenProvider;
  final void Function()? onUpdateRequired;
  final void Function()? onMaintenanceMode;
  final Duration timeout;

  final http.Client _httpClient;
  final Uuid _uuid;

  /// Form açılışında veya mutasyon başında benzersiz `idempotencyKey` üretir.
  String generateIdempotencyKey() => _uuid.v4();

  /// `POST /v1/rpc/{rpcAdi}` çağrısı yapar.
  /// `mutasyonMu == true` ise `idempotencyKey` yoksa otomatik üretip gövdeye ekler.
  Future<Map<String, dynamic>> callRpc(
    String rpcAdi, {
    Map<String, dynamic> body = const <String, dynamic>{},
    bool mutasyonMu = false,
    String? idempotencyKey,
  }) async {
    final normalizedBase = baseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    final uri = Uri.parse('$normalizedBase/rpc/$rpcAdi');

    final payload = Map<String, dynamic>.from(body);
    if (mutasyonMu) {
      payload['idempotencyKey'] =
          idempotencyKey ??
          payload['idempotencyKey'] ??
          generateIdempotencyKey();
    }

    final headers = <String, String>{
      'Content-Type': 'application/json; charset=utf-8',
      'Accept': 'application/json',
      'X-App-Version': appVersion,
    };

    final token = await tokenProvider?.call();
    if (token != null && token.isNotEmpty) {
      headers['Authorization'] = 'Bearer $token';
    }

    http.Response response;
    try {
      response = await _httpClient
          .post(uri, headers: headers, body: jsonEncode(payload))
          .timeout(timeout);
    } on TimeoutException catch (e, st) {
      AppErrorReporter.recordError(e, st, source: 'api_client.timeout:$rpcAdi');
      throw const ApiException(
        code: ApiErrorCodes.agZamanAsimi,
        statusCode: 504,
      );
    } catch (e, st) {
      AppErrorReporter.recordError(e, st, source: 'api_client.network:$rpcAdi');
      throw ApiException(
        code: ApiErrorCodes.agZamanAsimi,
        statusCode: 504,
        serverMessage: 'Ağ hatası: $e',
      );
    }

    return _decodeEnvelope(response);
  }

  /// Keyset cursor sayfalı liste çağrısı.
  Future<CursorPage<T>> callListRpc<T>(
    String rpcAdi, {
    required T Function(Map<String, dynamic>) itemParser,
    int limit = 25,
    String? cursor,
    String? sortBy,
    String? sortDir,
    Map<String, dynamic> filters = const <String, dynamic>{},
  }) async {
    final safeLimit = limit.clamp(1, 100);
    final body = <String, dynamic>{
      ...filters,
      'limit': safeLimit,
      'cursor': ?cursor,
      'sortBy': ?sortBy,
      'sortDir': ?sortDir,
    };
    final json = await callRpc(rpcAdi, body: body);
    return CursorPage<T>.fromJson(json, itemParser);
  }

  Map<String, dynamic> _decodeEnvelope(http.Response response) {
    Map<String, dynamic> decoded = const <String, dynamic>{};
    if (response.body.isNotEmpty) {
      try {
        final raw = jsonDecode(response.body);
        if (raw is Map<String, dynamic>) {
          decoded = raw;
        }
      } catch (e, st) {
        AppErrorReporter.recordError(
          e,
          st,
          source: 'api_client.json_decode:${response.statusCode}',
        );
        decoded = const <String, dynamic>{};
      }
    }

    final status = response.statusCode;

    if (status == 426 || decoded['code'] == ApiErrorCodes.guncellemeGerekli) {
      onUpdateRequired?.call();
      throw ApiException(
        code: ApiErrorCodes.guncellemeGerekli,
        statusCode: 426,
        serverMessage: decoded['message'] as String?,
        requestId: decoded['requestId'] as String?,
      );
    }

    if (status == 503 || decoded['code'] == ApiErrorCodes.bakimModu) {
      onMaintenanceMode?.call();
      throw ApiException(
        code: ApiErrorCodes.bakimModu,
        statusCode: 503,
        serverMessage: decoded['message'] as String?,
        requestId: decoded['requestId'] as String?,
      );
    }

    final ok = decoded['ok'];
    if (status >= 200 && status < 300 && ok != false) {
      return decoded;
    }

    final rawDetails = decoded['details'];
    final code =
        (decoded['code'] as String?) ??
        (status == 401
            ? ApiErrorCodes.kimlikDogrulanmadi
            : status == 403
            ? ApiErrorCodes.yetkiYok
            : status == 404
            ? ApiErrorCodes.kayitBulunamadi
            : status == 429
            ? ApiErrorCodes.rateLimitAsildi
            : ApiErrorCodes.bilinmeyenHata);

    throw ApiException(
      code: code,
      statusCode: status,
      serverMessage: decoded['message'] as String?,
      requestId: decoded['requestId'] as String?,
      details: rawDetails is Map<String, dynamic>
          ? rawDetails
          : const <String, dynamic>{},
    );
  }

  void dispose() => _httpClient.close();
}
