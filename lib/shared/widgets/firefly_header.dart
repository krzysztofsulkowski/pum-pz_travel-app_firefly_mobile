import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_typography.dart';
import 'firefly_icon.dart';

class FireflyHeader extends StatelessWidget implements PreferredSizeWidget {
  const FireflyHeader({
    this.onProfile,
    this.showBack = false,
    this.alignBrandRight = false,
    super.key,
  });

  final VoidCallback? onProfile;
  final bool showBack;
  final bool alignBrandRight;

  @override
  Size get preferredSize => const Size.fromHeight(88);

  @override
  Widget build(BuildContext context) {
    return AppBar(
      automaticallyImplyLeading: showBack,
      toolbarHeight: 88,
      titleSpacing: showBack ? 0 : 28,
      title: Padding(
        padding: EdgeInsets.only(right: alignBrandRight ? 28 : 0),
        child: Align(
          alignment: alignBrandRight
              ? Alignment.centerRight
              : Alignment.centerLeft,
          child: const FittedBox(
            fit: BoxFit.scaleDown,
            child: Text('Firefly', style: AppTypography.brand),
          ),
        ),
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
