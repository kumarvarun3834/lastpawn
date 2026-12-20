import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/config/app_defaults.dart';
import '../../core/providers/navigation_state_provider.dart';
import '../../core/services/firebase_helper.dart';
import '../../core/theme/app_colors.dart';
import '../dashboard/widgets/game_setup_modal.dart';
import 'widgets/bot_card_widget.dart';

class BotRosterScreen extends StatefulWidget {
  final bool isEmbedded;
  final VoidCallback? onClose;

  const BotRosterScreen({super.key, this.isEmbedded = false, this.onClose});

  /// Looks up a roster bot profile (name, elo, league, avatar) by [botId].
  static Map<String, dynamic>? findBotById(String? botId) {
    if (botId == null || botId.isEmpty) return null;
    for (final bot in _BotRosterScreenState._allBots) {
      if (bot['id'] == botId) return bot;
    }
    return null;
  }

  /// Returns [count] distinct bots ordered around [targetElo] (easier, matched, harder).
  static List<Map<String, dynamic>> suggestBotsNearElo(
    int targetElo, {
    int count = 3,
  }) {
    final bots = _BotRosterScreenState._allBots;
    if (bots.isEmpty || count <= 0) return const [];
    final effectiveElo = targetElo > 0 ? targetElo : 1200;

    int closestIdx = 0;
    int bestDiff = ((bots[0]['elo'] as int) - effectiveElo).abs();
    for (int i = 1; i < bots.length; i++) {
      final diff = ((bots[i]['elo'] as int) - effectiveElo).abs();
      if (diff < bestDiff) {
        bestDiff = diff;
        closestIdx = i;
      }
    }

    int start = closestIdx - (count ~/ 2);
    if (start < 0) start = 0;
    if (start + count > bots.length) {
      start = (bots.length - count).clamp(0, bots.length);
    }
    return bots.sublist(start, (start + count).clamp(0, bots.length));
  }

  @override
  State<BotRosterScreen> createState() => _BotRosterScreenState();
}

