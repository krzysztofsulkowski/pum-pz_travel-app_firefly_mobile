import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:firefly_mobile/app/dependencies.dart';
import 'package:firefly_mobile/core/config/app_config.dart';
import 'package:firefly_mobile/core/session/session_controller.dart';
import 'package:firefly_mobile/features/auth/data/auth_repository.dart';
import 'package:firefly_mobile/features/home/data/trip.dart';
import 'package:firefly_mobile/features/home/presentation/dashboard_controller.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/auth_test_backend.dart';
import '../support/dashboard_test_data.dart';
import '../support/memory_token_store.dart';
import '../support/test_tokens.dart';

void main() {
  late AppDependencies deps;
  late AuthTestBackend backend;
  late DashboardController controller;

  setUp(() async {
    deps = AppDependencies(
      config: AppConfig(apiBaseUrl: 'https://firefly.test/api/'),
      session: SessionController(tokenStore: MemoryTokenStore()),
    );
    await deps.session.signIn(testTokens());
    backend = AuthTestBackend((_) async => AuthTestBackend.json(tripsJson()));
    deps.api.dio.httpClientAdapter = backend;
    controller = DashboardController(deps.trips);
  });
  tearDown(() {
    controller.dispose();
    deps.dispose();
  });

  test('uses authenticated paginated endpoint with descending dates', () async {
    final page = await deps.trips.list();
    expect(page.items.single.title, 'Podróż 1');
    expect(page.totalCount, 1);
    expect(backend.requests.single.uri.path, '/api/trips');
    expect(
      backend.requests.single.headers['Authorization'],
      'Bearer ${deps.session.accessToken}',
    );
    expect(backend.requests.single.queryParameters, {
      'page': 1,
      'pageSize': 20,
      'sortBy': 'startdate',
      'sortDirection': 'desc',
    });
  });
  test('preserves date-only calendar day without applying device timezone', () {
    final json = tripJson(1)..['startDate'] = '2026-03-05T00:00:00+14:00';
    expect(Trip.fromJson(json).dateLabel, '05–10.03.2026');
  });
  test('formats single, missing, cross-month and cross-year dates', () {
    Trip parse(String? start, String? end) => Trip.fromJson(
      tripJson(1)
        ..['startDate'] = start
        ..['endDate'] = end,
    );
    expect(parse(null, null).dateLabel, 'Daty nie zostały podane');
    expect(parse('2026-03-05', null).dateLabel, 'Od 05.03.2026');
    expect(parse(null, '2026-03-05').dateLabel, 'Do 05.03.2026');
    expect(parse('2026-03-05', '2026-03-05').dateLabel, '05.03.2026');
    expect(parse('2026-03-05', '2026-04-10').dateLabel, '05.03–10.04.2026');
    expect(
      parse('2025-12-31', '2026-01-02').dateLabel,
      '31.12.2025–02.01.2026',
    );
  });
  test(
    'rejects invalid dates, reversed range, missing title and invalid id',
    () {
      for (final json in [
        tripJson(1)..['startDate'] = '2026-02-31',
        tripJson(1)..['endDate'] = '2026-01-01',
        tripJson(1)..['title'] = '',
        tripJson(1)..['id'] = '../other',
      ]) {
        expect(() => Trip.fromJson(json), throwsFormatException);
      }
    },
  );
  test('ignores transit countries and uses code when name is absent', () {
    final json = tripJson(1)
      ..['countries'] = [
        {'countryCode': 'DE', 'countryName': 'Niemcy', 'isTransitOnly': true},
        {'countryCode': 'PL', 'countryName': null, 'isTransitOnly': false},
      ];
    expect(Trip.fromJson(json).countries, ['PL']);
  });
  test(
    'rejects unexpected list envelopes and inconsistent pagination',
    () async {
      for (final body in [
        '[]',
        '{}',
        '{"items":[],"totalCount":21,"page":1,"pageSize":20,"hasMore":true}',
        tripsJson(page: 2, total: 21),
      ]) {
        deps.api.dio.httpClientAdapter = AuthTestBackend(
          (_) async => AuthTestBackend.json(body),
        );
        await expectLater(deps.trips.list(), throwsA(isA<AuthFailure>()));
      }
    },
  );
  test('deletes exact id and accepts empty successful response or already absent trip', () async {
    deps.api.dio.httpClientAdapter = backend = AuthTestBackend(
      (_) async => AuthTestBackend.json(''),
    );
    await deps.trips.delete(tripId(1));
    expect(backend.requests.single.method, 'DELETE');
    expect(backend.requests.single.uri.path, '/api/trips/${tripId(1)}');
    deps.api.dio.httpClientAdapter = AuthTestBackend(
      (_) async => AuthTestBackend.json('{}', 404),
    );
    await deps.trips.delete(tripId(1));
  });
  test('surfaces ProblemDetails and network failures', () async {
    deps.api.dio.httpClientAdapter = AuthTestBackend(
      (_) async => AuthTestBackend.json('{"detail":"Brak dostępu."}', 403),
    );
    await expectLater(
      deps.trips.delete(tripId(1)),
      throwsA(
        isA<AuthFailure>().having((e) => e.message, 'message', 'Brak dostępu.'),
      ),
    );
    deps.api.dio.httpClientAdapter = AuthTestBackend(
      (request) async => throw DioException(
        requestOptions: request,
        type: DioExceptionType.connectionTimeout,
      ),
    );
    await expectLater(deps.trips.list(), throwsA(isA<AuthFailure>()));
  });
  test('loads next page and refresh replaces stale list', () async {
    deps.api.dio.httpClientAdapter = backend = AuthTestBackend(
      (request) async => AuthTestBackend.json(
        tripsJson(page: request.queryParameters['page'] as int, total: 21),
      ),
    );
    await controller.refresh();
    expect(controller.items, hasLength(20));
    await controller.loadMore();
    expect(controller.items, hasLength(21));
    expect(controller.hasMore, isFalse);
    await controller.refresh();
    expect(controller.items, hasLength(20));
    expect(backend.requests.map((r) => r.queryParameters['page']), [1, 2, 1]);
  });
  test('failed next page keeps items and retry uses same page', () async {
    deps.api.dio.httpClientAdapter = AuthTestBackend(
      (_) async => AuthTestBackend.json(tripsJson(total: 21)),
    );
    await controller.refresh();
    deps.api.dio.httpClientAdapter = AuthTestBackend(
      (_) async => AuthTestBackend.json('{}', 500),
    );
    await controller.loadMore();
    expect(controller.items, hasLength(20));
    expect(controller.moreError, isNotNull);
    deps.api.dio.httpClientAdapter = backend = AuthTestBackend(
      (_) async => AuthTestBackend.json(tripsJson(page: 2, total: 21)),
    );
    await controller.loadMore();
    expect(backend.requests.single.queryParameters['page'], 2);
    expect(controller.items, hasLength(21));
  });
  test('refresh failure preserves loaded data and does not invent an empty collection', () async {
    await controller.refresh();
    deps.api.dio.httpClientAdapter = AuthTestBackend(
      (_) async => AuthTestBackend.json('{}', 500),
    );
    await controller.refresh();
    expect(controller.items, hasLength(1));
    expect(controller.totalCount, 1);
    expect(controller.error, isNotNull);
  });
  test(
    'failed deletion keeps tile, successful deletion reloads first page',
    () async {
      await controller.refresh();
      final trip = controller.items.single;
      deps.api.dio.httpClientAdapter = AuthTestBackend(
        (_) async => AuthTestBackend.json('{}', 500),
      );
      await controller.remove(trip);
      expect(controller.items.single.id, trip.id);
      deps.api.dio.httpClientAdapter = backend = AuthTestBackend(
        (request) async => AuthTestBackend.json(
          request.method == 'DELETE' ? '' : emptyTripsJson,
        ),
      );
      await controller.remove(trip);
      expect(backend.requests.map((r) => r.method), ['DELETE', 'GET']);
      expect(controller.items, isEmpty);
      expect(controller.totalCount, 0);
      expect(controller.message, 'Podróż została usunięta.');
    },
  );
  test(
    'delete success followed by refresh failure keeps deleted trip removed',
    () async {
      await controller.refresh();
      deps.api.dio.httpClientAdapter = AuthTestBackend(
        (request) async =>
            AuthTestBackend.json('{}', request.method == 'DELETE' ? 200 : 500),
      );
      await controller.remove(controller.items.single);
      expect(controller.items, isEmpty);
      expect(controller.error, isNotNull);
      expect(controller.message, isNotNull);
      expect(controller.hasMore, isFalse);
    },
  );
  test(
    'pending request blocks repeated fetches and competing mutations',
    () async {
      await controller.refresh();
      final trip = controller.items.single;
      final response = Completer<ResponseBody>();
      final started = Completer<void>();
      deps.api.dio.httpClientAdapter = backend = AuthTestBackend((_) {
        started.complete();
        return response.future;
      });
      final pending = controller.refresh();
      await started.future;
      await controller.refresh();
      await controller.remove(trip);
      await controller.loadMore();
      expect(backend.requests, hasLength(1));
      response.complete(AuthTestBackend.json(emptyTripsJson));
      await pending;
      expect(controller.items, isEmpty);
    },
  );
  test('deduplicates items if page boundaries move between requests', () async {
    deps.api.dio.httpClientAdapter = AuthTestBackend(
      (_) async => AuthTestBackend.json(tripsJson(total: 21)),
    );
    await controller.refresh();
    final json =
        jsonDecode(tripsJson(page: 2, total: 21)) as Map<String, dynamic>;
    json['items'] = [tripJson(20)];
    deps.api.dio.httpClientAdapter = AuthTestBackend(
      (_) async => AuthTestBackend.json(jsonEncode(json)),
    );
    await controller.loadMore();
    expect(controller.items, hasLength(20));
    expect(controller.items.map((t) => t.id).toSet(), hasLength(20));
  });
}
