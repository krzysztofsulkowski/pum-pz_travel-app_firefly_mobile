import 'dart:io';
import 'dart:convert';

import 'package:firefly_mobile/shared/maps/country_boundaries.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/country_boundaries_test_data.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('production asset loader decodes in an isolate and shares the cached dataset', () async {
    final first = CountryBoundaries.load();
    final second = CountryBoundaries.load();
    expect(second, same(first));
    final data = await first;
    expect(data.codes, hasLength(239));
    expect(await CountryBoundaries.load(), same(data));
  });
  test('bundled Natural Earth dataset validates all rings and retains small territories', () {
    final bytes = File('assets/maps/countries.geojson.gz').readAsBytesSync();
    final boundaries = CountryBoundaries.decode(bytes);
    expect(bytes.length, lessThan(1700000));
    expect(boundaries.codes, hasLength(239));
    expect(
      boundaries.codes,
      containsAll(['PL', 'DE', 'CY', 'SO', 'CU', 'VA', 'SM', 'MC', 'FJ', 'RU']),
    );
    final all = boundaries.select({
      for (final code in boundaries.codes) code: false,
    });
    final features = all.source['features'] as List;
    expect(features, hasLength(251));
    expect(features.map((f) => f['id']).toSet(), hasLength(251));
    expect(all.missingCodes, isEmpty);
    expect(
      features.any((f) => f['geometry']['type'] == 'MultiPolygon'),
      isTrue,
    );
  });

  test(
    'selects only API codes and keeps every mapped territory with distinct IDs',
    () {
      final data = CountryBoundaries.fromJson(boundaryFixture());
      final overlay = data.select({
        'cy': true,
        'pl': true,
        'PL': false,
        'ZZ': false,
      });
      final features = overlay.source['features'] as List;
      expect(features, hasLength(3));
      expect(
        features.where((f) => f['properties']['code'] == 'CY'),
        hasLength(2),
      );
      expect(
        features.singleWhere(
          (f) => f['properties']['code'] == 'PL',
        )['properties']['transit'],
        isFalse,
      );
      expect(
        features
            .where((f) => f['properties']['code'] == 'CY')
            .every((f) => f['properties']['transit'] == true),
        isTrue,
      );
      expect(overlay.missingCodes, {'ZZ'});
      expect(data.select({}).source['features'], isEmpty);
      expect(data.select({'DE': true}).source['features'], hasLength(1));
      expect(data.select({'PL': false}).source['features'], hasLength(1));
    },
  );

  test(
    'rejects invalid asset versions, duplicates, coordinates and open rings',
    () {
      for (final mutate in <void Function(Map<String, dynamic>)>[
        (j) => j['version'] = 'another version',
        (j) => j['features'][0]['id'] = 'cy1',
        (j) => j['features'][0]['properties']['code'] = 'POL',
        (j) => j['features'][0]['geometry']['coordinates'][0][0] = [181, 0],
        (j) => j['features'][0]['geometry']['coordinates'][0][3] = [0, 1],
        (j) => j['features'][0]['geometry']['type'] = 'LineString',
      ]) {
        final json =
            jsonDecode(jsonEncode(boundaryFixture())) as Map<String, dynamic>;
        mutate(json);
        expect(() => CountryBoundaries.fromJson(json), throwsFormatException);
      }
    },
  );
}
