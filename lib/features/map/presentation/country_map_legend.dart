import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_colors.dart';
import '../../../shared/maps/country_boundaries.dart';

class CountryMapLegend extends StatelessWidget {
  const CountryMapLegend({super.key});

  static Color color(bool transit) => Color(
    int.parse(
      'FF${(transit ? CountryOverlayData.transit : CountryOverlayData.visited).substring(1)}',
      radix: 16,
    ),
  );

  @override
  Widget build(BuildContext context) => Wrap(
    key: const ValueKey('country-map-legend'),
    spacing: 16,
    runSpacing: 8,
    children: [
      for (final (label, color) in [
        ('Odwiedzony', CountryMapLegend.color(false)),
        ('Tranzytowy', CountryMapLegend.color(true)),
        ('Nieodwiedzony', const Color(0xFF353535)),
      ])
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(width: 12, height: 12, color: color),
            const SizedBox(width: 6),
            Flexible(child: Text(label, style: const TextStyle(fontSize: 12))),
          ],
        ),
    ],
  );
}

void showCountryMapHelp(BuildContext context) => showDialog<void>(
  context: context,
  builder: (context) => AlertDialog(
    backgroundColor: AppColors.navigation,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(25)),
    title: Row(
      children: [
        const Expanded(child: Text('LEGENDA', textAlign: TextAlign.center)),
        IconButton(
          key: const ValueKey('country-legend-close'),
          tooltip: 'Zamknij legendę',
          onPressed: () => Navigator.pop(context),
          icon: SvgPicture.asset(
            'assets/icons/country-legend-close.svg',
            width: 24,
            height: 24,
            excludeFromSemantics: true,
          ),
        ),
      ],
    ),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (asset, title, description) in [
            (
              'country-visited.svg',
              'Odwiedzony kraj',
              'Kraj oznaczony jako odwiedzony przez backend w zapisanych podróżach, także gdy był w nim przystanek.',
            ),
            (
              'country-unvisited.svg',
              'Nieodwiedzony kraj',
              'Brak odwiedzin lub tranzytu w podróżach wybranego roku.',
            ),
          ]) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SvgPicture.asset(
                  'assets/icons/$asset',
                  width: 46.6097,
                  height: 54.7315,
                  excludeFromSemantics: true,
                ),
                const SizedBox(width: 20),
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: '$title: ',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        TextSpan(text: description),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
          ],
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 46.6097,
                height: 20,
                color: CountryMapLegend.color(true),
              ),
              const SizedBox(width: 20),
              const Expanded(
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: 'Kraj tranzytowy: ',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      TextSpan(
                        text: 'Przejazd bez zapisanego przystanku według backendu. Sam przelot nad krajem nie oznacza odwiedzin.',
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          const Text(
            'Filtr roku uwzględnia zakres dat podróży. Dane bez dat są widoczne w „Wszystkie”. Granice Natural Earth są uproszczone do wyświetlania.',
          ),
        ],
      ),
    ),
  ),
);
