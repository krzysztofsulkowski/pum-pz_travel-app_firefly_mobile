import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/session/session_controller.dart';
import '../../features/auth/presentation/password_reset_page.dart';
import '../../features/auth/data/auth_repository.dart';
import '../../features/auth/presentation/login_register_page.dart';
import '../../features/community/presentation/community_page.dart';
import '../../features/community/presentation/public_profile_page.dart';
import '../../features/community/data/community_repository.dart';
import '../../features/home/presentation/home_page.dart';
import '../../features/home/presentation/create_trip_page.dart';
import '../../features/home/data/trip_repository.dart';
import '../../features/home/presentation/edit_trip_page.dart';
import '../../features/home/presentation/trip_details_page.dart';
import '../../features/home/presentation/main_shell.dart';
import '../../features/map/presentation/map_page.dart';
import '../../features/map/data/global_map_request.dart';
import '../../features/profile/presentation/profile_page.dart';
import '../../features/profile/data/profile_repository.dart';
import '../../features/profile/data/profile_image_picker.dart';
import '../../features/statistics/presentation/statistics_page.dart';
import '../../features/onboarding/presentation/onboarding_page.dart';
import '../../features/onboarding/presentation/splash_page.dart';
import 'app_routes.dart';

GoRouter createAppRouter(
  SessionController session,
  AuthRepository auth, {
  ProfileRepository? profile,
  ProfileImagePicker? imagePicker,
  TripRepository? trips,
  CommunityRepository? community,
}) {
  final profiles =
      profile ?? ProfileRepository(dio: auth.dio, session: session);
  final tripRepository = trips ?? TripRepository(dio: auth.dio);
  final communityRepository =
      community ?? CommunityRepository(dio: auth.dio, session: session);
  String signedOutRoute() =>
      session.redirectToLogin ? AppRoutes.login : AppRoutes.onboarding;
  Uri? pendingPasswordReset;
  return GoRouter(
    initialLocation: AppRoutes.splash,
    refreshListenable: session,
    redirect: (context, state) {
      if (state.error != null) return null;
      if (!session.isInitialized || session.restorationError != null) {
        if (state.uri.path == AppRoutes.resetPassword) {
          pendingPasswordReset = state.uri;
        }
        return state.uri.path == AppRoutes.splash ? null : AppRoutes.splash;
      }
      if (state.uri.path == AppRoutes.splash) {
        final pending = pendingPasswordReset;
        pendingPasswordReset = null;
        if (pending != null) return pending.toString();
        return session.isSignedIn ? AppRoutes.home : signedOutRoute();
      }
      final isAuthRoute = AppRoutes.authentication.contains(state.uri.path);
      if (!session.isSignedIn && !isAuthRoute) return signedOutRoute();
      if (session.isSignedIn &&
          isAuthRoute &&
          state.uri.path != AppRoutes.resetPassword) {
        return AppRoutes.home;
      }
      return null;
    },
    errorBuilder: (context, state) => Scaffold(
      body: SafeArea(
        child: Center(
          child: TextButton(
            onPressed: () => context.go(
              session.isSignedIn ? AppRoutes.home : AppRoutes.onboarding,
            ),
            child: const Text('Nie znaleziono ekranu. Wróć do aplikacji'),
          ),
        ),
      ),
    ),
    routes: [
      GoRoute(
        path: AppRoutes.splash,
        builder: (context, state) => ListenableBuilder(
          listenable: session,
          builder: (context, child) => SplashPage(session: session),
        ),
      ),
      GoRoute(
        path: AppRoutes.onboarding,
        builder: (context, state) => const OnboardingPage(),
      ),
      GoRoute(
        path: AppRoutes.login,
        builder: (context, state) => ListenableBuilder(
          listenable: session,
          builder: (context, child) =>
              LoginRegisterPage(auth: auth, notice: session.signOutNotice),
        ),
      ),
      GoRoute(
        path: AppRoutes.register,
        builder: (context, state) =>
            LoginRegisterPage(auth: auth, register: true),
      ),
      GoRoute(
        path: AppRoutes.forgotPassword,
        builder: (context, state) => PasswordResetPage(auth: auth),
      ),
      GoRoute(
        path: AppRoutes.resetPassword,
        builder: (context, state) => PasswordResetPage(
          key: ValueKey(state.uri),
          auth: auth,
          reset: true,
          initialEmail: state.uri.queryParameters['email'] ?? '',
          initialToken: state.uri.queryParameters['token'] ?? '',
        ),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            MainShell(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.home,
                builder: (context, state) =>
                    HomePage(repository: tripRepository),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.map,
                builder: (context, state) => MapPage(
                  repository: tripRepository,
                  session: session,
                  request: state.extra is GlobalMapRequest
                      ? state.extra as GlobalMapRequest
                      : null,
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.community,
                builder: (context, state) =>
                    CommunityPage(repository: communityRepository),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.statistics,
                builder: (context, state) => StatisticsPage(
                  repository: tripRepository,
                  session: session,
                ),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: '/community/users/:userId/trips/:tripId',
        builder: (context, state) => TripDetailsPage(
          tripId: state.pathParameters['tripId']!,
          repository: tripRepository,
          community: communityRepository,
          publicUserId: state.pathParameters['userId']!,
        ),
      ),
      GoRoute(
        path: '/community/users/:userId',
        builder: (context, state) => PublicProfilePage(
          userId: state.pathParameters['userId']!,
          repository: communityRepository,
        ),
      ),
      GoRoute(
        path: AppRoutes.profile,
        builder: (context, state) => ProfilePage(
          repository: profiles,
          auth: auth,
          imagePicker: imagePicker,
        ),
      ),
      GoRoute(
        path: AppRoutes.newTrip,
        builder: (context, state) => CreateTripPage(repository: tripRepository),
      ),
      GoRoute(
        path: '/trips/:tripId/edit',
        builder: (context, state) => EditTripPage(
          tripId: state.pathParameters['tripId']!,
          repository: tripRepository,
        ),
      ),
      GoRoute(
        path: '/trips/:tripId',
        builder: (context, state) => TripDetailsPage(
          tripId: state.pathParameters['tripId']!,
          repository: tripRepository,
        ),
      ),
    ],
  );
}
