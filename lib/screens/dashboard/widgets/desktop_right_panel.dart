import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/config/app_defaults.dart';
import '../../../core/providers/navigation_state_provider.dart';
import '../../../core/services/firebase_helper.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/recent_matches_stream.dart';
import 'game_mode_card.dart';

/// Dedicated desktop Play Hub rendered on the right side of the split-screen dashboard.
class DesktopRightPanel extends StatelessWidget {
  final int quickPlayMinutes;
  final String quickPlaySide;
  final ValueChanged<int> onMinutesChanged;
  final ValueChanged<String> onSideChanged;
  final VoidCallback onStartQuickMatch;
  final VoidCallback onPlayComputer;
  final VoidCallback onPlayOnline;
  final VoidCallback onPlayLocal;

  const DesktopRightPanel({
    super.key,
    required this.quickPlayMinutes,
    required this.quickPlaySide,
    required this.onMinutesChanged,
    required this.onSideChanged,
    required this.onStartQuickMatch,
    required this.onPlayComputer,
    required this.onPlayOnline,
    required this.onPlayLocal,
  });

  static const List<int> _timeOptions = [1, 3, 5, 10, 15, 30, 0];

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.backgroundDark,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final double panelWidth = constraints.maxWidth;
          final bool compactModes = panelWidth < 460;
          final bool stackControls = panelWidth < 500;

