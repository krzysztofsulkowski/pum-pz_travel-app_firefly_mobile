import 'dart:convert';

import 'package:firefly_mobile/features/profile/data/profile_image.dart';
import 'package:firefly_mobile/features/profile/data/profile_image_picker.dart';

const profileJson =
    '{"id":"user-id","userName":"traveler","email":"user@example.com","avatarUrl":null,"isPublic":true,"hasPassword":true}';
const updatedProfileJson =
    '{"username":"new_name","avatarUrl":null,"isPublic":true}';

ProfileImage testProfileImage() => ProfileImage(
  name: 'avatar.png',
  bytes: base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jRaoAAAAASUVORK5CYII=',
  ),
);

class TestProfileImagePicker implements ProfileImagePicker {
  ProfileImage? selected;
  ProfileImage? recovered;
  int picks = 0;
  @override
  Future<ProfileImage?> pick() async {
    picks++;
    return selected;
  }

  @override
  Future<ProfileImage?> recover() async => recovered;
}
