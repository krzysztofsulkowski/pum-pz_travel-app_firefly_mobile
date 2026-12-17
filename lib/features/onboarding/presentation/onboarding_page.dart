import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router/app_routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_typography.dart';
import 'onboarding_map.dart';

class OnboardingPage extends StatefulWidget {
  const OnboardingPage({super.key});

  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends State<OnboardingPage> {
  final _pages = PageController();
  int _index = 0;

  static const _slides = [
    (
      'Jedna podróż,\njeden świetlik',
      'Dodaj wyjazd z nazwą i datą, a w twoim słoiku pojawi się nowy świetlik. Z czasem zbierzesz całą swoją historię podróży.',
    ),
    (
      'Zapisz trasę punkt\npo punkcie',
      'Dodawaj miejsca w kolejności, w jakiej je odwiedzasz, i wybierz środek transportu dla każdego odcinka.',
    ),
    (
      'Zobacz, jak daleko\ndotarłeś',
      'Twoja historia podróży na jednej mapie. Kraje, trasy i kilometry w jednym miejscu.',
    ),
  ];

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _goTo(int page) => _pages.animateToPage(
    page,
    duration: MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 250),
    curve: Curves.easeInOut,
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      top: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: PageView.builder(
            key: const ValueKey('onboarding-pages'),
            controller: _pages,
            itemCount: _slides.length,
            onPageChanged: (index) => setState(() => _index = index),
            itemBuilder: (context, index) => LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight),
                  child: Column(
                    children: [
                      SizedBox(
                        height:
                            167 +
                            (MediaQuery.textScalerOf(context).scale(36) - 36) +
                            (MediaQuery.textScalerOf(context).scale(20) - 20),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            ExcludeSemantics(
                              child: Image.asset(
                                'assets/onboarding/header.png',
                                fit: BoxFit.cover,
                              ),
                            ),
                            const Positioned(
                              left: 20,
                              right: 20,
                              top: 76,
                              child: Column(
                                children: [
                                  Text('Firefly', style: AppTypography.brand),
                                  Text(
                                    'dziennik podróży',
                                    style: TextStyle(
                                      color: AppColors.accent,
                                      fontSize: 20,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      ExcludeSemantics(
                        child: SizedBox(
                          width: double.infinity,
                          height: 243,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: SizedBox(
                              width: 393,
                              height: 243,
                              child: Stack(
                                clipBehavior: Clip.none,
                                children: [
                                  if (index == 0)
                                    Positioned(
                                      left: 100.6,
                                      top: -64.3,
                                      width: 198.3,
                                      height: 307.3,
                                      child: Image.asset(
                                        'assets/onboarding/jar.png',
                                        fit: BoxFit.fill,
                                      ),
                                    ),
                                  if (index == 1)
                                    Positioned(
                                      left: 0,
                                      top: -105,
                                      width: 393,
                                      height: 411,
                                      child: Image.asset(
                                        'assets/onboarding/route.png',
                                      ),
                                    ),
                                  if (index == 2)
                                    const Positioned(
                                      left: 109,
                                      top: 35,
                                      child: OnboardingMap(),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 24),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 28),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(minHeight: 58),
                          child: Semantics(
                            header: true,
                            child: Text(
                              _slides[index].$1,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 24,
                                height: 1.2,
                                color: AppColors.accent,
                              ),
                            ),
                          ),
                        ),
                      ),
                      Container(
                        width: 260,
                        constraints: const BoxConstraints(minHeight: 97),
                        alignment: Alignment.center,
                        child: Text(
                          _slides[index].$2,
                          textAlign: TextAlign.center,
                          style: const TextStyle(height: 1.2),
                        ),
                      ),
                      const SizedBox(height: 40),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          for (var dot = 0; dot < _slides.length; dot++)
                            Semantics(
                              label: 'Slajd ${dot + 1} z ${_slides.length}',
                              selected: _index == dot,
                              child: SizedBox(
                                width: 48,
                                height: 48,
                                child: IconButton(
                                  onPressed: () => _goTo(dot),
                                  icon: Container(
                                    width: 13,
                                    height: 13,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      border: Border.all(color: AppColors.text),
                                      color: dot <= _index
                                          ? AppColors.text
                                          : Colors.transparent,
                                      boxShadow: dot <= _index
                                          ? const [
                                              BoxShadow(
                                                color: AppColors.accent,
                                                blurRadius: 24,
                                                spreadRadius: 6,
                                              ),
                                            ]
                                          : null,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 48),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 60),
                        child: index == 2
                            ? SizedBox(
                                width: 178,
                                child: FilledButton(
                                  onPressed: () =>
                                      context.push(AppRoutes.login),
                                  child: const Text('ROZPOCZNIJ'),
                                ),
                              )
                            : Wrap(
                                alignment: WrapAlignment.spaceBetween,
                                spacing: 40,
                                children: [
                                  TextButton(
                                    onPressed: () =>
                                        context.push(AppRoutes.login),
                                    style: TextButton.styleFrom(
                                      foregroundColor: AppColors.text,
                                    ),
                                    child: const Text('POMIŃ'),
                                  ),
                                  FilledButton(
                                    onPressed: () => _goTo(index + 1),
                                    child: const Text('DALEJ'),
                                  ),
                                ],
                              ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        alignment: WrapAlignment.center,
                        children: [
                          TextButton(
                            key: index == _index
                                ? const ValueKey('onboarding-login')
                                : null,
                            onPressed: () => context.push(AppRoutes.login),
                            child: const Text('Zaloguj się'),
                          ),
                          TextButton(
                            key: index == _index
                                ? const ValueKey('onboarding-register')
                                : null,
                            onPressed: () => context.push(AppRoutes.register),
                            child: const Text('Zarejestruj się'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
