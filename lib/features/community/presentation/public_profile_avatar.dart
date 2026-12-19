import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_colors.dart';
import '../data/community_repository.dart';

class PublicProfileAvatar extends StatelessWidget {
  const PublicProfileAvatar({
    required this.profile,
    required this.baseUri,
    super.key,
  });
  final PublicProfile profile;
  final Uri baseUri;
  @override
  Widget build(BuildContext context) {
    Uri? uri;
    try {
      final value = profile.avatarUrl;
      if (value != null && value.trim().isNotEmpty) {
        final candidate = baseUri.resolve(value);
        if (candidate.userInfo.isEmpty &&
            candidate.host.isNotEmpty &&
            (candidate.scheme == 'https' ||
                (candidate.scheme == 'http' &&
                    baseUri.scheme == 'http' &&
                    candidate.origin == baseUri.origin))) {
          uri = candidate;
        }
      }
    } on FormatException {
      uri = null;
    }
    Widget fallback() => const ColoredBox(
      color: AppColors.navigation,
      child: Icon(
        Icons.person_outline,
        size: 40,
        semanticLabel: 'Brak zdjęcia profilowego',
      ),
    );
    return ClipOval(
      child: SizedBox.square(
        dimension: 57,
        child: uri == null
            ? fallback()
            : Image.network(
                uri.toString(),
                headers: const {},
                fit: BoxFit.cover,
                semanticLabel: 'Zdjęcie użytkownika ${profile.name}',
                errorBuilder: (_, _, _) => fallback(),
              ),
      ),
    );
  }
}
