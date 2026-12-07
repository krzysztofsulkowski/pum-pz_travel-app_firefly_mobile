import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router/app_routes.dart';
import '../../../shared/widgets/firefly_bottom_navigation.dart';
import '../../../shared/widgets/firefly_header.dart';

class MainShell extends StatelessWidget {
  const MainShell({required this.navigationShell, super.key});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: navigationShell.currentIndex == 0,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) navigationShell.goBranch(0);
      },
      child: Scaffold(
        appBar: FireflyHeader(onProfile: () => context.push(AppRoutes.profile)),
        body: SafeArea(top: false, bottom: false, child: navigationShell),
        bottomNavigationBar: FireflyBottomNavigation(
          currentIndex: navigationShell.currentIndex,
          onSelected: (index) => navigationShell.goBranch(index),
        ),
      ),
    );
  }
}
