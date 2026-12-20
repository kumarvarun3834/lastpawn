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
  int _earnedStars = 0;
  String? _statusMessage;
  bool _statusIsError = false;
  int _boardEpoch = 0;

  @override
  void initState() {
    super.initState();
    _stage = widget.stage;
    _resetPuzzle();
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

    final move = match.first;
    _attemptMove(move);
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
        _isReverting = true;
        _statusMessage = 'Not the best move — try again!';
        _statusIsError = true;
      });
      Future.delayed(const Duration(milliseconds: 520), () {
        if (!mounted || epoch != _boardEpoch) return;
        setState(() {
          _board = _buildBoardAtStep(stepSnapshot);
          _isReverting = false;
        });
      });
      return;
    }

    // Correct move played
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
      _statusMessage = 'Great move! Opponent replies...';
      _statusIsError = false;
    });

    Future.delayed(const Duration(milliseconds: 480), () {
      if (!mounted || epoch != _boardEpoch) return;
      _board.makeMoveFromUci(replyUci);
      setState(() {
        _solutionStep = nextStep + 1;
        _isAutoPlaying = false;
        _statusMessage = 'Finish the combination!';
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
      _showHintBanner = false;
      _statusMessage = 'Stage Cleared!';
      _statusIsError = false;
    });

    await PuzzleProgressStore.saveStageStars(_stage.stageNumber, stars);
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
    final nextNumber = _stage.stageNumber + 1;
    if (nextNumber > puzzleStages.length) {
      Navigator.pop(context, true);
      return;
    }
    setState(() {
      _stage = getPuzzleStage(nextNumber);
    });
    _resetPuzzle();
  }

  @override
  Widget build(BuildContext context) {
    final zone = _stage.zone;
    final inCheck = _board.isInCheck(_board.currentTurn);
    final bool isWhiteTurn = _board.currentTurn == PieceColor.white;
    final bool hasNextStage = _stage.stageNumber < puzzleStages.length;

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
                'STAGE ${_stage.stageNumber}',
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
                _stage.title,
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
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.surfaceCard,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.close_rounded,
                      size: 13,
                      color: _mistakes == 0
                          ? AppColors.ivoryMuted
                          : AppColors.error,
                    ),
                    const SizedBox(width: 3),
                    Text(
                      '$_mistakes',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: _mistakes == 0
                            ? AppColors.ivoryMuted
                            : AppColors.error,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Goal & Turn row
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceDark,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: zone.accentColor.withAlpha(90)),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: zone.accentColor.withAlpha(32),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(
                            Icons.flag_rounded,
                            color: zone.accentColor,
                            size: 18,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _stage.goal,
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.ivory,
                                ),
                              ),
                              Text(
                                zone.title,
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                  color: zone.accentColor,
                                  letterSpacing: 1.0,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: isWhiteTurn
                                ? AppColors.ivory
                                : AppColors.backgroundDark,
                            borderRadius: BorderRadius.circular(20),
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
                              letterSpacing: 0.8,
                              color: isWhiteTurn
                                  ? AppColors.backgroundDark
                                  : AppColors.ivory,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 12),

                  // Feedback / Hint Banner
                  if (_showHintBanner)
                    Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.warning.withAlpha(28),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: AppColors.warning.withAlpha(140),
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.lightbulb_rounded,
                            color: AppColors.warning,
                            size: 18,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _stage.hintText,
                              style: const TextStyle(
                                fontSize: 12,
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
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        color:
                            (_statusIsError
                                    ? AppColors.error
                                    : AppColors.success)
                                .withAlpha(28),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color:
                              (_statusIsError
                                      ? AppColors.error
                                      : AppColors.success)
                                  .withAlpha(140),
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            _statusIsError
                                ? Icons.error_outline_rounded
                                : Icons.check_circle_outline_rounded,
                            color: _statusIsError
                                ? AppColors.error
                                : AppColors.success,
                            size: 18,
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

                  // Board with Victory Overlay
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
                          margin: const EdgeInsets.all(24),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 22,
                            vertical: 20,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceDark.withAlpha(242),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: AppColors.gold, width: 2),
                            boxShadow: const [
                              BoxShadow(
                                color: Colors.black87,
                                blurRadius: 24,
                                spreadRadius: 4,
                              ),
                            ],
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Text(
                                'STAGE CLEARED!',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.gold,
                                  letterSpacing: 1.4,
                                ),
                              ),
                              const SizedBox(height: 10),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: List.generate(3, (index) {
                                  final filled = index < _earnedStars;
                                  return Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 4,
                                    ),
                                    child: Icon(
                                      filled
                                          ? Icons.star_rounded
                                          : Icons.star_outline_rounded,
                                      size: index == 1 ? 42 : 34,
                                      color: filled
                                          ? AppColors.goldLight
                                          : AppColors.ivoryMuted.withAlpha(90),
                                    ),
                                  );
                                }),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                _earnedStars == 3
                                    ? 'Flawless tactic! 3 Stars'
                                    : (_earnedStars == 2
                                          ? 'Nice solve! 2 Stars'
                                          : 'Cleared! Replay for 3 Stars'),
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.ivoryMuted,
                                ),
                              ),
                              const SizedBox(height: 16),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  OutlinedButton.icon(
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: AppColors.ivory,
                                      side: const BorderSide(
                                        color: AppColors.ivoryMuted,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                    ),
                                    onPressed: _resetPuzzle,
                                    icon: const Icon(
                                      Icons.replay_rounded,
                                      size: 16,
                                    ),
                                    label: const Text('Retry'),
                                  ),
                                  const SizedBox(width: 10),
                                  ElevatedButton.icon(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: AppColors.gold,
                                      foregroundColor: AppColors.backgroundDark,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                    ),
                                    onPressed: _goToNextStage,
                                    icon: Icon(
                                      hasNextStage
                                          ? Icons.arrow_forward_rounded
                                          : Icons.map_rounded,
                                      size: 16,
                                    ),
                                    label: Text(
                                      hasNextStage
                                          ? 'Next Stage'
                                          : 'Back to Map',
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

                  const SizedBox(height: 14),

                  // Bottom Controls
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.warning,
                            side: BorderSide(
                              color: AppColors.warning.withAlpha(140),
                            ),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          onPressed: _isSolved ? null : _useHint,
                          icon: const Icon(
                            Icons.lightbulb_outline_rounded,
                            size: 18,
                          ),
                          label: Text(_usedHint ? 'Show Hint' : 'Hint'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.ivory,
                            side: const BorderSide(
                              color: AppColors.surfaceCard,
                            ),
                            backgroundColor: AppColors.surfaceDark,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          onPressed: _resetPuzzle,
                          icon: const Icon(Icons.replay_rounded, size: 18),
                          label: const Text('Retry'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.gold,
                            side: BorderSide(
                              color: AppColors.gold.withAlpha(140),
                            ),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          onPressed: () => Navigator.pop(context, true),
                          icon: const Icon(Icons.map_outlined, size: 18),
                          label: const Text('Map'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Center(
                    child: Text(
                      '3★ No mistakes & no hints • 2★ 1 mistake or hint • 1★ Solved',
                      style: TextStyle(
                        fontSize: 10,
                        color: AppColors.ivoryMuted.withAlpha(170),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
