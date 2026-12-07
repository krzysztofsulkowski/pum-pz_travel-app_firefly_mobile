import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_colors.dart';
import 'firefly_icon.dart';

class FireflyBottomNavigation extends StatelessWidget {
  const FireflyBottomNavigation({
    required this.currentIndex,
    required this.onSelected,
    super.key,
  });

  final int currentIndex;
  final ValueChanged<int> onSelected;

  static const destinations = [
    (icon: 'home', label: 'Start'),
    (icon: 'map', label: 'Mapa'),
    (icon: 'community', label: 'Społeczność'),
    (icon: 'statistics', label: 'Statystyki'),
  ];

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    return ColoredBox(
      color: AppColors.navigation,
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: (86 - bottomInset).clamp(64, 86).toDouble(),
          child: Row(
            children: List.generate(destinations.length, (index) {
              final destination = destinations[index];
              final selected = currentIndex == index;
              return Expanded(
                child: Semantics(
                  selected: selected,
                  child: IconButton(
                    key: ValueKey('tab-${destination.icon}'),
                    tooltip: destination.label,
                    onPressed: () => onSelected(index),
                    icon: FireflyIcon(
                      destination.icon,
                      color: selected ? AppColors.accent : AppColors.inactive,
                    ),
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}
