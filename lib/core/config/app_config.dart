import 'package:flutter/foundation.dart';

class AppConfig {
  AppConfig({required String apiBaseUrl, bool allowLocalHttp = false})
    : apiBaseUri = _parse(apiBaseUrl, allowLocalHttp);

  factory AppConfig.fromEnvironment() {
    const configuredUrl = String.fromEnvironment('API_BASE_URL');
    return AppConfig(
      apiBaseUrl: configuredUrl.isEmpty && kDebugMode
          ? 'http://10.0.2.2:5140/api/'
          : configuredUrl,
      allowLocalHttp: kDebugMode,
    );
  }

  final Uri apiBaseUri;

  bool trusts(Uri uri) {
    final path = Uri.decodeComponent(uri.path);
    if (path.contains('\\') ||
        path.contains('%') ||
        path.split('/').any((segment) => segment == '.' || segment == '..')) {
      return false;
    }
    return uri.scheme == apiBaseUri.scheme &&
        uri.host == apiBaseUri.host &&
        uri.port == apiBaseUri.port &&
        uri.userInfo.isEmpty &&
        path.startsWith(apiBaseUri.path);
  }

  static Uri _parse(String value, bool allowLocalHttp) {
    final uri = Uri.tryParse(value);
    const localHosts = {'10.0.2.2', 'localhost', '127.0.0.1'};
    if (uri == null ||
        !uri.hasAuthority ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        uri.hasQuery ||
        uri.hasFragment ||
        !uri.path.endsWith('/api/') ||
        uri.normalizePath().path != uri.path ||
        !(uri.scheme == 'https' ||
            (allowLocalHttp &&
                uri.scheme == 'http' &&
                localHosts.contains(uri.host)))) {
      throw const FormatException(
        'API_BASE_URL must be an HTTPS API address ending in /api/. '
        'Local HTTP is available only in debug builds.',
      );
    }
    return uri;
  }
}
