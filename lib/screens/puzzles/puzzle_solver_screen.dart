import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/engine/chess_board.dart';
import '../../core/engine/models/board_square.dart';
import '../../core/engine/models/chess_move.dart';
import '../../core/engine/models/piece.dart';
import '../../core/theme/app_colors.dart';
import '../pvp/local/widgets/chess_board_widget.dart';
import 'puzzle_data.dart';

class PuzzleRewardSummary {
  final int xpDelta;
  final int baseXp;
  final int streakBonus;
  final int speedBonus;
  final String speedTier;
  final int solveTimeMs;
  final int streakCount;
  final int totalXp;
  final int level;

  const PuzzleRewardSummary({
    required this.xpDelta,
    required this.baseXp,
    required this.streakBonus,
    required this.speedBonus,
    required this.speedTier,
    required this.solveTimeMs,
    required this.streakCount,
    this.totalXp = 0,
    this.level = 1,
  });

  factory PuzzleRewardSummary.compute({
    required int solveTimeMs,
    required int streakCount,
    required int mistakes,
    required bool usedHint,
  }) {
    final cleanSolve = mistakes == 0 && !usedHint;
    final inStreak = cleanSolve && streakCount >= 2;
    const baseXp = 1;
    final streakBonus = inStreak ? 1 : 0;

    int speedBonus = 0;
    String speedTier = 'normal';
    if (solveTimeMs >= 400 && solveTimeMs < 3000 && inStreak) {
      speedBonus = 10;
      speedTier = 'blitz_streak_3s';
    } else if (solveTimeMs >= 400 && solveTimeMs < 5000) {
      speedBonus = 5;
      speedTier = 'fast_5s';
    }

    return PuzzleRewardSummary(
      xpDelta: baseXp + streakBonus + speedBonus,
      baseXp: baseXp,
      streakBonus: streakBonus,
      speedBonus: speedBonus,
      speedTier: speedTier,
      solveTimeMs: solveTimeMs,
      streakCount: streakCount,
    );
  }
}

class PuzzleSolverScreen extends StatefulWidget {
  final PuzzleStage stage;

  const PuzzleSolverScreen({super.key, required this.stage});

  @override
  State<PuzzleSolverScreen> createState() => _PuzzleSolverScreenState();
}

class _PuzzleSolverScreenState extends State<PuzzleSolverScreen> {
  late PuzzleStage _currentStage;

  @override
  void initState() {
    super.initState();
    _currentStage = widget.stage;
  }

  @override
  Widget build(BuildContext context) {
    final zone = _currentStage.zone;

    return Scaffold(
      backgroundColor: AppColors.backgroundDark,
      appBar: AppBar(
        toolbarHeight: 48,
        backgroundColor: AppColors.surfaceDark,
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_ios_new,
            color: AppColors.gold,
            size: 18,
          ),
          onPressed: () => Navigator.pop(context, true),
        ),
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: zone.accentColor.withAlpha(38),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: zone.accentColor.withAlpha(140)),
              ),
              child: Text(
                'STAGE ${_currentStage.stageNumber}',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: zone.accentColor,
                  letterSpacing: 1.0,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                _currentStage.title,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: AppColors.ivory,
                ),
              ),
            ),
          ],
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: PuzzleSolverPanel(
              stage: _currentStage,
              fitViewport: true,
              onStageChanged: (nextStage) {
                setState(() => _currentStage = nextStage);
              },
              onOpenMap: () => Navigator.pop(context, true),
            ),
          ),
        ),
      ),
    );
  }
}

/// Reusable interactive puzzle board & controls (no bottom match logs bar).
/// When [fitViewport] is true, the board scales strictly to fit the available
/// space so all 8 ranks and the bottom Retry/Hint/Endless bar stay visible.
class PuzzleSolverPanel extends StatefulWidget {
  final PuzzleStage stage;
  final bool compact;
  final bool fitViewport;
  final VoidCallback? onOpenMap;
  final ValueChanged<PuzzleStage>? onStageChanged;
  final ValueChanged<Map<int, int>>? onProgressUpdated;
  final ValueChanged<PuzzleRewardSummary>? onRewardEarned;

  const PuzzleSolverPanel({
    super.key,
    required this.stage,
    this.compact = false,
    this.fitViewport = true,
    this.onOpenMap,
    this.onStageChanged,
    this.onProgressUpdated,
    this.onRewardEarned,
  });

