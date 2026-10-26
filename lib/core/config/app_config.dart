import 'package:flutter/foundation.dart';

enum AppEnvironment { local, dev, staging, production }

class AppConfig {
  const AppConfig({
    required this.apiBaseUrl,
    required this.environment,
    this.sentryDsn = _defaultSentryDsn,
  });

  final String apiBaseUrl;
  final AppEnvironment environment;
  final String sentryDsn;

  static const String _defaultSentryDsn = '';

  static const String _apiBaseUrlDefine = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://api-dev.durvaecoware.com',
  );

  static const String _environmentDefine = String.fromEnvironment(
    'APP_ENV',
    defaultValue: 'dev',
  );

  static const String _sentryDsnDefine = String.fromEnvironment(
    'SENTRY_DSN',
    defaultValue: _defaultSentryDsn,
  );

  factory AppConfig.fromEnvironment() {
    String effectiveBaseUrl = _apiBaseUrlDefine;
    if (kIsWeb && kDebugMode && _apiBaseUrlDefine == 'https://api-dev.durvaecoware.com') {
      effectiveBaseUrl = 'http://localhost:8081';
    }

    final uri = Uri.tryParse(effectiveBaseUrl);
    if (uri == null ||
        !uri.hasScheme ||
        !(uri.isScheme('http') || uri.isScheme('https'))) {
      throw ArgumentError(
        'Invalid API_BASE_URL "$effectiveBaseUrl". Provide an absolute http(s) URL '
        'via --dart-define=API_BASE_URL=...',
      );
    }
    return AppConfig(
      apiBaseUrl: effectiveBaseUrl,
      environment: _parseEnvironment(_environmentDefine),
      sentryDsn: _sentryDsnDefine,
    );
  }

  static AppEnvironment _parseEnvironment(String value) {
    switch (value.toLowerCase()) {
      case 'dev':
        return AppEnvironment.dev;
      case 'staging':
        return AppEnvironment.staging;
      case 'production':
      case 'prod':
        return AppEnvironment.production;
      case 'local':
      default:
        return AppEnvironment.local;
    }
  }
}
