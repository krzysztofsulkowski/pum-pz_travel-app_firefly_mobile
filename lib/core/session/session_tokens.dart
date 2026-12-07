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

  Map<String, String> toJson() => {
    'token': accessToken,
    'refreshToken': refreshToken,
  };
}
