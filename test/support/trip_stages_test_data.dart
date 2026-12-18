import 'dart:convert';

import 'package:firefly_mobile/features/home/data/trip_route.dart';

const carMode = TransportMode(
  id: '11111111-1111-4111-8111-111111111111',
  code: 'car',
  name: 'Samochód',
);
const planeMode = TransportMode(
  id: '22222222-2222-4222-8222-222222222222',
  code: 'plane',
  name: 'Samolot',
);
const berlin = PlaceSuggestion(
  name: 'Berlin',
  formatted: 'Berlin, Germany',
  latitude: 52.52,
  longitude: 13.405,
  countryCode: 'DE',
  countryName: 'Germany',
);
const vienna = PlaceSuggestion(
  name: 'Vienna',
  formatted: 'Vienna, Austria',
  latitude: 48.208,
  longitude: 16.373,
  countryCode: 'AT',
  countryName: 'Austria',
);

List<TripStopDraft> readyStops() => [
  const TripStopDraft(localId: 0, place: berlin),
  const TripStopDraft(localId: 1, place: vienna, transport: carMode),
];

String transportJson() => jsonEncode([
  for (final mode in [carMode, planeMode])
    {
      'id': mode.id,
      'code': mode.code,
      'name': mode.name,
      'isRoadRoutable': mode.code == 'car',
    },
]);

String placesJson(PlaceSuggestion place) => jsonEncode({
  'places': [
    {
      'name': place.name,
      'formatted': place.formatted,
      'latitude': place.latitude,
      'longitude': place.longitude,
      'countryCode': place.countryCode,
      'countryName': place.countryName,
      'externalPlaceId': place.externalPlaceId,
    },
  ],
  'attribution': 'Powered by Geoapify | © OpenStreetMap contributors',
});

String previewJson({int count = 2, double distance = 680000}) => jsonEncode({
  'totalDistanceMeters': distance,
  'totalDurationSeconds': 18000,
  'stops': List.generate(count, (i) => {'orderIndex': i}),
  'legs': List.generate(
    count - 1,
    (i) => {
      'fromStopIndex': i,
      'toStopIndex': i + 1,
      'distanceMeters': distance / (count - 1),
      'transportModeCode': 'car',
    },
  ),
  'routeGeometry': '{"type":"FeatureCollection","features":[]}',
  'warnings': <String>[],
  'attribution': 'Powered by Geoapify | © OpenStreetMap contributors | Made with Natural Earth',
});
