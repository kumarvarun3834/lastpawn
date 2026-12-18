import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/config/app_defaults.dart';
import '../../core/services/firebase_helper.dart';
import '../../core/theme/app_colors.dart';
import '../auth/auth_screen.dart';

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

  String currentName = AppDefaults.playerName;
  String currentUsername = 'player_0001';

  void _showEditProfileDialog() {
    final nameController = TextEditingController(text: currentName);
    final usernameController = TextEditingController(text: currentUsername);

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.surfaceCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: AppColors.gold, width: 1.5),
        ),
        title: const Text(
          'Edit Profile',
          textAlign: TextAlign.center,
          style: TextStyle(color: AppColors.gold, fontWeight: FontWeight.bold),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Display Name (User Managed)',
              style: TextStyle(color: AppColors.ivoryMuted, fontSize: 12),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: nameController,
              style: const TextStyle(color: AppColors.ivory),
              decoration: InputDecoration(
                filled: true,
                fillColor: AppColors.backgroundDark,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Username Handle (User Managed)',
              style: TextStyle(color: AppColors.ivoryMuted, fontSize: 12),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: usernameController,
              style: const TextStyle(color: AppColors.ivory),
              decoration: InputDecoration(
                prefixText: '@',
                prefixStyle: const TextStyle(color: AppColors.gold),
                filled: true,
                fillColor: AppColors.backgroundDark,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'Note: Elo ratings, Rank tiers, and match stats are managed automatically by the backend.',
              style: TextStyle(color: AppColors.ivoryMuted, fontSize: 11),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text(
              'Cancel',
              style: TextStyle(color: AppColors.ivoryMuted),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.gold,
              foregroundColor: AppColors.backgroundDark,
            ),
            onPressed: () async {
              final uid = FirebaseHelper().currentUserId;
              final newName = nameController.text.trim();
              final newUsername = usernameController.text.trim();

              if (uid != null) {
                final messenger = ScaffoldMessenger.of(context);
                final navigator = Navigator.of(context);
                final success = await FirebaseHelper().updateUserProfile(
                  uid: uid,
                  name: newName,
                  username: newUsername,
                );
                if (!mounted) return;
                navigator.pop();
                messenger.showSnackBar(
                  SnackBar(
                    content: Text(
                      success
                          ? 'Profile updated successfully!'
                          : 'Username already taken or invalid.',
                    ),
                  ),
                );
              } else {
                setState(() {
                  if (newName.isNotEmpty) currentName = newName;
                  if (newUsername.isNotEmpty) {
                    currentUsername = newUsername.toLowerCase();
                  }
                });
                Navigator.pop(context);
              }
            },
            child: const Text(
              'Save',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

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
        actions: [
          IconButton(
            iconSize: 20,
            icon: const Icon(Icons.edit, color: AppColors.gold),
            tooltip: 'Edit Profile',
            onPressed: _showEditProfileDialog,
          ),
        ],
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
    final uid = FirebaseHelper().currentUserId;

    if (uid == null) {
      return _buildProfileHeaderContent(
        name: currentName,
        username: currentUsername,
        elo: AppDefaults.playerElo,
        rank: AppDefaults.playerRank,
      );
    }

    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: FirebaseHelper().streamUserProfile(uid),
      builder: (context, profileSnapshot) {
        final profileData = profileSnapshot.data?.data();
        final name = profileData?['name'] as String? ?? currentName;
        final username = profileData?['username'] as String? ?? currentUsername;

        return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
          stream: FirebaseHelper().streamUserStats(uid),
          builder: (context, statsSnapshot) {
            final statsData = statsSnapshot.data?.data();
            final elo =
                (statsData?['elo'] as num?)?.toInt() ?? AppDefaults.playerElo;
            final rank =
                statsData?['rank'] as String? ?? AppDefaults.playerRank;

            return _buildProfileHeaderContent(
              name: name,
              username: username,
              elo: elo,
              rank: rank,
            );
          },
        );
      },
    );
  }

  Widget _buildProfileHeaderContent({
    required String name,
    required String username,
    required int elo,
    required String rank,
  }) {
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
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      name,
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: AppColors.gold,
                      ),
                    ),
                    IconButton(
                      icon: const Icon(
                        Icons.edit,
                        color: AppColors.gold,
                        size: 18,
                      ),
                      tooltip: 'Edit Name & Handle',
                      onPressed: _showEditProfileDialog,
                    ),
                  ],
                ),
                Text(
                  '@$username',
                  style: const TextStyle(
                    color: AppColors.ivoryMuted,
                    fontSize: 12,
                  ),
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
                      child: Text(
                        'ELO $elo',
                        style: const TextStyle(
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
                      child: Text(
                        rank,
                        style: const TextStyle(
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
          const Divider(height: 1),
          ListTile(
            leading: Icon(
              FirebaseHelper().isAnonymous ? Icons.login : Icons.logout,
              color: FirebaseHelper().isAnonymous
                  ? AppColors.gold
                  : Colors.redAccent,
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
              ),
            ),
            subtitle: Text(
              FirebaseHelper().isAnonymous
                  ? 'Sign in to sync your stats across devices'
                  : 'Logged in as ${FirebaseHelper().currentUser?.email ?? "User"}',
              style: const TextStyle(color: AppColors.ivoryMuted, fontSize: 11),
            ),
            onTap: () async {
              if (FirebaseHelper().isAnonymous) {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => const AuthScreen()),
                );
              } else {
                await FirebaseHelper().signOut();
                if (!mounted) return;
                Navigator.pushAndRemoveUntil(
                  context,
                  MaterialPageRoute(builder: (context) => const AuthScreen()),
                  (route) => false,
                );
              }
            },
          ),
        ],
      ),
    );
  }
}
