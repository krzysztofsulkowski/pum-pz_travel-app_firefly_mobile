import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router/app_routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../shared/maps/route_map.dart';
import '../../../shared/maps/routing_attribution.dart';
import '../../home/presentation/trip_summary_card.dart';
import '../data/community_repository.dart';
import 'public_profile_avatar.dart';
import 'public_profile_controller.dart';

class PublicProfilePage extends StatefulWidget {
  const PublicProfilePage({
    required this.userId,
    required this.repository,
    this.mapSurfaceBuilder,
    super.key,
  });
  final String userId;
  final CommunityRepository repository;
  final RouteMapSurfaceBuilder? mapSurfaceBuilder;
  @override
  State<PublicProfilePage> createState() => _PublicProfilePageState();
}

class _PublicProfilePageState extends State<PublicProfilePage>
    with WidgetsBindingObserver {
  late PublicProfileController _controller;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _bind();
  }

  void _bind() {
    _controller = PublicProfileController(widget.repository, widget.userId)
      ..addListener(_changed);
    _controller.load();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  void didUpdateWidget(covariant PublicProfilePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.userId != oldWidget.userId ||
        widget.repository != oldWidget.repository) {
      _controller.dispose();
      _bind();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        ModalRoute.of(context)?.isCurrent == true) {
      _controller.load();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.dispose();
    super.dispose();
  }

  Future<void> _openTrip(String id) async {
    await context.push(AppRoutes.publicTrip(widget.userId, id));
    if (mounted) _controller.load();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    key: const ValueKey('public-profile-page'),
    appBar: AppBar(
      title: const Text('Profil podróżnika'),
      actions: [
        IconButton(
          tooltip: 'Odśwież profil',
          onPressed: _controller.loading ? null : () => _controller.load(),
          icon: const Icon(Icons.refresh),
        ),
      ],
    ),
    body: RefreshIndicator(
      onRefresh: () => _controller.load(),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(vertical: 24),
        children: [
          if (_controller.loading)
            const Center(
              child: CircularProgressIndicator(
                key: ValueKey('public-profile-loading'),
              ),
            ),
          if (_controller.error != null)
            Padding(
              padding: const EdgeInsets.all(28),
              child: Column(
                children: [
                  Text(
                    _controller.error!,
                    key: const ValueKey('public-profile-error'),
                    textAlign: TextAlign.center,
                  ),
                  TextButton(
                    onPressed: () => _controller.load(),
                    child: const Text('Spróbuj ponownie'),
                  ),
                ],
              ),
            ),
          if (_controller.profile case final profile?) ...[
            Center(
              child: PublicProfileAvatar(
                profile: profile,
                baseUri: Uri.parse(widget.repository.dio.options.baseUrl),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                profile.name,
                key: const ValueKey('public-profile-name'),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppColors.accent,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const Text(
              'Publiczny profil · tylko do odczytu',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: RouteMap(
                data: _controller.selection.map,
                height: 300,
                showPointNames: false,
                surfaceBuilder: widget.mapSurfaceBuilder,
              ),
            ),
            const Padding(
              padding: EdgeInsets.all(12),
              child: Text(
                'Mapa wczytanych podróży. Kolejne trasy pojawią się po wybraniu „Więcej podróży”.',
                textAlign: TextAlign.center,
              ),
            ),
            if (_controller.mapError != null)
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  'Nie udało się pobrać wszystkich tras. ${_controller.mapError}',
                  key: const ValueKey('public-map-error'),
                  textAlign: TextAlign.center,
                ),
              ),
            if (_controller.selection.missingGeometryCount > 0)
              const Padding(
                padding: EdgeInsets.all(12),
                child: Text(
                  'Niektóre podróże nie mają poprawnej geometrii.',
                  textAlign: TextAlign.center,
                ),
              ),
            const RoutingAttribution(),
            const Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'Podróże użytkownika',
                textAlign: TextAlign.center,
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
            if (_controller.trips.isEmpty)
              const Text(
                'Brak zapisanych podróży.',
                key: ValueKey('public-trips-empty'),
                textAlign: TextAlign.center,
              ),
            for (final trip in _controller.trips)
              TripSummaryCard(
                key: ValueKey('public-trip-${trip.id}'),
                trip: trip,
                onTap: () => _openTrip(trip.id),
              ),
            if (_controller.hasMore)
              Padding(
                padding: const EdgeInsets.all(24),
                child: OutlinedButton(
                  key: const ValueKey('public-trips-more'),
                  onPressed: _controller.loading
                      ? null
                      : () => _controller.load(more: true),
                  child: const Text('Więcej podróży'),
                ),
              ),
          ],
        ],
      ),
    ),
  );
}
