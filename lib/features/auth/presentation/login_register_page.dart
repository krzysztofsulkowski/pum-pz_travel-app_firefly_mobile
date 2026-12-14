import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router/app_routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../data/auth_repository.dart';
import 'auth_validation.dart';

class LoginRegisterPage extends StatefulWidget {
  const LoginRegisterPage({
    required this.auth,
    this.register = false,
    super.key,
  });

  final AuthRepository auth;
  final bool register;

  @override
  State<LoginRegisterPage> createState() => _LoginRegisterPageState();
}

class _LoginRegisterPageState extends State<LoginRegisterPage> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _username = TextEditingController();
  final _password = TextEditingController();
  final _confirmation = TextEditingController();
  bool _busy = false;
  String? _error;
  bool _registered = false;

  @override
  void dispose() {
    _email.dispose();
    _username.dispose();
    _password.dispose();
    _confirmation.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || !_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (widget.register) {
        await widget.auth.register(
          email: _email.text,
          username: _username.text,
          password: _password.text,
        );
        if (!mounted) return;
        _password.clear();
        _confirmation.clear();
        setState(() => _registered = true);
      } else {
        await widget.auth.login(email: _email.text, password: _password.text);
        TextInput.finishAutofillContext();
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

  void _navigate(bool register) {
    if (_busy || register == widget.register) return;
    if (register) {
      context.push(AppRoutes.register);
    } else {
      context.go(AppRoutes.login);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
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
                    const _AuthBrand(),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(36, 12, 36, 0),
                      child: Row(
                        children: [
                          _tab('REJESTRACJA', true),
                          const Text(
                            '|',
                            style: TextStyle(color: AppColors.inactive),
                          ),
                          _tab('LOGOWANIE', false),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 52),
                      child: _registered ? _success() : _fields(),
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
  }

  Widget _tab(String label, bool register) {
    final selected = widget.register == register;
    return Expanded(
      child: Semantics(
        selected: selected,
        child: TextButton(
          key: ValueKey(register ? 'register-tab' : 'login-tab'),
          onPressed: _busy ? null : () => _navigate(register),
          style: TextButton.styleFrom(
            foregroundColor: selected ? AppColors.text : AppColors.inactive,
            padding: const EdgeInsets.symmetric(vertical: 16),
            textStyle: const TextStyle(
              fontFamily: 'Figtree',
              fontSize: 20,
              fontWeight: FontWeight.w700,
            ),
          ),
          child: FittedBox(fit: BoxFit.scaleDown, child: Text(label)),
        ),
      ),
    );
  }

  Widget _fields() {
    return AutofillGroup(
      onDisposeAction: AutofillContextAction.cancel,
      child: Form(
        key: _form,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(height: widget.register ? 24 : 96),
            _AuthField(
              fieldKey: 'auth-email',
              label: 'adres e-mail',
              controller: _email,
              enabled: !_busy,
              validator: AuthValidation.email,
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.email],
            ),
            if (widget.register)
              _AuthField(
                fieldKey: 'auth-username',
                label: 'nazwa użytkownika',
                controller: _username,
                enabled: !_busy,
                validator: AuthValidation.username,
                autofillHints: const [AutofillHints.newUsername],
              ),
            _AuthField(
              fieldKey: 'auth-password',
              label: 'hasło',
              controller: _password,
              enabled: !_busy,
              password: true,
              validator: widget.register
                  ? AuthValidation.registrationPassword
                  : AuthValidation.loginPassword,
              autofillHints: [
                widget.register
                    ? AutofillHints.newPassword
                    : AutofillHints.password,
              ],
              last: !widget.register,
              onSubmitted: _submit,
              onChanged: widget.register
                  ? (_) {
                      if (_confirmation.text.isNotEmpty) {
                        _form.currentState?.validate();
                      }
                    }
                  : null,
            ),
            if (widget.register)
              _AuthField(
                fieldKey: 'auth-confirmation',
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
            if (!widget.register)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  key: const ValueKey('forgot-password'),
                  onPressed: _busy
                      ? null
                      : () => context.push(AppRoutes.forgotPassword),
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.inactive,
                  ),
                  child: const Text(
                    'Nie pamiętam hasła',
                    style: TextStyle(decoration: TextDecoration.underline),
                  ),
                ),
              ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 16),
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    _error!,
                    key: const ValueKey('auth-error'),
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              ),
            SizedBox(height: widget.register ? 36 : 80),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 17),
              child: FilledButton(
                key: const ValueKey('auth-submit'),
                onPressed: _busy ? null : _submit,
                child: _busy
                    ? const SizedBox.square(
                        dimension: 24,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          semanticsLabel: 'Trwa wysyłanie',
                        ),
                      )
                    : Text(
                        widget.register ? 'ZAREJESTRUJ SIĘ' : 'ZALOGUJ SIĘ',
                        textAlign: TextAlign.center,
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _success() {
    return Padding(
      padding: const EdgeInsets.only(top: 48),
      child: Column(
        children: [
          Semantics(
            liveRegion: true,
            child: const Text(
              'Konto zostało utworzone. Możesz się zalogować.',
              key: ValueKey('registration-success'),
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: () => context.go(AppRoutes.login),
            child: const Text('Przejdź do logowania'),
          ),
        ],
      ),
    );
  }
}

class _AuthBrand extends StatelessWidget {
  const _AuthBrand();

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.topCenter,
      children: [
        ExcludeSemantics(
          child: SizedBox(
            height: 167,
            width: double.infinity,
            child: SvgPicture.asset(
              'assets/auth/header_decoration.svg',
              fit: BoxFit.cover,
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.only(
            top: 76 + (MediaQuery.paddingOf(context).top - 24).clamp(0, 40),
          ),
          child: Column(
            children: [
              const Text('Firefly', style: AppTypography.brand),
              Text(
                'dziennik podróży',
                style: Theme.of(context).textTheme.bodyMedium
                    ?.copyWith(fontSize: 20, color: AppColors.accent),
              ),
              const SizedBox(height: 22),
            ],
          ),
        ),
      ],
    );
  }
}

class _AuthField extends StatefulWidget {
  const _AuthField({
    required this.fieldKey,
    required this.label,
    required this.controller,
    required this.enabled,
    required this.validator,
    this.password = false,
    this.last = false,
    this.keyboardType,
    this.autofillHints,
    this.onSubmitted,
    this.onChanged,
  });

  final String fieldKey;
  final String label;
  final TextEditingController controller;
  final bool enabled;
  final FormFieldValidator<String> validator;
  final bool password;
  final bool last;
  final TextInputType? keyboardType;
  final Iterable<String>? autofillHints;
  final Future<void> Function()? onSubmitted;
  final ValueChanged<String>? onChanged;

  @override
  State<_AuthField> createState() => _AuthFieldState();
}

class _AuthFieldState extends State<_AuthField> {
  bool _visible = false;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(widget.label),
          const SizedBox(height: 8),
          TextFormField(
            key: ValueKey(widget.fieldKey),
            controller: widget.controller,
            enabled: widget.enabled,
            validator: widget.validator,
            obscureText: widget.password && !_visible,
            enableSuggestions: !widget.password,
            autocorrect: false,
            keyboardType: widget.keyboardType,
            textInputAction: widget.last
                ? TextInputAction.done
                : TextInputAction.next,
            autofillHints: widget.autofillHints,
            onFieldSubmitted: (_) {
              if (widget.last) widget.onSubmitted?.call();
            },
            onChanged: widget.onChanged,
            style: const TextStyle(color: AppColors.text, fontSize: 16),
            decoration: InputDecoration(
              semanticCounterText: widget.label,
              hintText: widget.label,
              hintStyle: const TextStyle(color: Colors.transparent),
              fillColor: const Color(0xFF3F3F3F),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 12,
              ),
              errorMaxLines: 5,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(11),
                borderSide: BorderSide.none,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(11),
                borderSide: BorderSide.none,
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(11),
                borderSide: const BorderSide(color: AppColors.accent),
              ),
              suffixIcon: widget.password
                  ? IconButton(
                      tooltip: _visible ? 'Ukryj hasło' : 'Pokaż hasło',
                      onPressed: widget.enabled
                          ? () => setState(() => _visible = !_visible)
                          : null,
                      icon: Icon(
                        _visible ? Icons.visibility_off : Icons.visibility,
                        size: 20,
                      ),
                    )
                  : null,
            ),
          ),
        ],
      ),
    );
  }
}
