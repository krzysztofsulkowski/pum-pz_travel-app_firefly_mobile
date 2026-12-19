import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../../auth/data/auth_repository.dart';
import '../../home/data/trip.dart';
import '../../home/data/trip_details.dart';
import '../../map/data/global_map_data.dart';
import '../data/community_repository.dart';

class PublicProfileController extends ChangeNotifier {
  PublicProfileController(this.repository, this.userId)
    : _account = repository.accountRevision {
    repository.addListener(_accessChanged);
  }
  final CommunityRepository repository;
  final String userId;
  int _account, _generation = 0, _page = 0;
  bool _disposed = false, loading = false, hasMore = false;
  CancelToken? _cancel;
  PublicProfile? profile;
  List<Trip> trips = const [];
  List<TripDetails> details = const [];
  String? error, mapError;
  GlobalMapSelection get selection => GlobalMapSelection(details);

  void _clear() {
    profile = null;
    trips = const [];
    details = const [];
    hasMore = false;
    mapError = null;
  }

  void _accessChanged() {
    if (_account == repository.accountRevision &&
        repository.unavailable(userId) == null) {
      return;
    }
    _account = repository.accountRevision;
    _generation++;
    _cancel?.cancel();
    loading = false;
    _clear();
    error =
        repository.unavailable(userId)?.message ??
        'Sesja zmieniła się. Otwórz profil ponownie.';
    notifyListeners();
  }

  Future<void> load({bool more = false}) async {
    if (_disposed || (more && (loading || !hasMore))) return;
    final generation = ++_generation;
    _cancel?.cancel();
    final cancel = _cancel = CancelToken();
    loading = true;
    error = mapError = null;
    if (!more) _clear();
    notifyListeners();
    bool current() =>
        !_disposed && generation == _generation && !cancel.isCancelled;
    try {
      final identity = await repository.profile(userId, cancelToken: cancel);
      if (!current()) return;
      final page = await repository.trips(
        userId,
        page: more ? _page + 1 : 1,
        cancelToken: cancel,
      );
      if (!current()) return;
      final loaded = <TripDetails>[];
      for (var i = 0; i < page.items.length; i += 2) {
        await Future.wait(
          page.items.skip(i).take(2).map((trip) async {
            try {
              final value = await repository.details(
                userId,
                trip.id,
                cancelToken: cancel,
              );
              if (current()) loaded.add(value);
            } on PublicProfileUnavailable {
              rethrow;
            } on AuthFailure catch (failure) {
              if (current()) mapError = failure.message;
            }
          }),
        );
        if (!current()) return;
        if (mapError != null) break;
      }
      if (!current()) return;
      profile = identity;
      final unique = <String, Trip>{
        if (more)
          for (final trip in trips) trip.id.toLowerCase(): trip,
        for (final trip in page.items) trip.id.toLowerCase(): trip,
      };
      trips = List.unmodifiable(unique.values);
      details = List.unmodifiable(
        <String, TripDetails>{
          if (more)
            for (final trip in details) trip.id.toLowerCase(): trip,
          for (final trip in loaded) trip.id.toLowerCase(): trip,
        }.values,
      );
      _page = page.page;
      hasMore = page.hasMore;
    } on AuthFailure catch (failure) {
      if (!current()) return;
      _clear();
      error = failure.message;
    } finally {
      if (current()) {
        loading = false;
        notifyListeners();
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _generation++;
    _cancel?.cancel();
    repository.removeListener(_accessChanged);
    super.dispose();
  }
}
