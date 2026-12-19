import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:go_router/go_router.dart';
import 'package:firefly_mobile/app/router/app_routes.dart';
import 'package:firefly_mobile/app/dependencies.dart';
import 'package:firefly_mobile/app/theme/app_theme.dart';
import 'package:firefly_mobile/core/config/app_config.dart';
import 'package:firefly_mobile/core/session/session_controller.dart';
import 'package:firefly_mobile/features/auth/data/auth_repository.dart';
import 'package:firefly_mobile/features/community/data/community_repository.dart';
import 'package:firefly_mobile/features/community/presentation/community_page.dart';
import 'package:firefly_mobile/features/community/presentation/community_search_controller.dart';
import 'package:firefly_mobile/features/community/presentation/public_profile_controller.dart';
import 'package:firefly_mobile/features/community/presentation/public_profile_page.dart';
import 'package:firefly_mobile/features/home/presentation/trip_details_page.dart';
import 'package:firefly_mobile/features/home/presentation/trip_summary_card.dart';
import 'package:firefly_mobile/shared/maps/route_map.dart';
import 'package:firefly_mobile/shared/maps/route_map_data.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/auth_test_backend.dart';
import '../support/dashboard_test_data.dart';
import '../support/memory_token_store.dart';
import '../support/test_tokens.dart';
import '../support/trip_details_test_data.dart';

