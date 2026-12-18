import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

typedef CountryBoundariesLoader = Future<CountryBoundaries> Function();

class CountryOverlayData {
  CountryOverlayData(this.source, Iterable<String> missingCodes)
    : missingCodes = Set.unmodifiable(missingCodes);
  final Map<String, dynamic> source;
  final Set<String> missingCodes;

  static const visited = '#FDA428', transit = '#5BC0EB';
  static const emptySource = <String, dynamic>{
    'type': 'FeatureCollection',
    'features': <dynamic>[],
  };
  static const colorExpression = <dynamic>[
    'case',
    ['get', 'transit'],
    transit,
    visited,
  ];
}

class CountryBoundaries {
  CountryBoundaries._(this._features);
  final Map<String, List<Map<String, dynamic>>> _features;
  Set<String> get codes => Set.unmodifiable(_features.keys);
  static Future<CountryBoundaries>? _cached;

  static Future<CountryBoundaries> load() => _cached ??= _load();

  static Future<CountryBoundaries> _load() async {
    try {
      final bytes = await rootBundle.load('assets/maps/countries.geojson.gz');
      return await compute(
        decode,
        bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
      );
    } catch (_) {
      _cached = null;
      rethrow;
    }
  }

  static CountryBoundaries decode(Uint8List bytes) =>
      CountryBoundaries.fromJson(jsonDecode(utf8.decode(gzip.decode(bytes))));

  factory CountryBoundaries.fromJson(dynamic root) {
    if (root is! Map ||
        root['type'] != 'FeatureCollection' ||
        root['version'] != 'Natural Earth 5.1.2' ||
        root['features'] is! List ||
        (root['features'] as List).isEmpty) {
      throw const FormatException('Invalid country boundaries');
    }
    final grouped = <String, List<Map<String, dynamic>>>{};
    final ids = <String>{};
    for (final feature in root['features']) {
      if (feature is! Map<String, dynamic> ||
          feature['type'] != 'Feature' ||
          feature['properties'] is! Map ||
          feature['geometry'] is! Map ||
          feature['id'] is! String ||
          !ids.add(feature['id'])) {
        throw const FormatException('Invalid country feature');
      }
      final code = feature['properties']['code'];
      if (code is! String || !RegExp(r'^[A-Z]{2}$').hasMatch(code)) {
        throw const FormatException('Invalid country ISO code');
      }
      final geometry = feature['geometry'];
      final polygons = switch (geometry['type']) {
        'Polygon' => [geometry['coordinates']],
        'MultiPolygon' => geometry['coordinates'],
        _ => throw const FormatException('Invalid country geometry'),
      };
      if (polygons is! List || polygons.isEmpty) {
        throw const FormatException('Missing country polygons');
      }
      for (final polygon in polygons) {
        if (polygon is! List || polygon.isEmpty) {
          throw const FormatException('Missing country rings');
        }
        for (final ring in polygon) {
          if (ring is! List || ring.length < 4) {
            throw const FormatException('Invalid country ring');
          }
          for (final point in ring) {
            if (point is! List ||
                point.length != 2 ||
                point[0] is! num ||
                point[1] is! num ||
                !(point[0] as num).isFinite ||
                !(point[1] as num).isFinite ||
                (point[0] as num).abs() > 180 ||
                (point[1] as num).abs() > 90) {
              throw const FormatException('Invalid country coordinate');
            }
          }
          if (ring.first[0] != ring.last[0] || ring.first[1] != ring.last[1]) {
            throw const FormatException('Unclosed country ring');
          }
        }
      }
      grouped.putIfAbsent(code, () => []).add(feature);
    }
    return CountryBoundaries._(grouped);
  }

  CountryOverlayData select(Map<String, bool> transitByCode) {
    final statuses = <String, bool>{};
    for (final entry in transitByCode.entries) {
      final code = entry.key.toUpperCase();
      statuses[code] = entry.value && (statuses[code] ?? true);
    }
    return CountryOverlayData({
      'type': 'FeatureCollection',
      'features': [
        for (final entry in statuses.entries)
          for (final feature
              in _features[entry.key] ?? <Map<String, dynamic>>[])
            {
              ...feature,
              'properties': {'code': entry.key, 'transit': entry.value},
            },
      ],
    }, statuses.keys.where((code) => !_features.containsKey(code)));
  }
}
