import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Merkezi istemci hata raporlama yardımcısı.
/// Canlıya (`prod`) çıkarken `SENTRY_DSN` ile Sentry/Crashlytics bağlantısı
/// bu tek noktadan takılır (`AGENTS.md` Kural 16).
class AppErrorReporter {
  AppErrorReporter._();

  static void recordFlutterError(FlutterErrorDetails details) {
    FlutterError.presentError(details);
    debugPrint(
      '[FLUTTER_ERROR] ${details.exceptionAsString()}\n'
      '${details.stack ?? ''}',
    );
  }

  static void recordError(
    Object error,
    StackTrace? stackTrace, {
    String source = 'app',
    String? requestId,
  }) {
    final refSuffix = (requestId != null && requestId.isNotEmpty)
        ? ' [requestId=$requestId]'
        : '';
    debugPrint('[ERROR][$source]$refSuffix $error\n${stackTrace ?? ''}');
  }
}

/// Tüm başarısız Riverpod provider çağrılarını merkezi olarak loglar.
final class AppProviderObserver extends ProviderObserver {
  @override
  void providerDidFail(
    ProviderObserverContext context,
    Object error,
    StackTrace stackTrace,
  ) {
    AppErrorReporter.recordError(
      error,
      stackTrace,
      source:
          'provider:${context.provider.name ?? context.provider.runtimeType}',
    );
  }
}
