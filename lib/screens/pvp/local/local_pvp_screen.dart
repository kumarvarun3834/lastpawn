import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../../core/engine/chess_board.dart';
import '../../../../core/engine/models/board_square.dart';
import '../../../../core/engine/models/chess_move.dart';
import '../../../../core/engine/models/game_status.dart';
import '../../../../core/engine/models/piece.dart';
import '../../../../core/theme/app_colors.dart';
import 'widgets/chess_board_widget.dart';
import 'widgets/move_history_strip.dart';
import 'widgets/player_header_widget.dart';

class LocalPvPScreen extends StatefulWidget {
  const LocalPvPScreen({super.key});

  @override
  State<LocalPvPScreen> createState() => _LocalPvPScreenState();
}

class _LocalPvPScreenState extends State<LocalPvPScreen> {
  late ChessBoard board;
  BoardSquare? selectedSquare;
  List<ChessMove> legalMovesForSelected = [];
  bool autoFlipBoard = false;
  bool isFlipped = false;

  // Timers (10 minutes default)
  int whiteTimeSeconds = 600;
  int blackTimeSeconds = 600;
  Timer? gameTimer;
  bool isGameActive = false;
  GameStatus gameStatus = GameStatus.active;

  @override
  void initState() {
    super.initState();
    board = ChessBoard();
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
      whiteTimeSeconds = 600;
      blackTimeSeconds = 600;
      isFlipped = false;
      gameStatus = GameStatus.active;
      isGameActive = true;
    });
    _startTimer();
  }

  void _onSquareTapped(BoardSquare square) {
    if (gameStatus != GameStatus.active) return;

    final pieceAtSquare = board.getPiece(square);

    // If square already selected, check if tapping target move
    if (selectedSquare != null) {
      final matchingMove = legalMovesForSelected.firstWhere(
        (m) => m.to == square,
        orElse: () => ChessMove(
          from: const BoardSquare(-1, -1),
          to: const BoardSquare(-1, -1),
          piece: const Piece(type: PieceType.pawn, color: PieceColor.white),
          san: '',
        ),
      );

      if (matchingMove.from.isValid) {
        // Execute Move
        setState(() {
          board.makeMove(matchingMove);
          selectedSquare = null;
          legalMovesForSelected = [];

          if (autoFlipBoard) {
            isFlipped = board.currentTurn == PieceColor.black;
          }

          // Check for Game End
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

    // Select piece of active color
    if (pieceAtSquare != null && pieceAtSquare.color == board.currentTurn) {
      setState(() {
        selectedSquare = square;
        legalMovesForSelected = board.getLegalMoves(square);
      });
    } else {
      setState(() {
        selectedSquare = null;
        legalMovesForSelected = [];
      });
    }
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
    final isWhiteTurn = board.currentTurn == PieceColor.white;
    final inCheck = board.isInCheck(board.currentTurn);

    return Scaffold(
      appBar: AppBar(
        title: const Text('LOCAL PASS & PLAY'),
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
      body: SafeArea(
        child: Column(
          children: [
            // Top Player Header
            PlayerHeaderWidget(
              color: isFlipped ? PieceColor.white : PieceColor.black,
              timeSeconds: isFlipped ? whiteTimeSeconds : blackTimeSeconds,
              isActive: isFlipped ? isWhiteTurn : !isWhiteTurn,
              capturedPieces: isFlipped
                  ? board.capturedBlackPieces
                  : board.capturedWhitePieces,
            ),

            const Spacer(),

            // Interactive Chessboard Widget
            ChessBoardWidget(
              board: board,
              selectedSquare: selectedSquare,
              legalMovesForSelected: legalMovesForSelected,
              isFlipped: isFlipped,
              inCheck: inCheck,
              onSquareTapped: _onSquareTapped,
            ),

            const Spacer(),

            // Bottom Player Header
            PlayerHeaderWidget(
              color: isFlipped ? PieceColor.black : PieceColor.white,
              timeSeconds: isFlipped ? blackTimeSeconds : whiteTimeSeconds,
              isActive: isFlipped ? !isWhiteTurn : isWhiteTurn,
              capturedPieces: isFlipped
                  ? board.capturedWhitePieces
                  : board.capturedBlackPieces,
            ),

            const SizedBox(height: 8),

            // Move History & SAN Strip
            MoveHistoryStrip(moveHistory: board.moveHistory),
          ],
        ),
      ),
    );
  }
}
