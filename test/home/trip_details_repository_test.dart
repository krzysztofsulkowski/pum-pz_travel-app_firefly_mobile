import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:firefly_mobile/app/dependencies.dart';
import 'package:firefly_mobile/core/config/app_config.dart';
import 'package:firefly_mobile/core/session/session_controller.dart';
import 'package:firefly_mobile/features/auth/data/auth_repository.dart';
import 'package:firefly_mobile/features/home/data/trip_details.dart';
import 'package:firefly_mobile/features/home/data/trip_repository.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/auth_test_backend.dart';
import '../support/dashboard_test_data.dart';
import '../support/memory_token_store.dart';
import '../support/test_tokens.dart';
import '../support/trip_details_test_data.dart';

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
      (_) async => AuthTestBackend.json(jsonEncode(tripDetailsJson())),
    );
  });
  tearDown(() => deps.dispose());

  test(
    'gets details with JWT and never recalculates or mutates a trip',
    () async {
      final trip = await deps.trips.details(tripId(1));
      expect(trip.title, 'Podróż 1');
      expect(backend.requests, hasLength(1));
      final request = backend.requests.single;
      expect(request.uri.path, '/api/trips/${tripId(1)}');
      expect(request.method, 'GET');
      expect(
        request.headers['Authorization'],
        'Bearer ${deps.session.accessToken}',
      );
      expect(request.queryParameters, isEmpty);
    },
  );

  test('retains all editable identifiers, timestamps, countries and calculated fields', () {
    final json = tripDetailsJson();
    (json['countries'] as List).add({
      'countryCode': 'DE',
      'countryName': 'Niemcy',
      'isTransitOnly': true,
    });
    final trip = TripDetails.fromJson(json);
    expect(trip.dateLabel, '05–10.03.2026');
    expect(trip.description, json['description']);
    expect(trip.createdAt, DateTime.utc(2026, 3, 1, 10));
    expect(trip.updatedAt, DateTime.utc(2026, 3, 10, 15));
    expect(trip.countries.last.isTransitOnly, isTrue);
    expect(trip.summary.countries, ['Polska']);
    expect(trip.totalDistanceMeters, 25000);
    expect(trip.totalDurationSeconds, 7200);
    final stop = trip.stops[1];
    expect(stop.id, tripId(101));
    expect(stop.orderIndex, 1);
    expect(stop.description, 'Opis punktu 1');
    expect(stop.externalPlaceId, 'external-1');
    expect(stop.transportModeId, json['stops'][1]['transportModeId']);
    expect(stop.transportModeCode, 'car');
    expect(stop.arrivalDate, DateTime.utc(2026, 3, 5, 12, 30));
    expect(stop.departureDate, DateTime.utc(2026, 3, 5, 13));
    expect(stop.distanceFromPreviousMeters, 12500);
    expect(stop.durationFromPreviousSeconds, 3600);
    expect(
      trip.mapData.legs.first.geometry.toJson(),
      jsonDecode(json['routeGeometry'])['features'][0]['geometry'],
    );
    expect(trip.mapData.pointSource['features'][1]['geometry']['coordinates'], [
      16.1,
      50.1,
    ]);
    expect(identical(trip.mapData, trip.mapData), isTrue);
    expect(() => trip.stops.clear(), throwsUnsupportedError);
    expect(() => trip.countries.clear(), throwsUnsupportedError);
  });

  test('orders points by orderIndex, keeps identical names, and uses arrival transport', () {
    final json = tripDetailsJson();
    json['stops'][0]['name'] = json['stops'][1]['name'] = 'Leśnica';
    json['stops'] = (json['stops'] as List).reversed.toList();
    final trip = TripDetails.fromJson(json);
    expect(trip.stops.map((s) => s.orderIndex), [0, 1, 2]);
    expect(trip.stops.where((s) => s.name == 'Leśnica'), hasLength(2));
    expect(trip.stops[1].transportModeCode, 'car');
    expect(trip.stops[2].transportModeCode, 'plane');
  });

  test(
    'old trip without stops, description, dates or geometry remains readable',
    () {
      final json = tripDetailsJson(count: 0)
        ..addAll({
          'description': null,
          'startDate': null,
          'endDate': null,
          'totalDistanceMeters': null,
        });
      final trip = TripDetails.fromJson(json);
      expect(trip.stops, isEmpty);
      expect(trip.mapData.hasGeometry, isFalse);
      expect(trip.geometryInvalid, isFalse);
      expect(trip.description, isNull);
      expect(trip.dateLabel, 'Daty nie zostały podane');
      final one = TripDetails.fromJson(tripDetailsJson(count: 1));
      expect(one.mapData.points, hasLength(1));
    },
  );

  test('invalid geometry is isolated from trip metadata and timeline', () {
    for (final raw in [
      'bad JSON',
      {'type': 'Point'},
      jsonEncode({
        'type': 'FeatureCollection',
        'features': [
          {
            'type': 'Feature',
            'properties': {
              'fromStopIndex': 2,
              'toStopIndex': 3,
              'transportModeCode': 'car',
            },
            'geometry': {
              'type': 'LineString',
              'coordinates': [
                [16, 50],
                [17, 51],
              ],
            },
          },
        ],
      }),
    ]) {
      final trip = TripDetails.fromJson(
        tripDetailsJson()..['routeGeometry'] = raw,
      );
      expect(trip.title, 'Podróż 1');
      expect(trip.stops, hasLength(3));
      expect(trip.geometryInvalid, isTrue);
      expect(trip.mapData.hasGeometry, isFalse);
    }
  });

  test('rejects invalid metadata, stops, metrics and duplicate identities', () {
    final mutations = <void Function(Map<String, dynamic>)>[
      (j) => j['id'] = 'bad',
      (j) => j['title'] = '',
      (j) => j['stops'] = null,
      (j) => j['stops'][0]['latitude'] = 91,
      (j) => j['stops'][0]['longitude'] = double.nan,
      (j) => j['stops'][0]['orderIndex'] = -1,
      (j) => j['stops'][1]['orderIndex'] = 0,
      (j) => j['stops'][1]['id'] = j['stops'][0]['id'],
      (j) => j['stops'][0]['transportModeId'] = 'bad',
      (j) => j['totalDistanceMeters'] = -1,
      (j) => j['stops'][1]['durationFromPreviousSeconds'] = 1.5,
      (j) => j['stops'][1]['arrivalDate'] = 'bad',
    ];
    for (final mutation in mutations) {
      final json = tripDetailsJson();
      mutation(json);
      expect(() => TripDetails.fromJson(json), throwsFormatException);
    }
  });

  test('invalid route id does not issue requests; mismatched response id is rejected', () async {
    await expectLater(
      deps.trips.details('../profile/me'),
      throwsA(isA<TripNotFoundFailure>()),
    );
    expect(backend.requests, isEmpty);
    await expectLater(
      deps.trips.details(tripId(2)),
      throwsA(isA<AuthFailure>()),
    );
  });

  for (final status in [403, 404, 429, 500]) {
    test('HTTP $status becomes a useful failure', () async {
      deps.api.dio.httpClientAdapter = AuthTestBackend(
        (_) async => AuthTestBackend.json('{}', status),
      );
      await expectLater(
        deps.trips.details(tripId(1)),
        throwsA(
          status == 404 ? isA<TripNotFoundFailure>() : isA<AuthFailure>(),
        ),
      );
    });
  }
  test(
    'timeout and bad JSON responses fail without depending on external APIs',
    () async {
      deps.api.dio.httpClientAdapter = AuthTestBackend(
        (request) async => throw DioException(
          requestOptions: request,
          type: DioExceptionType.receiveTimeout,
        ),
      );
      await expectLater(
        deps.trips.details(tripId(1)),
        throwsA(isA<AuthFailure>()),
      );
      deps.api.dio.httpClientAdapter = AuthTestBackend(
        (_) async => AuthTestBackend.json('{}'),
      );
      await expectLater(
        deps.trips.details(tripId(1)),
        throwsA(isA<AuthFailure>()),
      );
    },
  );
}