class _BotRosterScreenState extends State<BotRosterScreen> {
  static const List<Map<String, dynamic>> _allBots = [
    // Ultra-Beginner
    {
      'id': 'pawnster',
      'name': 'Pawnster',
      'elo': 10,
      'league': 'ultra_beginner',
      'avatar': 'child_care',
    },
    {
      'id': 'toddler',
      'name': 'Toddler',
      'elo': 100,
      'league': 'ultra_beginner',
      'avatar': 'face_5',
    },
    {
      'id': 'snoozer',
      'name': 'Snoozer',
      'elo': 250,
      'league': 'ultra_beginner',
      'avatar': 'bedtime',
    },
    {
      'id': 'sprout',
      'name': 'Sprout',
      'elo': 400,
      'league': 'ultra_beginner',
      'avatar': 'eco',
    },
    {
      'id': 'gizmo',
      'name': 'Gizmo',
      'elo': 600,
      'league': 'ultra_beginner',
      'avatar': 'memory',
    },
    {
      'id': 'mite',
      'name': 'Mite',
      'elo': 750,
      'league': 'ultra_beginner',
      'avatar': 'pest_control',
    },
    // Beginner
    {
      'id': 'pip',
      'name': 'Pip',
      'elo': 800,
      'league': 'beginner',
      'avatar': 'child_friendly',
    },
    {
      'id': 'bouncer',
      'name': 'Bouncer',
      'elo': 900,
      'league': 'beginner',
      'avatar': 'sports_basketball',
    },
    {
      'id': 'brick',
      'name': 'Brick',
      'elo': 1000,
      'league': 'beginner',
      'avatar': 'foundation',
    },
    {
      'id': 'wanderer',
      'name': 'Wanderer',
      'elo': 1100,
      'league': 'beginner',
      'avatar': 'explore',
    },
    // Competitive
    {
      'id': 'blitz',
      'name': 'Blitz',
      'elo': 1200,
      'league': 'competitive',
      'avatar': 'bolt',
    },
    {
      'id': 'guardian',
      'name': 'Guardian',
      'elo': 1300,
      'league': 'competitive',
      'avatar': 'shield',
    },
    {
      'id': 'hex',
      'name': 'Hex',
      'elo': 1400,
      'league': 'competitive',
      'avatar': 'auto_awesome',
    },
    {
      'id': 'professor',
      'name': 'Professor',
      'elo': 1500,
      'league': 'competitive',
      'avatar': 'menu_book',
    },
    {
      'id': 'rogue',
      'name': 'Rogue',
      'elo': 1550,
      'league': 'competitive',
      'avatar': 'psychology',
    },
    {
      'id': 'vixen',
      'name': 'Vixen',
      'elo': 1600,
      'league': 'competitive',
      'avatar': 'sports_kabaddi',
    },
    // Elite
    {
      'id': 'phantom',
      'name': 'Phantom',
      'elo': 1700,
      'league': 'elite',
      'avatar': 'visibility_off',
    },
    {
      'id': 'titan',
      'name': 'Titan',
      'elo': 1800,
      'league': 'elite',
      'avatar': 'account_balance',
    },
    {
      'id': 'overdrive',
      'name': 'Overdrive',
      'elo': 1900,
      'league': 'elite',
      'avatar': 'speed',
    },
    {
      'id': 'oracle',
      'name': 'Oracle',
      'elo': 2000,
      'league': 'elite',
      'avatar': 'lightbulb',
    },
    {
      'id': 'reaper',
      'name': 'Reaper',
      'elo': 2100,
      'league': 'elite',
      'avatar': 'gavel',
    },
    {
      'id': 'monarch',
      'name': 'Monarch',
      'elo': 2200,
      'league': 'elite',
      'avatar': 'military_tech',
    },
    // Legendary
    {
      'id': 'nemesis',
      'name': 'Nemesis',
      'elo': 2300,
      'league': 'legendary',
      'avatar': 'dangerous',
    },
    {
      'id': 'frost',
      'name': 'Frost',
      'elo': 2400,
      'league': 'legendary',
      'avatar': 'ac_unit',
    },
    {
      'id': 'singularity',
      'name': 'Singularity',
      'elo': 2500,
      'league': 'legendary',
      'avatar': 'all_inclusive',
    },
    {
      'id': 'overlord',
      'name': 'Overlord',
      'elo': 2600,
      'league': 'legendary',
      'avatar': 'workspace_premium',
    },
    {
      'id': 'axiom',
      'name': 'Axiom',
      'elo': 2700,
      'league': 'legendary',
      'avatar': 'precision_manufacturing',
    },
    {
      'id': 'the_last_pawn',
      'name': 'The Last Pawn',
      'elo': 2850,
      'league': 'legendary',
      'avatar': 'shield',
    },
  ];

  int _computeTargetElo({
    required int playerElo,
    required int totalMatches,
    required int wins,
  }) {
    if (totalMatches < 3) {
      return playerElo;
    }
    final double winRate = wins / totalMatches;
    if (winRate >= 0.65) {
      return (playerElo + 100).clamp(0, 2850);
    }
    if (winRate <= 0.35) {
      return (playerElo - 100).clamp(0, 2850);
    }
    return playerElo;
  }

  List<Map<String, dynamic>> _getRecommendedBots(
    int targetElo, {
    int count = 5,
  }) {
    final sorted = [..._allBots]
      ..sort((a, b) {
        final diffA = ((a['elo'] as int) - targetElo).abs();
        final diffB = ((b['elo'] as int) - targetElo).abs();
        if (diffA != diffB) return diffA.compareTo(diffB);
        return (a['elo'] as int).compareTo(b['elo'] as int);
      });
    final picks = sorted.take(count).toList()
      ..sort((a, b) => (a['elo'] as int).compareTo(b['elo'] as int));
    return picks;
  }

