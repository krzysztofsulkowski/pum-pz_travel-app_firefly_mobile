import '../../../shared/maps/route_map_data.dart';
import 'trip_details.dart';

class PlaceSuggestion {
  const PlaceSuggestion({
    required this.name,
    required this.formatted,
    required this.latitude,
    required this.longitude,
    required this.countryCode,
    required this.countryName,
    this.externalPlaceId,
  });

  final String name, formatted, countryCode, countryName;
  final String? externalPlaceId;
  final double latitude, longitude;

  (String?, double, double, String, String) get identity =>
      (externalPlaceId, latitude, longitude, countryCode, formatted);

  factory PlaceSuggestion.fromJson(dynamic value) {
    final map = _map(value);
    final lat = _number(map['latitude']), lon = _number(map['longitude']);
    final code = _text(map['countryCode']);
    final name = _text(map['name']);
    if (lat.abs() > 90 ||
        lon.abs() > 180 ||
        !RegExp(r'^[A-Za-z]{2}$').hasMatch(code) ||
        name.length > 150) {
      throw const FormatException();
    }
    final id = map['externalPlaceId'];
    if (id != null && (id is! String || id.length > 200)) {
      throw const FormatException();
    }
    return PlaceSuggestion(
      name: name,
      formatted: _text(map['formatted']),
      latitude: lat,
      longitude: lon,
      countryCode: code.toUpperCase(),
      countryName: _text(map['countryName']),
      externalPlaceId: id as String?,
    );
  }
}

class TransportMode {
  const TransportMode({
    required this.id,
    required this.code,
    required this.name,
  });
  final String id, code, name;

  factory TransportMode.fromJson(dynamic value) {
    final map = _map(value);
    final id = _text(map['id']);
    if (!RegExp(
      r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
    ).hasMatch(id)) {
      throw const FormatException();
    }
    return TransportMode(
      id: id,
      code: _text(map['code']),
      name: _text(map['name']),
    );
  }
}

class TripStopDraft {
  const TripStopDraft({
    required this.localId,
    this.place,
    this.transport,
    this.query = '',
    this.original,
  });
  final int localId;
  final String query;
  final PlaceSuggestion? place;
  final TransportMode? transport;
  final TripStopDetails? original;

  factory TripStopDraft.fromDetails(TripStopDetails stop, int localId) =>
      TripStopDraft(
        localId: localId,
        original: stop,
        query: stop.name,
        place: PlaceSuggestion(
          name: stop.name,
          formatted: stop.locationName ?? stop.name,
          latitude: stop.latitude,
          longitude: stop.longitude,
          countryCode: stop.countryCode ?? '',
          countryName: stop.countryName ?? '',
          externalPlaceId: stop.externalPlaceId,
        ),
        transport: stop.transportModeId == null
            ? null
            : TransportMode(
                id: stop.transportModeId!,
                code: stop.transportModeCode ?? 'other',
                name: stop.transportModeName ?? 'Inny',
              ),
      );

  TripStopDraft copyWith({
    PlaceSuggestion? place,
    bool clearPlace = false,
    TransportMode? transport,
    bool clearTransport = false,
    String? query,
  }) => TripStopDraft(
    localId: localId,
    original: original,
    query: query ?? this.query,
    place: clearPlace ? null : place ?? this.place,
    transport: clearTransport ? null : transport ?? this.transport,
  );

  Map<String, dynamic> toJson({required bool first}) {
    final location = place!;
    final saved = original;
    final unchanged =
        saved != null &&
        saved.name == location.name &&
        saved.latitude == location.latitude &&
        saved.longitude == location.longitude &&
        saved.externalPlaceId == location.externalPlaceId &&
        (saved.locationName ?? saved.name) == location.formatted;
    return {
      if (saved != null) 'id': saved.id,
      'name': location.name,
      'locationName': unchanged
          ? saved.locationName
          : location.formatted.length > 250
          ? location.formatted.substring(0, 250)
          : location.formatted,
      'latitude': location.latitude,
      'longitude': location.longitude,
      'externalPlaceId': location.externalPlaceId,
      'transportModeId': first ? null : transport!.id,
      if (saved != null) ...{
        'description': saved.description,
        'arrivalDate': saved.arrivalDate?.toIso8601String(),
        'departureDate': saved.departureDate?.toIso8601String(),
        'countryCode': unchanged
            ? saved.countryCode
            : location.countryCode.isEmpty
            ? null
            : location.countryCode,
        'countryName': unchanged
            ? saved.countryName
            : location.countryName.isEmpty
            ? null
            : location.countryName,
      },
    };
  }

