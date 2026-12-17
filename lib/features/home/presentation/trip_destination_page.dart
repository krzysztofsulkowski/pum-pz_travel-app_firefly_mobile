import 'package:material_ui/material_ui.dart';

import '../../../shared/widgets/firefly_header.dart';

class TripDestinationPage extends StatelessWidget {
  const TripDestinationPage({required this.title, this.tripId, super.key});
  final String title;
  final String? tripId;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: const FireflyHeader(showBack: true),
    body: SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                title,
                key: const ValueKey('trip-destination-title'),
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 16),
              const Text(
                'Ten ekran jest jeszcze przygotowywany.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              TextButton(
                onPressed: () => Navigator.maybePop(context),
                child: const Text('Wróć do podróży'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
