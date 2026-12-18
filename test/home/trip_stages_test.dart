import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:firefly_mobile/app/dependencies.dart';
import 'package:firefly_mobile/core/config/app_config.dart';
import 'package:firefly_mobile/core/session/session_controller.dart';
import 'package:firefly_mobile/features/auth/data/auth_repository.dart';
import 'package:firefly_mobile/features/home/data/trip_draft.dart';
import 'package:firefly_mobile/features/home/data/trip_route.dart';
import 'package:firefly_mobile/features/home/presentation/trip_stages_controller.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/auth_test_backend.dart';
import '../support/memory_token_store.dart';
import '../support/test_tokens.dart';
import '../support/trip_stages_test_data.dart';

void main() {
  late AppDependencies deps;
  late AuthTestBackend backend;
  setUp(() async {
    deps = AppDependencies(
      config: AppConfig(apiBaseUrl: 'https://firefly.test/api/'),
      session: SessionController(tokenStore: MemoryTokenStore()),
    );
    await deps.session.signIn(testTokens());
    deps.api.dio.httpClientAdapter = backend = AuthTestBackend(
      (request) async => AuthTestBackend.json(
        request.path == 'trips/transport-modes'
            ? transportJson()
            : request.path == 'places/search'
            ? placesJson(berlin)
            : previewJson(),
      ),
    );
  });
  tearDown(() => deps.dispose());

  test('authenticated contracts use API IDs, destination transport and no computed fields', () async {
    final modes = await deps.trips.transportModes();
    expect(modes.first.id, carMode.id);
    final places = await deps.trips.searchPlaces(' Ber ');
    expect(places.single.countryCode, 'DE');
    final route = await deps.trips.previewRoute(readyStops());
    expect(route.distanceMeters, 680000);
    expect(
      backend.requests.every(
        (r) =>
            r.headers['Authorization'] == 'Bearer ${deps.session.accessToken}',
      ),
      isTrue,
    );
    expect(backend.requests[1].queryParameters, {
      'query': 'Ber',
      'limit': 5,
      'language': 'pl',
    });
    final input = TripDraft(
      title: 'Journey',
      startDate: DateTime(2026, 12, 1),
      endDate: DateTime(2026, 12, 2),
      stops: readyStops(),
    );
    await deps.trips.create(input);
    final data = backend.requests.last.data as Map;
    final stops = data['stops'] as List;
    expect(stops.first['transportModeId'], isNull);
    expect(stops.last['transportModeId'], carMode.id);
    expect(stops.last['latitude'], vienna.latitude);
    expect(data.containsKey('routeGeometry'), isFalse);
    expect(data.containsKey('totalDistanceMeters'), isFalse);
    expect(stops.last.containsKey('countryCode'), isFalse);
  });

  test('minimum stops, selected suggestions, each leg and max 50 are validated without HTTP', () async {
    for (final stops in <List<TripStopDraft>>[
      [],
      [readyStops().first],
      [const TripStopDraft(localId: 0), readyStops().last],
      [readyStops().first, const TripStopDraft(localId: 1, place: vienna)],
      List.generate(
        51,
        (i) => TripStopDraft(localId: i, place: berlin, transport: carMode),
      ),
    ]) {
      await expectLater(
        deps.trips.previewRoute(stops),
        throwsA(isA<AuthFailure>()),
      );
    }
    expect(await deps.trips.searchPlaces('ab'), isEmpty);
    expect(backend.requests, isEmpty);
  });

  test(
    'malformed provider DTOs never become selectable locations or routes',
    () async {
      expect(
        () => PlaceSuggestion.fromJson({'latitude': double.nan}),
        throwsFormatException,
      );
      expect(
        () => TransportMode.fromJson({'id': 'wrong'}),
        throwsFormatException,
      );
      deps.api.dio.httpClientAdapter = AuthTestBackend(
        (_) async =>
            AuthTestBackend.json('{"places":[{}],"attribution":"test"}'),
      );
      await expectLater(
        deps.trips.searchPlaces('Berlin'),
        throwsA(isA<AuthFailure>()),
      );
      deps.api.dio.httpClientAdapter = AuthTestBackend(
        (_) async => AuthTestBackend.json('{"totalDistanceMeters":-1}'),
      );
      await expectLater(
        deps.trips.previewRoute(readyStops()),
        throwsA(isA<AuthFailure>()),
      );
      final invalid = jsonDecode(previewJson());
      invalid['legs'][0]['toStopIndex'] = 99;
      expect(
        () => TripRoutePreview.fromJson(invalid, stopCount: 2),
        throwsFormatException,
      );
    },
  );

  test(
    'reordering and removing reset changed legs and invalidate preview',
    () async {
      final controller = TripStagesController(
        deps.trips,
        initialStops: readyStops(),
      );
      addTearDown(controller.dispose);
      await controller.loadModes();
      await controller.calculate();
      expect(controller.preview, isNotNull);
      controller.move(0, 1);
      expect(controller.stops.map((s) => s.place!.name), ['Vienna', 'Berlin']);
      expect(controller.stops.last.transport, isNull);
      expect(controller.preview, isNull);
      controller.setTransport(0, planeMode);
      expect(controller.stops.last.transport!.id, planeMode.id);
      controller.add();
      controller.setPlace(controller.stops.last.localId, berlin);
      controller.setTransport(controller.stops.last.localId, carMode);
      controller.remove(1);
      expect(controller.stops.last.transport, isNull);
      expect(controller.stops.first.place!.name, 'Vienna');
    },
  );

  test('edited query clears selected coordinates and obsolete preview response is discarded', () async {
    final pending = Completer<ResponseBody>();
    deps.api.dio.httpClientAdapter = AuthTestBackend(
      (request) => request.path == 'trips/route-preview'
          ? pending.future
          : Future.value(AuthTestBackend.json(transportJson())),
    );
    final controller = TripStagesController(
      deps.trips,
      initialStops: readyStops(),
    );
    addTearDown(controller.dispose);
    await controller.loadModes();
    final calculate = controller.calculate();
    await Future<void>.delayed(Duration.zero);
    controller.setPlace(0, null, query: 'New query');
    pending.complete(AuthTestBackend.json(previewJson()));
    await calculate;
    expect(controller.preview, isNull);
    expect(controller.stops.first.place, isNull);
    expect(controller.stops.first.query, 'New query');
    expect(controller.calculating, isFalse);
  });

  test(
    'transport and route errors preserve draft and permit explicit retry',
    () async {
      deps.api.dio.httpClientAdapter = backend = AuthTestBackend(
        (_) async => AuthTestBackend.json('{}', 503),
      );
      final controller = TripStagesController(
        deps.trips,
        initialStops: readyStops(),
      );
      addTearDown(controller.dispose);
      await controller.loadModes();
      expect(controller.modesError, isNotNull);
      expect(controller.stops.first.place!.name, 'Berlin');
      deps.api.dio.httpClientAdapter = AuthTestBackend(
        (request) async => AuthTestBackend.json(
          request.path == 'trips/transport-modes'
              ? transportJson()
              : previewJson(),
        ),
      );
      await controller.loadModes();
      expect(controller.modesError, isNull);
      await controller.calculate();
      expect(controller.preview, isNotNull);
    },
  );

  for (final status in [422, 429, 502, 503, 504]) {
    test('HTTP $status is surfaced without automatic route retry', () async {
      deps.api.dio.httpClientAdapter = backend = AuthTestBackend(
        (_) async =>
            AuthTestBackend.json('{"detail":"Routing failed"}', status),
      );
      await expectLater(
        deps.trips.previewRoute(readyStops()),
        throwsA(isA<AuthFailure>()),
      );
      expect(backend.requests, hasLength(1));
    });
  }
}
