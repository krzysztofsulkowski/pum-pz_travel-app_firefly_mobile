import 'trip_details_test_data.dart';
import 'trip_stages_test_data.dart';

Map<String, dynamic> editableTripJson({int count = 3, int index = 1}) {
  final json = tripDetailsJson(count: count, index: index);
  for (var i = 1; i < count; i++) {
    final mode = i == 1 ? carMode : planeMode;
    json['stops'][i]['transportModeId'] = mode.id;
    json['stops'][i]['transportModeCode'] = mode.code;
    json['stops'][i]['transportModeName'] = mode.name;
  }
  return json;
}
