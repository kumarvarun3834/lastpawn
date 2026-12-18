import 'package:material_ui/material_ui.dart';

import '../core/theme/app_colors.dart';
import '../core/widgets/app_logo.dart';
import 'dashboard/dashboard_screen.dart';
import 'learn/learn_tab_screen.dart';
import 'profile/profile_tab_screen.dart';
import 'settings/settings_screen.dart';
import 'stats/stats_tab_screen.dart';

class MainNavigationScreen extends StatefulWidget {
  const MainNavigationScreen({super.key});

  @override
  State<MainNavigationScreen> createState() => _MainNavigationScreenState();
}

class _MainNavigationScreenState extends State<MainNavigationScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  int _currentIndex = 0;

  void _openDrawer() {
    _scaffoldKey.currentState?.openDrawer();
  }

  @override
  Widget build(BuildContext context) {
    final List<Widget> pages = [
      DashboardScreen(onOpenDrawer: _openDrawer),
      LearnTabScreen(onOpenDrawer: _openDrawer),
      StatsTabScreen(onOpenDrawer: _openDrawer),
      ProfileTabScreen(onOpenDrawer: _openDrawer),
    ];

    return Scaffold(
      key: _scaffoldKey,
      drawer: _buildSideMenu(context),
      body: IndexedStack(index: _currentIndex, children: pages),
    );
  }

  Widget _buildSideMenu(BuildContext context) {
    return Drawer(
      backgroundColor: AppColors.surfaceDark,
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          DrawerHeader(
            decoration: const BoxDecoration(
              color: AppColors.backgroundDark,
              border: Border(
                bottom: BorderSide(color: AppColors.surfaceCard, width: 1.5),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Row(
                  children: const [
                    AppLogo(size: 36),
                    SizedBox(width: 12),
                    Text(
                      'LAST PAWN',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: AppColors.gold,
                        letterSpacing: 2.0,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          _buildMenuItem(
            index: 0,
            icon: Icons.sports_esports_outlined,
            activeIcon: Icons.sports_esports,
            title: 'Play',
          ),
          _buildMenuItem(
            index: 1,
            icon: Icons.school_outlined,
            activeIcon: Icons.school,
            title: 'Learn',
          ),
          _buildMenuItem(
            index: 2,
            icon: Icons.bar_chart_outlined,
            activeIcon: Icons.bar_chart,
            title: 'Stats',
          ),
          _buildMenuItem(
            index: 3,
            icon: Icons.person_outline,
            activeIcon: Icons.person,
            title: 'Profile',
          ),
          const Divider(color: AppColors.surfaceCard, height: 32),
          ListTile(
            leading: const Icon(
              Icons.settings,
              color: AppColors.gold,
              size: 20,
            ),
            title: const Text(
              'Settings & Inspector',
              style: TextStyle(color: AppColors.ivory, fontSize: 14),
            ),
            onTap: () {
              debugPrint('[DEV CLICK] Side Menu: Settings clicked');
              Navigator.pop(context);
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const SettingsScreen()),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildMenuItem({
    required int index,
    required IconData icon,
    required IconData activeIcon,
    required String title,
  }) {
    final bool isSelected = _currentIndex == index;
    return ListTile(
      leading: Icon(
        isSelected ? activeIcon : icon,
        color: isSelected ? AppColors.gold : AppColors.ivoryMuted,
        size: 22,
      ),
      title: Text(
        title,
        style: TextStyle(
          color: isSelected ? AppColors.gold : AppColors.ivory,
          fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
          fontSize: 14,
        ),
      ),
      selected: isSelected,
      selectedTileColor: AppColors.surfaceCard,
      onTap: () {
        debugPrint('[DEV CLICK] Side Menu item clicked: $title ($index)');
        setState(() => _currentIndex = index);
        Navigator.pop(context);
      },
    );
  }
}
