import 'trip_route.dart';
import 'trip_details.dart';

class TripDraft {
  TripDraft({
    required this.title,
    this.description,
    DateTime? startDate,
    DateTime? endDate,
    List<TripStopDraft> stops = const [],
  }) : startDate = calendarDate(startDate),
       endDate = calendarDate(endDate),
       stops = List.unmodifiable(stops);

  final String title;
  final String? description;
  final DateTime? startDate, endDate;
  final List<TripStopDraft> stops;
  static const titleLimit = 150, descriptionLimit = 2000;

  factory TripDraft.fromDetails(TripDetails trip) => TripDraft(
    title: trip.title,
    description: trip.description,
    startDate: trip.startDate,
    endDate: trip.endDate,
    stops: [
      for (var i = 0; i < trip.stops.length; i++)
        TripStopDraft.fromDetails(trip.stops[i], i),
    ],
  );

  static DateTime? calendarDate(DateTime? date) =>
      date == null ? null : DateTime.utc(date.year, date.month, date.day);

  static String? validateTitle(String? value) {
    final title = value?.trim() ?? '';
    if (title.isEmpty) return 'Podaj nazwę podróży.';
    if (title.length > titleLimit) {
      return 'Nazwa może mieć maksymalnie 150 znaków.';
    }
    return null;
  }

  static String? validateDescription(String? value) =>
      (value?.trim().length ?? 0) > descriptionLimit
      ? 'Opis może mieć maksymalnie 2000 znaków.'
      : null;

  String? get dateError => validateDates();

  String? validateDates({bool allowMissing = false}) {
    final start = startDate, end = endDate;
    if ([start, end].any((d) => d != null && (d.year < 1 || d.year > 9999))) {
      return 'Wybierz daty z zakresu 1–9999.';
    }
    if (start == null || end == null) {
      return allowMissing ? null : 'Wybierz datę rozpoczęcia i zakończenia.';
    }
    if (end.isBefore(start)) {
      return 'Data zakończenia nie może poprzedzać rozpoczęcia.';
    }
    return null;
  }

  String? get validationError =>
      validateTitle(title) ?? validateDescription(description) ?? dateError;

  String? get editValidationError =>
      validateTitle(title) ??
      validateDescription(description) ??
      validateDates(allowMissing: true) ??
      TripStopDraft.validate(stops, allowEmpty: true);

  Map<String, dynamic> toJson() {
    final note = description?.trim();
    return {
      'title': title.trim(),
      'description': note == null || note.isEmpty ? null : note,
      'startDate': startDate?.toIso8601String(),
      'endDate': endDate?.toIso8601String(),
      'stops': TripStopDraft.serialize(stops),
    };
  }
}
