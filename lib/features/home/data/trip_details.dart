import '../../../shared/maps/route_map_data.dart';
import 'trip.dart';

class TripDetails {
  TripDetails._({
    required this.summary,
    required this.description,
    required this.stops,
    required this.countries,
    required this.totalDistanceMeters,
    required this.totalDurationSeconds,
    required this.routeGeometry,
    required this.geometryInvalid,
    required this.routingAttribution,
    required this.createdAt,
    required this.updatedAt,
  });

  final Trip summary;
  String get id => summary.id;
  String get title => summary.title;
  String get dateLabel => summary.dateLabel;
  DateTime? get startDate => summary.startDate;
  DateTime? get endDate => summary.endDate;
  final String? description, routingAttribution;
  final DateTime? createdAt, updatedAt;
  final double? totalDistanceMeters;
  final int? totalDurationSeconds;
  final List<TripStopDetails> stops;
  final List<TripCountryDetails> countries;
  final RouteGeometryCollection? routeGeometry;
  final bool geometryInvalid;

  late final mapData = RouteMapData(
    legs: routeGeometry?.legs ?? [],
    points: [
      for (var i = 0; i < stops.length; i++)
        RouteMapPoint(
          position: stops[i].position,
          name: stops[i].name,
          orderIndex: i,
        ),
    ],
  );

  factory TripDetails.fromJson(dynamic value) {
    final map = _object(value);
    final summary = Trip.fromJson(map);
    if (map['stops'] is! List || (map['stops'] as List).length > 50) {
      throw const FormatException('Invalid trip stops');
    }
    final stops = (map['stops'] as List).map(TripStopDetails.fromJson).toList()
      ..sort((a, b) => a.orderIndex.compareTo(b.orderIndex));
    if (stops.map((s) => s.orderIndex).toSet().length != stops.length ||
        stops.map((s) => s.id.toLowerCase()).toSet().length != stops.length) {
      throw const FormatException('Duplicate trip stops');
    }
    RouteGeometryCollection? geometry;
    var invalid = false;
    final raw = map['routeGeometry'];
    if (raw != null && raw != '') {
      try {
        geometry = RouteGeometryCollection.fromJson(raw);
        if (geometry.legs.any((l) => l.toIndex >= stops.length)) {
          throw const FormatException('Invalid geometry stop index');
        }
      } on FormatException {
        geometry = null;
        invalid = true;
      }
    }
    return TripDetails._(
      summary: summary,
      description: _text(map['description']),
      stops: List.unmodifiable(stops),
      countries: List.unmodifiable(
        (map['countries'] as List).map(TripCountryDetails.fromJson),
      ),
      totalDistanceMeters: _distance(map['totalDistanceMeters']),
      totalDurationSeconds: _duration(map['totalDurationSeconds']),
      routeGeometry: geometry,
      geometryInvalid: invalid,
      routingAttribution: _text(map['routingAttribution']),
      createdAt: _timestamp(map['createdAt']),
      updatedAt: _timestamp(map['updatedAt']),
    );
  }
}

class TripStopDetails {
  const TripStopDetails({
    required this.id,
    required this.orderIndex,
    required this.name,
    required this.position,
    this.description,
    this.locationName,
    this.countryCode,
    this.countryName,
    this.externalPlaceId,
    this.arrivalDate,
    this.departureDate,
    this.transportModeId,
    this.transportModeCode,
    this.transportModeName,
    this.distanceFromPreviousMeters,
    this.durationFromPreviousSeconds,
  });
  final String id, name;
  final int orderIndex;
  final RouteCoordinate position;
  double get latitude => position.latitude;
  double get longitude => position.longitude;
  final String? description,
      locationName,
      countryCode,
      countryName,
      externalPlaceId;
  final String? transportModeId, transportModeCode, transportModeName;
  final DateTime? arrivalDate, departureDate;
  final double? distanceFromPreviousMeters;
  final int? durationFromPreviousSeconds;

  factory TripStopDetails.fromJson(dynamic value) {
    final map = _object(value);
    final id = _text(map['id']), name = _text(map['name']);
    final index = map['orderIndex'];
    final transportId = _text(map['transportModeId']);
    final countryCode = _text(map['countryCode']);
    if (id == null ||
        !Trip.isValidId(id) ||
        name == null ||
        name.trim().isEmpty ||
        index is! int ||
        index < 0 ||
        (transportId != null && !Trip.isValidId(transportId)) ||
        (countryCode != null &&
            !RegExp(r'^[A-Za-z]{2}$').hasMatch(countryCode))) {
      throw const FormatException('Invalid trip stop');
    }
    return TripStopDetails(
      id: id,
      orderIndex: index,
      name: name,
      position: RouteCoordinate.fromJson([map['longitude'], map['latitude']]),
      description: _text(map['description']),
      locationName: _text(map['locationName']),
      countryCode: countryCode,
      countryName: _text(map['countryName']),
      externalPlaceId: _text(map['externalPlaceId']),
      arrivalDate: _timestamp(map['arrivalDate']),
      departureDate: _timestamp(map['departureDate']),
      transportModeId: transportId,
      transportModeCode: _text(map['transportModeCode']),
      transportModeName: _text(map['transportModeName']),
      distanceFromPreviousMeters: _distance(map['distanceFromPreviousMeters']),
      durationFromPreviousSeconds: _duration(
        map['durationFromPreviousSeconds'],
      ),
    );
  }
}

class TripCountryDetails {
  const TripCountryDetails(this.code, this.name, this.isTransitOnly);
  final String code;
  final String? name;
  final bool isTransitOnly;
  factory TripCountryDetails.fromJson(dynamic value) {
    final map = _object(value);
    final code = _text(map['countryCode']);
    if (code == null ||
        !RegExp(r'^[A-Za-z]{2}$').hasMatch(code) ||
        map['isTransitOnly'] is! bool) {
      throw const FormatException('Invalid trip country');
    }
    return TripCountryDetails(
      code,
      _text(map['countryName']),
      map['isTransitOnly'],
    );
  }
}

Map<String, dynamic> _object(dynamic value) =>
    value is Map<String, dynamic> ? value : throw const FormatException();
String? _text(dynamic value) => value == null || value is String
    ? value as String?
    : throw const FormatException();
double? _distance(dynamic value) {
  if (value == null) return null;
  if (value is! num || !value.isFinite || value < 0) {
    throw const FormatException();
  }
  return value.toDouble();
}

int? _duration(dynamic value) {
  if (value == null) return null;
  if (value is! int || value < 0) throw const FormatException();
  return value;
}

DateTime? _timestamp(dynamic value) {
  if (value == null) return null;
  if (value is! String) throw const FormatException();
  return DateTime.parse(value);
}
