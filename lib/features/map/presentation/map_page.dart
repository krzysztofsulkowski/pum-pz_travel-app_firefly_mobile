import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router/app_routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/session/session_controller.dart';
import '../../../shared/maps/route_map.dart';
import '../../../shared/maps/routing_attribution.dart';
import '../../../shared/maps/country_boundaries.dart';
import '../../home/data/trip_details.dart';
import '../data/global_map_data.dart';
import '../data/global_map_request.dart';
import '../../home/data/trip_repository.dart';
import '../../home/presentation/trip_summary_card.dart';
import 'global_map_controller.dart';
import 'country_map_legend.dart';

class MapPage extends StatefulWidget {
  const MapPage({
    required this.repository,
    required this.session,
    this.surfaceBuilder,
    this.loadBoundaries = CountryBoundaries.load,
    this.request,
    super.key,
  });
  final TripRepository repository;
  final SessionController session;
  final RouteMapSurfaceBuilder? surfaceBuilder;
  final CountryBoundariesLoader loadBoundaries;
  final GlobalMapRequest? request;
  @override
  State<MapPage> createState() => _MapPageState();
}

class _MapPageState extends State<MapPage> {
  late GlobalMapController _controller;
  double _extent = 0.55;
  bool _countries = false, _loadingBoundaries = false;
  CountryBoundaries? _boundaries;
  String? _boundaryError;
  int _boundaryGeneration = 0;
  GlobalMapSelection? _overlaySelection;
  CountryOverlayData? _overlay;
  GlobalMapRequest? _pendingRequest;

  void _applyRequest() {
    final request = _pendingRequest;
    if (request == null || !_controller.hasCurrentData) return;
    _pendingRequest = null;
    final year = _controller.years.contains(request.year) ? request.year : null;
    _controller.selectYear(year);
  }

  CountryOverlayData? get _countryOverlay {
    if (_boundaries == null) return null;
    final selection = _controller.selection;
    if (!identical(_overlaySelection, selection)) {
      _overlaySelection = selection;
      _overlay = _boundaries!.select({
        for (final country in selection.countries)
          country.code: country.isTransitOnly,
      });
    }
    return _overlay;
  }

  Future<void> _loadBoundaries() async {
    if (_loadingBoundaries || _boundaries != null) return;
    final generation = ++_boundaryGeneration;
    setState(() {
      _loadingBoundaries = true;
      _boundaryError = null;
    });
    try {
      final boundaries = await widget.loadBoundaries();
      if (!mounted || generation != _boundaryGeneration) return;
      setState(() {
        _boundaries = boundaries;
        _overlaySelection = null;
      });
    } catch (_) {
      if (mounted && generation == _boundaryGeneration) {
        setState(
          () => _boundaryError =
              'Nie udało się odczytać lokalnych granic państw.',
        );
      }
    } finally {
      if (mounted && generation == _boundaryGeneration) {
        setState(() => _loadingBoundaries = false);
      }
    }
  }

  void _selectLayer(bool countries) {
    if (_countries == countries) return;
    setState(() => _countries = countries);
    if (countries) _loadBoundaries();
  }

  @override
  void initState() {
    super.initState();
    _bind();
    _pendingRequest = widget.request;
    _countries = widget.request?.countries ?? false;
    if (_countries) _loadBoundaries();
  }

  void _bind() {
    _controller = GlobalMapController(widget.repository, widget.session)
      ..addListener(_changed);
  }

  void _changed() {
    _applyRequest();
    if (mounted) setState(() {});
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _controller.setActive(TickerMode.valuesOf(context).enabled);
  }

