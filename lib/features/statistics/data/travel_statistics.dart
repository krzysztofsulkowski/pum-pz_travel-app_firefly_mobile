class TravelStatistics {
  const TravelStatistics({
    required this.year,
    required this.tripCount,
    required this.visitedCountryCount,
    required this.placeCount,
    required this.totalDistanceKilometers,
    required this.distanceByTransport,
  });

  final int? year;
  final int tripCount, visitedCountryCount, placeCount;
  final double totalDistanceKilometers;
  final Map<String, double> distanceByTransport;

  factory TravelStatistics.fromJson(dynamic value) {
    if (value is! Map<String, dynamic> ||
        !value.containsKey('year') ||
        value['distanceByTransportKilometers'] is! Map<String, dynamic>) {
      throw const FormatException('Invalid statistics response');
    }
    final year = value['year'];
    if (year != null && (year is! int || year < 1 || year > 9999)) {
      throw const FormatException('Invalid statistics year');
    }
    int count(String key) {
      final number = value[key];
      if (number is! int || number < 0) {
        throw const FormatException('Invalid statistics count');
      }
      return number;
    }

    double distance(dynamic number) {
      if (number is! num || !number.isFinite || number < 0) {
        throw const FormatException('Invalid statistics distance');
      }
      return number.toDouble();
    }

    return TravelStatistics(
      year: year,
      tripCount: count('tripCount'),
      visitedCountryCount: count('visitedCountryCount'),
      placeCount: count('placeCount'),
      totalDistanceKilometers: distance(value['totalDistanceKilometers']),
      distanceByTransport: Map.unmodifiable({
        for (final code in ['car', 'plane', 'train', 'other'])
          code: distance(value['distanceByTransportKilometers'][code]),
      }),
    );
  }
}
