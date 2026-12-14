import 'package:firefly_mobile/features/auth/presentation/auth_validation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('validates email and Identity username constraints', () {
    expect(AuthValidation.email(' user+tag@example.com '), isNull);
    for (final value in ['', 'user', 'a@@b.com', 'a b@example.com']) {
      expect(AuthValidation.email(value), isNotNull);
    }
    expect(AuthValidation.username(' traveler-1 '), isNull);
    for (final value in ['', 'ab', 'a' * 51, 'two words', 'imię']) {
      expect(AuthValidation.username(value), isNotNull);
    }
  });

  test('registration password follows backend Identity policy', () {
    expect(AuthValidation.registrationPassword('Password1!'), isNull);
    for (final value in [
      '',
      'Ab1!',
      'password1!',
      'PASSWORD1!',
      'Password!!',
      'Password12',
    ]) {
      expect(AuthValidation.registrationPassword(value), isNotNull);
    }
    expect(AuthValidation.loginPassword(''), isNotNull);
    expect(AuthValidation.loginPassword('existing-password'), isNull);
  });
}
