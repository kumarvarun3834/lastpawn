import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../dashboard/dashboard_screen.dart';
import '../main_navigation_screen.dart';
import '../bot/bot_screen.dart';
import '../pvp/local/local_pvp_screen.dart';
import '../pvp/online/online_pvp_screen.dart';
import '../learn/learn_tab_screen.dart';
import '../stats/stats_tab_screen.dart';
import '../profile/profile_tab_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 44,
        title: const Text(
          'Settings & Inspector',
          style: TextStyle(
            color: AppColors.gold,
            fontSize: 15,
            fontWeight: FontWeight.bold,
          ),
        ),
        backgroundColor: AppColors.surfaceDark,
        iconTheme: const IconThemeData(color: AppColors.gold, size: 20),
      ),
      backgroundColor: AppColors.backgroundDark,
      body: ListView(
        padding: const EdgeInsets.all(16.0),
        children: [
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8.0),
            child: Text(
              'SCREEN INSPECTOR',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: AppColors.ivoryMuted,
                letterSpacing: 1.5,
              ),
            ),
          ),
          _buildScreenLink(
            context,
            'Main Navigation Screen',
            const MainNavigationScreen(),
          ),
          _buildScreenLink(
            context,
            'Dashboard Screen',
            const DashboardScreen(),
          ),
          _buildScreenLink(context, 'Local PvP Screen', const LocalPvPScreen()),
          _buildScreenLink(
            context,
            'Online PvP Screen',
            const OnlinePvPScreen(),
          ),
          _buildScreenLink(context, 'Bot Screen', const BotScreen()),
          _buildScreenLink(context, 'Learn Tab Screen', const LearnTabScreen()),
          _buildScreenLink(context, 'Stats Tab Screen', const StatsTabScreen()),
          _buildScreenLink(
            context,
            'Profile Tab Screen',
            const ProfileTabScreen(),
          ),
        ],
      ),
    );
  }

  Widget _buildScreenLink(BuildContext context, String name, Widget screen) {
    return Card(
      color: AppColors.surfaceCard,
      margin: const EdgeInsets.only(bottom: 8.0),
      child: ListTile(
        title: Text(name, style: const TextStyle(color: AppColors.ivory)),
        trailing: const Icon(
          Icons.arrow_forward_ios,
          color: AppColors.gold,
          size: 16,
        ),
        onTap: () {
          debugPrint('[DEV CLICK] Screen Inspector link clicked: $name');
          Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => screen),
          );
        },
      ),
    );
  }
}
