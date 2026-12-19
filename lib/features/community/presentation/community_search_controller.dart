import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../../auth/data/auth_repository.dart';
import '../data/community_repository.dart';

class CommunitySearchController extends ChangeNotifier {
  CommunitySearchController(this.repository)
    : _account = repository.accountRevision {
    repository.addListener(_accessChanged);
  }
  final CommunityRepository repository;
  int _account, _generation = 0, _page = 0;
  Timer? _timer;
  CancelToken? _cancel;
  bool _disposed = false, loading = false, hasMore = false;
  String query = '';
  String? error;
  List<PublicProfile> items = const [];

  void _accessChanged() {
    if (_account != repository.accountRevision) {
      _account = repository.accountRevision;
      changeQuery('');
    } else {
      items = List.unmodifiable(
        items.where((p) => repository.unavailable(p.id) == null),
      );
      notifyListeners();
    }
  }

  void changeQuery(String value) {
    _timer?.cancel();
    _cancel?.cancel();
    _generation++;
    query = value;
    items = const [];
    _page = 0;
    hasMore = false;
    error = null;
    loading = false;
    final length = query.trim().length;
    if (length >= 2 && length <= 100) {
      loading = true;
      _timer = Timer(const Duration(milliseconds: 400), () => load());
    }
    notifyListeners();
  }

  Future<void> load({bool more = false}) async {
    if (_disposed ||
        (more && (loading || !hasMore)) ||
        query.trim().length < 2) {
      return;
    }
    _timer?.cancel();
    final generation = ++_generation;
    _cancel?.cancel();
    final cancel = _cancel = CancelToken();
    loading = true;
    error = null;
    notifyListeners();
    try {
      final result = await repository.search(
        query,
        page: more ? _page + 1 : 1,
        cancelToken: cancel,
      );
      if (_disposed || generation != _generation || cancel.isCancelled) return;
      final profiles = <String, PublicProfile>{
        if (more)
          for (final p in items) p.id.toLowerCase(): p,
        for (final p in result.items)
          if (repository.unavailable(p.id) == null) p.id.toLowerCase(): p,
      };
      items = List.unmodifiable(profiles.values);
      _page = result.page;
      hasMore = result.hasMore;
    } on AuthFailure catch (failure) {
      if (_disposed || generation != _generation || cancel.isCancelled) return;
      error = failure.message;
    } finally {
      if (!_disposed && generation == _generation) {
        loading = false;
        notifyListeners();
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _generation++;
    _timer?.cancel();
    _cancel?.cancel();
    repository.removeListener(_accessChanged);
    super.dispose();
  }
}
