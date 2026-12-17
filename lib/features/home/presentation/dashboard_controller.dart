import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../../auth/data/auth_repository.dart';
import '../data/trip.dart';
import '../data/trip_repository.dart';

class DashboardController extends ChangeNotifier {
  DashboardController(this.repository);
  final TripRepository repository;
  final _cancel = CancelToken();
  List<Trip> _items = [];
  List<Trip> get items => List.unmodifiable(_items);
  int totalCount = 0, _page = 0;
  bool loading = false,
      loadingMore = false,
      hasMore = false,
      initialized = false,
      _disposed = false;
  String? deletingId, error, moreError, message;
  bool get busy => loading || loadingMore || deletingId != null;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  void _replace(TripPage page) {
    _items = page.items;
    totalCount = page.totalCount;
    _page = page.page;
    hasMore = page.hasMore;
    initialized = true;
  }

  Future<void> refresh() async {
    if (busy || _disposed) return;
    loading = true;
    error = moreError = message = null;
    _notify();
    try {
      final page = await repository.list(cancelToken: _cancel);
      if (!_disposed) _replace(page);
    } on AuthFailure catch (failure) {
      if (!_disposed) error = failure.message;
    } finally {
      loading = false;
      _notify();
    }
  }

  Future<void> loadMore() async {
    if (busy || !hasMore || _disposed) return;
    loadingMore = true;
    moreError = null;
    _notify();
    try {
      final page = await repository.list(page: _page + 1, cancelToken: _cancel);
      if (!_disposed) {
        final seen = _items.map((trip) => trip.id).toSet();
        _items = [..._items, ...page.items.where((trip) => seen.add(trip.id))];
        _page = page.page;
        totalCount = page.totalCount;
        hasMore = page.hasMore;
      }
    } on AuthFailure catch (failure) {
      if (!_disposed) moreError = failure.message;
    } finally {
      loadingMore = false;
      _notify();
    }
  }

  Future<void> remove(Trip trip) async {
    if (busy || _disposed) return;
    deletingId = trip.id;
    error = moreError = message = null;
    _notify();
    try {
      await repository.delete(trip.id, cancelToken: _cancel);
      if (_disposed) return;
      _items = _items.where((item) => item.id != trip.id).toList();
      if (totalCount > 0) totalCount--;
      hasMore = false;
      message = 'Podróż została usunięta.';
      try {
        final page = await repository.list(cancelToken: _cancel);
        if (!_disposed) _replace(page);
      } on AuthFailure catch (failure) {
        if (!_disposed) {
          error = 'Nie udało się odświeżyć listy. ${failure.message}';
        }
      }
    } on AuthFailure catch (failure) {
      if (!_disposed) error = failure.message;
    } finally {
      deletingId = null;
      _notify();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _cancel.cancel();
    super.dispose();
  }
}
