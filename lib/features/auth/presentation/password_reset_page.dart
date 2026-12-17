import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router/app_routes.dart';
import '../../../app/theme/app_colors.dart';
import '../data/auth_repository.dart';
import 'auth_validation.dart';
import 'auth_widgets.dart';
import 'password_reset_input.dart';

class PasswordResetPage extends StatefulWidget {
  const PasswordResetPage({
    required this.auth,
    this.reset = false,
    this.initialEmail = '',
    this.initialToken = '',
    super.key,
  });

  final AuthRepository auth;
  final bool reset;
  final String initialEmail;
  final String initialToken;

  @override
  State<PasswordResetPage> createState() => _PasswordResetPageState();
}

class _PasswordResetPageState extends State<PasswordResetPage> {
  final _form = GlobalKey<FormState>();
  late final _email = TextEditingController(text: widget.initialEmail);
  late final _token = TextEditingController(text: widget.initialToken);
  final _password = TextEditingController();
  final _confirmation = TextEditingController();
  late bool _credentialsReady =
      AuthValidation.email(widget.initialEmail) == null &&
      widget.initialToken.trim().isNotEmpty;
  bool _busy = false;
  bool _sent = false;
  bool _changed = false;
  String? _error;
  String? _warning;

  @override
  void dispose() {
    _email.dispose();
    _token.dispose();
    _password.dispose();
    _confirmation.dispose();
    super.dispose();
  }

  String? _validateToken(String? value) {
    try {
      final input = PasswordResetInput.parse(value ?? '');
      if (input.email != null && AuthValidation.email(input.email) != null) {
        return 'Link zawiera nieprawidłowy adres e-mail.';
      }
      return null;
    } on FormatException {
      return 'Wklej poprawny link lub token resetujący z wiadomości.';
    }
  }

  void _importLink(String value) {
    try {
      final input = PasswordResetInput.parse(value);
      if (input.email != null && AuthValidation.email(input.email) == null) {
        _email.text = input.email!;
        _token.text = input.token;
        FocusScope.of(context).unfocus();
        setState(() {
          _credentialsReady = true;
          _error = null;
        });
      }
    } on FormatException {
      return;
    }
  }

