import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../pvp/local/local_pvp_screen.dart';
import 'widgets/game_mode_card.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('LAST PAWN'),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings, color: AppColors.gold),
            onPressed: () {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Settings modal coming soon!')),
              );
            },
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Hero Brand Header
              Container(
                padding: const EdgeInsets.symmetric(
                  vertical: 24,
                  horizontal: 16,
                ),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [AppColors.surfaceDark, AppColors.surfaceCard],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppColors.gold, width: 1.5),
                  boxShadow: const [
                    BoxShadow(
                      color: Colors.black45,
                      blurRadius: 10,
                      offset: Offset(0, 4),
                    ),
                  ],
                ),
                child: const Column(
                  children: [
                    Icon(
                      Icons.shield_outlined,
                      size: 64,
                      color: AppColors.gold,
                    ),
                    SizedBox(height: 12),
                    Text(
                      'LAST PAWN',
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                        color: AppColors.gold,
                        letterSpacing: 2.0,
                      ),
                    ),
                    SizedBox(height: 6),
                    Text(
                      'Grandmaster Real-time Chess Platform',
                      style: TextStyle(
                        fontSize: 14,
                        color: AppColors.ivoryMuted,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 28),

              const Text(
                'GAME MODES',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: AppColors.gold,
                  letterSpacing: 1.5,
                ),
              ),

              const SizedBox(height: 16),

              // Mode 1: Local Pass & Play (Active)
              GameModeCard(
                title: 'Pass & Play (Local PvP)',
                subtitle: 'Play 1v1 on the same device screen',
                icon: Icons.people_outline,
                badgeText: 'PLAYABLE NOW',
                badgeColor: AppColors.success,
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const LocalPvPScreen(),
                    ),
                  );
                },
              ),

              const SizedBox(height: 16),

              // Mode 2: Online Multiplayer (Coming Soon)
              GameModeCard(
                title: 'Online Multiplayer',
                subtitle: 'Play 1v1 globally via room code or matchmaking',
                icon: Icons.public,
                badgeText: 'PHASE 2',
                badgeColor: AppColors.gold,
                onTap: () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'Online Multiplayer (Phase 2) is under construction.',
                      ),
                    ),
                  );
                },
              ),

              const SizedBox(height: 16),

              // Mode 3: Play vs Bot (Coming Soon)
              GameModeCard(
                title: 'Play vs Bot Engine',
                subtitle: 'Challenge custom C++ Neural Chess AI',
                icon: Icons.smart_toy_outlined,
                badgeText: 'PHASE 3',
                badgeColor: AppColors.warning,
                onTap: () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'Bot Engine (Phase 3) is under construction.',
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
