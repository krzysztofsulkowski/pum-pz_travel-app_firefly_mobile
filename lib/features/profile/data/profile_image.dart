import 'dart:typed_data';

import '../../auth/data/auth_repository.dart';

class ProfileImage {
  ProfileImage({required this.name, required this.bytes}) {
    if (bytes.isEmpty || bytes.length > maxBytes) {
      throw const AuthFailure('Zdjęcie musi mieć od 1 bajta do 5 MB.');
    }
    final extension = name.split('.').last.toLowerCase();
    final png =
        bytes.length >= 8 &&
        bytes[0] == 137 &&
        bytes[1] == 80 &&
        bytes[2] == 78 &&
        bytes[3] == 71 &&
        bytes[4] == 13 &&
        bytes[5] == 10 &&
        bytes[6] == 26 &&
        bytes[7] == 10;
    final jpeg =
        bytes.length >= 3 &&
        bytes[0] == 255 &&
        bytes[1] == 216 &&
        bytes[2] == 255;
    final webp =
        bytes.length >= 12 &&
        String.fromCharCodes(bytes.take(4)) == 'RIFF' &&
        String.fromCharCodes(bytes.sublist(8, 12)) == 'WEBP';
    if (!((extension == 'png' && png) ||
        ({'jpg', 'jpeg'}.contains(extension) && jpeg) ||
        (extension == 'webp' && webp))) {
      throw const AuthFailure(
        'Wybierz zdjęcie JPG, PNG lub WebP o rozmiarze do 5 MB.',
      );
    }
    contentType = png
        ? 'image/png'
        : jpeg
        ? 'image/jpeg'
        : 'image/webp';
  }
  static const maxBytes = 5 * 1024 * 1024;
  final String name;
  final Uint8List bytes;
  late final String contentType;
}
