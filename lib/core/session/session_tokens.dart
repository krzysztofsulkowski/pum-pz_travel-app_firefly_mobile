import 'dart:convert';

class SessionTokens {
  SessionTokens({required this.accessToken, required this.refreshToken}) {
    if (accessToken.trim().isEmpty || refreshToken.trim().isEmpty) {
      throw const FormatException('Both session tokens are required.');
    }
  }

  factory SessionTokens.fromJson(Map<String, dynamic> json) {
    final accessToken = json['token'];
    final refreshToken = json['refreshToken'];
    if (accessToken is! String || refreshToken is! String) {
      throw const FormatException('Invalid session data.');
    }
    return SessionTokens(accessToken: accessToken, refreshToken: refreshToken);
  }

  final String accessToken;
  final String refreshToken;

  bool isAccessTokenValid(DateTime now) {
    try {
      final parts = accessToken.split('.');
      if (parts.length != 3 || parts.any((part) => part.isEmpty)) return false;
      final payload = jsonDecode(
        utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))),
      );
      if (payload is! Map<String, dynamic>) return false;
      final expiry = payload['exp'];
      final notBefore = payload['nbf'];
      final seconds = now.toUtc().millisecondsSinceEpoch / 1000;
      return expiry is num &&
          expiry.isFinite &&
          expiry > seconds + 30 &&
          (notBefore == null || (notBefore is num && notBefore <= seconds));
    } on FormatException {
      return false;
    }
  }

  Map<String, String> toJson() => {
    'token': accessToken,
    'refreshToken': refreshToken,
  };
}
