import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';

class QuickAccessSection extends StatelessWidget {
  const QuickAccessSection({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'QUICK ACCESS',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.bold,
            color: AppColors.gold,
            letterSpacing: 1.5,
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            _buildActionChip(context, Icons.extension, 'Puzzles'),
            _buildActionChip(context, Icons.history, 'Match History'),
            _buildActionChip(context, Icons.leaderboard, 'Leaderboard'),
          ],
        ),
      ],
    );
  }

  Widget _buildActionChip(BuildContext context, IconData icon, String label) {
    return InkWell(
      onTap: () {
        debugPrint('[DEV CLICK] QuickAccess chip clicked: $label');
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$label coming soon!')));
      },
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: AppColors.surfaceCard,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.surfaceDark),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: AppColors.ivoryMuted, size: 18),
            const SizedBox(width: 8),
            Text(
              label,
              style: const TextStyle(
                color: AppColors.ivory,
                fontWeight: FontWeight.w500,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
