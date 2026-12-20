import 'package:material_ui/material_ui.dart';

import '../../core/engine/chess_board.dart';
import '../../core/engine/models/board_square.dart';
import '../../core/engine/models/chess_move.dart';
import '../../core/engine/models/piece.dart';
import '../../core/theme/app_colors.dart';
import '../pvp/local/widgets/chess_board_widget.dart';
import 'puzzle_data.dart';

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
            constraints: const BoxConstraints(maxWidth: 520),
            child: PuzzleSolverPanel(
              stage: _currentStage,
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

/// Reusable interactive puzzle board & controls used on both full-screen phone
/// views and wide-screen split panels.
class PuzzleSolverPanel extends StatefulWidget {
  final PuzzleStage stage;
  final bool compact;
  final VoidCallback? onOpenMap;
  final ValueChanged<PuzzleStage>? onStageChanged;
  final ValueChanged<Map<int, int>>? onProgressUpdated;

  const PuzzleSolverPanel({
    super.key,
    required this.stage,
    this.compact = false,
    this.onOpenMap,
    this.onStageChanged,
    this.onProgressUpdated,
  });

  @override
  State<PuzzleSolverPanel> createState() => _PuzzleSolverPanelState();
}

class _PuzzleSolverPanelState extends State<PuzzleSolverPanel> {
  late PuzzleStage _stage;
  late ChessBoard _board;
  BoardSquare? _selectedSquare;
  List<ChessMove> _legalMoves = [];

  int _solutionStep = 0;
  int _mistakes = 0;
  bool _usedHint = false;
  bool _showHintBanner = false;
  bool _isSolved = false;
  bool _isAutoPlaying = false;
  bool _isReverting = false;
  bool _isEndlessShuffle = false;
  int _earnedStars = 0;
  int _streak = 0;
  String? _statusMessage;
  bool _statusIsError = false;
  int _boardEpoch = 0;

  @override
  void initState() {
    super.initState();
    _stage = widget.stage;
    _resetPuzzle();
  }

  @override
  void didUpdateWidget(covariant PuzzleSolverPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.stage.stageNumber != widget.stage.stageNumber ||
        oldWidget.stage.fen != widget.stage.fen) {
      _stage = widget.stage;
      _isEndlessShuffle = false;
      _resetPuzzle();
    }
  }

  void _resetPuzzle() {
    final board = ChessBoard();
    board.loadFen(_stage.fen);
    setState(() {
      _board = board;
      _selectedSquare = null;
      _legalMoves = [];
      _solutionStep = 0;
      _mistakes = 0;
      _usedHint = false;
      _showHintBanner = false;
      _isSolved = false;
      _isAutoPlaying = false;
      _isReverting = false;
      _earnedStars = 0;
      _statusMessage = null;
      _statusIsError = false;
      _boardEpoch++;
    });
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
    if (_isSolved || _isAutoPlaying || _isReverting) return;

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
      final epoch = _boardEpoch;
      final stepSnapshot = _solutionStep;
      setState(() {
        _mistakes++;
        _streak = 0;
        _isReverting = true;
        _statusMessage = 'Try again';
        _statusIsError = true;
      });
      Future.delayed(const Duration(milliseconds: 480), () {
        if (!mounted || epoch != _boardEpoch) return;
        setState(() {
          _board = _buildBoardAtStep(stepSnapshot);
          _isReverting = false;
        });
      });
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
    final penalty = _mistakes + (_usedHint ? 1 : 0);
    final stars = penalty == 0 ? 3 : (penalty == 1 ? 2 : 1);

    setState(() {
      _isSolved = true;
      _earnedStars = stars;
      _streak = _mistakes == 0 ? _streak + 1 : _streak;
      _showHintBanner = false;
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
  }

  void _useHint() {
    if (_isSolved || _isAutoPlaying || _isReverting) return;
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
    _resetPuzzle();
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
    _resetPuzzle();
  }

  @override
  Widget build(BuildContext context) {
    final zone = _stage.zone;
    final inCheck = _board.isInCheck(_board.currentTurn);
    final bool isWhiteTurn = _board.currentTurn == PieceColor.white;
    final double hPad = widget.compact ? 12 : 16;
    final double vPad = widget.compact ? 8 : 12;

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(hPad, vPad, hPad, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Goal & Stage Header
          Container(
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
                if (_streak > 0) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.warning.withAlpha(32),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: AppColors.warning.withAlpha(120),
                      ),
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
                  const SizedBox(width: 6),
                ],
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: isWhiteTurn
                        ? AppColors.ivory
                        : AppColors.backgroundDark,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: isWhiteTurn
                          ? AppColors.gold
                          : AppColors.ivoryMuted,
                      width: 1.2,
                    ),
                  ),
                  child: Text(
                    isWhiteTurn ? 'WHITE' : 'BLACK',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.7,
                      color: isWhiteTurn
                          ? AppColors.backgroundDark
                          : AppColors.ivory,
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 10),

          // Hint or Status Banner
          if (_showHintBanner)
            Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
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
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: AppColors.ivory,
                      ),
                    ),
                  ),
                ],
              ),
            )
          else if (_statusMessage != null && !_isSolved)
            Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(
                color: (_statusIsError ? AppColors.error : AppColors.success)
                    .withAlpha(28),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: (_statusIsError ? AppColors.error : AppColors.success)
                      .withAlpha(140),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    _statusIsError
                        ? Icons.error_outline_rounded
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
            ),

          // Board + Victory Overlay
          Stack(
            alignment: Alignment.center,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  decoration: BoxDecoration(
                    border: Border.all(
                      color: _isSolved
                          ? AppColors.gold
                          : zone.accentColor.withAlpha(110),
                      width: 2,
                    ),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: ChessBoardWidget(
                    board: _board,
                    selectedSquare: _selectedSquare,
                    legalMovesForSelected: _legalMoves,
                    isFlipped: _stage.isBlackToMove,
                    inCheck: inCheck,
                    onSquareTapped: _onSquareTapped,
                  ),
                ),
              ),
              if (_isSolved)
                Container(
                  margin: const EdgeInsets.all(20),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 18,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceDark.withAlpha(244),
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
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: AppColors.gold,
                          letterSpacing: 1.3,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: List.generate(3, (index) {
                          final filled = index < _earnedStars;
                          return Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: Icon(
                              filled
                                  ? Icons.star_rounded
                                  : Icons.star_outline_rounded,
                              size: index == 1 ? 38 : 30,
                              color: filled
                                  ? AppColors.goldLight
                                  : AppColors.ivoryMuted.withAlpha(90),
                            ),
                          );
                        }),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.ivory,
                              side: const BorderSide(
                                color: AppColors.ivoryMuted,
                              ),
                              visualDensity: VisualDensity.compact,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            onPressed: _resetPuzzle,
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
                            icon: const Icon(
                              Icons.arrow_forward_rounded,
                              size: 16,
                            ),
                            label: Text(
                              _isEndlessShuffle ? 'Next Endless' : 'Next Stage',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
            ],
          ),

          const SizedBox(height: 12),

          // Controls
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.warning,
                    side: BorderSide(color: AppColors.warning.withAlpha(140)),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    visualDensity: VisualDensity.compact,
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
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.ivory,
                    side: const BorderSide(color: AppColors.surfaceCard),
                    backgroundColor: AppColors.surfaceDark,
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    visualDensity: VisualDensity.compact,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  onPressed: _resetPuzzle,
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
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    visualDensity: VisualDensity.compact,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  onPressed: _playRandomEndless,
                  icon: const Icon(Icons.all_inclusive_rounded, size: 16),
                  label: const Text('Endless', style: TextStyle(fontSize: 12)),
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
          ),
        ],
      ),
    );
  }
}
