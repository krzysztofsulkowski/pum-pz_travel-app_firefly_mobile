import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:firefly_mobile/features/auth/data/auth_repository.dart';
import 'package:firefly_mobile/features/home/data/trip_repository.dart';
import 'package:firefly_mobile/features/statistics/data/travel_statistics.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/auth_test_backend.dart';
import '../support/global_map_test_data.dart';
import '../support/statistics_test_data.dart';

void main() {
  test(
    'reads every API value without recalculating metrics or transport totals',
    () {
      final value = statisticsJson(distance: 999.75);
      final data = TravelStatistics.fromJson(value);
      expect(data.tripCount, 3);
      expect(data.visitedCountryCount, 2);
      expect(data.placeCount, 8);
      expect(data.totalDistanceKilometers, 999.75);
      expect(data.distanceByTransport, {
        'car': 100.0,
        'plane': 0.0,
        'train': 30.25,
        'other': 20.0,
      });
      expect(() => data.distanceByTransport['car'] = 1, throwsUnsupportedError);
    },
  );

  test(
    'rejects missing, negative, nonfinite and wrongly typed response fields',
    () {
      for (final mutate in <void Function(Map<String, dynamic>)>[
        (j) => j.remove('year'),
        (j) => j['year'] = 0,
        (j) => j['year'] = 10000,
        (j) => j['tripCount'] = 3.5,
        (j) => j['placeCount'] = -1,
        (j) => j.remove('visitedCountryCount'),
        (j) => j['totalDistanceKilometers'] = '12',
        (j) => j['totalDistanceKilometers'] = double.infinity,
        (j) => j['distanceByTransportKilometers']['car'] = double.nan,
        (j) => j['distanceByTransportKilometers'].remove('other'),
      ]) {
        final json = statisticsJson();
        mutate(json);
        expect(() => TravelStatistics.fromJson(json), throwsFormatException);
      }
    },
  );

  test('statistics uses the exact endpoint and optional year; mismatched response and invalid input fail', () async {
    final dio = Dio(BaseOptions(baseUrl: 'https://firefly.test/api/'));
    var mismatch = false, status = 200;
    final backend = AuthTestBackend(
      (r) async => AuthTestBackend.json(
        jsonEncode(
          statisticsJson(year: mismatch ? 2025 : r.queryParameters['year']),
        ),
        status,
      ),
    );
    dio.httpClientAdapter = backend;
    final repository = TripRepository(dio: dio);
    addTearDown(() {
      repository.dispose();
      dio.close(force: true);
    });
    await repository.statistics();
    expect(backend.requests.last.path, 'trips/statistics');
    expect(backend.requests.last.queryParameters, isEmpty);
    expect((await repository.statistics(year: 2026)).year, 2026);
    expect(backend.requests.last.queryParameters, {'year': 2026});
    mismatch = true;
    await expectLater(
      repository.statistics(year: 2026),
      throwsA(isA<AuthFailure>()),
    );
    final count = backend.requests.length;
    await expectLater(
      repository.statistics(year: 0),
      throwsA(isA<AuthFailure>()),
    );
    expect(backend.requests, hasLength(count));
    status = 500;
    await expectLater(repository.statistics(), throwsA(isA<AuthFailure>()));
  });

  test('year metadata paginates all summaries and shares map range and partial date rules', () async {
    final records = [
      for (var i = 0; i < 205; i++) globalTrip(i + 1, year: null),
    ];
    records[0] = globalTrip(1, year: 2025, endYear: 2027);
    records[1] = globalTrip(2, year: null, endYear: 2023);
    records[2] = globalTrip(3, year: 2024)..['endDate'] = null;
    final dio = Dio(BaseOptions(baseUrl: 'https://firefly.test/api/'));
    var inconsistent = false;
    final backend = AuthTestBackend((r) async {
      final data = jsonDecode(
        globalList(
          records,
          page: r.queryParameters['page'],
          pageSize: r.queryParameters['pageSize'],
        ),
      );
      if (inconsistent && r.queryParameters['page'] == 2) {
        data['totalCount'] = 206;
      }
      return AuthTestBackend.json(jsonEncode(data));
    });
    dio.httpClientAdapter = backend;
    final repository = TripRepository(dio: dio);
    addTearDown(() {
      repository.dispose();
      dio.close(force: true);
    });
    expect(await repository.statisticsYears(), [2027, 2026, 2025, 2024, 2023]);
    expect(backend.requests, hasLength(3));
    expect(
      backend.requests.every(
        (r) => r.path == 'trips' && r.queryParameters['pageSize'] == 100,
      ),
      isTrue,
    );
    inconsistent = true;
    await expectLater(
      repository.statisticsYears(),
      throwsA(isA<AuthFailure>()),
    );
  });
}