  static String? validate(
    List<TripStopDraft> stops, {
    bool allowEmpty = false,
  }) {
    if (allowEmpty && stops.isEmpty) return null;
    if (stops.length < 2) return 'Dodaj co najmniej dwa punkty podróży.';
    if (stops.length > 50) return 'Podróż może mieć maksymalnie 50 punktów.';
    if (stops.any((s) => s.place == null)) {
      return 'Wybierz każdą miejscowość z listy podpowiedzi.';
    }
    if (stops.skip(1).any((s) => s.transport == null)) {
      return 'Wybierz środek transportu dla każdego odcinka.';
    }
    return null;
  }

  static List<Map<String, dynamic>> serialize(List<TripStopDraft> stops) => [
    for (var i = 0; i < stops.length; i++) stops[i].toJson(first: i == 0),
  ];
}

class RouteLegPreview {
  const RouteLegPreview(
    this.fromIndex,
    this.toIndex,
    this.distanceMeters, {
    this.transportModeCode = 'other',
    this.geometry,
  });
  final int fromIndex, toIndex;
  final double distanceMeters;
  final String transportModeCode;
  final RouteLineGeometry? geometry;
}

class TripRoutePreview {
  const TripRoutePreview({
    required this.distanceMeters,
    required this.legs,
    required this.warnings,
    required this.attribution,
    this.routeGeometry,
  });
  final double distanceMeters;
  final List<RouteLegPreview> legs;
  final List<String> warnings;
  final String attribution;
  final RouteGeometryCollection? routeGeometry;

  RouteMapData toMapData(List<TripStopDraft> stops) => RouteMapData(
    legs:
        routeGeometry?.legs ??
        [
          for (final leg in legs)
            if (leg.geometry != null)
              RouteMapLeg(
                fromIndex: leg.fromIndex,
                toIndex: leg.toIndex,
                transportCode: leg.transportModeCode,
                geometry: leg.geometry!,
              ),
        ],
    points: [
      for (var i = 0; i < stops.length; i++)
        if (stops[i].place case final place?)
          RouteMapPoint(
            position: RouteCoordinate(place.longitude, place.latitude),
            name: place.name,
            orderIndex: i,
          ),
    ],
  );

  factory TripRoutePreview.fromJson(dynamic value, {required int stopCount}) {
    final map = _map(value);
    final rawLegs = map['legs'],
        rawStops = map['stops'],
        warnings = map['warnings'];
    if (rawLegs is! List ||
        rawLegs.length != stopCount - 1 ||
        rawStops is! List ||
        rawStops.length != stopCount ||
        warnings is! List ||
        warnings.any((w) => w is! String)) {
      throw const FormatException();
    }
    final legs = <RouteLegPreview>[];
    for (var i = 0; i < rawLegs.length; i++) {
      final leg = _map(rawLegs[i]);
      if (leg['fromStopIndex'] != i || leg['toStopIndex'] != i + 1) {
        throw const FormatException();
      }
      legs.add(
        RouteLegPreview(
          i,
          i + 1,
          _number(leg['distanceMeters'], positive: true),
          transportModeCode: leg['transportModeCode'] == null
              ? 'other'
              : _text(leg['transportModeCode']),
          geometry: leg['geometry'] == null
              ? null
              : RouteLineGeometry.fromJson(leg['geometry']),
        ),
      );
    }
    final rawGeometry = map['routeGeometry'];
    final geometry = rawGeometry == null || rawGeometry == ''
        ? null
        : RouteGeometryCollection.fromJson(rawGeometry);
    if (geometry != null &&
        geometry.legs.any((leg) => leg.toIndex >= stopCount)) {
      throw const FormatException('Route geometry references an unknown stop');
    }
    return TripRoutePreview(
      distanceMeters: _number(map['totalDistanceMeters'], positive: true),
      legs: List.unmodifiable(legs),
      warnings: List<String>.from(warnings),
      attribution: _text(map['attribution']),
      routeGeometry: geometry,
    );
  }
}

Map<String, dynamic> _map(dynamic value) =>
    value is Map<String, dynamic> ? value : throw const FormatException();
String _text(dynamic value) => value is String && value.trim().isNotEmpty
    ? value
    : throw const FormatException();
double _number(dynamic value, {bool positive = false}) {
  if (value is! num || !value.isFinite || (positive && value < 0)) {
    throw const FormatException();
  }
  return value.toDouble();
}
