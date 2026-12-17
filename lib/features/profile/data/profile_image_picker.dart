import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';

import '../../auth/data/auth_repository.dart';
import 'profile_image.dart';

abstract interface class ProfileImagePicker {
  Future<ProfileImage?> pick();
  Future<ProfileImage?> recover();
}

class GalleryProfileImagePicker implements ProfileImagePicker {
  final _picker = ImagePicker();

  Future<ProfileImage?> _read(XFile? file) async {
    if (file == null) return null;
    if (await file.length() > ProfileImage.maxBytes) {
      throw const AuthFailure('Zdjęcie nie może przekraczać 5 MB.');
    }
    return ProfileImage(name: file.name, bytes: await file.readAsBytes());
  }

  @override
  Future<ProfileImage?> pick() async => _read(
    await _picker.pickImage(
      source: ImageSource.gallery,
      requestFullMetadata: false,
    ),
  );

  @override
  Future<ProfileImage?> recover() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return null;
    final response = await _picker.retrieveLostData();
    if (response.isEmpty) return null;
    if (response.exception != null) {
      throw const AuthFailure(
        'Nie udało się odzyskać wybranego zdjęcia. Wybierz je ponownie.',
      );
    }
    final files = response.files;
    return _read(files == null || files.isEmpty ? null : files.first);
  }
}
