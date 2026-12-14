import 'package:flutter/widgets.dart';
import 'package:flutter_svg/flutter_svg.dart';

class FireflyIcon extends StatelessWidget {
  const FireflyIcon(this.name, {required this.color, super.key});

  final String name;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return SvgPicture.asset(
      'assets/icons/$name.svg',
      width: 44,
      height: 44,
      colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
      excludeFromSemantics: true,
    );
  }
}
