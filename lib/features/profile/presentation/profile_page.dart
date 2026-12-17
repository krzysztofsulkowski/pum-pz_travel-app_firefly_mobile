import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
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
  bool _loading = true, _busy = false, _editing = false;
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
    final changingPassword = [
      _current,
      _password,
      _confirmation,
    ].any((c) => c.text.isNotEmpty);
    if (changingPassword && !_passwordForm.currentState!.validate()) return;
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
        _editing = changingPassword;
        _message = 'Profil został zapisany.';
      });
      if (changingPassword) {
        await widget.repository.changePassword(
          newPassword: _password.text,
          currentPassword: _profile!.hasPassword ? _current.text : null,
        );
        if (mounted) {
          setState(() {
            _current.clear();
            _password.clear();
            _confirmation.clear();
            _editing = false;
          });
        }
      }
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

  Future<void> _confirmLogout() async {
    if (_busy) return;
    final confirmed = await showDialog<bool>(
      context: context,
      barrierColor: const Color(0xCF2D2D2D),
      builder: (context) => Dialog(
        alignment: const Alignment(0, -0.05),
        backgroundColor: AppColors.navigation,
        insetPadding: const EdgeInsets.symmetric(horizontal: 13, vertical: 24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(25)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 367),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(32, 20, 32, 32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    const SizedBox(width: 32),
                    const Expanded(
                      child: Text(
                        'WYLOGUJ SIĘ',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 32,
                      child: IconButton(
                        tooltip: 'Zamknij',
                        padding: EdgeInsets.zero,
                        onPressed: () => Navigator.pop(context, false),
                        icon: const Icon(Icons.close, size: 24),
                      ),
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 30),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 257),
                    child: const Text(
                      'Czy na pewno chcesz się wylogować?',
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
                Row(
                  children: [
                    Expanded(
                      child: TextButton(
                        key: const ValueKey('profile-logout-cancel'),
                        style: TextButton.styleFrom(
                          foregroundColor: AppColors.text,
                        ),
                        onPressed: () => Navigator.pop(context, false),
                        child: const Text('ANULUJ'),
                      ),
                    ),
                    const SizedBox(width: 24),
                    Expanded(
                      child: FilledButton(
                        key: const ValueKey('profile-logout-confirm'),
                        style: _buttonStyle(),
                        onPressed: () => Navigator.pop(context, true),
                        child: const Text('WYLOGUJ SIĘ'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (confirmed == true && mounted) await _perform(widget.auth.logout);
  }

  void _cancelEditing() {
    FocusScope.of(context).unfocus();
    setState(() {
      _editing = false;
      _selected = null;
      _username.text = _profile!.username;
      _current.clear();
      _password.clear();
      _confirmation.clear();
      _error = null;
      _message = null;
    });
  }

  ButtonStyle _buttonStyle({bool outlined = false}) =>
      (outlined
              ? OutlinedButton.styleFrom(
                  foregroundColor: AppColors.accent,
                  side: const BorderSide(color: AppColors.accent, width: 1.3),
                )
              : FilledButton.styleFrom())
          .copyWith(
            minimumSize: const WidgetStatePropertyAll(Size(48, 33)),
            padding: const WidgetStatePropertyAll(
              EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            ),
            textStyle: const WidgetStatePropertyAll(
              TextStyle(
                fontFamily: 'Figtree',
                fontSize: 15,
                fontWeight: FontWeight.w800,
              ),
            ),
            shape: const WidgetStatePropertyAll(StadiumBorder()),
          );

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_busy && !_editing,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop && !_busy && _editing) _cancelEditing();
    },
    child: Scaffold(
      extendBodyBehindAppBar: true,
      appBar: FireflyHeader(
        showBack: true,
        alignBrandRight: true,
        transparent: true,
        onBack: _editing ? (_busy ? () {} : _cancelEditing) : null,
      ),
      body: Stack(
        children: [
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: ExcludeSemantics(
              child: SvgPicture.asset(
                'assets/auth/header_decoration.svg',
                height: 163,
                fit: BoxFit.cover,
              ),
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: EdgeInsets.only(
                top: 104 + MediaQuery.viewPaddingOf(context).top,
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 480),
                  child: LayoutBuilder(
                    builder: (context, constraints) => SingleChildScrollView(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          minHeight: constraints.maxHeight,
                        ),
                        child: Padding(
                          padding: EdgeInsets.fromLTRB(
                            42,
                            163 + MediaQuery.viewPaddingOf(context).top,
                            40,
                            _editing ? 38 : 88,
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  if (_loading)
                                    const Center(
                                      child: CircularProgressIndicator(
                                        semanticsLabel: 'Wczytywanie profilu',
                                      ),
                                    ),
                                  if (_busy)
                                    const LinearProgressIndicator(
                                      semanticsLabel: 'Zapisywanie zmian',
                                    ),
                                  if (_profile case final profile?) ...[
                                    if (_editing) ...[
                                      const SizedBox(height: 29),
                                      _editForm(),
                                      const SizedBox(height: 18),
                                      _panel(child: _passwordFields(profile)),
                                    ] else ...[
                                      _summary(profile),
                                      const SizedBox(height: 12),
                                      SwitchListTile.adaptive(
                                        key: const ValueKey(
                                          'profile-visibility',
                                        ),
                                        contentPadding: EdgeInsets.zero,
                                        title: Row(
                                          children: [
                                            const Flexible(
                                              child: Text('Publiczny profil'),
                                            ),
                                            const SizedBox(width: 8),
                                            Tooltip(
                                              message: 'Publiczny profil jest widoczny dla innych użytkowników.',
                                              child: const Icon(
                                                Icons.help,
                                                color: AppColors.accent,
                                                size: 16,
                                              ),
                                            ),
                                          ],
                                        ),
                                        value: profile.isPublic,
                                        onChanged: _busy || _loading
                                            ? null
                                            : _visibility,
                                      ),
                                    ],
                                  ],
                                  if (_error != null)
                                    Padding(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 16,
                                      ),
                                      child: Semantics(
                                        liveRegion: true,
                                        child: Text(
                                          _error!,
                                          key: const ValueKey('profile-error'),
                                          style: TextStyle(
                                            color: Theme.of(context)
                                                .colorScheme
                                                .error,
                                          ),
                                        ),
                                      ),
                                    ),
                                  if (_message != null)
                                    Padding(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 16,
                                      ),
                                      child: Semantics(
                                        liveRegion: true,
                                        child: Text(
                                          _message!,
                                          key: const ValueKey(
                                            'profile-message',
                                          ),
                                        ),
                                      ),
                                    ),
                                  if (!_loading && _profile == null)
                                    FilledButton(
                                      onPressed: _load,
                                      child: const Text('Spróbuj ponownie'),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 40),
                              if (_editing)
                                Row(
                                  children: [
                                    Expanded(
                                      child: TextButton(
                                        key: const ValueKey(
                                          'profile-edit-cancel',
                                        ),
                                        style: TextButton.styleFrom(
                                          foregroundColor: AppColors.text,
                                        ),
                                        onPressed: _busy
                                            ? null
                                            : _cancelEditing,
                                        child: const Text('ANULUJ'),
                                      ),
                                    ),
                                    const SizedBox(width: 14),
                                    Expanded(
                                      child: FilledButton(
                                        key: const ValueKey('profile-save'),
                                        style: _buttonStyle(),
                                        onPressed: _busy ? null : _save,
                                        child: const Text('ZAPISZ'),
                                      ),
                                    ),
                                  ],
                                )
                              else
                                Row(
                                  children: [
                                    if (_profile != null) ...[
                                      Expanded(
                                        child: FilledButton(
                                          key: const ValueKey('profile-edit'),
                                          style: _buttonStyle(),
                                          onPressed: _busy || _loading
                                              ? null
                                              : () => setState(
                                                  () => _editing = true,
                                                ),
                                          child: const Text('EDYTUJ PROFIL'),
                                        ),
                                      ),
                                      const SizedBox(width: 14),
                                    ],
                                    Expanded(
                                      child: OutlinedButton(
                                        key: const ValueKey('profile-logout'),
                                        style: _buttonStyle(outlined: true),
                                        onPressed: _busy
                                            ? null
                                            : _confirmLogout,
                                        child: const Text('WYLOGUJ SIĘ'),
                                      ),
                                    ),
                                  ],
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _panel({required Widget child}) => Container(
    padding: const EdgeInsets.fromLTRB(40, 20, 40, 20),
    decoration: BoxDecoration(
      color: const Color(0xFF2D2D2D),
      border: Border.all(color: const Color(0xFF4A4A4A), width: 1.5),
    ),
    child: child,
  );

  Widget _summary(UserProfile profile) => Stack(
    alignment: Alignment.topCenter,
    children: [
      Padding(
        padding: const EdgeInsets.only(top: 29),
        child: _panel(
          child: Column(
            children: [
              const SizedBox(height: 16),
              Text(
                profile.username,
                key: const ValueKey('profile-username'),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 2.21,
                  color: AppColors.accent,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                profile.email,
                key: const ValueKey('profile-email'),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 13),
              ),
              const SizedBox(height: 4),
              Tooltip(
                message: 'Statystyki podróży nie są jeszcze dostępne.',
                child: IntrinsicHeight(
                  child: Row(
                    children: [
                      _statistic('odbytych\npodróży'),
                      const VerticalDivider(
                        color: Color(0xFF737373),
                        width: 24,
                      ),
                      _statistic('odwiedzonych\nkrajów'),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      ClipOval(child: SizedBox.square(dimension: 57, child: _avatar(profile))),
    ],
  );

  Widget _statistic(String label) => Expanded(
    child: Column(
      children: [
        const Text(
          '—',
          semanticsLabel: 'Brak danych',
          style: TextStyle(
            fontSize: 36,
            height: 1,
            fontWeight: FontWeight.w800,
          ),
        ),
        Text(
          label,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 13, height: 1.2),
        ),
      ],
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

  Widget _editForm() => _panel(
    child: Form(
      key: _profileForm,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Zdjęcie profilowe',
            textAlign: TextAlign.center,
            style: TextStyle(height: 1.2),
          ),
          const SizedBox(height: 16),
          Center(
            child: Stack(
              children: [
                ClipOval(
                  child: SizedBox.square(
                    dimension: 101,
                    child: _avatar(_profile!),
                  ),
                ),
                Positioned(
                  right: 0,
                  bottom: 0,
                  child: SizedBox.square(
                    dimension: 40,
                    child: IconButton.filled(
                      key: const ValueKey('profile-pick-image'),
                      style: IconButton.styleFrom(
                        backgroundColor: AppColors.background,
                        foregroundColor: AppColors.text,
                      ),
                      tooltip:
                          'Zmień zdjęcie profilowe (JPG, PNG, WebP, do 5 MB)',
                      onPressed: _busy ? null : _pick,
                      icon: const Icon(Icons.edit_outlined, size: 24),
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (_selected != null)
            TextButton(
              onPressed: _busy ? null : () => setState(() => _selected = null),
              child: const Text('Odrzuć wybrane zdjęcie'),
            ),
          const SizedBox(height: 24),
          AuthField(
            fieldKey: 'profile-name-input',
            label: 'Nazwa użytkownika',
            controller: _username,
            enabled: !_busy,
            validator: AuthValidation.username,
            outlined: true,
            last: true,
            onSubmitted: _save,
          ),
        ],
      ),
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
          const Text(
            'Zmiana hasła',
            textAlign: TextAlign.center,
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 18),
          if (profile.hasPassword)
            AuthField(
              fieldKey: 'profile-current-password',
              outlined: true,
              label: 'Aktualne hasło',
              controller: _current,
              enabled: !_busy,
              password: true,
              validator: AuthValidation.loginPassword,
              autofillHints: const [AutofillHints.password],
            ),
          AuthField(
            fieldKey: 'profile-new-password',
            outlined: true,
            label: 'Nowe hasło',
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
            outlined: true,
            label: 'Powtórz nowe hasło',
            controller: _confirmation,
            enabled: !_busy,
            password: true,
            validator: (value) => value == null || value.isEmpty
                ? 'Powtórz hasło.'
                : value != _password.text
                ? 'Hasła muszą być identyczne.'
                : null,
            last: true,
            onSubmitted: _save,
          ),
        ],
      ),
    ),
  );
}
