import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../../auth/data/auth_repository.dart';
import 'trip.dart';
import 'trip_details.dart';
import 'trip_draft.dart';
import 'trip_route.dart';
import 'trip_years.dart';
import '../../statistics/data/travel_statistics.dart';

class TripRepository extends ChangeNotifier {
  TripRepository({required this.dio});
  final Dio dio;
  bool _disposed = false;
  String? _lastChangedTripId;
  String? get lastChangedTripId => _lastChangedTripId;

  Future<TravelStatistics> statistics({
    int? year,
    CancelToken? cancelToken,
  }) async {
    if (year != null && (year < 1 || year > 9999)) {
      throw const AuthFailure('Wybierz poprawny rok.');
    }
    try {
      final response = await dio.get<dynamic>(
        'trips/statistics',
        queryParameters: {'year': ?year},
        cancelToken: cancelToken,
      );
      final data = TravelStatistics.fromJson(response.data);
      if (data.year != year) {
        throw const FormatException('Statistics year mismatch');
      }
      return data;
    } on DioException catch (error) {
      if (error.response?.statusCode == 404) {
        throw const AuthFailure(
          'Statystyki są obecnie niedostępne. Spróbuj ponownie później.',
        );
      }
      throw AuthFailure.fromDio(error);
    } on FormatException {
      throw const AuthFailure(
        'Serwer zwrócił nieprawidłowe statystyki. Spróbuj ponownie.',
      );
    }
  }

  Future<List<int>> statisticsYears({CancelToken? cancelToken}) async {
    final trips = <Trip>[];
    final ids = <String>{};
    int? expected;
    for (var page = 1; ; page++) {
      final result = await list(
        page: page,
        pageSize: 100,
        sortBy: 'createdat',
        cancelToken: cancelToken,
      );
      expected ??= result.totalCount;
      if (expected != result.totalCount ||
          result.items.any((t) => !ids.add(t.id.toLowerCase()))) {
        throw const AuthFailure(
          'Lista podróży zmieniła się. Odśwież dostępne lata.',
        );
      }
      trips.addAll(result.items);
      if (!result.hasMore) break;
    }
    if (trips.length != expected) {
      throw const AuthFailure(
        'Lista dostępnych lat jest niepełna. Spróbuj ponownie.',
      );
    }
    return availableTripYears(
      trips.map((t) => (start: t.startDate, end: t.endDate)),
    );
  }

