import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';

class AppLogo extends StatelessWidget {
  final double size;
  final bool showBorder;

  const AppLogo({super.key, this.size = 40.0, this.showBorder = true});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: AppColors.surfaceDark,
        borderRadius: BorderRadius.circular(size * 0.22),
        border: showBorder
            ? Border.all(color: AppColors.gold.withAlpha(150), width: 1.5)
            : null,
        boxShadow: const [
          BoxShadow(color: Colors.black45, blurRadius: 6, offset: Offset(0, 2)),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Image.asset(
        'assets/images/logo.png',
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) {
          // Fallback rendering matching the logo aesthetic if image asset is not found
          return Center(
            child: Icon(
              Icons.shield_outlined,
              color: AppColors.gold,
              size: size * 0.6,
            ),
          );
        },
      ),
    );
  }
}
