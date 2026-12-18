import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:maplibre_gl/maplibre_gl.dart' as ml;
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/theme/app_colors.dart';
import 'route_map_data.dart';
import 'country_boundaries.dart';

typedef RouteMapSurfaceBuilder = Widget Function(
  BuildContext context,
  RouteMapData data,
  VoidCallback onReady,
  VoidCallback onError,
);

class RouteTransportStyle {
  const RouteTransportStyle(this.name, this.hex);
  final String name, hex;
  Color get color => Color(int.parse('FF${hex.substring(1)}', radix: 16));

  static const modes = {
    'car': RouteTransportStyle('Samochód', '#FDA428'),
    'plane': RouteTransportStyle('Samolot', '#5BC0EB'),
    'train': RouteTransportStyle('Pociąg', '#BC9CFF'),
    'walk': RouteTransportStyle('Pieszo', '#8ED081'),
    'bike': RouteTransportStyle('Rower', '#FFE066'),
    'bus': RouteTransportStyle('Autobus', '#FF8F80'),
    'ferry': RouteTransportStyle('Prom / statek', '#70DED4'),
    'other': RouteTransportStyle('Inny', '#E6E6E6'),
  };
  static RouteTransportStyle forCode(String code) =>
      modes[code] ?? modes['other']!;
  static List<dynamic> get colorExpression => [
    'match',
    ['get', 'transportModeCode'],
    for (final entry in modes.entries) ...[entry.key, entry.value.hex],
    modes['other']!.hex,
  ];
}

class RouteMap extends StatefulWidget {
  const RouteMap({
    required this.data,
    this.height = 340,
    this.showPointNames = true,
    this.immersive = false,
    this.showCountries = false,
    this.countryOverlay,
    this.surfaceBuilder,
    this.loadTimeout = const Duration(seconds: 35),
    super.key,
  });
  final RouteMapData data;
  final double height;
  final bool showPointNames, immersive;
  final bool showCountries;
  final CountryOverlayData? countryOverlay;
  final RouteMapSurfaceBuilder? surfaceBuilder;
  final Duration loadTimeout;

  static const styleUrl = 'https://tiles.openfreemap.org/styles/dark';
  static const userAgent = 'Firefly/0.1 (MapLibre route visualization)';

  @override
  State<RouteMap> createState() => _RouteMapState();
}

class _RouteMapState extends State<RouteMap> {
  Timer? _timer;
  int _attempt = 0, _surfaceGeneration = 0;
  bool _ready = false, _error = false;

  @override
  void initState() {
    super.initState();
    _startTimer();
  }