  void _changed([String? id]) {
    if (_disposed) return;
    _lastChangedTripId = id?.toLowerCase();
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  Future<TripDetails> details(String id, {CancelToken? cancelToken}) async {
    if (!Trip.isValidId(id)) throw const TripNotFoundFailure();
    try {
      final response = await dio.get<dynamic>(
        'trips/$id',
        cancelToken: cancelToken,
      );
      final trip = TripDetails.fromJson(response.data);
      if (trip.id.toLowerCase() != id.toLowerCase()) {
        throw const FormatException();
      }
      return trip;
    } on DioException catch (error) {
      if (error.response?.statusCode == 404) throw const TripNotFoundFailure();
      if (error.response?.statusCode == 403) {
        throw const AuthFailure('Nie masz dostępu do tej podróży.');
      }
      throw AuthFailure.fromDio(error);
    } on FormatException {
      throw const AuthFailure(
        'Serwer zwrócił nieprawidłowe szczegóły podróży. Spróbuj ponownie.',
      );
    }
  }

  Future<List<TransportMode>> transportModes({CancelToken? cancelToken}) async {
    try {
      final response = await dio.get<dynamic>(
        'trips/transport-modes',
        cancelToken: cancelToken,
      );
      if (response.data is! List) throw const FormatException();
      final modes = (response.data as List)
          .map(TransportMode.fromJson)
          .toList();
      if (modes.map((m) => m.id).toSet().length != modes.length) {
        throw const FormatException();
      }
      return modes;
    } on DioException catch (error) {
      throw AuthFailure.fromDio(error);
    } on FormatException {
      throw const AuthFailure(
        'Serwer zwrócił nieprawidłowe środki transportu. Spróbuj ponownie.',
      );
    }
  }

  Future<List<PlaceSuggestion>> searchPlaces(
    String query, {
    CancelToken? cancelToken,
  }) async {
    final text = query.trim();
    if (text.length < 3) return [];
    if (text.length > 100) {
      throw const AuthFailure('Wpisz maksymalnie 100 znaków.');
    }
    try {
      final response = await dio.get<dynamic>(
        'places/search',
        queryParameters: {'query': text, 'limit': 5, 'language': 'pl'},
        cancelToken: cancelToken,
      );
      final data = response.data;
      if (data is! Map<String, dynamic> ||
          data['places'] is! List ||
          data['attribution'] is! String) {
        throw const FormatException();
      }
      return (data['places'] as List).map(PlaceSuggestion.fromJson).toList();
    } on DioException catch (error) {
      throw AuthFailure.fromDio(error);
    } on FormatException {
      throw const AuthFailure(
        'Serwer zwrócił nieprawidłowe miejscowości. Spróbuj ponownie.',
      );
    }
  }

  Future<TripRoutePreview> previewRoute(
    List<TripStopDraft> stops, {
    CancelToken? cancelToken,
  }) async {
    final error = TripStopDraft.validate(stops);
    if (error != null) throw AuthFailure(error);
    try {
      final response = await dio.post<dynamic>(
        'trips/route-preview',
        data: {'stops': TripStopDraft.serialize(stops)},
        cancelToken: cancelToken,
        options: Options(receiveTimeout: const Duration(seconds: 60)),
      );
      return TripRoutePreview.fromJson(response.data, stopCount: stops.length);
    } on DioException catch (error) {
      throw AuthFailure.fromDio(error);
    } on FormatException {
      throw const AuthFailure(
        'Serwer zwrócił nieprawidłowy podgląd trasy. Spróbuj ponownie.',
      );
    }
  }

  Future<void> create(TripDraft draft, {CancelToken? cancelToken}) async {
    final error = draft.validationError;
    if (error != null) throw AuthFailure(error);
    try {
      await dio.post<void>(
        'trips',
        data: draft.toJson(),
        cancelToken: cancelToken,
        options: Options(receiveTimeout: const Duration(seconds: 60)),
      );
      _changed();
    } on DioException catch (error) {
      throw AuthFailure.fromDio(error);
    }
  }

  Future<void> update(
    String id,
    TripDraft draft, {
    CancelToken? cancelToken,
  }) async {
    if (!Trip.isValidId(id)) throw const TripNotFoundFailure();
    final error = draft.editValidationError;
    if (error != null) throw AuthFailure(error);
    try {
      await dio.put<void>(
        'trips/$id',
        data: draft.toJson(),
        cancelToken: cancelToken,
        options: Options(receiveTimeout: const Duration(seconds: 60)),
      );
      _changed(id);
    } on DioException catch (error) {
      if (error.response?.statusCode == 404) throw const TripNotFoundFailure();
      throw AuthFailure.fromDio(error);
    }
  }

  Future<TripPage> list({
    int page = 1,
    int pageSize = 20,
    String sortBy = 'startdate',
    CancelToken? cancelToken,
  }) async {
    try {
      final response = await dio.get<dynamic>(
        'trips',
        queryParameters: {
          'page': page,
          'pageSize': pageSize,
          'sortBy': sortBy,
          'sortDirection': 'desc',
        },
        cancelToken: cancelToken,
      );
      return TripPage.fromJson(response.data, requestedPage: page);
    } on DioException catch (error) {
      throw AuthFailure.fromDio(error);
    } on FormatException {
      throw const AuthFailure(
        'Serwer zwrócił nieprawidłową listę podróży. Spróbuj ponownie.',
      );
    }
  }

  Future<void> delete(String id, {CancelToken? cancelToken}) async {
    try {
      await dio.delete<void>(
        'trips/${Uri.encodeComponent(id)}',
        cancelToken: cancelToken,
      );
    } on DioException catch (error) {
      if (error.response?.statusCode != 404) throw AuthFailure.fromDio(error);
    }
    _changed(id);
  }
}

class TripNotFoundFailure extends AuthFailure {
  const TripNotFoundFailure()
    : super(
        'Nie znaleziono podróży. Mogła zostać usunięta lub nie jest dostępna.',
      );
}
