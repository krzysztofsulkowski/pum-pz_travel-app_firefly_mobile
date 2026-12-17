import 'dart:math' as math;

import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router/app_routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../shared/widgets/firefly_confirmation_dialog.dart';
import '../data/trip.dart';
import '../data/trip_repository.dart';
import 'dashboard_controller.dart';

class HomePage extends StatefulWidget {
  const HomePage({required this.repository, super.key});
  final TripRepository repository;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  late final _controller = DashboardController(widget.repository);

  @override
  void initState() {
    super.initState();
    _controller.refresh();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _navigate(String path) async {
    if (_controller.busy) return;
    final changed = await context.push<bool>(path);
    if (mounted && changed == true) await _controller.refresh();
  }

  Widget _createButton(String key) => Container(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(23),
      boxShadow: const [BoxShadow(color: Color(0x7AFDA428), blurRadius: 23.9)],
    ),
    child: FilledButton(
      key: ValueKey(key),
      style: FilledButton.styleFrom(
        minimumSize: const Size(171, 35),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        textStyle: const TextStyle(
          fontFamily: 'Figtree',
          fontSize: 15,
          height: 1,
          fontWeight: FontWeight.w800,
        ),
      ),
      onPressed: _controller.busy ? null : () => _navigate(AppRoutes.newTrip),
      child: const Text('DODAJ ŚWIETLIKA'),
    ),
  );