  @override
  void didUpdateWidget(covariant RouteMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(widget.data, oldWidget.data)) {
      _attempt++;
      _ready = false;
      _error = false;
      _startTimer();
    }
  }

  void _startTimer() {
    _timer?.cancel();
    if (widget.data.hasGeometry || widget.immersive) {
      final attempt = _attempt;
      _timer = Timer(widget.loadTimeout, () => _finish(attempt, error: true));
    }
  }

  void _finish(int attempt, {required bool error}) {
    scheduleMicrotask(() {
      if (!mounted || attempt != _attempt || _error || (_ready && !error)) {
        return;
      }
      _timer?.cancel();
      setState(() {
        _error = error;
        _ready = !error;
      });
    });
  }

  void _retry() {
    setState(() {
      _attempt++;
      _surfaceGeneration++;
      _ready = false;
      _error = false;
    });
    _startTimer();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final attempt = _attempt;
    final controlsTop = widget.immersive
        ? MediaQuery.viewPaddingOf(context).top + 56
        : 8.0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(widget.immersive ? 0 : 24),
          child: SizedBox(
            height: widget.height,
            child: ColoredBox(
              color: AppColors.navigation,
              child: !widget.data.hasGeometry && !widget.immersive
                  ? const Center(
                      child: SingleChildScrollView(
                        padding: EdgeInsets.all(24),
                        child: Text(
                          'Brak geometrii trasy do wyświetlenia.',
                          key: ValueKey('route-map-empty'),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    )
                  : _error
                  ? Center(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text(
                              'Nie udało się załadować mapy. Sprawdź połączenie z internetem.',
                              key: ValueKey('route-map-error'),
                              textAlign: TextAlign.center,
                            ),
                            TextButton(
                              key: const ValueKey('route-map-retry'),
                              onPressed: _retry,
                              child: const Text('Spróbuj ponownie'),
                            ),
                          ],
                        ),
                      ),
                    )
                  : Stack(
                      children: [
                        Positioned.fill(
                          child: KeyedSubtree(
                            key: ValueKey(_surfaceGeneration),
                            child:
                                widget.surfaceBuilder?.call(
                                  context,
                                  widget.data,
                                  () => _finish(attempt, error: false),
                                  () => _finish(attempt, error: true),
                                ) ??
                                _NativeRouteMap(
                                  data: widget.data,
                                  countryOverlay: widget.countryOverlay,
                                  showCountries: widget.showCountries,
                                  controlsTop: controlsTop,
                                  fitPadding: widget.immersive ? 80 : 48,
                                  onReady: () => _finish(attempt, error: false),
                                  onError: () => _finish(attempt, error: true),
                                ),
                          ),
                        ),
                        if (!_ready)
                          const Positioned(
                            top: 0,
                            left: 0,
                            right: 0,
                            child: LinearProgressIndicator(
                              key: ValueKey('route-map-loading'),
                              semanticsLabel: 'Ładowanie mapy',
                            ),
                          ),
                        Positioned(
                          left: 8,
                          top: controlsTop,
                          child: _mapButton(
                            Icons.refresh,
                            'Przeładuj mapę',
                            _retry,
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ),
        if (!widget.immersive) ...[
          const SizedBox(height: 12),
          RouteMapLegend(data: widget.data),
          if (widget.showPointNames && widget.data.points.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(
                widget.data.points
                    .map((p) => '${p.orderIndex + 1}. ${p.name}')
                    .join(' → '),
                key: const ValueKey('route-map-points'),
                style: const TextStyle(fontSize: 12),
              ),
            ),
          const MapAttribution(),
        ],
      ],
    );
  }
}

class RouteMapLegend extends StatelessWidget {
  const RouteMapLegend({required this.data, super.key});
  final RouteMapData data;
  @override
  Widget build(BuildContext context) {
    final codes = data.legs.map((l) => l.transportCode).toSet();
    return Wrap(
      spacing: 16,
      runSpacing: 8,
      children: [
        for (final code in codes)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 20,
                height: 4,
                color: RouteTransportStyle.forCode(code).color,
              ),
              const SizedBox(width: 6),
              Flexible(child: Text(RouteTransportStyle.forCode(code).name)),
            ],
          ),
      ],
    );
  }
}

Widget _mapButton(IconData icon, String label, VoidCallback? onPressed) =>
    Material(
      color: AppColors.background,
      borderRadius: BorderRadius.circular(12),
      child: IconButton(
        tooltip: label,
        onPressed: onPressed,
        icon: Icon(icon, color: AppColors.accent),
      ),
    );

class _NativeRouteMap extends StatefulWidget {
  const _NativeRouteMap({
    required this.data,
    required this.onReady,
    required this.onError,
    required this.controlsTop,
    required this.fitPadding,
    required this.showCountries,
    this.countryOverlay,
  });
  final RouteMapData data;
  final VoidCallback onReady, onError;
  final double controlsTop, fitPadding;
  final bool showCountries;
  final CountryOverlayData? countryOverlay;
  @override
  State<_NativeRouteMap> createState() => _NativeRouteMapState();
}

class _NativeRouteMapState extends State<_NativeRouteMap> {
  final _cancel = CancelToken();
  ml.MapLibreMapController? _controller;
  String? _style;
  String? _labelLayer;
  bool _drawing = false, _painted = false, _syncing = false;
  bool _fitPending = true;
  bool _routePending = true, _overlayPending = true;
  int _dataRevision = 0;
  Timer? _resizeTimer;
  Size _size = const Size(300, 340);

  @override
  void initState() {
    super.initState();
    _prepare();
  }

