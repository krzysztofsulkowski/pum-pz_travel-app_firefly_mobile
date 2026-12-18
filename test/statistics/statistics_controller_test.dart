import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:firefly_mobile/app/dependencies.dart';
import 'package:firefly_mobile/core/config/app_config.dart';
import 'package:firefly_mobile/core/session/session_controller.dart';
import 'package:firefly_mobile/features/statistics/presentation/statistics_controller.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/auth_test_backend.dart';
import '../support/global_map_test_data.dart';
import '../support/memory_token_store.dart';
import '../support/statistics_test_data.dart';
import '../support/test_tokens.dart';
import '../support/dashboard_test_data.dart';

Future<void> statisticsSettled(StatisticsController controller) {
  if (!controller.loading) return Future.value();
  final done = Completer<void>();
  void changed() {
    if (!controller.loading && !done.isCompleted) {
      controller.removeListener(changed);
      done.complete();
    }
  }

  controller.addListener(changed);
  return done.future;
}

void main() {
  late AppDependencies deps;
  late StatisticsController controller;
  late AuthTestBackend backend;
  var status = 200, listStatus = 200;
  Future<ResponseBody> Function(RequestOptions)? custom;
  setUp(() async {
    status = listStatus = 200;
    custom = null;
    deps = AppDependencies(
      config: AppConfig(apiBaseUrl: 'https://firefly.test/api/'),
      session: SessionController(tokenStore: MemoryTokenStore()),
    );
    await deps.session.signIn(testTokens());
    deps.api.dio.httpClientAdapter = backend = AuthTestBackend((r) async {
      if (custom != null) return custom!(r);
      if (r.path == 'trips/statistics') {
        return AuthTestBackend.json(
          jsonEncode(statisticsJson(year: r.queryParameters['year'])),
          status,
        );
      }
      if (r.method != 'GET') return AuthTestBackend.json('{}');
      return AuthTestBackend.json(
        globalList([globalTrip(1, year: 2025, endYear: 2026)]),
        listStatus,
      );
    });
    controller = StatisticsController(deps.trips, deps.session);
  });
  tearDown(() {
    controller.dispose();
    deps.dispose();
  });

  test('loads lazily, authenticates API requests and caches scopes without local metrics', () async {
    expect(backend.requests, isEmpty);
    controller.setActive(true);
    await controller.refresh();
    expect(controller.data!.totalDistanceKilometers, 150.25);
    expect(controller.years, [2026, 2025]);
    expect(
      backend.requests.every(
        (r) => (r.headers['Authorization'] as String).startsWith('Bearer '),
      ),
      isTrue,
    );
    final initial = backend.requests.length;
    controller.selectYear(2026);
    await statisticsSettled(controller);
    expect(controller.data!.year, 2026);
    expect(backend.requests, hasLength(initial + 1));
    controller.selectYear(null);
    expect(controller.data!.year, isNull);
    expect(backend.requests, hasLength(initial + 1));
    controller.setActive(false);
    controller.setActive(true);
    await Future<void>.delayed(Duration.zero);
    expect(backend.requests, hasLength(initial + 1));
  });

  test('retains the same scope on refresh failure but clears it on a new scope error', () async {
    await controller.refresh();
    final original = controller.data;
    status = 503;
    await controller.refresh();
    expect(controller.data, same(original));
    expect(controller.error, isNotNull);
    controller.selectYear(2026);
    expect(controller.data, isNull);
    await statisticsSettled(controller);
    expect(controller.error, isNotNull);
    expect(controller.data, isNull);
    status = 200;
    await controller.refresh();
    expect(controller.data!.year, 2026);
  });

  test(
    'failed year metadata does not hide API statistics and can retry',
    () async {
      listStatus = 500;
      await controller.refresh();
      expect(controller.data, isNotNull);
      expect(controller.error, isNull);
      expect(controller.yearsError, isNotNull);
      listStatus = 200;
      await controller.refresh();
      expect(controller.yearsError, isNull);
      expect(controller.years, [2026, 2025]);
    },
  );

  test('successful trip mutations invalidate cached scopes and defer refresh when inactive', () async {
    await controller.refresh();
    controller.selectYear(2026);
    await statisticsSettled(controller);
    final before = backend.requests
        .where((r) => r.path == 'trips/statistics')
        .length;
    await deps.trips.delete(tripId(1));
    expect(
      backend.requests.where((r) => r.path == 'trips/statistics'),
      hasLength(before),
    );
    controller.setActive(true);
    await controller.refresh();
    expect(
      backend.requests.where((r) => r.path == 'trips/statistics'),
      hasLength(before + 1),
    );
    controller.selectYear(null);
    await statisticsSettled(controller);
    expect(
      backend.requests.where((r) => r.path == 'trips/statistics'),
      hasLength(before + 2),
    );
  });

  test('rapid scope switches cancel requests and late responses cannot overwrite the selected year', () async {
    await controller.refresh();
    final pending = Completer<ResponseBody>(), started = Completer<void>();
    custom = (r) async {
      if (r.queryParameters['year'] == 2025) {
        started.complete();
        return pending.future;
      }
      return AuthTestBackend.json(
        jsonEncode(statisticsJson(year: r.queryParameters['year'], trips: 7)),
      );
    };
    controller.selectYear(2025);
    await started.future;
    controller.selectYear(2026);
    await statisticsSettled(controller);
    expect(controller.data!.tripCount, 7);
    pending.complete(
      AuthTestBackend.json(jsonEncode(statisticsJson(year: 2025, trips: 99))),
    );
    await Future<void>.delayed(Duration.zero);
    expect(controller.data!.year, 2026);
    expect(controller.data!.tripCount, 7);
  });

  test(
    'a removed selected year falls back to history and fetches its API metrics',
    () async {
      await controller.refresh();
      controller.selectYear(2026);
      await statisticsSettled(controller);
      custom = (r) async => r.path == 'trips'
          ? AuthTestBackend.json(globalList([]))
          : AuthTestBackend.json(
              jsonEncode(
                statisticsJson(year: r.queryParameters['year'], trips: 0),
              ),
            );
      await controller.refresh();
      await statisticsSettled(controller);
      expect(controller.selectedYear, isNull);
      expect(controller.data!.year, isNull);
    },
  );

  test(
    'account changes clear private values and token renewal retains cache',
    () async {
      await controller.refresh();
      final original = controller.data;
      deps.session.refreshTokens = (_) async => testTokens();
      await deps.session.refreshIfCurrent(deps.session.revision);
      expect(controller.data, same(original));
      await deps.session.signOut();
      expect(controller.data, isNull);
      expect(controller.years, isEmpty);
      await deps.session.signIn(testTokens());
      expect(controller.data, isNull);
      await controller.refresh();
      expect(controller.data, isNotNull);
    },
  );

  test(
    'a previous account response cannot populate the new account statistics',
    () async {
      final pending = Completer<ResponseBody>(), started = Completer<void>();
      custom = (r) async {
        if (r.path == 'trips') return AuthTestBackend.json(globalList([]));
        started.complete();
        return pending.future;
      };
      final old = controller.refresh();
      await started.future;
      await deps.session.signOut();
      await deps.session.signIn(testTokens(refresh: 'another-account'));
      custom = null;
      await controller.refresh();
      pending.complete(
        AuthTestBackend.json(jsonEncode(statisticsJson(trips: 99))),
      );
      await old;
      expect(controller.data!.tripCount, 3);
    },
  );

  test(
    'disposing with requests in flight prevents late notifications',
    () async {
      final pending = Completer<ResponseBody>(), started = Completer<void>();
      custom = (r) async {
        if (r.path == 'trips') return AuthTestBackend.json(globalList([]));
        started.complete();
        return pending.future;
      };
      final abandoned = StatisticsController(deps.trips, deps.session);
      var changes = 0;
      abandoned.addListener(() => changes++);
      final loading = abandoned.refresh();
      await started.future;
      abandoned.dispose();
      final previous = changes;
      pending.complete(AuthTestBackend.json(jsonEncode(statisticsJson())));
      await loading;
      expect(changes, previous);
    },
  );
}
