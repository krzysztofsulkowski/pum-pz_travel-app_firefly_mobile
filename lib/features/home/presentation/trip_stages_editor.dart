import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../app/theme/app_colors.dart';
import '../../auth/data/auth_repository.dart';
import '../data/trip_repository.dart';
import '../data/trip_route.dart';
import 'trip_stages_controller.dart';

class TripStagesEditor extends StatelessWidget {
  const TripStagesEditor({
    required this.controller,
    required this.locked,
    super.key,
  });
  final TripStagesController controller;
  final bool locked;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      final stops = controller.stops;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'dodaj kolejne punkty podróży\ni środki transportu',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.accent,
              fontSize: 15,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'Minimum 2 punkty. Transport wybierz dla odcinka prowadzącego do kolejnego punktu.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: AppColors.inactive),
          ),
          if (controller.loadingModes)
            const LinearProgressIndicator(
              semanticsLabel: 'Pobieranie środków transportu',
            ),
          if (controller.modesError != null) ...[
            Text(
              controller.modesError!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
            TextButton(
              onPressed: locked ? null : controller.loadModes,
              child: const Text('Ponów pobieranie transportu'),
            ),
          ],
          for (var i = 0; i < stops.length; i++) ...[
            if (i > 0)
              Padding(
                padding: const EdgeInsets.only(top: 6, bottom: 10, left: 28),
                child: Column(
                  children: [
                    Text(
                      'Odcinek $i → ${i + 1}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.inactive,
                      ),
                    ),
                    Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 4,
                      children: [
                        for (final mode in controller.modes)
                          _mode(context, stops[i], mode),
                      ],
                    ),
                    if (stops[i].transport == null &&
                        controller.modes.isNotEmpty)
                      const Text(
                        'Wybierz transport',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.inactive,
                        ),
                      ),
                  ],
                ),
              ),
            Padding(
              key: ValueKey('stage-${stops[i].localId}'),
              padding: const EdgeInsets.only(top: 14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  PopupMenuButton<String>(
                    key: ValueKey('stage-order-${stops[i].localId}'),
                    tooltip: 'Zmień kolejność punktu ${i + 1}',
                    enabled: !locked,
                    icon: SvgPicture.asset(
                      'assets/trips/reorder.svg',
                      width: 24,
                      height: 24,
                    ),
                    onSelected: (value) =>
                        controller.move(i, value == 'up' ? i - 1 : i + 1),
                    itemBuilder: (_) => [
                      PopupMenuItem(
                        value: 'up',
                        enabled: i > 0,
                        child: const Text('Przesuń w górę'),
                      ),
                      PopupMenuItem(
                        value: 'down',
                        enabled: i < stops.length - 1,
                        child: const Text('Przesuń w dół'),
                      ),
                    ],
                  ),
                  Expanded(
                    child: TripPlaceField(
                      key: ValueKey('place-${stops[i].localId}'),
                      repository: controller.repository,
                      stop: stops[i],
                      index: i,
                      locked: locked,
                      onQueryChanged: (query) => controller.setPlace(
                        stops[i].localId,
                        null,
                        query: query,
                      ),
                      onSelected: (place) =>
                          controller.setPlace(stops[i].localId, place),
                    ),
                  ),
                  IconButton(
                    key: ValueKey('stage-remove-${stops[i].localId}'),
                    tooltip: 'Usuń punkt ${i + 1}',
                    onPressed: locked ? null : () => controller.remove(i),
                    icon: SvgPicture.asset(
                      'assets/trips/remove.svg',
                      width: 24,
                      height: 24,
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 16),
          TextButton.icon(
            key: const ValueKey('stage-add'),
            onPressed: locked || stops.length >= 50 ? null : controller.add,
            icon: const Icon(Icons.add),
            label: const Text('Dodaj punkt'),
          ),
          const RoutingAttribution(),
          const SizedBox(height: 18),
          OutlinedButton(
            key: const ValueKey('stage-preview'),
            onPressed:
                locked ||
                    controller.calculating ||
                    controller.loadingModes ||
                    controller.modesError != null
                ? null
                : controller.calculate,
            child: const Text('OBLICZ TRASĘ I DYSTANS'),
          ),
          if (controller.calculating)
            const Padding(
              padding: EdgeInsets.all(12),
              child: LinearProgressIndicator(
                semanticsLabel: 'Obliczanie trasy',
              ),
            ),
          if (controller.routeError != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(
                controller.routeError!,
                key: const ValueKey('stage-error'),
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          if (controller.preview case final preview?) ...[
            const SizedBox(height: 14),
            Text(
              'Łączny dystans: ${_distance(preview.distanceMeters)}',
              key: const ValueKey('stage-total'),
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                color: AppColors.accent,
              ),
            ),
            for (final leg in preview.legs)
              Text(
                'Odcinek ${leg.fromIndex + 1} → ${leg.toIndex + 1}: ${_distance(leg.distanceMeters)}',
              ),
            if (preview.warnings.any(
              (w) => w.startsWith('SimplifiedConnection:'),
            ))
              const Text(
                'Część odcinków to połączenia uproszczone, nie rzeczywista trasa przewoźnika.',
                style: TextStyle(fontSize: 12),
              ),
            if (preview.warnings.any((w) => w.startsWith('CountryUnknown:')))
              const Text(
                'Nie udało się rozpoznać państwa dla części punktów.',
                style: TextStyle(fontSize: 12),
              ),
          ],
        ],
      );
    },
  );

  Widget _mode(BuildContext context, TripStopDraft stop, TransportMode mode) {
    final selected = stop.transport?.id == mode.id;
    final nativeIcon = switch (mode.code) {
      'walk' => Icons.directions_walk_outlined,
      'bike' => Icons.directions_bike_outlined,
      'bus' => Icons.directions_bus_outlined,
      'ferry' => Icons.directions_boat_outlined,
      _ => null,
    };
    final icon =
        {
          'car': 'car',
          'plane': 'plane',
          'train': 'train',
          'other': 'other',
        }[mode.code] ??
        'other';
    return Semantics(
      selected: selected,
      button: true,
      label: mode.name,
      child: Tooltip(
        message: mode.name,
        child: OutlinedButton(
          key: ValueKey('stage-mode-${stop.localId}-${mode.code}'),
          onPressed: locked
              ? null
              : () => controller.setTransport(stop.localId, mode),
          style: OutlinedButton.styleFrom(
            foregroundColor: selected ? AppColors.background : AppColors.text,
            minimumSize: const Size(44, 44),
            padding: const EdgeInsets.all(8),
            backgroundColor: selected
                ? AppColors.accent
                : const Color(0xFF2D2D2D),
            side: BorderSide(
              color: selected ? AppColors.accent : const Color(0xFF4A4A4A),
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (nativeIcon != null)
                Icon(
                  nativeIcon,
                  size: 24,
                  color: selected ? AppColors.background : AppColors.text,
                )
              else
                SvgPicture.asset(
                  'assets/trips/$icon.svg',
                  width: 24,
                  height: 24,
                  colorFilter: selected
                      ? const ColorFilter.mode(
                          AppColors.background,
                          BlendMode.srcIn,
                        )
                      : null,
                ),
              const SizedBox(height: 4),
              Text(
                mode.name,
                style: const TextStyle(fontSize: 10),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }

  static String _distance(double meters) =>
      '${(meters / 1000).toStringAsFixed(1).replaceAll('.', ',')} km';
}

class TripPlaceField extends StatefulWidget {
  const TripPlaceField({
    required this.repository,
    required this.stop,
    required this.index,
    required this.locked,
    required this.onSelected,
    required this.onQueryChanged,
    super.key,
  });
  final TripRepository repository;
  final TripStopDraft stop;
  final int index;
  final bool locked;
  final ValueChanged<PlaceSuggestion?> onSelected;
  final ValueChanged<String> onQueryChanged;
  @override
  State<TripPlaceField> createState() => _TripPlaceFieldState();
}

class _TripPlaceFieldState extends State<TripPlaceField> {
  final _focus = FocusNode();
  late final _text = TextEditingController(
    text: widget.stop.place?.name ?? widget.stop.query,
  );
  Timer? _timer;
  CancelToken? _cancel;
  int _revision = 0;
  bool _loading = false;
  String? _error;
  List<PlaceSuggestion>? _suggestions;

  void _search(String query) {
    _timer?.cancel();
    _cancel?.cancel();
    final revision = ++_revision;
    widget.onQueryChanged(query);
    setState(() {
      _loading = false;
      _error = null;
      _suggestions = null;
    });
    final text = query.trim();
    if (text.length < 3) return;
    _timer = Timer(const Duration(milliseconds: 450), () async {
      if (!mounted || revision != _revision || widget.locked) return;
      _cancel = CancelToken();
      setState(() => _loading = true);
      try {
        final suggestions = await widget.repository.searchPlaces(
          text,
          cancelToken: _cancel,
        );
        if (mounted && revision == _revision) {
          setState(() => _suggestions = suggestions);
        }
      } on AuthFailure catch (failure) {
        if (mounted && revision == _revision) {
          setState(() => _error = failure.message);
        }
      } finally {
        if (mounted && revision == _revision) setState(() => _loading = false);
      }
    });
  }

  @override
  void dispose() {
    _revision++;
    _timer?.cancel();
    _cancel?.cancel();
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      TextField(
        key: ValueKey('stage-place-${widget.stop.localId}'),
        controller: _text,
        focusNode: _focus,
        enabled: !widget.locked,
        maxLength: 100,
        onChanged: _search,
        decoration: InputDecoration(
          labelText: 'Punkt ${widget.index + 1}',
          hintText: 'Wpisz min. 3 znaki',
          counterText: '',
          filled: true,
          fillColor: const Color(0xFF2D2D2D),
          isDense: true,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(11)),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(11),
            borderSide: const BorderSide(color: Color(0xFF4A4A4A), width: 1.5),
          ),
        ),
      ),
      if (widget.stop.place case final place?)
        Text(place.formatted, style: const TextStyle(fontSize: 12)),
      if (_loading)
        const LinearProgressIndicator(
          semanticsLabel: 'Wyszukiwanie miejscowości',
        ),
      if (_error != null) ...[
        Text(
          _error!,
          style: TextStyle(
            color: Theme.of(context).colorScheme.error,
            fontSize: 12,
          ),
        ),
        TextButton(
          onPressed: widget.locked ? null : () => _search(_text.text),
          child: const Text('Ponów wyszukiwanie'),
        ),
      ],
      if (_suggestions?.isEmpty == true)
        const Text(
          'Brak miejscowości. Doprecyzuj nazwę.',
          style: TextStyle(fontSize: 12),
        ),
      if (_suggestions?.isNotEmpty == true)
        ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 240),
          child: SingleChildScrollView(
            primary: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: _suggestionTiles(),
            ),
          ),
        ),
    ],
  );

  List<Widget> _suggestionTiles() {
    final occurrences = <Object, int>{};
    return [
      for (final suggestion in _suggestions ?? <PlaceSuggestion>[])
        TextButton(
          key: ValueKey((
            widget.stop.localId,
            suggestion.identity,
            occurrences.update(
              suggestion.identity,
              (count) => count + 1,
              ifAbsent: () => 0,
            ),
          )),
          onPressed: widget.locked
              ? null
              : () {
                  _timer?.cancel();
                  _cancel?.cancel();
                  _revision++;
                  _focus.unfocus();
                  _text.text = suggestion.name;
                  setState(() {
                    _suggestions = null;
                    _error = null;
                    _loading = false;
                  });
                  widget.onSelected(suggestion);
                },
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text(suggestion.formatted),
          ),
        ),
    ];
  }
}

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
