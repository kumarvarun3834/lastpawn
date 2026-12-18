import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';

import '../core/config/app_defaults.dart';
import '../core/services/firebase_helper.dart';
import '../core/theme/app_colors.dart';
import '../core/widgets/app_logo.dart';
import 'auth/auth_screen.dart';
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

    return LayoutBuilder(
      builder: (context, constraints) {
        final bool isDesktop = constraints.maxWidth >= 1000;

        if (isDesktop) {
          // Desktop Layout with Left Navigation Sidebar
          return Scaffold(
            body: Row(
              children: [
                // Persistent Left Navigation Sidebar (~250px)
                SizedBox(width: 250, child: _buildDesktopSidebar(context)),
                const VerticalDivider(
                  thickness: 1,
                  width: 1,
                  color: AppColors.surfaceCard,
                ),

                // Center Main Content Area
                Expanded(
                  child: IndexedStack(index: _currentIndex, children: pages),
                ),
              ],
            ),
          );
        }

        // Mobile / Tablet Layout (with Slide-out Side Menu Drawer)
        return Scaffold(
          key: _scaffoldKey,
          drawer: _buildSideMenu(context),
          body: IndexedStack(index: _currentIndex, children: pages),
        );
      },
    );
  }

  Widget _buildDesktopSidebar(BuildContext context) {
    return Container(
      color: AppColors.surfaceDark,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Brand Logo Header
            Container(
              padding: const EdgeInsets.all(20),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [AppColors.backgroundDark, AppColors.surfaceDark],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                border: Border(
                  bottom: BorderSide(color: AppColors.surfaceCard, width: 1.5),
                ),
              ),
              child: Row(
                children: [
                  const AppLogo(size: 38, showBorder: true),
                  const SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text(
                        'LAST PAWN',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: AppColors.gold,
                          letterSpacing: 2.0,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          Container(
                            width: 6,
                            height: 6,
                            decoration: const BoxDecoration(
                              color: AppColors.success,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 6),
                          const Text(
                            'Connected',
                            style: TextStyle(
                              fontSize: 10,
                              color: AppColors.ivoryMuted,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 12),

            // Mini Player Card
            _buildMiniPlayerCard(),

            const SizedBox(height: 16),

            // Navigation Menu Items
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                children: [
                  _buildDesktopMenuItem(
                    index: 0,
                    icon: Icons.sports_esports_outlined,
                    activeIcon: Icons.sports_esports,
                    title: 'Play',
                    subtitle: 'Game Modes & PvP',
                  ),
                  const SizedBox(height: 6),
                  _buildDesktopMenuItem(
                    index: 1,
                    icon: Icons.school_outlined,
                    activeIcon: Icons.school,
                    title: 'Learn',
                    subtitle: 'Puzzles & Training',
                  ),
                  const SizedBox(height: 6),
                  _buildDesktopMenuItem(
                    index: 2,
                    icon: Icons.bar_chart_outlined,
                    activeIcon: Icons.bar_chart,
                    title: 'Stats',
                    subtitle: 'Match History & Metrics',
                  ),
                  const SizedBox(height: 6),
                  _buildDesktopMenuItem(
                    index: 3,
                    icon: Icons.person_outline,
                    activeIcon: Icons.person,
                    title: 'Profile',
                    subtitle: 'Account Settings & Elo',
                  ),
                  const SizedBox(height: 6),
                  ListTile(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    leading: const Icon(
                      Icons.settings,
                      color: AppColors.gold,
                      size: 20,
                    ),
                    title: const Text(
                      'Settings',
                      style: TextStyle(
                        color: AppColors.ivory,
                        fontWeight: FontWeight.w500,
                        fontSize: 13,
                      ),
                    ),
                    subtitle: const Text(
                      'Preferences & Account',
                      style: TextStyle(
                        color: AppColors.ivoryMuted,
                        fontSize: 10,
                      ),
                    ),
                    onTap: () {
                      debugPrint('[DEV CLICK] Sidebar: Settings clicked');
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const SettingsScreen(),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 6),
                  ListTile(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    leading: Icon(
                      FirebaseHelper().isAnonymous ? Icons.login : Icons.logout,
                      color: FirebaseHelper().isAnonymous
                          ? AppColors.gold
                          : Colors.redAccent,
                      size: 20,
                    ),
                    title: Text(
                      FirebaseHelper().isAnonymous
                          ? 'Sign In / Register'
                          : 'Sign Out Account',
                      style: TextStyle(
                        color: FirebaseHelper().isAnonymous
                            ? AppColors.gold
                            : Colors.redAccent,
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                    subtitle: Text(
                      FirebaseHelper().isAnonymous
                          ? 'Pass & Play only'
                          : 'Online & Engine active',
                      style: const TextStyle(
                        color: AppColors.ivoryMuted,
                        fontSize: 10,
                      ),
                    ),
                    onTap: () async {
                      if (FirebaseHelper().isAnonymous) {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const AuthScreen(),
                          ),
                        );
                      } else {
                        final navigator = Navigator.of(context);
                        await FirebaseHelper().signOut();
                        if (!mounted) return;
                        navigator.pushAndRemoveUntil(
                          MaterialPageRoute(
                            builder: (context) => const AuthScreen(),
                          ),
                          (route) => false,
                        );
                      }
                    },
                  ),
                ],
              ),
            ),

            const Divider(color: AppColors.surfaceCard, height: 1),

            // Footer
            const Padding(
              padding: EdgeInsets.all(16),
              child: Center(
                child: Text(
                  'v1.0.0 • LastPawn Engine',
                  style: TextStyle(color: AppColors.ivoryMuted, fontSize: 11),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDesktopMenuItem({
    required int index,
    required IconData icon,
    required IconData activeIcon,
    required String title,
    required String subtitle,
  }) {
    final bool isSelected = _currentIndex == index;

    return InkWell(
      onTap: () {
        debugPrint('[DEV CLICK] Desktop Sidebar item clicked: $title ($index)');
        setState(() => _currentIndex = index);
      },
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.gold.withAlpha(30) : Colors.transparent,
          borderRadius: BorderRadius.circular(14),
          border: isSelected
              ? Border.all(color: AppColors.gold.withAlpha(100), width: 1)
              : null,
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: isSelected
                    ? AppColors.gold.withAlpha(40)
                    : AppColors.surfaceCard,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                isSelected ? activeIcon : icon,
                color: isSelected ? AppColors.gold : AppColors.ivoryMuted,
                size: 20,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: isSelected ? AppColors.gold : AppColors.ivory,
                      fontWeight: isSelected
                          ? FontWeight.bold
                          : FontWeight.w500,
                      fontSize: 13,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      color: AppColors.ivoryMuted,
                      fontSize: 10,
                    ),
                  ),
                ],
              ),
            ),
            if (isSelected)
              Container(
                width: 6,
                height: 6,
                decoration: const BoxDecoration(
                  color: AppColors.gold,
                  shape: BoxShape.circle,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildSideMenu(BuildContext context) {
    return Drawer(
      backgroundColor: AppColors.surfaceDark,
      child: SafeArea(
        child: Column(
          children: [
            // Premium Brand Header
            Container(
              padding: const EdgeInsets.all(20),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [AppColors.backgroundDark, AppColors.surfaceDark],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                border: Border(
                  bottom: BorderSide(color: AppColors.surfaceCard, width: 1.5),
                ),
              ),
              child: Row(
                children: [
                  const AppLogo(size: 44, showBorder: true),
                  const SizedBox(width: 14),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text(
                        'LAST PAWN',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: AppColors.gold,
                          letterSpacing: 2.0,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          Container(
                            width: 6,
                            height: 6,
                            decoration: const BoxDecoration(
                              color: AppColors.success,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 6),
                          const Text(
                            'Connected',
                            style: TextStyle(
                              fontSize: 11,
                              color: AppColors.ivoryMuted,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 12),

            // Mini Player Card
            _buildMiniPlayerCard(),

            const SizedBox(height: 16),

            // Navigation Items List
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                children: [
                  _buildMobileMenuItem(
                    index: 0,
                    icon: Icons.sports_esports_outlined,
                    activeIcon: Icons.sports_esports,
                    title: 'Play',
                    subtitle: 'Game Modes & PvP',
                  ),
                  const SizedBox(height: 6),
                  _buildMobileMenuItem(
                    index: 1,
                    icon: Icons.school_outlined,
                    activeIcon: Icons.school,
                    title: 'Learn',
                    subtitle: 'Puzzles & Training',
                  ),
                  const SizedBox(height: 6),
                  _buildMobileMenuItem(
                    index: 2,
                    icon: Icons.bar_chart_outlined,
                    activeIcon: Icons.bar_chart,
                    title: 'Stats',
                    subtitle: 'Match History & Performance',
                  ),
                  const SizedBox(height: 6),
                  _buildMobileMenuItem(
                    index: 3,
                    icon: Icons.person_outline,
                    activeIcon: Icons.person,
                    title: 'Profile',
                    subtitle: 'Account Settings & Rating',
                  ),
                  const SizedBox(height: 6),
                  ListTile(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    leading: const Icon(
                      Icons.settings,
                      color: AppColors.gold,
                      size: 20,
                    ),
                    title: const Text(
                      'Settings',
                      style: TextStyle(
                        color: AppColors.ivory,
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                    subtitle: const Text(
                      'Preferences & Account',
                      style: TextStyle(
                        color: AppColors.ivoryMuted,
                        fontSize: 11,
                      ),
                    ),
                    onTap: () {
                      debugPrint('[DEV CLICK] Side Menu: Settings clicked');
                      Navigator.pop(context);
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const SettingsScreen(),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 6),
                  ListTile(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    leading: Icon(
                      FirebaseHelper().isAnonymous ? Icons.login : Icons.logout,
                      color: FirebaseHelper().isAnonymous
                          ? AppColors.gold
                          : Colors.redAccent,
                      size: 20,
                    ),
                    title: Text(
                      FirebaseHelper().isAnonymous
                          ? 'Sign In / Register'
                          : 'Sign Out Account',
                      style: TextStyle(
                        color: FirebaseHelper().isAnonymous
                            ? AppColors.gold
                            : Colors.redAccent,
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                    subtitle: Text(
                      FirebaseHelper().isAnonymous
                          ? 'Pass & Play only'
                          : 'Online & Engine active',
                      style: const TextStyle(
                        color: AppColors.ivoryMuted,
                        fontSize: 11,
                      ),
                    ),
                    onTap: () async {
                      final navigator = Navigator.of(context);
                      navigator.pop();
                      if (FirebaseHelper().isAnonymous) {
                        navigator.push(
                          MaterialPageRoute(
                            builder: (context) => const AuthScreen(),
                          ),
                        );
                      } else {
                        await FirebaseHelper().signOut();
                        if (!mounted) return;
                        navigator.pushAndRemoveUntil(
                          MaterialPageRoute(
                            builder: (context) => const AuthScreen(),
                          ),
                          (route) => false,
                        );
                      }
                    },
                  ),
                ],
              ),
            ),

            const Divider(color: AppColors.surfaceCard, height: 1),

            // Footer
            const Padding(
              padding: EdgeInsets.all(16),
              child: Center(
                child: Text(
                  'v1.0.0 • LastPawn Engine',
                  style: TextStyle(color: AppColors.ivoryMuted, fontSize: 11),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMobileMenuItem({
    required int index,
    required IconData icon,
    required IconData activeIcon,
    required String title,
    required String subtitle,
  }) {
    final bool isSelected = _currentIndex == index;
    return InkWell(
      onTap: () {
        debugPrint('[DEV CLICK] Side Menu item clicked: $title ($index)');
        setState(() => _currentIndex = index);
        Navigator.pop(context);
      },
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.gold.withAlpha(30) : Colors.transparent,
          borderRadius: BorderRadius.circular(14),
          border: isSelected
              ? Border.all(color: AppColors.gold.withAlpha(100), width: 1)
              : null,
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: isSelected
                    ? AppColors.gold.withAlpha(40)
                    : AppColors.surfaceCard,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                isSelected ? activeIcon : icon,
                color: isSelected ? AppColors.gold : AppColors.ivoryMuted,
                size: 20,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: isSelected ? AppColors.gold : AppColors.ivory,
                      fontWeight: isSelected
                          ? FontWeight.bold
                          : FontWeight.w500,
                      fontSize: 14,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      color: AppColors.ivoryMuted,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
            if (isSelected)
              Container(
                width: 6,
                height: 6,
                decoration: const BoxDecoration(
                  color: AppColors.gold,
                  shape: BoxShape.circle,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildMiniPlayerCard() {
    final uid = FirebaseHelper().currentUserId;

    if (uid == null) {
      return _buildMiniPlayerCardContent(
        name: AppDefaults.playerName,
        statsText: AppDefaults.miniCardStats,
      );
    }

    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: FirebaseHelper().streamUserProfile(uid),
      builder: (context, profileSnapshot) {
        final profileData = profileSnapshot.data?.data();
        final name = profileData?['name'] as String? ?? AppDefaults.playerName;

        return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
          stream: FirebaseHelper().streamUserStats(uid),
          builder: (context, statsSnapshot) {
            final statsData = statsSnapshot.data?.data();
            final elo =
                (statsData?['elo'] as num?)?.toInt() ?? AppDefaults.playerElo;
            final winRate =
                statsData?['winRate'] as String? ?? AppDefaults.winRate;

            return _buildMiniPlayerCardContent(
              name: name,
              statsText: '$elo Elo • $winRate Win',
            );
          },
        );
      },
    );
  }

  Widget _buildMiniPlayerCardContent({
    required String name,
    required String statsText,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.surfaceCard,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.gold.withAlpha(40)),
        ),
        child: Row(
          children: [
            const CircleAvatar(
              radius: 18,
              backgroundColor: AppColors.backgroundDark,
              child: Icon(Icons.person, color: AppColors.gold, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    style: const TextStyle(
                      color: AppColors.ivory,
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                  ),
                  Text(
                    statsText,
                    style: const TextStyle(
                      color: AppColors.ivoryMuted,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
