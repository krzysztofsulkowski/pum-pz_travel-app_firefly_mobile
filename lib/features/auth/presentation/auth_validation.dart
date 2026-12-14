abstract final class AuthValidation {
  static String? email(String? value) {
    final email = value?.trim() ?? '';
    if (email.isEmpty) return 'Podaj adres e-mail.';
    if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email)) {
      return 'Podaj poprawny adres e-mail.';
    }
    return null;
  }

  static String? username(String? value) {
    final name = value?.trim() ?? '';
    if (name.length < 3 || name.length > 50) {
      return 'Nazwa użytkownika musi mieć od 3 do 50 znaków.';
    }
    if (!RegExp(r'^[a-zA-Z0-9\-._@+]+$').hasMatch(name)) {
      return 'Użyj liter a–z, cyfr lub znaków - . _ @ +.';
    }
    return null;
  }

  static String? loginPassword(String? value) =>
      value == null || value.isEmpty ? 'Podaj hasło.' : null;

  static String? registrationPassword(String? value) {
    final password = value ?? '';
    if (password.length < 8 ||
        !RegExp('[a-z]').hasMatch(password) ||
        !RegExp('[A-Z]').hasMatch(password) ||
        !RegExp('[0-9]').hasMatch(password) ||
        !RegExp(r'[^a-zA-Z0-9]').hasMatch(password)) {
      return 'Hasło: minimum 8 znaków, mała i wielka litera, cyfra oraz znak specjalny.';
    }
    return null;
  }
}
