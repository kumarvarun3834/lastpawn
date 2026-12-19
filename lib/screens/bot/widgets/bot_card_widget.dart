import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';

class BotCardWidget extends StatelessWidget {
  final Map<String, dynamic> botProfile;
  final VoidCallback onTap;

  const BotCardWidget({
    super.key,
    required this.botProfile,
    required this.onTap,
  });

  IconData _getAvatarIcon(String iconName) {
    switch (iconName) {
      case 'child_care':
        return Icons.child_care;
      case 'face_5':
        return Icons.face_5;
      case 'bedtime':
        return Icons.bedtime;
      case 'eco':
        return Icons.eco;
      case 'memory':
        return Icons.memory;
      case 'pest_control':
        return Icons.pest_control;
      case 'bolt':
        return Icons.bolt;
      case 'shield':
        return Icons.shield;
      case 'auto_awesome':
        return Icons.auto_awesome;
      case 'menu_book':
        return Icons.menu_book;
      case 'psychology':
        return Icons.psychology;
      case 'speed':
        return Icons.speed;
      case 'lightbulb':
        return Icons.lightbulb;
      case 'gavel':
        return Icons.gavel;
      case 'dangerous':
        return Icons.dangerous;
      case 'ac_unit':
        return Icons.ac_unit;
      default:
        return Icons.smart_toy_outlined;
    }
  }

  Color _getLeagueColor(String league) {
    switch (league) {
      case 'ultra_beginner':
        return Colors.greenAccent;
      case 'beginner':
        return Colors.blueAccent;
      case 'competitive':
        return AppColors.gold;
      case 'elite':
        return Colors.purpleAccent;
      case 'legendary':
        return Colors.redAccent;
      default:
        return AppColors.gold;
    }
  }

  @override
  Widget build(BuildContext context) {
    final String name = botProfile['name'] ?? 'Bot';
    final int elo = botProfile['elo'] ?? 1200;
    final String signature = botProfile['signature'] ?? 'Standard Play';
    final String weakness = botProfile['weakness'] ?? 'None';
    final String league = botProfile['league'] ?? 'competitive';
    final String avatarName = botProfile['avatar'] ?? '';
    final Color badgeColor = _getLeagueColor(league);

    return Card(
      color: AppColors.surfaceCard,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: badgeColor.withAlpha(80), width: 1.5),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              // Header Row: Avatar & Elo Badge
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.backgroundDark,
                      shape: BoxShape.circle,
                      border: Border.all(color: badgeColor, width: 1.5),
                    ),
                    child: Icon(
                      _getAvatarIcon(avatarName),
                      color: badgeColor,
                      size: 28,
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: badgeColor.withAlpha(40),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: badgeColor, width: 1),
                    ),
                    child: Text(
                      '$elo ELO',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: badgeColor,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Bot Name
              Text(
                name,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: AppColors.ivory,
                ),
              ),
              const SizedBox(height: 6),

              // Signature Trait
              Row(
                children: [
                  const Icon(Icons.flash_on, color: AppColors.gold, size: 14),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      signature,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.gold,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),

              // Weakness Trait
              Row(
                children: [
                  const Icon(
                    Icons.warning_amber_rounded,
                    color: AppColors.ivoryMuted,
                    size: 14,
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      'Weakness: $weakness',
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.ivoryMuted,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Action Button
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: badgeColor,
                    foregroundColor: AppColors.backgroundDark,
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: onTap,
                  child: const Text(
                    'PLAY BOT',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                      letterSpacing: 1.0,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
