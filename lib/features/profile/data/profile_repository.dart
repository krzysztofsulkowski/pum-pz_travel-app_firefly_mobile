import 'package:dio/dio.dart';

import '../../../core/session/session_controller.dart';
import '../../../core/storage/token_store.dart';
import '../../auth/data/auth_repository.dart';
import 'profile_image.dart';
import 'user_profile.dart';

class ProfileRepository {
  ProfileRepository({required this.dio, required this.session});
  final Dio dio;
  final SessionController session;

  Future<T> _request<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on DioException catch (error) {
      throw AuthFailure.fromDio(error);
    } on FormatException {
      throw const AuthFailure(
        'Serwer zwrócił nieprawidłowe dane profilu. Sprawdź wersję API lub spróbuj ponownie.',
      );
    }
  }

  Future<UserProfile> load({CancelToken? cancelToken}) => _request(
    () async => UserProfile.fromJson(
      (await dio.get<dynamic>('profile/me', cancelToken: cancelToken)).data,
    ),
  );

  static String? contactMessageError(String? value) {
    final message = value?.trim() ?? '';
    if (message.length < 10) {
      return 'Wpisz co najmniej 10 znaków wiadomości.';
    }
    if (message.length > 3000) {
      return 'Wiadomość może mieć maksymalnie 3000 znaków.';
    }
    return null;
  }

  Future<void> sendContactMessage(
    String message, {
    CancelToken? cancelToken,
  }) async {
    final error = contactMessageError(message);
    if (error != null) throw AuthFailure(error);
    await _request(() async {
      final response = await dio.post<dynamic>(
        'profile/contact',
        data: {'message': message.trim()},
        cancelToken: cancelToken,
      );
      if (response.statusCode != 200) {
        throw const AuthFailure('Serwer nie potwierdził wysłania wiadomości.');
      }
    });
  }

  Future<UserProfile> update(
    UserProfile profile, {
    required String username,
    ProfileImage? image,
  }) => _request(() async {
    final data = FormData.fromMap({
      'Username': username.trim(),
      if (image != null)
        'Avatar': MultipartFile.fromBytes(
          image.bytes,
          filename: image.name.split(RegExp(r'[/\\]')).last,
          contentType: DioMediaType.parse(image.contentType),
        ),
    });
    final response = await dio.put<dynamic>(
      'profile/update-profile',
      data: data,
    );
    return profile.updated(response.data);
  });

  Future<UserProfile> setVisibility(UserProfile profile, bool value) =>
      _request(() async {
        final response = await dio.patch<dynamic>(
          'profile/visibility',
          data: {'isPublic': value},
        );
        final data = response.data;
        if (data is! Map<String, dynamic> || data['isPublic'] is! bool) {
          throw const FormatException();
        }
        return profile.withVisibility(data['isPublic']);
      });

  Future<void> changePassword({
    required String newPassword,
    String? currentPassword,
  }) => _request(() async {
    await dio.put<dynamic>(
      'profile/change-password',
      data: {'currentPassword': ?currentPassword, 'newPassword': newPassword},
    );
    const notice = 'Hasło zostało zmienione. Zaloguj się ponownie.';
    try {
      await session.signOut(redirectToLogin: true, notice: notice);
    } on SessionStorageException {
      session.setSignOutNotice(
        '$notice Nie udało się usunąć zapisu starej sesji z urządzenia.',
      );
    }
  });

  Uri? avatarUri(String? value) {
    try {
      if (value == null || value.trim().isEmpty) return null;
      final base = Uri.parse(dio.options.baseUrl);
      final uri = base.resolve(value);
      if (uri.userInfo.isNotEmpty || uri.host.isEmpty) return null;
      if (uri.scheme == 'https' ||
          (uri.scheme == 'http' &&
              base.scheme == 'http' &&
              uri.origin == base.origin)) {
        return uri;
      }
      return null;
    } on FormatException {
      return null;
    }
  }
}
