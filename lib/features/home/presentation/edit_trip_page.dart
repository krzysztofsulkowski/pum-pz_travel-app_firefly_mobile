import 'package:dio/dio.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router/app_routes.dart';
import '../../../shared/widgets/firefly_header.dart';
import '../../auth/data/auth_repository.dart';
import '../data/trip_details.dart';
import '../data/trip_repository.dart';
import 'create_trip_page.dart';

class EditTripPage extends StatefulWidget {
  const EditTripPage({
    required this.tripId,
    required this.repository,
    super.key,
  });
  final String tripId;
  final TripRepository repository;

  @override
  State<EditTripPage> createState() => _EditTripPageState();
}

class _EditTripPageState extends State<EditTripPage> {
  CancelToken? _cancel;
  int _revision = 0;
  TripDetails? _trip;
  String? _error;
  bool _notFound = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant EditTripPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.tripId != oldWidget.tripId ||
        widget.repository != oldWidget.repository) {
      _load();
    }
  }

  Future<void> _load() async {
    _cancel?.cancel();
    final cancel = _cancel = CancelToken();
    final revision = ++_revision;
    setState(() {
      _trip = null;
      _error = null;
      _notFound = false;
    });
    try {
      final trip = await widget.repository.details(
        widget.tripId,
        cancelToken: cancel,
      );
      if (mounted && revision == _revision && !cancel.isCancelled) {
        setState(() => _trip = trip);
      }
    } on AuthFailure catch (failure) {
      if (mounted && revision == _revision && !cancel.isCancelled) {
        setState(() {
          _error = failure.message;
          _notFound = failure is TripNotFoundFailure;
        });
      }
    }
  }

  void _back() {
    if (context.canPop()) {
      context.pop(false);
    } else {
      context.go(AppRoutes.home);
    }
  }

  @override
  void dispose() {
    _revision++;
    _cancel?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _trip != null
      ? CreateTripPage(
          key: ValueKey(_trip!.id),
          repository: widget.repository,
          editingTrip: _trip,
        )
      : Scaffold(
          appBar: FireflyHeader(showBack: true, onBack: _back),
          body: SafeArea(
            child: Center(
              child: _error == null
                  ? const CircularProgressIndicator(
                      key: ValueKey('edit-trip-loading'),
                      semanticsLabel: 'Pobieranie podróży do edycji',
                    )
                  : SingleChildScrollView(
                      padding: const EdgeInsets.all(28),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            _error!,
                            key: ValueKey(
                              _notFound
                                  ? 'edit-trip-not-found'
                                  : 'edit-trip-load-error',
                            ),
                            textAlign: TextAlign.center,
                          ),
                          if (!_notFound)
                            FilledButton(
                              key: const ValueKey('edit-trip-retry'),
                              onPressed: _load,
                              child: const Text('Spróbuj ponownie'),
                            ),
                          TextButton(
                            onPressed: _back,
                            child: const Text('Wróć do podróży'),
                          ),
                        ],
                      ),
                    ),
            ),
          ),
        );
}
