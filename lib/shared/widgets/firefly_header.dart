import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_typography.dart';
import 'firefly_icon.dart';

class FireflyHeader extends StatelessWidget implements PreferredSizeWidget {
  const FireflyHeader({
    this.onProfile,
    this.showBack = false,
    this.alignBrandRight = false,
    this.transparent = false,
    this.onBack,
    super.key,
  });

  final VoidCallback? onProfile;
  final bool showBack;
  final bool alignBrandRight;
  final bool transparent;
  final VoidCallback? onBack;

  @override
  Size get preferredSize => Size.fromHeight(transparent ? 104 : 88);

  @override
  Widget build(BuildContext context) {
    return AppBar(
      backgroundColor: transparent ? Colors.transparent : null,
      leading: onBack == null ? null : BackButton(onPressed: onBack),
      automaticallyImplyLeading: showBack,
      toolbarHeight: transparent ? 104 : 88,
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
            padding: EdgeInsets.only(
              right: transparent ? 14 : 20,
              top: transparent ? 12 : 0,
            ),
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
