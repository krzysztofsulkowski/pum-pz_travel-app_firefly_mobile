import 'dart:convert';

const emptyTripsJson =
    '{"items":[],"totalCount":0,"page":1,"pageSize":20,"hasMore":false}';

String tripId(int index) =>
    '00000000-0000-0000-0000-${index.toString().padLeft(12, '0')}';

Map<String, dynamic> tripJson(int index) => {
  'id': tripId(index),
  'title': 'Podróż $index',
  'startDate': '2026-03-05T00:00:00',
  'endDate': '2026-03-10T00:00:00',
  'countries': [
    {'countryCode': 'PL', 'countryName': 'Polska', 'isTransitOnly': false},
  ],
};

String tripsJson({int page = 1, int total = 1, int? count}) {
  final first = (page - 1) * 20;
  final length = count ?? (total - first).clamp(0, 20);
  return jsonEncode({
    'items': List.generate(length, (i) => tripJson(first + i + 1)),
    'totalCount': total,
    'page': page,
    'pageSize': 20,
    'hasMore': page * 20 < total,
  });
}
