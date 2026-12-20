import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../../core/engine/chess_board.dart';
import '../../../../core/engine/models/board_square.dart';
import '../../../../core/engine/models/chess_move.dart';
import '../../../../core/engine/models/game_status.dart';
import '../../../../core/engine/models/piece.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/game_view_template_widget.dart';
import 'widgets/pawn_promotion_dialog.dart';

class LocalPvPScreen extends StatefulWidget {
  final int initialTimeSeconds;
  final bool autoFlipBoard;

  const LocalPvPScreen({
    super.key,
    this.initialTimeSeconds = 600,
    this.autoFlipBoard = false,
  });

  @override
  State<LocalPvPScreen> createState() => _LocalPvPScreenState();
}

class _LocalPvPScreenState extends State<LocalPvPScreen> {
  late ChessBoard board;
  BoardSquare? selectedSquare;
  List<ChessMove> legalMovesForSelected = [];
  late bool autoFlipBoard;
  bool isFlipped = false;

  late int whiteTimeSeconds;
  late int blackTimeSeconds;
  Timer? gameTimer;
  bool isGameActive = false;
  GameStatus gameStatus = GameStatus.active;

  ChessMove? preMove;
  BoardSquare? preMoveSelectedSquare;
  List<ChessMove> preMoveLegalMoves = [];
  int _viewingMoveIndex = -1;
  bool _hideGameOverOverlay = false;

  @override
  void initState() {
    super.initState();
    board = ChessBoard();
    autoFlipBoard = widget.autoFlipBoard;
    whiteTimeSeconds = widget.initialTimeSeconds;
    blackTimeSeconds = widget.initialTimeSeconds;
    _startTimer();
  }

  @override
  void dispose() {
    gameTimer?.cancel();
    super.dispose();
  }

