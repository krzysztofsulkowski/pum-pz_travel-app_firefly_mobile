import 'dart:convert';

import 'package:firefly_mobile/features/home/data/trip_details.dart';
import 'package:firefly_mobile/features/map/data/global_map_data.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/global_map_test_data.dart';

void main() {
  test('dynamic years span a trip range; partial dates work and undated trips are All-only', () {
    final collection = GlobalMapCollection([
      TripDetails.fromJson(globalTrip(1, year: 2025, endYear: 2026)),
      TripDetails.fromJson(globalTrip(2, year: null, endYear: 2024)),
      TripDetails.fromJson(globalTrip(3, year: null)),
      TripDetails.fromJson(globalTrip(4, year: 2023)..['endDate'] = null),
    ]);
    expect(collection.years, [2026, 2025, 2024, 2023]);
    expect(collection.select(2025).trips.map((t) => t.title), ['Podróż 1']);
    expect(collection.select(2026).trips.map((t) => t.title), ['Podróż 1']);
    expect(collection.select(2024).trips.map((t) => t.title), ['Podróż 2']);
    expect(collection.select(2023).trips.map((t) => t.title), ['Podróż 4']);
    expect(collection.select(null).trips, hasLength(4));
    expect(collection.select(2000).trips, isEmpty);
    expect(identical(collection.select(2025), collection.select(2025)), isTrue);
    expect(
      identical(collection.select(null).map, collection.select(null).map),
      isTrue,
    );
  });
  test('same stop IDs, names and coordinates in different trips produce unique stable feature IDs', () {
    final first = TripDetails.fromJson(globalTrip(1)),
        second = TripDetails.fromJson(globalTrip(2));
    final collection = GlobalMapCollection([first, second]);
    final data = collection.select(null).map;
    final points = data.pointSource['features'] as List;
    final lines = data.routeSource['features'] as List;
    expect(points, hasLength(4));
    expect(points.map((p) => p['id']).toSet(), hasLength(4));
    expect(lines.map((p) => p['id']).toSet(), hasLength(2));
    expect(points.first['properties']['tripId'], first.id);
    expect(points.first['properties']['stopId'], first.stops.first.id);
    expect(points.first['properties']['label'], '1');
    expect(points[2]['properties']['label'], '1');
    final expected = jsonDecode(globalTrip(1)['routeGeometry']);
    expect(lines.first['geometry'], expected['features'][0]['geometry']);
    expect(lines.first['properties']['transportModeCode'], 'car');
    expect(data.bounds, isNotNull);
    expect(identical(data.bounds, data.bounds), isTrue);
  });
  test('retains countries for a future layer, distinguishing visited from transit without coloring', () {
    final a = globalTrip(1)
      ..['countries'] = [
        {'countryCode': 'DE', 'countryName': 'Niemcy', 'isTransitOnly': true},
      ];
    final b = globalTrip(2)
      ..['countries'] = [
        {'countryCode': 'DE', 'countryName': null, 'isTransitOnly': false},
        {'countryCode': 'CZ', 'countryName': 'Czechy', 'isTransitOnly': true},
      ];
    final selected = GlobalMapCollection([
      TripDetails.fromJson(a),
      TripDetails.fromJson(b),
    ]).select(null);
    expect(selected.countries.map((c) => c.code), ['CZ', 'DE']);
    expect(selected.countries[0].isTransitOnly, isTrue);
    expect(selected.countries[1].isTransitOnly, isFalse);
    expect(selected.countries[1].name, 'Niemcy');
    expect(
      selected.map.routeSource['features'].every(
        (f) => f['geometry']['type'] == 'MultiLineString',
      ),
      isTrue,
    );
  });
  test('missing or malformed geometry keeps points and trips while reporting unavailable routes', () {
    final missing = globalTrip(1)..['routeGeometry'] = null;
    final bad = globalTrip(2)..['routeGeometry'] = 'bad';
    final empty = globalTrip(3, count: 0);
    final selected = GlobalMapCollection(
      [missing, bad, empty].map(TripDetails.fromJson),
    ).select(null);
    expect(selected.trips, hasLength(3));
    expect(selected.map.legs, isEmpty);
    expect(selected.map.points, hasLength(4));
    expect(selected.missingGeometryCount, 2);
    expect(GlobalMapCollection([]).select(null).map.bounds, isNull);
  });
}
