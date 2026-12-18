import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router/app_routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/session/session_controller.dart';
import '../../home/data/trip_repository.dart';
import '../../map/data/global_map_request.dart';
import '../data/travel_statistics.dart';
import 'statistics_controller.dart';

String statisticsNumber(num value, {bool distance = false}) {
  final text = distance
      ? value.toStringAsFixed(1).replaceFirst(RegExp(r'\.0$'), '')
      : value.toString();
  final parts = text.split('.');
  final whole = parts[0].replaceAllMapped(
    RegExp(r'(\d)(?=(\d{3})+$)'),
    (m) => '${m[1]} ',
  );
  return distance
      ? '${[whole, if (parts.length > 1) parts[1]].join(',')} km'
      : whole;
}

class StatisticsPage extends StatefulWidget {
  const StatisticsPage({
    required this.repository,
    required this.session,
    super.key,
  });
  final TripRepository repository;
  final SessionController session;
  @override
  State<StatisticsPage> createState() => _StatisticsPageState();
}

class _StatisticsPageState extends State<StatisticsPage> {
  late StatisticsController _controller;
  void _bind() =>
      _controller = StatisticsController(widget.repository, widget.session)
        ..addListener(_changed);
  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    _bind();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _controller.setActive(TickerMode.valuesOf(context).enabled);
  }

  @override
  void didUpdateWidget(covariant StatisticsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.repository != oldWidget.repository ||
        widget.session != oldWidget.session) {
      _controller.dispose();
      _bind();
      _controller.setActive(TickerMode.valuesOf(context).enabled);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _openMap(bool countries) => context.go(
    AppRoutes.map,
    extra: GlobalMapRequest(
      countries: countries,
      year: _controller.selectedYear,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final c = _controller;
    final data = c.data;
    final years = <int>{...c.years, ?c.selectedYear}.toList()
      ..sort((a, b) => b.compareTo(a));
    return RefreshIndicator(
      onRefresh: c.refresh,
      child: SingleChildScrollView(
        key: const ValueKey('statistics-page'),
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(40, 64, 40, 40),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Twoje statystyki',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppColors.accent,
                fontSize: 15,
                fontWeight: FontWeight.w700,
                letterSpacing: 3.6,
              ),
            ),
            const SizedBox(height: 18),
            const Text(
              'Podsumowanie wszystkich Twoich podróży w jednym miejscu.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w300),
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(
                  child: DropdownButton<int>(
                    key: const ValueKey('statistics-year'),
                    value: c.selectedYear ?? 0,
                    isExpanded: true,
                    underline: const SizedBox(),
                    items: [
                      const DropdownMenuItem(
                        value: 0,
                        child: Text('Cała historia'),
                      ),
                      for (final year in years)
                        DropdownMenuItem(
                          value: year,
                          child: Text('Wybrany rok: $year'),
                        ),
                    ],
                    onChanged: (value) =>
                        c.selectYear(value == 0 ? null : value),
                  ),
                ),
                IconButton(
                  key: const ValueKey('statistics-refresh'),
                  tooltip: 'Odśwież statystyki',
                  onPressed: c.loading ? null : c.refresh,
                  icon: const Icon(Icons.refresh, color: AppColors.accent),
                ),
              ],
            ),
            if (c.loading)
              const LinearProgressIndicator(
                key: ValueKey('statistics-loading'),
                semanticsLabel: 'Pobieranie statystyk',
              ),
            if (c.error != null) ...[
              Text(
                c.error!,
                key: const ValueKey('statistics-error'),
                textAlign: TextAlign.center,
              ),
              if (data != null)
                const Text(
                  'Widoczne są ostatnio pobrane dane dla tego zakresu.',
                  textAlign: TextAlign.center,
                ),
              TextButton(
                key: const ValueKey('statistics-retry'),
                onPressed: c.loading ? null : c.refresh,
                child: const Text('Spróbuj ponownie'),
              ),
            ],
            if (c.yearsError != null) ...[
              Text(
                'Nie udało się pobrać dostępnych lat. ${c.yearsError!}',
                key: const ValueKey('statistics-years-error'),
                textAlign: TextAlign.center,
              ),
              TextButton(
                onPressed: c.loading ? null : c.refresh,
                child: const Text('Odśwież dostępne lata'),
              ),
            ],
            if (data != null) ...[
              if (data.tripCount == 0)
                Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: Text(
                    c.selectedYear == null
                        ? 'Nie masz jeszcze zapisanych podróży.'
                        : 'Brak podróży w wybranym roku.',
                    key: const ValueKey('statistics-empty'),
                    textAlign: TextAlign.center,
                  ),
                ),
              const SizedBox(height: 40),
              _MetricTile(
                label: 'liczba odbytych podróży',
                value: statisticsNumber(data.tripCount),
                metric: 'trips',
                decoration: 'assets/statistics/firefly.png',
                decorationWidth: 83.7285,
                decorationHeight: 70.2086,
                action: () => _openMap(false),
              ),
              const SizedBox(height: 46),
              _MetricTile(
                label: 'liczba odwiedzonych krajów',
                value: statisticsNumber(data.visitedCountryCount),
                metric: 'countries',
                decoration: 'assets/icons/country-visited.svg',
                decorationWidth: 46.6097,
                decorationHeight: 54.7315,
                action: () => _openMap(true),
              ),
              const SizedBox(height: 43),
              _MetricTile(
                label: 'liczba przebytych kilometrów',
                value: statisticsNumber(
                  data.totalDistanceKilometers,
                  distance: true,
                ),
                metric: 'distance',
                distance: true,
              ),
              const SizedBox(height: 43),
              _TransportPanel(data),
              const SizedBox(height: 46),
              _MetricTile(
                label: 'liczba odwiedzonych miejsc',
                value: statisticsNumber(data.placeCount),
                metric: 'places',
                decoration: 'assets/statistics/place.png',
                decorationWidth: 189.626,
                decorationHeight: 189.626,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({
    required this.label,
    required this.value,
    required this.metric,
    this.distance = false,
    this.decoration,
    this.decorationWidth = 0,
    this.decorationHeight = 0,
    this.action,
  });
  final String label, value, metric;
  final String? decoration;
  final double decorationWidth, decorationHeight;
  final VoidCallback? action;
  final bool distance;
  @override
  Widget build(BuildContext context) => Stack(
    clipBehavior: Clip.none,
    children: [
      Container(
        width: double.infinity,
        constraints: BoxConstraints(minHeight: action == null ? 156 : 206),
        padding: const EdgeInsets.fromLTRB(16, 34, 16, 20),
        decoration: BoxDecoration(
          color: const Color(0xFF2D2D2D),
          border: Border.all(color: const Color(0xFF4A4A4A)),
        ),
        child: Column(
          children: [
            Text(
              label,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                letterSpacing: 2.2,
                color: AppColors.accent,
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  value,
                  key: ValueKey('statistics-$metric'),
                  style: TextStyle(
                    fontSize: distance ? 48 : 70,
                    height: 1.1,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
            if (action != null) ...[
              const SizedBox(height: 8),
              TextButton(
                key: ValueKey('statistics-open-$metric'),
                onPressed: action,
                style: TextButton.styleFrom(
                  backgroundColor: AppColors.accent,
                  foregroundColor: AppColors.background,
                  minimumSize: const Size(135, 44),
                  shape: const StadiumBorder(),
                ),
                child: const Text(
                  'ZOBACZ LISTĘ',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ],
        ),
      ),
      if (decoration != null)
        Positioned(
          top: -decorationHeight / 2,
          left: 0,
          right: 0,
          child: IgnorePointer(
            child: Center(
              child: decoration!.endsWith('.png')
                  ? Image.asset(
                      decoration!,
                      width: decorationWidth,
                      height: decorationHeight,
                      excludeFromSemantics: true,
                    )
                  : SvgPicture.asset(
                      decoration!,
                      width: decorationWidth,
                      height: decorationHeight,
                      excludeFromSemantics: true,
                    ),
            ),
          ),
        ),
    ],
  );
}

class _TransportPanel extends StatelessWidget {
  const _TransportPanel(this.data);
  final TravelStatistics data;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(16, 30, 16, 24),
    decoration: BoxDecoration(
      color: const Color(0xFF2D2D2D),
      border: Border.all(color: const Color(0xFF4A4A4A)),
    ),
    child: Column(
      children: [
        const Text(
          'dystans pokonany',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: AppColors.accent,
            fontSize: 13,
            fontWeight: FontWeight.w800,
            letterSpacing: 2.2,
          ),
        ),
        const SizedBox(height: 24),
        LayoutBuilder(
          builder: (context, constraints) {
            final columns =
                constraints.maxWidth >= 250 &&
                    MediaQuery.textScalerOf(context).scale(15) < 24
                ? 2
                : 1;
            final width = constraints.maxWidth / columns;
            return Wrap(
              spacing: 0,
              runSpacing: 24,
              children: [
                for (final (code, label) in [
                  ('plane', 'samolotem'),
                  ('car', 'samochodem'),
                  ('train', 'pociągiem'),
                  ('other', 'innym środkiem transportu'),
                ])
                  SizedBox(
                    width: width,
                    child: Column(
                      children: [
                        Row(
                          children: [
                            SvgPicture.asset(
                              'assets/statistics/$code.svg',
                              width: 24,
                              height: code == 'train' ? 32.4348 : 24,
                              excludeFromSemantics: true,
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                label,
                                style: const TextStyle(
                                  fontSize: 15,
                                  color: Color(0xFF787878),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            statisticsNumber(
                              data.distanceByTransport[code]!,
                              distance: true,
                            ),
                            key: ValueKey('statistics-transport-$code'),
                            style: const TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    ),
  );
}
