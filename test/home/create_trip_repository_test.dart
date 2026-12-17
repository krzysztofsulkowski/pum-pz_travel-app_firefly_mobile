import 'package:dio/dio.dart';
import 'package:firefly_mobile/app/dependencies.dart';
import 'package:firefly_mobile/core/config/app_config.dart';
import 'package:firefly_mobile/core/session/session_controller.dart';
import 'package:firefly_mobile/features/auth/data/auth_repository.dart';
import 'package:firefly_mobile/features/home/data/trip.dart';
import 'package:firefly_mobile/features/home/data/trip_draft.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/auth_test_backend.dart';
import '../support/dashboard_test_data.dart';
import '../support/memory_token_store.dart';
import '../support/test_tokens.dart';

void main() {
  TripDraft draft({
    String title = '  Weekend  ',
    String? description,
    DateTime? start,
    DateTime? end,
  }) => TripDraft(
    title: title,
    description: description,
    startDate: start ?? DateTime(2026, 3, 28),
    endDate: end ?? DateTime(2026, 3, 29),
  );

  test(
    'serializes calendar dates as UTC midnight and omits invented route data',
    () {
      final json = draft(
        description: '  Notatka  ',
        start: DateTime(2026, 3, 28, 23, 59),
        end: DateTime(2026, 3, 29, 18),
      ).toJson();
      expect(json, {
        'title': 'Weekend',
        'description': 'Notatka',
        'startDate': '2026-03-28T00:00:00.000Z',
        'endDate': '2026-03-29T00:00:00.000Z',
        'stops': [],
      });
    },
  );
  test('single-day trip keeps equal dates, including DST boundary', () {
    for (final date in [
      DateTime(2026, 3, 29),
      DateTime(2026, 10, 25),
      DateTime.utc(2026, 3, 29, 23),
    ]) {
      final value = draft(start: date, end: date);
      expect(value.dateError, isNull);
      expect(value.toJson()['startDate'], value.toJson()['endDate']);
      expect(value.startDate!.isUtc, isTrue);
      expect(value.startDate!.day, date.day);
    }
  });
  test('accepts 150 title and 2000 description code units and rejects longer input', () {
    expect(
      draft(title: 'a' * 150, description: 'b' * 2000).validationError,
      isNull,
    );
    expect(draft(title: 'a' * 151).validationError, isNotNull);
    expect(draft(description: 'b' * 2001).validationError, isNotNull);
    expect(draft(title: '🙂' * 75).validationError, isNull);
    expect(draft(title: '🙂' * 76).validationError, isNotNull);
    expect(draft(title: ' \n ').validationError, 'Podaj nazwę podróży.');
  });
  test('empty optional description becomes null', () {
    expect(draft(description: ' \n ').toJson()['description'], isNull);
    expect(draft().toJson()['description'], isNull);
  });
  test(
    'requires both dates and rejects reversed or out of API range dates',
    () {
      expect(TripDraft(title: 'Trip').dateError, isNotNull);
      expect(
        TripDraft(title: 'Trip', startDate: DateTime(2026)).dateError,
        isNotNull,
      );
      expect(draft(start: DateTime(2026, 3, 30)).dateError, isNotNull);
      expect(draft(start: DateTime(0), end: DateTime(0)).dateError, isNotNull);
      expect(
        draft(start: DateTime(10000), end: DateTime(10000)).dateError,
        isNotNull,
      );
      expect(
        draft(start: DateTime(1), end: DateTime(9999, 12, 31)).dateError,
        isNull,
      );
    },
  );
  test('serialized dates round-trip through Dashboard without changing calendar day', () {
    final json = draft(
      start: DateTime(2026, 10, 25),
      end: DateTime(2026, 10, 25),
    ).toJson();
    final trip = Trip.fromJson({...tripJson(1), ...json});
    expect(trip.dateLabel, '25.10.2026');
  });

  group('POST /api/trips', () {
    late AppDependencies deps;
    late AuthTestBackend backend;
    setUp(() async {
      deps = AppDependencies(
        config: AppConfig(apiBaseUrl: 'https://firefly.test/api/'),
        session: SessionController(tokenStore: MemoryTokenStore()),
      );
      await deps.session.signIn(testTokens());
      deps.api.dio.httpClientAdapter = backend = AuthTestBackend(
        (_) async => AuthTestBackend.json('{}', 201),
      );
    });
    tearDown(() => deps.dispose());

    test(
      'sends authenticated basic trip with empty stops and accepts 201',
      () async {
        final input = draft();
        await deps.trips.create(input);
        expect(backend.requests, hasLength(1));
        final request = backend.requests.single;
        expect(request.uri.path, '/api/trips');
        expect(request.method, 'POST');
        expect(
          request.headers['Authorization'],
          'Bearer ${deps.session.accessToken}',
        );
        expect(request.data, input.toJson());
        expect(request.data['stops'], isEmpty);
      },
    );
    test('invalid draft does not reach HTTP client', () async {
      for (final input in [
        draft(title: ''),
        draft(description: 'x' * 2001),
        TripDraft(title: 'Trip'),
      ]) {
        await expectLater(
          deps.trips.create(input),
          throwsA(isA<AuthFailure>()),
        );
      }
      expect(backend.requests, isEmpty);
    });
    test(
      'surfaces API validation and does not retry POST automatically',
      () async {
        deps.api.dio.httpClientAdapter = backend = AuthTestBackend(
          (_) async => AuthTestBackend.json(
            '{"detail":"Nie zapisano podróży.","errors":{"Title":["Niepoprawna nazwa."]}}',
            400,
          ),
        );
        await expectLater(
          deps.trips.create(draft()),
          throwsA(
            isA<AuthFailure>().having(
              (e) => e.message,
              'message',
              contains('Niepoprawna nazwa.'),
            ),
          ),
        );
        expect(backend.requests, hasLength(1));
      },
    );
    test(
      'surfaces connection failure without automatic POST retries',
      () async {
        deps.api.dio.httpClientAdapter = backend = AuthTestBackend(
          (request) async => throw DioException(
            requestOptions: request,
            type: DioExceptionType.connectionTimeout,
          ),
        );
        await expectLater(
          deps.trips.create(draft()),
          throwsA(isA<AuthFailure>()),
        );
        expect(backend.requests, hasLength(1));
      },
    );
  });
}
