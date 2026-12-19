import 'package:go_router/go_router.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router/app_routes.dart';
import '../../../shared/widgets/firefly_bottom_navigation.dart';
import '../../../shared/widgets/firefly_header.dart';

class MainShell extends StatelessWidget {
  const MainShell({required this.navigationShell, super.key});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context) {
    final home = navigationShell.currentIndex == 0;
    final decorated = home || navigationShell.currentIndex == 2;
    final map = navigationShell.currentIndex == 1;
    return PopScope(
      canPop: navigationShell.currentIndex == 0,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) navigationShell.goBranch(0);
      },
      child: Scaffold(
        extendBodyBehindAppBar: decorated,
        appBar: map
            ? null
            : FireflyHeader(
                transparent: decorated,
                onProfile: () => context.push(AppRoutes.profile),
              ),
        body: Stack(
          children: [
            if (decorated)
              Positioned(
                top: -35,
                left: 0,
                right: 0,
                child: ExcludeSemantics(
                  child: SvgPicture.asset(
                    'assets/auth/header_decoration.svg',
                    height: 167,
                    fit: BoxFit.cover,
                  ),
                ),
              ),
            SafeArea(
              top: false,
              bottom: false,
              child: Padding(
                padding: EdgeInsets.only(
                  top: decorated
                      ? 104 + MediaQuery.viewPaddingOf(context).top
                      : 0,
                ),
                child: navigationShell,
              ),
            ),
          ],
        ),
        bottomNavigationBar: FireflyBottomNavigation(
          currentIndex: navigationShell.currentIndex,
          onSelected: (index) => navigationShell.goBranch(index),
        ),
      ),
    );
  }
}
