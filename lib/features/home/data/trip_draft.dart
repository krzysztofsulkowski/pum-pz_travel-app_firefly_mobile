import 'trip_route.dart';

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

  String? get dateError {
    final start = startDate, end = endDate;
    if (start == null || end == null) {
      return 'Wybierz datę rozpoczęcia i zakończenia.';
    }
    if (start.year < 1 ||
        start.year > 9999 ||
        end.year < 1 ||
        end.year > 9999) {
      return 'Wybierz daty z zakresu 1–9999.';
    }
    if (end.isBefore(start)) {
      return 'Data zakończenia nie może poprzedzać rozpoczęcia.';
    }
    return null;
  }

  String? get validationError =>
      validateTitle(title) ?? validateDescription(description) ?? dateError;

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
