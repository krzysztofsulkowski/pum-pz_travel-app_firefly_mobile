import 'dart:convert';

import 'package:firefly_mobile/core/session/session_tokens.dart';

SessionTokens testTokens({
  bool expired = false,
  String refresh = 'saved-refresh',
}) {
  final expiry = DateTime.now().toUtc().add(Duration(hours: expired ? -1 : 1));
  final payload = base64Url
      .encode(
        utf8.encode(
          jsonEncode({
            'exp': expiry.millisecondsSinceEpoch ~/ 1000,
            'jti': refresh,
          }),
        ),
      )
      .replaceAll('=', '');
  return SessionTokens(
    accessToken: 'eyJhbGciOiJIUzI1NiJ9.$payload.signature',
    refreshToken: refresh,
  );
}
