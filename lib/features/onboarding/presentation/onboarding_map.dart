import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

class OnboardingMap extends StatelessWidget {
  const OnboardingMap({super.key});

  static const _layers = <(double, double, double, double, String)>[
    (0.0182, -0.0021, 175.9854, 176.0010, 'imgGroup1'),
    (30.3971, 145.8851, 11.9079, 17.3400, 'imgVector'),
    (48.8681, 55.2258, 33.4050, 30.3161, 'imgVector1'),
    (80.7797, 56.7864, 20.8290, 29.5358, 'imgVector2'),
    (21.0830, 100.1942, 21.0648, 27.9752, 'imgVector3'),
    (32.4014, 47.4806, 28.5318, 50.8640, 'imgVector4'),
    (43.0124, 87.7094, 16.1130, 39.9976, 'imgVector5'),
    (60.6974, 88.2585, 37.9245, 17.6868, 'imgVector6'),
    (68.2037, 131.5796, 15.8772, 25.1141, 'imgVector7'),
    (58.1036, 107.0435, 38.6712, 22.3397, 'imgVector8'),
    (103.7702, 13.4653, 42.9942, 59.4184, 'imgVector9'),
    (154.5851, 77.5077, 21.4185, 11.1843, 'imgGroup3'),
    (11.7296, 131.0305, 17.2527, 20.7213, 'imgVector10'),
    (86.0852, 0.1135, 45.8238, 38.6104, 'imgVector11'),
    (0.6470, 98.8070, 17.1741, 29.9115, 'imgVector12'),
    (65.0597, 38.3193, 38.0817, 16.4441, 'imgVector13'),
    (65.0597, -0.0021, 23.9337, 36.7030, 'imgVector14'),
    (154.5851, 127.5914, 12.0258, 17.9469, 'imgVector15'),
    (141.6947, 25.1987, 33.4836, 50.7484, 'imgVector16'),
    (18.4106, 3.9572, 43.3872, 59.3895, 'imgVector17'),
    (108.9971, 112.9102, 42.3261, 50.3727, 'imgVector18'),
    (0.0182, 36.7298, 30.3789, 60.8056, 'imgGroup5'),
    (67.4570, 155.7111, 63.2730, 20.2878, 'imgVector19'),
    (131.3195, 99.7607, 20.0037, 18.6405, 'imgVector20'),
    (87.3428, 132.3310, 33.6801, 22.8888, 'imgVector21'),
    (31.3403, 130.4236, 34.7019, 13.0917, 'imgVector22'),
    (98.1503, 99.7607, 31.6365, 30.0849, 'imgVector23'),
    (45.5669, 146.2608, 19.7679, 26.4724, 'imgVector24'),
    (101.2550, 73.2305, 50.0682, 23.2645, 'imgVector25'),
    (154.5851, 89.8191, 21.3399, 34.5066, 'imgGroup7'),
    (39.2003, 24.6496, 89.4861, 118.7790, 'imgVector26'),
    (96.3032, 0.6915, 28.2174, 15.0858, 'imgVector27'),
    (150.4193, 31.7012, 22.4403, 32.9749, 'imgVector28'),
    (159.5762, 95.3679, 16.0737, 22.5998, 'imgVector29'),
    (0.0182, 49.7926, 50.0289, 108.3172, 'imgGroup9'),
    (0.3326, -0.0021, 175.6710, 173.5734, 'imgGroup11'),
  ];

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 176,
    height: 176,
    child: Stack(
      children: [
        ClipOval(
          child: Opacity(
            opacity: 0.37,
            child: Stack(
              children: [
                for (final layer in _layers)
                  Positioned(
                    left: layer.$1,
                    top: layer.$2,
                    width: layer.$3,
                    height: layer.$4,
                    child: SvgPicture.asset(
                      'assets/onboarding/map/${layer.$5}.svg',
                      fit: BoxFit.fill,
                    ),
                  ),
              ],
            ),
          ),
        ),
        SvgPicture.asset('assets/onboarding/map.svg', width: 176, height: 176),
      ],
    ),
  );
}
