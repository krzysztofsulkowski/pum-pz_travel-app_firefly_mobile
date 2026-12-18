import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

class RoutingAttribution extends StatelessWidget {
  const RoutingAttribution({super.key});

  Future<void> _open(BuildContext context, String url) async {
    bool opened;
    try {
      opened = await launchUrl(
        Uri.parse(url),
        mode: LaunchMode.externalApplication,
      );
    } on PlatformException {
      opened = false;
    } on MissingPluginException {
      opened = false;
    }
    if (opened) return;
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Otwórz w przeglądarce: $url')));
    }
  }

  @override
  Widget build(BuildContext context) => Wrap(
    alignment: WrapAlignment.center,
    children: [
      for (final entry in const {
        'Powered by Geoapify': 'https://www.geoapify.com/',
        '© OpenStreetMap contributors':
            'https://www.openstreetmap.org/copyright',
        'Made with Natural Earth': 'https://www.naturalearthdata.com/',
      }.entries)
        TextButton(
          onPressed: () => _open(context, entry.value),
          child: Text(
            entry.key,
            style: const TextStyle(
              fontSize: 11,
              decoration: TextDecoration.underline,
            ),
          ),
        ),
    ],
  );
}