  @override
  void didUpdateWidget(covariant _NativeRouteMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(widget.data, oldWidget.data)) {
      _fitPending = true;
      _routePending = true;
    }
    if (!identical(widget.countryOverlay, oldWidget.countryOverlay)) {
      _overlayPending = true;
    }
    if (!identical(widget.data, oldWidget.data) ||
        widget.showCountries != oldWidget.showCountries ||
        !identical(widget.countryOverlay, oldWidget.countryOverlay)) {
      _dataRevision++;
      _syncData();
    }
  }

  Future<void> _syncData() async {
    if (!_painted || _syncing || !mounted) return;
    _syncing = true;
    try {
      while (mounted) {
        final revision = _dataRevision;
        final data = widget.data;
        if (_routePending) {
          _routePending = false;
          if (!await _call(
            (c) => c.setGeoJsonSource('firefly-route', data.routeSource),
          )) {
            return;
          }
          if (!await _call(
            (c) => c.setGeoJsonSource('firefly-points', data.pointSource),
          )) {
            return;
          }
        }
        if (_overlayPending) {
          _overlayPending = false;
          if (!await _call(
            (c) => c.setGeoJsonSource(
              'firefly-countries',
              widget.countryOverlay?.source ?? CountryOverlayData.emptySource,
            ),
          )) {
            return;
          }
        }
        final countries = widget.showCountries;
        for (final layer in [
          'firefly-country-fill',
          'firefly-country-outline',
        ]) {
          if (!await _call((c) => c.setLayerVisibility(layer, countries))) {
            return;
          }
        }
        for (final layer in [
          'firefly-route-lines',
          'firefly-point-circles',
          'firefly-point-labels',
        ]) {
          if (!await _call((c) => c.setLayerVisibility(layer, !countries))) {
            return;
          }
        }
        if (revision != _dataRevision) continue;
        if (_fitPending) {
          _fitPending = false;
          await _fit();
        }
        if (!mounted) return;
        if (revision != _dataRevision) continue;
        setState(() {});
        widget.onReady();
        break;
      }
    } on Exception {
      if (mounted) widget.onError();
    } finally {
      _syncing = false;
    }
  }

  Future<void> _prepare() async {
    final http = Dio(
      BaseOptions(
        connectTimeout: const Duration(seconds: 10),
        receiveTimeout: const Duration(seconds: 10),
        followRedirects: false,
        headers: {'User-Agent': RouteMap.userAgent},
      ),
    );
    try {
      if (!kIsWeb &&
          defaultTargetPlatform != TargetPlatform.android &&
          defaultTargetPlatform != TargetPlatform.iOS) {
        throw UnsupportedError('Native maps require Android or iOS');
      }
      await ml.setHttpHeaders({'User-Agent': RouteMap.userAgent});
      if (!mounted) return;
      final response = await http.get<dynamic>(
        RouteMap.styleUrl,
        cancelToken: _cancel,
      );
      final style = response.data is String
          ? jsonDecode(response.data)
          : response.data;
      if (style is! Map ||
          style['version'] != 8 ||
          style['sources'] is! Map ||
          style['layers'] is! List) {
        throw const FormatException('Invalid map style');
      }
      _labelLayer = (style['layers'] as List)
          .whereType<Map>()
          .where((layer) => layer['type'] == 'symbol')
          .map((layer) => layer['id'])
          .whereType<String>()
          .firstOrNull;
      if (mounted) setState(() => _style = jsonEncode(style));
    } on Exception {
      if (mounted) widget.onError();
    } on UnsupportedError {
      if (mounted) widget.onError();
    } finally {
      http.close();
    }
  }

  Future<bool> _call(
    Future<void> Function(ml.MapLibreMapController) action,
  ) async {
    final controller = _controller;
    if (!mounted || controller == null) return false;
    await action(controller).timeout(const Duration(seconds: 10));
    return mounted && identical(controller, _controller);
  }

  Future<void> _draw() async {
    if (_drawing || _painted) return;
    _drawing = true;
    try {
      if (!await _call(
        (c) => c.addGeoJsonSource(
          'firefly-countries',
          CountryOverlayData.emptySource,
        ),
      )) {
        return;
      }
      if (!await _call(
        (c) => c.addFillLayer(
          'firefly-countries',
          'firefly-country-fill',
          const ml.FillLayerProperties(
            fillColor: CountryOverlayData.colorExpression,
            fillOpacity: 0.7,
          ),
          belowLayerId: _labelLayer,
        ),
      )) {
        return;
      }
      if (!await _call(
        (c) => c.addLineLayer(
          'firefly-countries',
          'firefly-country-outline',
          const ml.LineLayerProperties(
            lineColor: CountryOverlayData.colorExpression,
            lineWidth: 1.2,
          ),
          belowLayerId: _labelLayer,
        ),
      )) {
        return;
      }
      if (!await _call(
        (c) => c.addGeoJsonSource('firefly-route', widget.data.routeSource),
      )) {
        return;
      }
      if (!await _call(
        (c) => c.addLineLayer(
          'firefly-route',
          'firefly-route-lines',
          ml.LineLayerProperties(
            lineColor: RouteTransportStyle.colorExpression,
            lineWidth: 4.0,
            lineCap: 'round',
            lineJoin: 'round',
          ),
        ),
      )) {
        return;
      }
      if (!await _call(
        (c) => c.addGeoJsonSource('firefly-points', widget.data.pointSource),
      )) {
        return;
      }
      if (!await _call(
        (c) => c.addCircleLayer(
          'firefly-points',
          'firefly-point-circles',
          const ml.CircleLayerProperties(
            circleRadius: 12.0,
            circleColor: '#FDA428',
            circleStrokeWidth: 2.0,
            circleStrokeColor: '#1E1E1E',
          ),
        ),
      )) {
        return;
      }
      if (!await _call(
        (c) => c.addSymbolLayer(
          'firefly-points',
          'firefly-point-labels',
          const ml.SymbolLayerProperties(
            textField: ['get', 'label'],
            textSize: 12.0,
            textColor: '#1E1E1E',
            textFont: ['Noto Sans Regular'],
            textAllowOverlap: true,
            textIgnorePlacement: true,
          ),
        ),
      )) {
        return;
      }
      _painted = true;
      await _syncData();
    } on Exception {
      if (mounted) widget.onError();
    } finally {
      _drawing = false;
    }
  }

  Future<void> _fit() async {
    final bounds = widget.data.bounds;
    final center = bounds?.center ?? const RouteCoordinate(0, 0);
    await _call((c) async {
      await c.moveCamera(
        ml.CameraUpdate.newCameraPosition(
          ml.CameraPosition(
            target: ml.LatLng(center.latitude, center.longitude),
            zoom:
                bounds?.zoomFor(
                  _size.width,
                  _size.height,
                  padding: widget.fitPadding,
                ) ??
                0,
          ),
        ),
      );
    });
  }

  Future<void> _control(Future<void> Function() action) async {
    try {
      await action();
    } on Exception {
      if (mounted) widget.onError();
    }
  }

  @override
  void dispose() {
    _cancel.cancel();
    _resizeTimer?.cancel();
    _controller = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final size = Size(constraints.maxWidth, constraints.maxHeight);
      if (size != _size && _painted) {
        _resizeTimer?.cancel();
        _resizeTimer = Timer(const Duration(milliseconds: 150), () {
          if (mounted) _control(_fit);
        });
      }
      _size = size;
      final center = widget.data.bounds?.center ?? const RouteCoordinate(0, 0);
      return _style == null
          ? const SizedBox.expand()
          : Stack(
              children: [
                Positioned.fill(
                  child: ml.MapLibreMap(
                    styleString: _style!,
                    initialCameraPosition: ml.CameraPosition(
                      target: ml.LatLng(center.latitude, center.longitude),
                      zoom: widget.data.bounds == null ? 0 : 2,
                    ),
                    onMapCreated: (controller) {
                      if (mounted) _controller = controller;
                    },
                    onStyleLoadedCallback: _draw,
                    myLocationEnabled: false,
                    attributionEnabled: true,
                    attributionButtonColor: AppColors.text,
                    rotateGesturesEnabled: false,
                    tiltGesturesEnabled: false,
                    gestureRecognizers: {
                      Factory<OneSequenceGestureRecognizer>(
                        () => EagerGestureRecognizer(),
                      ),
                    },
                  ),
                ),
                Positioned(
                  top: widget.controlsTop,
                  right: 8,
                  child: Column(
                    children: [
                      _mapButton(
                        Icons.add,
                        'Przybliż mapę',
                        _painted
                            ? () => _control(() async {
                                await _call((c) async {
                                  await c.animateCamera(
                                    ml.CameraUpdate.zoomIn(),
                                  );
                                });
                              })
                            : null,
                      ),
                      const SizedBox(height: 4),
                      _mapButton(
                        Icons.remove,
                        'Oddal mapę',
                        _painted
                            ? () => _control(() async {
                                await _call((c) async {
                                  await c.animateCamera(
                                    ml.CameraUpdate.zoomOut(),
                                  );
                                });
                              })
                            : null,
                      ),
                      const SizedBox(height: 4),
                      _mapButton(
                        Icons.fit_screen,
                        'Dopasuj widok do trasy',
                        _painted ? () => _control(_fit) : null,
                      ),
                    ],
                  ),
                ),
              ],
            );
    },
  );
}

class MapAttribution extends StatelessWidget {
  const MapAttribution({super.key});
  Future<void> _open(BuildContext context, String url) async {
    var opened = false;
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
    if (!opened && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(url)));
    }
  }

  @override
  Widget build(BuildContext context) => Wrap(
    alignment: WrapAlignment.center,
    children: [
      for (final entry in const {
        'OpenFreeMap': 'https://openfreemap.org/',
        '© OpenMapTiles': 'https://www.openmaptiles.org/',
        '© OpenStreetMap contributors':
            'https://www.openstreetmap.org/copyright',
        'MapLibre': 'https://maplibre.org/',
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
