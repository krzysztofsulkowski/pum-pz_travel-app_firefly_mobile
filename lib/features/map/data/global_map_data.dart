import '../../../shared/maps/route_map_data.dart';
import '../../home/data/trip_details.dart';

class GlobalMapCollection {
  GlobalMapCollection(Iterable<TripDetails> trips)
    : trips = List.unmodifiable(trips) {
    final values = <int>{};
    for (final trip in this.trips) {
      final start = trip.startDate ?? trip.endDate;
      final end = trip.endDate ?? trip.startDate;
      if (start != null && end != null) {
        for (var year = start.year; year <= end.year; year++) {
          values.add(year);
        }
      }
    }
    years = List.unmodifiable(values.toList()..sort((a, b) => b.compareTo(a)));
  }
  final List<TripDetails> trips;
  late final List<int> years;
  final _selections = <int?, GlobalMapSelection>{};

  GlobalMapSelection select(int? year) => _selections.putIfAbsent(
    year,
    () => GlobalMapSelection(
      trips.where((trip) {
        if (year == null) return true;
        final start = trip.startDate ?? trip.endDate;
        final end = trip.endDate ?? trip.startDate;
        return start != null &&
            end != null &&
            start.year <= year &&
            end.year >= year;
      }),
    ),
  );
}

class GlobalMapSelection {
  GlobalMapSelection(Iterable<TripDetails> trips)
    : trips = List.unmodifiable(trips);
  final List<TripDetails> trips;

  late final RouteMapData map = RouteMapData(
    legs: [
      for (final trip in trips)
        for (var i = 0; i < (trip.routeGeometry?.legs.length ?? 0); i++)
          RouteMapLeg(
            fromIndex: trip.routeGeometry!.legs[i].fromIndex,
            toIndex: trip.routeGeometry!.legs[i].toIndex,
            transportCode: trip.routeGeometry!.legs[i].transportCode,
            geometry: trip.routeGeometry!.legs[i].geometry,
            tripId: trip.id,
            featureId: '${trip.id}:leg:$i',
          ),
    ],
    points: [
      for (final trip in trips)
        for (var i = 0; i < trip.stops.length; i++)
          RouteMapPoint(
            position: trip.stops[i].position,
            name: trip.stops[i].name,
            orderIndex: i,
            tripId: trip.id,
            stopId: trip.stops[i].id,
            featureId: '${trip.id}:${trip.stops[i].id}',
          ),
    ],
  );

  int get missingGeometryCount => trips
      .where(
        (t) =>
            t.geometryInvalid || (t.stops.length > 1 && !t.mapData.hasGeometry),
      )
      .length;

  late final List<TripCountryDetails> countries = _countries();
  List<TripCountryDetails> _countries() {
    final result = <String, TripCountryDetails>{};
    for (final trip in trips) {
      for (final country in trip.countries) {
        final code = country.code.toUpperCase();
        final old = result[code];
        result[code] = TripCountryDetails(
          code,
          country.name ?? old?.name,
          country.isTransitOnly && (old?.isTransitOnly ?? true),
        );
      }
    }
    return List.unmodifiable(
      result.values.toList()..sort((a, b) => a.code.compareTo(b.code)),
    );
  }
}
