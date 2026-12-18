import 'dart:convert';

import 'dashboard_test_data.dart';
import 'trip_stages_test_data.dart';

Map<String, dynamic> tripDetailsJson({
  int index = 1,
  int count = 3,
  bool geometry = true,
}) {
  const modes = [
    'car',
    'plane',
    'train',
    'walk',
    'bike',
    'bus',
    'ferry',
    'other',
  ];
  final stops = List.generate(
    count,
    (i) => {
      'id': tripId(100 + i),
      'orderIndex': i,
      'name': 'Miejsce $i',
      'locationName': 'Miejsce $i, pełna lokalizacja, Polska',
      'latitude': 50.0 + i / 10,
      'longitude': 16.0 + i / 10,
      'description': 'Opis punktu $i',
      'externalPlaceId': 'external-$i',
      'countryCode': 'PL',
      'countryName': 'Polska',
      'arrivalDate': '2026-03-05T12:30:00Z',
      'departureDate': '2026-03-05T13:00:00Z',
      'transportModeId': i == 0 ? null : carMode.id,
      'transportModeCode': i == 0 ? null : modes[(i - 1) % modes.length],
      'transportModeName': i == 0 ? null : 'Transport $i',
      'distanceFromPreviousMeters': i == 0 ? 0 : 12500.0,
      'durationFromPreviousSeconds': i == 0 ? 0 : 3600,
    },
  );
  return {
    ...tripJson(index),
    'description': 'Opis zapisanej podróży.',
    'totalDistanceMeters': (count - 1).clamp(0, 49) * 12500,
    'totalDurationSeconds': (count - 1).clamp(0, 49) * 3600,
    'createdAt': '2026-03-01T10:00:00Z',
    'updatedAt': '2026-03-10T15:00:00Z',
    'routingAttribution':
        'Powered by Geoapify | © OpenStreetMap | Natural Earth',
    'stops': stops,
    'routeGeometry': !geometry || count < 2
        ? null
        : jsonEncode({
            'type': 'FeatureCollection',
            'features': [
              for (var i = 1; i < count; i++)
                {
                  'type': 'Feature',
                  'properties': {
                    'fromStopIndex': i - 1,
                    'toStopIndex': i,
                    'transportModeCode': stops[i]['transportModeCode'],
                  },
                  'geometry': {
                    'type': 'MultiLineString',
                    'coordinates': [
                      [
                        [stops[i - 1]['longitude'], stops[i - 1]['latitude']],
                        [16.0 + i / 10, 50.0 + i / 10 + 0.05],
                        [stops[i]['longitude'], stops[i]['latitude']],
                      ],
                    ],
                  },
                },
            ],
          }),
  };
}
