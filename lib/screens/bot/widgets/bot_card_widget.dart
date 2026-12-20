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
        return Icons.smart_toy;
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
        return Icons.smart_toy;
    }
  }

  Color _getLeagueColor(String league) {
    switch (league) {
      case 'ultra_beginner':
        return const Color(0xFF00E6A1); // Bright Neon Teal
      case 'beginner':
        return const Color(0xFF00B2FF); // Bright Cyan Blue
      case 'competitive':
        return AppColors.gold;
      case 'elite':
        return const Color(0xFFBF55EC); // Purple Accent
      case 'legendary':
        return const Color(0xFFFF4757); // Red Accent
      default:
        return const Color(0xFF00E6A1);
    }
  }

  String _formatLeagueName(String league) {
    switch (league) {
      case 'ultra_beginner':
        return 'Ultra-Beginner';
      case 'beginner':
        return 'Beginner Tier';
      case 'competitive':
        return 'Competitive Tier';
      case 'elite':
        return 'Elite Tier';
      case 'legendary':
        return 'Legendary Tier';
      default:
        return 'Bot Character';
    }
  }

  void _showBotInfoModal(BuildContext context, Color accentColor) {
    final String name = botProfile['name'] ?? 'Bot';
    final int elo = botProfile['elo'] ?? 1200;
    final String signature = botProfile['signature'] ?? 'Standard Play';
    final String weakness = botProfile['weakness'] ?? 'None';
    final String league = botProfile['league'] ?? 'competitive';
    final String avatarName = botProfile['avatar'] ?? '';

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF0A1926),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: accentColor, width: 2),
        ),
        title: Row(
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: const Color(0xFF07131E),
              child: Icon(
                _getAvatarIcon(avatarName),
                color: accentColor,
                size: 20,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 18,
                    ),
                  ),
                  Text(
                    _formatLeagueName(league),
                    style: TextStyle(color: accentColor, fontSize: 11),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: accentColor.withAlpha(30),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: accentColor),
              ),
              child: Text(
                '$elo ELO',
                style: TextStyle(
                  color: accentColor,
                  fontWeight: FontWeight.bold,
                  fontSize: 11,
                ),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'SIGNATURE PLAYSTYLE',
              style: TextStyle(
                color: AppColors.gold,
                fontSize: 11,
                fontWeight: FontWeight.bold,
                letterSpacing: 1.0,
              ),
            ),
            const SizedBox(height: 4),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.emoji_events, color: AppColors.gold, size: 16),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    signature,
                    style: const TextStyle(
                      color: AppColors.ivory,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            const Text(
              'KNOWN WEAKNESS',
              style: TextStyle(
                color: AppColors.ivoryMuted,
                fontSize: 11,
                fontWeight: FontWeight.bold,
                letterSpacing: 1.0,
              ),
            ),
            const SizedBox(height: 4),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.warning_amber_rounded,
                  color: AppColors.ivoryMuted,
                  size: 16,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    weakness,
                    style: const TextStyle(
                      color: AppColors.ivoryMuted,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text(
              'Close',
              style: TextStyle(color: AppColors.ivoryMuted),
            ),
          ),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: accentColor,
              foregroundColor: const Color(0xFF07131E),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            icon: const Icon(Icons.flash_on, size: 16),
            label: Text(
              'PLAY $name',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            onPressed: () {
              Navigator.pop(context);
              onTap();
            },
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final String name = botProfile['name'] ?? 'Bot';
    final int elo = botProfile['elo'] ?? 1200;
    final String league = botProfile['league'] ?? 'competitive';
    final String avatarName = botProfile['avatar'] ?? '';
    final Color accentColor = _getLeagueColor(league);

    return Card(
      color: const Color(0xFF0A1926),
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: accentColor.withAlpha(120), width: 1.2),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 6.0),
          child: Row(
            children: [
              // 1. Left Column: Avatar Frame
              Container(
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: accentColor, width: 1.2),
                ),
                child: CircleAvatar(
                  radius: 16,
                  backgroundColor: const Color(0xFF07131E),
                  child: Icon(
                    _getAvatarIcon(avatarName),
                    color: accentColor,
                    size: 18,
                  ),
                ),
              ),
              const SizedBox(width: 6),

              // 2. Middle Column: Clean Name + ? Help Info Icon Button
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            name,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                              letterSpacing: 0.2,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 2),
                        InkWell(
                          onTap: () => _showBotInfoModal(context, accentColor),
                          borderRadius: BorderRadius.circular(10),
                          child: const Padding(
                            padding: EdgeInsets.all(2.0),
                            child: Icon(
                              Icons.help_outline,
                              color: AppColors.gold,
                              size: 15,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$elo Elo',
                      style: const TextStyle(
                        color: AppColors.ivoryMuted,
                        fontSize: 11,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),

              const SizedBox(width: 6),

              // 3. Right Column: Play Bot Button
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: accentColor,
                  foregroundColor: const Color(0xFF07131E),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  minimumSize: const Size(64, 28),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                onPressed: onTap,
                child: const Text(
                  'PLAY',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 11,
                    letterSpacing: 0.5,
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
