import 'dart:async';

import '../../screens/puzzles/puzzle_data.dart';

class PuzzleNodeState {
  final int stageNumber;
  final int stars;
  final bool isUnlocked;
  final bool isCurrent;
  final bool isSelected;

  const PuzzleNodeState({
    required this.stageNumber,
    required this.stars,
    required this.isUnlocked,
    required this.isCurrent,
    required this.isSelected,
  });

  bool get isCompleted => stars > 0;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is PuzzleNodeState &&
            other.stageNumber == stageNumber &&
            other.stars == stars &&
            other.isUnlocked == isUnlocked &&
            other.isCurrent == isCurrent &&
            other.isSelected == isSelected;
  }

  @override
  int get hashCode =>
      Object.hash(stageNumber, stars, isUnlocked, isCurrent, isSelected);
}

class PuzzleSummaryState {
  final int totalStars;
  final int completedCount;
  final int highestUnlocked;

  const PuzzleSummaryState({
    required this.totalStars,
    required this.completedCount,
    required this.highestUnlocked,
  });

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is PuzzleSummaryState &&
            other.totalStars == totalStars &&
            other.completedCount == completedCount &&
            other.highestUnlocked == highestUnlocked;
  }

  @override
  int get hashCode => Object.hash(totalStars, completedCount, highestUnlocked);
}

class PuzzleLevelSnapshot {
  final Map<int, int> stars;
  final int activeStageNumber;
  final PuzzleXpStats xpStats;
  final PuzzleRewardSummary? lastReward;
  final bool loaded;

  final int highestUnlocked;
  final int zoneCount;
  final int totalStars;
  final int completedCount;

  PuzzleLevelSnapshot({
    required Map<int, int> stars,
    required this.activeStageNumber,
    required this.xpStats,
    required this.lastReward,
    required this.loaded,
  }) : stars = Map<int, int>.unmodifiable(stars),
       highestUnlocked = PuzzleProgressStore.highestUnlockedStage(stars),
       zoneCount = PuzzleProgressStore.visibleZoneCount(stars),
       totalStars = PuzzleProgressStore.totalStars(stars),
       completedCount = stars.length;

  factory PuzzleLevelSnapshot.initial() => PuzzleLevelSnapshot(
    stars: const {},
    activeStageNumber: 1,
    xpStats: const PuzzleXpStats(),
    lastReward: null,
    loaded: false,
  );

  PuzzleSummaryState get summary => PuzzleSummaryState(
    totalStars: totalStars,
    completedCount: completedCount,
    highestUnlocked: highestUnlocked,
  );

  PuzzleNodeState nodeState(int stageNumber, {required bool trackSelection}) {
    final earnedStars = stars[stageNumber] ?? 0;
    final unlocked = stageNumber <= 1 || stageNumber <= highestUnlocked;
    return PuzzleNodeState(
      stageNumber: stageNumber,
      stars: earnedStars,
      isUnlocked: unlocked,
      isCurrent: stageNumber == highestUnlocked && earnedStars == 0,
      isSelected: trackSelection && activeStageNumber == stageNumber,
    );
  }

  PuzzleLevelSnapshot copyWith({
    Map<int, int>? stars,
    int? activeStageNumber,
    PuzzleXpStats? xpStats,
    PuzzleRewardSummary? lastReward,
    bool clearLastReward = false,
    bool? loaded,
  }) {
    return PuzzleLevelSnapshot(
      stars: stars ?? this.stars,
      activeStageNumber: activeStageNumber ?? this.activeStageNumber,
      xpStats: xpStats ?? this.xpStats,
      lastReward: clearLastReward ? null : (lastReward ?? this.lastReward),
      loaded: loaded ?? this.loaded,
    );
  }
}

/// Broadcast stream service for puzzle levels, star progress, XP, and active stage.
///
/// Widgets subscribe to granular slice streams (per node, per zone, XP strip,
/// summary bar, active stage) so updating a level never rebuilds the whole screen.
class PuzzleLevelStreamService {
  static final PuzzleLevelStreamService _instance =
      PuzzleLevelStreamService._internal();
  factory PuzzleLevelStreamService() => _instance;
  PuzzleLevelStreamService._internal();

  final StreamController<PuzzleLevelSnapshot> _controller =
      StreamController<PuzzleLevelSnapshot>.broadcast();

  PuzzleLevelSnapshot _snapshot = PuzzleLevelSnapshot.initial();
  Future<void>? _loadFuture;

  PuzzleLevelSnapshot get snapshot => _snapshot;
  Stream<PuzzleLevelSnapshot> get stream => _controller.stream;

  Stream<bool> get loadedStream =>
      _controller.stream.map((s) => s.loaded).distinct();

  Stream<int> get zoneCountStream =>
      _controller.stream.map((s) => s.zoneCount).distinct();

