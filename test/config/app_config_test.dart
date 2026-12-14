import 'package:firefly_mobile/core/config/app_config.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('trusts only the configured API origin and path', () {
    final config = AppConfig(apiBaseUrl: 'https://firefly.test/api/');
    expect(
      config.trusts(Uri.parse('https://firefly.test/api/profile/me')),
      isTrue,
    );
    for (final url in [
      'https://other.test/api/profile/me',
      'http://firefly.test/api/profile/me',
      'https://firefly.test:8443/api/profile/me',
      'https://firefly.test/api-other/profile',
      'https://firefly.test/profile/me',
      'https://firefly.test/api/../admin',
      'https://firefly.test/api/%2e%2e/admin',
      'https://firefly.test/api/a%2f..%2f..%2fadmin',
      'https://firefly.test/api/%252e%252e/admin',
      'https://user@firefly.test/api/profile/me',
    ]) {
      expect(config.trusts(Uri.parse(url)), isFalse, reason: url);
    }
  });

  test('requires HTTPS outside the local debug configuration', () {
    for (final url in [
      '',
      '/api/',
      'http://10.0.2.2:5140/api/',
      'https://firefly.test/',
      'https://firefly.test/api/?token=value',
      'https://firefly.test/api/#fragment',
      'https://user:password@firefly.test/api/',
    ]) {
      expect(() => AppConfig(apiBaseUrl: url), throwsFormatException);
    }
    expect(
      AppConfig(
        apiBaseUrl: 'http://10.0.2.2:5140/api/',
        allowLocalHttp: true,
      ).apiBaseUri.host,
      '10.0.2.2',
    );
    expect(
      () => AppConfig(
        apiBaseUrl: 'http://remote.test/api/',
        allowLocalHttp: true,
      ),
      throwsFormatException,
    );
  });
}
