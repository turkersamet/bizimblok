/// Uygulama çalışma ortamı.
enum AppEnv {
  dev,
  staging,
  prod;

  static AppEnv fromString(String value) {
    switch (value.toLowerCase().trim()) {
      case 'staging':
        return AppEnv.staging;
      case 'prod':
      case 'production':
        return AppEnv.prod;
      case 'dev':
      case 'development':
      default:
        return AppEnv.dev;
    }
  }
}

/// İstemci (public) ortam değişkenleri.
/// Sunucu gizli anahtarları (SERVICE_ROLE_KEY vb.) istemcide asla tutulmaz.
class AppConfig {
  const AppConfig({
    required this.appEnv,
    required this.appVersion,
    required this.minSupportedVersion,
    required this.supabaseUrl,
    required this.supabaseAnonKey,
    required this.firebaseProjectId,
    required this.firebaseRegion,
    this.sentryDsn = '',
  });

  final AppEnv appEnv;
  final String appVersion;
  final String minSupportedVersion;
  final String supabaseUrl;
  final String supabaseAnonKey;
  final String firebaseProjectId;
  final String firebaseRegion;
  final String sentryDsn;

  /// `--dart-define` / `--dart-define-from-file` ile yapılandırmayı okur.
  factory AppConfig.fromEnvironment() {
    return AppConfig(
      appEnv: AppEnv.fromString(
        const String.fromEnvironment('APP_ENV', defaultValue: 'dev'),
      ),
      appVersion: const String.fromEnvironment(
        'APP_VERSION',
        defaultValue: '1.0.0',
      ),
      minSupportedVersion: const String.fromEnvironment(
        'MIN_SUPPORTED_VERSION',
        defaultValue: '1.0.0',
      ),
      supabaseUrl: const String.fromEnvironment(
        'SUPABASE_URL',
        defaultValue: '',
      ),
      supabaseAnonKey: const String.fromEnvironment(
        'SUPABASE_ANON_KEY',
        defaultValue: '',
      ),
      firebaseProjectId: const String.fromEnvironment(
        'FIREBASE_PROJECT_ID',
        defaultValue: '',
      ),
      firebaseRegion: const String.fromEnvironment(
        'FIREBASE_REGION',
        defaultValue: 'europe-west3',
      ),
      sentryDsn: const String.fromEnvironment('SENTRY_DSN', defaultValue: ''),
    );
  }

  /// Supabase Edge Functions `/v1` kök URL'si.
  String get functionsBaseUrl {
    final trimmed = supabaseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    if (trimmed.isEmpty) return '';
    return '$trimmed/functions/v1';
  }

  bool get isConfigured => supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty;

  /// Basit semver karşılaştırması (`major.minor.patch`).
  /// `appVersion < minSupportedVersion` ise `true` döner.
  bool get isUpdateRequired =>
      compareSemver(appVersion, minSupportedVersion) < 0;

  static int compareSemver(String a, String b) {
    final aParts = _parseSemver(a);
    final bParts = _parseSemver(b);
    for (var i = 0; i < 3; i++) {
      final diff = aParts[i].compareTo(bParts[i]);
      if (diff != 0) return diff;
    }
    return 0;
  }

  static List<int> _parseSemver(String version) {
    final cleaned = version.split(RegExp(r'[-+]')).first.trim();
    final raw = cleaned.split('.');
    return List<int>.generate(
      3,
      (i) => i < raw.length ? (int.tryParse(raw[i]) ?? 0) : 0,
    );
  }
}
