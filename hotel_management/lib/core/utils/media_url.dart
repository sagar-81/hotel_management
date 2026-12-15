import 'package:hotel_management/app/di/injection_container.dart';
import 'package:hotel_management/core/constants/env_config.dart';

/// Resolves relative `/uploads/...` paths and rewrites `localhost` / `127.0.0.1`
/// upload URLs to the active `EnvConfig.apiBaseUrl` host so images uploaded on
/// a laptop also load on real mobile devices over Wi-Fi / LAN.
String resolveMediaUrl(String? rawUrl) {
  final trimmed = rawUrl?.trim() ?? '';
  if (trimmed.isEmpty) return '';

  String origin = 'http://localhost:3000';
  try {
    final apiUri = Uri.tryParse(sl<EnvConfig>().apiBaseUrl);
    if (apiUri != null && apiUri.hasScheme && apiUri.host.isNotEmpty) {
      final portPart = apiUri.hasPort ? ':${apiUri.port}' : '';
      origin = '${apiUri.scheme}://${apiUri.host}$portPart';
    }
  } catch (_) {}

  if (trimmed.startsWith('/')) {
    return '$origin$trimmed';
  }

  final parsed = Uri.tryParse(trimmed);
  if (parsed != null &&
      (parsed.host == 'localhost' || parsed.host == '127.0.0.1') &&
      parsed.path.startsWith('/uploads/')) {
    final query = parsed.hasQuery ? '?${parsed.query}' : '';
    return '$origin${parsed.path}$query';
  }

  return trimmed;
}

List<String> resolveMediaUrlList(dynamic rawList) {
  if (rawList is! List) return const [];
  return rawList
      .map((e) => resolveMediaUrl(e?.toString()))
      .where((e) => e.isNotEmpty)
      .toList();
}
