import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../../auth/data/auth_repository.dart';
import '../data/trip_repository.dart';
import '../data/trip_route.dart';

class TripStagesController extends ChangeNotifier {
  TripStagesController(
    this.repository, {
    List<TripStopDraft> initialStops = const [],
  }) : _stops = initialStops.isEmpty
           ? [const TripStopDraft(localId: 0), const TripStopDraft(localId: 1)]
           : List.of(initialStops) {
    _nextId = _stops.fold(
      0,
      (max, stop) => stop.localId >= max ? stop.localId + 1 : max,
    );
  }

  final TripRepository repository;
  List<TripStopDraft> _stops;
  List<TripStopDraft> get stops => List.unmodifiable(_stops);
  List<TransportMode> modes = [];
  TripRoutePreview? preview;
  String? modesError, routeError;
  bool loadingModes = false,
      calculating = false,
      _disposed = false,
      _loaded = false;
  int _revision = 0, _nextId = 0;
  final _modesCancel = CancelToken();
  CancelToken? _previewCancel;

  Future<void> loadModes() async {
    if (_loaded || loadingModes || _disposed) return;
    loadingModes = true;
    modesError = null;
    notifyListeners();
    try {
      final result = await repository.transportModes(cancelToken: _modesCancel);
      if (_disposed) return;
      if (result.isEmpty) {
        throw const AuthFailure(
          'Brak dostępnych środków transportu. Spróbuj ponownie później.',
        );
      }
      modes = result;
      _loaded = true;
      _stops = [
        for (final stop in _stops)
          TripStopDraft(
            localId: stop.localId,
            place: stop.place,
            query: stop.query,
            transport: modes.any((m) => m.id == stop.transport?.id)
                ? stop.transport
                : null,
          ),
      ];
    } on AuthFailure catch (failure) {
      if (!_disposed) modesError = failure.message;
    } finally {
      if (!_disposed) {
        loadingModes = false;
        notifyListeners();
      }
    }
  }

  void _changed() {
    _revision++;
    _previewCancel?.cancel();
    calculating = false;
    preview = null;
    routeError = null;
    notifyListeners();
  }

  void setPlace(int id, PlaceSuggestion? place, {String? query}) {
    _stops = [
      for (final stop in _stops)
        if (stop.localId == id)
          TripStopDraft(
            localId: id,
            place: place,
            transport: stop.transport,
            query: query ?? place?.name ?? stop.query,
          )
        else
          stop,
    ];
    _changed();
  }

  void setTransport(int id, TransportMode mode) {
    if (!modes.any((m) => m.id == mode.id)) return;
    _stops = [
      for (final stop in _stops)
        if (stop.localId == id)
          TripStopDraft(
            localId: id,
            place: stop.place,
            transport: mode,
            query: stop.query,
          )
        else
          stop,
    ];
    _changed();
  }

  void add() {
    if (_stops.length >= 50) return;
    _stops.add(TripStopDraft(localId: _nextId++));
    _changed();
  }

  void _reorder(void Function() change) {
    final incoming = <String, TransportMode?>{
      for (var i = 1; i < _stops.length; i++)
        '${_stops[i - 1].localId}:${_stops[i].localId}': _stops[i].transport,
    };
    change();
    _stops = [
      for (var i = 0; i < _stops.length; i++)
        TripStopDraft(
          localId: _stops[i].localId,
          place: _stops[i].place,
          query: _stops[i].query,
          transport: i == 0
              ? null
              : incoming['${_stops[i - 1].localId}:${_stops[i].localId}'],
        ),
    ];
    _changed();
  }

  void remove(int index) => _reorder(() => _stops.removeAt(index));
  void move(int from, int to) {
    if (to < 0 || to >= _stops.length || from == to) return;
    _reorder(() {
      final stop = _stops.removeAt(from);
      _stops.insert(to, stop);
    });
  }

  Future<void> calculate() async {
    if (calculating || _disposed) return;
    routeError = TripStopDraft.validate(_stops);
    if (routeError != null) {
      notifyListeners();
      return;
    }
    final revision = _revision;
    final snapshot = stops;
    preview = null;
    _previewCancel = CancelToken();
    calculating = true;
    notifyListeners();
    try {
      final result = await repository.previewRoute(
        snapshot,
        cancelToken: _previewCancel,
      );
      if (!_disposed && revision == _revision) preview = result;
    } on AuthFailure catch (failure) {
      if (!_disposed && revision == _revision) routeError = failure.message;
    } finally {
      if (!_disposed && revision == _revision) {
        calculating = false;
        notifyListeners();
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _modesCancel.cancel();
    _previewCancel?.cancel();
    super.dispose();
  }
}