  Stream<bool> get hasStarsStream =>
      _controller.stream.map((s) => s.stars.isNotEmpty).distinct();

  Stream<int> get highestUnlockedStream =>
      _controller.stream.map((s) => s.highestUnlocked).distinct();

  Stream<int> get activeStageNumberStream =>
      _controller.stream.map((s) => s.activeStageNumber).distinct();

  Stream<PuzzleXpStats> get xpStatsStream =>
      _controller.stream.map((s) => s.xpStats).distinct();

  Stream<PuzzleRewardSummary?> get lastRewardStream =>
      _controller.stream.map((s) => s.lastReward).distinct();

  Stream<PuzzleSummaryState> get summaryStream =>
      _controller.stream.map((s) => s.summary).distinct();

  Stream<PuzzleNodeState> nodeStateStream(
    int stageNumber, {
    required bool trackSelection,
  }) {
    return _controller.stream
        .map((s) => s.nodeState(stageNumber, trackSelection: trackSelection))
        .distinct();
  }

  Stream<int> zoneStarsStream(PuzzleZone zone) {
    return _controller.stream
        .map((s) => PuzzleProgressStore.zoneStars(s.stars, zone))
        .distinct();
  }

  void _emit(PuzzleLevelSnapshot next) {
    _snapshot = next;
    if (!_controller.isClosed) {
      _controller.add(next);
    }
  }

  Future<PuzzleLevelSnapshot> ensureLoaded({
    bool updateActiveToHighest = true,
  }) async {
    if (_snapshot.loaded) {
      if (updateActiveToHighest) {
        final highest = _snapshot.highestUnlocked;
        if (_snapshot.activeStageNumber != highest) {
          _emit(_snapshot.copyWith(activeStageNumber: highest));
        }
      }
      return _snapshot;
    }
    _loadFuture ??= reload(updateActiveToHighest: updateActiveToHighest);
    await _loadFuture;
    _loadFuture = null;
    return _snapshot;
  }

  Future<PuzzleLevelSnapshot> reload({
    bool updateActiveToHighest = true,
  }) async {
    final loadedStars = await PuzzleProgressStore.loadStars();
    final loadedXp = await PuzzleProgressStore.loadXpStats();
    final highest = PuzzleProgressStore.highestUnlockedStage(loadedStars);
    _emit(
      _snapshot.copyWith(
        stars: loadedStars,
        xpStats: loadedXp,
        activeStageNumber: updateActiveToHighest
            ? highest
            : _snapshot.activeStageNumber,
        loaded: true,
      ),
    );
    return _snapshot;
  }

  void setActiveStage(int stageNumber) {
    if (_snapshot.activeStageNumber == stageNumber) return;
    _emit(_snapshot.copyWith(activeStageNumber: stageNumber));
  }

  Future<Map<int, int>> saveStageStars(int stageNumber, int stars) async {
    final updated = await PuzzleProgressStore.saveStageStars(
      stageNumber,
      stars,
    );
    _emit(_snapshot.copyWith(stars: updated, loaded: true));
    return updated;
  }

  Future<PuzzleRewardSummary> addLocalXp({
    required PuzzleRewardSummary reward,
    required bool cleanSolve,
  }) async {
    final updatedXp = await PuzzleProgressStore.addLocalXp(
      xpDelta: reward.xpDelta,
      cleanSolve: cleanSolve,
    );
    final savedReward = PuzzleRewardSummary(
      xpDelta: reward.xpDelta,
      baseXp: reward.baseXp,
      streakBonus: reward.streakBonus,
      speedBonus: reward.speedBonus,
      speedTier: reward.speedTier,
      solveTimeMs: reward.solveTimeMs,
      streakCount: updatedXp.streak,
      totalXp: updatedXp.xp,
      level: updatedXp.level,
    );
    _emit(
      _snapshot.copyWith(
        xpStats: updatedXp,
        lastReward: savedReward,
        loaded: true,
      ),
    );
    return savedReward;
  }

  Future<void> resetLocalStreak() async {
    await PuzzleProgressStore.resetLocalStreak();
    if (_snapshot.xpStats.streak == 0) return;
    final current = _snapshot.xpStats;
    _emit(
      _snapshot.copyWith(
        xpStats: PuzzleXpStats(
          xp: current.xp,
          streak: 0,
          bestStreak: current.bestStreak,
          solvedCount: current.solvedCount,
        ),
      ),
    );
  }

  Future<void> resetProgress() async {
    await PuzzleProgressStore.reset();
    _emit(
      PuzzleLevelSnapshot(
        stars: const {},
        activeStageNumber: 1,
        xpStats: const PuzzleXpStats(),
        lastReward: null,
        loaded: true,
      ),
    );
  }
}
