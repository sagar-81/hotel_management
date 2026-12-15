import 'package:flutter/foundation.dart';

/// Supported runtime environments.
enum Environment { dev, prod }

/// Environment-specific configuration loaded from compile-time `--dart-define`
/// values. Never store secrets, API keys, or credentials in source code.
class EnvConfig {
  const EnvConfig({
    required this.environment,
    required this.apiBaseUrl,
    required this.enableLogging,
  });

  factory EnvConfig.fromEnvironment() {
    const envName = String.fromEnvironment('ENV', defaultValue: 'dev');
    final environment = envName.toLowerCase() == 'prod'
        ? Environment.prod
        : Environment.dev;

    const customBaseUrl = String.fromEnvironment('API_BASE_URL');
    final webHost = (kIsWeb && Uri.base.host.isNotEmpty)
        ? Uri.base.host
        : 'localhost';
    final devHost = kIsWeb ? webHost : '192.168.31.19';
    final defaultBaseUrl = environment == Environment.prod
        ? 'https://api.hotelflow.example.com/v1'
        : 'http://$devHost:3000/api/v1';

    return EnvConfig(
      environment: environment,
      apiBaseUrl: customBaseUrl.isNotEmpty ? customBaseUrl : defaultBaseUrl,
      enableLogging: environment == Environment.dev,
    );
  }

  final Environment environment;
  final String apiBaseUrl;
  final bool enableLogging;

  bool get isDev => environment == Environment.dev;
  bool get isProd => environment == Environment.prod;
}
