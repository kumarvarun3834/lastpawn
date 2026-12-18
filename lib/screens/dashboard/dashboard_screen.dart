import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/app_logo.dart';
import 'widgets/game_mode_card.dart';
import 'widgets/game_setup_modal.dart';
import 'widgets/quick_access_section.dart';
import 'widgets/recent_matches_section.dart';

class DashboardScreen extends StatelessWidget {
  final VoidCallback? onOpenDrawer;

  const DashboardScreen({super.key, this.onOpenDrawer});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 44,
        leading: IconButton(
          iconSize: 20,
          icon: const Icon(Icons.menu, color: AppColors.gold),
          onPressed: () {
            debugPrint('[DEV CLICK] Hamburger menu clicked in Dashboard');
            onOpenDrawer?.call();
          },
        ),
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: const [
            AppLogo(size: 24, showBorder: false),
            SizedBox(width: 8),
            Text(
              'LAST PAWN',
              style: TextStyle(
                color: AppColors.gold,
                fontWeight: FontWeight.bold,
                fontSize: 14,
                letterSpacing: 1.2,
              ),
            ),
          ],
        ),
        backgroundColor: AppColors.surfaceDark,
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final double width = constraints.maxWidth;

            bool isSmall = width < 600;
            bool isExtraLarge = width >= 1200;

            final contentWidth = isExtraLarge ? 1200.0 : width;

            return Center(
              child: SizedBox(
                width: contentWidth,
                child: SingleChildScrollView(
                  padding: EdgeInsets.all(isSmall ? 16.0 : 24.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Header & Identity (Removed per user feedback)

                      const SizedBox(height: 16),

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

                      // Game Modes
                      _buildGameModes(context, width),

                      const SizedBox(height: 32),

                      // Additional Sections
                      if (!isSmall) ...[
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Expanded(child: QuickAccessSection()),
                            const SizedBox(width: 24),
                            const Expanded(child: RecentMatchesSection()),
                          ],
                        ),
                      ] else ...[
                        const QuickAccessSection(),
                        const SizedBox(height: 24),
                        const RecentMatchesSection(),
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

  Widget _buildGameModes(BuildContext context, double width) {
    bool isWide = width >= 900;

    var onlineMultiplayer = GameModeCard(
      title: 'Play Online',
      subtitle: 'Matchmaking & custom rooms',
      icon: Icons.public,
      layout: isWide ? GameModeCardLayout.standard : GameModeCardLayout.primary,
      onTap: () {
        GameSetupModal.show(context, GameModeType.online);
      },
    );

    var playVsBot = GameModeCard(
      title: 'Play Computer',
      subtitle: 'Stockfish engine',
      icon: Icons.smart_toy_outlined,
      layout: isWide ? GameModeCardLayout.standard : GameModeCardLayout.square,
      onTap: () {
        GameSetupModal.show(context, GameModeType.bot);
      },
    );

    var passAndPlay = GameModeCard(
      title: 'Pass & Play',
      subtitle: 'Local 1v1 match',
      icon: Icons.people_outline,
      layout: isWide ? GameModeCardLayout.standard : GameModeCardLayout.square,
      onTap: () {
        GameSetupModal.show(context, GameModeType.local);
      },
    );

    if (isWide) {
      return Row(
        children: [
          Expanded(child: onlineMultiplayer),
          const SizedBox(width: 16),
          Expanded(child: playVsBot),
          const SizedBox(width: 16),
          Expanded(child: passAndPlay),
        ],
      );
    } else {
      return Column(
        children: [
          onlineMultiplayer,
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(child: playVsBot),
              const SizedBox(width: 16),
              Expanded(child: passAndPlay),
            ],
          ),
        ],
      );
    }
  }
}
