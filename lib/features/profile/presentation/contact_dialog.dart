import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_colors.dart';
import '../../auth/data/auth_repository.dart';
import '../../auth/presentation/auth_widgets.dart';
import '../data/profile_repository.dart';

class ContactDialog extends StatefulWidget {
  const ContactDialog({required this.repository, super.key});
  final ProfileRepository repository;
  @override
  State<ContactDialog> createState() => _ContactDialogState();
}

class _ContactDialogState extends State<ContactDialog> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _message = TextEditingController();
  CancelToken? _loadCancel, _sendCancel;
  late int _account;
  int _revision = 0;
  bool _loading = true, _sending = false, _sent = false;
  String? _emailError, _sendError;

  @override
  void initState() {
    super.initState();
    _bind();
  }

  void _bind() {
    _account = widget.repository.session.accountRevision;
    widget.repository.session.addListener(_sessionChanged);
    _loadEmail();
  }

  @override
  void didUpdateWidget(covariant ContactDialog oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.repository != oldWidget.repository) {
      oldWidget.repository.session.removeListener(_sessionChanged);
      _revision++;
      _loadCancel?.cancel();
      _sendCancel?.cancel();
      _email.clear();
      _message.clear();
      _sending = _sent = false;
      _sendError = null;
      _bind();
    }
  }

  void _sessionChanged() {
    if (_account == widget.repository.session.accountRevision) return;
    _revision++;
    _loadCancel?.cancel();
    _sendCancel?.cancel();
    _email.clear();
    _message.clear();
    setState(() {
      _sending = false;
      _sent = false;
      _loading = false;
    });
    scheduleMicrotask(() {
      if (mounted && ModalRoute.of(context)?.isCurrent == true) {
        Navigator.pop(context);
      }
    });
  }

  bool _current(int revision) =>
      mounted &&
      revision == _revision &&
      _account == widget.repository.session.accountRevision;

  Future<void> _loadEmail() async {
    final revision = ++_revision;
    _loadCancel?.cancel();
    final cancel = _loadCancel = CancelToken();
    setState(() {
      _loading = true;
      _emailError = null;
      _email.clear();
    });
    try {
      final profile = await widget.repository.load(cancelToken: cancel);
      if (!_current(revision) || cancel.isCancelled) return;
      if (profile.email.trim().isEmpty) {
        throw const AuthFailure('Profil nie zawiera adresu e-mail.');
      }
      setState(() => _email.text = profile.email);
    } on AuthFailure catch (failure) {
      if (_current(revision) && !cancel.isCancelled) {
        setState(() => _emailError = failure.message);
      }
    } finally {
      if (_current(revision)) setState(() => _loading = false);
    }
  }

  Future<void> _send() async {
    if (_sending ||
        _sent ||
        _loading ||
        _email.text.isEmpty ||
        _account != widget.repository.session.accountRevision ||
        !_form.currentState!.validate()) {
      return;
    }
    FocusScope.of(context).unfocus();
    final revision = ++_revision;
    final cancel = _sendCancel = CancelToken();
    setState(() {
      _sending = true;
      _sendError = null;
    });
    try {
      await widget.repository.sendContactMessage(
        _message.text,
        cancelToken: cancel,
      );
      if (!_current(revision) || cancel.isCancelled) return;
      setState(() {
        _sent = true;
        _message.clear();
      });
    } on AuthFailure catch (failure) {
      if (_current(revision) && !cancel.isCancelled) {
        setState(() => _sendError = failure.message);
      }
    } finally {
      if (_current(revision)) setState(() => _sending = false);
    }
  }

  void _close() {
    if (!_sending) Navigator.pop(context);
  }

  @override
  void dispose() {
    _revision++;
    _loadCancel?.cancel();
    _sendCancel?.cancel();
    widget.repository.session.removeListener(_sessionChanged);
    _email.dispose();
    _message.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_sending,
    child: Dialog(
      key: const ValueKey('contact-dialog'),
      alignment: const Alignment(0, -0.05),
      backgroundColor: AppColors.navigation,
      insetPadding: const EdgeInsets.symmetric(horizontal: 13, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(25)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 367),
        child: SingleChildScrollView(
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
                        'KONTAKT',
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
                        key: const ValueKey('contact-close'),
                        tooltip: 'Zamknij',
                        padding: EdgeInsets.zero,
                        onPressed: _sending ? null : _close,
                        icon: SvgPicture.asset(
                          'assets/icons/contact-close.svg',
                          width: 24,
                          height: 24,
                        ),
                      ),
                    ),
                  ],
                ),
                if (_sent) ...[
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 30),
                    child: Semantics(
                      liveRegion: true,
                      child: const Text(
                        'Wiadomość została wysłana. Skontaktujemy się z Tobą mailowo najszybciej jak to możliwe.',
                        key: ValueKey('contact-success'),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
                  FilledButton(
                    key: const ValueKey('contact-done'),
                    onPressed: _close,
                    child: const Text('ZAMKNIJ'),
                  ),
                ] else
                  Form(
                    key: _form,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const SizedBox(height: 8),
                        AuthField(
                          fieldKey: 'contact-email',
                          label: 'Twój adres e-mail',
                          controller: _email,
                          enabled: true,
                          readOnly: true,
                          validator: (_) => null,
                          outlined: true,
                          fillColor: const Color(0xFF2D2D2D),
                        ),
                        if (_loading)
                          const Center(
                            child: CircularProgressIndicator(
                              key: ValueKey('contact-email-loading'),
                              semanticsLabel: 'Pobieranie adresu e-mail',
                            ),
                          ),
                        if (_emailError != null) ...[
                          Text(
                            _emailError!,
                            key: const ValueKey('contact-email-error'),
                            textAlign: TextAlign.center,
                          ),
                          TextButton(
                            key: const ValueKey('contact-email-retry'),
                            onPressed: _loadEmail,
                            child: const Text('Spróbuj ponownie'),
                          ),
                        ],
                        AuthField(
                          fieldKey: 'contact-message',
                          label: 'Wiadomość',
                          controller: _message,
                          enabled: !_sending,
                          validator: ProfileRepository.contactMessageError,
                          maxLines: 5,
                          maxLength: 3000,
                          outlined: true,
                          fillColor: const Color(0xFF2D2D2D),
                          keyboardType: TextInputType.multiline,
                        ),
                        if (_sendError != null)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 16),
                            child: Semantics(
                              liveRegion: true,
                              child: Text(
                                _sendError!,
                                key: const ValueKey('contact-error'),
                                textAlign: TextAlign.center,
                              ),
                            ),
                          ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: TextButton(
                                key: const ValueKey('contact-cancel'),
                                style: TextButton.styleFrom(
                                  foregroundColor: AppColors.text,
                                ),
                                onPressed: _sending ? null : _close,
                                child: const Text('ANULUJ'),
                              ),
                            ),
                            const SizedBox(width: 24),
                            Expanded(
                              child: FilledButton(
                                key: const ValueKey('contact-send'),
                                onPressed:
                                    _sending || _loading || _email.text.isEmpty
                                    ? null
                                    : _send,
                                child: _sending
                                    ? const SizedBox.square(
                                        dimension: 20,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          semanticsLabel:
                                              'Wysyłanie wiadomości',
                                        ),
                                      )
                                    : const Text('WYŚLIJ'),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
