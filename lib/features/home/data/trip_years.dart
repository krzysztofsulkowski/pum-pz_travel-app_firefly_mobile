List<int> availableTripYears(
  Iterable<({DateTime? start, DateTime? end})> ranges,
) {
  final years = <int>{};
  for (final range in ranges) {
    final start = range.start ?? range.end;
    final end = range.end ?? range.start;
    if (start == null || end == null) continue;
    for (var year = start.year; year <= end.year; year++) {
      years.add(year);
    }
  }
  return List.unmodifiable(years.toList()..sort((a, b) => b.compareTo(a)));
}
