import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router/app_routes.dart';
import '../../../shared/widgets/firefly_header.dart';

enum AuthPageType { login, register, forgotPassword }

class AuthPage extends StatelessWidget {
  const AuthPage({required this.type, super.key});

  final AuthPageType type;

  @override
  Widget build(BuildContext context) {
    final title = switch (type) {
      AuthPageType.login => 'Logowanie',
      AuthPageType.register => 'Rejestracja',
      AuthPageType.forgotPassword => 'Przypomnij hasło',
    };
    return Scaffold(
      appBar: const FireflyHeader(),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(title, style: Theme.of(context).textTheme.headlineSmall),
                const SizedBox(height: 32),
                if (type == AuthPageType.login) ...[
                  TextButton(
                    onPressed: () => context.push(AppRoutes.register),
                    child: const Text('Utwórz konto'),
                  ),
                  TextButton(
                    onPressed: () => context.push(AppRoutes.forgotPassword),
                    child: const Text('Nie pamiętam hasła'),
                  ),
                ] else
                  TextButton(
                    onPressed: () => context.go(AppRoutes.login),
                    child: const Text('Wróć do logowania'),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