  Future<void> _menu(Trip trip, BuildContext tileContext) async {
    if (_controller.busy) return;
    final box = tileContext.findRenderObject()! as RenderBox;
    final anchor = box.localToGlobal(Offset.zero) & box.size;
    final size = MediaQuery.sizeOf(context);
    final width = math.min(
      220 * MediaQuery.textScalerOf(context).scale(1),
      size.width - 32,
    );
    final height = width * 174 / 220;
    final top = (anchor.top - height).clamp(
      MediaQuery.viewPaddingOf(context).top + 8,
      math.max(
        MediaQuery.viewPaddingOf(context).top + 8,
        size.height - height - 24,
      ),
    );
    final left = (anchor.center.dx - width / 2).clamp(
      16.0,
      math.max(16.0, size.width - width - 16),
    );
    final action = await showDialog<String>(
      context: context,
      barrierColor: const Color(0xCF2D2D2D),
      builder: (context) => Stack(
        children: [
          Positioned(
            top: top.toDouble(),
            left: left.toDouble(),
            width: width,
            height: height,
            child: Material(
              type: MaterialType.transparency,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: SvgPicture.asset('assets/dashboard/menu.svg'),
                  ),
                  Padding(
                    padding: EdgeInsets.fromLTRB(28, 12, 28, height * 0.12),
                    child: Column(
                      children: [
                        Expanded(
                          child: TextButton(
                            key: const ValueKey('trip-menu-edit'),
                            style: TextButton.styleFrom(
                              foregroundColor: AppColors.text,
                            ),
                            onPressed: () => Navigator.pop(context, 'edit'),
                            child: Row(
                              children: [
                                SvgPicture.asset(
                                  'assets/dashboard/edit.svg',
                                  width: 24,
                                  height: 24,
                                ),
                                const SizedBox(width: 8),
                                const Expanded(
                                  child: Text(
                                    'edytuj podróż',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const Divider(height: 1, color: Color(0xFF353535)),
                        Expanded(
                          child: TextButton(
                            key: const ValueKey('trip-menu-delete'),
                            style: TextButton.styleFrom(
                              foregroundColor: AppColors.text,
                            ),
                            onPressed: () => Navigator.pop(context, 'delete'),
                            child: Row(
                              children: [
                                SvgPicture.asset(
                                  'assets/dashboard/delete.svg',
                                  width: 24,
                                  height: 24,
                                ),
                                const SizedBox(width: 8),
                                const Expanded(
                                  child: Text(
                                    'usuń podróż',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
    if (!mounted) return;
    if (action == 'edit') await _navigate(AppRoutes.editTrip(trip.id));
    if (action != 'delete' || !mounted) return;
    final confirmed = await showDialog<bool>(
      context: context,
      barrierColor: const Color(0xCF2D2D2D),
      builder: (context) => FireflyConfirmationDialog(
        title: 'USUŃ PODRÓŻ',
        confirmLabel: 'USUŃ',
        confirmKey: 'trip-delete-confirm',
        cancelKey: 'trip-delete-cancel',
        closeIcon: SvgPicture.asset(
          'assets/dashboard/close.svg',
          width: 24,
          height: 24,
        ),
        confirmStyle: FilledButton.styleFrom(
          backgroundColor: const Color(0xFFCA3232),
          foregroundColor: AppColors.text,
          minimumSize: const Size(110, 35),
        ),
        message: Text.rich(
          TextSpan(
            children: [
              const TextSpan(text: 'Czy na pewno chcesz usunąć podróż '),
              TextSpan(
                text: trip.title,
                style: const TextStyle(
                  color: AppColors.accent,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const TextSpan(text: '? Nie będziesz mógł cofnąć tej zmiany.'),
            ],
          ),
          textAlign: TextAlign.center,
          style: const TextStyle(height: 1.2),
        ),
      ),
    );
    if (confirmed == true && mounted) {
      await _controller.remove(trip);
      if (!mounted) return;
      final notice = _controller.error ?? _controller.message;
      if (notice != null) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(notice)));
      }
    }
  }

  Widget _jar(bool empty) => SizedBox(
    width: 259,
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 383),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          if (!empty) const SizedBox(width: 259, height: 383),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: 383,
            child: ExcludeSemantics(
              child: SvgPicture.asset('assets/dashboard/jar.svg'),
            ),
          ),
          if (empty)
            Padding(
              padding: const EdgeInsets.fromLTRB(25, 115, 25, 65),
              child: Column(
                children: [
                  const Text(
                    'Twój dziennik podróży jest jeszcze pusty.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 16,
                      height: 1.2,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'Dodaj swojego pierwszego świetlika, aby rozpocząć zapisywanie wyjątkowych chwil z podróży.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 16,
                      height: 1.2,
                      fontWeight: FontWeight.w300,
                    ),
                  ),
                  const SizedBox(height: 20),
                  _createButton('dashboard-empty-create'),
                ],
              ),
            ),
          if (!empty)
            ...List.generate(math.min(_controller.items.length, 7), (index) {
              const offsets = [
                Offset(70, 107),
                Offset(202, 110),
                Offset(130, 176),
                Offset(177, 216),
                Offset(51, 267),
                Offset(73, 322),
                Offset(179, 314),
              ];
              final trip = _controller.items[index];
              return Positioned(
                left: offsets[index].dx - 95,
                top: offsets[index].dy - 95,
                child: SizedBox.square(
                  dimension: 190,
                  child: Stack(
                    children: [
                      ExcludeSemantics(
                        child: IgnorePointer(
                          child: Image.asset(
                            'assets/dashboard/light.png',
                            width: 190,
                            height: 190,
                          ),
                        ),
                      ),
                      Center(
                        child: IconButton(
                          key: ValueKey('dashboard-light-${trip.id}'),
                          tooltip: trip.title,
                          onPressed: _controller.busy
                              ? null
                              : () => _navigate(AppRoutes.tripDetails(trip.id)),
                          icon: const SizedBox.square(dimension: 24),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
          Positioned(
            right: -31,
            bottom: -38,
            child: IconButton(
              key: const ValueKey('dashboard-help'),
              tooltip: 'O kolekcji świetlików',
              onPressed: () => showDialog<void>(
                context: context,
                builder: (context) => AlertDialog(
                  title: const Text('Twoja kolekcja świetlików'),
                  content: const Text(
                    'Każda zapisana podróż dodaje świetlika do Twojej kolekcji. Przewiń w dół, aby zobaczyć listę. Dotknij podróży, aby otworzyć jej szczegóły. Przytrzymaj kafelek lub otwórz jego menu, aby edytować albo usunąć podróż.',
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('ROZUMIEM'),
                    ),
                  ],
                ),
              ),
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
          ),
        ],
      ),
    ),
  );

  Widget _tile(Trip trip) => Builder(
    builder: (tileContext) => Padding(
      key: ValueKey('trip-${trip.id}'),
      padding: const EdgeInsets.fromLTRB(41, 20, 41, 12),
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.topCenter,
        children: [
          Material(
            color: const Color(0xFF2D2D2D),
            shape: const RoundedRectangleBorder(
              side: BorderSide(color: Color(0xFF4A4A4A)),
            ),
            child: InkWell(
              onTap: _controller.busy
                  ? null
                  : () => _navigate(AppRoutes.tripDetails(trip.id)),
              onLongPress: _controller.busy
                  ? null
                  : () => _menu(trip, tileContext),
              child: SizedBox(
                width: double.infinity,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(28, 37, 28, 12),
                  child: Column(
                    children: [
                      if (trip.countries.isNotEmpty) ...[
                        Text(
                          trip.countries.join(', '),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: AppColors.accent,
                            fontSize: 13,
                            height: 14 / 13,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 2.21,
                          ),
                        ),
                        const SizedBox(height: 8),
                      ],
                      Text(
                        trip.title,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 15,
                          height: 1.2,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        trip.dateLabel,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontFamily: 'Caveat',
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                          height: 1.2,
                          color: Color(0xFF5D5D5D),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            top: -35,
            child: IgnorePointer(
              child: ExcludeSemantics(
                child: Image.asset(
                  'assets/dashboard/firefly.png',
                  width: 84,
                  height: 70,
                ),
              ),
            ),
          ),
          Positioned(
            top: -9,
            right: -5.5,
            child: IconButton(
              key: ValueKey('trip-menu-${trip.id}'),
              tooltip: 'Menu podróży: ${trip.title}',
              onPressed: _controller.busy
                  ? null
                  : () => _menu(trip, tileContext),
              icon: SvgPicture.asset(
                'assets/dashboard/arrow.svg',
                width: 11.5,
                height: 7.36396,
              ),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _notice(String text, String key) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 12),
    child: Semantics(
      liveRegion: true,
      child: Text(text, key: ValueKey(key), textAlign: TextAlign.center),
    ),
  );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _controller,
    builder: (context, _) {
      final empty = _controller.initialized && _controller.totalCount == 0;
      final largeText = MediaQuery.textScalerOf(context).scale(16) > 20;
      return Scaffold(
        key: const ValueKey('dashboard'),
        backgroundColor: Colors.transparent,
        floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
        floatingActionButton: _controller.totalCount > 0
            ? _createButton('dashboard-create')
            : null,
        body: RefreshIndicator(
          onRefresh: _controller.refresh,
          child: CustomScrollView(
            key: const ValueKey('dashboard-scroll'),
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(60, 103, 60, 0),
                  child: Text(
                    'TWOJA KOLEKCJA\nŚWIETLIKÓW:',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 15,
                      height: 1.2,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 3.6,
                      color: AppColors.accent,
                    ),
                  ),
                ),
              ),
              if (_controller.loading || _controller.deletingId != null)
                const SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(
                      child: CircularProgressIndicator(
                        semanticsLabel: 'Wczytywanie podróży',
                      ),
                    ),
                  ),
                ),
              if (_controller.error != null)
                SliverToBoxAdapter(
                  child: Column(
                    children: [
                      _notice(_controller.error!, 'dashboard-error'),
                      TextButton(
                        key: const ValueKey('dashboard-retry'),
                        onPressed: _controller.busy
                            ? null
                            : _controller.refresh,
                        child: const Text('Spróbuj ponownie'),
                      ),
                    ],
                  ),
                ),
              if (_controller.message != null)
                SliverToBoxAdapter(
                  child: _notice(_controller.message!, 'dashboard-message'),
                ),
              if (_controller.initialized)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 41),
                    child: Column(
                      children: [
                        Semantics(
                          label: 'Liczba podróży: ${_controller.totalCount}',
                          child: largeText && empty
                              ? Padding(
                                  padding: const EdgeInsets.all(28),
                                  child: Column(
                                    children: [
                                      _jar(false),
                                      const SizedBox(height: 48),
                                      const Text(
                                        'Twój dziennik podróży jest jeszcze pusty.',
                                        textAlign: TextAlign.center,
                                      ),
                                      const SizedBox(height: 24),
                                      const Text(
                                        'Dodaj swojego pierwszego świetlika, aby rozpocząć zapisywanie wyjątkowych chwil z podróży.',
                                        textAlign: TextAlign.center,
                                      ),
                                      const SizedBox(height: 24),
                                      _createButton('dashboard-empty-create'),
                                    ],
                                  ),
                                )
                              : _jar(empty),
                        ),
                        const SizedBox(height: 80),
                      ],
                    ),
                  ),
                ),
              SliverList.builder(
                itemCount: _controller.items.length,
                itemBuilder: (_, index) => _tile(_controller.items[index]),
              ),
              if (_controller.moreError != null)
                SliverToBoxAdapter(
                  child: _notice(
                    _controller.moreError!,
                    'dashboard-more-error',
                  ),
                ),
              if (_controller.hasMore)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: _controller.loadingMore
                        ? const Center(child: CircularProgressIndicator())
                        : TextButton(
                            key: const ValueKey('dashboard-more'),
                            onPressed: _controller.busy
                                ? null
                                : _controller.loadMore,
                            child: Text(
                              _controller.moreError == null
                                  ? 'Pokaż więcej podróży'
                                  : 'Ponów pobieranie',
                            ),
                          ),
                  ),
                ),
              const SliverToBoxAdapter(child: SizedBox(height: 100)),
            ],
          ),
        ),
      );
    },
  );
}
