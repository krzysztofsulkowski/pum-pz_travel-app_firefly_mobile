import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_typography.dart';
import 'firefly_icon.dart';

class FireflyHeader extends StatelessWidget implements PreferredSizeWidget {
  const FireflyHeader({this.onProfile, this.showBack = false, super.key});

  final VoidCallback? onProfile;
  final bool showBack;

  @override
  Size get preferredSize => const Size.fromHeight(88);

  @override
  Widget build(BuildContext context) {
    return AppBar(
      automaticallyImplyLeading: showBack,
      toolbarHeight: 88,
      titleSpacing: showBack ? 0 : 28,
      title: const FittedBox(
        fit: BoxFit.scaleDown,
        child: Text('Firefly', style: AppTypography.brand),
      ),
      actions: [
        if (onProfile != null)
          Padding(
            padding: const EdgeInsets.only(right: 20),
            child: IconButton(
              key: const ValueKey('open-profile'),
              tooltip: 'Profil',
              onPressed: onProfile,
              icon: const FireflyIcon('profile', color: AppColors.text),
            ),
          ),
      ],
    );
  }
}
