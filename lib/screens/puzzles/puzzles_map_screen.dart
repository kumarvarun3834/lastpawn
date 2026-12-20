import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import 'puzzle_data.dart';
import 'puzzle_solver_screen.dart';

class PuzzlesMapScreen extends StatefulWidget {
  final bool isEmbedded;
  final VoidCallback? onOpenDrawer;

  const PuzzlesMapScreen({
    super.key,
    this.isEmbedded = false,
    this.onOpenDrawer,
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

  static const double _stepHeight = 112.0;
  static const double _zoneTopPadding = 28.0;
  static const double _zoneBottomPadding = 34.0;
  static const double _nodeSize = 60.0;

  @override
  void initState() {
    super.initState();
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

  Future<void> _loadProgress({bool scrollToCurrent = false}) async {
    final loaded = await PuzzleProgressStore.loadStars();
    if (!mounted) return;
    setState(() {
      _stars = loaded;
      _loading = false;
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
    // Stages are rendered top-to-bottom descending (18 at top, 1 at bottom).
    final maxScroll = _scrollController.position.maxScrollExtent;
    final ratioFromTop = 1.0 - ((current - 1) / (puzzleStages.length - 1));
    final target = (maxScroll * ratioFromTop).clamp(0.0, maxScroll);
    if (animate) {
      _scrollController.animateTo(
        target,
        duration: const Duration(milliseconds: 480),
        curve: Curves.easeOutCubic,
      );
    } else {
      _scrollController.jumpTo(target);
    }
  }

  Future<void> _openStage(PuzzleStage stage) async {
    final unlocked = PuzzleProgressStore.isStageUnlocked(
      stage.stageNumber,
      _stars,
    );
    if (!unlocked) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          duration: const Duration(milliseconds: 1400),
          content: Text('Clear Stage ${stage.stageNumber - 1} first!'),
        ),
      );
      return;
    }

    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => PuzzleSolverScreen(stage: stage)),
    );
    await _loadProgress();
  }

