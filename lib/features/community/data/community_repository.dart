import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../../../core/session/session_controller.dart';
import '../../auth/data/auth_repository.dart';
import '../../home/data/trip.dart';
import '../../home/data/trip_details.dart';

class PublicProfile {
  const PublicProfile(this.id, this.name, this.avatarUrl);
  final String id, name;
  final String? avatarUrl;

  factory PublicProfile.fromJson(dynamic value) {
    if (value is! Map<String, dynamic> ||
        value['id'] is! String ||
        !Trip.isValidId(value['id']) ||
        value['userName'] is! String ||
        (value['userName'] as String).trim().isEmpty ||
        value['isPublic'] != true ||
        (value['avatarUrl'] != null && value['avatarUrl'] is! String)) {
      throw const FormatException('Invalid public profile');
    }
    return PublicProfile(value['id'], value['userName'], value['avatarUrl']);
  }
}

class PublicProfileResults {
  const PublicProfileResults(
    this.items,
    this.page,
    this.totalCount,
    this.hasMore,
  );
  final List<PublicProfile> items;
  final int page, totalCount;
  final bool hasMore;

  factory PublicProfileResults.fromJson(dynamic data, int page) {
    if (data is! Map<String, dynamic> ||
        data['items'] is! List ||
        data['page'] != page ||
        data['pageSize'] != 20 ||
        data['totalCount'] is! int ||
        data['totalCount'] < 0 ||
        data['hasMore'] is! bool) {
      throw const FormatException();
    }
    final items = (data['items'] as List).map(PublicProfile.fromJson).toList();
    if (items.length > 20 ||
        items.length > data['totalCount'] ||
        (items.isEmpty && data['hasMore'] == true) ||
        items.map((p) => p.id.toLowerCase()).toSet().length != items.length ||
        data['hasMore'] != (page * 20 < data['totalCount'])) {
      throw const FormatException();
    }
    return PublicProfileResults(
      List.unmodifiable(items),
      page,
      data['totalCount'],
      data['hasMore'],
    );
  }
}

class PublicProfileUnavailable extends AuthFailure {
  const PublicProfileUnavailable({this.private = true})
    : super(
        private
            ? 'Ten profil jest prywatny.'
            : 'Nie znaleziono profilu lub podróży.',
      );
  final bool private;
}

class CommunityRepository extends ChangeNotifier {
  CommunityRepository({required this.dio, required this.session})
    : _account = session.accountRevision {
    session.addListener(_sessionChanged);
  }
  final Dio dio;
  final SessionController session;
  int _account;
  int _privacyRevision = 0;
  int get accountRevision => _account;
  final _blocked = <String, PublicProfileUnavailable>{};
  final _epochs = <String, int>{};
  DateTime? _limitedUntil;
  bool _disposed = false;
  PublicProfileUnavailable? unavailable(String id) =>
      _blocked[id.toLowerCase()];

  void _sessionChanged() {
    if (_account == session.accountRevision) return;
    _account = session.accountRevision;
    _blocked.clear();
    _epochs.clear();
    _limitedUntil = null;
    if (!_disposed) notifyListeners();
  }

  Future<T> _read<T>(
    String path,
    T Function(dynamic) parse, {
    String? userId,
    Map<String, dynamic>? query,
    CancelToken? cancelToken,
  }) async {
    final account = _account, epoch = _epochs[userId?.toLowerCase()] ?? 0;
    final privacyRevision = _privacyRevision;
    if (_limitedUntil?.isAfter(DateTime.now()) == true) {
      throw const AuthFailure(
        'Zbyt wiele zapytań. Odczekaj minutę i spróbuj ponownie.',
      );
    }
    try {
      final response = await dio.get<dynamic>(
        path,
        queryParameters: query,
        cancelToken: cancelToken,
      );
      if (_disposed ||
          account != _account ||
          (userId == null && privacyRevision != _privacyRevision) ||
          (userId != null && epoch != (_epochs[userId.toLowerCase()] ?? 0))) {
        throw const AuthFailure('Dane profilu zmieniły się. Odśwież widok.');
      }
      return parse(response.data);
    } on DioException catch (error) {
      if (!_disposed && account == _account) {
        final status = error.response?.statusCode;
        if (userId != null && (status == 403 || status == 404)) {
          final failure = PublicProfileUnavailable(private: status == 403);
          final id = userId.toLowerCase();
          _blocked[id] = failure;
          _privacyRevision++;
          _epochs[id] = (_epochs[id] ?? 0) + 1;
          notifyListeners();
          throw failure;
        }
        if (status == 429) {
          final seconds =
              int.tryParse(
                error.response?.headers.value('retry-after') ?? '',
              ) ??
              60;
          _limitedUntil = DateTime.now().add(
            Duration(seconds: seconds.clamp(1, 3600)),
          );
        }
      }
      throw AuthFailure.fromDio(error);
    } on FormatException {
      throw const AuthFailure(
        'Serwer zwrócił nieprawidłowe dane społeczności. Spróbuj ponownie.',
      );
    }
  }

  Future<PublicProfileResults> search(
    String query, {
    int page = 1,
    CancelToken? cancelToken,
  }) async {
    final text = query.trim();
    if (text.length < 2 || text.length > 100 || page < 1 || page > 1000000) {
      throw const AuthFailure('Wpisz od 2 do 100 znaków nazwy użytkownika.');
    }
    final result = await _read(
      'community/users',
      (data) => PublicProfileResults.fromJson(data, page),
      query: {'query': text, 'page': page, 'pageSize': 20},
      cancelToken: cancelToken,
    );
    for (final profile in result.items) {
      _blocked.remove(profile.id.toLowerCase());
    }
    return result;
  }

  Future<PublicProfile> profile(String id, {CancelToken? cancelToken}) async {
    _validateId(id);
    final profile = await _read(
      'community/users/$id',
      (data) {
        final value = PublicProfile.fromJson(data);
        if (value.id.toLowerCase() != id.toLowerCase()) {
          throw const FormatException();
        }
        return value;
      },
      userId: id,
      cancelToken: cancelToken,
    );
    _blocked.remove(id.toLowerCase());
    return profile;
  }

  Future<TripPage> trips(String id, {int page = 1, CancelToken? cancelToken}) {
    _validateId(id);
    if (page < 1 || page > 1000000) {
      throw const AuthFailure('Nieprawidłowa strona.');
    }
    return _read(
      'community/users/$id/trips',
      (data) => TripPage.fromJson(data, requestedPage: page),
      userId: id,
      query: {'page': page, 'pageSize': 10},
      cancelToken: cancelToken,
    );
  }

  Future<TripDetails> details(
    String userId,
    String tripId, {
    CancelToken? cancelToken,
  }) {
    _validateId(userId);
    _validateId(tripId);
    return _read(
      'community/users/$userId/trips/$tripId',
      (data) {
        final trip = TripDetails.fromJson(data);
        if (trip.id.toLowerCase() != tripId.toLowerCase()) {
          throw const FormatException();
        }
        return trip;
      },
      userId: userId,
      cancelToken: cancelToken,
    );
  }

  static void _validateId(String id) {
    if (!Trip.isValidId(id)) {
      throw const PublicProfileUnavailable(private: false);
    }
  }

  @override
  void dispose() {
    _disposed = true;
    session.removeListener(_sessionChanged);
    super.dispose();
  }
}
