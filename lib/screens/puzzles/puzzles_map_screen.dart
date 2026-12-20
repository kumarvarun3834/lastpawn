import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import 'puzzle_data.dart';
import 'puzzle_solver_screen.dart';

class PuzzlesMapScreen extends StatefulWidget {
  final bool isEmbedded;
  final bool splitWorkspace;
  final VoidCallback? onOpenDrawer;
  final VoidCallback? onBackToPlayHub;

  const PuzzlesMapScreen({
    super.key,
    this.isEmbedded = false,
    this.splitWorkspace = false,
    this.onOpenDrawer,
    this.onBackToPlayHub,
  });

  @override
  State<PuzzlesMapScreen> createState() => _PuzzlesMapScreenState();
}

class _PuzzlesMapScreenState extends State<PuzzlesMapScreen>
    with SingleTickerProviderStateMixin {
  final ScrollController _scrollController = ScrollController();
  late final AnimationController _pulseController;

  Map<int, int> _stars = {};
  bool _loading = true;
  bool _didInitialScroll = false;

  // When embedded inside the right panel of a wide screen, default directly to
  // showing the playable current puzzle so the right side stays live & interactive.
  late bool _showMapInEmbedded;
  late PuzzleStage _activeStage;
  PuzzleRewardSummary? _lastReward;
  PuzzleXpStats _xpStats = const PuzzleXpStats();

  static const double _stepHeight = 108.0;
  static const double _zoneTopPadding = 26.0;
  static const double _zoneBottomPadding = 32.0;
  static const double _nodeSize = 58.0;

  @override
  void initState() {
    super.initState();
    _showMapInEmbedded = false;
    _activeStage = getPuzzleStage(1);
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat(reverse: true);
    _loadProgress();
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _loadProgress({
    bool scrollToCurrent = false,
    bool updateActiveToHighest = true,
  }) async {
    final loaded = await PuzzleProgressStore.loadStars();
    final xpStats = await PuzzleProgressStore.loadXpStats();
    if (!mounted) return;
    final highest = PuzzleProgressStore.highestUnlockedStage(loaded);
    setState(() {
      _stars = loaded;
      _xpStats = xpStats;
      _loading = false;
      if (updateActiveToHighest) {
        _activeStage = getPuzzleStage(highest);
      }
    });
    if (!_didInitialScroll || scrollToCurrent) {
      _didInitialScroll = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _jumpToCurrentStage(animate: scrollToCurrent);
      });
    }
  }

  void _jumpToCurrentStage({bool animate = true}) {
    if (!_scrollController.hasClients) return;
    final current = PuzzleProgressStore.highestUnlockedStage(_stars);
    final zoneCount = PuzzleProgressStore.visibleZoneCount(_stars);
    final totalStagesVisible = zoneCount * stagesPerZone;
    final maxScroll = _scrollController.position.maxScrollExtent;
    final ratioFromTop =
        1.0 - ((current - 1) / math.max(1, totalStagesVisible - 1));
    final target = (maxScroll * ratioFromTop).clamp(0.0, maxScroll);
    if (animate) {
      _scrollController.animateTo(
        target,
        duration: const Duration(milliseconds: 420),
        curve: Curves.easeOutCubic,
      );
    } else {
      _scrollController.jumpTo(target);
    }
  }

  Future<void> _openStage(PuzzleStage stage, {required bool inline}) async {
    final unlocked = PuzzleProgressStore.isStageUnlocked(
      stage.stageNumber,
      _stars,
    );
    if (!unlocked) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          duration: const Duration(milliseconds: 1200),
          content: Text('Clear Stage ${stage.stageNumber - 1} first'),
        ),
      );
      return;
    }

    if (inline) {
      setState(() {
        _activeStage = stage;
        if (widget.isEmbedded) {
          _showMapInEmbedded = false;
        }
      });
      return;
    }

    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => PuzzleSolverScreen(stage: stage)),
    );
    await _loadProgress(updateActiveToHighest: true);
  }

  void _handleProgressUpdated(Map<int, int> updatedStars) {
    setState(() {
      _stars = updatedStars;
    });
  }

  void _handleStageChanged(PuzzleStage nextStage) {
    setState(() {
      _activeStage = nextStage;
    });
  }

  Future<void> _confirmResetProgress() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surfaceDark,
        title: const Text(
          'Reset progress?',
          style: TextStyle(color: AppColors.gold, fontSize: 16),
        ),
        content: const Text(
          'Clears earned stars and returns to Stage 1.',
          style: TextStyle(color: AppColors.ivoryMuted, fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
              foregroundColor: AppColors.ivory,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Reset'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await PuzzleProgressStore.reset();
      await _loadProgress(scrollToCurrent: true, updateActiveToHighest: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final totalStars = PuzzleProgressStore.totalStars(_stars);
    final highestUnlocked = PuzzleProgressStore.highestUnlockedStage(_stars);
    final completedCount = _stars.length;

    if (_loading) {
      final loader = const Center(
        child: CircularProgressIndicator(color: AppColors.gold),
      );
      if (widget.isEmbedded || widget.splitWorkspace) {
        return Container(color: AppColors.backgroundDark, child: loader);
      }
      return Scaffold(backgroundColor: AppColors.backgroundDark, body: loader);
    }

    // Full desktop split-workspace mode (used by DashboardScreen on wide screens):
    // Left = single fitted Puzzle Board (NO bottom match logs bar),
    // Right = PUZZLES header + Elo reward guide + interactive Stage Map.
    if (widget.splitWorkspace) {
      return _buildSplitWorkspace(
        totalStars: totalStars,
        completedCount: completedCount,
        highestUnlocked: highestUnlocked,
        showDashboardHeader: true,
      );
    }

    // Embedded fallback (narrow right-panel usage)
    if (widget.isEmbedded) {
      return Container(
        color: AppColors.backgroundDark,
        child: Column(
          children: [
            _buildEmbeddedHeaderBar(
              totalStars: totalStars,
              highestUnlocked: highestUnlocked,
            ),
            Expanded(
              child: _showMapInEmbedded
                  ? _buildMapScrollArea(
                      totalStars: totalStars,
                      completedCount: completedCount,
                      highestUnlocked: highestUnlocked,
                      inlineSelect: true,
                    )
                  : PuzzleSolverPanel(
                      stage: _activeStage,
                      compact: true,
                      fitViewport: true,
                      onOpenMap: () {
                        setState(() => _showMapInEmbedded = true);
                        WidgetsBinding.instance.addPostFrameCallback((_) {
                          _jumpToCurrentStage(animate: false);
                        });
                      },
                      onStageChanged: _handleStageChanged,
                      onProgressUpdated: _handleProgressUpdated,
                      onRewardEarned: (r) => setState(() => _lastReward = r),
                    ),
            ),
          ],
        ),
      );
    }

    // Standalone screen: on wide screens (>= 820px), show single Puzzle Board on
    // the left and Stage Map + Elo rewards on the right.
    return Scaffold(
      backgroundColor: AppColors.backgroundDark,
      appBar: AppBar(
        toolbarHeight: 48,
        backgroundColor: AppColors.surfaceDark,
        leading: widget.onOpenDrawer != null
            ? IconButton(
                icon: const Icon(Icons.menu, color: AppColors.gold, size: 20),
                onPressed: widget.onOpenDrawer,
              )
            : IconButton(
                icon: const Icon(
                  Icons.arrow_back_ios_new,
                  color: AppColors.gold,
                  size: 18,
                ),
                onPressed: () => Navigator.pop(context),
              ),
        title: const Text(
          'PUZZLES',
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.bold,
            color: AppColors.gold,
            letterSpacing: 1.4,
          ),
        ),
        actions: [
          if (_stars.isNotEmpty)
            IconButton(
              tooltip: 'Reset progress',
              icon: const Icon(
                Icons.refresh_rounded,
                color: AppColors.ivoryMuted,
                size: 20,
              ),
              onPressed: _confirmResetProgress,
            ),
        ],
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth >= 820) {
              return _buildSplitWorkspace(
                totalStars: totalStars,
                completedCount: completedCount,
                highestUnlocked: highestUnlocked,
                showDashboardHeader: false,
              );
            }

            return _buildMapScrollArea(
              totalStars: totalStars,
              completedCount: completedCount,
              highestUnlocked: highestUnlocked,
              inlineSelect: false,
            );
          },
        ),
      ),
    );
  }

  Widget _buildSplitWorkspace({
    required int totalStars,
    required int completedCount,
    required int highestUnlocked,
    required bool showDashboardHeader,
  }) {
    return Container(
      color: AppColors.backgroundDark,
      child: Row(
        children: [
          // Left: Single interactive puzzle board (no dummy board, no bottom match logs bar)
          Expanded(
            flex: 1,
            child: PuzzleSolverPanel(
              stage: _activeStage,
              compact: false,
              fitViewport: true,
              onStageChanged: _handleStageChanged,
              onProgressUpdated: _handleProgressUpdated,
              onRewardEarned: _handleRewardEarned,
            ),
          ),
          const VerticalDivider(
            width: 1,
            thickness: 1,
            color: AppColors.surfaceCard,
          ),
          // Right: Header + Elo Reward Rules / Last Earned + Stage Map
          Expanded(
            flex: 1,
            child: Column(
              children: [
                if (showDashboardHeader)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 14,
                    ),
                    decoration: const BoxDecoration(
                      color: AppColors.surfaceDark,
                      border: Border(
                        bottom: BorderSide(color: AppColors.surfaceCard),
                      ),
                    ),
                    child: Row(
                      children: [
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'PUZZLES',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.gold,
                                  letterSpacing: 1.4,
                                ),
                              ),
                              SizedBox(height: 2),
                              Text(
                                'Endless tactics & stage map',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: AppColors.ivoryMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (_stars.isNotEmpty)
                          IconButton(
                            tooltip: 'Reset progress',
                            icon: const Icon(
                              Icons.refresh_rounded,
                              color: AppColors.ivoryMuted,
                              size: 18,
                            ),
                            onPressed: _confirmResetProgress,
                          ),
                        if (widget.onBackToPlayHub != null)
                          TextButton.icon(
                            style: TextButton.styleFrom(
                              foregroundColor: AppColors.gold,
                              visualDensity: VisualDensity.compact,
                            ),
                            onPressed: widget.onBackToPlayHub,
                            icon: const Icon(Icons.flash_on, size: 15),
                            label: const Text(
                              'Play Hub',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                _buildXpRewardStrip(),
                Expanded(
                  child: _buildMapScrollArea(
                    totalStars: totalStars,
                    completedCount: completedCount,
                    highestUnlocked: highestUnlocked,
                    inlineSelect: true,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _handleRewardEarned(PuzzleRewardSummary r) {
    setState(() {
      _lastReward = r;
      _xpStats = PuzzleXpStats(
        xp: r.totalXp > 0 ? r.totalXp : _xpStats.xp + r.xpDelta,
        streak: r.streakCount,
        bestStreak: math.max(_xpStats.bestStreak, r.streakCount),
        solvedCount: _xpStats.solvedCount + 1,
      );
    });
  }

  Widget _buildXpRewardStrip() {
    final last = _lastReward;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
      decoration: const BoxDecoration(
        color: AppColors.surfaceCard,
        border: Border(bottom: BorderSide(color: AppColors.surfaceDark)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.gold.withAlpha(32),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.gold.withAlpha(120)),
                ),
                child: Text(
                  'Lv.${_xpStats.level}',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: AppColors.gold,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: _xpStats.levelProgress,
                    minHeight: 7,
                    backgroundColor: AppColors.backgroundDark,
                    valueColor: const AlwaysStoppedAnimation<Color>(
                      AppColors.gold,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${_xpStats.xp} XP',
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: AppColors.ivory,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 5,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _buildXpMiniTag('+1', 'Solve', AppColors.ivory),
              _buildXpMiniTag('+1', 'Streak', AppColors.warning),
              _buildXpMiniTag('+5', '<5s', AppColors.success),
              _buildXpMiniTag('+10', '<3s Streak', AppColors.goldLight),
              if (last != null)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.success.withAlpha(32),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.success.withAlpha(150)),
                  ),
                  child: Text(
                    'Last: +${last.xpDelta} XP (${(last.solveTimeMs / 1000.0).toStringAsFixed(1)}s)',
                    style: const TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.bold,
                      color: AppColors.success,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildXpMiniTag(String delta, String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: AppColors.backgroundDark,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withAlpha(90)),
      ),
      child: RichText(
        text: TextSpan(
          children: [
            TextSpan(
              text: '$delta ',
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
            TextSpan(
              text: label,
              style: const TextStyle(
                fontSize: 10.5,
                color: AppColors.ivoryMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmbeddedHeaderBar({
    required int totalStars,
    required int highestUnlocked,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: const BoxDecoration(
        color: AppColors.surfaceDark,
        border: Border(
          bottom: BorderSide(color: AppColors.surfaceCard, width: 1),
        ),
      ),
      child: Row(
        children: [
          _buildSegmentTab(
            icon: Icons.extension_rounded,
            label: 'Puzzle ${_activeStage.stageNumber}',
            selected: !_showMapInEmbedded,
            onTap: () => setState(() => _showMapInEmbedded = false),
          ),
          const SizedBox(width: 6),
          _buildSegmentTab(
            icon: Icons.map_outlined,
            label: 'Map',
            selected: _showMapInEmbedded,
            onTap: () {
              setState(() => _showMapInEmbedded = true);
              WidgetsBinding.instance.addPostFrameCallback((_) {
                _jumpToCurrentStage(animate: false);
              });
            },
          ),
          const Spacer(),
          _buildStatPill(
            icon: Icons.star_rounded,
            iconColor: AppColors.goldLight,
            label: '$totalStars',
          ),
          if (_stars.isNotEmpty) ...[
            const SizedBox(width: 4),
            IconButton(
              tooltip: 'Reset',
              visualDensity: VisualDensity.compact,
              iconSize: 17,
              color: AppColors.ivoryMuted,
              onPressed: _confirmResetProgress,
              icon: const Icon(Icons.refresh_rounded),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSegmentTab({
    required IconData icon,
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? AppColors.gold : AppColors.surfaceCard,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 14,
              color: selected ? AppColors.backgroundDark : AppColors.ivoryMuted,
            ),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: selected ? AppColors.backgroundDark : AppColors.ivory,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMapScrollArea({
    required int totalStars,
    required int completedCount,
    required int highestUnlocked,
    required bool inlineSelect,
  }) {
    final zoneCount = PuzzleProgressStore.visibleZoneCount(_stars);

    return Column(
      children: [
        _buildSummaryBar(
          totalStars: totalStars,
          completedCount: completedCount,
          highestUnlocked: highestUnlocked,
        ),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final mapWidth = constraints.maxWidth.clamp(280.0, 560.0);
              return SingleChildScrollView(
                controller: _scrollController,
                padding: const EdgeInsets.fromLTRB(12, 16, 12, 32),
                child: Center(
                  child: SizedBox(
                    width: mapWidth,
                    child: Column(
                      children: [
                        _buildEndlessHorizonBanner(zoneCount),
                        const SizedBox(height: 16),
                        for (int z = zoneCount - 1; z >= 0; z--) ...[
                          _buildZoneSection(
                            getPuzzleZone(z),
                            mapWidth,
                            highestUnlocked,
                            inlineSelect: inlineSelect,
                          ),
                          if (z > 0) _buildZoneConnector(getPuzzleZone(z)),
                        ],
                        const SizedBox(height: 8),
                        _buildStartMarker(),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildSummaryBar({
    required int totalStars,
    required int completedCount,
    required int highestUnlocked,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: const BoxDecoration(
        color: AppColors.surfaceDark,
        border: Border(
          bottom: BorderSide(color: AppColors.surfaceCard, width: 1),
        ),
      ),
      child: Row(
        children: [
          _buildStatPill(
            icon: Icons.star_rounded,
            iconColor: AppColors.goldLight,
            label: '$totalStars',
          ),
          const SizedBox(width: 8),
          _buildStatPill(
            icon: Icons.all_inclusive_rounded,
            iconColor: AppColors.success,
            label: '$completedCount cleared',
          ),
          const Spacer(),
          TextButton.icon(
            style: TextButton.styleFrom(
              foregroundColor: AppColors.gold,
              backgroundColor: AppColors.gold.withAlpha(24),
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
                side: BorderSide(color: AppColors.gold.withAlpha(100)),
              ),
            ),
            onPressed: () => _jumpToCurrentStage(animate: true),
            icon: const Icon(Icons.my_location_rounded, size: 14),
            label: Text(
              'Stage $highestUnlocked',
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatPill({
    required IconData icon,
    required Color iconColor,
    required String label,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: AppColors.surfaceCard,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: iconColor, size: 15),
          const SizedBox(width: 5),
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: AppColors.ivory,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEndlessHorizonBanner(int zoneCount) {
    final nextEndlessStage = zoneCount * stagesPerZone + 1;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.surfaceDark,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.gold.withAlpha(90), width: 1.2),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(
            Icons.all_inclusive_rounded,
            color: AppColors.gold,
            size: 22,
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'ENDLESS MODE',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: AppColors.gold,
                  letterSpacing: 1.2,
                ),
              ),
              Text(
                'More stages unlock automatically past Stage ${nextEndlessStage - 1}',
                style: const TextStyle(
                  fontSize: 10.5,
                  color: AppColors.ivoryMuted,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStartMarker() {
    return Column(
      children: [
        Container(width: 2, height: 18, color: AppColors.gold.withAlpha(140)),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          decoration: BoxDecoration(
            color: AppColors.surfaceDark,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppColors.gold.withAlpha(120)),
          ),
          child: const Text(
            'START',
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.bold,
              color: AppColors.gold,
              letterSpacing: 1.3,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildZoneConnector(PuzzleZone upperZone) {
    final prevEndUnlocked = PuzzleProgressStore.isStageUnlocked(
      upperZone.startStage,
      _stars,
    );
    return SizedBox(
      height: 26,
      child: Center(
        child: Container(
          width: 4,
          height: 26,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(2),
            color: prevEndUnlocked
                ? AppColors.gold.withAlpha(200)
                : AppColors.surfaceCard,
          ),
        ),
      ),
    );
  }

  Widget _buildZoneSection(
    PuzzleZone zone,
    double mapWidth,
    int highestUnlocked, {
    required bool inlineSelect,
  }) {
    final zoneStages = getStagesForZone(zone.index).reversed.toList();
    final earnedZoneStars = PuzzleProgressStore.zoneStars(_stars, zone);
    final zoneHeight =
        _zoneTopPadding +
        _zoneBottomPadding +
        (zoneStages.length - 1) * _stepHeight +
        _nodeSize;

    final List<Offset> centers = [];
    final double usableAmplitude = ((mapWidth - _nodeSize) * 0.29).clamp(
      44.0,
      122.0,
    );
    final double centerX = mapWidth / 2;

    for (int i = 0; i < zoneStages.length; i++) {
      final stage = zoneStages[i];
      final phase = (stage.stageNumber - 1) * 1.05;
      final dx = math.sin(phase) * usableAmplitude;
      final dy = _zoneTopPadding + (_nodeSize / 2) + i * _stepHeight;
      centers.add(Offset(centerX + dx, dy));
    }

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surfaceDark.withAlpha(155),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: zone.accentColor.withAlpha(75), width: 1.2),
        gradient: LinearGradient(
          colors: [
            zone.accentColor.withAlpha(28),
            AppColors.backgroundDark.withAlpha(220),
            AppColors.surfaceDark.withAlpha(180),
          ],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            decoration: BoxDecoration(
              color: zone.accentColor.withAlpha(32),
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(21),
              ),
              border: Border(
                bottom: BorderSide(color: zone.accentColor.withAlpha(70)),
              ),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: AppColors.backgroundDark.withAlpha(180),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: zone.accentColor.withAlpha(140)),
                  ),
                  child: Icon(zone.icon, color: zone.accentColor, size: 18),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        zone.title,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: zone.accentColor,
                          letterSpacing: 1.1,
                        ),
                      ),
                      Text(
                        zone.subtitle,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 10,
                          color: AppColors.ivoryMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.backgroundDark.withAlpha(190),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.gold.withAlpha(90)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.star_rounded,
                        size: 13,
                        color: AppColors.goldLight,
                      ),
                      const SizedBox(width: 3),
                      Text(
                        '$earnedZoneStars/${zone.maxStars}',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: AppColors.ivory,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          SizedBox(
            width: mapWidth,
            height: zoneHeight,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  child: CustomPaint(
                    painter: _SagaPathPainter(
                      centers: centers,
                      stages: zoneStages,
                      starsMap: _stars,
                      accentColor: zone.accentColor,
                    ),
                  ),
                ),
                for (int i = 0; i < zoneStages.length; i++)
                  _buildStageNodeWidget(
                    stage: zoneStages[i],
                    center: centers[i],
                    mapWidth: mapWidth,
                    accentColor: zone.accentColor,
                    isCurrent:
                        zoneStages[i].stageNumber == highestUnlocked &&
                        (_stars[zoneStages[i].stageNumber] ?? 0) == 0,
                    isSelected:
                        inlineSelect &&
                        _activeStage.stageNumber == zoneStages[i].stageNumber,
                    inlineSelect: inlineSelect,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStageNodeWidget({
    required PuzzleStage stage,
    required Offset center,
    required double mapWidth,
    required Color accentColor,
    required bool isCurrent,
    required bool isSelected,
    required bool inlineSelect,
  }) {
    final earnedStars = _stars[stage.stageNumber] ?? 0;
    final isUnlocked = PuzzleProgressStore.isStageUnlocked(
      stage.stageNumber,
      _stars,
    );
    final isCompleted = earnedStars > 0;
    final bool placeLabelOnRight = center.dx <= mapWidth / 2;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned(
          top: center.dy - 17,
          left: placeLabelOnRight ? center.dx + (_nodeSize / 2) + 12 : 10,
          right: placeLabelOnRight
              ? 10
              : mapWidth - (center.dx - (_nodeSize / 2) - 12),
          child: Align(
            alignment: placeLabelOnRight
                ? Alignment.centerLeft
                : Alignment.centerRight,
            child: GestureDetector(
              onTap: () => _openStage(stage, inline: inlineSelect),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: BoxDecoration(
                  color: AppColors.backgroundDark.withAlpha(
                    isUnlocked ? 210 : 140,
                  ),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: isSelected
                        ? AppColors.goldLight
                        : (isCurrent
                              ? AppColors.gold.withAlpha(180)
                              : (isCompleted
                                    ? accentColor.withAlpha(110)
                                    : AppColors.surfaceCard)),
                    width: isSelected ? 1.6 : 1,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: placeLabelOnRight
                      ? CrossAxisAlignment.start
                      : CrossAxisAlignment.end,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      stage.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: isUnlocked
                            ? AppColors.ivory
                            : AppColors.ivoryMuted.withAlpha(140),
                      ),
                    ),
                    Text(
                      stage.goal,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 9,
                        color: isCurrent || isSelected
                            ? AppColors.gold
                            : AppColors.ivoryMuted.withAlpha(
                                isUnlocked ? 200 : 110,
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        Positioned(
          left: center.dx - (_nodeSize / 2),
          top: center.dy - (_nodeSize / 2),
          width: _nodeSize,
          height: _nodeSize,
          child: GestureDetector(
            onTap: () => _openStage(stage, inline: inlineSelect),
            child: AnimatedBuilder(
              animation: _pulseController,
              builder: (context, child) {
                final pulse = isCurrent ? _pulseController.value : 0.0;
                return Stack(
                  clipBehavior: Clip.none,
                  alignment: Alignment.center,
                  children: [
                    if (isCurrent)
                      Container(
                        width: _nodeSize + 10 + (pulse * 12),
                        height: _nodeSize + 10 + (pulse * 12),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppColors.gold.withAlpha(
                            (70 - (pulse * 40)).round(),
                          ),
                        ),
                      ),
                    child!,
                  ],
                );
              },
              child: Container(
                width: _nodeSize,
                height: _nodeSize,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: isCompleted
                      ? const RadialGradient(
                          colors: [
                            Color(0xFFFFE066),
                            AppColors.gold,
                            Color(0xFF9C7A17),
                          ],
                          center: Alignment(-0.25, -0.35),
                          radius: 0.95,
                        )
                      : (isCurrent
                            ? RadialGradient(
                                colors: [
                                  accentColor,
                                  AppColors.gold,
                                  const Color(0xFF8C6D14),
                                ],
                                center: const Alignment(-0.25, -0.35),
                                radius: 0.95,
                              )
                            : const RadialGradient(
                                colors: [Color(0xFF2B384E), Color(0xFF151E2E)],
                                center: Alignment(-0.2, -0.3),
                              )),
                  border: Border.all(
                    color: isSelected
                        ? Colors.white
                        : (isCurrent
                              ? AppColors.goldLight
                              : (isCompleted
                                    ? AppColors.ivory.withAlpha(190)
                                    : AppColors.surfaceCard)),
                    width: isSelected || isCurrent ? 3 : 2,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: isCurrent || isSelected
                          ? AppColors.gold.withAlpha(130)
                          : (isCompleted
                                ? AppColors.gold.withAlpha(80)
                                : Colors.black54),
                      blurRadius: isCurrent ? 14 : 8,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Center(
                  child: isUnlocked
                      ? Text(
                          '${stage.stageNumber}',
                          style: TextStyle(
                            fontSize: stage.stageNumber >= 100 ? 15 : 19,
                            fontWeight: FontWeight.w900,
                            color: AppColors.backgroundDark,
                          ),
                        )
                      : Icon(
                          Icons.lock_rounded,
                          size: 21,
                          color: AppColors.ivoryMuted.withAlpha(140),
                        ),
                ),
              ),
            ),
          ),
        ),
        if (isCurrent)
          Positioned(
            left: center.dx - 24,
            top: center.dy - (_nodeSize / 2) - 20,
            child: Container(
              width: 48,
              padding: const EdgeInsets.symmetric(vertical: 2),
              decoration: BoxDecoration(
                color: AppColors.goldLight,
                borderRadius: BorderRadius.circular(10),
                boxShadow: const [
                  BoxShadow(color: Colors.black54, blurRadius: 6),
                ],
              ),
              child: const Center(
                child: Text(
                  'PLAY',
                  style: TextStyle(
                    fontSize: 9,
                    fontWeight: FontWeight.w900,
                    color: AppColors.backgroundDark,
                    letterSpacing: 0.8,
                  ),
                ),
              ),
            ),
          ),
        if (isCompleted)
          Positioned(
            left: center.dx - 32,
            top: center.dy + (_nodeSize / 2) + 4,
            child: SizedBox(
              width: 64,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(3, (idx) {
                  final filled = idx < earnedStars;
                  return Icon(
                    filled ? Icons.star_rounded : Icons.star_outline_rounded,
                    size: idx == 1 ? 18 : 15,
                    color: filled
                        ? AppColors.goldLight
                        : AppColors.ivoryMuted.withAlpha(100),
                  );
                }),
              ),
            ),
          ),
      ],
    );
  }
}

class _SagaPathPainter extends CustomPainter {
  final List<Offset> centers;
  final List<PuzzleStage> stages;
  final Map<int, int> starsMap;
  final Color accentColor;

  _SagaPathPainter({
    required this.centers,
    required this.stages,
    required this.starsMap,
    required this.accentColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (centers.length < 2) return;

    final orbPaint = Paint()
      ..color = accentColor.withAlpha(18)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 42);
    canvas.drawCircle(
      Offset(size.width * 0.25, size.height * 0.3),
      70,
      orbPaint,
    );
    canvas.drawCircle(
      Offset(size.width * 0.75, size.height * 0.7),
      78,
      orbPaint,
    );

    for (int i = 0; i < centers.length - 1; i++) {
      final p1 = centers[i];
      final p2 = centers[i + 1];
      final higherStage = stages[i];
      final lowerStage = stages[i + 1];

      final midY = (p1.dy + p2.dy) / 2;
      final path = ui.Path()
        ..moveTo(p2.dx, p2.dy)
        ..cubicTo(p2.dx, midY, p1.dx, midY, p1.dx, p1.dy);

      final isSegmentUnlocked =
          PuzzleProgressStore.isStageUnlocked(
            higherStage.stageNumber,
            starsMap,
          ) &&
          PuzzleProgressStore.isStageUnlocked(lowerStage.stageNumber, starsMap);

      if (isSegmentUnlocked) {
        final glowPaint = Paint()
          ..color = AppColors.gold.withAlpha(65)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 11
          ..strokeCap = StrokeCap.round;
        final solidPaint = Paint()
          ..color = AppColors.gold
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5
          ..strokeCap = StrokeCap.round;
        canvas.drawPath(path, glowPaint);
        canvas.drawPath(path, solidPaint);
      } else {
        final lockedPaint = Paint()
          ..color = AppColors.surfaceCard.withAlpha(220)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4
          ..strokeCap = StrokeCap.round;
        _drawDashedPath(canvas, path, lockedPaint, dashLength: 8, gapLength: 8);
      }
    }
  }

  void _drawDashedPath(
    Canvas canvas,
    ui.Path path,
    Paint paint, {
    required double dashLength,
    required double gapLength,
  }) {
    for (final metric in path.computeMetrics()) {
      double distance = 0;
      while (distance < metric.length) {
        final end = math.min(distance + dashLength, metric.length);
        canvas.drawPath(metric.extractPath(distance, end), paint);
        distance += dashLength + gapLength;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _SagaPathPainter oldDelegate) {
    return oldDelegate.starsMap != starsMap ||
        oldDelegate.centers != centers ||
        oldDelegate.accentColor != accentColor;
  }
}