          return SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 680),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildHeader(context),
                    const SizedBox(height: 18),
                    _buildQuickPlayCard(stackControls: stackControls),
                    const SizedBox(height: 22),
                    _buildSectionLabel('GAME MODES'),
                    const SizedBox(height: 10),
                    _buildGameModesGrid(compact: compactModes),
                    const SizedBox(height: 22),
                    _buildRecentMatchesPanel(context),
                    const SizedBox(height: 16),
                    _buildQuickAccessBar(),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    final firebase = FirebaseHelper();

    return Row(
      children: [
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'PLAY HUB',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: AppColors.ivory,
                  letterSpacing: 1.4,
                ),
              ),
              SizedBox(height: 2),
              Text(
                'Start a match or review your last 10 games',
                style: TextStyle(fontSize: 12, color: AppColors.ivoryMuted),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        StreamBuilder<User?>(
          stream: firebase.authStateChanges,
          initialData: firebase.currentUser,
          builder: (context, authSnap) {
            final user = authSnap.data;
            if (user == null || user.isAnonymous) {
              return _buildStatusPill(
                icon: Icons.person_outline,
                label: 'Guest',
                sublabel: 'Sign in for Elo',
              );
            }

            return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
              stream: firebase.streamUserStats(user.uid),
              builder: (context, statsSnap) {
                final data = statsSnap.data?.data();
                final elo =
                    (data?['elo'] as num?)?.toInt() ?? AppDefaults.playerElo;
                final wins = (data?['wins'] as num?)?.toInt() ?? 0;
                final losses = (data?['losses'] as num?)?.toInt() ?? 0;
                return _buildStatusPill(
                  icon: Icons.emoji_events_outlined,
                  label: '$elo Elo',
                  sublabel: '${wins}W • ${losses}L',
                );
              },
            );
          },
        ),
      ],
    );
  }

  Widget _buildStatusPill({
    required IconData icon,
    required String label,
    required String sublabel,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.surfaceCard,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.gold.withAlpha(65)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: AppColors.gold, size: 16),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: const TextStyle(
                  color: AppColors.gold,
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                ),
              ),
              Text(
                sublabel,
                style: const TextStyle(
                  color: AppColors.ivoryMuted,
                  fontSize: 10,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildQuickPlayCard({required bool stackControls}) {
    final String timeLabel = quickPlayMinutes == 0
        ? 'No Limit'
        : '$quickPlayMinutes min';
    final String sideLabel =
        '${quickPlaySide[0].toUpperCase()}${quickPlaySide.substring(1)}';

    final timeSection = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'TIME CONTROL',
          style: TextStyle(
            color: AppColors.ivoryMuted,
            fontSize: 10,
            fontWeight: FontWeight.bold,
            letterSpacing: 1.0,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: _timeOptions.map((mins) {
            final isSelected = quickPlayMinutes == mins;
            final label = mins == 0 ? '∞' : '${mins}m';
            return _pillButton(
              label: label,
              selected: isSelected,
              onTap: () => onMinutesChanged(mins),
            );
          }).toList(),
        ),
      ],
    );

    final sideSection = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'SIDE',
          style: TextStyle(
            color: AppColors.ivoryMuted,
            fontSize: 10,
            fontWeight: FontWeight.bold,
            letterSpacing: 1.0,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: _pillButton(
                label: 'White',
                selected: quickPlaySide == 'white',
                onTap: () => onSideChanged('white'),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: _pillButton(
                label: 'Random',
                selected: quickPlaySide == 'random',
                onTap: () => onSideChanged('random'),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: _pillButton(
                label: 'Black',
                selected: quickPlaySide == 'black',
                onTap: () => onSideChanged('black'),
              ),
            ),
          ],
        ),
      ],
    );

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.surfaceCard, AppColors.surfaceDark],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.gold.withAlpha(140), width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.gold.withAlpha(30),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.flash_on,
                  color: AppColors.gold,
                  size: 18,
                ),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'QUICK PLAY',
                  style: TextStyle(
                    color: AppColors.gold,
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                    letterSpacing: 1.3,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: AppColors.backgroundDark,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '$timeLabel • $sideLabel',
                  style: const TextStyle(
                    color: AppColors.ivory,
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (stackControls) ...[
            timeSection,
            const SizedBox(height: 12),
            sideSection,
          ] else
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 6, child: timeSection),
                const SizedBox(width: 16),
                Expanded(flex: 5, child: sideSection),
              ],
            ),
          const SizedBox(height: 16),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.gold,
              foregroundColor: AppColors.backgroundDark,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: onStartQuickMatch,
            icon: const Icon(Icons.play_arrow_rounded, size: 20),
            label: const Text(
              'START QUICK MATCH',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 13,
                letterSpacing: 1.1,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _pillButton({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? AppColors.gold : AppColors.backgroundDark,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: selected
                ? AppColors.gold
                : AppColors.ivoryMuted.withAlpha(45),
          ),
        ),
        child: Text(
          label,
          maxLines: 1,
          style: TextStyle(
            fontSize: 11,
            fontWeight: selected ? FontWeight.bold : FontWeight.w500,
            color: selected ? AppColors.backgroundDark : AppColors.ivory,
          ),
        ),
      ),
    );
  }

  Widget _buildGameModesGrid({required bool compact}) {
    final cards = [
      GameModeCard(
        title: 'Computer',
        subtitle: '28 Stockfish Bots',
        icon: Icons.smart_toy_outlined,
        layout: compact
            ? GameModeCardLayout.standard
            : GameModeCardLayout.square,
        onTap: onPlayComputer,
      ),
      GameModeCard(
        title: 'Online PvP',
        subtitle: 'Live Rooms',
        icon: Icons.public,
        layout: compact
            ? GameModeCardLayout.standard
            : GameModeCardLayout.square,
        onTap: onPlayOnline,
      ),
      GameModeCard(
        title: 'Local Play',
        subtitle: 'Pass & Play 1v1',
        icon: Icons.people_outline,
        layout: compact
            ? GameModeCardLayout.standard
            : GameModeCardLayout.square,
        onTap: onPlayLocal,
      ),
    ];

    if (compact) {
      return Column(
        children: [
          cards[0],
          const SizedBox(height: 8),
          cards[1],
          const SizedBox(height: 8),
          cards[2],
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: cards[0]),
        const SizedBox(width: 10),
        Expanded(child: cards[1]),
        const SizedBox(width: 10),
        Expanded(child: cards[2]),
      ],
    );
  }

  Widget _buildRecentMatchesPanel(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surfaceDark,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.surfaceCard, width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.history, color: AppColors.gold, size: 16),
              const SizedBox(width: 8),
              const Text(
                'RECENT MATCHES',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: AppColors.gold,
                  letterSpacing: 1.3,
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.surfaceCard,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: const Text(
                  'Last 10',
                  style: TextStyle(fontSize: 10, color: AppColors.ivoryMuted),
                ),
              ),
              const Spacer(),
              TextButton.icon(
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.gold,
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
                onPressed: () => NavigationStateProvider().selectNavTab(2),
                icon: const Text(
                  'Full Stats',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                ),
                label: const Icon(Icons.arrow_forward, size: 14),
              ),
            ],
          ),
          const SizedBox(height: 10),
          RecentMatchesStream(
            emptyBuilder: (context, message) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Row(
                children: [
                  const Icon(
                    Icons.sports_esports_outlined,
                    color: AppColors.ivoryMuted,
                    size: 18,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      message,
                      style: const TextStyle(
                        color: AppColors.ivoryMuted,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            builder: (context, matches) {
              return Column(
                children: [
                  for (int i = 0; i < matches.length; i++) ...[
                    if (i > 0)
                      const Divider(color: AppColors.surfaceCard, height: 1),
                    _buildMatchRow(matches[i]),
                  ],
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildMatchRow(FormattedMatchSummary match) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 2),
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: AppColors.surfaceCard,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(
              match.matchType == 'Bot' ? Icons.smart_toy : Icons.person,
              color: AppColors.ivoryMuted,
              size: 16,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  match.opponent,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.ivory,
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
                Text(
                  '${match.matchType} • ${match.timeControl} • ${match.relativeTime}',
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.ivoryMuted,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: match.resultColor.withAlpha(32),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: match.resultColor.withAlpha(160)),
            ),
            child: Text(
              match.badgeResult,
              style: TextStyle(
                color: match.resultColor,
                fontWeight: FontWeight.bold,
                fontSize: 10,
                letterSpacing: 0.5,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickAccessBar() {
    return Wrap(
      spacing: 10,
      runSpacing: 8,
      children: [
        _quickNavChip(
          icon: Icons.school_outlined,
          label: 'Learn & Puzzles',
          onTap: () => NavigationStateProvider().selectNavTab(1),
        ),
        _quickNavChip(
          icon: Icons.bar_chart_outlined,
          label: 'Match History',
          onTap: () => NavigationStateProvider().selectNavTab(2),
        ),
        _quickNavChip(
          icon: Icons.person_outline,
          label: 'Profile & Rank',
          onTap: () => NavigationStateProvider().selectNavTab(3),
        ),
      ],
    );
  }

  Widget _quickNavChip({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: AppColors.surfaceCard,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppColors.surfaceDark),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: AppColors.gold, size: 15),
            const SizedBox(width: 7),
            Text(
              label,
              style: const TextStyle(
                color: AppColors.ivory,
                fontWeight: FontWeight.w500,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionLabel(String title) {
    return Text(
      title,
      style: const TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.bold,
        color: AppColors.gold,
        letterSpacing: 1.4,
      ),
    );
  }
}
