import 'dart:convert';
import 'dart:math' as math;

class RouteCoordinate {
  const RouteCoordinate(this.longitude, this.latitude);
  final double longitude, latitude;

  factory RouteCoordinate.fromJson(dynamic value) {
    if (value is! List ||
        value.length < 2 ||
        value[0] is! num ||
        value[1] is! num) {
      throw const FormatException('Invalid route coordinate');
    }
    final lon = (value[0] as num).toDouble(),
        lat = (value[1] as num).toDouble();
    if (!lon.isFinite || !lat.isFinite || lon.abs() > 180 || lat.abs() > 90) {
      throw const FormatException('Invalid WGS84 coordinate');
    }
    return RouteCoordinate(lon, lat);
  }

  List<double> toJson() => [longitude, latitude];
}

class RouteLineGeometry {
  RouteLineGeometry(List<List<RouteCoordinate>> lines)
    : lines = List.unmodifiable(
        lines.map((line) => List<RouteCoordinate>.unmodifiable(line)),
      );
  final List<List<RouteCoordinate>> lines;

  factory RouteLineGeometry.fromJson(dynamic value) {
    if (value is! Map<String, dynamic>) {
      throw const FormatException('Invalid line geometry');
    }
    final raw = switch (value['type']) {
      'LineString' => [value['coordinates']],
      'MultiLineString' => value['coordinates'],
      _ => throw const FormatException(
        'Expected LineString or MultiLineString',
      ),
    };
    if (raw is! List) throw const FormatException('Invalid line coordinates');
    var count = 0;
    final lines = <List<RouteCoordinate>>[];
    for (final line in raw) {
      if (line is! List || line.length < 2) {
        throw const FormatException('Invalid route line');
      }
      count += line.length;
      if (count > 200000) {
        throw const FormatException('Route geometry too large');
      }
      lines.add(line.map(RouteCoordinate.fromJson).toList());
    }
    return RouteLineGeometry(lines);
  }

  Map<String, dynamic> toJson() => {
    'type': 'MultiLineString',
    'coordinates': [
      for (final line in lines) [for (final point in line) point.toJson()],
    ],
  };
}

class RouteMapLeg {
  const RouteMapLeg({
    required this.fromIndex,
    required this.toIndex,
    required this.transportCode,
    required this.geometry,
    this.featureId,
    this.tripId,
  });
  final int fromIndex, toIndex;
  final String transportCode;
  final RouteLineGeometry geometry;
  final String? featureId, tripId;

  Map<String, dynamic> toFeature() => {
    'type': 'Feature',
    if (featureId != null) 'id': featureId,
    'properties': {
      if (tripId != null) 'tripId': tripId,
      'fromStopIndex': fromIndex,
      'toStopIndex': toIndex,
      'transportModeCode': transportCode,
    },
    'geometry': geometry.toJson(),
  };
}

class RouteGeometryCollection {
  RouteGeometryCollection(List<RouteMapLeg> legs)
    : legs = List.unmodifiable(legs);
  final List<RouteMapLeg> legs;

  factory RouteGeometryCollection.fromJson(dynamic value) {
    final root = value is String ? jsonDecode(value) : value;
    if (root is! Map<String, dynamic> ||
        root['type'] != 'FeatureCollection' ||
        root['features'] is! List) {
      throw const FormatException('Expected route FeatureCollection');
    }
    final features = root['features'] as List;
    if (features.length > 50) {
      throw const FormatException('Too many route legs');
    }
    final legs = <RouteMapLeg>[];
    var coordinateCount = 0;
    for (final feature in features) {
      if (feature is! Map<String, dynamic> ||
          feature['type'] != 'Feature' ||
          feature['properties'] is! Map<String, dynamic>) {
        throw const FormatException('Invalid route feature');
      }
      final properties = feature['properties'] as Map<String, dynamic>;
      final from = properties['fromStopIndex'],
          to = properties['toStopIndex'],
          mode = properties['transportModeCode'];
      if (from is! int ||
          to is! int ||
          from < 0 ||
          to != from + 1 ||
          mode is! String ||
          mode.trim().isEmpty) {
        throw const FormatException('Invalid route leg properties');
      }
      final geometry = RouteLineGeometry.fromJson(feature['geometry']);
      coordinateCount += geometry.lines.fold(
        0,
        (sum, line) => sum + line.length,
      );
      if (coordinateCount > 200000) {
        throw const FormatException('Route geometry too large');
      }
      legs.add(
        RouteMapLeg(
          fromIndex: from,
          toIndex: to,
          transportCode: mode,
          geometry: geometry,
        ),
      );
    }
    return RouteGeometryCollection(legs);
  }
}

