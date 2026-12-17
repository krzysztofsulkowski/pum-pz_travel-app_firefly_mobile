import 'package:firefly_mobile/features/auth/presentation/password_reset_input.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('decodes an API-generated mail link exactly once', () {
    final input = PasswordResetInput.parse(
      'https://firefly.example/reset-password?token=CfDJ%2Braw%2Ftoken%3D%3D&email=alice%2Btravel%40example.com',
    );
    expect(input.token, 'CfDJ+raw/token==');
    expect(input.email, 'alice+travel@example.com');
  });

  test('does not URL-decode raw tokens or double-decode link tokens', () {
    expect(
      PasswordResetInput.parse('  CfDJ+raw/token==  ').token,
      'CfDJ+raw/token==',
    );
    expect(
      PasswordResetInput.parse(
        'https://firefly.example/reset-password?token=literal%252B&email=a%40b.com',
      ).token,
      'literal%2B',
    );
  });

  for (final input in [
    '',
    ' ',
    'raw token',
    '/reset-password?token=x',
    'firefly://reset-password?token=x&email=a@b.com',
    'https://firefly.example/other?token=x&email=a@b.com',
    'https://firefly.example/reset-password?email=a@b.com',
    'https://firefly.example/reset-password?token=x',
    'https://firefly.example/reset-password?token=x&token=y&email=a@b.com',
    'https://firefly.example/reset-password?token=x&email=a@b.com&email=b@c.com',
  ]) {
    test('rejects invalid or ambiguous reset input: $input', () {
      expect(() => PasswordResetInput.parse(input), throwsFormatException);
    });
  }
}
