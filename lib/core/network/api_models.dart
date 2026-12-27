import 'api_error_codes.dart';

/// Sunucudan dönen standart hata zarfı:
/// `{ "ok": false, "code": "...", "message": "...", "requestId": "uuid", "details": {} }`
class ApiException implements Exception {
  const ApiException({
    required this.code,
    required this.statusCode,
    this.serverMessage,
    this.requestId,
    this.details = const <String, dynamic>{},
  });

  final String code;
  final int statusCode;
  final String? serverMessage;
  final String? requestId;
  final Map<String, dynamic> details;

  /// Kullanıcıya gösterilecek Türkçe hata mesajı (varsa kısa `Ref` koduyla).
  String get userMessage {
    final base = ApiErrorCodes.messageFor(code, fallback: serverMessage);
    final req = requestId?.trim();
    if (req == null || req.isEmpty) return base;
    final shortRef = req.length > 8 ? req.substring(0, 8).toUpperCase() : req;
    return '$base (Ref: $shortRef)';
  }

  bool get isUpdateRequired =>
      statusCode == 426 || code == ApiErrorCodes.guncellemeGerekli;

  bool get isMaintenance =>
      statusCode == 503 || code == ApiErrorCodes.bakimModu;

  bool get isUnauthorized =>
      statusCode == 401 || code == ApiErrorCodes.kimlikDogrulanmadi;

  bool get isForbidden => statusCode == 403 || code == ApiErrorCodes.yetkiYok;

  @override
  String toString() =>
      'ApiException(code: $code, status: $statusCode, requestId: $requestId)';
}

/// Standart keyset cursor sayfalama zarfı:
/// `{ "ok": true, "items": [], "nextCursor": string | null, "hasMore": boolean }`
class CursorPage<T> {
  const CursorPage({
    required this.items,
    required this.nextCursor,
    required this.hasMore,
  });

  final List<T> items;
  final String? nextCursor;
  final bool hasMore;

  factory CursorPage.fromJson(
    Map<String, dynamic> json,
    T Function(Map<String, dynamic>) itemParser,
  ) {
    final rawItems = json['items'];
    final parsed = rawItems is List
        ? rawItems
              .whereType<Map<String, dynamic>>()
              .map(itemParser)
              .toList(growable: false)
        : <T>[];
    return CursorPage<T>(
      items: parsed,
      nextCursor: json['nextCursor'] as String?,
      hasMore: json['hasMore'] == true,
    );
  }
}
