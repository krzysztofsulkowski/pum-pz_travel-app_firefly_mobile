import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';

abstract final class AppTypography {
  static const brand = TextStyle(
    fontFamily: 'Fredoka One',
    fontSize: 36,
    color: AppColors.text,
  );

  static const handwritten = TextStyle(
    fontFamily: 'Caveat',
    fontSize: 24,
    color: AppColors.text,
  );

  static const textTheme = TextTheme(
    headlineSmall: TextStyle(
      fontFamily: 'Figtree',
      fontSize: 24,
      fontWeight: FontWeight.w700,
    ),
    titleMedium: TextStyle(
      fontFamily: 'Figtree',
      fontSize: 16,
      fontWeight: FontWeight.w900,
    ),
    bodyLarge: TextStyle(
      fontFamily: 'Figtree',
      fontSize: 16,
      fontWeight: FontWeight.w300,
    ),
    bodyMedium: TextStyle(
      fontFamily: 'Figtree',
      fontSize: 16,
      fontWeight: FontWeight.w400,
    ),
    labelLarge: TextStyle(
      fontFamily: 'Figtree',
      fontSize: 15,
      fontWeight: FontWeight.w800,
    ),
  );
}
