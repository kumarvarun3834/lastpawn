import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/recent_matches_stream.dart';

class RecentMatchesSection extends StatelessWidget {
  final bool showHeader;

  const RecentMatchesSection({super.key, this.showHeader = true});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (showHeader) ...[
          const Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'RECENT MATCHES',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: AppColors.gold,
                  letterSpacing: 1.5,
                ),
              ),
              Text(
                'Last 10',
                style: TextStyle(fontSize: 11, color: AppColors.ivoryMuted),
              ),
            ],
          ),
          const SizedBox(height: 12),
        ],
        RecentMatchesStream(
          builder: (context, matches) {
            return Column(
              children: [
                for (int i = 0; i < matches.length; i++) ...[
                  if (i > 0) const SizedBox(height: 8),
                  _buildMatchItem(context, matches[i]),
                ],
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _buildMatchItem(BuildContext context, FormattedMatchSummary match) {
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
              match.matchType == 'Bot' ? Icons.smart_toy : Icons.person,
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
                  match.opponent,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.ivory,
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
                Text(
                  '${match.matchType} • ${match.relativeTime}',
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.ivoryMuted,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            match.shortResult,
            style: TextStyle(
              color: match.resultColor,
              fontWeight: FontWeight.bold,
              fontSize: 14,
            ),
          ),
        ],
      ),
    );
  }
}
