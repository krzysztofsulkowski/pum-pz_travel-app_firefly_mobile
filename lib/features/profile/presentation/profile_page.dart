import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_colors.dart';
import '../../../shared/widgets/firefly_header.dart';
import '../../auth/data/auth_repository.dart';
import '../../auth/presentation/auth_validation.dart';
import '../../auth/presentation/auth_widgets.dart';
import '../data/profile_image.dart';
import '../data/profile_image_picker.dart';
import '../data/profile_repository.dart';
import '../data/user_profile.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({
    required this.repository,
    required this.auth,
    this.imagePicker,
    super.key,
  });
  final ProfileRepository repository;
  final AuthRepository auth;
  final ProfileImagePicker? imagePicker;
  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  final _profileForm = GlobalKey<FormState>();
  final _passwordForm = GlobalKey<FormState>();
  final _username = TextEditingController();
  final _current = TextEditingController();
  final _password = TextEditingController();
  final _confirmation = TextEditingController();
  late final _picker = widget.imagePicker ?? GalleryProfileImagePicker();
  UserProfile? _profile;
  ProfileImage? _selected;
  bool _loading = true,
      _busy = false,
      _editing = false,
      _changingPassword = false;
  String? _error, _message;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final controller in [_username, _current, _password, _confirmation]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final profile = await widget.repository.load();
      if (!mounted) return;
      setState(() {
        _profile = profile;
        _username.text = profile.username;
      });
      try {
        final recovered = await _picker.recover();
        if (mounted && recovered != null) {
          setState(() {
            _selected = recovered;
            _editing = true;
            _message =
                'Odzyskano wybrane zdjęcie. Zapisz profil, aby je wysłać.';
          });
        }
      } on MissingPluginException {
        return;
      }
    } on AuthFailure catch (failure) {
      if (mounted) setState(() => _error = failure.message);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'Nie udało się odczytać profilu lub wybranego zdjęcia. Spróbuj ponownie.',
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _perform(Future<void> Function() action) async {
    if (_busy) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
      _message = null;
    });
    try {
      await action();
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

  Future<void> _pick() => _perform(() async {
    final image = await _picker.pick();
    if (mounted && image != null) {
      setState(() {
        _selected = image;
        _editing = true;
      });
    }
  });

  Future<void> _save() async {
    if (!_profileForm.currentState!.validate()) return;
    await _perform(() async {
      final updated = await widget.repository.update(
        _profile!,
        username: _username.text,
        image: _selected,
      );
      if (!mounted) return;
      setState(() {
        _profile = updated;
        _username.text = updated.username;
        _selected = null;
        _editing = false;
        _message = 'Profil został zapisany.';
      });
    });
  }

  Future<void> _visibility(bool value) => _perform(() async {
    final updated = await widget.repository.setVisibility(_profile!, value);
    if (mounted) {
      setState(() {
        _profile = updated;
        _message = 'Widoczność profilu została zapisana.';
      });
    }
  });

  Future<void> _changePassword() async {
    if (!_passwordForm.currentState!.validate()) return;
    await _perform(() async {
      await widget.repository.changePassword(
        newPassword: _password.text,
        currentPassword: _profile!.hasPassword ? _current.text : null,
      );
      if (mounted) {
        _current.clear();
        _password.clear();
        _confirmation.clear();
      }
    });
  }

  Future<void> _confirmLogout() async {
    if (_busy) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('WYLOGUJ SIĘ'),
        content: const Text('Czy na pewno chcesz się wylogować?'),
        actions: [
          TextButton(
            key: const ValueKey('profile-logout-cancel'),
            onPressed: () => Navigator.pop(context, false),
            child: const Text('ANULUJ'),
          ),
          FilledButton(
            key: const ValueKey('profile-logout-confirm'),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('WYLOGUJ SIĘ'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) await _perform(widget.auth.logout);
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_busy,
    child: Scaffold(
      appBar: const FireflyHeader(showBack: true, alignBrandRight: true),
      body: SafeArea(
        top: false,
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Semantics(
                    label: 'Twój profil',
                    header: true,
                    child: const SizedBox(height: 24),
                  ),
                  if (_loading)
                    const Center(
                      child: CircularProgressIndicator(
                        semanticsLabel: 'Wczytywanie profilu',
                      ),
                    ),
                  if (_profile case final profile?) ...[
                    Center(
                      child: ClipOval(
                        child: SizedBox.square(
                          dimension: 88,
                          child: _avatar(profile),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      profile.username,
                      key: const ValueKey('profile-username'),
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      profile.email,
                      key: const ValueKey('profile-email'),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 24),
                    if (_busy)
                      const LinearProgressIndicator(
                        semanticsLabel: 'Zapisywanie zmian',
                      ),
                    SwitchListTile.adaptive(
                      key: const ValueKey('profile-visibility'),
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Publiczny profil'),
                      subtitle: Text(
                        profile.isPublic
                            ? 'Twój profil jest widoczny dla innych.'
                            : 'Twój profil jest prywatny.',
                      ),
                      value: profile.isPublic,
                      onChanged: _busy || _loading ? null : _visibility,
                    ),
                    const SizedBox(height: 20),
                    if (!_editing)
                      FilledButton(
                        key: const ValueKey('profile-edit'),
                        onPressed: _busy || _loading
                            ? null
                            : () => setState(() => _editing = true),
                        child: const Text('EDYTUJ PROFIL'),
                      ),
                    if (_editing) _editForm(),
                    const SizedBox(height: 16),
                    if (!_changingPassword)
                      OutlinedButton(
                        key: const ValueKey('profile-change-password'),
                        onPressed: _busy || _loading
                            ? null
                            : () => setState(() => _changingPassword = true),
                        child: Text(
                          profile.hasPassword ? 'Zmień hasło' : 'Ustaw hasło',
                        ),
                      ),
                    if (_changingPassword) _passwordFields(profile),
                  ],
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 20),
                      child: Semantics(
                        liveRegion: true,
                        child: Text(
                          _error!,
                          key: const ValueKey('profile-error'),
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                      ),
                    ),
                  if (_message != null)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 20),
                      child: Semantics(
                        liveRegion: true,
                        child: Text(
                          _message!,
                          key: const ValueKey('profile-message'),
                        ),
                      ),
                    ),
                  if (!_loading && _profile == null)
                    FilledButton(
                      onPressed: _load,
                      child: const Text('Spróbuj ponownie'),
                    ),
                  const SizedBox(height: 24),
                  OutlinedButton(
                    key: const ValueKey('profile-logout'),
                    onPressed: _busy ? null : _confirmLogout,
                    child: const Text('WYLOGUJ SIĘ'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );

  Widget _avatar(UserProfile profile) {
    Widget fallback() => const ColoredBox(
      color: AppColors.navigation,
      child: Icon(
        Icons.person_outline,
        size: 56,
        semanticLabel: 'Brak zdjęcia profilowego',
      ),
    );
    if (_selected != null) {
      return Image.memory(
        _selected!.bytes,
        fit: BoxFit.cover,
        semanticLabel: 'Podgląd wybranego zdjęcia',
        errorBuilder: (_, _, _) => fallback(),
      );
    }
    final uri = widget.repository.avatarUri(profile.avatarUrl);
    if (uri == null) return fallback();
    return Image.network(
      uri.toString(),
      headers: const {},
      fit: BoxFit.cover,
      semanticLabel: 'Zdjęcie profilowe',
      errorBuilder: (_, _, _) => fallback(),
    );
  }

  Widget _editForm() => Form(
    key: _profileForm,
    autovalidateMode: AutovalidateMode.onUserInteraction,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AuthField(
          fieldKey: 'profile-name-input',
          label: 'nazwa użytkownika',
          controller: _username,
          enabled: !_busy,
          validator: AuthValidation.username,
          last: true,
          onSubmitted: _save,
        ),
        OutlinedButton(
          key: const ValueKey('profile-pick-image'),
          onPressed: _busy ? null : _pick,
          child: const Text('Zmień zdjęcie profilowe'),
        ),
        const Text(
          'JPG, PNG lub WebP, maksymalnie 5 MB.',
          textAlign: TextAlign.center,
        ),
        if (_selected != null)
          TextButton(
            onPressed: _busy ? null : () => setState(() => _selected = null),
            child: const Text('Odrzuć wybrane zdjęcie'),
          ),
        const SizedBox(height: 16),
        FilledButton(
          key: const ValueKey('profile-save'),
          onPressed: _busy ? null : _save,
          child: const Text('ZAPISZ PROFIL'),
        ),
        TextButton(
          onPressed: _busy
              ? null
              : () => setState(() {
                  _editing = false;
                  _selected = null;
                  _username.text = _profile!.username;
                }),
          child: const Text('Anuluj edycję'),
        ),
      ],
    ),
  );

  Widget _passwordFields(UserProfile profile) => AutofillGroup(
    onDisposeAction: AutofillContextAction.cancel,
    child: Form(
      key: _passwordForm,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (profile.hasPassword)
            AuthField(
              fieldKey: 'profile-current-password',
              label: 'aktualne hasło',
              controller: _current,
              enabled: !_busy,
              password: true,
              validator: AuthValidation.loginPassword,
              autofillHints: const [AutofillHints.password],
            ),
          AuthField(
            fieldKey: 'profile-new-password',
            label: 'nowe hasło',
            controller: _password,
            enabled: !_busy,
            password: true,
            autofillHints: const [AutofillHints.newPassword],
            validator: (value) =>
                AuthValidation.registrationPassword(value) ??
                (profile.hasPassword && value == _current.text
                    ? 'Nowe hasło musi być inne niż aktualne.'
                    : null),
            onChanged: (_) {
              if (_confirmation.text.isNotEmpty) {
                _passwordForm.currentState?.validate();
              }
            },
          ),
          AuthField(
            fieldKey: 'profile-password-confirmation',
            label: 'powtórz nowe hasło',
            controller: _confirmation,
            enabled: !_busy,
            password: true,
            validator: (value) => value == null || value.isEmpty
                ? 'Powtórz hasło.'
                : value != _password.text
                ? 'Hasła muszą być identyczne.'
                : null,
            last: true,
            onSubmitted: _changePassword,
          ),
          FilledButton(
            key: const ValueKey('profile-password-save'),
            onPressed: _busy ? null : _changePassword,
            child: const Text('ZAPISZ HASŁO'),
          ),
          TextButton(
            onPressed: _busy
                ? null
                : () => setState(() {
                    _changingPassword = false;
                    _current.clear();
                    _password.clear();
                    _confirmation.clear();
                  }),
            child: const Text('Anuluj zmianę hasła'),
          ),
        ],
      ),
    ),
  );
}
