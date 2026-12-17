import '../support/dashboard_test_data.dart';

import 'dart:async';

import 'package:dio/dio.dart';
import 'package:firefly_mobile/app/dependencies.dart';
import 'package:firefly_mobile/app/firefly_app.dart';
import 'package:firefly_mobile/app/router/app_router.dart';
import 'package:firefly_mobile/app/router/app_routes.dart';
import 'package:firefly_mobile/app/theme/app_theme.dart';
import 'package:firefly_mobile/core/config/app_config.dart';
import 'package:firefly_mobile/core/session/session_controller.dart';
import 'package:firefly_mobile/core/session/session_tokens.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../support/auth_test_backend.dart';
import '../support/memory_token_store.dart';

void main() {
  late MemoryTokenStore store;
  late AppDependencies dependencies;
  late AuthTestBackend backend;
  setUp(() {
    store = MemoryTokenStore();
    dependencies = AppDependencies(
      config: AppConfig(apiBaseUrl: 'https://firefly.test/api/'),
      session: SessionController(tokenStore: store),
    );
    backend = AuthTestBackend(
      (request) async => AuthTestBackend.json(
        request.uri.path.endsWith('/trips') ? emptyTripsJson : '',
      ),
    );
    dependencies.api.dio.httpClientAdapter = backend;
  });
  tearDown(() => dependencies.dispose());

  Finder field(String name) => find.byKey(ValueKey(name));
  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> start(
    WidgetTester tester, {
    bool reset = false,
    bool prefilled = false,
  }) async {
    await tester.pumpWidget(FireflyApp(dependencies: dependencies));
    await tester.pumpAndSettle();
    final router = GoRouter.of(tester.element(find.byType(Scaffold).first));
    router.go(
      Uri(
        path: reset ? AppRoutes.resetPassword : AppRoutes.forgotPassword,
        queryParameters: prefilled
            ? {'email': 'user@example.com', 'token': 'CfDJ+raw/token=='}
            : null,
      ).toString(),
    );
    await tester.pumpAndSettle();
  }

  Future<void> passwords(
    WidgetTester tester, {
    String password = 'Password1!',
    String confirmation = 'Password1!',
  }) async {
    await tester.enterText(field('reset-password'), password);
    await tester.enterText(field('reset-confirmation'), confirmation);
  }

  testWidgets('login opens recovery and invalid email never contacts API', (
    tester,
  ) async {
    await tester.pumpWidget(FireflyApp(dependencies: dependencies));
    await tester.pumpAndSettle();
    await tap(tester, field('onboarding-login'));
    await tap(tester, find.text('Nie pamiętam hasła'));
    expect(find.text('ZMIANA HASŁA'), findsOneWidget);
    await tester.enterText(field('recovery-email'), 'invalid');
    await tap(tester, field('recovery-submit'));
    expect(find.text('Podaj poprawny adres e-mail.'), findsOneWidget);
    expect(backend.requests, isEmpty);
  });

  testWidgets(
    'recovery locks inputs and navigation while sending, then shows generic confirmation',
    (tester) async {
      final response = Completer<ResponseBody>();
      dependencies.api.dio.httpClientAdapter = AuthTestBackend(
        (_) => response.future,
      );
      await start(tester);
      await tester.enterText(field('recovery-email'), 'unknown@example.com');
      final submit = field('recovery-submit');
      await tester.ensureVisible(submit);
      await tester.tap(submit);
      await tester.pump();
      expect(
        tester.widget<TextFormField>(field('recovery-email')).enabled,
        isFalse,
      );
      expect(tester.widget<FilledButton>(submit).onPressed, isNull);
      expect(
        tester.widget<TextButton>(field('open-password-reset')).onPressed,
        isNull,
      );
      await tester.binding.handlePopRoute();
      await tester.pump();
      expect(find.text('ZMIANA HASŁA'), findsOneWidget);
      response.complete(AuthTestBackend.json(''));
      await tester.pumpAndSettle();
      expect(field('recovery-sent'), findsOneWidget);
      expect(
        find.textContaining('Jeśli konto z tym adresem istnieje'),
        findsOneWidget,
      );
      expect(tester.widget<FilledButton>(submit).onPressed, isNull);
      await tester.enterText(field('recovery-email'), 'another@example.com');
      await tester.pump();
      expect(tester.widget<FilledButton>(submit).onPressed, isNotNull);
    },
  );

  testWidgets('recovery displays API failure and permits retry', (
    tester,
  ) async {
    dependencies.api.dio.httpClientAdapter = AuthTestBackend(
      (_) async => AuthTestBackend.json(
        '{"detail":"Nieprawidłowy adres frontendu."}',
        400,
      ),
    );
    await start(tester);
    await tester.enterText(field('recovery-email'), 'user@example.com');
    await tap(tester, field('recovery-submit'));
    expect(find.text('Nieprawidłowy adres frontendu.'), findsOneWidget);
    expect(field('recovery-sent'), findsNothing);
    dependencies.api.dio.httpClientAdapter = backend;
    await tap(tester, field('recovery-submit'));
    expect(field('recovery-sent'), findsOneWidget);
    await tap(tester, field('open-password-reset'));
    expect(field('reset-token'), findsOneWidget);
    expect(
      tester.widget<TextFormField>(field('recovery-email')).controller!.text,
      'user@example.com',
    );
  });

  testWidgets(
    'reset validates token, email, password policy and matching passwords',
    (tester) async {
      await start(tester, reset: true);
      await passwords(tester, password: 'weak', confirmation: 'different');
      await tap(tester, field('recovery-submit'));
      expect(
        find.textContaining('Wklej poprawny link lub token'),
        findsOneWidget,
      );
      expect(find.text('Podaj adres e-mail.'), findsOneWidget);
      expect(find.textContaining('Hasło: minimum 8 znaków'), findsOneWidget);
      expect(find.text('Hasła muszą być identyczne.'), findsOneWidget);
      expect(backend.requests, isEmpty);
    },
  );

  testWidgets(
    'pasted mail link imports email and decodes token once before reset',
    (tester) async {
      await start(tester, reset: true);
      await tester.enterText(
        field('reset-token'),
        'https://firefly.example/reset-password?token=CfDJ%2Braw%2Ftoken%3D%3D&email=alice%2Btravel%40example.com',
      );
      await tester.pumpAndSettle();
      expect(find.text('Dla: alice+travel@example.com'), findsOneWidget);
      expect(field('reset-token'), findsNothing);
      await passwords(tester);
      await tap(tester, field('recovery-submit'));
      expect(backend.requests.single.data, {
        'email': 'alice+travel@example.com',
        'token': 'CfDJ+raw/token==',
        'newPassword': 'Password1!',
      });
      expect(field('reset-success'), findsOneWidget);
      expect(field('reset-password'), findsNothing);
      expect(dependencies.session.isSignedIn, isFalse);
      await tap(tester, find.text('Wróć do logowania'));
      expect(find.text('LOGOWANIE'), findsOneWidget);
    },
  );

  testWidgets(
    'raw token can be entered manually and rejected token keeps form usable',
    (tester) async {
      dependencies.api.dio.httpClientAdapter = AuthTestBackend(
        (_) async => AuthTestBackend.json(
          '{"detail":"Token wygasł lub został wykorzystany."}',
          400,
        ),
      );
      await start(tester, reset: true);
      await tester.enterText(field('reset-token'), 'CfDJ+raw/token==');
      await tester.enterText(field('recovery-email'), 'user@example.com');
      await passwords(tester);
      await tap(tester, field('recovery-submit'));
      expect(
        find.text('Token wygasł lub został wykorzystany.'),
        findsOneWidget,
      );
      expect(field('reset-success'), findsNothing);
      expect(
        tester.widget<TextFormField>(field('reset-password')).controller!.text,
        'Password1!',
      );
      dependencies.api.dio.httpClientAdapter = backend;
      await tap(tester, field('recovery-submit'));
      expect(field('reset-success'), findsOneWidget);
    },
  );

  testWidgets(
    'signed-in user can reset password and remains on confirmation after session clearing',
    (tester) async {
      await dependencies.session.signIn(
        SessionTokens(accessToken: 'access', refreshToken: 'refresh'),
      );
      await start(tester, reset: true, prefilled: true);
      store.failClears = true;
      await passwords(tester);
      await tap(tester, field('recovery-submit'));
      expect(field('reset-success'), findsOneWidget);
      expect(field('reset-storage-warning'), findsOneWidget);
      expect(dependencies.session.isSignedIn, isFalse);
      expect(
        backend.requests.where((r) => r.uri.path.endsWith('/reset-password')),
        hasLength(1),
      );
    },
  );

  testWidgets(
    'reset route and encoded credentials survive initialization through splash',
    (tester) async {
      final router = createAppRouter(dependencies.session, dependencies.auth);
      addTearDown(router.dispose);
      await tester.pumpWidget(
        MaterialApp.router(theme: AppTheme.dark, routerConfig: router),
      );
      router.go(
        Uri(
          path: AppRoutes.resetPassword,
          queryParameters: {
            'email': 'alice+travel@example.com',
            'token': 'CfDJ+raw/token==',
          },
        ).toString(),
      );
      await tester.pumpAndSettle();
      expect(find.text('ładowanie...'), findsOneWidget);
      await dependencies.session.restore();
      await tester.pumpAndSettle();
      expect(find.text('Dla: alice+travel@example.com'), findsOneWidget);
      await passwords(tester);
      await tap(tester, field('recovery-submit'));
      expect(backend.requests.single.data['token'], 'CfDJ+raw/token==');
    },
  );

  testWidgets(
    'recovery and reset fit small screens, keyboard and double text',
    (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      tester.view.viewInsets = const FakeViewPadding(bottom: 220);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetViewInsets);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await start(tester);
      await tester.ensureVisible(field('recovery-submit'));
      expect(field('recovery-submit').hitTestable(), findsOneWidget);
      await tap(tester, field('open-password-reset'));
      await tester.enterText(field('reset-token'), 'token');
      await tester.enterText(field('recovery-email'), 'user@example.com');
      await passwords(tester);
      await tap(tester, field('recovery-submit'));
      expect(field('reset-success'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
