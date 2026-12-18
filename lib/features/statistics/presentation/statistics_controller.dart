import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../../../core/session/session_controller.dart';
import '../../auth/data/auth_repository.dart';
import '../../home/data/trip_repository.dart';
import '../data/travel_statistics.dart';

class StatisticsController extends ChangeNotifier {
  StatisticsController(this.repository, this.session)
    : _accountRevision = session.accountRevision {
    repository.addListener(_tripsChanged);
    session.addListener(_sessionChanged);
  }
  final TripRepository repository;
  final SessionController session;
  final _cache = <int?, TravelStatistics>{};
  TravelStatistics? data;
  List<int> years = const [];
  int? selectedYear;
  String? error, yearsError;
  bool loading = false,
      _active = false,
      _disposed = false,
      _dirty = true,
      _yearsDirty = true;
  int _generation = 0, _accountRevision;
  CancelToken? _cancel;
  Future<void>? _pending;

  void setActive(bool active) {
    if (_active == active) return;
    _active = active;
    if (active && _dirty && !loading) scheduleMicrotask(refresh);
  }

  void _tripsChanged() {
    _cache.clear();
    _invalidate();
  }

  void _sessionChanged() {
    if (_accountRevision == session.accountRevision && session.isSignedIn) {
      return;
    }
    _accountRevision = session.accountRevision;
    _cache.clear();
    data = null;
    years = const [];
    selectedYear = null;
    error = yearsError = null;
    _invalidate();
  }

  void _invalidate() {
    if (_disposed) return;
    _generation++;
    _cancel?.cancel();
    _pending = null;
    loading = false;
    _dirty = _yearsDirty = true;
    notifyListeners();
    if (_active && session.isSignedIn) scheduleMicrotask(refresh);
  }

  void selectYear(int? year) {
    if (_disposed ||
        year == selectedYear ||
        (year != null && !years.contains(year))) {
      return;
    }
    _generation++;
    _cancel?.cancel();
    _pending = null;
    loading = false;
    selectedYear = year;
    data = _cache[year];
    error = null;
    if (data != null && !_yearsDirty) {
      notifyListeners();
    } else {
      _start();
    }
  }

  Future<void> refresh() {
    if (_disposed || !session.isSignedIn) return Future.value();
    if (loading) return _pending ?? Future.value();
    _cache.clear();
    _yearsDirty = true;
    return _start();
  }

  Future<void> _start() {
    if (_disposed || !session.isSignedIn) return Future.value();
    final generation = ++_generation;
    _cancel?.cancel();
    final cancel = _cancel = CancelToken();
    loading = true;
    error = null;
    if (_yearsDirty) yearsError = null;
    notifyListeners();
    return _pending = _load(generation, selectedYear, cancel);
  }

  bool _current(int generation) =>
      !_disposed && generation == _generation && session.isSignedIn;

  Future<void> _load(int generation, int? year, CancelToken cancel) async {
    Future<void> metrics() async {
      try {
        final value = await repository.statistics(
          year: year,
          cancelToken: cancel,
        );
        if (!_current(generation)) return;
        _cache[year] = data = value;
      } on AuthFailure catch (failure) {
        if (_current(generation)) error = failure.message;
      }
      if (_current(generation)) notifyListeners();
    }

    Future<void> ranges() async {
      try {
        final value = await repository.statisticsYears(cancelToken: cancel);
        if (!_current(generation)) return;
        years = value;
        _yearsDirty = false;
      } on AuthFailure catch (failure) {
        if (_current(generation)) yearsError = failure.message;
      }
      if (_current(generation)) notifyListeners();
    }

    await Future.wait([metrics(), if (_yearsDirty) ranges()]);
    if (!_current(generation)) return;
    loading = false;
    _pending = null;
    _dirty = false;
    if (!_yearsDirty && selectedYear != null && !years.contains(selectedYear)) {
      selectYear(null);
    } else {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _cancel?.cancel();
    repository.removeListener(_tripsChanged);
    session.removeListener(_sessionChanged);
    _cache.clear();
    super.dispose();
  }
}
