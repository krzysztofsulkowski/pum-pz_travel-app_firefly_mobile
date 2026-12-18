import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

class TransportIcon extends StatelessWidget {
  const TransportIcon(this.code, {this.color, super.key});
  final String code;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final nativeIcon = switch (code) {
      'walk' => Icons.directions_walk_outlined,
      'bike' => Icons.directions_bike_outlined,
      'bus' => Icons.directions_bus_outlined,
      'ferry' => Icons.directions_boat_outlined,
      _ => null,
    };
    if (nativeIcon != null) return Icon(nativeIcon, size: 24, color: color);
    final asset = const {'car', 'plane', 'train', 'other'}.contains(code)
        ? code
        : 'other';
    return SvgPicture.asset(
      'assets/trips/$asset.svg',
      width: 24,
      height: 24,
      colorFilter: color == null
          ? null
          : ColorFilter.mode(color!, BlendMode.srcIn),
    );
  }
}
