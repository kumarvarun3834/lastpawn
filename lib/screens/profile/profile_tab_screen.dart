import 'package:material_ui/material_ui.dart';

import '../../core/config/app_defaults.dart';
import '../../core/theme/app_colors.dart';

class ProfileTabScreen extends StatefulWidget {
  final VoidCallback? onOpenDrawer;

  const ProfileTabScreen({super.key, this.onOpenDrawer});

  @override
  State<ProfileTabScreen> createState() => _ProfileTabScreenState();
}

class _ProfileTabScreenState extends State<ProfileTabScreen> {
  bool soundEnabled = true;
  bool hapticsEnabled = true;
  String selectedTheme = 'Gold & Ivory';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 44,
        leading: IconButton(
          iconSize: 20,
          icon: const Icon(Icons.menu, color: AppColors.gold),
          onPressed: () {
            debugPrint('[DEV CLICK] Hamburger menu clicked in Profile');
            widget.onOpenDrawer?.call();
          },
        ),
        title: const Text(
          'PLAYER PROFILE',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.bold,
            color: AppColors.gold,
            letterSpacing: 1.2,
          ),
        ),
        backgroundColor: AppColors.surfaceDark,
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >= 800;
            final contentWidth = isWide ? 1000.0 : constraints.maxWidth;

            return Center(
              child: SizedBox(
                width: contentWidth,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (isWide) ...[
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Left Pane: Profile Header & Achievements
                            Expanded(
                              flex: 1,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  _buildProfileHeader(),
                                  const SizedBox(height: 24),
                                  const Text(
                                    'UNLOCKED ACHIEVEMENTS',
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.bold,
                                      color: AppColors.gold,
                                      letterSpacing: 1.5,
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: _buildAchievementBadge(
                                          'Checkmate Master',
                                          Icons.emoji_events,
                                          AppColors.gold,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: _buildAchievementBadge(
                                          '100 Matches',
                                          Icons.military_tech,
                                          Colors.blueAccent,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: _buildAchievementBadge(
                                          'Tactics Wizard',
                                          Icons.auto_awesome,
                                          Colors.purpleAccent,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 24),
                            // Right Pane: Application Preferences Card
                            Expanded(
                              flex: 1,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'APPLICATION PREFERENCES',
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.bold,
                                      color: AppColors.gold,
                                      letterSpacing: 1.5,
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  _buildPreferencesCard(),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ] else ...[
                        // Mobile Single Column
                        _buildProfileHeader(),
                        const SizedBox(height: 28),
                        const Text(
                          'UNLOCKED ACHIEVEMENTS',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: AppColors.gold,
                            letterSpacing: 1.5,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: _buildAchievementBadge(
                                'Checkmate Master',
                                Icons.emoji_events,
                                AppColors.gold,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _buildAchievementBadge(
                                '100 Matches',
                                Icons.military_tech,
                                Colors.blueAccent,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _buildAchievementBadge(
                                'Tactics Wizard',
                                Icons.auto_awesome,
                                Colors.purpleAccent,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 28),
                        const Text(
                          'APPLICATION PREFERENCES',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: AppColors.gold,
                            letterSpacing: 1.5,
                          ),
                        ),
                        const SizedBox(height: 12),
                        _buildPreferencesCard(),
                      ],
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildAchievementBadge(String title, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surfaceCard,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withAlpha(80)),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 28),
          const SizedBox(height: 6),
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: color,
              fontSize: 11,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProfileHeader() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.surfaceDark, AppColors.surfaceCard],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.gold, width: 1.5),
      ),
      child: Row(
        children: [
          const CircleAvatar(
            radius: 36,
            backgroundColor: AppColors.gold,
            child: Icon(Icons.person, size: 44, color: Colors.black),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  AppDefaults.playerName,
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: AppColors.gold,
                  ),
                ),
                const SizedBox(height: 2),
                const Text(
                  'ID: ${AppDefaults.playerId}',
                  style: TextStyle(color: AppColors.ivoryMuted, fontSize: 12),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.gold.withAlpha(40),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: AppColors.gold),
                      ),
                      child: const Text(
                        'ELO ${AppDefaults.playerElo}',
                        style: TextStyle(
                          color: AppColors.gold,
                          fontWeight: FontWeight.bold,
                          fontSize: 11,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.purple.withAlpha(40),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: Colors.purpleAccent),
                      ),
                      child: const Text(
                        AppDefaults.playerRank,
                        style: TextStyle(
                          color: Colors.purpleAccent,
                          fontWeight: FontWeight.bold,
                          fontSize: 11,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPreferencesCard() {
    return Card(
      child: Column(
        children: [
          ListTile(
            leading: const Icon(Icons.palette, color: AppColors.gold),
            title: const Text(
              'Board Theme',
              style: TextStyle(color: AppColors.ivory),
            ),
            subtitle: Text(
              selectedTheme,
              style: const TextStyle(color: AppColors.ivoryMuted, fontSize: 12),
            ),
            trailing: DropdownButton<String>(
              value: selectedTheme,
              dropdownColor: AppColors.surfaceCard,
              underline: const SizedBox(),
              items: const [
                DropdownMenuItem(
                  value: 'Gold & Ivory',
                  child: Text(
                    'Gold & Ivory',
                    style: TextStyle(color: AppColors.gold),
                  ),
                ),
                DropdownMenuItem(
                  value: 'Classic Wood',
                  child: Text(
                    'Classic Wood',
                    style: TextStyle(color: AppColors.gold),
                  ),
                ),
                DropdownMenuItem(
                  value: 'Midnight Dark',
                  child: Text(
                    'Midnight Dark',
                    style: TextStyle(color: AppColors.gold),
                  ),
                ),
              ],
              onChanged: (val) {
                if (val != null) setState(() => selectedTheme = val);
              },
            ),
          ),
          const Divider(height: 1),
          SwitchListTile(
            activeTrackColor: AppColors.gold,
            secondary: const Icon(Icons.volume_up, color: AppColors.gold),
            title: const Text(
              'Move Sound Effects',
              style: TextStyle(color: AppColors.ivory),
            ),
            value: soundEnabled,
            onChanged: (val) => setState(() => soundEnabled = val),
          ),
          const Divider(height: 1),
          SwitchListTile(
            activeTrackColor: AppColors.gold,
            secondary: const Icon(Icons.vibration, color: AppColors.gold),
            title: const Text(
              'Haptic Feedback',
              style: TextStyle(color: AppColors.ivory),
            ),
            value: hapticsEnabled,
            onChanged: (val) => setState(() => hapticsEnabled = val),
          ),
        ],
      ),
    );
  }
}
