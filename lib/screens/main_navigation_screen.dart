import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';

import '../core/config/app_defaults.dart';
import '../core/providers/navigation_state_provider.dart';
import '../core/services/firebase_helper.dart';
import '../core/services/friends_service.dart';
import '../core/services/presence_heartbeat_service.dart';
import '../core/services/pvp_socket_service.dart';
import '../core/theme/app_colors.dart';
import '../core/widgets/app_logo.dart';
import 'auth/widgets/auth_prompt_dialog.dart';
import 'bot/bot_roster_screen.dart';
import 'dashboard/dashboard_screen.dart';
import 'friends/friends_screen.dart';
import 'learn/learn_tab_screen.dart';
import 'notifications/notifications_sheet.dart';
import 'profile/profile_tab_screen.dart';
import 'puzzles/puzzles_map_screen.dart';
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
  StreamSubscription? _friendReqSub;
  StreamSubscription? _inviteSub;

  @override
  void initState() {
    super.initState();
    if (!FirebaseHelper().isAnonymous &&
        !FirebaseHelper().requiresEmailVerification) {
      PresenceHeartbeatService().start();
    }
    _friendReqSub = PvPSocketService().onFriendRequestReceived.listen((data) {
      if (!mounted) return;
      final fromName = (data['fromName'] as String?) ?? 'A player';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('$fromName sent you a friend request'),
          action: SnackBarAction(
            label: 'VIEW',
            textColor: AppColors.gold,
            onPressed: () => NotificationsSheet.show(context),
          ),
        ),
      );
      PresenceHeartbeatService().sendPing();
    });
    _inviteSub = PvPSocketService().onMatchInviteReceived.listen((data) {
      if (!mounted) return;
      final fromName = (data['fromName'] as String?) ?? 'A friend';
      final tc = (data['timeControl'] as String?) ?? '10+0';
      final inviteId = (data['inviteId'] as String?) ?? '';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 8),
          backgroundColor: AppColors.surfaceCard,
          content: Text(
            '$fromName challenged you ($tc)',
            style: const TextStyle(color: Colors.white),
          ),
          action: SnackBarAction(
            label: 'ACCEPT',
            textColor: AppColors.gold,
            onPressed: () async {
              if (inviteId.isEmpty) {
                NotificationsSheet.show(context);
                return;
              }
              final res = await FriendsService().respondMatchInvite(
                inviteId: inviteId,
                action: 'accept',
                socketId: PvPSocketService().socketId,
              );
              if (!mounted) return;
              if (res['status'] == 'ACCEPTED') {
                openAcceptedInviteMatch(context, res);
              } else {
                NotificationsSheet.show(context);
              }
            },
          ),
        ),
      );
      PresenceHeartbeatService().sendPing();
    });
  }

  @override
  void dispose() {
    _friendReqSub?.cancel();
    _inviteSub?.cancel();
    super.dispose();
  }

  void _openDrawer() {
    _scaffoldKey.currentState?.openDrawer();
  }

  void _openBots({required bool isDrawer, required bool isSplitScreen}) {
    if (isDrawer) Navigator.pop(context);
    if (FirebaseHelper().isAnonymous) {
      AuthPromptDialog.show(context, 'Stockfish AI Computer');
      return;
    }
    if (isSplitScreen) {
      setState(() => _currentIndex = 0);
      NavigationStateProvider().navigateToBotRoster();
    } else {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (context) => const BotRosterScreen()),
      );
    }
  }

  void _selectTab(
    int index, {
    required bool isDrawer,
    required bool isSplitScreen,
  }) {
    if (isDrawer) Navigator.pop(context);

    if (isSplitScreen) {
      // On split/wide screens the left chessboard stays constant and the
      // selected page always opens on the right panel.
      setState(() => _currentIndex = index);
      NavigationStateProvider().selectNavTab(index);
    } else if (index == 4) {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (context) => const SettingsScreen()),
      );
    } else if (index == 6) {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (context) => const PuzzlesMapScreen()),
      );
    } else if (index == 7) {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (context) => const FriendsScreen()),
      );
    } else {
      setState(() => _currentIndex = index == 5 ? 2 : index);
    }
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
        final bool isSplitScreen = constraints.maxWidth >= 750;

        if (isDesktop) {
          return Scaffold(
            body: Row(
              children: [
                SizedBox(
                  width: 212,
                  child: _buildSidebarContent(
                    context,
                    isDrawer: false,
                    isSplitScreen: true,
                  ),
                ),
                const VerticalDivider(
                  thickness: 1,
                  width: 1,
                  color: AppColors.surfaceCard,
                ),
                Expanded(child: DashboardScreen(onOpenDrawer: _openDrawer)),
              ],
            ),
          );
        }

        // On unfolded foldables / tablets (750–999px), keep DashboardScreen
        // mounted so the left chessboard stays constant and drawer taps open
        // each page in the right panel.
        return Scaffold(
          key: _scaffoldKey,
          drawer: Drawer(
            width: 260,
            backgroundColor: AppColors.surfaceDark,
            child: _buildSidebarContent(
              context,
              isDrawer: true,
              isSplitScreen: isSplitScreen,
            ),
          ),
          body: isSplitScreen
              ? DashboardScreen(onOpenDrawer: _openDrawer)
              : IndexedStack(
                  index: _currentIndex < pages.length ? _currentIndex : 0,
                  children: pages,
                ),
        );
      },
    );
  }

  Widget _buildSidebarContent(
    BuildContext context, {
    required bool isDrawer,
    required bool isSplitScreen,
  }) {
    final navProvider = NavigationStateProvider();

    return Container(
      color: AppColors.surfaceDark,
      child: SafeArea(
        child: ListenableBuilder(
          listenable: navProvider,
          builder: (context, _) {
            final bool isBotRosterActive =
                isSplitScreen &&
                navProvider.currentRoute == DashboardPanelRoute.botRoster;
            final int activeIndex = isSplitScreen
                ? navProvider.activeNavIndex
                : _currentIndex;

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildBrandHeader(),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 12,
                    ),
                    children: [
                      _buildGroupLabel('PLAY'),
                      _buildNavItem(
                        icon: Icons.sports_esports_outlined,
                        activeIcon: Icons.sports_esports,
                        label: 'Play',
                        isSelected: activeIndex == 0 && !isBotRosterActive,
                        onTap: () => _selectTab(
                          0,
                          isDrawer: isDrawer,
                          isSplitScreen: isSplitScreen,
                        ),
                      ),
                      _buildNavItem(
                        icon: Icons.smart_toy_outlined,
                        activeIcon: Icons.smart_toy,
                        label: 'Bots',
                        isSelected: isBotRosterActive,
                        onTap: () => _openBots(
                          isDrawer: isDrawer,
                          isSplitScreen: isSplitScreen,
                        ),
                      ),

                      const SizedBox(height: 14),
                      _buildGroupLabel('PROGRESS'),
                      _buildNavItem(
                        icon: Icons.school_outlined,
                        activeIcon: Icons.school,
                        label: 'Learn',
                        isSelected: activeIndex == 1,
                        onTap: () => _selectTab(
                          1,
                          isDrawer: isDrawer,
                          isSplitScreen: isSplitScreen,
                        ),
                      ),
                      _buildNavItem(
                        icon: Icons.extension_outlined,
                        activeIcon: Icons.extension,
                        label: 'Puzzles',
                        isSelected: activeIndex == 6,
                        onTap: () => _selectTab(
                          6,
                          isDrawer: isDrawer,
                          isSplitScreen: isSplitScreen,
                        ),
                      ),
                      _buildNavItem(
                        icon: Icons.bar_chart_outlined,
                        activeIcon: Icons.bar_chart,
                        label: 'Stats',
                        isSelected: activeIndex == 2,
                        onTap: () => _selectTab(
                          2,
                          isDrawer: isDrawer,
                          isSplitScreen: isSplitScreen,
                        ),
                      ),
                      _buildNavItem(
                        icon: Icons.history,
                        activeIcon: Icons.history,
                        label: 'Recent Matches',
                        isSelected: activeIndex == 5,
                        onTap: () => _selectTab(
                          5,
                          isDrawer: isDrawer,
                          isSplitScreen: isSplitScreen,
                        ),
                      ),

                      const SizedBox(height: 14),
                      _buildGroupLabel('SOCIAL'),
                      _buildNavItem(
                        icon: Icons.people_outline,
                        activeIcon: Icons.people,
                        label: 'Friends',
                        isSelected: activeIndex == 7,
                        onTap: () => _selectTab(
                          7,
                          isDrawer: isDrawer,
                          isSplitScreen: isSplitScreen,
                        ),
                      ),
                      ListenableBuilder(
                        listenable: PresenceHeartbeatService(),
                        builder: (context, _) {
                          final totalUnread =
                              PresenceHeartbeatService().pendingRequests +
                              PresenceHeartbeatService().pendingInvites;
                          return _buildNavItem(
                            icon: Icons.notifications_outlined,
                            activeIcon: Icons.notifications,
                            label: totalUnread > 0
                                ? 'Alerts ($totalUnread)'
                                : 'Notifications',
                            isSelected: false,
                            onTap: () {
                              if (isDrawer) Navigator.pop(context);
                              NotificationsSheet.show(context);
                            },
                          );
                        },
                      ),

                      const SizedBox(height: 14),
                      _buildGroupLabel('ACCOUNT'),
                      _buildNavItem(
                        icon: Icons.person_outline,
                        activeIcon: Icons.person,
                        label: 'Profile',
                        isSelected: activeIndex == 3,
                        onTap: () => _selectTab(
                          3,
                          isDrawer: isDrawer,
                          isSplitScreen: isSplitScreen,
                        ),
                      ),
                      _buildNavItem(
                        icon: Icons.settings_outlined,
                        activeIcon: Icons.settings,
                        label: 'Settings',
                        isSelected: activeIndex == 4,
                        onTap: () => _selectTab(
                          4,
                          isDrawer: isDrawer,
                          isSplitScreen: isSplitScreen,
                        ),
                      ),
                    ],
                  ),
                ),
                const Divider(
                  height: 1,
                  thickness: 1,
                  color: AppColors.surfaceCard,
                ),
                _buildFooterPlayerCard(
                  isDrawer: isDrawer,
                  isSplitScreen: isSplitScreen,
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildBrandHeader() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      decoration: const BoxDecoration(
        border: Border(
          bottom: BorderSide(color: AppColors.surfaceCard, width: 1),
        ),
      ),
      child: Row(
        children: [
          const AppLogo(size: 30, showBorder: true),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'LAST PAWN',
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: AppColors.gold,
                    letterSpacing: 1.6,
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
                    const SizedBox(width: 5),
                    const Text(
                      'Online',
                      style: TextStyle(
                        fontSize: 10,
                        color: AppColors.ivoryMuted,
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

  Widget _buildGroupLabel(String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 2, 10, 6),
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.bold,
          color: AppColors.ivoryMuted,
          letterSpacing: 1.4,
        ),
      ),
    );
  }

  Widget _buildNavItem({
    required IconData icon,
    required IconData activeIcon,
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Material(
        color: isSelected ? AppColors.gold.withAlpha(24) : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          hoverColor: AppColors.surfaceCard,
          child: SizedBox(
            height: 38,
            child: Row(
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  width: 3,
                  height: isSelected ? 20 : 0,
                  decoration: BoxDecoration(
                    color: isSelected ? AppColors.gold : Colors.transparent,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(width: 9),
                Icon(
                  isSelected ? activeIcon : icon,
                  size: 18,
                  color: isSelected ? AppColors.gold : AppColors.ivoryMuted,
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Text(
                    label,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: isSelected
                          ? FontWeight.w700
                          : FontWeight.w500,
                      color: isSelected ? AppColors.gold : AppColors.ivory,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFooterPlayerCard({
    required bool isDrawer,
    required bool isSplitScreen,
  }) {
    final uid = FirebaseHelper().currentUserId;

    if (uid == null) {
      return _buildFooterPlayerContent(
        name: AppDefaults.playerName,
        statsText: AppDefaults.miniCardStats,
        isDrawer: isDrawer,
        isSplitScreen: isSplitScreen,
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

            return _buildFooterPlayerContent(
              name: name,
              statsText: '$elo Elo • $winRate',
              isDrawer: isDrawer,
              isSplitScreen: isSplitScreen,
            );
          },
        );
      },
    );
  }

  Widget _buildFooterPlayerContent({
    required String name,
    required String statsText,
    required bool isDrawer,
    required bool isSplitScreen,
  }) {
    return Padding(
      padding: const EdgeInsets.all(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () =>
            _selectTab(3, isDrawer: isDrawer, isSplitScreen: isSplitScreen),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: AppColors.surfaceCard,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: AppColors.gold.withAlpha(35)),
          ),
          child: Row(
            children: [
              const CircleAvatar(
                radius: 15,
                backgroundColor: AppColors.backgroundDark,
                child: Icon(Icons.person, color: AppColors.gold, size: 17),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      name,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.ivory,
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                      ),
                    ),
                    Text(
                      statsText,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.ivoryMuted,
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
