import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../dashboard/widgets/game_setup_modal.dart';
import 'widgets/bot_card_widget.dart';

class BotRosterScreen extends StatefulWidget {
  const BotRosterScreen({super.key});

  @override
  State<BotRosterScreen> createState() => _BotRosterScreenState();
}

class _BotRosterScreenState extends State<BotRosterScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  static const List<Map<String, dynamic>> _allBots = [
    // Ultra-Beginner
    {
      'id': 'pawnster',
      'name': 'Pawnster',
      'elo': 10,
      'league': 'ultra_beginner',
      'avatar': 'child_care',
      'signature': 'Random Move Generator',
      'weakness': 'Completely random play',
    },
    {
      'id': 'toddler',
      'name': 'Toddler',
      'elo': 100,
      'league': 'ultra_beginner',
      'avatar': 'face_5',
      'signature': 'One-Move Capture Vision',
      'weakness': 'Scholar\'s Mate vulnerability',
    },
    {
      'id': 'snoozer',
      'name': 'Snoozer',
      'elo': 250,
      'league': 'ultra_beginner',
      'avatar': 'bedtime',
      'signature': 'Sleepy Back-Rank Defense',
      'weakness': 'Exposed back-rank checkmates',
    },
    {
      'id': 'sprout',
      'name': 'Sprout',
      'elo': 400,
      'league': 'ultra_beginner',
      'avatar': 'eco',
      'signature': 'Wild Pawn Storm',
      'weakness': 'Weak square complexes',
    },
    {
      'id': 'gizmo',
      'name': 'Gizmo',
      'elo': 600,
      'league': 'ultra_beginner',
      'avatar': 'memory',
      'signature': 'Minor Piece Skirmishes',
      'weakness': 'Over-committing minor pieces',
    },
    {
      'id': 'mite',
      'name': 'Mite',
      'elo': 750,
      'league': 'ultra_beginner',
      'avatar': 'pest_control',
      'signature': 'Greedy High-Value Hunts',
      'weakness': 'Absolute pins',
    },
    // Beginner
    {
      'id': 'pip',
      'name': 'Pip',
      'elo': 800,
      'league': 'beginner',
      'avatar': 'child_friendly',
      'signature': 'Simple Piece Development',
      'weakness': 'Hanging pieces',
    },
    {
      'id': 'bouncer',
      'name': 'Bouncer',
      'elo': 900,
      'league': 'beginner',
      'avatar': 'sports_basketball',
      'signature': 'Knight-Heavy Outposts',
      'weakness': 'Poor opening development',
    },
    {
      'id': 'brick',
      'name': 'Brick',
      'elo': 1000,
      'league': 'beginner',
      'avatar': 'foundation',
      'signature': 'Early Piece Exchanges',
      'weakness': 'Predictable plans',
    },
    {
      'id': 'wanderer',
      'name': 'Wanderer',
      'elo': 1100,
      'league': 'beginner',
      'avatar': 'explore',
      'signature': 'Long Diagonal Attacks',
      'weakness': 'Ignores central control',
    },
    // Competitive
    {
      'id': 'blitz',
      'name': 'Blitz',
      'elo': 1200,
      'league': 'competitive',
      'avatar': 'bolt',
      'signature': 'Fast Open Attacking',
      'weakness': 'Overextension',
    },
    {
      'id': 'guardian',
      'name': 'Guardian',
      'elo': 1300,
      'league': 'competitive',
      'avatar': 'shield',
      'signature': 'Defensive Pawn Structures',
      'weakness': 'Passive play',
    },
    {
      'id': 'hex',
      'name': 'Hex',
      'elo': 1400,
      'league': 'competitive',
      'avatar': 'auto_awesome',
      'signature': 'Forks & Discovered Attacks',
      'weakness': 'Positional patience',
    },
    {
      'id': 'professor',
      'name': 'Professor',
      'elo': 1500,
      'league': 'competitive',
      'avatar': 'menu_book',
      'signature': 'Positional Coordination',
      'weakness': 'Speculative attacks',
    },
    {
      'id': 'rogue',
      'name': 'Rogue',
      'elo': 1550,
      'league': 'competitive',
      'avatar': 'psychology',
      'signature': 'Gambit Openings',
      'weakness': 'Material sacrifices',
    },
    {
      'id': 'vixen',
      'name': 'Vixen',
      'elo': 1600,
      'league': 'competitive',
      'avatar': 'sports_kabaddi',
      'signature': 'Tactical Traps & Counters',
      'weakness': 'Predictable defensive transitions',
    },
    // Elite
    {
      'id': 'phantom',
      'name': 'Phantom',
      'elo': 1700,
      'league': 'elite',
      'avatar': 'visibility_off',
      'signature': 'Quiet Buildup into Attacks',
      'weakness': 'Slow pressure build',
    },
    {
      'id': 'titan',
      'name': 'Titan',
      'elo': 1800,
      'league': 'elite',
      'avatar': 'account_balance',
      'signature': 'Central Domination',
      'weakness': 'Less adventurous',
    },
    {
      'id': 'overdrive',
      'name': 'Overdrive',
      'elo': 1900,
      'league': 'elite',
      'avatar': 'speed',
      'signature': 'King-Side Pressure',
      'weakness': 'Dynamic risk-taking',
    },
    {
      'id': 'oracle',
      'name': 'Oracle',
      'elo': 2000,
      'league': 'elite',
      'avatar': 'lightbulb',
      'signature': 'Endgame Mastery',
      'weakness': 'Limited tactical surprise',
    },
    {
      'id': 'reaper',
      'name': 'Reaper',
      'elo': 2100,
      'league': 'elite',
      'avatar': 'gavel',
      'signature': 'Punishing Inaccuracies',
      'weakness': 'Prefers sharp positions',
    },
    {
      'id': 'monarch',
      'name': 'Monarch',
      'elo': 2200,
      'league': 'elite',
      'avatar': 'military_tech',
      'signature': 'Balanced Conversion',
      'weakness': 'Few unusual openings',
    },
    // Legendary
    {
      'id': 'nemesis',
      'name': 'Nemesis',
      'elo': 2300,
      'league': 'legendary',
      'avatar': 'dangerous',
      'signature': 'Exploiting Repeated Weaknesses',
      'weakness': 'Deep positional locks',
    },
    {
      'id': 'frost',
      'name': 'Frost',
      'elo': 2400,
      'league': 'legendary',
      'avatar': 'ac_unit',
      'signature': 'Defensive Precision & Simplification',
      'weakness': 'Extremely stubborn defense',
    },
    {
      'id': 'singularity',
      'name': 'Singularity',
      'elo': 2500,
      'league': 'legendary',
      'avatar': 'all_inclusive',
      'signature': 'Unusual Tactical Resources',
      'weakness': 'None',
    },
    {
      'id': 'overlord',
      'name': 'Overlord',
      'elo': 2600,
      'league': 'legendary',
      'avatar': 'workspace_premium',
      'signature': 'Relentless Positional Pressure',
      'weakness': 'None',
    },
    {
      'id': 'axiom',
      'name': 'Axiom',
      'elo': 2700,
      'league': 'legendary',
      'avatar': 'precision_manufacturing',
      'signature': 'Engine Precision & Calculation',
      'weakness': 'None',
    },
    {
      'id': 'the_last_pawn',
      'name': 'The Last Pawn',
      'elo': 2850,
      'league': 'legendary',
      'avatar': 'shield',
      'signature': 'Ultimate Stockfish Challenge',
      'weakness': 'None',
    },
  ];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 5, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  List<Map<String, dynamic>> _getBotsByLeague(String league) {
    return _allBots.where((b) => b['league'] == league).toList();
  }

  void _onBotSelected(Map<String, dynamic> bot) {
    GameSetupModal.show(context, GameModeType.bot, initialBotId: bot['id']);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.backgroundDark,
      appBar: AppBar(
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
        bottom: TabBar(
          controller: _tabController,
          isScrollable: true,
          indicatorColor: AppColors.gold,
          labelColor: AppColors.gold,
          unselectedLabelColor: AppColors.ivoryMuted,
          labelStyle: const TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 12,
          ),
          tabs: const [
            Tab(text: 'Ultra (10-750)'),
            Tab(text: 'Beginner (800-1100)'),
            Tab(text: 'Competitive (1200-1600)'),
            Tab(text: 'Elite (1700-2200)'),
            Tab(text: 'Legendary (2300+)'),
          ],
        ),
      ),
      body: SafeArea(
        child: TabBarView(
          controller: _tabController,
          children: [
            _buildLeagueGrid(_getBotsByLeague('ultra_beginner')),
            _buildLeagueGrid(_getBotsByLeague('beginner')),
            _buildLeagueGrid(_getBotsByLeague('competitive')),
            _buildLeagueGrid(_getBotsByLeague('elite')),
            _buildLeagueGrid(_getBotsByLeague('legendary')),
          ],
        ),
      ),
    );
  }

  Widget _buildLeagueGrid(List<Map<String, dynamic>> bots) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final double width = constraints.maxWidth;
        final int crossAxisCount = width >= 900 ? 3 : (width >= 600 ? 2 : 1);

        return GridView.builder(
          padding: const EdgeInsets.all(16),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: crossAxisCount,
            childAspectRatio: 1.25,
            crossAxisSpacing: 16,
            mainAxisSpacing: 16,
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
    );
  }
}
