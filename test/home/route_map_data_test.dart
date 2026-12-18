import 'dart:convert';

import 'package:firefly_mobile/features/home/data/trip_route.dart';
import 'package:firefly_mobile/shared/maps/route_map_data.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/trip_stages_test_data.dart';

Map<String, dynamic> line(List<List<double>> coordinates) => {
  'type': 'LineString',
  'coordinates': coordinates,
};

Map<String, dynamic> collection(Map<String, dynamic> geometry) => {
  'type': 'FeatureCollection',
  'features': [
    {
      'type': 'Feature',
      'properties': {
        'fromStopIndex': 0,
        'toStopIndex': 1,
        'transportModeCode': 'plane',
      },
      'geometry': geometry,
    },
  ],
};

void main() {
  test(
    'API geometry string preserves road vertices and flight arcs verbatim',
    () {
      for (final mode in ['car', 'plane', 'train', 'other']) {
        final coordinates = [
          [13.405, 52.52],
          [14.2, 51.8],
          [16.3738, 48.2082],
        ];
        final featureCollection = collection(line(coordinates));
        (featureCollection['features'][0]['properties']
                as Map)['transportModeCode'] =
            mode;
        final json = jsonDecode(previewJson()) as Map<String, dynamic>;
        json['routeGeometry'] = jsonEncode(featureCollection);
        json['legs'][0]['geometry'] = line(coordinates);
        json['legs'][0]['transportModeCode'] = mode;
        final preview = TripRoutePreview.fromJson(json, stopCount: 2);
        final data = preview.toMapData(readyStops());
        expect(data.hasGeometry, isTrue);
        expect(data.legs.single.transportCode, mode);
        expect(data.routeSource['features'][0]['geometry']['coordinates'], [
          coordinates,
        ]);
        expect(data.pointSource['features'][0]['geometry']['coordinates'], [
          berlin.longitude,
          berlin.latitude,
        ]);
        expect(data.pointSource['features'][1]['properties']['label'], '2');
        expect(preview.distanceMeters, 680000);
        // Geometry remains a response-only value, never client-calculated save data.
        expect(
          TripStopDraft.serialize(readyStops()).first.containsKey('geometry'),
          isFalse,
        );
      }
    },
  );

  test(
    'MultiLineString keeps antimeridian split without joining separate lines',
    () {
      final geometry = {
        'type': 'MultiLineString',
        'coordinates': [
          [
            [179.0, 40.0],
            [180.0, 41.0],
          ],
          [
            [-180.0, 41.0],
            [-179.0, 42.0],
          ],
        ],
      };
      final data = RouteGeometryCollection.fromJson(collection(geometry));
      expect(data.legs.single.geometry.toJson(), geometry);
    },
  );

  test('missing geometry supports old responses and per-leg fallback', () {
    final json = jsonDecode(previewJson()) as Map<String, dynamic>;
    json.remove('routeGeometry');
    expect(
      TripRoutePreview.fromJson(
        json,
        stopCount: 2,
      ).toMapData(readyStops()).hasGeometry,
      isFalse,
    );
    json['legs'][0]['geometry'] = line([
      [13, 52],
      [16, 48],
    ]);
    expect(
      TripRoutePreview.fromJson(
        json,
        stopCount: 2,
      ).toMapData(readyStops()).hasGeometry,
      isTrue,
    );
    json['routeGeometry'] = {'type': 'FeatureCollection', 'features': []};
    expect(
      TripRoutePreview.fromJson(
        json,
        stopCount: 2,
      ).toMapData(readyStops()).hasGeometry,
      isFalse,
    );
  });

  test(
    'rejects malformed or oversized coordinates and unsupported geometries',
    () {
      for (final geometry in [
        line([
          [181, 50],
          [10, 50],
        ]),
        line([
          [10, 91],
          [10, 50],
        ]),
        line([
          [double.nan, 50],
          [10, 50],
        ]),
        line([
          [double.infinity, 50],
          [10, 50],
        ]),
        line([
          [10, 50],
        ]),
        {
          'type': 'Point',
          'coordinates': [10, 50],
        },
        {
          'type': 'LineString',
          'coordinates': [
            [1],
            [2],
          ],
        },
        line(List.filled(200001, [10, 50])),
      ]) {
        expect(
          () => RouteLineGeometry.fromJson(geometry),
          throwsFormatException,
        );
      }
    },
  );

  test('rejects malformed features and references outside preview stops', () {
    final good = collection(
      line([
        [13, 52],
        [16, 48],
      ]),
    );
    for (final mutation in [
      {'fromStopIndex': -1},
      {'toStopIndex': 3},
      {'transportModeCode': ''},
    ]) {
      final bad = jsonDecode(jsonEncode(good)) as Map<String, dynamic>;
      (bad['features'][0]['properties'] as Map).addAll(mutation);
      expect(
        () => RouteGeometryCollection.fromJson(bad),
        throwsFormatException,
      );
    }
    good['features'][0]['properties']['fromStopIndex'] = 1;
    good['features'][0]['properties']['toStopIndex'] = 2;
    final json = jsonDecode(previewJson()) as Map<String, dynamic>;
    json['routeGeometry'] = good;
    expect(
      () => TripRoutePreview.fromJson(json, stopCount: 2),
      throwsFormatException,
    );
    expect(
      () => RouteGeometryCollection.fromJson('invalid'),
      throwsFormatException,
    );
  });

  test(
    'bounds fit the narrow interval across the date line and all vertices',
    () {
      final bounds = RouteMapBounds.fromCoordinates([
        const RouteCoordinate(179, 30),
        const RouteCoordinate(-179, 50),
      ]);
      expect(bounds.east - bounds.west, closeTo(2, 0.00001));
      expect(bounds.center.longitude.abs(), 180);
      expect(bounds.center.latitude, inInclusiveRange(30, 50));
      expect(bounds.zoomFor(400, 400), inInclusiveRange(0, 14));
      expect(bounds.zoomFor(400, 400), lessThan(bounds.zoomFor(800, 800)));
      final data = RouteMapData(
        legs: [
          RouteMapLeg(
            fromIndex: 0,
            toIndex: 1,
            transportCode: 'plane',
            geometry: RouteLineGeometry.fromJson(
              line([
                [10, 20],
                [30, 80],
                [40, 30],
              ]),
            ),
          ),
        ],
        points: [],
      );
      expect(data.bounds!.north, 80);
    },
  );

  test(
    'coincident points, poles and tiny viewports produce finite camera values',
    () {
      for (final latitude in [0.0, -90.0, 90.0]) {
        final bounds = RouteMapBounds.fromCoordinates([
          RouteCoordinate(15, latitude),
          RouteCoordinate(15, latitude),
        ]);
        expect(bounds.center.latitude.isFinite, isTrue);
        expect(bounds.center.latitude.abs(), lessThanOrEqualTo(85.052));
        expect(bounds.zoomFor(1, 1), 14);
      }
      expect(RouteMapData(legs: [], points: []).bounds, isNull);
    },
  );
}
