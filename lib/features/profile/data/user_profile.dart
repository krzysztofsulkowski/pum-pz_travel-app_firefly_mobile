class UserProfile {
  const UserProfile({
    required this.username,
    required this.email,
    required this.isPublic,
    required this.hasPassword,
    this.avatarUrl,
  });

  factory UserProfile.fromJson(dynamic value) {
    if (value is! Map<String, dynamic> ||
        value['userName'] is! String ||
        value['email'] is! String ||
        value['isPublic'] is! bool ||
        value['hasPassword'] is! bool ||
        (value['avatarUrl'] != null && value['avatarUrl'] is! String)) {
      throw const FormatException('Invalid profile response.');
    }
    return UserProfile(
      username: value['userName'],
      email: value['email'],
      avatarUrl: value['avatarUrl'],
      isPublic: value['isPublic'],
      hasPassword: value['hasPassword'],
    );
  }

  final String username;
  final String email;
  final String? avatarUrl;
  final bool isPublic;
  final bool hasPassword;

  UserProfile withVisibility(bool value) => UserProfile(
    username: username,
    email: email,
    avatarUrl: avatarUrl,
    isPublic: value,
    hasPassword: hasPassword,
  );

  UserProfile updated(dynamic data) {
    if (data is! Map<String, dynamic> ||
        data['username'] is! String ||
        data['isPublic'] is! bool ||
        (data['avatarUrl'] != null && data['avatarUrl'] is! String)) {
      throw const FormatException('Invalid profile update response.');
    }
    return UserProfile(
      username: data['username'],
      email: email,
      avatarUrl: data['avatarUrl'],
      isPublic: data['isPublic'],
      hasPassword: hasPassword,
    );
  }
}
