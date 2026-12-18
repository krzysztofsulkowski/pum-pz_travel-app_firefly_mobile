import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:firefly_mobile/app/dependencies.dart';
import 'package:firefly_mobile/core/config/app_config.dart';
import 'package:firefly_mobile/core/session/session_controller.dart';
import 'package:firefly_mobile/features/auth/data/auth_repository.dart';
import 'package:firefly_mobile/features/home/data/trip_details.dart';
import 'package:firefly_mobile/features/home/data/trip_draft.dart';
import 'package:firefly_mobile/features/map/presentation/global_map_controller.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/auth_test_backend.dart';
import '../support/dashboard_test_data.dart';
import '../support/global_map_test_data.dart';
import '../support/memory_token_store.dart';
import '../support/test_tokens.dart';

void main() {
  late AppDependencies deps;
  late GlobalMapController c;
  late AuthTestBackend backend;
  late List<Map<String, dynamic>> records;
  var disposed = false;
  Future<ResponseBody> respond(RequestOptions r) async {
    if (r.method != 'GET') return AuthTestBackend.json('{}');
    if (r.path == 'trips') {
      return AuthTestBackend.json(
        globalList(
          records,
          page: r.queryParameters['page'],
          pageSize: r.queryParameters['pageSize'],
        ),
      );
    }
    return AuthTestBackend.json(
      jsonEncode(records.singleWhere((t) => t['id'] == r.path.split('/').last)),
    );
  }

  setUp(() async {
    records = [
      globalTrip(1),
      globalTrip(2, year: 2025),
      globalTrip(3, year: null),
    ];
    disposed = false;
    deps = AppDependencies(
      config: AppConfig(apiBaseUrl: 'https://firefly.test/api/'),
      session: SessionController(tokenStore: MemoryTokenStore()),
    );
    await deps.session.signIn(testTokens());
    deps.api.dio.httpClientAdapter = backend = AuthTestBackend(respond);
    c = GlobalMapController(deps.trips, deps.session);
  });
  tearDown(() {
    if (!disposed) c.dispose();
    deps.dispose();
  });
  int detailCalls() => backend.requests
      .where((r) => r.method == 'GET' && r.path != 'trips')
      .length;

  test('loads more than two pages, preserves every trip and limits detail concurrency to three', () async {
    records = List.generate(205, (i) => globalTrip(i + 1));
    final gate = Completer<void>(), started = Completer<void>();
    var active = 0, maximum = 0;
    deps.api.dio.httpClientAdapter = backend = AuthTestBackend((r) async {
      if (r.path == 'trips') return respond(r);
      active++;
      if (active > maximum) maximum = active;
      if (active == 3 && !started.isCompleted) started.complete();
      await gate.future;
      await Future<void>.delayed(Duration.zero);
      try {
        return await respond(r);
      } finally {
        active--;
      }
    });
    final loading = c.refresh();
    await started.future;
    expect(detailCalls(), 3);
    gate.complete();
    await loading;
    expect(maximum, 3);
    expect(c.error, isNull);
    expect(c.selection.trips, hasLength(205));
    expect(c.selection.map.points, hasLength(410));
    expect(detailCalls(), 205);
    expect(
      backend.requests
          .where((r) => r.path == 'trips')
          .map((r) => r.queryParameters['page']),
      [1, 2, 3],
    );
    expect(backend.requests.first.queryParameters, {
      'page': 1,
      'pageSize': 100,
      'sortBy': 'createdat',
      'sortDirection': 'desc',
    });
    expect(
      backend.requests.every(
        (r) =>
            r.headers['Authorization'] == 'Bearer ${deps.session.accessToken}',
      ),
      isTrue,
    );
  });

  test('filtering offline uses cached data and refreshing reuses matching updatedAt', () async {
    await c.refresh();
    final snapshot = c.selection;
    final count = backend.requests.length;
    c.selectYear(2025);
    expect(c.selection.trips.single.id, tripId(2));
    c.selectYear(2026);
    c.selectYear(null);
    expect(identical(c.selection, snapshot), isTrue);
    expect(backend.requests, hasLength(count));
    await c.refresh();
    expect(detailCalls(), 3);
    records[0]['title'] = 'Zmieniona';
    records[0]['updatedAt'] = globalTrip(1, version: 1)['updatedAt'];
    await c.refresh();
    expect(detailCalls(), 4);
    expect(c.selection.trips.first.title, 'Zmieniona');
  });

  test('create, update and delete invalidate the snapshot including updates with an unchanged timestamp', () async {
    await c.refresh();
    records[0]['title'] = 'Nowa nazwa';
    await deps.trips.update(
      tripId(1),
      TripDraft.fromDetails(TripDetails.fromJson(records[0])),
    );
    await c.refresh();
    expect(detailCalls(), 4);
    expect(c.selection.trips.first.title, 'Nowa nazwa');
    records.add(globalTrip(4, year: 2024));
    await deps.trips.create(
      TripDraft(
        title: 'Nowa',
        startDate: DateTime(2024, 1, 1),
        endDate: DateTime(2024, 1, 2),
      ),
    );
    await c.refresh();
    expect(c.selection.trips, hasLength(4));
    expect(detailCalls(), 5);
    c.selectYear(2025);
    records.removeWhere((r) => r['id'] == tripId(2));
    await deps.trips.delete(tripId(2));
    await c.refresh();
    expect(c.selectedYear, isNull);
    expect(c.selection.trips.map((t) => t.id), isNot(contains(tripId(2))));
    expect(detailCalls(), 5);
  });

  test('failed mutations do not invalidate cached data', () async {
    await c.refresh();
    var changes = 0;
    deps.trips.addListener(() => changes++);
    deps.api.dio.httpClientAdapter = AuthTestBackend(
      (_) async => AuthTestBackend.json('{}', 500),
    );
    await expectLater(
      deps.trips.update(
        tripId(1),
        TripDraft.fromDetails(TripDetails.fromJson(records.first)),
      ),
      throwsA(isA<AuthFailure>()),
    );
    expect(changes, 0);
    expect(c.selection.trips, hasLength(3));
  });

  test('missing updatedAt safely refetches details rather than assuming they are unchanged', () async {
    records = [globalTrip(1)..['updatedAt'] = null];
    await c.refresh();
    await c.refresh();
    expect(detailCalls(), 2);
  });

  test(
    'partial failure retains the previous complete snapshot and retry recovers',
    () async {
      await c.refresh();
      final previous = c.selection;
      for (final r in records) {
        r['updatedAt'] = globalTrip(1, version: 2)['updatedAt'];
        r['title'] = 'Po zmianie';
      }
      deps.api.dio.httpClientAdapter = backend = AuthTestBackend(
        (r) async => r.path.endsWith(tripId(2))
            ? AuthTestBackend.json('{}', 503)
            : respond(r),
      );
      await c.refresh();
      expect(c.error, isNotNull);
      expect(c.initialized, isTrue);
      expect(identical(c.selection, previous), isTrue);
      deps.api.dio.httpClientAdapter = backend = AuthTestBackend(respond);
      await c.refresh();
      expect(c.error, isNull);
      expect(c.selection.trips.every((t) => t.title == 'Po zmianie'), isTrue);
    },
  );

  test('rejects repeated IDs and inconsistent pagination without claiming partial data is complete', () async {
    records = [globalTrip(1), globalTrip(1)];
    await c.refresh();
    expect(c.error, isNotNull);
    expect(c.initialized, isFalse);
    records = [globalTrip(1)];
    deps.api.dio.httpClientAdapter = AuthTestBackend((r) async {
      final result = jsonDecode(globalList(records)) as Map;
      result['totalCount'] = 2;
      return AuthTestBackend.json(jsonEncode(result));
    });
    await c.refresh();
    expect(c.error, isNotNull);
    expect(c.initialized, isFalse);
  });

  test('logout and a new sign-in clear cached data and ignore late responses from the previous account', () async {
    final gate = Completer<void>(), started = Completer<void>();
    var block = true;
    deps.api.dio.httpClientAdapter = backend = AuthTestBackend((r) async {
      if (r.path == 'trips' || !block) return respond(r);
      final response = await respond(r);
      if (!started.isCompleted) started.complete();
      await gate.future;
      return response;
    });
    final old = c.refresh();
    await started.future;
    await deps.session.signOut();
    await old;
    expect(c.selection.trips, isEmpty);
    expect(c.initialized, isFalse);
    records = [globalTrip(9)];
    block = false;
    await deps.session.signIn(testTokens());
    await c.refresh();
    gate.complete();
    await Future<void>.delayed(Duration.zero);
    expect(c.selection.trips.single.id, tripId(9));
    expect(c.error, isNull);
    records = [globalTrip(8)];
    await deps.session.signIn(testTokens());
    expect(c.selection.trips, isEmpty);
    await c.refresh();
    expect(c.selection.trips.single.id, tripId(8));
  });

  test('access token refresh keeps the account cache', () async {
    await c.refresh();
    final old = c.selection;
    final revision = deps.session.accountRevision;
    deps.session.refreshTokens = (_) async => testTokens();
    expect(await deps.session.refreshIfCurrent(deps.session.revision), isTrue);
    expect(deps.session.accountRevision, revision);
    expect(identical(c.selection, old), isTrue);
    expect(detailCalls(), 3);
  });

  test(
    'disposal cancels pending requests and suppresses further notifications',
    () async {
      final gate = Completer<void>(), started = Completer<void>();
      deps.api.dio.httpClientAdapter = AuthTestBackend((r) async {
        final result = await respond(r);
        if (r.path != 'trips') {
          if (!started.isCompleted) started.complete();
          await gate.future;
        }
        return result;
      });
      var notices = 0;
      c.addListener(() => notices++);
      final loading = c.refresh();
      await started.future;
      c.dispose();
      disposed = true;
      final before = notices;
      await loading;
      gate.complete();
      await Future<void>.delayed(Duration.zero);
      expect(notices, before);
    },
  );

  test('inactive maps defer loading until activation and rapid repeated refreshes share one load', () async {
    c.setActive(false);
    await Future<void>.delayed(Duration.zero);
    expect(backend.requests, isEmpty);
    c.setActive(true);
    await c.refresh();
    expect(backend.requests.where((r) => r.path == 'trips'), hasLength(1));
    c.setActive(false);
    await deps.trips.delete(tripId(3));
    final count = backend.requests.length;
    await Future<void>.delayed(Duration.zero);
    expect(backend.requests, hasLength(count));
    records.removeWhere((r) => r['id'] == tripId(3));
    c.setActive(true);
    await c.refresh();
    expect(c.selection.trips, hasLength(2));
  });
}