  Future<void> _confirmResetProgress() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surfaceDark,
        title: const Text(
          'Reset Puzzle Progress?',
          style: TextStyle(color: AppColors.gold, fontSize: 16),
        ),
        content: const Text(
          'This clears all earned stars and locks stages back to Stage 1.',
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
      await _loadProgress(scrollToCurrent: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final totalStars = PuzzleProgressStore.totalStars(_stars);
    final maxStars = PuzzleProgressStore.maxTotalStars();
    final highestUnlocked = PuzzleProgressStore.highestUnlockedStage(_stars);
    final completedCount = _stars.length;

    final bodyContent = _loading
        ? const Center(child: CircularProgressIndicator(color: AppColors.gold))
        : Column(
            children: [
              _buildSummaryBar(
                totalStars: totalStars,
                maxStars: maxStars,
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
                              // Crown Summit Banner at top
                              _buildSummitBanner(
                                completedCount == puzzleStages.length,
                              ),
                              const SizedBox(height: 16),
                              // Render zones top-down (Zone 3 -> Zone 2 -> Zone 1)
                              for (
                                int z = puzzleZones.length - 1;
                                z >= 0;
                                z--
                              ) ...[
                                _buildZoneSection(
                                  puzzleZones[z],
                                  mapWidth,
                                  highestUnlocked,
                                ),
                                if (z > 0) _buildZoneConnector(puzzleZones[z]),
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

    if (widget.isEmbedded) {
      return Container(color: AppColors.backgroundDark, child: bodyContent);
    }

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
          'PUZZLE MAP',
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
      body: SafeArea(child: bodyContent),
    );
  }

  Widget _buildSummaryBar({
    required int totalStars,
    required int maxStars,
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
            label: '$totalStars / $maxStars',
          ),
          const SizedBox(width: 8),
          _buildStatPill(
            icon: Icons.check_circle_outline_rounded,
            iconColor: AppColors.success,
            label: '$completedCount / ${puzzleStages.length}',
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

  Widget _buildSummitBanner(bool allCleared) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: allCleared
              ? [const Color(0xFF4A3B10), AppColors.surfaceDark]
              : [AppColors.surfaceCard, AppColors.surfaceDark],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: allCleared
              ? AppColors.goldLight
              : AppColors.gold.withAlpha(80),
          width: 1.4,
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.emoji_events_rounded,
            color: allCleared ? AppColors.goldLight : AppColors.gold,
            size: 24,
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                allCleared
                    ? 'GRANDMASTER SUMMIT REACHED!'
                    : 'GRANDMASTER SUMMIT',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: AppColors.gold,
                  letterSpacing: 1.2,
                ),
              ),
              Text(
                allCleared
                    ? 'All 18 tactical stages conquered'
                    : 'Clear all 3 zones to claim the crown',
                style: const TextStyle(
                  fontSize: 11,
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
            'JOURNEY START',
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
      height: 28,
      child: Center(
        child: Container(
          width: 4,
          height: 28,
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
    int highestUnlocked,
  ) {
    // Stages ordered bottom-to-top, so index 0 in the painted stack is the highest stage.
    final zoneStages = puzzleStages
        .where((s) => s.zoneIndex == zone.index)
        .toList()
        .reversed
        .toList();
    final earnedZoneStars = PuzzleProgressStore.zoneStars(_stars, zone);
    final zoneHeight =
        _zoneTopPadding +
        _zoneBottomPadding +
        (zoneStages.length - 1) * _stepHeight +
        _nodeSize;

    // Precompute S-curve node centers using a smooth wave across width
    final List<Offset> centers = [];
    final double usableAmplitude = ((mapWidth - _nodeSize) * 0.29).clamp(
      48.0,
      128.0,
    );
    final double centerX = mapWidth / 2;

    for (int i = 0; i < zoneStages.length; i++) {
      final stage = zoneStages[i];
      // Deterministic sine phase per stage so curve flows seamlessly across zones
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
          // Zone Header Banner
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

          // Winding S-curve stage map canvas
          SizedBox(
            width: mapWidth,
            height: zoneHeight,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                // Connecting path painter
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

                // Stage nodes & labels
                for (int i = 0; i < zoneStages.length; i++)
                  _buildStageNodeWidget(
                    stage: zoneStages[i],
                    center: centers[i],
                    mapWidth: mapWidth,
                    accentColor: zone.accentColor,
                    isCurrent:
                        zoneStages[i].stageNumber == highestUnlocked &&
                        (_stars[zoneStages[i].stageNumber] ?? 0) == 0,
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
        // Stage title tag placed on the open side of the S-curve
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
              onTap: () => _openStage(stage),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: BoxDecoration(
                  color: AppColors.backgroundDark.withAlpha(
                    isUnlocked ? 210 : 140,
                  ),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: isCurrent
                        ? AppColors.gold.withAlpha(180)
                        : (isCompleted
                              ? accentColor.withAlpha(110)
                              : AppColors.surfaceCard),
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
                        color: isCurrent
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

        // Interactive circular stage node
        Positioned(
          left: center.dx - (_nodeSize / 2),
          top: center.dy - (_nodeSize / 2),
          width: _nodeSize,
          height: _nodeSize,
          child: GestureDetector(
            onTap: () => _openStage(stage),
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
                    color: isCurrent
                        ? AppColors.goldLight
                        : (isCompleted
                              ? AppColors.ivory.withAlpha(190)
                              : AppColors.surfaceCard),
                    width: isCurrent ? 3 : 2,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: isCurrent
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
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w900,
                            color: AppColors.backgroundDark,
                          ),
                        )
                      : Icon(
                          Icons.lock_rounded,
                          size: 22,
                          color: AppColors.ivoryMuted.withAlpha(140),
                        ),
                ),
              ),
            ),
          ),
        ),

        // Floating PLAY badge on current playable stage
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

        // Earned 1–3 stars under completed stages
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

    // Paint subtle background glow orbs behind zone nodes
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
      final p1 = centers[i]; // Higher stage
      final p2 = centers[i + 1]; // Lower stage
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