  void _startTimer() {
    gameTimer?.cancel();
    isGameActive = true;
    if (widget.initialTimeSeconds <= 0) return; // Untimed / No Limit mode

    gameTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!isGameActive || gameStatus != GameStatus.active) return;
      setState(() {
        if (board.currentTurn == PieceColor.white) {
          if (whiteTimeSeconds > 0) {
            whiteTimeSeconds--;
          } else {
            gameStatus = GameStatus.timeout;
            isGameActive = false;
            _showGameOverDialog('Time Out! Black Wins 🎉');
          }
        } else {
          if (blackTimeSeconds > 0) {
            blackTimeSeconds--;
          } else {
            gameStatus = GameStatus.timeout;
            isGameActive = false;
            _showGameOverDialog('Time Out! White Wins 🎉');
          }
        }
      });
    });
  }

  void _resetGame() {
    setState(() {
      board.reset();
      selectedSquare = null;
      legalMovesForSelected = [];
      preMove = null;
      preMoveSelectedSquare = null;
      preMoveLegalMoves = [];
      whiteTimeSeconds = widget.initialTimeSeconds;
      blackTimeSeconds = widget.initialTimeSeconds;
      isFlipped = false;
      gameStatus = GameStatus.active;
      isGameActive = true;
      _viewingMoveIndex = -1;
      _hideGameOverOverlay = false;
    });
    _startTimer();
  }

  void _onStepBack() {
    if (board.moveHistory.isEmpty) return;
    setState(() {
      if (_viewingMoveIndex == -1) {
        _viewingMoveIndex = board.moveHistory.length - 2;
      } else if (_viewingMoveIndex > 0) {
        _viewingMoveIndex--;
      }
      selectedSquare = null;
      legalMovesForSelected = [];
    });
  }

  void _onStepForward() {
    if (_viewingMoveIndex == -1) return;
    setState(() {
      if (_viewingMoveIndex < board.moveHistory.length - 1) {
        _viewingMoveIndex++;
      } else {
        _viewingMoveIndex = -1;
      }
      selectedSquare = null;
      legalMovesForSelected = [];
    });
  }

  void _onJumpToLive() {
    setState(() {
      _viewingMoveIndex = -1;
      selectedSquare = null;
      legalMovesForSelected = [];
    });
  }

  void _onSelectMoveIndex(int index) {
    setState(() {
      if (index >= board.moveHistory.length - 1) {
        _viewingMoveIndex = -1;
      } else {
        _viewingMoveIndex = index;
      }
      selectedSquare = null;
      legalMovesForSelected = [];
    });
  }

  void _onSquareTapped(BoardSquare square) async {
    if (gameStatus != GameStatus.active) return;

    final pieceAtSquare = board.getPiece(square);

    // 1. Regular turn move selection
    if (board.currentTurn == (pieceAtSquare?.color ?? board.currentTurn) ||
        selectedSquare != null) {
      if (pieceAtSquare != null && pieceAtSquare.color == board.currentTurn) {
        setState(() {
          selectedSquare = square;
          legalMovesForSelected = board.getLegalMoves(square);
          preMove = null;
          preMoveSelectedSquare = null;
          preMoveLegalMoves = [];
        });
        return;
      }

      if (selectedSquare != null) {
        final matchingMoves = legalMovesForSelected
            .where((m) => m.to == square)
            .toList();

        if (matchingMoves.isNotEmpty) {
          ChessMove move = matchingMoves.first;

          if (matchingMoves.length > 1 || move.promotion != null) {
            final PieceColor currentColor = board.currentTurn;
            final selectedType = await PawnPromotionDialog.show(
              context,
              currentColor,
            );
            if (selectedType == null) return;

            move = matchingMoves.firstWhere(
              (m) => m.promotion == selectedType,
              orElse: () => matchingMoves.first,
            );
          }

          setState(() {
            board.makeMove(move);
            selectedSquare = null;
            legalMovesForSelected = [];

            // Check and execute pre-move if scheduled
            _checkAndExecutePreMove();

            if (autoFlipBoard) {
              isFlipped = board.currentTurn == PieceColor.black;
            }

            final status = board.getGameStatus();
            if (status != GameStatus.active) {
              gameStatus = status;
              isGameActive = false;
              if (status == GameStatus.checkmate) {
                final winner = board.currentTurn == PieceColor.white
                    ? 'Black'
                    : 'White';
                _showGameOverDialog('Checkmate! $winner Wins 🏆');
              } else if (status == GameStatus.stalemate) {
                _showGameOverDialog('Stalemate! Game Draw 🤝');
              }
            }
          });
          return;
        }
      }
    }

    // 2. Pre-move scheduling (when it's opponent's turn)
    if (pieceAtSquare != null && pieceAtSquare.color != board.currentTurn) {
      setState(() {
        preMoveSelectedSquare = square;
        preMoveLegalMoves = board.getPseudoLegalMoves(square);
        selectedSquare = null;
        legalMovesForSelected = [];
      });
      return;
    }

    if (preMoveSelectedSquare != null) {
      final matchingPreMoves = preMoveLegalMoves
          .where((m) => m.to == square)
          .toList();

      if (matchingPreMoves.isNotEmpty) {
        setState(() {
          preMove = matchingPreMoves.first;
          preMoveSelectedSquare = null;
          preMoveLegalMoves = [];
        });
        debugPrint(
          '[PreMove] Pre-move scheduled successfully: ${preMove?.san}',
        );
        return;
      }
    }
  }

  void _checkAndExecutePreMove() {
    if (preMove == null) return;
    final legalMoves = board.getLegalMoves(preMove!.from);
    final validMove = legalMoves.any(
      (m) => m.from == preMove!.from && m.to == preMove!.to,
    );

    if (validMove) {
      final actualMove = legalMoves.firstWhere(
        (m) => m.from == preMove!.from && m.to == preMove!.to,
        orElse: () => preMove!,
      );
      board.makeMove(actualMove);
      debugPrint('[PreMove] Executed scheduled pre-move successfully');
    } else {
      debugPrint('[PreMove] Scheduled pre-move was illegal, discarded');
    }
    preMove = null;
  }

  void _showGameOverDialog(String message) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.surfaceDark,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: AppColors.gold, width: 2),
        ),
        title: const Text(
          'GAME OVER',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: AppColors.gold,
            fontWeight: FontWeight.bold,
            letterSpacing: 2,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.emoji_events, color: AppColors.gold, size: 64),
            const SizedBox(height: 16),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.ivory,
                fontSize: 18,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Total Moves: ${board.moveHistory.length}',
              style: const TextStyle(color: AppColors.ivoryMuted, fontSize: 14),
            ),
          ],
        ),
        actionsAlignment: MainAxisAlignment.spaceAround,
        actions: [
          OutlinedButton(
            onPressed: () {
              Navigator.pop(context);
              Navigator.pop(context);
            },
            child: const Text('Exit'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              _resetGame();
            },
            child: const Text('Rematch'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isGameOver = gameStatus != GameStatus.active;
    final bool blackWon =
        gameStatus == GameStatus.checkmate &&
        board.currentTurn == PieceColor.white;
    final bool whiteWon =
        gameStatus == GameStatus.checkmate &&
        board.currentTurn == PieceColor.black;
    final String winnerName = blackWon ? 'BLACK' : (whiteWon ? 'WHITE' : '');

    final activeBoard = _viewingMoveIndex == -1
        ? board
        : board.getBoardAtMoveIndex(_viewingMoveIndex);

    final gameTemplate = GameViewTemplateWidget(
      board: board,
      selectedSquare: selectedSquare,
      legalMovesForSelected: legalMovesForSelected,
      isFlipped: isFlipped,
      activeMoveIndex: _viewingMoveIndex,
      topPlayerName: isFlipped ? 'White Player' : 'Black Player',
      bottomPlayerName: isFlipped ? 'Black Player' : 'White Player',
      topTimeSeconds: isFlipped ? whiteTimeSeconds : blackTimeSeconds,
      bottomTimeSeconds: isFlipped ? blackTimeSeconds : whiteTimeSeconds,
      topIsActive:
          activeBoard.currentTurn ==
          (isFlipped ? PieceColor.white : PieceColor.black),
      bottomIsActive:
          activeBoard.currentTurn ==
          (isFlipped ? PieceColor.black : PieceColor.white),
      topCapturedPieces: isFlipped
          ? activeBoard.capturedBlackPieces
          : activeBoard.capturedWhitePieces,
      bottomCapturedPieces: isFlipped
          ? activeBoard.capturedWhitePieces
          : activeBoard.capturedBlackPieces,
      topIsWinner: isFlipped ? whiteWon : blackWon,
      topIsLoser: isFlipped ? blackWon : whiteWon,
      bottomIsWinner: isFlipped ? blackWon : whiteWon,
      bottomIsLoser: isFlipped ? whiteWon : blackWon,
      isGameOver: isGameOver,
      gameOverTitle: gameStatus == GameStatus.checkmate
          ? 'CHECKMATE! $winnerName WINS 🏆'
          : (gameStatus == GameStatus.stalemate
                ? 'STALEMATE! DRAW 🤝'
                : 'GAME OVER'),
      hideGameOverOverlay: _hideGameOverOverlay,
      onSquareTapped: _onSquareTapped,
      onSelectMove: _onSelectMoveIndex,
      onStepBack: _onStepBack,
      onStepForward: _onStepForward,
      onJumpToLive: _onJumpToLive,
      onResetBoard: _resetGame,
      onToggleGameOverOverlay: () {
        setState(() {
          _hideGameOverOverlay = !_hideGameOverOverlay;
        });
      },
      onBackToHome: () => Navigator.of(context).popUntil((r) => r.isFirst),
    );

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 44,
        title: const Text(
          'LOCAL PASS & PLAY',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.bold,
            color: AppColors.gold,
            letterSpacing: 1.2,
          ),
        ),
        backgroundColor: AppColors.surfaceDark,
        iconTheme: const IconThemeData(color: AppColors.gold, size: 20),
        actions: [
          IconButton(
            icon: Icon(
              autoFlipBoard ? Icons.autorenew : Icons.screen_rotation,
              color: autoFlipBoard ? AppColors.gold : AppColors.ivoryMuted,
            ),
            tooltip: 'Auto-flip Board on Turn',
            onPressed: () {
              setState(() {
                autoFlipBoard = !autoFlipBoard;
              });
            },
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Reset Board',
            onPressed: _resetGame,
          ),
        ],
      ),
      body: SafeArea(child: gameTemplate),
    );
  }
}
