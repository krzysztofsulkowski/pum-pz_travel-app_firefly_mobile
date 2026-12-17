import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/session/session_controller.dart';

class SplashPage extends StatelessWidget {
  const SplashPage({required this.session, super.key});

  final SessionController session;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Stack(
      fit: StackFit.expand,
      children: [
        ExcludeSemantics(
          child: FittedBox(
            fit: BoxFit.cover,
            child: Image.asset(
              'assets/onboarding/splash_lights.png',
              width: 460,
              height: 906,
            ),
          ),
        ),
        SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) => SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 28),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const SizedBox(height: 80),
                      SizedBox(
                        height: 130,
                        child: OverflowBox(
                          maxWidth: 361,
                          maxHeight: 327,
                          child: ExcludeSemantics(
                            child: Image.asset(
                              'assets/onboarding/logo.png',
                              width: 360.482,
                              height: 326.786,
                            ),
                          ),
                        ),
                      ),
                      const Text('Firefly', style: AppTypography.brand),
                      const Text(
                        'dziennik podróży',
                        style: TextStyle(color: AppColors.accent, fontSize: 20),
                      ),
                      const SizedBox(height: 72),
                      if (session.restorationError case final error?) ...[
                        Text(error, textAlign: TextAlign.center),
                        const SizedBox(height: 16),
                        FilledButton(
                          onPressed: session.retryRestore,
                          child: const Text('Spróbuj ponownie'),
                        ),
                        TextButton(
                          onPressed: session.continueWithoutSession,
                          child: const Text('Przejdź dalej'),
                        ),
                      ] else
                        Semantics(
                          liveRegion: true,
                          child: const Text('ładowanie...'),
                        ),
                      const SizedBox(height: 28),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}
