import 'package:dio/dio.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router/app_routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../shared/maps/route_map.dart';
import '../../../shared/maps/routing_attribution.dart';
import '../../../shared/widgets/transport_icon.dart';
import '../../auth/data/auth_repository.dart';
import '../../community/data/community_repository.dart';
import '../data/trip_details.dart';
import '../data/trip_repository.dart';

class TripDetailsPage extends StatefulWidget {
  const TripDetailsPage({
    required this.tripId,
    required this.repository,
    this.mapSurfaceBuilder,
    this.community,
    this.publicUserId,
    super.key,
  }) : assert((community == null) == (publicUserId == null));
  final String tripId;
  final TripRepository repository;
  final RouteMapSurfaceBuilder? mapSurfaceBuilder;
  final CommunityRepository? community;
  final String? publicUserId;

  @override
  State<TripDetailsPage> createState() => _TripDetailsPageState();
}

class _TripDetailsPageState extends State<TripDetailsPage>
    with WidgetsBindingObserver {
  CancelToken? _cancel;
  int _revision = 0;
  TripDetails? _trip;
  String? _error;
  bool _notFound = false, _changed = false, _editing = false;
  int? _account;
  bool get _public => widget.publicUserId != null;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _account = widget.community?.accountRevision;
    widget.community?.addListener(_accessChanged);
    _load();
  }

  @override
  void didUpdateWidget(covariant TripDetailsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.tripId != oldWidget.tripId ||
        widget.repository != oldWidget.repository ||
        widget.community != oldWidget.community ||
        widget.publicUserId != oldWidget.publicUserId) {
      oldWidget.community?.removeListener(_accessChanged);
      widget.community?.addListener(_accessChanged);
      _account = widget.community?.accountRevision;
      _load();
    }
  }

  void _accessChanged() {
    final community = widget.community;
    if (community == null) return;
    final failure = community.unavailable(widget.publicUserId!);
    if (failure == null && _account == community.accountRevision) return;
    _account = community.accountRevision;
    _revision++;
    _cancel?.cancel();
    if (mounted) {
      setState(() {
        _trip = null;
        _error =
            failure?.message ?? 'Sesja zmieniła się. Otwórz podróż ponownie.';
      });
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_public &&
        state == AppLifecycleState.resumed &&
        ModalRoute.of(context)?.isCurrent == true) {
      _load();
    }
  }

  Future<void> _load() async {
    final revision = ++_revision;
    _cancel?.cancel();
    final cancel = _cancel = CancelToken();
    setState(() {
      _trip = null;
      _error = null;
      _notFound = false;
    });
    try {
      final trip = _public
          ? await widget.community!.details(
              widget.publicUserId!,
              widget.tripId,
              cancelToken: cancel,
            )
          : await widget.repository.details(widget.tripId, cancelToken: cancel);
      if (mounted && revision == _revision && !cancel.isCancelled) {
        setState(() => _trip = trip);
      }
    } on AuthFailure catch (error) {
      if (mounted && revision == _revision && !cancel.isCancelled) {
        setState(() {
          _error = error.message;
          _notFound = error is TripNotFoundFailure;
        });
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.community?.removeListener(_accessChanged);
    _revision++;
    _cancel?.cancel();
    super.dispose();
  }

  void _back() {
    if (context.canPop()) {
      context.pop(_changed);
    } else {
      context.go(_public ? AppRoutes.community : AppRoutes.home);
    }
  }

  Future<void> _edit() async {
    if (_public || _editing || _trip == null) return;
    setState(() => _editing = true);
    try {
      final changed = await context.push<bool>(
        AppRoutes.editTrip(widget.tripId),
      );
      if (mounted && changed == true) {
        _changed = true;
        await _load();
      }
    } finally {
      if (mounted) setState(() => _editing = false);
    }
  }

  void _help() => showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Trasa podróży'),
      content: const SingleChildScrollView(
        child: Text(
          'Numery na mapie oznaczają kolejne punkty. Kolory i legenda rozróżniają transport. Przesuwaj mapę palcem, przybliżaj gestem lub przyciskami +/−. Przycisk dopasowania obejmuje całą trasę. Oś czasu pokazuje odcinki od poprzedniego punktu. Dystanse i geometria pochodzą z zapisanej podróży.',
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Rozumiem'),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => PopScope<bool>(
    canPop: !_changed,
    onPopInvokedWithResult: (didPop, result) {
      if (!didPop) _back();
    },
    child: Scaffold(
      key: const ValueKey('trip-details-page'),
      appBar: AppBar(
        backgroundColor: AppColors.navigation,
        leading: BackButton(onPressed: _back),
        actions: [
          if (_public)
            IconButton(
              tooltip: 'Odśwież podróż',
              onPressed: _load,
              icon: const Icon(Icons.refresh),
            ),
          IconButton(
            tooltip: 'Jak czytać trasę?',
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
                  const Text(
                    '?',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Color(0xFF353535),
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: _trip != null
            ? _content(_trip!)
            : _error != null
            ? Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(28),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _error!,
                        key: ValueKey(
                          _notFound
                              ? 'trip-details-not-found'
                              : 'trip-details-error',
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 16),
                      if (!_notFound)
                        FilledButton(
                          onPressed: _load,
                          key: const ValueKey('trip-details-retry'),
                          child: const Text('Spróbuj ponownie'),
                        ),
                      TextButton(
                        onPressed: _back,
                        child: const Text('Wróć do podróży'),
                      ),
                    ],
                  ),
                ),
              )
            : const Center(
                child: CircularProgressIndicator(
                  key: ValueKey('trip-details-loading'),
                  semanticsLabel: 'Pobieranie szczegółów podróży',
                ),
              ),
      ),
    ),
  );

  Widget _content(TripDetails trip) => ListView(
    key: ValueKey('trip-details-scroll-${trip.id}'),
    padding: const EdgeInsets.only(bottom: 28),
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        child: RouteMap(
          data: trip.mapData,
          height: (MediaQuery.sizeOf(context).width * 0.72)
              .clamp(260, 360)
              .toDouble(),
          showPointNames: false,
          surfaceBuilder: widget.mapSurfaceBuilder,
        ),
      ),
      if (trip.geometryInvalid)
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 28),
          child: Text(
            'Nie można wyświetlić zapisanej geometrii trasy.',
            key: ValueKey('trip-details-geometry-error'),
            textAlign: TextAlign.center,
          ),
        ),
      Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 650),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 40),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  _public
                      ? 'Rzućmy światło na tę podróż...'
                      : 'Rzućmy światło na Twoją podróż...',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Caveat',
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                    color: Color(0xFF9F9F9F),
                  ),
                ),
                const SizedBox(height: 12),
                Stack(
                  alignment: Alignment.topCenter,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 36),
                      child: _card(
                        Column(
                          children: [
                            if (trip.summary.countries.isNotEmpty)
                              Text(
                                trip.summary.countries.join(' · '),
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 2,
                                  color: AppColors.accent,
                                ),
                              ),
                            const SizedBox(height: 12),
                            Text(
                              trip.title,
                              key: const ValueKey('trip-details-title'),
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              trip.dateLabel,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontFamily: 'Caveat',
                                fontSize: 15,
                                color: Color(0xFF9F9F9F),
                              ),
                            ),
                            const SizedBox(height: 22),
                            Text(
                              trip.description?.trim().isNotEmpty == true
                                  ? trip.description!
                                  : 'Brak opisu podróży.',
                              key: const ValueKey('trip-details-description'),
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w300,
                                fontStyle: FontStyle.italic,
                                color: Color(0xFF9F9F9F),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Image.asset(
                      'assets/dashboard/firefly.png',
                      width: 84,
                      height: 71,
                      excludeFromSemantics: true,
                    ),
                  ],
                ),
                const SizedBox(height: 28),
                if (trip.stops.isEmpty)
                  const Text(
                    'Ta podróż nie ma zapisanych punktów.',
                    key: ValueKey('trip-details-no-stops'),
                    textAlign: TextAlign.center,
                  ),
                for (var i = 0; i < trip.stops.length; i++) ...[
                  if (i > 0) _segment(trip.stops[i]),
                  _point(trip.stops[i]),
                ],
                const SizedBox(height: 28),
                _card(
                  Column(
                    children: [
                      Text(
                        _distance(trip.totalDistanceMeters),
                        key: const ValueKey('trip-details-distance'),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: AppColors.accent,
                          fontWeight: FontWeight.w800,
                          fontSize: 20,
                        ),
                      ),
                      const Text(
                        'przebytych łącznie',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 15),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      if (!_public)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 16),
          child: OutlinedButton.icon(
            key: const ValueKey('trip-details-edit'),
            onPressed: _editing ? null : _edit,
            icon: SvgPicture.asset(
              'assets/dashboard/edit.svg',
              width: 24,
              height: 24,
            ),
            label: const Text('edytuj podróż'),
          ),
        ),
      const Padding(
        padding: EdgeInsets.only(top: 16),
        child: RoutingAttribution(),
      ),
    ],
  );

  Widget _card(Widget child) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 28),
    decoration: BoxDecoration(
      color: const Color(0xFF2D2D2D),
      border: Border.all(color: const Color(0xFF4A4A4A)),
    ),
    child: child,
  );

  Widget _point(TripStopDetails stop) => Row(
    key: ValueKey('trip-stop-${stop.id}'),
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      SizedBox(
        width: 24,
        height: 32,
        child: OverflowBox(
          maxWidth: 70,
          maxHeight: 70,
          child: Image.asset(
            'assets/dashboard/light.png',
            width: 70,
            height: 70,
            excludeFromSemantics: true,
          ),
        ),
      ),
      const SizedBox(width: 16),
      Expanded(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                stop.name,
                style: const TextStyle(
                  fontSize: 15,
                  fontStyle: FontStyle.italic,
                  fontWeight: FontWeight.w500,
                ),
              ),
              if (stop.locationName?.trim().isNotEmpty == true &&
                  stop.locationName != stop.name)
                Text(
                  stop.locationName!,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFF9F9F9F),
                  ),
                ),
            ],
          ),
        ),
      ),
    ],
  );

  Widget _segment(TripStopDetails destination) {
    final code = destination.transportModeCode ?? 'other';
    final label = destination.transportModeName?.trim().isNotEmpty == true
        ? destination.transportModeName!
        : RouteTransportStyle.forCode(code).name;
    return Row(
      children: [
        SizedBox(
          width: 24,
          height: 66,
          child: Center(child: Container(width: 2, color: AppColors.accent)),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Wrap(
            spacing: 12,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TransportIcon(
                    code,
                    key: ValueKey('trip-transport-${destination.id}'),
                    color: AppColors.accent,
                  ),
                  const SizedBox(width: 10),
                  Flexible(
                    child: Text(
                      label,
                      style: const TextStyle(
                        fontSize: 15,
                        color: Color(0xFF9F9F9F),
                      ),
                    ),
                  ),
                ],
              ),
              Text(
                _distance(destination.distanceFromPreviousMeters),
                style: const TextStyle(
                  fontSize: 15,
                  fontStyle: FontStyle.italic,
                  color: Color(0xFF9F9F9F),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  String _distance(double? meters) => meters == null
      ? 'Dystans nieznany'
      : '${(meters / 1000).toStringAsFixed(meters % 1000 == 0 ? 0 : 1).replaceAll('.', ',')} km';
}