  @override
  State<PuzzleSolverPanel> createState() => _PuzzleSolverPanelState();
}

class _PuzzleSolverPanelState extends State<PuzzleSolverPanel> {
  final Stopwatch _stopwatch = Stopwatch();
  Timer? _uiTimer;

  late PuzzleStage _stage;
  late ChessBoard _board;
  BoardSquare? _selectedSquare;
  List<ChessMove> _legalMoves = [];
  BoardSquare? _wrongFromSquare;
  BoardSquare? _wrongToSquare;
  bool _hasWrongMove = false;

  int _solutionStep = 0;
  int _mistakes = 0;
  int _stageMistakes = 0;
  bool _usedHint = false;
  bool _showHintBanner = false;
  bool _isSolved = false;
  bool _isAutoPlaying = false;
  bool _isEndlessShuffle = false;
  int _earnedStars = 0;
  int _streak = 0;
  int _elapsedMs = 0;
  PuzzleRewardSummary? _lastReward;
  String? _statusMessage;
  bool _statusIsError = false;
  int _boardEpoch = 0;

  @override
  void initState() {
    super.initState();
    _stage = widget.stage;
    _resetPuzzle(resetStageMistakes: true);
    _loadLocalStreak();
  }

  Future<void> _loadLocalStreak() async {
    final xpStats = await PuzzleProgressStore.loadXpStats();
    if (!mounted) return;
    setState(() {
      _streak = xpStats.streak;
    });
  }

