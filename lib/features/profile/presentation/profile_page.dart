import 'package:material_ui/material_ui.dart';

import '../../../shared/widgets/feature_placeholder.dart';
import '../../../shared/widgets/firefly_header.dart';

class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      appBar: FireflyHeader(showBack: true),
      body: SafeArea(
        top: false,
        child: FeaturePlaceholder(title: 'Twój profil'),
      ),
    );
  }
}
