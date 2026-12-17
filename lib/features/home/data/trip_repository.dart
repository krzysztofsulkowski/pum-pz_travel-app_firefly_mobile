import 'package:dio/dio.dart';

import '../../auth/data/auth_repository.dart';
import 'trip.dart';
import 'trip_draft.dart';

class TripRepository {
  const TripRepository({required this.dio});
  final Dio dio;

  Future<void> create(TripDraft draft, {CancelToken? cancelToken}) async {
    final error = draft.validationError;
    if (error != null) throw AuthFailure(error);
    try {
      await dio.post<void>(
        'trips',
        data: draft.toJson(),
        cancelToken: cancelToken,
      );
    } on DioException catch (error) {
      throw AuthFailure.fromDio(error);
    }
  }

  Future<TripPage> list({int page = 1, CancelToken? cancelToken}) async {
    try {
      final response = await dio.get<dynamic>(
        'trips',
        queryParameters: {
          'page': page,
          'pageSize': 20,
          'sortBy': 'startdate',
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
  }
}