  String _leagueForElo(int elo) {
    if (elo <= 750) return 'ultra_beginner';
    if (elo <= 1100) return 'beginner';
    if (elo <= 1600) return 'competitive';
    if (elo <= 2200) return 'elite';
    return 'legendary';
  }

  List<Map<String, dynamic>> _getBotsByLeague(String league) {
    return _allBots.where((b) => b['league'] == league).toList();
  }

  void _onBotSelected(Map<String, dynamic> bot) {
    if (widget.isEmbedded) {
      NavigationStateProvider().selectBotForGame(bot['id']);
    } else {
      GameSetupModal.show(context, GameModeType.bot, initialBotId: bot['id']);
    }
  }

  Color _getLeagueColor(String league) {
    switch (league) {
      case 'ultra_beginner':
        return const Color(0xFF00E6A1);
      case 'beginner':
        return const Color(0xFF00B2FF);
      case 'competitive':
        return AppColors.gold;
      case 'elite':
        return const Color(0xFFBF55EC);
      case 'legendary':
        return const Color(0xFFFF4757);
      default:
        return AppColors.gold;
    }
  }

  @override
  Widget build(BuildContext context) {
    final firebase = FirebaseHelper();
    final uid = firebase.currentUserId;

    if (uid == null || firebase.isAnonymous) {
      return _buildScaffold(
        context: context,
        playerElo: AppDefaults.playerElo,
        totalMatches: 0,
        wins: 0,
        isProfileLoaded: false,
      );
    }

    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: firebase.streamUserStats(uid),
      builder: (context, snapshot) {
        final statsData = snapshot.data?.data();
        final playerElo =
            (statsData?['elo'] as num?)?.toInt() ?? AppDefaults.playerElo;
        final totalMatches = (statsData?['totalMatches'] as num?)?.toInt() ?? 0;
        final wins = (statsData?['wins'] as num?)?.toInt() ?? 0;

        return _buildScaffold(
          context: context,
          playerElo: playerElo,
          totalMatches: totalMatches,
          wins: wins,
          isProfileLoaded: snapshot.hasData && statsData != null,
        );
      },
    );
  }

  Widget _buildScaffold({
    required BuildContext context,
    required int playerElo,
    required int totalMatches,
    required int wins,
    required bool isProfileLoaded,
  }) {
    final targetElo = _computeTargetElo(
      playerElo: playerElo,
      totalMatches: totalMatches,
      wins: wins,
    );
    final recommendedBots = _getRecommendedBots(targetElo);
    final recommendedLeague = _leagueForElo(targetElo);
    final eloDiff = targetElo - playerElo;
    final String recommendationSubtitle;
    if (!isProfileLoaded) {
      recommendationSubtitle = 'Starter picks ($playerElo Elo)';
    } else if (eloDiff > 0) {
      recommendationSubtitle =
          'Matched to your profile ($playerElo Elo • +$eloDiff challenge)';
    } else if (eloDiff < 0) {
      recommendationSubtitle =
          'Matched to your profile ($playerElo Elo • warm-up)';
    } else {
      recommendationSubtitle = 'Matched to your profile ($playerElo Elo)';
    }

    final mainContent = SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (widget.isEmbedded) ...[
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.gold,
                    side: const BorderSide(color: AppColors.gold),
                  ),
                  icon: const Icon(Icons.arrow_back, size: 16),
                  label: const Text(
                    'Dashboard Home',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                  ),
                  onPressed: () => widget.onClose?.call(),
                ),
                const Text(
                  'SELECT BOT OPPONENT',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: AppColors.gold,
                    letterSpacing: 1.2,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
          ],

          // 1. Recommended Bots Section (based on player profile Elo & win rate)
          Row(
            children: [
              const Text(
                'RECOMMENDED BOTS',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: AppColors.gold,
                  letterSpacing: 1.5,
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  recommendationSubtitle,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.ivoryMuted,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // Recommended Grid / Row
          LayoutBuilder(
            builder: (context, constraints) {
              final double width = constraints.maxWidth;
              final int crossAxisCount = width >= 800
                  ? 3
                  : (width >= 440 ? 2 : 1);

              return GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: crossAxisCount,
                  mainAxisExtent: 72.0,
                  crossAxisSpacing: 8,
                  mainAxisSpacing: 8,
                ),
                itemCount: recommendedBots.length,
                itemBuilder: (context, index) {
                  final bot = recommendedBots[index];
                  return BotCardWidget(
                    botProfile: bot,
                    onTap: () => _onBotSelected(bot),
                  );
                },
              );
            },
          ),

          const SizedBox(height: 24),

          // 2. Dropdown System grouped by League Tier
          const Text(
            'ALL BOTS (BY TIER)',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: AppColors.gold,
              letterSpacing: 1.5,
            ),
          ),
          const SizedBox(height: 10),

          _buildLeagueDropdown(
            'Ultra-Beginner League (10-750 Elo)',
            'ultra_beginner',
            recommendedLeague == 'ultra_beginner',
          ),
          const SizedBox(height: 8),
          _buildLeagueDropdown(
            'Beginner League (800-1100 Elo)',
            'beginner',
            recommendedLeague == 'beginner',
          ),
          const SizedBox(height: 8),
          _buildLeagueDropdown(
            'Competitive League (1200-1600 Elo)',
            'competitive',
            recommendedLeague == 'competitive',
          ),
          const SizedBox(height: 8),
          _buildLeagueDropdown(
            'Elite League (1700-2200 Elo)',
            'elite',
            recommendedLeague == 'elite',
          ),
          const SizedBox(height: 8),
          _buildLeagueDropdown(
            'Legendary League (2300-2800+ Elo)',
            'legendary',
            recommendedLeague == 'legendary',
          ),
        ],
      ),
    );

    if (widget.isEmbedded) {
      return Container(color: AppColors.backgroundDark, child: mainContent);
    }

    final bool isDesktop = MediaQuery.of(context).size.width >= 1000;

    return Scaffold(
      backgroundColor: AppColors.backgroundDark,
      appBar: isDesktop
          ? null
          : AppBar(
              toolbarHeight: 44,
              title: const Text(
                'SELECT BOT OPPONENT',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: AppColors.gold,
                  letterSpacing: 1.2,
                ),
              ),
              backgroundColor: AppColors.surfaceDark,
            ),
      body: SafeArea(child: mainContent),
    );
  }

  Widget _buildLeagueDropdown(
    String title,
    String leagueKey,
    bool initiallyExpanded,
  ) {
    final bots = _getBotsByLeague(leagueKey);
    final leagueColor = _getLeagueColor(leagueKey);

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surfaceCard,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: leagueColor.withAlpha(80), width: 1.2),
      ),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          key: ValueKey('${leagueKey}_$initiallyExpanded'),
          initiallyExpanded: initiallyExpanded,
          iconColor: leagueColor,
          collapsedIconColor: AppColors.ivoryMuted,
          title: Text(
            title,
            style: TextStyle(
              color: leagueColor,
              fontWeight: FontWeight.bold,
              fontSize: 13,
            ),
          ),
          children: [
            Padding(
              padding: const EdgeInsets.all(8.0),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final double width = constraints.maxWidth;
                  final int crossAxisCount = width >= 1100
                      ? 4
                      : (width >= 650 ? 3 : 2);

                  return GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: crossAxisCount,
                      mainAxisExtent: 72.0,
                      crossAxisSpacing: 8,
                      mainAxisSpacing: 8,
                    ),
                    itemCount: bots.length,
                    itemBuilder: (context, index) {
                      final bot = bots[index];
                      return BotCardWidget(
                        botProfile: bot,
                        onTap: () => _onBotSelected(bot),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
