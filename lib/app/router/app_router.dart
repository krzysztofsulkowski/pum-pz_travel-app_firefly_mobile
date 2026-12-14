import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/session/session_controller.dart';
import '../../features/auth/presentation/auth_page.dart';
import '../../features/auth/data/auth_repository.dart';
import '../../features/auth/presentation/login_register_page.dart';
import '../../features/community/presentation/community_page.dart';
import '../../features/home/presentation/home_page.dart';
import '../../features/home/presentation/main_shell.dart';
import '../../features/map/presentation/map_page.dart';
import '../../features/profile/presentation/profile_page.dart';
import '../../features/statistics/presentation/statistics_page.dart';
import 'app_routes.dart';

GoRouter createAppRouter(SessionController session, AuthRepository auth) {
  return GoRouter(
    initialLocation: AppRoutes.login,
    refreshListenable: session,
    redirect: (context, state) {
      if (state.error != null) return null;
      final isAuthRoute = AppRoutes.authentication.contains(state.uri.path);
      if (!session.isSignedIn && !isAuthRoute) return AppRoutes.login;
      if (session.isSignedIn && isAuthRoute) return AppRoutes.home;
      return null;
    },
    errorBuilder: (context, state) => Scaffold(
      body: SafeArea(
        child: Center(
          child: TextButton(
            onPressed: () => context.go(
              session.isSignedIn ? AppRoutes.home : AppRoutes.login,
            ),
            child: const Text('Nie znaleziono ekranu. Wróć do aplikacji'),
          ),
        ),
      ),
    ),
    routes: [
      GoRoute(
        path: AppRoutes.login,
        builder: (context, state) => LoginRegisterPage(auth: auth),
      ),
      GoRoute(
        path: AppRoutes.register,
        builder: (context, state) =>
            LoginRegisterPage(auth: auth, register: true),
      ),
      GoRoute(
        path: AppRoutes.forgotPassword,
        builder: (context, state) => const AuthPage(),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            MainShell(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.home,
                builder: (context, state) => const HomePage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.map,
                builder: (context, state) => const MapPage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.community,
                builder: (context, state) => const CommunityPage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.statistics,
                builder: (context, state) => const StatisticsPage(),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: AppRoutes.profile,
        builder: (context, state) => const ProfilePage(),
      ),
    ],
  );
}
