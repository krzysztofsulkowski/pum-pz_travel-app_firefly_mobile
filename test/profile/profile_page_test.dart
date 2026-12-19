import '../support/dashboard_test_data.dart';

import 'dart:async';

import 'package:dio/dio.dart';
import 'package:firefly_mobile/app/dependencies.dart';
import 'package:firefly_mobile/app/firefly_app.dart';
import 'package:firefly_mobile/app/router/app_routes.dart';
import 'package:firefly_mobile/app/theme/app_theme.dart';
import 'package:firefly_mobile/core/config/app_config.dart';
import 'package:firefly_mobile/core/session/session_controller.dart';
import 'package:firefly_mobile/features/profile/presentation/profile_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../support/auth_test_backend.dart';
import '../support/memory_token_store.dart';
import '../support/profile_test_data.dart';
import '../support/test_tokens.dart';

void main() {
  late MemoryTokenStore store;
  late AppDependencies deps;
  late AuthTestBackend backend;
  late TestProfileImagePicker picker;
  var hasPassword = true;
  setUp(() async {
    hasPassword = true;
    store = MemoryTokenStore();
    picker = TestProfileImagePicker();
    deps = AppDependencies(
      config: AppConfig(apiBaseUrl: 'https://firefly.test/api/'),
      session: SessionController(tokenStore: store),
      profileImagePicker: picker,
    );
    backend = AuthTestBackend((request) async {
      if (request.uri.path.endsWith('/trips')) {
        return AuthTestBackend.json(emptyTripsJson);
      }
      if (request.uri.path.endsWith('/me')) {
        return AuthTestBackend.json(
          profileJson.replaceFirst(
            '"hasPassword":true',
            '"hasPassword":$hasPassword',
          ),
        );
      }
      if (request.uri.path.endsWith('/update-profile')) {
        return AuthTestBackend.json(updatedProfileJson);
      }
      if (request.uri.path.endsWith('/visibility')) {
        return AuthTestBackend.json('{"isPublic":false}');
      }
      return AuthTestBackend.json('');
    });
    deps.api.dio.httpClientAdapter = backend;
  });
  tearDown(() => deps.dispose());
  Finder key(String value) => find.byKey(ValueKey(value));
  Future<void> tap(WidgetTester tester, Finder target) async {
    await tester.ensureVisible(target);
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  Future<void> start(
    WidgetTester tester, {
    bool fullApp = false,
    bool settle = true,
  }) async {
    await deps.session.signIn(testTokens());
    if (fullApp) {
      await tester.pumpWidget(FireflyApp(dependencies: deps));
      await tester.pumpAndSettle();
      GoRouter.of(tester.element(find.byType(Scaffold).first))
          .go(AppRoutes.profile);
      await tester.pump();
    } else {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark,
          home: ProfilePage(
            repository: deps.profile,
            auth: deps.auth,
            imagePicker: picker,
          ),
        ),
      );
    }
    if (settle) await tester.pumpAndSettle();
  }

  Future<void> fillPasswords(
    WidgetTester tester, {
    String current = 'OldPassword1!',
    String password = 'NewPassword1!',
    String confirmation = 'NewPassword1!',
  }) async {
    if (hasPassword) {
      await tester.enterText(key('profile-current-password'), current);
    }
    await tester.enterText(key('profile-new-password'), password);
    await tester.enterText(key('profile-password-confirmation'), confirmation);
  }

  testWidgets('loads profile data and contact entry without fabricated stats', (
    tester,
  ) async {
    await start(tester);
    expect(find.text('traveler'), findsOneWidget);
    expect(find.text('user@example.com'), findsOneWidget);
    expect(
      tester.widget<SwitchListTile>(key('profile-visibility')).value,
      isTrue,
    );
    expect(key('profile-contact'), findsOneWidget);
    expect(key('contact-dialog'), findsNothing);
    expect(find.text('—'), findsNWidgets(2));
  });
  testWidgets('load error allows retry and logout', (tester) async {
    deps.api.dio.httpClientAdapter = AuthTestBackend(
      (_) async => AuthTestBackend.json('{}', 500),
    );
    await start(tester);
    expect(key('profile-error'), findsOneWidget);
    expect(key('profile-logout'), findsOneWidget);
    deps.api.dio.httpClientAdapter = backend;
    await tap(tester, find.text('Spróbuj ponownie'));
    expect(find.text('traveler'), findsOneWidget);
  });
  testWidgets(
    'name validation blocks invalid updates then saves server response',
    (tester) async {
      await start(tester);
      await tap(tester, key('profile-edit'));
      await tester.enterText(key('profile-name-input'), 'x');
      await tap(tester, key('profile-save'));
      expect(
        find.text('Nazwa użytkownika musi mieć od 3 do 50 znaków.'),
        findsOneWidget,
      );
      expect(backend.requests, hasLength(1));
      await tester.enterText(key('profile-name-input'), 'new_name');
      await tap(tester, key('profile-save'));
      expect(find.text('new_name'), findsOneWidget);
      expect(find.text('Profil został zapisany.'), findsOneWidget);
    },
  );
  testWidgets(
    'picking an image requires explicit save and cancellation keeps the profile',
    (tester) async {
      await start(tester);
      await tap(tester, key('profile-edit'));
      await tap(tester, key('profile-pick-image'));
      expect(picker.picks, 1);
      expect(backend.requests, hasLength(1));
      picker.selected = testProfileImage();
      await tap(tester, key('profile-pick-image'));
      expect(find.text('Odrzuć wybrane zdjęcie'), findsOneWidget);
      expect(backend.requests, hasLength(1));
      await tap(tester, key('profile-save'));
      final request = backend.requests.last;
      expect((request.data as FormData).files.single.key, 'Avatar');
    },
  );
  testWidgets('visibility remains unchanged when API rejects the update', (
    tester,
  ) async {
    await start(tester);
    deps.api.dio.httpClientAdapter = AuthTestBackend(
      (_) async =>
          AuthTestBackend.json('{"detail":"Nie zapisano widoczności."}', 400),
    );
    await tap(tester, key('profile-visibility'));
    expect(
      tester.widget<SwitchListTile>(key('profile-visibility')).value,
      isTrue,
    );
    expect(find.text('Nie zapisano widoczności.'), findsOneWidget);
    deps.api.dio.httpClientAdapter = backend;
    await tap(tester, key('profile-visibility'));
    expect(
      tester.widget<SwitchListTile>(key('profile-visibility')).value,
      isFalse,
    );
  });
  testWidgets('pending save locks fields, navigation and other mutations', (
    tester,
  ) async {
    await start(tester);
    await tap(tester, key('profile-edit'));
    final response = Completer<ResponseBody>();
    deps.api.dio.httpClientAdapter = AuthTestBackend((_) => response.future);
    await tester.ensureVisible(key('profile-save'));
    await tester.tap(key('profile-save'));
    await tester.pump();
    expect(
      tester.widget<TextFormField>(key('profile-name-input')).enabled,
      isFalse,
    );
    expect(key('profile-visibility'), findsNothing);
    expect(key('profile-logout'), findsNothing);
    expect(
      tester.widget<TextButton>(key('profile-edit-cancel')).onPressed,
      isNull,
    );
    response.complete(AuthTestBackend.json(updatedProfileJson));
    await tester.pumpAndSettle();
    expect(find.text('Profil został zapisany.'), findsOneWidget);
  });
  testWidgets(
    'password validation rejects weak or mismatched passwords without sending',
    (tester) async {
      await start(tester);
      await tap(tester, key('profile-edit'));
      await fillPasswords(
        tester,
        current: '',
        password: 'weak',
        confirmation: 'other',
      );
      await tap(tester, key('profile-save'));
      expect(find.text('Podaj hasło.'), findsOneWidget);
      expect(find.textContaining('Hasło: minimum 8 znaków'), findsOneWidget);
      expect(find.text('Hasła muszą być identyczne.'), findsOneWidget);
      expect(backend.requests, hasLength(1));
    },
  );
  testWidgets(
    'password change clears the session and redirects to login with confirmation',
    (tester) async {
      await start(tester, fullApp: true);
      await tap(tester, key('profile-edit'));
      await fillPasswords(tester);
      await tap(tester, key('profile-save'));
      expect(find.text('LOGOWANIE'), findsOneWidget);
      expect(
        find.text('Hasło zostało zmienione. Zaloguj się ponownie.'),
        findsOneWidget,
      );
      expect(store.tokens, isNull);
    },
  );
  testWidgets(
    'OAuth account can set a first password without an old password',
    (tester) async {
      hasPassword = false;
      await start(tester);
      await tap(tester, key('profile-edit'));
      expect(key('profile-current-password'), findsNothing);
      await fillPasswords(tester);
      await tap(tester, key('profile-save'));
      expect(backend.requests.last.data, {'newPassword': 'NewPassword1!'});
      expect(store.tokens, isNull);
    },
  );
  testWidgets(
    'logout confirmation can be cancelled and completed logout lands on login',
    (tester) async {
      await start(tester, fullApp: true);
      await tap(tester, key('profile-logout'));
      await tap(tester, key('profile-logout-cancel'));
      expect(deps.session.isSignedIn, isTrue);
      expect(backend.requests, hasLength(2));
      await tap(tester, key('profile-logout'));
      await tap(tester, key('profile-logout-confirm'));
      expect(find.text('LOGOWANIE'), findsOneWidget);
      expect(store.tokens, isNull);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Twój profil'), findsNothing);
    },
  );
  testWidgets('offline logout displays revocation warning on login', (
    tester,
  ) async {
    await start(tester, fullApp: true);
    deps.api.dio.httpClientAdapter = AuthTestBackend(
      (request) async => throw DioException(
        requestOptions: request,
        type: DioExceptionType.connectionTimeout,
      ),
    );
    await tap(tester, key('profile-logout'));
    await tap(tester, key('profile-logout-confirm'));
    expect(find.text('LOGOWANIE'), findsOneWidget);
    expect(find.textContaining('na serwerze'), findsOneWidget);
    expect(store.tokens, isNull);
  });
  testWidgets(
    'cancel and system back discard unsaved profile and password edits',
    (tester) async {
      await start(tester);
      await tap(tester, key('profile-edit'));
      await tester.enterText(key('profile-name-input'), 'draft_name');
      await fillPasswords(tester);
      await tap(tester, key('profile-edit-cancel'));
      expect(find.text('traveler'), findsOneWidget);
      expect(backend.requests, hasLength(1));
      await tap(tester, key('profile-edit'));
      expect(
        tester
            .widget<TextFormField>(key('profile-new-password'))
            .controller!
            .text,
        isEmpty,
      );
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(key('profile-edit'), findsOneWidget);
      expect(backend.requests, hasLength(1));
    },
  );
  testWidgets('password failure preserves editing after profile was saved', (
    tester,
  ) async {
    await start(tester);
    deps.api.dio.httpClientAdapter = AuthTestBackend(
      (request) async => request.uri.path.endsWith('/change-password')
          ? AuthTestBackend.json(
              '{"detail":"Incorrect current password."}',
              400,
            )
          : AuthTestBackend.json(updatedProfileJson),
    );
    await tap(tester, key('profile-edit'));
    await tester.enterText(key('profile-name-input'), 'new_name');
    await fillPasswords(tester);
    await tap(tester, key('profile-save'));
    expect(key('profile-name-input'), findsOneWidget);
    expect(find.text('Profil został zapisany.'), findsOneWidget);
    expect(key('profile-error'), findsOneWidget);
    expect(deps.session.isSignedIn, isTrue);
    await tap(tester, key('profile-edit-cancel'));
    expect(find.text('new_name'), findsOneWidget);
  });
  testWidgets('profile forms fit small screens, keyboard and double text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    tester.view.viewInsets = const FakeViewPadding(bottom: 220);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewInsets);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await start(tester);
    await tap(tester, key('profile-edit'));
    await tester.ensureVisible(key('profile-save'));
    expect(key('profile-save').hitTestable(), findsOneWidget);
    await fillPasswords(tester);
    await tester.ensureVisible(key('profile-save'));
    expect(key('profile-save').hitTestable(), findsOneWidget);
  });
}
