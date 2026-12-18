class Trip {
  const Trip({
    required this.id,
    required this.title,
    required this.countries,
    this.startDate,
    this.endDate,
    this.updatedAt,
  });

  final String id, title;
  final List<String> countries;
  final DateTime? startDate, endDate;
  final DateTime? updatedAt;

  static final _id = RegExp(
    r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
  );

  static bool isValidId(String value) => _id.hasMatch(value);

  factory Trip.fromJson(dynamic value) {
    if (value is! Map<String, dynamic> ||
        value['id'] is! String ||
        !_id.hasMatch(value['id']) ||
        value['title'] is! String ||
        (value['title'] as String).trim().isEmpty ||
        value['countries'] is! List) {
      throw const FormatException();
    }
    final countries = <String>[];
    for (final country in value['countries'] as List) {
      if (country is! Map<String, dynamic> ||
          country['countryCode'] is! String ||
          country['isTransitOnly'] is! bool ||
          (country['countryName'] != null &&
              country['countryName'] is! String)) {
        throw const FormatException();
      }
      if (country['isTransitOnly'] == false) {
        final name = (country['countryName'] as String?)?.trim();
        countries.add(
          name == null || name.isEmpty
              ? country['countryCode'] as String
              : name,
        );
      }
    }
    final start = _date(value['startDate']);
    final end = _date(value['endDate']);
    if (start != null && end != null && end.isBefore(start)) {
      throw const FormatException();
    }
    return Trip(
      id: value['id'],
      title: value['title'],
      countries: List.unmodifiable(countries),
      startDate: start,
      endDate: end,
      updatedAt: value['updatedAt'] == null
          ? null
          : DateTime.parse(
              value['updatedAt'] is String
                  ? value['updatedAt']
                  : throw const FormatException(),
            ),
    );
  }

  static DateTime? _date(dynamic value) {
    if (value == null) return null;
    if (value is! String ||
        !RegExp(r'^\d{4}-\d{2}-\d{2}(T.*)?$').hasMatch(value)) {
      throw const FormatException();
    }
    DateTime.parse(value);
    final parts = value.substring(0, 10).split('-').map(int.parse).toList();
    final date = DateTime(parts[0], parts[1], parts[2]);
    if (date.year < 1 ||
        date.year > 9999 ||
        date.year != parts[0] ||
        date.month != parts[1] ||
        date.day != parts[2]) {
      throw const FormatException();
    }
    return date;
  }

  String get dateLabel {
    String day(DateTime d) => d.day.toString().padLeft(2, '0');
    String month(DateTime d) => d.month.toString().padLeft(2, '0');
    String full(DateTime d) => '${day(d)}.${month(d)}.${d.year}';
    final start = startDate, end = endDate;
    if (start == null && end == null) return 'Daty nie zostały podane';
    if (start == null) return 'Do ${full(end!)}';
    if (end == null) return 'Od ${full(start)}';
    if (start == end) return full(start);
    if (start.year == end.year && start.month == end.month) {
      return '${day(start)}–${full(end)}';
    }
    if (start.year == end.year) {
      return '${day(start)}.${month(start)}–${full(end)}';
    }
    return '${full(start)}–${full(end)}';
  }
}

class TripPage {
  const TripPage({
    required this.items,
    required this.page,
    required this.totalCount,
    required this.hasMore,
  });
  final List<Trip> items;
  final int page, totalCount;
  final bool hasMore;

  factory TripPage.fromJson(dynamic data, {required int requestedPage}) {
    if (data is! Map<String, dynamic> ||
        data['items'] is! List ||
        data['page'] != requestedPage ||
        data['pageSize'] is! int ||
        data['pageSize'] < 1 ||
        data['pageSize'] > 100 ||
        data['totalCount'] is! int ||
        data['totalCount'] < 0 ||
        data['hasMore'] is! bool) {
      throw const FormatException();
    }
    final items = (data['items'] as List).map(Trip.fromJson).toList();
    if (items.length > data['pageSize'] ||
        items.length > data['totalCount'] ||
        (items.isEmpty && data['hasMore'] == true) ||
        data['hasMore'] !=
            (data['page'] * data['pageSize'] < data['totalCount'])) {
      throw const FormatException();
    }
    return TripPage(
      items: List.unmodifiable(items),
      page: data['page'],
      totalCount: data['totalCount'],
      hasMore: data['hasMore'],
    );
  }
}