class RouteMapPoint {
  const RouteMapPoint({
    required this.position,
    required this.name,
    required this.orderIndex,
    this.featureId,
    this.tripId,
    this.stopId,
  });
  final RouteCoordinate position;
  final String name;
  final int orderIndex;
  final String? featureId, tripId, stopId;
}

class RouteMapData {
  RouteMapData({
    required List<RouteMapLeg> legs,
    required List<RouteMapPoint> points,
  }) : legs = List.unmodifiable(legs),
       points = List.unmodifiable(points);
  final List<RouteMapLeg> legs;
  final List<RouteMapPoint> points;
  bool get hasGeometry => legs.any((leg) => leg.geometry.lines.isNotEmpty);

  Map<String, dynamic> get routeSource => {
    'type': 'FeatureCollection',
    'features': [for (final leg in legs) leg.toFeature()],
  };
  Map<String, dynamic> get pointSource => {
    'type': 'FeatureCollection',
    'features': [
      for (final point in points)
        {
          'type': 'Feature',
          'id': point.featureId ?? point.orderIndex,
          'properties': {
            if (point.tripId != null) 'tripId': point.tripId,
            if (point.stopId != null) 'stopId': point.stopId,
            'label': '${point.orderIndex + 1}',
            'name': point.name,
          },
          'geometry': {'type': 'Point', 'coordinates': point.position.toJson()},
        },
    ],
  };

  late final RouteMapBounds? bounds = _bounds();
  RouteMapBounds? _bounds() {
    final coordinates = [
      for (final leg in legs)
        for (final line in leg.geometry.lines) ...line,
      for (final point in points) point.position,
    ];
    return coordinates.isEmpty
        ? null
        : RouteMapBounds.fromCoordinates(coordinates);
  }
}

class RouteMapBounds {
  const RouteMapBounds(this.west, this.east, this.south, this.north);
  final double west, east, south, north;

  factory RouteMapBounds.fromCoordinates(List<RouteCoordinate> coordinates) {
    final longitudes =
        coordinates.map((p) => (p.longitude + 360) % 360).toSet().toList()
          ..sort();
    var gap = -1.0, start = longitudes.first;
    for (var i = 0; i < longitudes.length; i++) {
      final next = i + 1 < longitudes.length
          ? longitudes[i + 1]
          : longitudes.first + 360;
      if (next - longitudes[i] > gap) {
        gap = next - longitudes[i];
        start = next % 360;
      }
    }
    final west = start > 180 ? start - 360 : start;
    return RouteMapBounds(
      west,
      west + 360 - gap,
      coordinates.map((p) => p.latitude).reduce(math.min),
      coordinates.map((p) => p.latitude).reduce(math.max),
    );
  }

  RouteCoordinate get center => RouteCoordinate(
    (west + (east - west) / 2 + 180) % 360 - 180,
    math.atan(_sinh((_mercator(north) + _mercator(south)) / 2)) * 180 / math.pi,
  );

  double zoomFor(double width, double height, {double padding = 48}) {
    final horizontal = (east - west) / 360;
    final vertical =
        (_mercator(north) - _mercator(south)).abs() / (2 * math.pi);
    final x = horizontal < 1e-10
        ? 14.0
        : math.log(math.max(1, width - padding * 2) / (512 * horizontal)) /
              math.ln2;
    final y = vertical < 1e-10
        ? 14.0
        : math.log(math.max(1, height - padding * 2) / (512 * vertical)) /
              math.ln2;
    return math.min(x, y).clamp(0, 14).toDouble();
  }

  static double _mercator(double latitude) {
    final angle = latitude.clamp(-85.05112878, 85.05112878) * math.pi / 180;
    return math.log(math.tan(math.pi / 4 + angle / 2));
  }

  static double _sinh(double x) => (math.exp(x) - math.exp(-x)) / 2;
}
