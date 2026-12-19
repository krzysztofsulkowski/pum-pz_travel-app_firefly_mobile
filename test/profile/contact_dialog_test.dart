import 'dart:async';

import 'package:dio/dio.dart';
import 'package:firefly_mobile/app/dependencies.dart';
import 'package:firefly_mobile/app/theme/app_theme.dart';
import 'package:firefly_mobile/core/config/app_config.dart';
import 'package:firefly_mobile/core/session/session_controller.dart';
import 'package:firefly_mobile/features/auth/data/auth_repository.dart';
import 'package:firefly_mobile/features/profile/data/profile_repository.dart';
import 'package:firefly_mobile/features/profile/presentation/contact_dialog.dart';
import 'package:firefly_mobile/features/profile/presentation/profile_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/auth_test_backend.dart';
import '../support/memory_token_store.dart';
import '../support/profile_test_data.dart';
import '../support/test_tokens.dart';

void main() {
  late AppDependencies deps;
  late AuthTestBackend backend;
  const message = 'Proszę o pomoc z podróżą.';
  setUp(() async {
    deps = AppDependencies(
      config: AppConfig(apiBaseUrl: 'https://firefly.test/api/'),
      session: SessionController(tokenStore: MemoryTokenStore()),
    );
    await deps.session.signIn(testTokens());
    deps.api.dio.httpClientAdapter = backend = AuthTestBackend(
      (options) async =>
          AuthTestBackend.json(options.method == 'GET' ? profileJson : ''),
    );
  });
  tearDown(() => deps.dispose());
  Finder key(String value) => find.byKey(ValueKey(value));
  Widget host({double textScale = 1}) => MaterialApp(
    theme: AppTheme.dark,
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context)
          .copyWith(textScaler: TextScaler.linear(textScale)),
      child: child!,
    ),
    home: Builder(
      builder: (context) => Scaffold(
        body: FilledButton(
          key: const ValueKey('open-contact'),
          onPressed: () => showDialog<void>(
            context: context,
            barrierDismissible: false,
            builder: (_) => ContactDialog(repository: deps.profile),
          ),
          child: const Text('Kontakt'),
        ),
      ),
    ),
  );
  Future<void> start(
    WidgetTester tester, {
    bool settle = true,
    double textScale = 1,
  }) async {
    await tester.pumpWidget(host(textScale: textScale));
    await tester.tap(key('open-contact'));
    if (settle) {
      await tester.pumpAndSettle();
    } else {
      await tester.pump();
    }
  }

  Future<void> tap(WidgetTester tester, String value) async {
    await tester.ensureVisible(key(value));
    await tester.tap(key(value));
    await tester.pumpAndSettle();
  }

  int posts() =>
      backend.requests.where((r) => r.path == 'profile/contact').length;

  test(
    'validation shares trimmed minimum and UTF-16 backend maximum',
    () async {
      for (final invalid in [
        '',
        ' \n ',
        '123456789',
        'a' * 3001,
        '😀' * 1501,
      ]) {
        expect(ProfileRepository.contactMessageError(invalid), isNotNull);
        await expectLater(
          deps.profile.sendContactMessage(invalid),
          throwsA(isA<AuthFailure>()),
        );
      }
      for (final valid in ['1234567890', 'a' * 3000, '😀' * 1500]) {
        expect(ProfileRepository.contactMessageError(valid), isNull);
      }
      expect(backend.requests, isEmpty);
    },
  );

  test(
    'sends authenticated message only and accepts empty 200 response',
    () async {
      await deps.profile.sendContactMessage('  $message\n');
      final request = backend.requests.single;
      expect(request.method, 'POST');
      expect(request.uri.path, '/api/profile/contact');
      expect(request.data, {'message': message});
      expect(request.headers['Authorization'], startsWith('Bearer '));
    },
  );

  test(
    'does not silently retry a timeout or accept unconfirmed status',
    () async {
      deps.api.dio.httpClientAdapter = backend = AuthTestBackend(
        (options) async => throw DioException(
          requestOptions: options,
          type: DioExceptionType.receiveTimeout,
        ),
      );
      await expectLater(
        deps.profile.sendContactMessage(message),
        throwsA(isA<AuthFailure>()),
      );
      expect(posts(), 1);
      deps.api.dio.httpClientAdapter = AuthTestBackend(
        (_) async => AuthTestBackend.json('', 202),
      );
      await expectLater(
        deps.profile.sendContactMessage(message),
        throwsA(isA<AuthFailure>()),
      );
    },
  );

  testWidgets(
    'fresh profile email is read-only and short or overlong messages never post',
    (tester) async {
      await start(tester);
      final email = tester.widget<TextFormField>(key('contact-email'));
      expect(email.controller!.text, 'user@example.com');
      expect(
        tester
            .widget<EditableText>(
              find.descendant(
                of: key('contact-email'),
                matching: find.byType(EditableText),
              ),
            )
            .readOnly,
        isTrue,
      );
      for (final invalid in [
        '',
        '     ',
        '123456789',
        'a' * 3001,
        '😀' * 1501,
      ]) {
        await tester.enterText(key('contact-message'), invalid);
        await tap(tester, 'contact-send');
        expect(posts(), 0);
        expect(key('contact-success'), findsNothing);
      }
    },
  );

  testWidgets(
    'sending locks repeated taps, close and back until a real success',
    (tester) async {
      final pending = Completer<ResponseBody>();
      final started = Completer<void>();
      deps.api.dio.httpClientAdapter = backend = AuthTestBackend((options) {
        if (options.method == 'GET') {
          return Future.value(AuthTestBackend.json(profileJson));
        }
        started.complete();
        return pending.future;
      });
      await start(tester);
      await tester.enterText(key('contact-message'), message);
      final submit = tester
          .widget<FilledButton>(key('contact-send'))
          .onPressed!;
      submit();
      submit();
      for (var i = 0; i < 50 && !started.isCompleted; i++) {
        await tester.pump(const Duration(milliseconds: 20));
      }
      expect(started.isCompleted, isTrue);
      expect(posts(), 1);
      expect(
        tester.widget<FilledButton>(key('contact-send')).onPressed,
        isNull,
      );
      expect(
        tester.widget<TextButton>(key('contact-cancel')).onPressed,
        isNull,
      );
      expect(tester.widget<IconButton>(key('contact-close')).onPressed, isNull);
      await tester.binding.handlePopRoute();
      await tester.pump();
      expect(key('contact-dialog'), findsOneWidget);
      pending.complete(AuthTestBackend.json(''));
      await tester.pumpAndSettle();
      expect(key('contact-success'), findsOneWidget);
      expect(key('contact-message'), findsNothing);
      await tap(tester, 'contact-done');
      expect(key('contact-dialog'), findsNothing);
      expect(posts(), 1);
    },
  );

  for (final status in [400, 403, 429, 500]) {
    testWidgets('HTTP $status preserves message without success or logout', (
      tester,
    ) async {
      deps.api.dio.httpClientAdapter = backend = AuthTestBackend(
        (options) async => options.method == 'GET'
            ? AuthTestBackend.json(profileJson)
            : AuthTestBackend.json(
                '{"detail":"Nie wysłano wiadomości."}',
                status,
              ),
      );
      await start(tester);
      await tester.enterText(key('contact-message'), message);
      await tap(tester, 'contact-send');
      expect(key('contact-error'), findsOneWidget);
      expect(key('contact-success'), findsNothing);
      expect(
        tester.widget<TextFormField>(key('contact-message')).controller!.text,
        message,
      );
      expect(posts(), 1);
      expect(deps.session.isSignedIn, isTrue);
      await tap(tester, 'contact-close');
      expect(posts(), 1);
    });
  }

  testWidgets('retrying profile load preserves draft and sends no email', (
    tester,
  ) async {
    var failed = true;
    deps.api.dio.httpClientAdapter = backend = AuthTestBackend(
      (_) async => failed
          ? AuthTestBackend.json('{}', 500)
          : AuthTestBackend.json(profileJson),
    );
    await start(tester);
    expect(key('contact-email-error'), findsOneWidget);
    await tester.enterText(key('contact-message'), message);
    expect(tester.widget<FilledButton>(key('contact-send')).onPressed, isNull);
    failed = false;
    await tap(tester, 'contact-email-retry');
    expect(
      tester.widget<TextFormField>(key('contact-email')).controller!.text,
      'user@example.com',
    );
    expect(
      tester.widget<TextFormField>(key('contact-message')).controller!.text,
      message,
    );
    expect(posts(), 0);
  });

  testWidgets(
    'closing during profile load ignores a late response and disposes safely',
    (tester) async {
      final pending = Completer<ResponseBody>();
      deps.api.dio.httpClientAdapter = backend = AuthTestBackend(
        (_) => pending.future,
      );
      await start(tester, settle: false);
      await tester.pump(const Duration(milliseconds: 300));
      await tap(tester, 'contact-cancel');
      pending.complete(AuthTestBackend.json(profileJson));
      await tester.pumpAndSettle();
      expect(key('contact-dialog'), findsNothing);
      expect(posts(), 0);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'account change removes email, draft and late submission confirmation',
    (tester) async {
      final pending = Completer<ResponseBody>();
      deps.api.dio.httpClientAdapter = backend = AuthTestBackend(
        (options) async => options.method == 'GET'
            ? AuthTestBackend.json(profileJson)
            : pending.future,
      );
      await start(tester);
      await tester.enterText(key('contact-message'), message);
      await tester.tap(key('contact-send'));
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
      await tester.runAsync(() => deps.session.signOut());
      await tester.pumpAndSettle();
      pending.complete(AuthTestBackend.json(''));
      await tester.pumpAndSettle();
      expect(key('contact-dialog'), findsNothing);
      expect(key('contact-success'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    '401 invalidates rejected session without showing sent confirmation',
    (tester) async {
      deps.api.dio.httpClientAdapter = backend = AuthTestBackend(
        (options) async => options.method == 'GET'
            ? AuthTestBackend.json(profileJson)
            : AuthTestBackend.json('{}', 401),
      );
      await start(tester);
      await tester.enterText(key('contact-message'), message);
      await tester.runAsync(() async {
        tester.widget<FilledButton>(key('contact-send')).onPressed!();
        await Future<void>.delayed(const Duration(milliseconds: 20));
      });
      await tester.pumpAndSettle();
      expect(deps.session.isSignedIn, isFalse);
      expect(key('contact-success'), findsNothing);
      expect(posts(), 1);
    },
  );

  testWidgets(
    'profile and its settings open contact without discarding edited fields',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark,
          home: ProfilePage(
            repository: deps.profile,
            auth: deps.auth,
            imagePicker: TestProfileImagePicker(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tap(tester, 'profile-contact');
      expect(key('contact-dialog'), findsOneWidget);
      await tap(tester, 'contact-cancel');
      await tap(tester, 'profile-edit');
      await tester.enterText(key('profile-name-input'), 'draft_name');
      await tap(tester, 'profile-contact');
      await tap(tester, 'contact-close');
      expect(
        tester
            .widget<TextFormField>(key('profile-name-input'))
            .controller!
            .text,
        'draft_name',
      );
      expect(posts(), 0);
    },
  );

  testWidgets(
    'small screen, large text and keyboard can scroll through the form',
    (tester) async {
      tester.view.physicalSize = const Size(320, 600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await start(tester, textScale: 1.6);
      tester.view.viewInsets = const FakeViewPadding(bottom: 250);
      addTearDown(tester.view.resetViewInsets);
      await tester.pumpAndSettle();
      await tester.ensureVisible(key('contact-message'));
      await tester.enterText(key('contact-message'), message);
      await tester.ensureVisible(key('contact-cancel'));
      await tester.pumpAndSettle();
      await tap(tester, 'contact-cancel');
      expect(tester.takeException(), isNull);
      expect(posts(), 0);
    },
  );
}