  Future<void> _submit() async {
    if (_busy || _changed || _sent || !_form.currentState!.validate()) return;
    final tokenError = widget.reset ? _validateToken(_token.text) : null;
    if (tokenError != null) {
      setState(() {
        _credentialsReady = false;
        _error = tokenError;
      });
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (widget.reset) {
        final input = PasswordResetInput.parse(_token.text);
        final result = await widget.auth.resetPassword(
          email: input.email ?? _email.text,
          token: input.token,
          newPassword: _password.text,
        );
        if (!mounted) return;
        _password.clear();
        _confirmation.clear();
        _token.clear();
        TextInput.finishAutofillContext(shouldSave: false);
        setState(() {
          _changed = true;
          if (result == PasswordResetResult.sessionStorageUnavailable) {
            _warning = 'Hasło zostało zmienione, ale nie udało się usunąć zapisu starej sesji z urządzenia. Zaloguj się ponownie.';
          }
        });
      } else {
        await widget.auth.forgotPassword(email: _email.text);
        if (mounted) setState(() => _sent = true);
      }
    } on AuthFailure catch (failure) {
      if (mounted) setState(() => _error = failure.message);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'Nie udało się wykonać operacji. Spróbuj ponownie.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_busy,
    child: Scaffold(
      body: SafeArea(
        top: false,
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: SingleChildScrollView(
              child: Column(
                children: [
                  const AuthBrand(),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: 12,
                      horizontal: 28,
                    ),
                    child: Semantics(
                      header: true,
                      child: const Text(
                        'ZMIANA HASŁA',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 52),
                    child: _changed ? _success() : _fields(),
                  ),
                  const SizedBox(height: 40),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );

  Widget _fields() => AutofillGroup(
    onDisposeAction: AutofillContextAction.cancel,
    child: Form(
      key: _form,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(height: widget.reset ? (_credentialsReady ? 32 : 64) : 167),
          if (!_credentialsReady || !widget.reset) ...[
            if (widget.reset)
              AuthField(
                fieldKey: 'reset-token',
                label: 'link lub token z wiadomości',
                controller: _token,
                enabled: !_busy,
                password: true,
                validator: _validateToken,
                onChanged: _importLink,
              ),
            AuthField(
              fieldKey: 'recovery-email',
              label: 'adres e-mail',
              controller: _email,
              enabled: !_busy,
              validator: AuthValidation.email,
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.email],
              last: !widget.reset,
              onSubmitted: _submit,
              onChanged: (_) {
                if (_sent) setState(() => _sent = false);
              },
            ),
          ] else ...[
            Text('Dla: ${_email.text}', textAlign: TextAlign.center),
            TextButton(
              onPressed: _busy
                  ? null
                  : () => setState(() => _credentialsReady = false),
              child: const Text('Zmień link lub token'),
            ),
          ],
          if (widget.reset) ...[
            AuthField(
              fieldKey: 'reset-password',
              label: 'hasło',
              controller: _password,
              enabled: !_busy,
              password: true,
              validator: AuthValidation.registrationPassword,
              autofillHints: const [AutofillHints.newPassword],
              onChanged: (_) {
                if (_confirmation.text.isNotEmpty) {
                  _form.currentState?.validate();
                }
              },
            ),
            AuthField(
              fieldKey: 'reset-confirmation',
              label: 'powtórz hasło',
              controller: _confirmation,
              enabled: !_busy,
              password: true,
              validator: (value) => value == null || value.isEmpty
                  ? 'Powtórz hasło.'
                  : value != _password.text
                  ? 'Hasła muszą być identyczne.'
                  : null,
              last: true,
              onSubmitted: _submit,
            ),
          ],
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 16),
              child: Semantics(
                liveRegion: true,
                child: Text(
                  _error!,
                  key: const ValueKey('recovery-error'),
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            ),
          SizedBox(height: widget.reset ? 60 : 140),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 17),
            child: FilledButton(
              key: const ValueKey('recovery-submit'),
              style: _sent
                  ? FilledButton.styleFrom(
                      disabledBackgroundColor: AppColors.accent,
                      disabledForegroundColor: AppColors.background,
                    )
                  : null,
              onPressed: _busy || _sent ? null : _submit,
              child: _busy
                  ? const SizedBox.square(
                      dimension: 24,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        semanticsLabel: 'Trwa wysyłanie',
                      ),
                    )
                  : Text(
                      widget.reset
                          ? 'ZAPISZ'
                          : _sent
                          ? 'LINK WYSŁANY'
                          : 'WYŚLIJ LINK',
                      textAlign: TextAlign.center,
                    ),
            ),
          ),
          if (!widget.reset) ...[
            const SizedBox(height: 16),
            Semantics(
              liveRegion: _sent,
              child: Text(
                _sent
                    ? 'Jeśli konto z tym adresem istnieje, wysłaliśmy link do zmiany hasła. Sprawdź pocztę i folder spam.'
                    : 'Na podany adres e-mail wyślemy link umożliwiający ustawienie nowego hasła.',
                key: ValueKey(_sent ? 'recovery-sent' : 'recovery-help'),
                textAlign: TextAlign.center,
              ),
            ),
            const SizedBox(height: 8),
            TextButton(
              key: const ValueKey('open-password-reset'),
              onPressed: _busy
                  ? null
                  : () => context.push(
                      Uri(
                        path: AppRoutes.resetPassword,
                        queryParameters: {'email': _email.text.trim()},
                      ).toString(),
                    ),
              child: const Text('Mam już link lub token'),
            ),
          ],
          const SizedBox(height: 8),
          _backToLogin(),
        ],
      ),
    ),
  );

  Widget _backToLogin() => TextButton(
    onPressed: _busy ? null : () => context.go(AppRoutes.login),
    style: TextButton.styleFrom(foregroundColor: AppColors.text),
    child: const Text('Wróć do logowania', textAlign: TextAlign.center),
  );

  Widget _success() => Padding(
    padding: const EdgeInsets.only(top: 96),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AuthField(
          fieldKey: 'reset-password-cleared',
          label: 'hasło',
          controller: _password,
          enabled: false,
          password: true,
          validator: (_) => null,
        ),
        AuthField(
          fieldKey: 'reset-confirmation-cleared',
          label: 'powtórz hasło',
          controller: _confirmation,
          enabled: false,
          password: true,
          validator: (_) => null,
        ),
        const SizedBox(height: 110),
        Semantics(
          liveRegion: true,
          child: FilledButton(
            onPressed: null,
            style: FilledButton.styleFrom(
              disabledBackgroundColor: AppColors.accent,
              disabledForegroundColor: AppColors.background,
            ),
            child: const Text(
              'HASŁO ZOSTAŁO ZMIENIONE',
              key: ValueKey('reset-success'),
              textAlign: TextAlign.center,
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
        ),
        const SizedBox(height: 16),
        const Text(
          'Możesz zalogować się nowym hasłem.',
          textAlign: TextAlign.center,
        ),
        if (_warning != null) ...[
          const SizedBox(height: 16),
          Text(
            _warning!,
            key: const ValueKey('reset-storage-warning'),
            textAlign: TextAlign.center,
          ),
        ],
        const SizedBox(height: 24),
        _backToLogin(),
      ],
    ),
  );
}