  @override
  void didUpdateWidget(covariant MapPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.loadBoundaries != widget.loadBoundaries) {
      _boundaryGeneration++;
      _loadingBoundaries = false;
      _boundaries = null;
      _overlaySelection = null;
      _overlay = null;
      if (_countries) _loadBoundaries();
    }
    if (widget.repository != oldWidget.repository ||
        widget.session != oldWidget.session) {
      _controller.dispose();
      _bind();
      _controller.setActive(TickerMode.valuesOf(context).enabled);
    }
    if (widget.request != oldWidget.request && widget.request != null) {
      _pendingRequest = widget.request;
      _countries = widget.request!.countries;
      _applyRequest();
      if (_countries) _loadBoundaries();
    }
  }

  @override
  void dispose() {
    _boundaryGeneration++;
    _controller.dispose();
    super.dispose();
  }

  void _help() {
    if (_countries) {
      showCountryMapHelp(context);
    } else {
      _tripHelp();
    }
  }

  void _tripHelp() => showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Mapa podróży'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Mapa pokazuje zapisane trasy i punkty wszystkich podróży. Kolory rozróżniają transport. Przesuwaj mapę palcem, użyj gestu przybliżania lub przycisków +/−. Wysuń panel, aby wybrać rok lub podróż. Filtr uwzględnia podróże przecinające wybrany rok; rekordy bez dat są widoczne w „Wszystkie”. Odświeżanie podróży pobiera zmiany z serwera, a przeładowanie mapy ponawia pobieranie podkładu.',
            ),
            const SizedBox(height: 12),
            RouteMapLegend(data: _controller.selection.map),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('ROZUMIEM'),
        ),
      ],
    ),
  );

  void _credits() => showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Źródła mapy i trasy'),
      content: const SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [MapAttribution(), RoutingAttribution()],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('ZAMKNIJ'),
        ),
      ],
    ),
  );

  Widget _layers() => Material(
    color: const Color(0xFF2D2D2D),
    borderRadius: BorderRadius.circular(74),
    child: Padding(
      padding: const EdgeInsets.all(4),
      child: Row(
        children: [
          for (final countries in [false, true])
            Expanded(
              child: Semantics(
                selected: _countries == countries,
                child: InkWell(
                  key: ValueKey(
                    countries ? 'map-layer-countries' : 'map-layer-trips',
                  ),
                  borderRadius: BorderRadius.circular(74),
                  onTap: () => _selectLayer(countries),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 44),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: _countries == countries ? AppColors.accent : null,
                      borderRadius: BorderRadius.circular(74),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        SizedBox(
                          width: 16,
                          height: 16,
                          child: Transform.flip(
                            flipX: countries,
                            child: SvgPicture.asset(
                              countries
                                  ? (_countries
                                        ? 'assets/icons/map-layer-countries-active.svg'
                                        : 'assets/icons/map-layer-countries.svg')
                                  : (_countries
                                        ? 'assets/icons/map-layer-trips-inactive.svg'
                                        : 'assets/icons/map-layer-trips.svg'),
                              excludeFromSemantics: true,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            countries ? 'odwiedzone kraje' : 'podróże',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: _countries == countries
                                  ? const Color(0xFF353535)
                                  : AppColors.inactive,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    ),
  );

  String _countryYears(TripCountryDetails country) {
    final years = <int>{};
    var undated = false;
    for (final trip in _controller.selection.trips) {
      if (!trip.countries.any((c) => c.code.toUpperCase() == country.code)) {
        continue;
      }
      final start = trip.startDate ?? trip.endDate;
      final end = trip.endDate ?? trip.startDate;
      if (start == null || end == null) {
        undated = true;
      } else {
        for (var year = start.year; year <= end.year; year++) {
          if (_controller.selectedYear == null ||
              year == _controller.selectedYear) {
            years.add(year);
          }
        }
      }
    }
    return [
      ...(years.toList()..sort((a, b) => b.compareTo(a))).map((y) => '$y'),
      if (undated) 'brak dat',
    ].join(', ');
  }

  Widget _countryRow(TripCountryDetails country) => Container(
    key: ValueKey('global-country-${country.code}'),
    margin: const EdgeInsets.symmetric(horizontal: 40, vertical: 5),
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    decoration: BoxDecoration(
      color: const Color(0xFF2D2D2D),
      border: Border(
        left: BorderSide(
          color: CountryMapLegend.color(country.isTransitOnly),
          width: 2,
        ),
      ),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 3,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                country.name ?? country.code,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              if (country.isTransitOnly)
                const Text('Tranzyt', style: TextStyle(fontSize: 12)),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: RotatedBox(
            quarterTurns: 1,
            child: SvgPicture.asset(
              'assets/icons/country-row-divider.svg',
              width: 16,
              height: 1,
              excludeFromSemantics: true,
            ),
          ),
        ),
        Flexible(
          flex: 2,
          child: Text(_countryYears(country), textAlign: TextAlign.end),
        ),
      ],
    ),
  );

  Widget _panel(ScrollController scroll) {
    final c = _controller;
    final selection = c.selection;
    return Material(
      color: AppColors.background,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(34)),
      clipBehavior: Clip.antiAlias,
      child: CustomScrollView(
        key: const ValueKey('global-map-panel'),
        controller: scroll,
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(28, 12, 28, 8),
              child: Column(
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      margin: const EdgeInsets.only(bottom: 12),
                      decoration: BoxDecoration(
                        color: AppColors.inactive,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                  _layers(),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButton<int>(
                          key: const ValueKey('global-map-year'),
                          value: c.selectedYear ?? 0,
                          isExpanded: true,
                          underline: const SizedBox(),
                          items: [
                            const DropdownMenuItem(
                              value: 0,
                              child: Text('Wszystkie'),
                            ),
                            for (final year in c.years)
                              DropdownMenuItem(
                                value: year,
                                child: Text('$year'),
                              ),
                          ],
                          onChanged: (value) =>
                              c.selectYear(value == 0 ? null : value),
                        ),
                      ),
                      IconButton(
                        key: const ValueKey('global-map-refresh'),
                        tooltip: 'Odśwież podróże',
                        onPressed: c.loading ? null : c.refresh,
                        icon: const Icon(
                          Icons.refresh,
                          color: AppColors.accent,
                        ),
                      ),
                    ],
                  ),
                  if (c.loading) ...[
                    const LinearProgressIndicator(
                      key: ValueKey('global-map-loading'),
                      semanticsLabel: 'Pobieranie podróży do mapy',
                    ),
                    Text(
                      'Pobrano ${c.loaded} z ${c.total} podróży',
                      style: const TextStyle(fontSize: 12),
                    ),
                  ],
                  if (c.error != null) ...[
                    Text(
                      c.error!,
                      key: const ValueKey('global-map-error'),
                      textAlign: TextAlign.center,
                    ),
                    if (c.initialized)
                      const Text(
                        'Widoczne są ostatnio pobrane dane.',
                        textAlign: TextAlign.center,
                      ),
                    TextButton(
                      key: const ValueKey('global-map-retry'),
                      onPressed: c.loading ? null : c.refresh,
                      child: const Text('Spróbuj ponownie'),
                    ),
                  ],
                  if (_countries && _loadingBoundaries)
                    const LinearProgressIndicator(
                      key: ValueKey('country-boundaries-loading'),
                    ),
                  if (_countries && _boundaryError != null) ...[
                    Text(
                      _boundaryError!,
                      key: const ValueKey('country-boundaries-error'),
                    ),
                    TextButton(
                      onPressed: _loadBoundaries,
                      key: const ValueKey('country-boundaries-retry'),
                      child: const Text('Wczytaj granice ponownie'),
                    ),
                  ],
                  if (_countries &&
                      (_countryOverlay?.missingCodes.isNotEmpty ?? false))
                    Text(
                      'Brak granic dla: ${(_countryOverlay!.missingCodes.toList()..sort()).join(', ')}. Dane kraju pozostają na liście.',
                      key: const ValueKey('country-boundaries-missing'),
                    ),
                  if (_countries &&
                      c.initialized &&
                      selection.countries.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 16),
                      child: Text(
                        'Brak zapisanych odwiedzonych lub tranzytowych państw dla tego wyboru.',
                        key: ValueKey('global-map-no-countries'),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  if (!_countries && c.initialized && selection.trips.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 16),
                      child: Text(
                        'Nie ma tu jeszcze żadnej podróży.',
                        key: ValueKey('global-map-empty'),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  if (!_countries &&
                      c.initialized &&
                      selection.trips.isNotEmpty &&
                      selection.map.points.isEmpty &&
                      !selection.map.hasGeometry)
                    const Text(
                      'Te podróże nie mają zapisanych tras ani punktów.',
                      key: ValueKey('global-map-no-geometry'),
                      textAlign: TextAlign.center,
                    ),
                  if (!_countries && selection.missingGeometryCount > 0)
                    Text(
                      '${selection.missingGeometryCount} podróży bez poprawnej geometrii trasy. Punkty i dane pozostają dostępne.',
                      key: const ValueKey('global-map-missing-geometry'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 12),
                    ),
                  if (_countries)
                    const CountryMapLegend()
                  else
                    RouteMapLegend(data: selection.map),
                ],
              ),
            ),
          ),
          SliverList.builder(
            itemCount: _countries
                ? selection.countries.length
                : selection.trips.length,
            itemBuilder: (context, index) {
              if (_countries) return _countryRow(selection.countries[index]);
              final trip = selection.trips[index];
              void open() {
                context.push<bool>(AppRoutes.tripDetails(trip.id));
              }

              return TripSummaryCard(
                key: ValueKey('global-trip-${trip.id}'),
                trip: trip.summary,
                onTap: open,
                onAction: (_) => open(),
                actionKey: ValueKey('global-trip-open-${trip.id}'),
                actionLabel: 'Szczegóły podróży',
              );
            },
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 24)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Mapa podróży',
    child: LayoutBuilder(
      builder: (context, constraints) {
        return ColoredBox(
          key: const ValueKey('global-map-page'),
          color: AppColors.navigation,
          child: Stack(
            children: [
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: constraints.maxHeight * (1 - _extent),
                child: RouteMap(
                  key: const ValueKey('global-map-surface'),
                  data: _controller.selection.map,
                  showCountries: _countries,
                  countryOverlay: _countries ? _countryOverlay : null,
                  immersive: true,
                  height: constraints.maxHeight * (1 - _extent),
                  showPointNames: false,
                  surfaceBuilder: widget.surfaceBuilder,
                ),
              ),
              Positioned(
                top: MediaQuery.viewPaddingOf(context).top + 8,
                right: 12,
                child: IconButton(
                  tooltip: 'O mapie podróży',
                  onPressed: _help,
                  icon: SizedBox.square(
                    dimension: 28,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        SvgPicture.asset(
                          'assets/dashboard/help.svg',
                          width: 28,
                          height: 28,
                        ),
                        const FittedBox(
                          child: Text(
                            '?',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF353535),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 8,
                right: 44,
                bottom: constraints.maxHeight * _extent + 4,
                child: Material(
                  color: AppColors.navigation,
                  borderRadius: BorderRadius.circular(4),
                  child: TextButton(
                    key: const ValueKey('global-map-credits'),
                    onPressed: _credits,
                    style: TextButton.styleFrom(
                      minimumSize: Size.zero,
                      padding: const EdgeInsets.all(3),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: const Text(
                      'OpenFreeMap · © OpenMapTiles · © OpenStreetMap contributors\nPowered by Geoapify · Natural Earth',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 9),
                    ),
                  ),
                ),
              ),
              NotificationListener<DraggableScrollableNotification>(
                onNotification: (notification) {
                  if ((_extent - notification.extent).abs() > 0.001) {
                    setState(() => _extent = notification.extent);
                  }
                  return false;
                },
                child: DraggableScrollableSheet(
                  initialChildSize: 0.55,
                  minChildSize: 0.18,
                  maxChildSize: 0.86,
                  builder: (context, scroll) => _panel(scroll),
                ),
              ),
            ],
          ),
        );
      },
    ),
  );
}
