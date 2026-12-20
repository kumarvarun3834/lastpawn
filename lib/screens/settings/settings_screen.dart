import 'package:material_ui/material_ui.dart';

import '../../core/config/app_defaults.dart';
import '../../core/services/firebase_helper.dart';
import '../../core/theme/app_colors.dart';
import '../admin/admin_panel_screen.dart';
import '../auth/auth_screen.dart';

class SettingsScreen extends StatefulWidget {
  final bool isEmbedded;

  const SettingsScreen({super.key, this.isEmbedded = false});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool soundEnabled = AppDefaults.defaultSoundEnabled;
  bool hapticsEnabled = AppDefaults.defaultHapticsEnabled;
  bool autoFlipBoard = AppDefaults.defaultAutoFlipBoard;
  String selectedTheme = AppDefaults.defaultTheme;

  @override
  Widget build(BuildContext context) {
    final user = FirebaseHelper().currentUser;
    final bool isGuest = FirebaseHelper().isAnonymous;
    final bool isDesktop = MediaQuery.of(context).size.width >= 1000;

    return Scaffold(
      appBar: (isDesktop || widget.isEmbedded)
          ? null
          : AppBar(
              toolbarHeight: 44,
              title: const Text(
                'SETTINGS & ACCOUNT',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: AppColors.gold,
                  letterSpacing: 1.2,
                ),
              ),
              backgroundColor: AppColors.surfaceDark,
              iconTheme: const IconThemeData(color: AppColors.gold, size: 20),
            ),
      backgroundColor: AppColors.backgroundDark,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >= 800;
            final contentWidth = isWide ? 900.0 : constraints.maxWidth;

            return Align(
              alignment: Alignment.topCenter,
              child: SizedBox(
                width: contentWidth,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // 1. Account & Security Section
                      const Text(
                        'ACCOUNT & SECURITY',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: AppColors.gold,
                          letterSpacing: 1.5,
                        ),
                      ),
                      const SizedBox(height: 12),

                      Card(
                        color: AppColors.surfaceCard,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                          side: const BorderSide(color: AppColors.surfaceDark),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(16.0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  CircleAvatar(
                                    radius: 22,
                                    backgroundColor: AppColors.backgroundDark,
                                    child: Icon(
                                      isGuest
                                          ? Icons.no_accounts
                                          : Icons.person,
                                      color: AppColors.gold,
                                      size: 24,
                                    ),
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          isGuest
                                              ? 'Guest / Anonymous Account'
                                              : (user?.displayName ??
                                                    'Player Account'),
                                          style: const TextStyle(
                                            color: AppColors.ivory,
                                            fontWeight: FontWeight.bold,
                                            fontSize: 15,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          isGuest
                                              ? 'Guest (Pass & Play Only)'
                                              : (user?.email ??
                                                    'Registered User'),
                                          style: const TextStyle(
                                            color: AppColors.ivoryMuted,
                                            fontSize: 12,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 16),
                              if (isGuest) ...[
                                Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: AppColors.backgroundDark,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: AppColors.gold.withAlpha(60),
                                    ),
                                  ),
                                  child: const Row(
                                    children: [
                                      Icon(
                                        Icons.info_outline,
                                        color: AppColors.gold,
                                        size: 20,
                                      ),
                                      SizedBox(width: 10),
                                      Expanded(
                                        child: Text(
                                          'Guest mode restricts online PvP and Stockfish AI. Sign in to link your account and save ratings!',
                                          style: TextStyle(
                                            color: AppColors.ivoryMuted,
                                            fontSize: 11,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 14),
                                ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppColors.gold,
                                    foregroundColor: AppColors.backgroundDark,
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 12,
                                      horizontal: 16,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  ),
                                  icon: const Icon(Icons.login, size: 18),
                                  label: const Text(
                                    'SIGN IN / REGISTER ACCOUNT',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 12,
                                    ),
                                  ),
                                  onPressed: () {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (context) =>
                                            const AuthScreen(),
                                      ),
                                    );
                                  },
                                ),
                              ] else ...[
                                OutlinedButton.icon(
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: Colors.redAccent,
                                    side: const BorderSide(
                                      color: Colors.redAccent,
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 12,
                                      horizontal: 16,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  ),
                                  icon: const Icon(Icons.logout, size: 18),
                                  label: const Text(
                                    'SIGN OUT OF ACCOUNT',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 12,
                                    ),
                                  ),
                                  onPressed: () async {
                                    final messenger = ScaffoldMessenger.of(
                                      context,
                                    );
                                    final navigator = Navigator.of(context);
                                    await FirebaseHelper().signOut();
                                    if (!mounted) return;
                                    navigator.pushAndRemoveUntil(
                                      MaterialPageRoute(
                                        builder: (context) =>
                                            const AuthScreen(),
                                      ),
                                      (route) => false,
                                    );
                                    messenger.showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          'Signed out successfully.',
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),

                      const SizedBox(height: 28),

                      // 2. Application Preferences Section
                      const Text(
                        'APPLICATION PREFERENCES',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: AppColors.gold,
                          letterSpacing: 1.5,
                        ),
                      ),
                      const SizedBox(height: 12),

                      Card(
                        color: AppColors.surfaceCard,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                          side: const BorderSide(color: AppColors.surfaceDark),
                        ),
                        child: Column(
                          children: [
                            ListTile(
                              leading: const Icon(
                                Icons.palette,
                                color: AppColors.gold,
                              ),
                              title: const Text(
                                'Board Theme',
                                style: TextStyle(color: AppColors.ivory),
                              ),
                              subtitle: Text(
                                selectedTheme,
                                style: const TextStyle(
                                  color: AppColors.ivoryMuted,
                                  fontSize: 12,
                                ),
                              ),
                              trailing: DropdownButton<String>(
                                value: selectedTheme,
                                dropdownColor: AppColors.surfaceCard,
                                underline: const SizedBox(),
                                items: AppDefaults.availableThemes
                                    .map(
                                      (theme) => DropdownMenuItem(
                                        value: theme,
                                        child: Text(
                                          theme,
                                          style: const TextStyle(
                                            color: AppColors.gold,
                                          ),
                                        ),
                                      ),
                                    )
                                    .toList(),
                                onChanged: (val) {
                                  if (val != null) {
                                    setState(() => selectedTheme = val);
                                  }
                                },
                              ),
                            ),
                            const Divider(
                              height: 1,
                              color: AppColors.surfaceDark,
                            ),
                            SwitchListTile(
                              activeTrackColor: AppColors.gold,
                              secondary: const Icon(
                                Icons.volume_up,
                                color: AppColors.gold,
                              ),
                              title: const Text(
                                'Move Sound Effects',
                                style: TextStyle(color: AppColors.ivory),
                              ),
                              value: soundEnabled,
                              onChanged: (val) =>
                                  setState(() => soundEnabled = val),
                            ),
                            const Divider(
                              height: 1,
                              color: AppColors.surfaceDark,
                            ),
                            SwitchListTile(
                              activeTrackColor: AppColors.gold,
                              secondary: const Icon(
                                Icons.vibration,
                                color: AppColors.gold,
                              ),
                              title: const Text(
                                'Haptic Feedback',
                                style: TextStyle(color: AppColors.ivory),
                              ),
                              value: hapticsEnabled,
                              onChanged: (val) =>
                                  setState(() => hapticsEnabled = val),
                            ),
                            const Divider(
                              height: 1,
                              color: AppColors.surfaceDark,
                            ),
                            SwitchListTile(
                              activeTrackColor: AppColors.gold,
                              secondary: const Icon(
                                Icons.screen_rotation,
                                color: AppColors.gold,
                              ),
                              title: const Text(
                                'Auto-Flip Board (Pass & Play)',
                                style: TextStyle(color: AppColors.ivory),
                              ),
                              value: autoFlipBoard,
                              onChanged: (val) =>
                                  setState(() => autoFlipBoard = val),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 24),

                      // 3. Admin Panel Entry (Visible only to active admins in admin/{uid})
                      if (!isGuest && user != null)
                        StreamBuilder<bool>(
                          stream: FirebaseHelper().streamIsActiveAdmin(
                            user.uid,
                          ),
                          builder: (context, snapshot) {
                            if (snapshot.data != true) {
                              return const SizedBox.shrink();
                            }
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                const Text(
                                  'ADMINISTRATION',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.gold,
                                    letterSpacing: 1.5,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Card(
                                  color: AppColors.surfaceCard,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(16),
                                    side: const BorderSide(
                                      color: AppColors.gold,
                                      width: 1,
                                    ),
                                  ),
                                  child: ListTile(
                                    leading: const Icon(
                                      Icons.admin_panel_settings,
                                      color: AppColors.gold,
                                    ),
                                    title: const Text(
                                      'Admin Panel',
                                      style: TextStyle(
                                        color: AppColors.ivory,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    subtitle: const Text(
                                      'Admin registry (admin/uid), backend health & activity',
                                      style: TextStyle(
                                        color: AppColors.ivoryMuted,
                                        fontSize: 12,
                                      ),
                                    ),
                                    trailing: const Icon(
                                      Icons.chevron_right,
                                      color: AppColors.gold,
                                    ),
                                    onTap: () {
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (context) =>
                                              const AdminPanelScreen(),
                                        ),
                                      );
                                    },
                                  ),
                                ),
                                const SizedBox(height: 24),
                              ],
                            );
                          },
                        ),

                      // Footer Engine Info
                      const Center(
                        child: Text(
                          AppDefaults.engineVersion,
                          style: TextStyle(
                            color: AppColors.ivoryMuted,
                            fontSize: 11,
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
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
}