  @override
  void dispose() {
    _uiTimer?.cancel();
    _stopwatch.stop();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant PuzzleSolverPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.stage.stageNumber != widget.stage.stageNumber ||
        oldWidget.stage.fen != widget.stage.fen) {
      _stage = widget.stage;
      _isEndlessShuffle = false;
      _resetPuzzle(resetStageMistakes: true);
    }
  }

  void _startSolveTimer() {
    _uiTimer?.cancel();
    _stopwatch
      ..reset()
      ..start();
    _elapsedMs = 0;
    _uiTimer = Timer.periodic(const Duration(milliseconds: 100), (_) {
      if (!mounted || _isSolved) {
        _uiTimer?.cancel();
        return;
      }
      setState(() {
        _elapsedMs = _stopwatch.elapsedMilliseconds;
      });
    });
  }

  void _stopSolveTimer() {
    _stopwatch.stop();
    _uiTimer?.cancel();
    _elapsedMs = _stopwatch.elapsedMilliseconds;
  }

  void _resetPuzzle({bool resetStageMistakes = false}) {
    final board = ChessBoard();
    board.loadFen(_stage.fen);
    if (resetStageMistakes) {
      _stageMistakes = 0;
    }
    setState(() {
      _board = board;
      _selectedSquare = null;
      _legalMoves = [];
      _wrongFromSquare = null;
      _wrongToSquare = null;
      _hasWrongMove = false;
      _solutionStep = 0;
      _mistakes = resetStageMistakes ? 0 : _mistakes;
      _usedHint = resetStageMistakes ? false : _usedHint;
      _showHintBanner = false;
      _isSolved = false;
      _isAutoPlaying = false;
      _earnedStars = 0;
      _lastReward = null;
      _statusMessage = null;
      _statusIsError = false;
      _boardEpoch++;
    });
    _startSolveTimer();
  }

  void _retryCurrentPosition() {
    final board = _buildBoardAtStep(_solutionStep);
    setState(() {
      _board = board;
      _selectedSquare = null;
      _legalMoves = [];
      _wrongFromSquare = null;
      _wrongToSquare = null;
      _hasWrongMove = false;
      _showHintBanner = false;
      _statusMessage = null;
      _statusIsError = false;
      _boardEpoch++;
    });
    if (_isSolved) {
      _resetPuzzle(resetStageMistakes: true);
    } else if (!_stopwatch.isRunning) {
      _stopwatch.start();
    }
  }

  ChessBoard _buildBoardAtStep(int step) {
    final board = ChessBoard();
    board.loadFen(_stage.fen);
    for (int i = 0; i < step && i < _stage.solutionUci.length; i++) {
      board.makeMoveFromUci(_stage.solutionUci[i]);
    }
    return board;
  }

  void _onSquareTapped(BoardSquare square) {
    if (_isSolved || _isAutoPlaying || _hasWrongMove) return;

    final tappedPiece = _board.getPiece(square);

    if (_selectedSquare == null) {
      if (tappedPiece != null && tappedPiece.color == _board.currentTurn) {
        setState(() {
          _selectedSquare = square;
          _legalMoves = _board.getLegalMoves(square);
        });
      }
      return;
    }

    if (_selectedSquare == square) {
      setState(() {
        _selectedSquare = null;
        _legalMoves = [];
      });
      return;
    }

    final match = _legalMoves.where((m) => m.to == square).toList();
    if (match.isEmpty) {
      if (tappedPiece != null && tappedPiece.color == _board.currentTurn) {
        setState(() {
          _selectedSquare = square;
          _legalMoves = _board.getLegalMoves(square);
        });
      } else {
        setState(() {
          _selectedSquare = null;
          _legalMoves = [];
        });
      }
      return;
    }

    _attemptMove(match.first);
  }

  void _attemptMove(ChessMove move) {
    final expectedUci = _stage.solutionUci[_solutionStep].toLowerCase();
    final playedUci = '${move.from.algebraic}${move.to.algebraic}'
        .toLowerCase();
    final expectedPrefix = expectedUci.substring(0, 4);

    _board.makeMove(move);
    setState(() {
      _selectedSquare = null;
      _legalMoves = [];
    });

    if (playedUci != expectedPrefix) {
      // Keep the wrong move visible on the board and mark it in red until Retry.
      setState(() {
        _mistakes++;
        _stageMistakes++;
        _streak = 0;
        _wrongFromSquare = move.from;
        _wrongToSquare = move.to;
        _hasWrongMove = true;
        _showHintBanner = false;
        _statusMessage = 'Wrong move — tap Retry to try again';
        _statusIsError = true;
      });
      unawaited(PuzzleProgressStore.resetLocalStreak());
      return;
    }

    final nextStep = _solutionStep + 1;
    if (nextStep >= _stage.solutionUci.length) {
      _completePuzzle();
      return;
    }

    // Multi-move puzzle: auto-play opponent reply
    final epoch = _boardEpoch;
    final replyUci = _stage.solutionUci[nextStep];
    setState(() {
      _solutionStep = nextStep;
      _isAutoPlaying = true;
      _showHintBanner = false;
      _statusMessage = 'Good move';
      _statusIsError = false;
    });

    Future.delayed(const Duration(milliseconds: 450), () {
      if (!mounted || epoch != _boardEpoch) return;
      _board.makeMoveFromUci(replyUci);
      setState(() {
        _solutionStep = nextStep + 1;
        _isAutoPlaying = false;
        _statusMessage = 'Finish the line';
        _statusIsError = false;
      });
    });
  }

  Future<void> _completePuzzle() async {
    _stopSolveTimer();
    final solveTimeMs = _elapsedMs;
    final totalMistakes = _stageMistakes;
    final cleanSolve = totalMistakes == 0 && !_usedHint;
    final penalty = totalMistakes + (_usedHint ? 1 : 0);
    final stars = penalty == 0 ? 3 : (penalty == 1 ? 2 : 1);
    final nextStreak = cleanSolve ? _streak + 1 : 0;

    final reward = PuzzleRewardSummary.compute(
      solveTimeMs: solveTimeMs,
      streakCount: nextStreak,
      mistakes: totalMistakes,
      usedHint: _usedHint,
    );

    setState(() {
      _isSolved = true;
      _earnedStars = stars;
      _streak = nextStreak;
      _lastReward = reward;
      _showHintBanner = false;
      _wrongFromSquare = null;
      _wrongToSquare = null;
      _hasWrongMove = false;
      _statusMessage = 'Cleared';
      _statusIsError = false;
    });

    if (!_isEndlessShuffle) {
      final updated = await PuzzleProgressStore.saveStageStars(
        _stage.stageNumber,
        stars,
      );
      if (!mounted) return;
      widget.onProgressUpdated?.call(updated);
    }

    // Persist XP & streak locally via SharedPreferences (no cloud/Firebase storage).
    final updatedXp = await PuzzleProgressStore.addLocalXp(
      xpDelta: reward.xpDelta,
      cleanSolve: cleanSolve,
    );
    if (!mounted) return;
    final savedReward = PuzzleRewardSummary(
      xpDelta: reward.xpDelta,
      baseXp: reward.baseXp,
      streakBonus: reward.streakBonus,
      speedBonus: reward.speedBonus,
      speedTier: reward.speedTier,
      solveTimeMs: solveTimeMs,
      streakCount: updatedXp.streak,
      totalXp: updatedXp.xp,
      level: updatedXp.level,
    );
    setState(() {
      _lastReward = savedReward;
      _streak = updatedXp.streak;
    });
    widget.onRewardEarned?.call(savedReward);
  }

  void _useHint() {
    if (_isSolved || _isAutoPlaying) return;
    if (_hasWrongMove) {
      _retryCurrentPosition();
    }
    final fromSq = _stage.sourceSquareAt(_solutionStep);
    setState(() {
      _usedHint = true;
      _showHintBanner = true;
      _statusMessage = null;
      if (fromSq != null) {
        _selectedSquare = fromSq;
        _legalMoves = _board.getLegalMoves(fromSq);
      }
    });
  }

  void _goToNextStage() {
    if (_isEndlessShuffle) {
      _playRandomEndless();
      return;
    }
    final nextStage = getPuzzleStage(_stage.stageNumber + 1);
    setState(() {
      _stage = nextStage;
      _isEndlessShuffle = false;
    });
    _resetPuzzle(resetStageMistakes: true);
    widget.onStageChanged?.call(nextStage);
  }

  void _playRandomEndless() {
    final seed = DateTime.now().microsecondsSinceEpoch;
    final endlessStage = generateEndlessPuzzle(
      _stage.stageNumber > puzzleStages.length
          ? _stage.stageNumber
          : puzzleStages.length + 1,
      seedOverride: seed,
    );
    setState(() {
      _stage = endlessStage;
      _isEndlessShuffle = true;
    });
    _resetPuzzle(resetStageMistakes: true);
  }

  Widget _buildHeader(PuzzleZone zone, bool isWhiteTurn) {
    final secs = _elapsedMs / 1000.0;
    final Color timerColor;
    if (_elapsedMs < 3000 && _streak >= 1 && _stageMistakes == 0) {
      timerColor = AppColors.goldLight;
    } else if (_elapsedMs < 5000) {
      timerColor = AppColors.success;
    } else {
      timerColor = AppColors.ivoryMuted;
    }

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: widget.compact ? 11 : 14,
        vertical: widget.compact ? 8 : 10,
      ),
      decoration: BoxDecoration(
        color: AppColors.surfaceDark,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: zone.accentColor.withAlpha(90)),
      ),
      child: Row(
        children: [
          Container(
            width: widget.compact ? 30 : 34,
            height: widget.compact ? 30 : 34,
            decoration: BoxDecoration(
              color: zone.accentColor.withAlpha(32),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(
              _isEndlessShuffle
                  ? Icons.all_inclusive_rounded
                  : Icons.flag_rounded,
              color: zone.accentColor,
              size: widget.compact ? 16 : 18,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _isEndlessShuffle
                      ? 'Endless • ${_stage.title}'
                      : 'Stage ${_stage.stageNumber} • ${_stage.title}',
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: widget.compact ? 12.5 : 14,
                    fontWeight: FontWeight.bold,
                    color: AppColors.ivory,
                  ),
                ),
                Text(
                  _stage.goal,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: zone.accentColor,
                  ),
                ),
              ],
            ),
          ),
          // Live solve timer for <3s / <5s Elo speed bonuses
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
            decoration: BoxDecoration(
              color: AppColors.backgroundDark,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: timerColor.withAlpha(110)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.timer_outlined, size: 12, color: timerColor),
                const SizedBox(width: 3),
                Text(
                  '${secs.toStringAsFixed(1)}s',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.bold,
                    color: timerColor,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
          if (_streak > 0) ...[
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.warning.withAlpha(32),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.warning.withAlpha(120)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.local_fire_department_rounded,
                    size: 12,
                    color: AppColors.warning,
                  ),
                  const SizedBox(width: 2),
                  Text(
                    '$_streak',
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      color: AppColors.warning,
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(width: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
            decoration: BoxDecoration(
              color: isWhiteTurn ? AppColors.ivory : AppColors.backgroundDark,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isWhiteTurn ? AppColors.gold : AppColors.ivoryMuted,
                width: 1.2,
              ),
            ),
            child: Text(
              isWhiteTurn ? 'WHITE' : 'BLACK',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.bold,
                letterSpacing: 0.7,
                color: isWhiteTurn ? AppColors.backgroundDark : AppColors.ivory,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusBanner() {
    if (_showHintBanner) {
      return Container(
        margin: const EdgeInsets.only(top: 8),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: AppColors.warning.withAlpha(28),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppColors.warning.withAlpha(140)),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.lightbulb_rounded,
              color: AppColors.warning,
              size: 16,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                _stage.hintText,
                style: const TextStyle(fontSize: 11.5, color: AppColors.ivory),
              ),
            ),
          ],
        ),
      );
    }

    if (_statusMessage != null && !_isSolved) {
      return Container(
        margin: const EdgeInsets.only(top: 8),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: (_statusIsError ? AppColors.error : AppColors.success)
              .withAlpha(32),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: (_statusIsError ? AppColors.error : AppColors.success)
                .withAlpha(155),
          ),
        ),
        child: Row(
          children: [
            Icon(
              _statusIsError
                  ? Icons.cancel_rounded
                  : Icons.check_circle_outline_rounded,
              color: _statusIsError ? AppColors.error : AppColors.success,
              size: 16,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                _statusMessage!,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.ivory,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return const SizedBox.shrink();
  }

  Widget _buildRewardChip(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withAlpha(30),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withAlpha(130)),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.bold,
          color: color,
        ),
      ),
    );
  }

  Widget _buildBoardWithOverlay(PuzzleZone zone, bool inCheck) {
    final reward = _lastReward;
    return Stack(
      alignment: Alignment.center,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: Container(
            decoration: BoxDecoration(
              border: Border.all(
                color: _hasWrongMove
                    ? AppColors.error
                    : (_isSolved
                          ? AppColors.gold
                          : zone.accentColor.withAlpha(110)),
                width: _hasWrongMove ? 2.4 : 2,
              ),
              borderRadius: BorderRadius.circular(10),
            ),
            child: ChessBoardWidget(
              board: _board,
              selectedSquare: _selectedSquare,
              legalMovesForSelected: _legalMoves,
              isFlipped: _stage.isBlackToMove,
              inCheck: inCheck,
              wrongFromSquare: _wrongFromSquare,
              wrongToSquare: _wrongToSquare,
              onSquareTapped: _onSquareTapped,
            ),
          ),
        ),
        if (_isSolved)
          Container(
            margin: const EdgeInsets.all(16),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            decoration: BoxDecoration(
              color: AppColors.surfaceDark.withAlpha(246),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.gold, width: 1.8),
              boxShadow: const [
                BoxShadow(
                  color: Colors.black87,
                  blurRadius: 22,
                  spreadRadius: 2,
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _isEndlessShuffle
                      ? 'SOLVED'
                      : 'STAGE ${_stage.stageNumber} CLEARED',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: AppColors.gold,
                    letterSpacing: 1.2,
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: List.generate(3, (index) {
                    final filled = index < _earnedStars;
                    return Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      child: Icon(
                        filled
                            ? Icons.star_rounded
                            : Icons.star_outline_rounded,
                        size: index == 1 ? 34 : 26,
                        color: filled
                            ? AppColors.goldLight
                            : AppColors.ivoryMuted.withAlpha(90),
                      ),
                    );
                  }),
                ),
                if (reward != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    '+${reward.xpDelta} XP',
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                      color: AppColors.success,
                      letterSpacing: 0.8,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      _buildRewardChip(
                        '+${reward.baseXp} Solve',
                        AppColors.ivory,
                      ),
                      if (reward.streakBonus > 0)
                        _buildRewardChip(
                          '+${reward.streakBonus} Streak',
                          AppColors.warning,
                        ),
                      if (reward.speedTier == 'blitz_streak_3s')
                        _buildRewardChip(
                          '+${reward.speedBonus} <3s Streak',
                          AppColors.goldLight,
                        )
                      else if (reward.speedTier == 'fast_5s')
                        _buildRewardChip(
                          '+${reward.speedBonus} <5s Speed',
                          AppColors.success,
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${(reward.solveTimeMs / 1000.0).toStringAsFixed(1)}s'
                    '${reward.totalXp > 0 ? ' • Lv.${reward.level} (${reward.totalXp} XP)' : ' • Saved locally'}',
                    style: const TextStyle(
                      fontSize: 10.5,
                      color: AppColors.ivoryMuted,
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.ivory,
                        side: const BorderSide(color: AppColors.ivoryMuted),
                        visualDensity: VisualDensity.compact,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      onPressed: () => _resetPuzzle(resetStageMistakes: true),
                      icon: const Icon(Icons.replay_rounded, size: 15),
                      label: const Text('Retry'),
                    ),
                    const SizedBox(width: 10),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.gold,
                        foregroundColor: AppColors.backgroundDark,
                        visualDensity: VisualDensity.compact,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      onPressed: _goToNextStage,
                      icon: const Icon(Icons.arrow_forward_rounded, size: 16),
                      label: Text(
                        _isEndlessShuffle ? 'Next Endless' : 'Next Stage',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildBottomControls() {
    return Row(
      children: [
        Expanded(
          child: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.warning,
              side: BorderSide(color: AppColors.warning.withAlpha(140)),
              padding: const EdgeInsets.symmetric(vertical: 11),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            onPressed: _isSolved ? null : _useHint,
            icon: const Icon(Icons.lightbulb_outline_rounded, size: 16),
            label: const Text('Hint', style: TextStyle(fontSize: 12)),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          flex: _hasWrongMove ? 2 : 1,
          child: _hasWrongMove
              ? ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.error,
                    foregroundColor: AppColors.ivory,
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  onPressed: _retryCurrentPosition,
                  icon: const Icon(Icons.replay_rounded, size: 17),
                  label: const Text(
                    'Retry',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                )
              : OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.ivory,
                    side: const BorderSide(color: AppColors.surfaceCard),
                    backgroundColor: AppColors.surfaceDark,
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  onPressed: _retryCurrentPosition,
                  icon: const Icon(Icons.replay_rounded, size: 16),
                  label: const Text('Retry', style: TextStyle(fontSize: 12)),
                ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.gold,
              side: BorderSide(color: AppColors.gold.withAlpha(140)),
              padding: const EdgeInsets.symmetric(vertical: 11),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            onPressed: _isSolved ? _goToNextStage : _playRandomEndless,
            icon: Icon(
              _isSolved
                  ? Icons.arrow_forward_rounded
                  : Icons.all_inclusive_rounded,
              size: 16,
            ),
            label: Text(
              _isSolved ? 'Next' : 'Endless',
              style: const TextStyle(fontSize: 12),
            ),
          ),
        ),
        if (widget.onOpenMap != null) ...[
          const SizedBox(width: 8),
          IconButton(
            tooltip: 'Stage Map',
            style: IconButton.styleFrom(
              foregroundColor: AppColors.ivory,
              backgroundColor: AppColors.surfaceDark,
              side: const BorderSide(color: AppColors.surfaceCard),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            onPressed: widget.onOpenMap,
            icon: const Icon(Icons.map_outlined, size: 18),
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final zone = _stage.zone;
    final inCheck = _board.isInCheck(_board.currentTurn);
    final bool isWhiteTurn = _board.currentTurn == PieceColor.white;
    final double hPad = widget.compact ? 14 : 16;
    final double vPad = widget.compact ? 10 : 12;

    if (widget.fitViewport) {
      return Padding(
        padding: EdgeInsets.fromLTRB(hPad, vPad, hPad, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildHeader(zone, isWhiteTurn),
            _buildStatusBanner(),
            const SizedBox(height: 10),
            Expanded(
              child: Center(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final side = constraints.maxWidth < constraints.maxHeight
                        ? constraints.maxWidth
                        : constraints.maxHeight;
                    return SizedBox(
                      width: side,
                      height: side,
                      child: _buildBoardWithOverlay(zone, inCheck),
                    );
                  },
                ),
              ),
            ),
            const SizedBox(height: 12),
            _buildBottomControls(),
          ],
        ),
      );
    }

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(hPad, vPad, hPad, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildHeader(zone, isWhiteTurn),
          _buildStatusBanner(),
          const SizedBox(height: 10),
          _buildBoardWithOverlay(zone, inCheck),
          const SizedBox(height: 12),
          _buildBottomControls(),
        ],
      ),
    );
  }
}
