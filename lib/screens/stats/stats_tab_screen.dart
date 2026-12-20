import 'package:material_ui/material_ui.dart';

import '../../core/config/app_defaults.dart';
import '../../core/theme/app_colors.dart';

class StatsTabScreen extends StatelessWidget {
  final VoidCallback? onOpenDrawer;

  const StatsTabScreen({super.key, this.onOpenDrawer});

  @override
  Widget build(BuildContext context) {
    final bool isDesktop = MediaQuery.of(context).size.width >= 1000;

    return Scaffold(
      appBar: isDesktop
          ? null
          : AppBar(
              toolbarHeight: 44,
              leading: IconButton(
                iconSize: 20,
                icon: const Icon(Icons.menu, color: AppColors.gold),
                onPressed: () {
                  debugPrint('[DEV CLICK] Hamburger menu clicked in Stats');
                  onOpenDrawer?.call();
                },
              ),
              title: const Text(
                'STATS & MATCH HISTORY',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: AppColors.gold,
                  letterSpacing: 1.2,
                ),
              ),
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
                            // Left Column: Career Metrics Card
                            Expanded(
                              flex: 2,
                              child: Container(
                                padding: const EdgeInsets.all(20),
                                decoration: BoxDecoration(
                                  color: AppColors.surfaceCard,
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: AppColors.gold.withAlpha(80),
                                  ),
                                ),
                                child: Column(
                                  children: [
                                    const Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text(
                                          AppDefaults.careerMetricsTitle,
                                          style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                            color: AppColors.gold,
                                            fontSize: 13,
                                          ),
                                        ),
                                        Text(
                                          'Elo: ${AppDefaults.playerElo}',
                                          style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                            color: AppColors.ivory,
                                            fontSize: 14,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 20),
                                    Wrap(
                                      spacing: 20,
                                      runSpacing: 20,
                                      alignment: WrapAlignment.spaceAround,
                                      children: [
                                        _buildStatMetric(
                                          'TOTAL MATCHES',
                                          '${AppDefaults.totalMatches}',
                                        ),
                                        _buildStatMetric(
                                          'WIN RATE',
                                          AppDefaults.winRate,
                                        ),
                                        _buildStatMetric(
                                          'WINS',
                                          '${AppDefaults.totalWins}',
                                        ),
                                        _buildStatMetric(
                                          'LOSSES',
                                          '${AppDefaults.totalLosses}',
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(width: 24),
                            // Right Column: Recent Matches List
                            Expanded(
                              flex: 3,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'RECENT MATCHES',
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.bold,
                                      color: AppColors.gold,
                                      letterSpacing: 1.5,
                                    ),
                                  ),
                                  const SizedBox(height: 16),
                                  _buildMatchCard(
                                    context,
                                    opponent: 'KnightRider',
                                    result: 'VICTORY',
                                    resultColor: AppColors.success,
                                    pgnSnippet: '1. e4 e5 2. Nf3 Nc6 3. Bc4 Nf6 4. Ng5 d5',
                                    timeControl: '10+0 Online',
                                    date: 'Today, 14:20',
                                  ),
                                  const SizedBox(height: 12),
                                  _buildMatchCard(
                                    context,
                                    opponent: 'Stockfish (Hard)',
                                    result: 'DEFEAT',
                                    resultColor: Colors.redAccent,
                                    pgnSnippet: '1. d4 d5 2. c4 c6 3. Nf3 Nf6 4. Nc3 e6',
                                    timeControl: 'VS Bot',
                                    date: 'Yesterday, 18:45',
                                  ),
                                  const SizedBox(height: 12),
                                  _buildMatchCard(
                                    context,
                                    opponent: 'Pass & Play (Local)',
                                    result: 'DRAW',
                                    resultColor: AppColors.warning,
                                    pgnSnippet: '1. e4 c5 2. Nf3 d6 3. d4 cxd4 4. Nxd4 Nf6',
                                    timeControl: '10+0 Local',
                                    date: 'Feb 21, 2025',
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ] else ...[
                        // Mobile Vertical Column
                        Container(
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceCard,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: AppColors.gold.withAlpha(80),
                            ),
                          ),
                          child: Column(
                            children: [
                              const Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    AppDefaults.careerMetricsTitle,
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: AppColors.gold,
                                      fontSize: 13,
                                    ),
                                  ),
                                  Text(
                                    'Elo: ${AppDefaults.playerElo}',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: AppColors.ivory,
                                      fontSize: 14,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 16),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceAround,
                                children: [
                                  _buildStatMetric(
                                    'TOTAL MATCHES',
                                    '${AppDefaults.totalMatches}',
                                  ),
                                  _buildStatMetric(
                                    'WIN RATE',
                                    AppDefaults.winRate,
                                  ),
                                  _buildStatMetric(
                                    'WINS',
                                    '${AppDefaults.totalWins}',
                                  ),
                                  _buildStatMetric(
                                    'LOSSES',
                                    '${AppDefaults.totalLosses}',
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 28),
                        const Text(
                          'RECENT MATCHES',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: AppColors.gold,
                            letterSpacing: 1.5,
                          ),
                        ),
                        const SizedBox(height: 16),
                        _buildMatchCard(
                          context,
                          opponent: 'KnightRider',
                          result: 'VICTORY',
                          resultColor: AppColors.success,
                          pgnSnippet:
                              '1. e4 e5 2. Nf3 Nc6 3. Bc4 Nf6 4. Ng5 d5',
                          timeControl: '10+0 Online',
                          date: 'Today, 14:20',
                        ),
                        const SizedBox(height: 12),
                        _buildMatchCard(
                          context,
                          opponent: 'Stockfish (Hard)',
                          result: 'DEFEAT',
                          resultColor: Colors.redAccent,
                          pgnSnippet: '1. d4 d5 2. c4 c6 3. Nf3 Nf6 4. Nc3 e6',
                          timeControl: 'VS Bot',
                          date: 'Yesterday, 18:45',
                        ),
                        const SizedBox(height: 12),
                        _buildMatchCard(
                          context,
                          opponent: 'Pass & Play (Local)',
                          result: 'DRAW',
                          resultColor: AppColors.warning,
                          pgnSnippet:
                              '1. e4 c5 2. Nf3 d6 3. d4 cxd4 4. Nxd4 Nf6',
                          timeControl: '10+0 Local',
                          date: 'Feb 21, 2025',
                        ),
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

  Widget _buildStatMetric(String label, String value) {
    return Column(
      children: [
        Text(
          value,
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: AppColors.gold,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: const TextStyle(fontSize: 10, color: AppColors.ivoryMuted),
        ),
      ],
    );
  }

  Widget _buildMatchCard(
    BuildContext context, {
    required String opponent,
    required String result,
    required Color resultColor,
    required String pgnSnippet,
    required String timeControl,
    required String date,
  }) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: resultColor.withAlpha(40),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: resultColor),
                      ),
                      child: Text(
                        result,
                        style: TextStyle(
                          color: resultColor,
                          fontWeight: FontWeight.bold,
                          fontSize: 11,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      opponent,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        color: AppColors.ivory,
                        fontSize: 15,
                      ),
                    ),
                  ],
                ),
                Text(
                  date,
                  style: const TextStyle(
                    color: AppColors.ivoryMuted,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              pgnSnippet,
              style: const TextStyle(
                color: AppColors.ivoryMuted,
                fontSize: 12,
                fontFamily: 'monospace',
              ),
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  timeControl,
                  style: const TextStyle(
                    color: AppColors.gold,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.gold,
                    side: const BorderSide(color: AppColors.gold),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                  ),
                  icon: const Icon(Icons.analytics, size: 14),
                  label: const Text(
                    'ANALYZE MATCH',
                    style: TextStyle(fontSize: 11),
                  ),
                  onPressed: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Stockfish Match Analysis loading...'),
                      ),
                    );
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
