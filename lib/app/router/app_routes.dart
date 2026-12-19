abstract final class AppRoutes {
  static const splash = '/splash';
  static const onboarding = '/onboarding';
  static const login = '/login';
  static const register = '/register';
  static const forgotPassword = '/forgot-password';
  static const resetPassword = '/reset-password';
  static const home = '/home';
  static const map = '/map';
  static const community = '/community';
  static String publicProfile(String id) =>
      '$community/users/${Uri.encodeComponent(id)}';
  static String publicTrip(String userId, String tripId) =>
      '${publicProfile(userId)}/trips/${Uri.encodeComponent(tripId)}';
  static const statistics = '/statistics';
  static const profile = '/profile';
  static const newTrip = '/trips/new';
  static String tripDetails(String id) => '/trips/${Uri.encodeComponent(id)}';
  static String editTrip(String id) => '${tripDetails(id)}/edit';

  static const authentication = {
    onboarding,
    login,
    register,
    forgotPassword,
    resetPassword,
  };
}
