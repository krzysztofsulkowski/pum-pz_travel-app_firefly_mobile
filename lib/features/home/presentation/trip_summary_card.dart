import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_colors.dart';
import '../data/trip.dart';

class TripSummaryCard extends StatelessWidget {
  const TripSummaryCard({
    required this.trip,
    required this.onTap,
    this.onAction,
    this.enabled = true,
    this.actionLabel = 'Menu podróży',
    this.actionKey,
    super.key,
  });
  final Trip trip;
  final VoidCallback onTap;
  final ValueChanged<BuildContext>? onAction;
  final bool enabled;
  final String actionLabel;
  final Key? actionKey;
  @override
  Widget build(BuildContext context) => Builder(
    builder: (tileContext) => Padding(
      key: ValueKey('trip-${trip.id}'),
      padding: const EdgeInsets.fromLTRB(41, 20, 41, 12),
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.topCenter,
        children: [
          Material(
            color: const Color(0xFF2D2D2D),
            shape: const RoundedRectangleBorder(
              side: BorderSide(color: Color(0xFF4A4A4A)),
            ),
            child: InkWell(
              onTap: !enabled ? null : onTap,
              onLongPress: !enabled || onAction == null
                  ? null
                  : () => onAction!(tileContext),
              child: SizedBox(
                width: double.infinity,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(28, 37, 28, 12),
                  child: Column(
                    children: [
                      if (trip.countries.isNotEmpty) ...[
                        Text(
                          trip.countries.join(', '),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: AppColors.accent,
                            fontSize: 13,
                            height: 14 / 13,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 2.21,
                          ),
                        ),
                        const SizedBox(height: 8),
                      ],
                      Text(
                        trip.title,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 15,
                          height: 1.2,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        trip.dateLabel,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontFamily: 'Caveat',
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                          height: 1.2,
                          color: Color(0xFF5D5D5D),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            top: -35,
            child: IgnorePointer(
              child: ExcludeSemantics(
                child: Image.asset(
                  'assets/dashboard/firefly.png',
                  width: 84,
                  height: 70,
                ),
              ),
            ),
          ),
          if (onAction != null)
            Positioned(
              top: -9,
              right: -5.5,
              child: IconButton(
                key: actionKey,
                tooltip: '$actionLabel: ${trip.title}',
                onPressed: !enabled ? null : () => onAction!(tileContext),
                icon: SvgPicture.asset(
                  'assets/dashboard/arrow.svg',
                  width: 11.5,
                  height: 7.36396,
                ),
              ),
            ),
        ],
      ),
    ),
  );
}
