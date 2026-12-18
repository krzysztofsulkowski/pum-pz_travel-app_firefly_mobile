import 'dart:convert';

import 'trip_details_test_data.dart';

Map<String, dynamic> globalTrip(
  int index, {
  int? year = 2026,
  int? endYear,
  int version = 0,
  int count = 2,
}) {
  final json = tripDetailsJson(index: index, count: count);
  json['startDate'] = year == null
      ? null
      : DateTime.utc(year, 3, 5).toIso8601String();
  json['endDate'] = endYear != null
      ? DateTime.utc(endYear, 3, 10).toIso8601String()
      : year == null
      ? null
      : DateTime.utc(year, 3, 10).toIso8601String();
  json['updatedAt'] = DateTime.utc(2026, 1, 1, 0, 0, version).toIso8601String();
  return json;
}

String globalList(
  List<Map<String, dynamic>> records, {
  int page = 1,
  int pageSize = 100,
}) => jsonEncode({
  'items': records
      .skip((page - 1) * pageSize)
      .take(pageSize)
      .map(
        (trip) => {
          for (final name in [
            'id',
            'title',
            'countries',
            'startDate',
            'endDate',
            'updatedAt',
          ])
            name: trip[name],
        },
      )
      .toList(),
  'totalCount': records.length,
  'page': page,
  'pageSize': pageSize,
  'hasMore': page * pageSize < records.length,
});
