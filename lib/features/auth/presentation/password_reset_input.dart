class PasswordResetInput {
  const PasswordResetInput({required this.token, this.email});

  factory PasswordResetInput.parse(String value) {
    final input = value.trim();
    if (input.isEmpty) throw const FormatException('Missing reset token.');
    final uri = Uri.tryParse(input);
    if (uri != null && uri.hasScheme) {
      if (!{'https', 'http'}.contains(uri.scheme) ||
          !uri.hasAuthority ||
          uri.host.isEmpty ||
          uri.userInfo.isNotEmpty ||
          uri.path != '/reset-password' ||
          uri.hasFragment) {
        throw const FormatException('Invalid reset link.');
      }
      final tokens = uri.queryParametersAll['token'];
      final emails = uri.queryParametersAll['email'];
      if (tokens == null ||
          tokens.length != 1 ||
          tokens.single.trim().isEmpty ||
          emails == null ||
          emails.length != 1 ||
          emails.single.trim().isEmpty) {
        throw const FormatException('Incomplete reset link.');
      }
      return PasswordResetInput(
        token: tokens.single,
        email: emails.single.trim(),
      );
    }
    if (input.contains(RegExp(r'\s')) || input.contains('?')) {
      throw const FormatException('Invalid reset token.');
    }
    return PasswordResetInput(token: input);
  }

  final String token;
  final String? email;
}
