import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';

class RecentMatchesSection extends StatelessWidget {
  const RecentMatchesSection({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'RECENT MATCHES',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.bold,
            color: AppColors.gold,
            letterSpacing: 1.5,
          ),
        ),
        const SizedBox(height: 12),
        _buildMatchItem(
          context,
          'Stockfish Lvl 5',
          'Bot',
          'Draw',
          '2 hours ago',
          AppColors.warning,
        ),
        const SizedBox(height: 8),
        _buildMatchItem(
          context,
          'Player_849',
          'Online',
          'Won',
          'Yesterday',
          AppColors.success,
        ),
        const SizedBox(height: 8),
        _buildMatchItem(
          context,
          'Local Player',
          'Pass & Play',
          'Lost',
          '2 days ago',
          AppColors.error,
        ),
      ],
    );
  }

  Widget _buildMatchItem(
    BuildContext context,
    String opponent,
    String type,
    String result,
    String time,
    Color resultColor,
  ) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surfaceCard,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 16,
            backgroundColor: AppColors.surfaceDark,
            child: Icon(
              type == 'Bot' ? Icons.smart_toy : Icons.person,
              color: AppColors.ivoryMuted,
              size: 18,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  opponent,
                  style: const TextStyle(
                    color: AppColors.ivory,
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
                Text(
                  '\$type • \$time',
                  style: const TextStyle(
                    color: AppColors.ivoryMuted,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          Text(
            result,
            style: TextStyle(
              color: resultColor,
              fontWeight: FontWeight.bold,
              fontSize: 14,
            ),
          ),
        ],
      ),
    );
  }
}