void main() {
  late AppDependencies deps;
  late AuthTestBackend backend;
  final userId = tripId(900);
  Map<String, dynamic> profile([int index = 900]) => {
    'id': tripId(index),
    'userName': 'Podróżnik',
    'avatarUrl': null,
    'isPublic': true,
  };
  Map<String, dynamic> page(
    List<dynamic> items, {
    int number = 1,
    int size = 20,
    int? total,
  }) => {
    'items': items,
    'page': number,
    'pageSize': size,
    'totalCount': total ?? items.length,
    'hasMore': number * size < (total ?? items.length),
  };
  ResponseBody json(dynamic value, [int status = 200]) =>
      AuthTestBackend.json(jsonEncode(value), status);
  Future<ResponseBody> respond(RequestOptions options) async {
    if (options.path == 'community/users') return json(page([profile()]));
    if (options.path.endsWith('/trips')) {
      return json(page([tripJson(1)], size: 10));
    }
    if (options.path.contains('/trips/')) return json(tripDetailsJson());
    return json(profile());
  }

  setUp(() async {
    deps = AppDependencies(
      config: AppConfig(apiBaseUrl: 'https://firefly.test/api/'),
      session: SessionController(tokenStore: MemoryTokenStore()),
    );
    await deps.session.signIn(testTokens());
    deps.api.dio.httpClientAdapter = backend = AuthTestBackend(respond);
  });
  tearDown(() => deps.dispose());
  Finder key(String value) => find.byKey(ValueKey(value));
  Widget surface(
    BuildContext context,
    RouteMapData data,
    VoidCallback ready,
    VoidCallback error,
  ) {
    scheduleMicrotask(ready);
    return const ColoredBox(
      key: ValueKey('public-map-surface'),
      color: Colors.black,
    );
  }

  test('public DTO validates IDs, visibility, pagination and duplicate IDs, not names', () {
    final result = PublicProfileResults.fromJson(
      page([profile(), profile(901)]),
      1,
    );
    expect(result.items.map((p) => p.name).toSet(), hasLength(1));
    for (final invalid in [
      {...profile(), 'isPublic': false},
      {...profile(), 'id': 'wrong'},
      {...profile(), 'userName': 7},
    ]) {
      expect(() => PublicProfile.fromJson(invalid), throwsFormatException);
    }
    expect(
      () => PublicProfileResults.fromJson(page([profile(), profile()]), 1),
      throwsFormatException,
    );
    expect(
      () => PublicProfileResults.fromJson(page([], total: 25), 1),
      throwsFormatException,
    );
    expect(
      () => PublicProfileResults.fromJson(page([profile()]), 2),
      throwsFormatException,
    );
  });

  test(
    'uses authenticated scoped GET endpoints and existing stored geometry',
    () async {
      await deps.community.search('  podróżnik  ');
      await deps.community.profile(userId);
      await deps.community.trips(userId);
      final details = await deps.community.details(userId, tripId(1));
      expect(details.mapData.legs, hasLength(2));
      expect(backend.requests.first.queryParameters, {
        'query': 'podróżnik',
        'page': 1,
        'pageSize': 20,
      });
      expect(backend.requests[2].queryParameters, {'page': 1, 'pageSize': 10});
      expect(
        backend.requests.last.path,
        'community/users/$userId/trips/${tripId(1)}',
      );
      expect(
        backend.requests.every(
          (r) =>
              r.method == 'GET' &&
              r.headers['Authorization'] ==
                  'Bearer ${deps.session.accessToken}',
        ),
        isTrue,
      );
      expect(
        () => deps.community.details('../bad', tripId(1)),
        throwsA(isA<PublicProfileUnavailable>()),
      );
    },
  );

  test('rejects mismatched response IDs and malformed API data', () async {
    deps.api.dio.httpClientAdapter = AuthTestBackend(
      (_) async => json(profile(901)),
    );
    await expectLater(
      deps.community.profile(userId),
      throwsA(isA<AuthFailure>()),
    );
    deps.api.dio.httpClientAdapter = AuthTestBackend(
      (_) async => json(tripDetailsJson(index: 2)),
    );
    await expectLater(
      deps.community.details(userId, tripId(1)),
      throwsA(isA<AuthFailure>()),
    );
  });

  test(
    '429 prevents further network requests during cooldown without logging out',
    () async {
      deps.api.dio.httpClientAdapter = backend = AuthTestBackend(
        (_) async => json({}, 429),
      );
      await expectLater(
        deps.community.search('ola'),
        throwsA(isA<AuthFailure>()),
      );
      await expectLater(
        deps.community.profile(userId),
        throwsA(isA<AuthFailure>()),
      );
      expect(backend.requests, hasLength(1));
      expect(deps.session.isSignedIn, isTrue);
    },
  );

  test('profile paginates routes with at most two concurrent details and unique marker IDs', () async {
    var active = 0, peak = 0;
    deps.api.dio.httpClientAdapter = backend = AuthTestBackend((options) async {
      if (options.path.endsWith('/trips')) {
        final number = options.queryParameters['page'] as int;
        return json(
          page(
            List.generate(
              number == 1 ? 10 : 1,
              (i) => tripJson((number - 1) * 10 + i + 1),
            ),
            number: number,
            size: 10,
            total: 11,
          ),
        );
      }
      if (options.path.contains('/trips/')) {
        active++;
        if (active > peak) peak = active;
        await Future<void>.delayed(const Duration(milliseconds: 2));
        active--;
        final index = int.parse(options.path.split('/').last.split('-').last);
        return json(tripDetailsJson(index: index));
      }
      return respond(options);
    });
    final controller = PublicProfileController(deps.community, userId);
    addTearDown(controller.dispose);
    await controller.load();
    await controller.load(more: true);
    expect(peak, 2);
    expect(controller.trips, hasLength(11));
    expect(controller.details, hasLength(11));
    expect(controller.hasMore, isFalse);
    expect(
      controller.selection.map.points.map((p) => p.featureId).toSet(),
      hasLength(33),
    );
    expect(
      controller.selection.map.legs.map((p) => p.featureId).toSet(),
      hasLength(22),
    );
  });

  test(
    '403 from any route clears profile, routes and search without signing out',
    () async {
      final controller = PublicProfileController(deps.community, userId);
      addTearDown(controller.dispose);
      final search = CommunitySearchController(deps.community);
      addTearDown(search.dispose);
      search.changeQuery('ola');
      await search.load();
      await controller.load();
      expect(controller.profile, isNotNull);
      expect(controller.details, isNotEmpty);
      deps.api.dio.httpClientAdapter = AuthTestBackend(
        (_) async => json({}, 403),
      );
      await expectLater(
        deps.community.details(userId, tripId(1)),
        throwsA(isA<PublicProfileUnavailable>()),
      );
      expect(controller.profile, isNull);
      expect(controller.trips, isEmpty);
      expect(controller.details, isEmpty);
      expect(controller.selection.map.points, isEmpty);
      expect(search.items, isEmpty);
      expect(controller.error, contains('prywatny'));
      expect(deps.session.isSignedIn, isTrue);
      deps.api.dio.httpClientAdapter = AuthTestBackend(respond);
      await controller.load();
      expect(controller.profile, isNotNull);
    },
  );

  test('account changes clear loaded data and reject late requests', () async {
    final controller = PublicProfileController(deps.community, userId);
    addTearDown(controller.dispose);
    await controller.load();
    final pending = Completer<ResponseBody>();
    deps.api.dio.httpClientAdapter = AuthTestBackend((_) => pending.future);
    final result = deps.community.profile(userId);
    final assertion = expectLater(result, throwsA(isA<AuthFailure>()));
    await Future<void>.delayed(Duration.zero);
    await deps.session.signOut();
    pending.complete(json(profile()));
    await assertion;
    expect(controller.profile, isNull);
    expect(controller.details, isEmpty);
  });

  test(
    '404 and API failures clear data; partial map failures remain visible',
    () async {
      final controller = PublicProfileController(deps.community, userId);
      addTearDown(controller.dispose);
      deps.api.dio.httpClientAdapter = AuthTestBackend(
        (options) async =>
            options.path.contains('/trips/') ? json({}, 500) : respond(options),
      );
      await controller.load();
      expect(controller.profile, isNotNull);
      expect(controller.trips, hasLength(1));
      expect(controller.mapError, isNotNull);
      deps.api.dio.httpClientAdapter = AuthTestBackend(
        (_) async => json({}, 404),
      );
      await controller.load();
      expect(controller.profile, isNull);
      expect(controller.error, contains('Nie znaleziono'));
    },
  );

  testWidgets(
    'debounce cancels rapid typing and ignores late results after clear',
    (tester) async {
      final pending = Completer<ResponseBody>();
      deps.api.dio.httpClientAdapter = backend = AuthTestBackend(
        (_) => pending.future,
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark,
          home: Scaffold(body: CommunityPage(repository: deps.community)),
        ),
      );
      await tester.enterText(key('community-query'), 'ol');
      await tester.pump(const Duration(milliseconds: 200));
      await tester.enterText(key('community-query'), 'ola');
      await tester.pump(const Duration(milliseconds: 399));
      expect(backend.requests, isEmpty);
      await tester.pump(const Duration(milliseconds: 2));
      await tester.pump();
      expect(backend.requests, hasLength(1));
      await tester.tap(find.byTooltip('Wyczyść wyszukiwanie'));
      await tester.pump();
      pending.complete(json(page([profile()])));
      await tester.pumpAndSettle();
      expect(find.text('Podróżnik'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'search keeps equal names with different IDs and paginates, then disposes safely',
    (tester) async {
      deps.api.dio.httpClientAdapter = backend = AuthTestBackend((
        options,
      ) async {
        final number = options.queryParameters['page'] as int;
        return json(
          page(
            List.generate(
              number == 1 ? 20 : 1,
              (i) => profile(900 + (number - 1) * 20 + i),
            ),
            number: number,
            total: 21,
          ),
        );
      });
      final controller = CommunitySearchController(deps.community);
      controller.changeQuery('ola');
      await tester.runAsync(() => controller.load());
      expect(controller.items, hasLength(20));
      await tester.runAsync(() => controller.load(more: true));
      expect(controller.items, hasLength(21));
      expect(controller.hasMore, isFalse);
      controller.changeQuery('new');
      controller.dispose();
      await tester.pump(const Duration(seconds: 1));
      expect(backend.requests, hasLength(2));
    },
  );

  testWidgets(
    'public profile renders reused read-only cards and clears map on 403',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark,
          home: PublicProfilePage(
            userId: userId,
            repository: deps.community,
            mapSurfaceBuilder: surface,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(key('public-profile-name'), findsOneWidget);
      expect(find.byType(RouteMap), findsOneWidget);
      final list = find.byType(ListView).first;
      await tester.drag(list, const Offset(0, -600));
      await tester.pumpAndSettle();
      expect(find.byType(TripSummaryCard), findsOneWidget);
      expect(
        tester.widget<TripSummaryCard>(find.byType(TripSummaryCard)).onAction,
        isNull,
      );
      deps.api.dio.httpClientAdapter = AuthTestBackend(
        (_) async => json({}, 403),
      );
      await tester.tap(find.byTooltip('Odśwież profil'));
      await tester.pumpAndSettle();
      expect(find.byType(RouteMap), findsNothing);
      expect(find.byType(TripSummaryCard), findsNothing);
      expect(key('public-profile-name'), findsNothing);
      expect(find.text('Ten profil jest prywatny.'), findsOneWidget);
      expect(deps.session.isSignedIn, isTrue);
    },
  );

  testWidgets(
    'public trip uses scoped details, hides edit and clears geometry on refresh 403',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark,
          home: TripDetailsPage(
            tripId: tripId(1),
            repository: deps.trips,
            community: deps.community,
            publicUserId: userId,
            mapSurfaceBuilder: surface,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(RouteMap), findsOneWidget);
      await tester.drag(find.byType(ListView).first, const Offset(0, -3000));
      await tester.pumpAndSettle();
      expect(key('trip-details-edit'), findsNothing);
      expect(
        backend.requests.single.path,
        startsWith('community/users/$userId/trips/'),
      );
      deps.api.dio.httpClientAdapter = AuthTestBackend(
        (_) async => json({}, 403),
      );
      await tester.tap(find.byTooltip('Odśwież podróż'));
      await tester.pumpAndSettle();
      expect(find.byType(RouteMap), findsNothing);
      expect(find.text('Ten profil jest prywatny.'), findsOneWidget);
      expect(deps.session.isSignedIn, isTrue);
      expect(tester.takeException(), isNull);
    },
  );

  test(
    'refresh restarts a pending profile load and checks visibility immediately',
    () async {
      final controller = PublicProfileController(deps.community, userId);
      addTearDown(controller.dispose);
      final pending = Completer<ResponseBody>(), started = Completer<void>();
      deps.api.dio.httpClientAdapter = backend = AuthTestBackend((_) {
        if (!started.isCompleted) {
          started.complete();
          return pending.future;
        }
        return Future.value(json({}, 403));
      });
      final old = controller.load();
      await started.future;
      await controller.load();
      expect(backend.requests, hasLength(2));
      expect(controller.profile, isNull);
      expect(controller.error, contains('prywatny'));
      pending.complete(json(profile()));
      await old;
      expect(controller.profile, isNull);
    },
  );

  test('late search and details cannot restore a profile blocked by another request', () async {
    final pendingSearch = Completer<ResponseBody>(),
        pendingDetails = Completer<ResponseBody>();
    deps.api.dio.httpClientAdapter = AuthTestBackend((options) {
      if (options.path == 'community/users') return pendingSearch.future;
      if (options.path.contains('/trips/')) return pendingDetails.future;
      return Future.value(json({}, 403));
    });
    final search = expectLater(
      deps.community.search('ola'),
      throwsA(isA<AuthFailure>()),
    );
    final details = expectLater(
      deps.community.details(userId, tripId(1)),
      throwsA(isA<AuthFailure>()),
    );
    await Future<void>.delayed(Duration.zero);
    await expectLater(
      deps.community.profile(userId),
      throwsA(isA<PublicProfileUnavailable>()),
    );
    pendingSearch.complete(json(page([profile()])));
    pendingDetails.complete(json(tripDetailsJson()));
    await Future.wait([search, details]);
    expect(deps.community.unavailable(userId), isNotNull);
    deps.api.dio.httpClientAdapter = AuthTestBackend(respond);
    await deps.community.search('ola');
    expect(deps.community.unavailable(userId), isNull);
  });

  testWidgets(
    'public navigation opens read-only details and removes underlying profile after 403',
    (tester) async {
      var private = false;
      deps.api.dio.httpClientAdapter = AuthTestBackend(
        (options) async => private ? json({}, 403) : respond(options),
      );
      final router = GoRouter(
        initialLocation: AppRoutes.publicProfile(userId),
        routes: [
          GoRoute(
            path: '/community/users/:userId',
            builder: (_, state) => PublicProfilePage(
              userId: userId,
              repository: deps.community,
              mapSurfaceBuilder: surface,
            ),
          ),
          GoRoute(
            path: '/community/users/:userId/trips/:tripId',
            builder: (_, state) => TripDetailsPage(
              tripId: tripId(1),
              repository: deps.trips,
              community: deps.community,
              publicUserId: userId,
              mapSurfaceBuilder: surface,
            ),
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        MaterialApp.router(theme: AppTheme.dark, routerConfig: router),
      );
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.byType(TripSummaryCard),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Podróż 1'));
      await tester.pumpAndSettle();
      expect(key('trip-details-page'), findsOneWidget);
      private = true;
      await tester.tap(find.byTooltip('Odśwież podróż'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(key('public-profile-error'), findsOneWidget);
      expect(key('public-profile-name'), findsNothing);
      expect(find.byType(RouteMap), findsNothing);
      expect(deps.session.isSignedIn, isTrue);
    },
  );

  testWidgets('empty search and keyboard on narrow screen have no overflow', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 600);
    tester.view.devicePixelRatio = 1;
    tester.view.viewInsets = const FakeViewPadding(bottom: 250);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewInsets);
    deps.api.dio.httpClientAdapter = AuthTestBackend(
      (_) async => json(page([])),
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: Scaffold(
          body: MediaQuery(
            data: MediaQueryData(
              size: const Size(320, 600),
              textScaler: TextScaler.linear(1.5),
            ),
            child: CommunityPage(repository: deps.community),
          ),
        ),
      ),
    );
    await tester.scrollUntilVisible(
      key('community-query'),
      100,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.enterText(key('community-query'), 'ola');
    await tester.pump(const Duration(milliseconds: 450));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      key('community-empty'),
      100,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Nie znaleziono publicznych profili.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
