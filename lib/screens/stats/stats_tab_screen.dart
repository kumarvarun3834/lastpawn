import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/config/app_defaults.dart';
import '../../core/services/firebase_helper.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/recent_matches_stream.dart';

class StatsTabScreen extends StatelessWidget {
  final VoidCallback? onOpenDrawer;
  final bool isEmbedded;

  const StatsTabScreen({super.key, this.onOpenDrawer, this.isEmbedded = false});

  @override
  Widget build(BuildContext context) {
    final bool isDesktop = MediaQuery.of(context).size.width >= 1000;

    return Scaffold(
      appBar: (isDesktop || isEmbedded)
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

            return Align(
              alignment: Alignment.topCenter,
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
                            Expanded(
                              flex: 2,
                              child: _buildCareerMetricsCard(isWide: true),
                            ),
                            const SizedBox(width: 24),
                            Expanded(
                              flex: 3,
                              child: _buildRecentMatchesSection(),
                            ),
                          ],
                        ),
                      ] else ...[
                        _buildCareerMetricsCard(isWide: false),
                        const SizedBox(height: 28),
                        _buildRecentMatchesSection(),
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

  Widget _buildCareerMetricsCard({required bool isWide}) {
    final firebase = FirebaseHelper();

    return StreamBuilder<User?>(
      stream: firebase.authStateChanges,
      initialData: firebase.currentUser,
      builder: (context, authSnap) {
        final user = authSnap.data;
        if (user == null || user.isAnonymous) {
          return _careerMetricsContent(
            isWide: isWide,
            elo: AppDefaults.playerElo,
            totalMatches: AppDefaults.totalMatches,
            winRate: AppDefaults.winRate,
            wins: AppDefaults.totalWins,
            losses: AppDefaults.totalLosses,
          );
        }

        return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
          stream: firebase.streamUserStats(user.uid),
          builder: (context, statsSnap) {
            final data = statsSnap.data?.data();
            final elo =
                (data?['elo'] as num?)?.toInt() ?? AppDefaults.playerElo;
            final totalMatches =
                (data?['totalMatches'] as num?)?.toInt() ??
                AppDefaults.totalMatches;
            final winRate =
                (data?['winRate'] as String?) ?? AppDefaults.winRate;
            final wins =
                (data?['wins'] as num?)?.toInt() ?? AppDefaults.totalWins;
            final losses =
                (data?['losses'] as num?)?.toInt() ?? AppDefaults.totalLosses;

            return _careerMetricsContent(
              isWide: isWide,
              elo: elo,
              totalMatches: totalMatches,
              winRate: winRate,
              wins: wins,
              losses: losses,
            );
          },
        );
      },
    );
  }

  Widget _careerMetricsContent({
    required bool isWide,
    required int elo,
    required int totalMatches,
    required String winRate,
    required int wins,
    required int losses,
  }) {
    final metrics = [
      _buildStatMetric('TOTAL MATCHES', '$totalMatches'),
      _buildStatMetric('WIN RATE', winRate),
      _buildStatMetric('WINS', '$wins'),
      _buildStatMetric('LOSSES', '$losses'),
    ];

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.surfaceCard,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.gold.withAlpha(80)),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                AppDefaults.careerMetricsTitle,
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: AppColors.gold,
                  fontSize: 13,
                ),
              ),
              Text(
                'Elo: $elo',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  color: AppColors.ivory,
                  fontSize: 14,
                ),
              ),
            ],
          ),
          SizedBox(height: isWide ? 20 : 16),
          if (isWide)
            Wrap(
              spacing: 20,
              runSpacing: 20,
              alignment: WrapAlignment.spaceAround,
              children: metrics,
            )
          else
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: metrics,
            ),
        ],
      ),
    );
  }

  Widget _buildRecentMatchesSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'RECENT MATCHES',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: AppColors.gold,
                letterSpacing: 1.5,
              ),
            ),
            Text(
              'Last 10 • Older auto-cleaned',
              style: TextStyle(fontSize: 11, color: AppColors.ivoryMuted),
            ),
          ],
        ),
        const SizedBox(height: 16),
        RecentMatchesStream(
          builder: (context, matches) {
            return Column(
              children: [
                for (int i = 0; i < matches.length; i++) ...[
                  if (i > 0) const SizedBox(height: 12),
                  _buildMatchCard(context, matches[i]),
                ],
              ],
            );
          },
        ),
      ],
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

  Widget _buildMatchCard(BuildContext context, FormattedMatchSummary match) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: match.resultColor.withAlpha(40),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: match.resultColor),
                        ),
                        child: Text(
                          match.badgeResult,
                          style: TextStyle(
                            color: match.resultColor,
                            fontWeight: FontWeight.bold,
                            fontSize: 11,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Flexible(
                        child: Text(
                          match.opponent,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            color: AppColors.ivory,
                            fontSize: 15,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  match.relativeTime,
                  style: const TextStyle(
                    color: AppColors.ivoryMuted,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              match.pgnSnippet,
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
                Row(
                  children: [
                    Text(
                      match.timeControl,
                      style: const TextStyle(
                        color: AppColors.gold,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    if (match.movesCleaned) ...[
                      const SizedBox(width: 8),
                      const Text(
                        '• Summary only',
                        style: TextStyle(
                          color: AppColors.ivoryMuted,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ],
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
                    final message = match.pgn.isEmpty
                        ? 'No PGN moves available for this match.'
                        : 'Stockfish Match Analysis loading...';
                    ScaffoldMessenger.of(context)
                        .showSnackBar(SnackBar(content: Text(message)));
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
