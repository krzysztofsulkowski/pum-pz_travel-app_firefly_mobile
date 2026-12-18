import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:firefly_mobile/app/dependencies.dart';
import 'package:firefly_mobile/core/config/app_config.dart';
import 'package:firefly_mobile/core/session/session_controller.dart';
import 'package:firefly_mobile/features/auth/data/auth_repository.dart';
import 'package:firefly_mobile/features/home/data/trip_details.dart';
import 'package:firefly_mobile/features/home/data/trip_draft.dart';
import 'package:firefly_mobile/features/home/data/trip_repository.dart';
import 'package:firefly_mobile/features/home/data/trip_route.dart';
import 'package:firefly_mobile/features/home/presentation/trip_stages_controller.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/auth_test_backend.dart';
import '../support/dashboard_test_data.dart';
import '../support/edit_trip_test_data.dart';
import '../support/memory_token_store.dart';
import '../support/test_tokens.dart';
import '../support/trip_stages_test_data.dart';

void main() {
  late AppDependencies deps;
  late AuthTestBackend backend;
  TripDetails original({int count = 3}) =>
      TripDetails.fromJson(editableTripJson(count: count));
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
            : request.path == 'trips/route-preview'
            ? previewJson(count: (request.data['stops'] as List).length)
            : '{}',
      ),
    );
  });
  tearDown(() => deps.dispose());

  test('PUT sends full snapshot with original IDs and unedited metadata, without calculated fields', () async {
    final trip = original();
    final draft = TripDraft.fromDetails(trip);
    await deps.trips.update(trip.id, draft);
    final request = backend.requests.single;
    expect(request.method, 'PUT');
    expect(request.uri.path, '/api/trips/${trip.id}');
    expect(
      request.headers['Authorization'],
      'Bearer ${deps.session.accessToken}',
    );
    final body = request.data as Map;
    expect(body['title'], trip.title);
    expect(body['description'], trip.description);
    expect(DateTime.parse(body['startDate']), DateTime.utc(2026, 3, 5));
    expect(body['stops'], hasLength(3));
    for (var i = 0; i < 3; i++) {
      final saved = body['stops'][i] as Map;
      final source = trip.stops[i];
      expect(saved['id'], source.id);
      expect(saved['description'], source.description);
      expect(saved['locationName'], source.locationName);
      expect(saved['latitude'], source.latitude);
      expect(saved['longitude'], source.longitude);
      expect(saved['externalPlaceId'], source.externalPlaceId);
      expect(saved['countryCode'], source.countryCode);
      expect(DateTime.parse(saved['arrivalDate']), source.arrivalDate);
      expect(DateTime.parse(saved['departureDate']), source.departureDate);
      expect(saved['transportModeId'], source.transportModeId);
      expect(saved.containsKey('distanceFromPreviousMeters'), isFalse);
      expect(saved.containsKey('durationFromPreviousSeconds'), isFalse);
    }
    for (final field in [
      'routeGeometry',
      'totalDistanceMeters',
      'totalDurationSeconds',
      'countries',
      'createdAt',
      'updatedAt',
    ]) {
      expect(body.containsKey(field), isFalse);
    }
  });

  test('nullable saved fields are preserved and geocoding a replacement retains point identity', () {
    final json = editableTripJson();
    json['stops'][1].addAll({
      'locationName': null,
      'countryCode': null,
      'countryName': null,
      'arrivalDate': null,
      'departureDate': null,
    });
    final trip = TripDetails.fromJson(json);
    final stop = TripDraft.fromDetails(trip).stops[1];
    final untouched = stop.toJson(first: false);
    expect(untouched['locationName'], isNull);
    expect(untouched['countryCode'], isNull);
    expect(untouched['arrivalDate'], isNull);
    final changed = stop
        .copyWith(place: vienna, query: vienna.name)
        .toJson(first: false);
    expect(changed['id'], trip.stops[1].id);
    expect(changed['description'], trip.stops[1].description);
    expect(changed['externalPlaceId'], vienna.externalPlaceId);
    expect(changed['latitude'], vienna.latitude);
    expect(changed['locationName'], vienna.formatted);
    expect(changed['countryCode'], vienna.countryCode);
  });

  test('loading modes, reorder, removal and adding keep saved metadata attached to each ID', () async {
    final trip = original();
    final c = TripStagesController(
      deps.trips,
      initialStops: TripDraft.fromDetails(trip).stops,
      allowEmpty: true,
    );
    addTearDown(c.dispose);
    await c.loadModes();
    await c.calculate();
    expect(c.preview, isNotNull);
    c.move(2, 0);
    expect(c.preview, isNull);
    expect(c.stops.map((s) => s.original!.id), [
      tripId(102),
      tripId(100),
      tripId(101),
    ]);
    expect(c.stops[0].transport, isNull);
    expect(c.stops[1].transport, isNull);
    expect(c.stops[2].transport!.id, carMode.id);
    c.remove(1);
    c.setTransport(c.stops[1].localId, planeMode);
    c.setPlace(c.stops[1].localId, null, query: 'Vie');
    expect(c.stops[1].original!.id, tripId(101));
    c.setPlace(c.stops[1].localId, vienna);
    c.add();
    final added = c.stops.last.localId;
    c.setPlace(added, berlin);
    c.setTransport(added, carMode);
    final serialized = TripStopDraft.serialize(c.stops);
    expect(serialized.map((s) => s['id']), [tripId(102), tripId(101), null]);
    expect(serialized[0]['description'], trip.stops[2].description);
    expect(serialized[1]['description'], trip.stops[1].description);
    expect(
      DateTime.parse(serialized[0]['arrivalDate']),
      trip.stops[2].arrivalDate,
    );
    expect(serialized[2].containsKey('id'), isFalse);
  });

  test('unavailable transport is cleared without losing IDs and blocks incomplete route submission', () async {
    final c = TripStagesController(
      deps.trips,
      initialStops: TripDraft.fromDetails(original()).stops,
      allowEmpty: true,
    );
    addTearDown(c.dispose);
    deps.api.dio.httpClientAdapter = AuthTestBackend(
      (_) async => AuthTestBackend.json(
        jsonEncode([
          {'id': carMode.id, 'code': carMode.code, 'name': carMode.name},
        ]),
      ),
    );
    await c.loadModes();
    expect(c.stops[2].transport, isNull);
    expect(c.stops[2].original!.id, tripId(102));
    expect(TripStopDraft.validate(c.stops), isNotNull);
  });

  test(
    'empty legacy trip keeps nullable or partial dates and can update metadata',
    () async {
      for (final start in [null, '2026-03-05T00:00:00+14:00']) {
        final json = editableTripJson(count: 0)
          ..addAll({'startDate': start, 'endDate': null});
        final trip = TripDetails.fromJson(json);
        final draft = TripDraft.fromDetails(trip);
        expect(draft.editValidationError, isNull);
        expect(draft.validationError, isNotNull);
        final c = TripStagesController(
          deps.trips,
          initialStops: draft.stops,
          allowEmpty: true,
        );
        expect(c.stops, isEmpty);
        c.dispose();
        await deps.trips.update(trip.id, draft);
        final body = backend.requests.last.data as Map;
        expect(body['stops'], isEmpty);
        expect(body['endDate'], isNull);
        expect(
          body['startDate'],
          start == null ? null : '2026-03-05T00:00:00.000Z',
        );
      }
    },
  );

  test('update rejects invalid ID, one point, missing transport and reversed dates before requests', () async {
    final valid = TripDraft.fromDetails(original());
    await expectLater(
      deps.trips.update('../other', valid),
      throwsA(isA<TripNotFoundFailure>()),
    );
    for (final draft in [
      TripDraft(title: '', stops: valid.stops),
      TripDraft(title: 'x', stops: valid.stops.take(1).toList()),
      TripDraft(
        title: 'x',
        stops: [valid.stops[0], valid.stops[1].copyWith(clearTransport: true)],
      ),
      TripDraft(
        title: 'x',
        startDate: DateTime(2026, 4, 1),
        endDate: DateTime(2026, 3, 1),
      ),
    ]) {
      await expectLater(
        deps.trips.update(tripId(1), draft),
        throwsA(isA<AuthFailure>()),
      );
    }
    expect(backend.requests, isEmpty);
  });

  test('errors and timeouts preserve the immutable original; cancellation is respected', () async {
    final trip = original();
    final draft = TripDraft.fromDetails(trip);
    for (final status in [400, 403, 404, 429, 500, 502, 504]) {
      deps.api.dio.httpClientAdapter = AuthTestBackend(
        (_) async => AuthTestBackend.json('{}', status),
      );
      await expectLater(
        deps.trips.update(trip.id, draft),
        throwsA(isA<AuthFailure>()),
      );
    }
    deps.api.dio.httpClientAdapter = AuthTestBackend(
      (r) async => throw DioException(
        requestOptions: r,
        type: DioExceptionType.receiveTimeout,
      ),
    );
    await expectLater(
      deps.trips.update(trip.id, draft),
      throwsA(isA<AuthFailure>()),
    );
    final pending = Completer<ResponseBody>();
    deps.api.dio.httpClientAdapter = AuthTestBackend((_) => pending.future);
    final cancel = CancelToken();
    final update = deps.trips.update(trip.id, draft, cancelToken: cancel);
    cancel.cancel();
    await expectLater(update, throwsA(isA<AuthFailure>()));
    pending.complete(AuthTestBackend.json('{}'));
    expect(trip.stops[1].id, tripId(101));
    expect(trip.stops[1].description, 'Opis punktu 1');
  });
}
