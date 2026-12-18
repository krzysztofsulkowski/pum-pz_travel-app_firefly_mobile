import 'package:material_ui/material_ui.dart';

import '../../../shared/maps/route_map.dart';
import '../../../shared/maps/route_map_data.dart';
import '../../../shared/maps/routing_attribution.dart';

class RouteMapPreviewPage extends StatelessWidget {
  const RouteMapPreviewPage({required this.data, super.key});
  final RouteMapData data;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Podgląd trasy')),
    body: SafeArea(
      child: LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              RouteMap(
                data: data,
                height: (constraints.maxHeight * 0.62)
                    .clamp(240, 460)
                    .toDouble(),
              ),
              const RoutingAttribution(),
            ],
          ),
        ),
      ),
    ),
  );
}
