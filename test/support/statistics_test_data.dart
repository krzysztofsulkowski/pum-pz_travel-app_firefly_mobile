Map<String, dynamic> statisticsJson({
  int? year,
  int trips = 3,
  double distance = 150.25,
}) => {
  'year': year,
  'tripCount': trips,
  'visitedCountryCount': 2,
  'placeCount': 8,
  'totalDistanceKilometers': distance,
  'distanceByTransportKilometers': {
    'car': 100,
    'plane': 0,
    'train': 30.25,
    'other': 20,
  },
};
