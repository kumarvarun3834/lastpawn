import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../core/services/puzzle_level_stream_service.dart';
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
  final PuzzleLevelStreamService _levelService = PuzzleLevelStreamService();
  final ScrollController _scrollController = ScrollController();
  final Map<int, GlobalKey> _stageKeys = {};
  final Map<String, Stream<PuzzleNodeState>> _nodeStreams = {};
  final Map<int, Stream<int>> _zoneStarStreams = {};
  final ValueNotifier<bool> _showMapInEmbedded = ValueNotifier<bool>(false);

  late final AnimationController _pulseController;
  late final Stream<bool> _loadedStream;
  late final Stream<bool> _hasStarsStream;
  late final Stream<int> _zoneCountStream;
  late final Stream<int> _highestUnlockedStream;
  late final Stream<int> _activeStageNumberStream;
  late final Stream<PuzzleXpStats> _xpStatsStream;
  late final Stream<PuzzleRewardSummary?> _lastRewardStream;
  late final Stream<PuzzleSummaryState> _summaryStream;

  bool _didInitialScroll = false;

  static const double _stepHeight = 108.0;
  static const double _zoneTopPadding = 26.0;
  static const double _zoneBottomPadding = 32.0;
  static const double _nodeSize = 58.0;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat(reverse: true);

    _loadedStream = _levelService.loadedStream;
    _hasStarsStream = _levelService.hasStarsStream;
    _zoneCountStream = _levelService.zoneCountStream;
    _highestUnlockedStream = _levelService.highestUnlockedStream;
    _activeStageNumberStream = _levelService.activeStageNumberStream;
    _xpStatsStream = _levelService.xpStatsStream;
    _lastRewardStream = _levelService.lastRewardStream;
    _summaryStream = _levelService.summaryStream;

    _initProgress();
  }

  @override
  void dispose() {
    _showMapInEmbedded.dispose();
    _pulseController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _initProgress() async {
    final snapshot = await _levelService.ensureLoaded(
      updateActiveToHighest: true,
    );
    if (!mounted) return;
    if (!_didInitialScroll) {
      _scheduleScrollToStage(
        snapshot.activeStageNumber,
        animate: false,
        markInitialDone: true,
      );
    }
  }

  Stream<PuzzleNodeState> _nodeStreamFor(
    int stageNumber, {
    required bool trackSelection,
  }) {
    final key = '$stageNumber:$trackSelection';
    return _nodeStreams.putIfAbsent(
      key,
      () => _levelService.nodeStateStream(
        stageNumber,
        trackSelection: trackSelection,
      ),
    );
  }

  Stream<int> _zoneStarsStreamFor(PuzzleZone zone) {
    return _zoneStarStreams.putIfAbsent(
      zone.index,
      () => _levelService.zoneStarsStream(zone),
    );
  }

  GlobalKey _stageKeyFor(int stageNumber) =>
      _stageKeys.putIfAbsent(stageNumber, () => GlobalKey());

  void _scheduleScrollToStage(
    int stageNumber, {
    bool animate = true,
    bool markInitialDone = false,
  }) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final scrolled = _scrollToStage(stageNumber, animate: animate);
      if (scrolled && markInitialDone) {
        _didInitialScroll = true;
      } else if (!scrolled && markInitialDone && !_didInitialScroll) {
        // Retry once layout settles if the map wasn't attached on the first frame.
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          if (_scrollToStage(stageNumber, animate: false)) {
            _didInitialScroll = true;
          }
        });
      }
    });
  }

  bool _scrollToStage(int stageNumber, {bool animate = true}) {
    if (!_scrollController.hasClients) return false;
    final targetContext = _stageKeys[stageNumber]?.currentContext;
    if (targetContext != null && targetContext.mounted) {
      Scrollable.ensureVisible(
        targetContext,
        alignment: 0.5,
        duration: animate ? const Duration(milliseconds: 420) : Duration.zero,
        curve: Curves.easeOutCubic,
      );
      return true;
    }

    final snapshot = _levelService.snapshot;
    final zoneCount = snapshot.zoneCount;
    final totalStagesVisible = zoneCount * stagesPerZone;
    final maxScroll = _scrollController.position.maxScrollExtent;
    final ratioFromTop =
        1.0 - ((stageNumber - 1) / math.max(1, totalStagesVisible - 1));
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
    return true;
  }

  void _jumpToCurrentStage({bool animate = true}) {
    _scrollToStage(_levelService.snapshot.highestUnlocked, animate: animate);
  }

  Future<void> _openStage(PuzzleStage stage, {required bool inline}) async {
    final snapshot = _levelService.snapshot;
    final unlocked = PuzzleProgressStore.isStageUnlocked(
      stage.stageNumber,
      snapshot.stars,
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
      _levelService.setActiveStage(stage.stageNumber);
      if (widget.isEmbedded && !widget.splitWorkspace) {
        _showMapInEmbedded.value = false;
      } else {
        _scheduleScrollToStage(stage.stageNumber, animate: true);
      }
      return;
    }

    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => PuzzleSolverScreen(stage: stage)),
    );
    if (!mounted) return;
    _levelService.setActiveStage(_levelService.snapshot.highestUnlocked);
  }

  void _handleStageChanged(PuzzleStage nextStage) {
    _levelService.setActiveStage(nextStage.stageNumber);
    _scheduleScrollToStage(nextStage.stageNumber, animate: true);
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
      await _levelService.resetProgress();
      _scheduleScrollToStage(1, animate: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<bool>(
      initialData: _levelService.snapshot.loaded,
      stream: _loadedStream,
      builder: (context, loadedSnap) {
        if (!(loadedSnap.data ?? false)) {
          const loader = Center(
            child: CircularProgressIndicator(color: AppColors.gold),
          );
          if (widget.isEmbedded || widget.splitWorkspace) {
            return Container(color: AppColors.backgroundDark, child: loader);
          }
          return const Scaffold(
            backgroundColor: AppColors.backgroundDark,
            body: loader,
          );
        }

        if (!_didInitialScroll) {
          _scheduleScrollToStage(
            _levelService.snapshot.activeStageNumber,
            animate: false,
            markInitialDone: true,
          );
        }

        // Full desktop split-workspace mode (used by DashboardScreen on wide screens):
        // Left = single fitted Puzzle Board (NO bottom match logs bar),
        // Right = PUZZLES header + XP reward guide + interactive Stage Map.
        if (widget.splitWorkspace) {
          return _buildSplitWorkspace(showDashboardHeader: true);
        }

        // Embedded fallback (narrow right-panel usage)
        if (widget.isEmbedded) {
          return Container(
            color: AppColors.backgroundDark,
            child: Column(
              children: [
                _buildEmbeddedHeaderBar(),
                Expanded(
                  child: ValueListenableBuilder<bool>(
                    valueListenable: _showMapInEmbedded,
                    builder: (context, showMap, _) {
                      if (showMap) {
                        return _buildMapScrollArea(inlineSelect: true);
                      }
                      return _buildActiveSolverPanel(
                        compact: true,
                        onOpenMap: () {
                          _showMapInEmbedded.value = true;
                          _scheduleScrollToStage(
                            _levelService.snapshot.activeStageNumber,
                            animate: false,
                          );
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          );
        }

        // Standalone screen: on wide screens (>= 820px), show single Puzzle Board on
        // the left and Stage Map + XP rewards on the right.
        return Scaffold(
          backgroundColor: AppColors.backgroundDark,
          appBar: AppBar(
            toolbarHeight: 48,
            backgroundColor: AppColors.surfaceDark,
            leading: widget.onOpenDrawer != null
                ? IconButton(
                    icon: const Icon(
                      Icons.menu,
                      color: AppColors.gold,
                      size: 20,
                    ),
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
              _buildResetAction(iconSize: 20, tooltip: 'Reset progress'),
            ],
          ),
          body: SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                if (constraints.maxWidth >= 820) {
                  return _buildSplitWorkspace(showDashboardHeader: false);
                }
                return _buildMapScrollArea(inlineSelect: false);
              },
            ),
          ),
        );
      },
    );
  }

  Widget _buildActiveSolverPanel({
    required bool compact,
    VoidCallback? onOpenMap,
  }) {
    return StreamBuilder<int>(
      initialData: _levelService.snapshot.activeStageNumber,
      stream: _activeStageNumberStream,
      builder: (context, snap) {
        final stageNumber =
            snap.data ?? _levelService.snapshot.activeStageNumber;
        return PuzzleSolverPanel(
          stage: getPuzzleStage(stageNumber),
          compact: compact,
          fitViewport: true,
          onOpenMap: onOpenMap,
          onStageChanged: _handleStageChanged,
        );
      },
    );
  }

  Widget _buildResetAction({
    required double iconSize,
    required String tooltip,
    bool compact = false,
  }) {
    return StreamBuilder<bool>(
      initialData: _levelService.snapshot.stars.isNotEmpty,
      stream: _hasStarsStream,
      builder: (context, snap) {
        if (!(snap.data ?? false)) return const SizedBox.shrink();
        return IconButton(
          tooltip: tooltip,
          visualDensity: compact ? VisualDensity.compact : null,
          icon: Icon(
            Icons.refresh_rounded,
            color: AppColors.ivoryMuted,
            size: iconSize,
          ),
          onPressed: _confirmResetProgress,
        );
      },
    );
  }

  Widget _buildSplitWorkspace({required bool showDashboardHeader}) {
    return Container(
      color: AppColors.backgroundDark,
      child: Row(
        children: [
          // Left: Single interactive puzzle board (isolated from map star/XP rebuilds)
          Expanded(flex: 1, child: _buildActiveSolverPanel(compact: false)),
          const VerticalDivider(
            width: 1,
            thickness: 1,
            color: AppColors.surfaceCard,
          ),
          // Right: Header + XP Reward Rules / Last Earned + Stage Map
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
                        _buildResetAction(
                          iconSize: 18,
                          tooltip: 'Reset progress',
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
                Expanded(child: _buildMapScrollArea(inlineSelect: true)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildXpRewardStrip() {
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
          StreamBuilder<PuzzleXpStats>(
            initialData: _levelService.snapshot.xpStats,
            stream: _xpStatsStream,
            builder: (context, snap) {
              final xpStats = snap.data ?? const PuzzleXpStats();
              return Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.gold.withAlpha(32),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppColors.gold.withAlpha(120)),
                    ),
                    child: Text(
                      'Lv.${xpStats.level}',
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
                        value: xpStats.levelProgress,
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
                    '${xpStats.xp} XP',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: AppColors.ivory,
                    ),
                  ),
                ],
              );
            },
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
              StreamBuilder<PuzzleRewardSummary?>(
                initialData: _levelService.snapshot.lastReward,
                stream: _lastRewardStream,
                builder: (context, snap) {
                  final last = snap.data;
                  if (last == null) return const SizedBox.shrink();
                  return Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.success.withAlpha(32),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: AppColors.success.withAlpha(150),
                      ),
                    ),
                    child: Text(
                      'Last: +${last.xpDelta} XP (${(last.solveTimeMs / 1000.0).toStringAsFixed(1)}s)',
                      style: const TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.bold,
                        color: AppColors.success,
                      ),
                    ),
                  );
                },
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

  Widget _buildEmbeddedHeaderBar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: const BoxDecoration(
        color: AppColors.surfaceDark,
        border: Border(
          bottom: BorderSide(color: AppColors.surfaceCard, width: 1),
        ),
      ),
      child: ValueListenableBuilder<bool>(
        valueListenable: _showMapInEmbedded,
        builder: (context, showMap, _) {
          return Row(
            children: [
              StreamBuilder<int>(
                initialData: _levelService.snapshot.activeStageNumber,
                stream: _activeStageNumberStream,
                builder: (context, snap) {
                  final stageNum =
                      snap.data ?? _levelService.snapshot.activeStageNumber;
                  return _buildSegmentTab(
                    icon: Icons.extension_rounded,
                    label: 'Puzzle $stageNum',
                    selected: !showMap,
                    onTap: () => _showMapInEmbedded.value = false,
                  );
                },
              ),
              const SizedBox(width: 6),
              _buildSegmentTab(
                icon: Icons.map_outlined,
                label: 'Map',
                selected: showMap,
                onTap: () {
                  _showMapInEmbedded.value = true;
                  _scheduleScrollToStage(
                    _levelService.snapshot.activeStageNumber,
                    animate: false,
                  );
                },
              ),
              const Spacer(),
              StreamBuilder<PuzzleSummaryState>(
                initialData: _levelService.snapshot.summary,
                stream: _summaryStream,
                builder: (context, snap) {
                  final totalStars = snap.data?.totalStars ?? 0;
                  return _buildStatPill(
                    icon: Icons.star_rounded,
                    iconColor: AppColors.goldLight,
                    label: '$totalStars',
                  );
                },
              ),
              _buildResetAction(iconSize: 17, tooltip: 'Reset', compact: true),
            ],
          );
        },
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

  Widget _buildMapScrollArea({required bool inlineSelect}) {
    return Column(
      children: [
        _buildSummaryBar(),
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
                    child: StreamBuilder<int>(
                      initialData: _levelService.snapshot.zoneCount,
                      stream: _zoneCountStream,
                      builder: (context, snap) {
                        final zoneCount =
                            snap.data ?? _levelService.snapshot.zoneCount;
                        return Column(
                          children: [
                            _buildEndlessHorizonBanner(zoneCount),
                            const SizedBox(height: 16),
                            for (int z = zoneCount - 1; z >= 0; z--) ...[
                              _buildZoneSection(
                                getPuzzleZone(z),
                                mapWidth,
                                inlineSelect: inlineSelect,
                              ),
                              if (z > 0) _buildZoneConnector(getPuzzleZone(z)),
                            ],
                            const SizedBox(height: 8),
                            _buildStartMarker(),
                          ],
                        );
                      },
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

  Widget _buildSummaryBar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: const BoxDecoration(
        color: AppColors.surfaceDark,
        border: Border(
          bottom: BorderSide(color: AppColors.surfaceCard, width: 1),
        ),
      ),
      child: StreamBuilder<PuzzleSummaryState>(
        initialData: _levelService.snapshot.summary,
        stream: _summaryStream,
        builder: (context, snap) {
          final summary = snap.data ?? _levelService.snapshot.summary;
          return Row(
            children: [
              _buildStatPill(
                icon: Icons.star_rounded,
                iconColor: AppColors.goldLight,
                label: '${summary.totalStars}',
              ),
              const SizedBox(width: 8),
              _buildStatPill(
                icon: Icons.all_inclusive_rounded,
                iconColor: AppColors.success,
                label: '${summary.completedCount} cleared',
              ),
              const Spacer(),
              TextButton.icon(
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.gold,
                  backgroundColor: AppColors.gold.withAlpha(24),
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                    side: BorderSide(color: AppColors.gold.withAlpha(100)),
                  ),
                ),
                onPressed: () => _jumpToCurrentStage(animate: true),
                icon: const Icon(Icons.my_location_rounded, size: 14),
                label: Text(
                  'Stage ${summary.highestUnlocked}',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          );
        },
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
    return StreamBuilder<int>(
      initialData: _levelService.snapshot.highestUnlocked,
      stream: _highestUnlockedStream,
      builder: (context, snap) {
        final highestUnlocked =
            snap.data ?? _levelService.snapshot.highestUnlocked;
        final prevEndUnlocked =
            upperZone.startStage <= 1 ||
            upperZone.startStage <= highestUnlocked;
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
      },
    );
  }

  Widget _buildZoneSection(
    PuzzleZone zone,
    double mapWidth, {
    required bool inlineSelect,
  }) {
    final zoneStages = getStagesForZone(zone.index).reversed.toList();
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
                      StreamBuilder<int>(
                        initialData: PuzzleProgressStore.zoneStars(
                          _levelService.snapshot.stars,
                          zone,
                        ),
                        stream: _zoneStarsStreamFor(zone),
                        builder: (context, snap) {
                          final earnedZoneStars = snap.data ?? 0;
                          return Text(
                            '$earnedZoneStars/${zone.maxStars}',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: AppColors.ivory,
                            ),
                          );
                        },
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
                  child: StreamBuilder<int>(
                    initialData: _levelService.snapshot.highestUnlocked,
                    stream: _highestUnlockedStream,
                    builder: (context, snap) {
                      final highestUnlocked =
                          snap.data ?? _levelService.snapshot.highestUnlocked;
                      return CustomPaint(
                        painter: _SagaPathPainter(
                          centers: centers,
                          stages: zoneStages,
                          highestUnlocked: highestUnlocked,
                          accentColor: zone.accentColor,
                        ),
                      );
                    },
                  ),
                ),
                for (int i = 0; i < zoneStages.length; i++)
                  _buildStageNodeStream(
                    stage: zoneStages[i],
                    center: centers[i],
                    mapWidth: mapWidth,
                    accentColor: zone.accentColor,
                    inlineSelect: inlineSelect,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStageNodeStream({
    required PuzzleStage stage,
    required Offset center,
    required double mapWidth,
    required Color accentColor,
    required bool inlineSelect,
  }) {
    return StreamBuilder<PuzzleNodeState>(
      initialData: _levelService.snapshot.nodeState(
        stage.stageNumber,
        trackSelection: inlineSelect,
      ),
      stream: _nodeStreamFor(stage.stageNumber, trackSelection: inlineSelect),
      builder: (context, snap) {
        final node =
            snap.data ??
            _levelService.snapshot.nodeState(
              stage.stageNumber,
              trackSelection: inlineSelect,
            );
        return _buildStageNodeWidget(
          stage: stage,
          center: center,
          mapWidth: mapWidth,
          accentColor: accentColor,
          node: node,
          inlineSelect: inlineSelect,
        );
      },
    );
  }

  Widget _buildStageNodeWidget({
    required PuzzleStage stage,
    required Offset center,
    required double mapWidth,
    required Color accentColor,
    required PuzzleNodeState node,
    required bool inlineSelect,
  }) {
    final earnedStars = node.stars;
    final isUnlocked = node.isUnlocked;
    final isCompleted = node.isCompleted;
    final isCurrent = node.isCurrent;
    final isSelected = node.isSelected;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned(
          left: center.dx - (_nodeSize / 2),
          top: center.dy - (_nodeSize / 2),
          width: _nodeSize,
          height: _nodeSize,
          child: GestureDetector(
            key: _stageKeyFor(stage.stageNumber),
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
  final int highestUnlocked;
  final Color accentColor;

  _SagaPathPainter({
    required this.centers,
    required this.stages,
    required this.highestUnlocked,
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
          (higherStage.stageNumber <= 1 ||
              higherStage.stageNumber <= highestUnlocked) &&
          (lowerStage.stageNumber <= 1 ||
              lowerStage.stageNumber <= highestUnlocked);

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
    return oldDelegate.highestUnlocked != highestUnlocked ||
        oldDelegate.centers != centers ||
        oldDelegate.accentColor != accentColor;
  }
}
