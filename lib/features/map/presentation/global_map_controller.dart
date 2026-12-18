import 'dart:async';
import 'dart:math' as math;

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../../../core/session/session_controller.dart';
import '../../auth/data/auth_repository.dart';
import '../../home/data/trip.dart';
import '../../home/data/trip_details.dart';
import '../../home/data/trip_repository.dart';
import '../data/global_map_data.dart';

class GlobalMapController extends ChangeNotifier {
  GlobalMapController(this.repository, this.session)
    : _accountRevision = session.accountRevision {
    repository.addListener(_changed);
    session.addListener(_sessionChanged);
  }
  final TripRepository repository;
  final SessionController session;
  static const concurrency = 3;
  Map<String, TripDetails> _cache = {};
  GlobalMapCollection _collection = GlobalMapCollection([]);
  late GlobalMapSelection selection = _collection.select(null);
  List<int> get years => _collection.years;
  bool get hasCurrentData =>
      initialized && !loading && !_dirty && error == null;
  int? selectedYear;
  int loaded = 0, total = 0;
  bool loading = false,
      initialized = false,
      _active = false,
      _dirty = true,
      _disposed = false;
  int _generation = 0, _accountRevision;
  String? error;
  CancelToken? _cancel;
  Future<void>? _pending;

  void setActive(bool value) {
    if (_active == value) return;
    _active = value;
    if (value && _dirty && !loading) scheduleMicrotask(refresh);
  }

  void _changed() {
    final id = repository.lastChangedTripId;
    if (id != null) _cache.remove(id);
    _invalidate();
  }

  void _sessionChanged() {
    if (_accountRevision == session.accountRevision && session.isSignedIn) {
      return;
    }
    _accountRevision = session.accountRevision;
    _cache = {};
    _collection = GlobalMapCollection([]);
    selection = _collection.select(null);
    selectedYear = null;
    initialized = false;
    total = loaded = 0;
    error = null;
    _invalidate();
  }

  void _invalidate() {
    if (_disposed) return;
    _generation++;
    _cancel?.cancel();
    _pending = null;
    loading = false;
    _dirty = true;
    notifyListeners();
    if (_active && session.isSignedIn) scheduleMicrotask(refresh);
  }

  void selectYear(int? year) {
    if (_disposed || (year != null && !years.contains(year))) return;
    selectedYear = year;
    selection = _collection.select(year);
    notifyListeners();
  }

  Future<void> refresh() {
    if (_disposed || !session.isSignedIn) return Future.value();
    if (loading) return _pending ?? Future.value();
    final generation = ++_generation;
    _cancel?.cancel();
    final cancel = _cancel = CancelToken();
    loading = true;
    error = null;
    loaded = total = 0;
    notifyListeners();
    return _pending = _load(generation, cancel);
  }

  bool _current(int generation) =>
      !_disposed && generation == _generation && session.isSignedIn;

  Future<void> _load(int generation, CancelToken cancel) async {
    try {
      final summaries = <Trip>[];
      final seen = <String>{};
      int? expected;
      for (var page = 1; ; page++) {
        final result = await repository.list(
          page: page,
          pageSize: 100,
          sortBy: 'createdat',
          cancelToken: cancel,
        );
        if (!_current(generation)) return;
        expected ??= result.totalCount;
        if (expected != result.totalCount) {
          throw const AuthFailure(
            'Lista podróży zmieniła się podczas pobierania. Odśwież mapę.',
          );
        }
        for (final trip in result.items) {
          if (!seen.add(trip.id.toLowerCase())) {
            throw const AuthFailure(
              'Nie udało się pobrać spójnej listy podróży. Odśwież mapę.',
            );
          }
          summaries.add(trip);
        }
        total = expected;
        notifyListeners();
        if (!result.hasMore) break;
      }
      if (summaries.length != expected) {
        throw const AuthFailure('Lista podróży jest niepełna. Odśwież mapę.');
      }
      final ready = <String, TripDetails>{};
      final missing = <Trip>[];
      for (final trip in summaries) {
        final cached = _cache[trip.id.toLowerCase()];
        if (cached != null &&
            trip.updatedAt != null &&
            cached.updatedAt == trip.updatedAt) {
          ready[trip.id.toLowerCase()] = cached;
        } else {
          missing.add(trip);
        }
      }
      loaded = ready.length;
      var index = 0;
      Future<void> worker() async {
        while (_current(generation) &&
            !cancel.isCancelled &&
            index < missing.length) {
          final summary = missing[index++];
          final details = await repository.details(
            summary.id,
            cancelToken: cancel,
          );
          if (!_current(generation) || cancel.isCancelled) return;
          ready[summary.id.toLowerCase()] = details;
          loaded = ready.length;
          notifyListeners();
        }
      }

      await Future.wait(
        List.generate(math.min(concurrency, missing.length), (_) => worker()),
        eagerError: true,
      );
      if (!_current(generation)) return;
      final trips = [
        for (final trip in summaries) ready[trip.id.toLowerCase()]!,
      ];
      trips.sort((a, b) {
        final left = a.startDate ?? a.endDate, right = b.startDate ?? b.endDate;
        if (left == null && right != null) return 1;
        if (right == null && left != null) return -1;
        final date = left == null ? 0 : right!.compareTo(left);
        return date == 0 ? a.id.compareTo(b.id) : date;
      });
      _cache = ready;
      _collection = GlobalMapCollection(trips);
      if (selectedYear != null && !years.contains(selectedYear)) {
        selectedYear = null;
      }
      selection = _collection.select(selectedYear);
      initialized = true;
      _dirty = false;
    } on AuthFailure catch (failure) {
      if (_current(generation)) {
        error = failure.message;
        _dirty = false;
        cancel.cancel();
      }
    } finally {
      if (_current(generation)) {
        loading = false;
        _pending = null;
        notifyListeners();
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _cancel?.cancel();
    repository.removeListener(_changed);
    session.removeListener(_sessionChanged);
    _cache.clear();
    super.dispose();
  }
}
